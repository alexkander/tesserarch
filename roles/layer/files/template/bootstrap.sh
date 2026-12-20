#!/usr/bin/env bash
set -euo pipefail

layer_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

info() { printf '==> %s\n' "$1"; }
die()  { printf '==> %s\n' "$1" >&2; exit 1; }

[[ $EUID -ne 0 ]] || die "Run this as your normal user, not as root."

if ! pacman -Q ansible >/dev/null 2>&1; then
  info "Installing Ansible (upgrades the system first)"
  # -Sy without -u would leave a partial upgrade, which Arch does not support.
  sudo pacman -Syu --needed --noconfirm ansible
fi

become_args=(--ask-become-pass)
if sudo -n -l 2>/dev/null | grep -qE 'NOPASSWD:[[:space:]]*ALL[[:space:]]*$'; then
  become_args=()
fi

machine_vars="${XDG_CONFIG_HOME:-$HOME/.config}/tesserarch/vars.yml"
machine_modules="${XDG_CONFIG_HOME:-$HOME/.config}/tesserarch/modules.yml"
machine_args=()
[[ ! -f $machine_vars ]] || machine_args+=(--extra-vars "@$machine_vars")
[[ ! -f $machine_modules ]] || machine_args+=(--extra-vars "@$machine_modules")

cd -- "$layer_dir"
if [[ -n ${TESSERARCH_DIR:-} ]]; then
  info "Using tesserarch from $TESSERARCH_DIR"
  ansible-galaxy collection install --force --no-deps -p .collections "$TESSERARCH_DIR" >/dev/null
else
  ansible-galaxy collection install --force --no-deps -p .collections -r requirements.yml >/dev/null
fi
exec ansible-playbook site.yml "${become_args[@]}" "${machine_args[@]}" "$@"
