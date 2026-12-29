#!/usr/bin/env bash
# Instala funciones Zsh de consulta para el repositorio BlackArch.
# Ejecutar como usuario normal; el archivo generado se carga desde ~/.zshrc.

set -Eeuo pipefail
export LC_ALL=C

ZSHRC="$HOME/.zshrc"
BA_DIR="$HOME/.config/blackarch"
BA_FILE="$BA_DIR/blackarch.zsh"
SOURCE_LINE='source ~/.config/blackarch/blackarch.zsh'

die() {
    echo "ERROR: $*" >&2
    exit 1
}

on_error() {
    local rc=$?
    echo "ERROR: fallo en la línea $1 (código de salida $rc)" >&2
    exit "$rc"
}

trap 'on_error $LINENO' ERR

[[ $EUID -ne 0 ]] || die "No ejecutes este script como root/sudo. Ejecútalo como tu usuario normal."
[[ -n "${HOME:-}" && "$HOME" != "/" ]] || die "HOME inválido."

if ! command -v zsh >/dev/null 2>&1; then
    die "Zsh no está instalado. Instálalo primero (por ejemplo con ArchRice o pacman)."
fi

if ! command -v pacman >/dev/null 2>&1; then
    die "pacman no encontrado. Esto no es Arch."
fi

if ! grep -Eq '^[[:space:]]*\[blackarch\][[:space:]]*$' /etc/pacman.conf; then
    echo "AVISO: el repositorio BlackArch no está configurado aún." >&2
    echo "       Ejecuta primero: ./evil-tools.sh --repo-only" >&2
fi

install -d -- "$BA_DIR"

cat > "$BA_FILE" << 'EOF'
# BlackArch helper functions (solo consulta; la instalación es explícita)

# Listar herramientas por área
ba() {
  if [[ -z "${1:-}" ]]; then
    echo "Uso: ba <area>"
    return 1
  fi
  pacman -Sg "blackarch-$1" | awk '{print $2}'
}

# Buscar herramientas BlackArch por nombre
ba-search() {
  if [[ -z "${1:-}" ]]; then
    echo "Uso: ba-search <patrón>"
    return 1
  fi
  pacman -Ss blackarch | grep -i --color=auto -- "$1"
}

# Listar TODAS las herramientas BlackArch (sin duplicados)
ba-all() {
  pacman -Sgg | grep blackarch | cut -d' ' -f2 | sort -u
}

# Ver a qué áreas pertenece una herramienta
ba-where() {
  if [[ -z "${1:-}" ]]; then
    echo "Uso: ba-where <herramienta>"
    return 1
  fi
  pacman -Si "$1" | grep '^Groups' || pacman -Qi "$1" | grep Groups
}

# Listar todas las categorías de BlackArch
ba-cat() {
  pacman -Sg | grep blackarch
}

# Wrapper explícito para instalar (no automático)
ba-install() {
  if [[ -z "${1:-}" ]]; then
    echo "Uso: ba-install <paquete> [...]"
    return 1
  fi
  echo "[*] Instalación explícita:"
  sudo pacman -S --needed "$@"
}
EOF

if ! grep -Fxq -- "$SOURCE_LINE" "$ZSHRC" 2>/dev/null; then
    touch -- "$ZSHRC"
    {
        echo ""
        echo "# BlackArch helpers"
        echo "$SOURCE_LINE"
    } >> "$ZSHRC"
fi

echo "[+] BlackArch helpers instalados."
echo "[+] Archivo: $BA_FILE"
echo "[+] Reinicia la shell o ejecuta: source ~/.zshrc"
