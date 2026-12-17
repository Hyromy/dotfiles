# dotfiles

Instalación desatendida de mi escritorio Arch + Hyprland (Caelestia).

```sh
curl -fsSL https://raw.githubusercontent.com/Hyromy/dotfiles/main/install.sh | bash
```

El repo se clona en `~/.Hyromy-dotfiles` y los scripts de `.scripts/` corren en orden:

| Script | Qué hace |
|---|---|
| `01-dirst.sh` | Crea `~/Pictures`, `~/Projects/*`, `~/Videos/Recordings`, `~/.ssh` |
| `02-mirrors.sh` | Refresca mirrors con reflector y hace el único `pacman -Syu` |
| `03-pacman.sh` | Instala `.packages/pacman.txt` |
| `04-helper.sh` | Instala `yay` si falta |
| `05-aur.sh` | Instala `.packages/aur.txt` |
| `06-zsh.sh` | Verifica zsh/oh-my-zsh/p10k y pone zsh como shell |
| `07-caelestia.sh` | `caelestia install` desatendido (sin fish/foot) |
| `08-stow.sh` | Stow de `zsh` y `kitty`; copia `~/.config/caelestia` |

## Variables

| Variable | Default | Uso |
|---|---|---|
| `DOTFILES_REPO` | `https://github.com/Hyromy/dotfiles.git` | Repo a clonar |
| `DOTFILES_DIR` | `$HOME/.Hyromy-dotfiles` | Destino del clone |
| `DO_MIRRORS` | `true` | Refrescar mirrors |
| `MIRROR_LATEST` / `MIRROR_AGE` | `20` / `12` | Parámetros de reflector |
| `CAELESTIA_KEEP_BACKUP` | `false` | Conservar `~/.config.bak` |

## Notas

- `~/.config/caelestia` se **copia**, no se stowea: `caelestia update` reemplaza symlinks por archivos reales.
- Los archivos existentes se respaldan como `*.bak` antes de stowear.
