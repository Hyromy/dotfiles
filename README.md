# dotfiles

Instalación desatendida de mi escritorio Arch + Hyprland (Caelestia).

```sh
curl -fsSL https://raw.githubusercontent.com/Hyromy/dotfiles/main/install.sh | bash
```

El repo se clona en `~/.Hyromy-dotfiles` y los scripts de `.scripts/` corren en orden:

| Script | Qué hace |
|---|---|
| `00-bootloader.sh` | **(Opcional)** Reinstala GRUB/systemd-boot + detecta Windows. Requiere `FIX_BOOTLOADER=true ROOT_PART=... EFI_PART=...` |
| `01-dirst.sh` | Crea `~/Pictures`, `~/Projects/*`, `~/Videos/Recordings`, `~/.ssh` |
| `02-mirrors.sh` | Refresca mirrors con reflector y hace el único `pacman -Syu` |
| `03-pacman.sh` | Instala `.packages/pacman.txt` |
| `04-helper.sh` | Instala `yay` si falta |
| `05-aur.sh` | Instala `.packages/aur.txt` |
| `06-zsh.sh` | Verifica zsh/oh-my-zsh/p10k y pone zsh como shell |
| `07-caelestia.sh` | `caelestia install` desatendido (sin fish/foot) |
| `08-stow.sh` | Stow de `zsh` y `kitty`; copia `~/.config/caelestia` |

## Uso típico después de `archinstall`

```bash
# 1. Terminaste archinstall, estás en el live USB o en el sistema recién instalado
# 2. Identificá tus particiones:
lsblk -f
#    ROOT_PART = tu partición / (ej. /dev/nvme0n1p2)
#    EFI_PART  = tu partición EFI (ej. /dev/nvme0n1p1)

# 3. Corré el fix de bootloader (si el dual-boot no arranca):
ROOT_PART=/dev/nvme0n1p2 EFI_PART=/dev/nvme0n1p1 FIX_BOOTLOADER=true \
  bash -c "$(curl -fsSL https://raw.githubusercontent.com/Hyromy/dotfiles/main/.scripts/00-bootloader.sh)"

# 4. Luego el instalador completo (clona repo, instala todo, stow):
curl -fsSL https://raw.githubusercontent.com/Hyromy/dotfiles/main/install.sh | bash
```

## Variables

| Variable | Default | Uso |
|---|---|---|
| `DOTFILES_REPO` | `https://github.com/Hyromy/dotfiles.git` | Repo a clonar |
| `DOTFILES_DIR` | `$HOME/.Hyromy-dotfiles` | Destino del clone |
| `DO_MIRRORS` | `true` | Refrescar mirrors |
| `MIRROR_LATEST` / `MIRROR_AGE` | `20` / `12` | Parámetros de reflector |
| `CAELESTIA_KEEP_BACKUP` | `false` | Conservar `~/.config.bak` |
| `FIX_BOOTLOADER` | `false` | Activar fix de bootloader |
| `ROOT_PART` | — | Partición raíz (ej. `/dev/nvme0n1p2`) |
| `EFI_PART` | — | Partición EFI (ej. `/dev/nvme0n1p1`) |

## Notas

- `~/.config/caelestia` se **copia**, no se stowea: `caelestia update` reemplaza symlinks por archivos reales.
- Los archivos existentes se respaldan como `*.bak` antes de stowear.
- `00-bootloader.sh` detecta automáticamente GRUB vs systemd-boot y corre `os-prober` para Windows.
