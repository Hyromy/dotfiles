# dotfiles

Instalación desatendida de mi escritorio Arch + Hyprland (Caelestia).

```sh
curl -fsSL https://raw.githubusercontent.com/Hyromy/dotfiles/main/install.sh | bash
```

El repo se clona en `~/.Hyromy-dotfiles` y los scripts de `.scripts/` corren en orden:

| Script | Qué hace |
|---|---|
| `00-bootloader.sh` | **(Opcional)** Reinstala GRUB y lo pone primero en el orden de arranque UEFI. Requiere `FIX_BOOTLOADER=true` |
| `01-dirst.sh` | Crea `~/Pictures`, `~/Projects/*`, `~/Videos/Recordings`, `~/.ssh` |
| `02-mirrors.sh` | Refresca mirrors con reflector y hace el único `pacman -Syu` |
| `03-pacman.sh` | Instala `.packages/pacman.txt` |
| `04-helper.sh` | Instala `yay` si falta |
| `05-aur.sh` | Instala `.packages/aur.txt` |
| `06-zsh.sh` | Verifica zsh/oh-my-zsh/p10k y pone zsh como shell |
| `07-caelestia.sh` | `caelestia install` desatendido (sin fish/foot) |
| `08-stow.sh` | Stow de `zsh` y `kitty`; copia `~/.config/caelestia` |

## Flujo completo, desatendido

```bash
# 1. Live ISO
archinstall   # deja el sistema nuevo montado en /mnt

# 2. Reparar el arranque (opcional pero recomendado en dual-boot)
sudo FIX_BOOTLOADER=true bash -c "$(curl -fsSL https://raw.githubusercontent.com/Hyromy/dotfiles/main/.scripts/00-bootloader.sh)"

# 3. Entrar al sistema nuevo y terminar la instalación
arch-chroot /mnt
su - tu-usuario
curl -fsSL https://raw.githubusercontent.com/Hyromy/dotfiles/main/install.sh | bash
```

`install.sh` detecta si estás en el live ISO y te recuerda estos pasos en vez de
instalar en el entorno equivocado.

## Dual-boot con Windows

El caso típico: Windows ya arranca, `archinstall` termina bien, pero al reiniciar
el firmware **sigue arrancando Windows** y Arch no aparece.

Casi siempre es una de dos cosas: el orden de arranque UEFI apunta primero al
Windows Boot Manager, o GRUB quedó instalado apuntando a la ESP equivocada
(por ejemplo la ESP de otro disco).

`00-bootloader.sh` resuelve ambas:

- reescribe la entrada de GRUB con el `--efi-directory` correcto,
- regenera `grub.cfg` con `os-prober` habilitado, y
- **pone GRUB primero** en `BootOrder`.

### Cómo detecta las particiones (y por qué es seguro)

No adivina. La ESP se identifica por su **GUID de tipo GPT**
(`c12a7328-f81f-11d2-ba4b-00a0c93ec93b`) y se exige que sea `vfat`. El punto de
montaje (`/boot`, `/boot/efi` o `/efi`) sale del `fstab` que generó archinstall.

Por eso compartir disco con otro SO no es un riesgo: el script nunca formatea,
nunca escribe fuera de la ESP y de `/boot/grub`, y no ejecuta `mkfs`, `dd` ni
`wipefs`. Si la detección es ambigua (dos ESP en el mismo disco), **aborta** y te
pide `EFI_PART=` en lugar de elegir por vos.

### Revisar antes de tocar nada

```bash
# Solo reporta: contexto, root, ESP, mountpoint y bootloader detectado
curl -fsSL .../.scripts/00-bootloader.sh | sudo bash -s -- --check

# Muestra los comandos sin ejecutarlos
sudo FIX_BOOTLOADER=true bash -c "$(curl -fsSL .../.scripts/00-bootloader.sh)" -- --dry-run
```

### Si el firmware ignora la entrada de GRUB

Algunos firmwares (típicamente en laptops con Windows) no respetan la entrada
NVRAM o no aceptan que se la reordene. Probá el fallback:

```bash
sudo FIX_BOOTLOADER=true GRUB_REMOVABLE=true bash -c "$(curl -fsSL .../.scripts/00-bootloader.sh)"
```

Eso instala en `/EFI/BOOT/BOOTX64.EFI`, el camino fijo que todo firmware busca.

## Troubleshooting

**No estoy seguro de que sea UEFI**

```bash
[ -d /sys/firmware/efi ] && echo UEFI || echo BIOS
```

Si dice BIOS, este repo no sirve para reparar el arranque: el script solo
soporta UEFI y se niega a correr en modo legacy.

**Secure Boot activo**

GRUB sin firmar no arranca aunque esté bien instalado. Desactivalo en el
firmware, o enrolá tus propias claves con `sbctl`.

**`os-prober` no encuentra Windows**

Windows tiene que estar **apagado limpio**. Con Fast Startup (o hibernación) el
NTFS queda en un estado que `ntfs-3g` no puede montar y `os-prober` no lo ve.

```powershell
# En Windows, como admin
powercfg /h off
```

**BitLocker pide la clave de recuperación después de la instalación**

Montar la partición NTFS puede disparar la solicitud de recovery. Suspendé
BitLocker antes de correr el fix y reactivalo después.

**Ver y arreglar el orden de arranque a mano**

```bash
efibootmgr -v          # lista las entradas; BootOrder manda
efibootmgr -o 0001,0000,0002   # pone la entrada 0001 (GRUB) primero
```

**El script no encuentra el sistema instalado**

Necesita uno de estos contextos:

| Contexto | Cuándo |
|---|---|
| `direct` | estás dentro del sistema instalado o de su chroot |
| `mnt` | estás en el live ISO con `/mnt` montado (lo normal tras `archinstall`) |
| `manual` | estás en el live ISO y pasás `ROOT_PART=/dev/...` |

## Variables

| Variable | Default | Uso |
|---|---|---|
| `DOTFILES_REPO` | `https://github.com/Hyromy/dotfiles.git` | Repo a clonar |
| `DOTFILES_DIR` | `$HOME/.Hyromy-dotfiles` | Destino del clone |
| `DO_MIRRORS` | `true` | Refrescar mirrors |
| `MIRROR_LATEST` / `MIRROR_AGE` | `20` / `12` | Parámetros de reflector |
| `CAELESTIA_KEEP_BACKUP` | `false` | Conservar `~/.config.bak` |
| `FIX_BOOTLOADER` | `false` | Activar reparación del bootloader |
| `CHECK_ONLY` | `false` | Solo reportar, sin cambios |
| `DRY_RUN` | `false` | Imprimir comandos sin ejecutar |
| `GRUB_REMOVABLE` | `false` | Instalar en `/EFI/BOOT/BOOTX64.EFI` |
| `ROOT_PART` | — | Partición raíz, solo para el contexto `manual` |
| `EFI_PART` | — | Forzar la ESP cuando hay ambigüedad |

## Notas

- `~/.config/caelestia` se **copia**, no se stowea: `caelestia update` reemplaza symlinks por archivos reales.
- Los archivos existentes se respaldan como `*.bak` antes de stowear.
- `00-bootloader.sh` es idempotente: correrlo dos veces no duplica líneas ni entradas.
