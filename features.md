## Primeros pasos
- Instalar todo el sistema base con arch install (posiblemente sea necesario instalar Hyprland)

## Paquetes adicionales (pacman)
- git
- tree
- fastfetch
- micro
- base-devel
- reflector
- os-prober
- ntfs-3g
- sof-firmware
- zsh
- stow
- wl-clipboard
- btop
- obs-studio
- vlc
- discord
- gnome-desktop-4
- python-cairo
- yt-dlp

## Configurar zsh

```bash
sudo pacman -Syu --needed zsh

sudo chsh -s /usr/bin/zsh "$USER"
```

## Configurar mirrors

```bash
sudo pacman -Syu reflector

sudo reflector --protocol https --latest 20 --age 12 --sort rate --save /etc/pacman.d/mirrorlist
```

## Instalar yay

```sh
sudo pacman -Syu --needed base-devel git

cd /tmp
git clone https://aur.archlinux.org/yay-bin.git
cd yay-bin
makepkg -si
cd ~
rm -rf /tmp/yay-bin
```

## Paquetes aur

- visual-studio-code-bin
- spotify
- zen-browser-bin
- cmatrix

## Instalar caelestia

```bash
sudo pacman -Syu --needed hyprland

yay -S caelestia-cli
caelestia install
```

- no hacer .bak del .config
- complementos -> spotify, discord, zen, uwsm

### Caelestia output

``txt
: All done! Caelestia has been installed.
:: A few things to finish up:
::   - A reboot is recommended for all changes to take effect
::   - Edit `~/.config/caelestia/hypr-vars.lua` to set default apps, keybinds and much more
::   - Edit `~/.config/caelestia/hypr-user.lua` to set your monitor layout and other Hyprland configs
::   - Run `caelestia update` later to pull in the latest changes
:: Enjoy! For support (or to just hang out), join our Discord server: https://caelestiashell.com/discord
````

## Instalar Hyprmod

```bash
yay -S hyprmod
```

- toquetear un par de cosas

## Caelestia

- toquetear un par de cosas de caelestia

## Carpetas por defecto

- ~/Pictures/Wallpapers
- ~/Pictures/Screenshots

- ~/Projects/Python
- ~/Projects/Node
- ~/Projects/Java
- ~/Projects/Rust
- ~/Projects/Php
- ~/Projects/Cpp
- ~/Projects/Csharp
- ~/Projects/Others

- ~/.ssh # mkdir -p ~/.ssh && chmod 700 ~/.ssh

## Sincronizar dotfiles

### Con stow queda bien
- Cambiar las aplicaciones por defecto
