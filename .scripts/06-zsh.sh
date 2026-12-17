#!/usr/bin/env bash

set -euo pipefail

# zsh + plugins come from pacman.txt, oh-my-zsh/p10k from aur.txt.
# This step only guarantees they exist and sets zsh as the login shell.
missing_pacman=()
for pkg in zsh zsh-autosuggestions zsh-syntax-highlighting; do
    pacman -Q "$pkg" >/dev/null 2>&1 || missing_pacman+=("$pkg")
done
if (( ${#missing_pacman[@]} > 0 )); then
    sudo pacman -S --needed --noconfirm "${missing_pacman[@]}"
fi

missing_aur=()
for pkg in oh-my-zsh-git zsh-theme-powerlevel10k; do
    pacman -Q "$pkg" >/dev/null 2>&1 || missing_aur+=("$pkg")
done
if (( ${#missing_aur[@]} > 0 )); then
    yay -S --needed --noconfirm \
        --answerclean None --answerdiff None --answeredit None --answerupgrade None \
        "${missing_aur[@]}"
fi

ZSH_PATH="$(command -v zsh)"
CURRENT_SHELL="$(getent passwd "$USER" | cut -d: -f7)"

if [[ "$CURRENT_SHELL" != "$ZSH_PATH" ]]; then
    sudo chsh -s "$ZSH_PATH" "$USER"
fi
