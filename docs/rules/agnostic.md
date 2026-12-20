# Agnostic: any machine, any owner, any system

## Any machine, any owner

The repository must provision any Arch machine without knowing which one it is, and nothing in it
may describe one machine, one person or one network:

- **Detect, don't name.** What depends on the hardware (drivers, battery, audio outputs, monitors,
  time zone) is found at run time, never written for a known device.
- **A machine's own settings live outside the clone**: Ansible variables in
  `~/.config/tesserarch/vars.yml`, state where the command that uses it keeps it.
  A role reads them through a variable whose default in `defaults/main.yml` works on any machine.
- **No personal data**: no user names, home paths, hostnames, addresses, MACs, domains or names of
  the owner's other machines and repositories, in code, defaults or docs. Examples use generic
  values such as `192.168.1.10`, `nas` or `home.example.org`.
- **Nothing of one person either.** This repository is the base every layer builds on: a role's
  defaults hold what suits anyone, and a person's own choices (apps and settings) belong in their
  layer, through the variables the roles offer.

Before calling a change done, check it would work unchanged on a machine nobody has seen.

## Any base system, any compositor

tesserarch runs on Arch Linux with Hyprland today, but only a thin part of it may know that. Every
other piece works unchanged on another distribution or another Wayland compositor:

- **Standards first.** Where a standard exists, use it instead of the tool behind it: freedesktop
  (XDG directories, `.desktop` files, `mimeapps.list`, D-Bus notifications), Wayland protocols
  (layer-shell, idle, session lock), systemd, NetworkManager, PipeWire, UPower, BlueZ.
- **The distribution in one place.** Package names, `pacman`, the AUR and anything else only Arch
  has live in the roles' package lists and package tasks. A command or a panel that has to reach the
  package manager does it through one module of its own, never with `pacman` scattered in its code.
- **The compositor in one place.** Hyprland's configuration, its bindings and its window rules are
  the only files that speak Hyprland. A panel gets the focused screen, the workspaces or a dispatch
  through one Quickshell component that wraps the compositor (`Compositor.qml`), and a command
  through one helper (`~/.local/lib/tess/helpers/compositor`), never with `Hyprland.*` or `hyprctl` in
  its own code.
- **Named after what it binds.** A file that cannot be generic says so in its name (`hyprland.lua`,
  `pacman.yml`), so replacing the system or the compositor means replacing those files only.
- **A piece split by compositor.** A role whose piece needs a compositor's own tools (a lock screen,
  an idle daemon, a night light) keeps what is generic in `tasks/main.yml` and the compositor's
  part in `tasks/<compositor>.yml`, which `main.yml` includes. Supporting another compositor adds a
  sibling file beside it; nothing else in the role changes. Every such part is listed in
  [docs/compositors.md](../compositors.md).

Before calling a change done, check which of its lines would break on another distribution or
compositor, and that each of them sits in one of those places.
