#!/usr/bin/env bash
# evil-tools.sh
# Instalador selectivo de herramientas de seguridad para Arch Linux.
# Usa el repositorio BlackArch únicamente como fuente de paquetes concretos.

set -Eeuo pipefail
export LC_ALL=C

BLACKARCH_ARCH="$(uname -m)"
BLACKARCH_REPO_URL="https://blackarch.org/blackarch/blackarch/os/${BLACKARCH_ARCH}"
BLACKARCH_MIRRORLIST_URL="https://blackarch.org/blackarch-mirrorlist"

# Claves de confianza publicadas en https://blackarch.org/strap.sh
BLACKARCH_TRUSTED_SIGNERS=(
    8F9A9793CB8591147C2EC70566E0CDBD1E01F333
    A0917C4147A37007CB54C1CFD295AA940EFDDF62
    4345771566D76038C7FEB43863EC0ADBEA87E4E3
    F9A6E68A711354D84A9B91637533BAFE69A25079
)

REPO_ONLY=0
WORK_DIR=""

die() {
    echo "ERROR: $*" >&2
    exit 1
}

warn() {
    echo "AVISO: $*" >&2
}

log() {
    echo "===> $*"
}

usage() {
    cat <<'EOF'
Uso: ./evil-tools.sh [opciones]

Opciones:
  --repo-only   Solo configura el repositorio BlackArch; no instala herramientas
  -h, --help    Muestra esta ayuda
EOF
}

on_error() {
    local rc=$?
    echo "ERROR: fallo en la línea $1 (código de salida $rc)" >&2
    exit "$rc"
}

cleanup() {
    local rc=$?
    trap - EXIT ERR
    set +e
    if [[ -n "$WORK_DIR" && -d "$WORK_DIR" ]]; then
        rm -rf -- "$WORK_DIR"
    fi
    exit "$rc"
}

trap cleanup EXIT
trap 'on_error $LINENO' ERR

while (($#)); do
    case "$1" in
        --repo-only) REPO_ONLY=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) die "Opción desconocida: $1 (usa --help)" ;;
    esac
done

# =========================
# Comprobaciones previas
# =========================
[[ $EUID -ne 0 ]] || die "No ejecutes este script como root/sudo. Ejecútalo como tu usuario normal."
command -v sudo >/dev/null 2>&1 || die "sudo no está instalado."
command -v pacman >/dev/null 2>&1 || die "pacman no encontrado; esto no es Arch Linux."
command -v curl >/dev/null 2>&1 || die "curl no está instalado."
command -v tar >/dev/null 2>&1 || die "tar no está instalado."
command -v gpg >/dev/null 2>&1 || die "gnupg/gpg no está instalado."
command -v gpgconf >/dev/null 2>&1 || die "gpgconf no está instalado."

sudo -v
WORK_DIR="$(mktemp -d)"

# =========================
# Repositorio BlackArch
# =========================
install_blackarch_keyring() {
    local keyring_dir="$WORK_DIR/keyring"
    local db="$keyring_dir/blackarch.db"
    local keyring_desc keyring_pkg signer status fpr ks
    local trusted=0

    mkdir -p -- "$keyring_dir"

    log "Descargando base de datos de BlackArch..."
    curl -fsSL --max-time 60 "$BLACKARCH_REPO_URL/blackarch.db" -o "$db"

    keyring_desc="$(tar -tzf "$db" | grep -E '^blackarch-keyring-[^/]+/desc$' | head -n1 || true)"
    [[ -n "$keyring_desc" ]] || die "No se encontró blackarch-keyring en la base de datos de BlackArch."
    keyring_pkg="$(tar -xOzf "$db" "$keyring_desc" | awk '/^%FILENAME%$/ { getline; print; exit }')"
    [[ -n "$keyring_pkg" ]] || die "No se pudo determinar el paquete blackarch-keyring."

    log "Descargando keyring de BlackArch: $keyring_pkg"
    curl -fsSL --max-time 60 "$BLACKARCH_REPO_URL/$keyring_pkg" -o "$keyring_dir/$keyring_pkg"
    curl -fsSL --max-time 60 "$BLACKARCH_REPO_URL/$keyring_pkg.sig" -o "$keyring_dir/$keyring_pkg.sig"

    log "Verificando firma del keyring..."
    export GNUPGHOME="$keyring_dir/gnupg"
    mkdir -m 700 -- "$GNUPGHOME"

    for fpr in "${BLACKARCH_TRUSTED_SIGNERS[@]}"; do
        for ks in hkps://keyserver.ubuntu.com keyserver.ubuntu.com hkps://pgp.mit.edu; do
            if gpg --batch --keyserver "$ks" --keyserver-options timeout=15 \
                --recv-keys "$fpr" >/dev/null 2>&1; then
                break
            fi
        done
    done

    status="$(gpg --batch --status-fd 1 --verify \
        "$keyring_dir/$keyring_pkg.sig" "$keyring_dir/$keyring_pkg" 2>/dev/null || true)"
    gpgconf --kill all >/dev/null 2>&1 || true
    unset GNUPGHOME

    signer="$(printf '%s\n' "$status" | awk '$2 == "VALIDSIG" { print $NF; exit }')"
    [[ -n "$signer" ]] \
        || die "No se pudo verificar la firma del keyring de BlackArch (revisa tu conexión o keyservers)."

    for fpr in "${BLACKARCH_TRUSTED_SIGNERS[@]}"; do
        if [[ "$signer" == "$fpr" ]]; then
            trusted=1
            break
        fi
    done
    ((trusted)) || die "El keyring de BlackArch está firmado por una clave no confiable: $signer"

    log "Keyring verificado con firma válida ($signer)."
    mkdir -p -- "$keyring_dir/pkg"
    tar -xf "$keyring_dir/$keyring_pkg" -C "$keyring_dir/pkg" usr/share/pacman/keyrings

    sudo pacman-key --init >/dev/null 2>&1
    sudo cp -a -- "$keyring_dir/pkg/usr/share/pacman/keyrings/." /usr/share/pacman/keyrings/
    sudo pacman-key --populate blackarch
    sudo pacman -U --noconfirm \
        --overwrite '/usr/share/pacman/keyrings/blackarch*' \
        "$keyring_dir/$keyring_pkg"
}

setup_blackarch_repo() {
    if pacman -Q blackarch-keyring >/dev/null 2>&1; then
        log "Keyring de BlackArch ya instalado."
    else
        install_blackarch_keyring
    fi

    if [[ ! -f /etc/pacman.d/blackarch-mirrorlist ]]; then
        log "Instalando mirrorlist de BlackArch..."
        curl -fsSL --max-time 60 "$BLACKARCH_MIRRORLIST_URL" -o "$WORK_DIR/blackarch-mirrorlist"
        sudo install -Dm644 -- "$WORK_DIR/blackarch-mirrorlist" /etc/pacman.d/blackarch-mirrorlist
    else
        log "Mirrorlist de BlackArch ya presente."
    fi

    if grep -Eq '^[[:space:]]*\[blackarch\][[:space:]]*$' /etc/pacman.conf; then
        log "Sección [blackarch] ya presente en /etc/pacman.conf."
    else
        log "Añadiendo sección [blackarch] a /etc/pacman.conf..."
        printf '\n[blackarch]\nInclude = /etc/pacman.d/blackarch-mirrorlist\n' \
            | sudo tee -a /etc/pacman.conf >/dev/null
    fi

    if ! pacman-conf --repo-list 2>/dev/null | grep -qx 'blackarch'; then
        die "No se pudo verificar la configuración del repositorio BlackArch en /etc/pacman.conf."
    fi
}

setup_blackarch_repo

if ((REPO_ONLY)); then
    echo "[+] Repositorio BlackArch configurado. No se instalaron herramientas (--repo-only)."
    exit 0
fi

# =========================
# Herramientas seleccionadas
# =========================
PACKAGES=(
    # Base / utilidades
    nmap
    curl
    jq
    openbsd-netcat
    socat
    smbclient
    git

    # Python / compilación
    python
    python-pip
    python-pipx
    base-devel

    # Cracking / contraseñas
    hashcat
    john
    hydra

    # Web / recon
    ffuf
    subfinder

    # Active Directory / Windows
    impacket
    netexec
    bloodhound
    responder
    evil-winrm

    # C2 / red / post-explotación
    sliver
    tcpdump

    # Forense / OSINT
    binwalk
    perl-image-exiftool
    sherlock
)

log "Actualizando sistema y bases de datos de repositorios..."
sudo pacman -Syu --noconfirm

log "Instalando herramientas seleccionadas..."
sudo pacman -S --needed --noconfirm "${PACKAGES[@]}"

if command -v pipx >/dev/null 2>&1; then
    pipx ensurepath >/dev/null 2>&1 || warn "No se pudo ejecutar 'pipx ensurepath'."
fi

echo "[+] Instalación completada."
echo "[*] Herramientas manuales (no instaladas automáticamente):"
echo "  - burpsuite (descargar desde PortSwigger)"
echo "  - pspy (descargar binario estático cuando se necesite)"
echo "[+] Abre una nueva terminal o recarga tu shell si instalaste algo con pipx."
