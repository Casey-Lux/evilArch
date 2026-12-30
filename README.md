# evilArch

Repositorio técnico con scripts personales para **gestionar herramientas de seguridad ofensiva en Arch Linux**, priorizando control, trazabilidad y mantenimiento a largo plazo.

El objetivo es **facilitar la exploración e instalación selectiva de herramientas**, sin meta-paquetes, sin instalaciones masivas y sin modificar el sistema base más de lo necesario.

---

## Cadena de repositorios

Este repositorio es el **último paso opcional** de una cadena de instalación para levantar un Arch Linux funcional y con herramientas seleccionadas:

```text
automaticArch  →  ArchRice  →  evilArch
```

* **Base prerrequisito — [automaticArch](https://github.com/Casey-Lux/automaticArch):** instala Arch Linux con UEFI + GPT, `NetworkManager`, `sudo`, `git`, `zsh` y usuario normal. Sigue su README desde el live de Arch hasta el reinicio.
* **Entorno recomendado — [ArchRice](https://github.com/Casey-Lux/ArchRice):** despliega el escritorio (Qtile, Zsh, terminales, etc.) sobre la base de `automaticArch`. Se recomienda completarlo antes de instalar las herramientas, aunque `evilArch` solo necesita un Arch con `sudo`, `pacman`, `curl`, `tar`, `gpg` y `zsh`.
* **Este repositorio — evilArch:** configura el repositorio BlackArch y añade herramientas de seguridad ofensiva de forma selectiva.

### Flujo completo

1. Instala la base con **[automaticArch](https://github.com/Casey-Lux/automaticArch)** y reinicia.
2. Instala el entorno gráfico con **[ArchRice](https://github.com/Casey-Lux/ArchRice)** (opcional pero recomendado).
3. Clona y ejecuta `evilArch` como usuario normal.

```bash
git clone https://github.com/Casey-Lux/evilArch.git
cd evilArch
chmod +x evil-tools.sh evil-zsh-aliases.sh
./evil-tools.sh
./evil-zsh-aliases.sh
source ~/.zshrc
```

---

## Estructura del repositorio

```
.
├── evil-zsh-aliases.sh   # Funciones Zsh para consultar BlackArch (solo lectura)
├── evil-tools.sh         # Configura BlackArch e instala herramientas seleccionadas
└── README.md
```

---

## evil-tools.sh

Script de **instalación selectiva** de herramientas. Ejecutar como usuario normal (sin `sudo`):

```bash
chmod +x evil-tools.sh
./evil-tools.sh
```

### Opciones

```text
Uso: ./evil-tools.sh [opciones]

Opciones:
  --repo-only   Solo configura el repositorio BlackArch; no instala herramientas
  -h, --help    Muestra esta ayuda
```

### Qué hace

1. Comprueba dependencias (`sudo`, `pacman`, `curl`, `tar`, `gpg`).
2. Configura el repositorio **BlackArch** de forma idempotente:
   * descarga `blackarch-keyring` desde el repositorio oficial,
   * verifica su firma PGP contra las claves confiables publicadas en `strap.sh`,
   * instala el keyring con `pacman-key --populate blackarch`,
   * instala `/etc/pacman.d/blackarch-mirrorlist`,
   * añade la sección `[blackarch]` a `/etc/pacman.conf` si no existe.
3. Ejecuta `pacman -Syu` y luego instala únicamente la lista seleccionada con `--needed --noconfirm`.
4. Ejecuta `pipx ensurepath`.

No instala meta-paquetes ni grupos completos de BlackArch.

### Herramientas instaladas

| Categoría | Paquetes / herramientas |
|---|---|
| Red y utilidades | `nmap`, `curl`, `jq`, `openbsd-netcat`, `socat`, `smbclient`, `git` |
| Python / compilación | `python`, `python-pip`, `python-pipx`, `base-devel` |
| Cracking / contraseñas | `hashcat`, `john`, `hydra` |
| Web / recon | `ffuf`, `subfinder` |
| Active Directory / Windows | `impacket`, `netexec`, `bloodhound`, `responder`, `evil-winrm` |
| C2 / red / post-explotación | `sliver`, `tcpdump` |
| Forense / OSINT | `binwalk`, `perl-image-exiftool` (`exiftool`), `sherlock` |

Donde existe paquete oficial en Arch se usa el repo oficial (`impacket`, `tcpdump`, `john`, `hydra`, `binwalk`, `perl-image-exiftool`, etc.); las herramientas exclusivas de BlackArch se instalan desde `[blackarch]` (`ffuf`, `subfinder`, `sliver`, `netexec`, `bloodhound`, `responder`, `evil-winrm`, `sherlock`).

> Nota: el paquete `bloodhound` de BlackArch corresponde a BloodHound v4 (legacy) y arrastra `neo4j-community`, `jre17-openjdk-headless` y `nodejs`. Para BloodHound CE se puede usar el colector `bloodhound-ce-python` y un servidor CE externo.

### Herramientas manuales

No se instalan automáticamente:

* `burpsuite`: descargar desde PortSwigger.
* `pspy`: descargar el binario estático cuando se necesite.

---

## evil-zsh-aliases.sh

Instala funciones Zsh para **consultar** el repositorio BlackArch usando `pacman`, sin instalar herramientas automáticamente.

Ejecutar como usuario normal (requiere `zsh` y `pacman`; idealmente con BlackArch ya configurado por `evil-tools.sh`):

```bash
chmod +x evil-zsh-aliases.sh
./evil-zsh-aliases.sh
source ~/.zshrc
```

El script escribe las funciones en `~/.config/blackarch/blackarch.zsh` y añade una línea `source` idempotente a `~/.zshrc`. No debe hacerse `source evil-zsh-aliases.sh` directamente.

### Funciones disponibles

| Función                 | Descripción                                            |
| ----------------------- | ------------------------------------------------------ |
| `ba <area>`             | Lista herramientas del grupo `blackarch-<area>`        |
| `ba-search <patrón>`    | Busca herramientas BlackArch por nombre                |
| `ba-all`                | Lista todas las herramientas BlackArch sin duplicados  |
| `ba-where <paquete>`    | Muestra los grupos a los que pertenece un paquete      |
| `ba-cat`                | Lista las categorías de BlackArch                      |
| `ba-install <paquetes>` | Wrapper explícito para instalar paquetes usando pacman |

### Ejemplos de uso

```bash
ba webapp
ba networking
ba-search fuzz
ba-where sqlmap
```

---

## Principios

* Arch Linux como sistema base
* BlackArch utilizado únicamente como repositorio de paquetes
* Instalaciones explícitas y controladas
* Evitar meta-paquetes y grupos completos
* Facilidad de auditoría y mantenimiento

---

## Notas

Estos scripts están pensados para **uso personal** y pueden adaptarse según el flujo de trabajo de cada usuario.

No están diseñados para:

* instalaciones automáticas masivas
* entornos desechables
* configuraciones genéricas

---

## Repositorios relacionados

* [automaticArch](https://github.com/Casey-Lux/automaticArch) — base Arch Linux (UEFI + GPT, red, `sudo`, `zsh`).
* [ArchRice](https://github.com/Casey-Lux/ArchRice) — entorno gráfico y configuración de escritorio sobre esa base.
