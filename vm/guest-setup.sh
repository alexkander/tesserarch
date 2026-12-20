#!/usr/bin/env bash
set -euo pipefail

root=/
user=arch
while [[ $# -gt 0 ]]; do
  case "$1" in
    --root) root="$2"; shift 2 ;;
    --user) user="$2"; shift 2 ;;
    *) break ;;
  esac
done
key="${1:-$(cat)}"
[[ $key == ssh-* ]] || { echo "Expected an SSH public key" >&2; exit 1; }
[[ $EUID -eq 0 ]] || { echo "Run as root" >&2; exit 1; }

in_root() {
  if [[ $root == / ]]; then "$@"; else arch-chroot "$root" "$@"; fi
}

# /home is its own Btrfs subvolume: a key written before mounting it would end up hidden under the mount.
if [[ $root != / ]] && ! mountpoint -q "$root/home"; then
  dev="$(findmnt -no SOURCE "$root" | sed 's/\[.*//')"
  mount -o subvol=@home "$dev" "$root/home"
fi

in_root pacman -S --needed --noconfirm openssh
in_root systemctl enable sshd

home="$root/home/$user"
install -d -m 700 "$home/.ssh"
grep -qxF "$key" "$home/.ssh/authorized_keys" 2>/dev/null || printf '%s\n' "$key" >> "$home/.ssh/authorized_keys"
chmod 600 "$home/.ssh/authorized_keys"
in_root chown -R "$user:$user" "/home/$user/.ssh"

printf '%s ALL=(ALL) NOPASSWD: ALL\n' "$user" > "$root/etc/sudoers.d/90-vm-nopasswd"
chmod 440 "$root/etc/sudoers.d/90-vm-nopasswd"
in_root visudo -c >/dev/null

install -d "$root/etc/systemd/system/getty@tty1.service.d"
cat > "$root/etc/systemd/system/getty@tty1.service.d/autologin.conf" <<EOF
[Service]
ExecStart=
ExecStart=-/sbin/agetty -o '-p -f -- \\\\u' --noclear --autologin $user %I \$TERM
EOF

sync
echo "==> Guest ready: sshd enabled, key authorized, autologin on tty1."
