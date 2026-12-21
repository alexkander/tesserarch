#!/usr/bin/env bash
set -euo pipefail

vm_dir="${VM_DIR:-$HOME/.local/share/tesserarch-vm}"
disk="$vm_dir/arch.qcow2"
nvram="$vm_dir/OVMF_VARS.fd"
qmp_sock="$vm_dir/qmp.sock"
base_disk="$vm_dir/base.qcow2"
base_nvram="$vm_dir/base-vars.fd"
test_disk="$vm_dir/test.qcow2"
test_nvram="$vm_dir/test-vars.fd"
repo="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
ovmf_code=/usr/share/edk2/x64/OVMF_CODE.4m.fd
ovmf_vars=/usr/share/edk2/x64/OVMF_VARS.4m.fd
mirror="${VM_MIRROR:-https://geo.mirror.pkgbuild.com/iso/latest}"

cpus="${VM_CPUS:-4}"
memory="${VM_RAM:-6G}"
disk_size="${VM_DISK:-40G}"
ssh_port="${VM_SSH_PORT:-2223}"
http_port="${VM_HTTP_PORT:-8765}"
ssh_key="${VM_SSH_KEY:-$HOME/.ssh/tesserarch-vm}"
vm_user="${VM_USER:-arch}"
cpu_model="${VM_CPU_MODEL:-}"

die() { printf '==> %s\n' "$1" >&2; exit 1; }
info() { printf '==> %s\n' "$1"; }

need_qemu() {
  command -v qemu-system-x86_64 >/dev/null || die "QEMU missing: sudo pacman -S --needed qemu-desktop edk2-ovmf"
  [[ -f $ovmf_code ]] || die "UEFI firmware missing: sudo pacman -S --needed edk2-ovmf"
}

pick_cpu_model() {
  [[ -n $cpu_model ]] && return
  cpu_model=host
  if journalctl -k -b 0 --no-pager 2>/dev/null | grep -E 'TSC unstable|TSC found unstable' >/dev/null; then
    # With an unstable host TSC the guest hangs in HLT on kvmclock and the TSC-deadline timer.
    cpu_model=host,-kvmclock,-tsc-deadline
    info "Host TSC is unstable: using -cpu $cpu_model (override with VM_CPU_MODEL)"
  fi
}

need_stopped() {
  if pgrep -f '^qemu-system-x86_64 -name tesserarch' >/dev/null; then
    die "A VM is already running. Power it off from inside first (sudo poweroff)."
  fi
}

mark_running() {
  basename -- "$disk" .qcow2 > "$vm_dir/running"
}

password_hash() {
  local pw="${VM_USER_PASSWORD:-}"
  if [[ -z $pw && -f $repo/.env ]]; then
    pw="$(sed -n 's/^VM_USER_PASSWORD=//p' "$repo/.env" | tail -n 1)"
  fi
  if [[ -z $pw ]]; then
    read -rsp "Password for $vm_user in the base: " pw; echo >&2
  fi
  [[ -n $pw ]] || die "Empty password"
  printf '%s' "$pw" | openssl passwd -6 -stdin
}

latest_iso() {
  local isos=("$vm_dir"/archlinux-*-x86_64.iso)
  [[ -e ${isos[0]} ]] || return 1
  printf '%s\n' "${isos[@]}" | sort | tail -n 1
}

qemu_args() {
  pick_cpu_model
  qemu=(
    qemu-system-x86_64
    -name tesserarch
    -enable-kvm
    -cpu "$cpu_model"
    -machine q35
    -smp "$cpus"
    -m "$memory"
    -drive "if=pflash,format=raw,readonly=on,file=$ovmf_code"
    -drive "if=pflash,format=raw,file=$nvram"
    -drive "file=$disk,if=none,id=hd0,discard=unmap"
    -device virtio-blk-pci,drive=hd0,bootindex=1
    -netdev "user,id=net0,hostfwd=tcp:127.0.0.1:${ssh_port}-:22"
    -device virtio-net,netdev=net0
    -device qemu-xhci
    -device usb-tablet
    -qmp "unix:$qmp_sock,server=on,wait=off"
    -audiodev pipewire,id=snd0
    -device intel-hda
    -device hda-duplex,audiodev=snd0
  )
}

gfx_args() {
  case "$1" in
    plain)  gfx=(-device virtio-vga -display gtk,grab-on-hover=on) ;;
    sdl-gl) gfx=(-device virtio-vga-gl -display sdl,gl=on) ;;
    # GTK with gl=on flickers under a Wayland host compositor.
    gtk-gl) gfx=(-device virtio-vga-gl -display gtk,gl=on,grab-on-hover=on) ;;
    *) die "Unknown VM_GFX '$1' (plain, sdl-gl, gtk-gl)" ;;
  esac
}

case "${1:-}" in
  fetch)
    command -v curl >/dev/null || die "curl missing"
    mkdir -p "$vm_dir"
    curl -fsSL -o "$vm_dir/sha256sums.txt" "$mirror/sha256sums.txt"
    name="$(grep -oE 'archlinux-[0-9.]+-x86_64\.iso' "$vm_dir/sha256sums.txt" | head -n 1)"
    [[ -n $name ]] || die "No ISO listed in $mirror/sha256sums.txt"
    info "Fetching $name"
    curl -fL --retry 3 -C - -o "$vm_dir/$name" "$mirror/$name"
    (cd "$vm_dir" && grep " $name\$" sha256sums.txt | sha256sum -c -)
    ;;
  install)
    need_qemu
    iso="$(latest_iso)" || die "No ISO in $vm_dir. Run: $0 fetch"
    [[ -f $disk ]] || qemu-img create -f qcow2 "$disk" "$disk_size" >/dev/null
    [[ -f $nvram ]] || cp "$ovmf_vars" "$nvram"
    qemu_args; gfx_args "${VM_GFX:-plain}"
    # bootindex, not -boot d: OVMF ignores -boot d once the installed system has its own boot entry.
    exec "${qemu[@]}" "${gfx[@]}" \
      -drive "file=$iso,if=none,id=cd0,media=cdrom,readonly=on" \
      -device ide-cd,drive=cd0,bootindex=0
    ;;
  boot)
    need_qemu; need_stopped
    [[ -f $disk ]] || die "No disk yet. Run: $0 install"
    qemu_args; gfx_args "${VM_GFX:-sdl-gl}"
    mark_running
    exec "${qemu[@]}" "${gfx[@]}"
    ;;
  base)
    need_qemu; need_stopped
    command -v bsdtar >/dev/null || die "bsdtar missing: sudo pacman -S --needed libarchive"
    iso="$(latest_iso)" || die "No ISO in $vm_dir. Run: $0 fetch"
    [[ -f $ssh_key.pub ]] || die "No SSH key. Run: ssh-keygen -t ed25519 -N '' -C tesserarch-vm -f $ssh_key"
    if [[ -e $base_disk ]]; then
      [[ ${2:-} == --rebuild ]] || die "The base exists. Rebuild it (and drop the overlay) with: $0 base --rebuild"
      rm -f -- "$base_disk" "$base_nvram" "$test_disk" "$test_nvram" "$HOME/.ssh/known_hosts.tesserarch-vm-test"
    fi
    hash="$(password_hash)"

    srv="$(mktemp -d)"
    trap 'kill "${qemu_pid:-}" "${http_pid:-}" 2>/dev/null; rm -rf -- "$srv" "$base_disk.part" "$base_nvram.part"' EXIT
    trap 'exit 130' INT TERM
    cp "$repo/vm/base/autoinstall.sh" "$repo/vm/base/archinstall.json" "$srv/"
    cp "$ssh_key.pub" "$srv/tesserarch-vm.pub"
    tar -C "$repo" -cf "$srv/repo.tar" --exclude=.git --exclude=.env .
    jq -n --arg u "$vm_user" --arg h "$hash" \
      '{users: [{username: $u, enc_password: $h, sudo: true, groups: []}]}' > "$srv/creds.json"
    bsdtar -xf "$iso" -C "$srv" arch/boot/x86_64/vmlinuz-linux arch/boot/x86_64/initramfs-linux.img
    iso_opts="$(bsdtar -xOf "$iso" loader/entries/01-archiso-linux.conf | sed -n 's/^options[[:space:]]*//p')"
    python3 -I -m http.server "$http_port" --bind 127.0.0.1 --directory "$srv" 2> "$srv/http.log" &
    http_pid=$!

    qemu-img create -f qcow2 "$base_disk.part" "$disk_size" >/dev/null
    cp "$ovmf_vars" "$base_nvram.part"
    disk="$base_disk.part"; nvram="$base_nvram.part"
    qemu_args; gfx_args plain
    info "Installing the base; the QEMU window shows progress and closes when it is done."
    "${qemu[@]}" "${gfx[@]}" \
      -drive "file=$iso,if=none,id=cd0,media=cdrom,readonly=on" \
      -device ide-cd,drive=cd0 \
      -kernel "$srv/arch/boot/x86_64/vmlinuz-linux" \
      -initrd "$srv/arch/boot/x86_64/initramfs-linux.img" \
      -append "$iso_opts script=http://10.0.2.2:$http_port/autoinstall.sh" &
    qemu_pid=$!

    deadline=$(( SECONDS + ${VM_BASE_TIMEOUT:-1800} ))
    warned=false
    while kill -0 "$qemu_pid" 2>/dev/null; do
      if ! $warned && grep -q 'GET /status/failed' "$srv/http.log"; then
        info "The install FAILED: read the error in the QEMU window, then close it."
        warned=true
      fi
      if (( SECONDS > deadline )); then
        info "No result after ${VM_BASE_TIMEOUT:-1800}s; stopping the VM."
        kill "$qemu_pid"
        break
      fi
      sleep 2
    done
    wait "$qemu_pid" 2>/dev/null || true

    if grep -q 'GET /status/ok' "$srv/http.log"; then
      chmod a-w "$base_disk.part" "$base_nvram.part"
      mv -- "$base_disk.part" "$base_disk"
      mv -- "$base_nvram.part" "$base_nvram"
      info "Base ready (read-only): $base_disk. Start a test with: $0 fresh"
    else
      die "The base install did not finish (no success report). Run it again and watch the QEMU window."
    fi
    ;;
  fresh)
    need_qemu; need_stopped
    [[ -f $base_disk ]] || die "No base yet. Run: $0 base"
    if [[ ${2:-} != --keep || ! -f $test_disk ]]; then
      rm -f -- "$test_disk" "$test_nvram"
      qemu-img create -f qcow2 -b "$base_disk" -F qcow2 "$test_disk" >/dev/null
      cp "$base_nvram" "$test_nvram"
      chmod u+w "$test_nvram"
      info "New overlay on the clean base: $test_disk"
    fi
    disk="$test_disk"; nvram="$test_nvram"
    qemu_args; gfx_args "${VM_GFX:-sdl-gl}"
    mark_running
    exec "${qemu[@]}" "${gfx[@]}"
    ;;
  ssh)
    shift
    running="$(cat "$vm_dir/running" 2>/dev/null || echo arch)"
    known="$HOME/.ssh/known_hosts.tesserarch-vm"
    [[ $running == arch ]] || known="$known-$running"
    exec ssh -i "$ssh_key" -p "$ssh_port" \
      -o UserKnownHostsFile="$known" \
      -o StrictHostKeyChecking=accept-new \
      "$vm_user@localhost" "$@"
    ;;
  destroy)
    rm -f -- "$disk" "$nvram"
    info "Disk and UEFI vars removed; ISO and base kept."
    ;;
  *)
    cat <<'USAGE'
QEMU/KVM guest for trying plain Arch + Hyprland built from scratch.

  vm/vm.sh fetch     download the latest Arch ISO and verify its checksum
  vm/vm.sh install   create the disk (first time) and boot the Arch ISO
  vm/vm.sh boot      boot the installed system from the disk
  vm/vm.sh base      build the clean base (unattended archinstall; --rebuild to redo it)
  vm/vm.sh fresh     boot a new throwaway overlay on the clean base (--keep: reuse the last one)
  vm/vm.sh ssh       open a shell in the guest (after vm/guest-setup.sh)
  vm/vm.sh destroy   delete the disk and UEFI vars (keeps the ISO and the base)

VM_DIR (default ~/.local/share/tesserarch-vm) holds the ISO, disks and NVRAM;
none of it belongs in git. VM_GFX=plain|sdl-gl|gtk-gl overrides graphics.
The base needs the arch user's password: VM_USER_PASSWORD, the repo's .env, or a prompt.
VM_CPU_MODEL overrides -cpu (default: host, minus the TSC clocks if the host TSC is unstable).
USAGE
    ;;
esac
