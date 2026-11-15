#!/usr/bin/env bash

set -euo pipefail

# TODO:  interactive wizard
CONFIG_FILE="${CONFIG_FILE:-/tmp/hyromy-dotfiles.env}"
printf 'START_SUDO=true\n' > "$CONFIG_FILE"
