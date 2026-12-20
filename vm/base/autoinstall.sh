#!/usr/bin/env bash
set -uo pipefail

srv="$(sed -n 's/.*script=\([^ ]*\).*/\1/p' /proc/cmdline)"
srv="${srv%/*}"
work=/root/base
mkdir -p "$work"

report() { curl -fsS -o /dev/null "$srv/status/$1" || true; }
fail() {
  printf '\n==> FAILED: %s\n' "$1"
  report failed
  exit 1
}

for _ in $(seq 30); do curl -fsS -o /dev/null "$srv/archinstall.json" && break; sleep 2; done

curl -fsS -o "$work/archinstall.json" "$srv/archinstall.json" || fail "cannot fetch archinstall.json"
curl -fsS -o "$work/creds.json" "$srv/creds.json" || fail "cannot fetch creds.json"
curl -fsS -o "$work/key.pub" "$srv/tesserarch-vm.pub" || fail "cannot fetch the public key"
curl -fsS "$srv/repo.tar" | tar -x -C "$work" --one-top-level=repo || fail "cannot fetch repo.tar"

disk_mib=$(( $(blockdev --getsize64 /dev/vda) / 1024 / 1024 ))
# The last 1 MiB stays free for the backup GPT.
sed -i "s/\"@ROOT_MIB@\"/$(( disk_mib - 1025 - 1 ))/" "$work/archinstall.json"

archinstall --config "$work/archinstall.json" --creds "$work/creds.json" --silent \
  || fail "archinstall exited with $?"

umount -R /mnt 2>/dev/null
mount -o subvol=@ /dev/vda2 /mnt || fail "cannot mount the installed root"
"$work/repo/vm/guest-setup.sh" --root /mnt "$(cat "$work/key.pub")" || fail "guest-setup.sh failed"
# Host keys are made in the base so every overlay shares them.
arch-chroot /mnt ssh-keygen -A || fail "cannot generate SSH host keys"
umount -R /mnt || fail "cannot unmount /mnt"

report ok
poweroff
