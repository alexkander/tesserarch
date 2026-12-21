# Changelog

All notable changes to tesserarch. Versions follow [Semantic Versioning](https://semver.org/): a
layer pins a version, and a major version tells it the release needs something from it.

## Unreleased

## 0.4.0 - 2026-12-21

- `tess git identity` no longer adds the machine to `user.name`, nor does `tess git rule add`;
  `--machine` is gone. Run `tess git identity --yes` once to drop it from a name set before.

## 0.3.0 - 2026-12-21

- A bar plugin can put its own indicator in the bar, through a `barItem` component.

## 0.2.3 - 2026-12-21

- A run stops before changing anything unless `/` is Btrfs and Limine is installed.
- The README says what tesserarch needs, what it changes outside the home, and how to update,
  recover from a failed run and remove it; `docs/layers.md` how to publish a layer and switch a
  machine to it. `docs/rules/` gains how to test a change and how to release.
- New layers ignore `.env`, VPN profiles and keys.
- `--check` runs through the `sync` module.
- The clipboard and notifications panels, the clocks and `tess backup` follow `XDG_STATE_HOME` and
  `XDG_CONFIG_HOME`.
- Turning `docker` off no longer deletes `/usr/local/share/tess` as a whole.
- mise tools such as `npm:<package>` are no longer installed again every run.
- Turning `nfs`, `sync`, `tailnet` or `vpn` off removes the dependencies only they brought.
- The Syncthing and tunnels panels look for their modules every five minutes when absent.
- Licences: the wallpapers' CC BY 4.0 is declared in `galaxy.yml`, and the credits and notices are
  completed.

## 0.2.2 - 2026-12-21

- **A firewall**, the new core `firewall` role: ufw refuses incoming connections unless a rule lets
  them in. The `sync` module opens Syncthing's ports, SSH stays reachable where sshd is enabled, and
  `firewall_allowed` opens a machine's own.
- Docker publishes containers' ports on `127.0.0.1` unless a compose file names another address.
- The AUR builds' passwordless pacman grant cannot outlive its run: a run removes a leftover one
  first, and systemd-tmpfiles removes it at every boot.
- NFS shares added from now on mount `nosuid,nodev`; `/etc/fstab` is replaced in one step.
- The AWS VPN Client package is downloaded and extracted where only root can write.
- `dns-up` passes on only addresses as the DNS servers a VPN pushes.
- One-off rescue and debug words of a boot (`systemd.debug-shell`, `init=`, `rd.break`…) are left
  out of new boot entries.
- `tess` runs only commands inside its own directory.
- Panels show names from outside (Bluetooth devices, Wi-Fi networks, places) as plain text, and the
  news panel opens only `https` links.
- `tess secrets restore` writes a secret with its final mode from the start, never through a link.
- The test VM forwards its SSH port on localhost only.
- `docs/thermal-tests.md` closes the RAPL energy counter again after a run.
- `docs/layers.md` suggests pinning the base by commit.

## 0.2.1 - 2026-12-21

- A machine without an NVIDIA GPU no longer stops at the `hardware` role.
- Turning the `aws` module off removes only the AWS CLI, not `libnotify`, which the base needs.
- The Bluetooth panel works: its helper is installed, as `tess bluetooth`.
- A layer's commands in `.local/lib/tess/` are executable, and replaced commands leave no
  `tess.<pid>.<date>~` copies on the PATH.
- `tess module` keeps the previous choice when the module's role fails, instead of leaving one every
  later run stops on.
- A run warns about installed modules that neither the base nor the layer offers any more.
- The playbook comes in three parts, `begin`, `desktop` and `finish`, so a layer's own roles run
  inside the run's snapshot pair; `site` still imports all three.

## 0.2.0 - 2026-12-21

- **Breaking:** the `qmk` module, `tess keyboard` and the keyboard layout panel leave the base. A
  layer that used them brings its own role and panel; `qmk_boards` does nothing any more. On a machine
  whose layer does not, the module stays installed: `~/qmk_firmware`, `~/.local/lib/tess/keyboard`,
  `~/.config/hypr/modules/qmk.lua`, `~/.config/tesserarch/keyboards.json`, the QMK CLI settings
  (`qmk config user.qmk_home=None user.overlay_dir=None`), keymap-drawer (`uv tool uninstall
  keymap-drawer`) and the `qmk` package are left to remove by hand.
- The bar loads a layer's own panels from `~/.config/quickshell/plugins/`.

## 0.1.1 - 2026-12-21

- `tess module` starts from the modules the last run kept installed: on a machine without its own
  choice it listed the layer's modules as off, and enabling or disabling one removed the rest.
- The `keyring` role creates `~/.vscode` when VS Code was just installed and has never started.

## 0.1.0 - 2026-12-20

- The collection `alexkander.tesserarch` and its bootstrap: Ansible installed, the collection
  installed from the clone, the playbook run against this machine.
- Packages from the official repositories, and from the AUR through yay; a layer adds its own,
  and chooses the app that opens each file type.
- The firmware, microcode and GPU drivers the machine's devices need, NVIDIA's included.
- Restore points: snapper snapshots of `/` before and after every package transaction and every run,
  hourly ones, all bootable from Limine's menu.
- The desktop: Hyprland with its window, workspace, group and copy-and-paste keys, Alacritty, and
  the dotfiles, which a layer extends with overlay directories.
- Boot and login: Plymouth's splash with tesserarch's logo, which also asks for the disk's passphrase, and ReGreet's login
  screen through greetd, with autologin as an option.
- The Catppuccin theme, dark or light, from one palette a layer can change.
- A bar on every screen, drawn by Quickshell: the workspaces and the clock.
- Wallpapers, drawn by Quickshell with a fade, and a key for the next one.
- An app launcher that also lists and runs every keybinding, a menu with the system's actions, and
  the logo in the bar to open the launcher.
- Notifications: pop-ups, a history behind the bar's bell and do not disturb.
- Sound through PipeWire, the media and brightness keys, and an indicator of the level they set.
- An audio panel, and sound that moves to a screen's speakers while one is plugged in.
- `tess`, the command each role adds its own subcommands to.
- A network panel, through NetworkManager.
- A battery and power panel, with power profiles and a charge limit where the firmware allows one.
- A Bluetooth panel, through BlueZ.
- A calendar with clocks for other time zones, one of them in the bar.
- Nautilus as the file manager, with hidden files and every thumbnail shown.
- A git identity a layer suggests to a new machine.
- The weather from Open-Meteo, in the bar and a panel: the `weather` module, on until a machine
  turns it off with `tess module disable weather`.
- A lock screen, a screensaver, idle steps that lock and suspend, and a night light, in one panel.
- A system monitor: gauges in the bar, which a layer may hide, and a panel.
- A clipboard history of texts and images, without the secrets password managers mark.
- Screenshots copied as image and path, a colour picker and screen recordings.
- A displays panel: layout, power, resolution and scale, kept per display model.
- System updates: an icon in the bar, a panel with the updates and Arch news, and an update run in a terminal.
- GNOME Keyring, opened by the login password.
- git set for a linear history, `tess git` for the machine's identity and `tess ssh-key` for one key per destination.
- `recent_files_remember: false` turns off the recent-files history of GTK apps and LibreOffice.
- Optional modules: `tess module` adds or removes one, and each machine keeps its own choice.
- `tess backup`: this machine's own state to a USB drive, encrypted with age, and back.
- `tess secrets`: a folder's unversioned secrets carried to another machine, encrypted with age.
- The `tmux` module: tmux with sessions that survive a reboot, and `tess tmux`.
- The `tailnet` module: Tailscale with its subnet routes off on the home network, `tess tailnet`
  and the bar's shield and panel.
- The `vpn` module: OpenVPN profiles by name, AWS Client VPN's SAML ones too, and `tess vpn`.
- The `nfs` module: NAS shares mounted on first access, with `tess nfs`.
- The `sync` module: Syncthing folders and devices with `tess sync`, and their panel.
- The `aws` module: the AWS CLI and a panel to log in to the SSO profiles.
- `tess layer new`, which starts a layer pinned to the base's release, and a guide to what a layer
  holds, `docs/layers.md`.
- The logo, the wordmark and the icons, in `assets/logo/`.
- `tools/thermal-test`, to measure and compare how a machine cools under load.
- `vm/`, to try the base in a QEMU/KVM virtual machine from a clean, unattended Arch install.
- The `qmk` module: build, flash, draw and show the QMK keyboards a layer declares.
- The `compose_key` module: `Shift + Caps Lock` as Compose, with Omarchy's emoji sequences.
- The `mise` module: mise, its shims on the `PATH`, and the tools a layer lists.
- Developer tool modules: `python`, `ansible`, `kubernetes`, `opentofu`, `opencode` and `rclone`.
- The `docker` module: Docker in its own subvolume, predefined local services, `tess services`, `tess volumes` and their panel.
