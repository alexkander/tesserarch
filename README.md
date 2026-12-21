# tesserarch

<p align="center"><img src="assets/logo/tesserarch-logo.svg" alt="tesserarch" width="160"></p>

A desktop built from scratch on plain Arch Linux with Hyprland and Quickshell, installing only what
is actually used, published as an Ansible collection that your own desktop builds on.

*Tessera* is a tile of a mosaic: tesserarch is a common base on which everyone sets their own
pieces. This repository is the base. Your desktop is a **layer**, a small repository of your own
that pins a release of the base and adds your own choices. The base never holds anything of one
person, and your layer never has to merge the base's history.

It is built one piece at a time, each one usable on its own.

## Quickstart

On a minimal Arch install (archinstall's **Minimal** profile, Btrfs with its default subvolumes, the
Limine boot loader), as the everyday user with sudo:

```bash
sudo pacman -S --needed git
git clone https://github.com/alexkander/tesserarch.git ~/repositories/tesserarch
cd ~/repositories/tesserarch
./bootstrap.sh
```

`bootstrap.sh` installs Ansible, installs the collection from the clone and runs `site.yml`. Every
later run can go through the same script with Ansible's own options, such as `--check --diff` to
show what a run would change without changing anything.

To try the light theme without changing any setting, run it with the other name, then log in again:

```bash
./bootstrap.sh -e theme_name=catppuccin-latte
```

Settings for one machine alone go in `~/.config/tesserarch/vars.yml`, outside every repository;
`bootstrap.sh` passes it to every run. To keep your own choices in a repository rather than on each
machine, make a layer ([docs/layers.md](docs/layers.md)).

### Requirements

- Arch Linux, with the root filesystem on Btrfs in archinstall's default subvolumes (`@`, `@home`,
  `@log`, `@pkg`) and the Limine boot loader. A run checks both first and stops, changing nothing,
  when either is missing: the restore points are Btrfs snapshots booted from Limine.
- An everyday user with sudo; `bootstrap.sh` asks for its password once per run, unless sudo needs
  none.
- A network connection: everything comes from Arch's repositories, the AUR and a few pinned
  downloads. The first run builds several AUR packages and takes a while.
- Optional: disk encryption (LUKS) and an NVIDIA GPU are detected and handled; neither is needed.

`tess`, once a run has finished, lists the commands the roles installed; `tess <name> --help`
explains each.

### What it changes on your machine

The first run upgrades the whole system (`pacman -Syu`) before installing Ansible. After that a run
changes, outside your home:

| Where | What |
| --- | --- |
| Boot | `/etc/mkinitcpio.conf` hooks (Plymouth, snapshots), `/etc/kernel/cmdline` (`quiet splash`), Limine's entries with the snapshots, the Plymouth theme |
| Login | greetd with ReGreet replaces the console login on tty1; GNOME Keyring added to `/etc/pam.d/` so the login unlocks it |
| Snapshots | snapper's `root` configuration, its timers, and a pre/post pair around every pacman transaction and every run |
| Privileges | `/etc/sudoers.d/` and udev rules for the battery charge limit where there is a battery; a passwordless pacman grant only while AUR packages build |
| Network | ufw on, refusing incoming connections; NetworkManager; with the modules, Tailscale, OpenVPN, NFS and Docker settings under `/etc` |
| Packages | everything the roles choose, from Arch and the AUR |

And in your home: the dotfiles under `~/.config` and `~/.local` (a file that differed is kept
beside it with a dated name), `git config --global` settings (`pull.rebase`, `merge.ff only`,
`init.defaultBranch main`, `core.editor nano`, and an identity if a layer suggests one), and the
state of `tess` in `~/.local/state`.

`./bootstrap.sh --check --diff` shows what a run would change without changing it.

## What it sets up today

| Piece | Choice | Key |
| --- | --- | --- |
| Drivers | found by the bootstrap from the PCI graphics controllers and the CPU, nothing to choose: firmware (`linux-firmware`, `sof-firmware`), the CPU's microcode, Mesa's Vulkan and video drivers for Intel or AMD, and for an NVIDIA GPU from Turing on the open driver (`nvidia-open`, or `nvidia-open-dkms` with the headers when another kernel is installed) with its video decoding. On a laptop where NVIDIA is not the only GPU, the integrated one keeps driving the desktop | — |
| Boot and login | Plymouth's splash with tesserarch's logo, which also asks for the disk's passphrase; then ReGreet's login screen (greetd); autologin optional (see below) | — |
| Compositor | Hyprland, configured in Lua, started by the login screen | — |
| Bar | at the bottom of every screen: the five workspaces, the focused one marked and the empty ones dimmed, and the date and time | a click on a workspace goes to it |
| App launcher | a grid of the installed apps with a search field; `?` in front of the search lists the keybindings instead (all but the keys that carry their own symbol, such as volume and brightness), and `Enter` runs the selected one. The tesserarch logo at the left of the bar opens it too | `SUPER + SPACE`; `SUPER + K` for the keybindings; arrows or `Tab` move, `Enter` opens, `Esc` closes |
| Menu | apps, keybindings and the system's actions (lock, suspend, log out, reboot, shut down), searched as one list | `SUPER + ALT + SPACE`; arrows or `j`/`k` move, `→` or `Enter` opens, `←` goes back |
| Network | a panel from the bar's Wi-Fi icon: the connection, ping, traffic, IP address and gateway, the DNS provider (DHCP, Cloudflare, Google or your own), Wi-Fi on or off, the known and nearby networks, a QR code that shares the Wi-Fi, and a speed test; `tess network` does the same from a terminal | `SUPER + CTRL + N`; arrows or `h`/`j`/`k`/`l` move, `Enter` acts, `Delete` forgets a saved network |
| Battery and power | a panel from the bar's battery, shown only where there is one: the level, state and time left, the power draw, each battery's health and cycles, a chart of the charge level and the charge or discharge rate over the last hour, 6 hours, day or week from UPower's history, the power profile (power saver, balanced, performance), and, where the firmware lets Linux set it, a charge limit kept between 85 and 90 % with a switch to charge to 100 % until the next boot; `tess battery` does the same from a terminal | `SUPER + CTRL + ALT + B`; arrows or `j`/`k` move, `←`/`→` change the chart's period, `Enter` picks a profile or switches the limit |
| Bluetooth | a panel from the bar's Bluetooth icon, shown only where there is an adapter: on or off, the connected and paired devices with their battery, and the ones nearby while it is open; pairs, connects, disconnects and forgets | `SUPER + CTRL + B`; arrows or `j`/`k` move, `Enter` acts, `Delete` or `x` forgets |
| Weather (module `weather`, on by default) | current conditions, the next 12 hours and 7 days from Open-Meteo, with the chance of rain and millimetres, in the bar and a panel; a city searched in the panel, or `tess weather location set <city>`, is kept only on the machine, and without one it is the city of the time zone; only Open-Meteo is contacted | `SUPER + CTRL + ALT + W`; `/` searches a city, `r` refreshes |
| Calendar and clocks | a month calendar with ISO week numbers, opened from either clock in the bar; the arrows (or `h`/`j`/`k`/`l`) move by day and week, `PgUp`/`PgDn` by month and with `Shift` by year, `t` returns to today, `Enter` copies the selected date. Below the clock, the time in the zones added with `tess clock add <zone>`; `Tab` goes to them and `Enter` pins one in the bar, as `tess clock pin <zone>` does | `SUPER + CTRL + ALT + D` |
| Idle and lock | the bar's mug opens the idle panel: *Stay awake* (off at every login) and the minutes before a screensaver (the wallpaper and a wandering clock), the lock (hyprlock) and suspend, each of which can be turned off; suspending always locks first | `SUPER + CTRL + ALT + C` the panel; `SUPER + CTRL + L` locks; arrows or `j`/`k` move, `←`/`→` or `h`/`l` change a time, `Enter` switches *Stay awake* |
| Night light | off until turned on; in the same panel, a warmer screen (hyprsunset) between two times of day, changed by half hours, and its warmth | the idle panel; `tess night on`, `off`, `set start|end <HH:MM>`, `set temperature <kelvin>` |
| System monitor | small gauges in the bar (hidden with `bar_settings_extra: {sysmon_gauges: false}`) for CPU, memory, CPU temperature, the space on each disk and network traffic, yellow from 60 % (70 °C) and red from 85 % (90 °C); the panel adds load, swap, GPU and NVMe temperatures, fans and disk throughput. `tess sysmon` prints the same from a terminal | `SUPER + CTRL + ALT + M` |
| Clipboard history | a panel with the last 300 texts and images copied, kept across restarts and never a password a password manager marks as secret; search, paste, copy, remove | `SUPER + CTRL + V`; arrows move, `Enter` pastes, `Shift + Enter` copies, `Shift + Delete` removes, `Ctrl + Shift + Delete` twice clears |
| Screenshots | `tess capture`: drag a region, or click a window or a screen; saved to `~/Pictures/Screenshots` and copied as both the image and its path, so a terminal pastes the path; annotate it with satty from its notification | `PRINT`; `SUPER + ALT + COMMA` edits the last one |
| Colour picker and screen recording | a colour picker, and a recording of a region, window or screen to `~/Videos/Screencasts`, shown in the bar as a red dot with its time that stops it when clicked | `SUPER + PRINT`; `ALT + PRINT` starts and stops |
| Displays | a panel with the layout of several displays as pictures (extend right, left or above, mirror, laptop only, external only) and each display's power, resolution and scale; saved per display model and applied again when one is plugged in | `SUPER + CTRL + D` or the display function key; arrows or `j`/`k` move, `←`/`→` pick, `Enter` applies |
| System updates | an icon in the bar: a download arrow when updates wait, a power icon when a new kernel needs a reboot, a dimmed check otherwise; its panel lists the Arch, AUR, mise and firmware updates and the latest Arch news, updates everything in a terminal, and names the commit of the layer the machine runs | `SUPER + CTRL + U`; `tess update check`, `status`, `run` |
| Audio | a panel from the bar's speaker: the output's and the input's volume and mute, the device each uses, and each app's volume; outputs with nothing plugged in are not listed. Sound moves to a screen with speakers (HDMI or DisplayPort) when one is plugged in and back when it goes; `tess audio outputs` lists them | `SUPER + CTRL + A`; arrows or `j`/`k` move, `←`/`→` or `h`/`l` change the volume (`Shift` by 1%), `Enter` mutes or uses the device |
| Volume and brightness | the media keys change the volume, the microphone, the screen's brightness and the music, even on the lock screen, and a card near the bottom of the screen shows the level for a moment; the wheel over the bar's speaker changes the volume | the volume, mute, microphone, brightness and media keys |
| Notifications | pop-ups at the top right, a history kept across restarts behind the bar's bell, which counts the unread, and do not disturb; a critical one stays until closed and shows even in do not disturb | `SUPER + SHIFT + ALT + COMMA` for the history, where arrows or `j`/`k` move, `Enter` opens the notification's app and `Delete` or `x` removes it; `SUPER + CTRL + ALT + COMMA` for do not disturb |
| Wallpaper | the first one, an eclipse over a castle, until another is chosen, then the last one chosen; stylised versions of the author's photos (CC BY 4.0), drawn by Quickshell with a fade between them | `SUPER + CTRL + SPACE` for the next one |
| Terminal | Alacritty, slightly translucent | `SUPER + RETURN` |
| Windows | tiled, `SUPER + T` floats one, `SUPER + W` closes it, `SUPER + ESCAPE` leaves Hyprland | arrows with `SUPER` move the focus |
| Workspaces | five, and a scratchpad | `SUPER + 1`…`5`; `SUPER + SHIFT + 1`…`5` moves the window; `SUPER + S` the scratchpad |
| Window groups | windows stacked as tabs in one tile | `SUPER + G` groups or ungroups; `SUPER + ALT` + arrow moves the window into the group on that side |
| Copy and paste | the same keys in apps and terminals: Hyprland sends `Ctrl + C`/`V` to an app and `Ctrl + Shift + C`/`V` to a terminal | `SUPER + C` copy, `SUPER + V` paste, `SUPER + X` cut, `SUPER + A` select all |
| System keyring | GNOME Keyring as the place apps keep their secrets (browsers' keys, VS Code's sign-ins), unlocked by the login password | — |
| Git and SSH | git set for a linear history (`pull.rebase`, `merge.ff=only`, `main` first); `tess git identity` sets your name and email with the machine in parentheses, `tess ssh-key new <name>` one key per destination (see below) | — |
| File manager | Nautilus, opening folders, with hidden files shown, in its file chooser too, and the thumbnails of every image up to 256 MB, remote ones included | `SUPER + SHIFT + F` |
| Recent files | kept by GTK apps and LibreOffice as usual; with `recent_files_remember: false` their lists are turned off and the recorded history removed | — |
| Tmux (module `tmux`) | Omarchy's tmux keys and theme (prefix `Ctrl + Space`); sessions saved every 5 minutes by tmux-resurrect and continuum and restored when tmux starts, Claude Code as `claude --continue`; `tess tmux` attaches to the last used session, after a reboot once the restore is done | `SUPER + ALT + RETURN` |
| Runtimes (module `mise`) | [mise](https://mise.jdx.dev) for per-user runtimes and tools, such as Node or pnpm, its shims on the desktop's and a login shell's `PATH`, and the tools a layer lists in `mise_tools` installed at their latest version; the updates panel lists and updates them | — |
| Developer tools (modules `python`, `ansible`, `kubernetes`, `opentofu`, `opencode`, `rclone`) | uv and Poetry; ansible-lint; kubectl, Helm, Flux, the Kubernetes Python client and Freelens; OpenTofu; opencode; rclone for cloud storage | — |
| Local services (module `docker`) | Docker, Compose and Buildx, with images and volumes in their own Btrfs subvolume, `@docker`, out of the snapshots; Postgres, MariaDB, Mongo, Redis, RabbitMQ, pgAdmin, phpMyAdmin and Redis Insight ready to add with `tess services add`, or your own compose file; `tess volumes` backs their volumes up and restores them ([docs/local-services.md](docs/local-services.md)); a panel lists them, and the app launcher has the added web tools | `SUPER + CTRL + ALT + S`; arrows or `j`/`k` move, `Enter` adds, starts or stops the selected one, `o` opens its page |
| Backup | `tess backup`: what exists only on this machine (browser profiles, SSH, gnupg, the keyring, this desktop's settings, `Desktop`, `Documents`, `Pictures`, the local services' volumes and a bundle of the layer's clone) to a USB drive, encrypted with age, and back on a clean install (see below) | — |
| Local secrets | `tess secrets`: a folder's secrets that no repository versions (`.env` files and others listed) carried to another machine in one file encrypted with age (see below) | — |
| Compose key (module `compose_key`) | `Shift + Caps Lock`, as in Omarchy, then a sequence: `' e` gives `é`, `~ n` gives `ñ`, `m s` gives 😄 (Omarchy's emoji, in `~/.XCompose`). Fcitx5 reads the sequences for Wayland apps; Caps Lock alone stays Caps Lock | `Shift + Caps Lock` |
| Tailnet and VPN (modules `tailnet` and `vpn`) | the bar's shield, shown once the tailnet is joined or a VPN profile is registered, followed by the connected VPN's name and `tailnet` while each is connected; its panel: the tailnet on or off, and the registered OpenVPN profiles, AWS Client VPN's SAML ones included (see below) | `SUPER + SHIFT + V` opens it on the VPN profiles, `SUPER + SHIFT + T` on the tailnet; arrows or `j`/`k` move, `Enter` switches |
| NAS shares (module `nfs`) | `tess nfs add`, `list` and `remove`: NFS shares mounted on first access, released after ten idle minutes or when their server goes away, and pinned in the file manager's sidebar (see below) | — |
| Synced folders (module `sync`) | the bar's arrows, shown once a folder or device is added, turning while something transfers and red on an error; its panel lists the folders and devices (see below) | `SUPER + CTRL + ALT + Y`; arrows or `j`/`k` move, `Enter` opens the folder |
| AWS SSO (module `aws`) | a panel with the SSO profiles in `~/.aws/config`, each with whether its login is still valid; `Enter` runs `aws sso login` for it, which opens the browser, and a notification reports the result. Profiles are added with `aws configure sso`, or listed by a layer in `aws_sso_sessions` and `aws_sso_profiles`; `tess aws list` and `tess aws login <profile>` do the same from a terminal | `SUPER + SHIFT + A`; arrows or `j`/`k` move, `Enter` logs in |
| Theme | Catppuccin (dark), with Catppuccin Latte as its light counterpart: Hyprland's borders and tabs, Alacritty, and the dark or light mode GTK and GNOME apps follow | — |
| Restore points | snapper on `/`, bootable from Limine's menu | — |
| Packages | official Arch packages with pacman, and AUR packages built with yay, which the bootstrap builds itself the first time one is needed | — |

## Pieces

Each piece of the desktop, the program behind it and the role that installs and configures it.

### From power-on to the desktop

| Piece | Program | Role | Notes |
| --- | --- | --- | --- |
| Boot loader | [Limine](https://github.com/Limine-Bootloader/Limine) | `snapshots` | its entries come from [`limine-mkinitcpio-hook`](https://gitlab.com/Zesko/limine-entry-tool) (AUR): the system, then its snapshots |
| Initramfs | [mkinitcpio](https://gitlab.archlinux.org/archlinux/mkinitcpio/mkinitcpio) | `boot_splash` | the `kms` hook loads the graphics driver early, `plymouth` draws the splash |
| Disk encryption | LUKS2 ([cryptsetup](https://gitlab.com/cryptsetup/cryptsetup)) with [systemd](https://systemd.io)'s `sd-encrypt` | — | set up by the Arch install; tesserarch only asks for the passphrase on the splash |
| Boot splash | [Plymouth](https://gitlab.freedesktop.org/plymouth/plymouth), with its own `tesserarch` theme | `boot_splash` | the logo on its night colour and the passphrase field; `bgrt` shows the firmware's logo instead |
| Login screen | [greetd](https://git.sr.ht/~kennylevinsen/greetd) and [ReGreet](https://github.com/rharish101/ReGreet), drawn in [cage](https://github.com/cage-kiosk/cage) | `greeter` | cage is a one-window compositor for ReGreet; autologin is optional |
| Compositor and windows | [Hyprland](https://hypr.land), configured in Lua | `hyprland` | windows, workspaces, groups, scratchpad, keybindings, copy and paste; a layer overrides its settings |
| Bar | [Quickshell](https://quickshell.org) | `bar` | drawn in QML; it reaches the compositor only through `Compositor.qml`, so another compositor needs one backend file |
| App launcher, menu and keybindings | [Quickshell](https://quickshell.org), with [Font Awesome](https://fontawesome.com)'s icons | `bar` | apps from their `.desktop` files; keybindings from the compositor, through `Compositor.qml` |
| Sound | [PipeWire](https://pipewire.org) with [WirePlumber](https://gitlab.freedesktop.org/pipewire/wireplumber), and its PulseAudio and ALSA sides | `audio` | started for every user at login |
| Commands | `tess`, which runs `~/.local/lib/tess/<name>` as `tess <name>`; each role adds its own | `dotfiles` | `tess` alone lists them |
| Network | [NetworkManager](https://networkmanager.dev), with [qrencode](https://fukuchi.org/works/qrencode/) and [speedtest-cli](https://github.com/sivel/speedtest-cli); the panel, [Quickshell](https://quickshell.org) | `network`, `bar` | `tess network` drives `nmcli` for the panel |
| Firewall | [ufw](https://launchpad.net/ufw) | `firewall` | nothing comes in unless a rule lets it: `firewall_allowed` for this machine's ports, and the modules that need one (Syncthing) open theirs; `sudo ufw status` lists them. Docker publishes ports on `127.0.0.1` unless a compose file names another address, as `0.0.0.0:8080:80` |
| Battery and power | [UPower](https://upower.freedesktop.org) and [power-profiles-daemon](https://gitlab.freedesktop.org/upower/power-profiles-daemon); the panel, [Quickshell](https://quickshell.org) | `battery`, `bar` | the charge limit is `/usr/local/bin/battery-charge-limit`, owned by root, applied by udev whenever a battery appears; sudo lets the user run only its `apply` and `full` without a password. The thresholds are `battery_charge_start` and `battery_charge_stop` |
| Bluetooth | [BlueZ](https://www.bluez.org); the panel, [Quickshell](https://quickshell.org) | `bluetooth`, `bar` | `tess bluetooth` (power, pair, connect, forget) or `bluetoothctl` from a terminal |
| Weather | [Open-Meteo](https://open-meteo.com)'s forecast and geocoding, through `tess weather`; the panel, [Quickshell](https://quickshell.org) | `weather`, `bar` | the place is kept in `~/.config/tesserarch/weather.json`; refreshed every 15 minutes |
| Calendar and clocks | [Quickshell](https://quickshell.org); `tess clock`, on Python's `zoneinfo`; [wl-clipboard](https://github.com/bugaevc/wl-clipboard) to copy a date | `calendar`, `bar` | the zones are kept in `~/.config/tesserarch/clocks.json` |
| Lock screen | [hyprlock](https://github.com/hyprwm/hyprlock), in the theme's colours | `idle`, `theme` | the menu's *Lock* asks the compositor through `Compositor.qml` |
| Idle steps | [hypridle](https://github.com/hyprwm/hypridle), written by `tess idle` from `~/.config/tesserarch/idle.json`; the screensaver and *Stay awake*, [Quickshell](https://quickshell.org) and `systemd-inhibit` | `idle`, `bar` | |
| Night light | [hyprsunset](https://github.com/hyprwm/hyprsunset), written by `tess night` from `~/.config/tesserarch/night.json` | `night_light` | |
| System monitor | `tess sysmon`, reading `/proc` and `/sys`; the gauges and the panel, [Quickshell](https://quickshell.org) | `sysmon`, `bar` | |
| Clipboard history | `tess clipboard`, run by [wl-clipboard](https://github.com/bugaevc/wl-clipboard)'s `wl-paste --watch`; the panel, [Quickshell](https://quickshell.org) | `clipboard`, `bar` | kept in `~/.local/state/quickshell/clipboard.json` and `clipboard-images/`, readable by the user alone; pasting presses `Shift + Insert` through the compositor |
| Screenshots and recordings | [grim](https://gitlab.freedesktop.org/emersion/grim), [slurp](https://github.com/emersion/slurp), [satty](https://github.com/gabm/Satty), [hyprpicker](https://github.com/hyprwm/hyprpicker) and [wf-recorder](https://github.com/ammen99/wf-recorder), through `tess capture` | `screenshots`, `bar` | `screenshot-clip`, built on the machine, offers a screenshot as image and path in one copy, which `wl-copy` cannot |
| Displays panel | `tess display`, which asks the compositor through its helper; the panel, [Quickshell](https://quickshell.org) | `displays`, `bar` | kept per display model in `~/.config/tesserarch/displays.json` |
| System updates | `tess update`: `checkupdates` from pacman-contrib (no root), `yay -Qua`, `mise outdated` and `fwupdmgr` where present, and the [Arch news](https://archlinux.org/news/) feed; the panel, [Quickshell](https://quickshell.org) | `system_update`, `bar` | looks two minutes after login and every three hours; installs nothing without asking; every run of `site.yml` records its commit in `~/.local/state/tess/workstation.json` |
| Audio panel | [Quickshell](https://quickshell.org), through PipeWire | `bar` | |
| Sound to a screen's speakers | `tess audio follow`, a user service on `pactl subscribe` | `audio` | choosing another output by hand while the screen stays plugged in is kept |
| Media and brightness keys | `wpctl` (WirePlumber), [brightnessctl](https://github.com/Hummer12007/brightnessctl) and [playerctl](https://github.com/altdesktop/playerctl); the indicator and the speaker, [Quickshell](https://quickshell.org) | `audio`, `hyprland`, `bar` | brightness steps on a curve, finer when dim |
| Notifications | [Quickshell](https://quickshell.org)'s notification server, with [libnotify](https://gitlab.gnome.org/GNOME/libnotify)'s `notify-send` for scripts | `bar` | the history is kept in `~/.local/state/quickshell/notifications.json` |
| Wallpaper | [Quickshell](https://quickshell.org) | `wallpapers`, `bar` | the images go to `~/.local/share/wallpapers`, where any added by hand join them; the choice is kept in `~/.local/state/wallpaper` |
| Desktop portal | [xdg-desktop-portal-hyprland](https://github.com/hyprwm/xdg-desktop-portal-hyprland) | `hyprland` | what apps use to share the screen and open the system's dialogs |

### Terminal and console

| Piece | Program | Role | Notes |
| --- | --- | --- | --- |
| Terminal | [Alacritty](https://alacritty.org) | `dotfiles` | 0.95 opacity, font size 10, the theme's colours |
| Shell | [Bash](https://www.gnu.org/software/bash/) | `dotfiles` | `~/.bash_profile` puts `~/.local/bin` on `PATH` |
| Console editor | [GNU nano](https://www.nano-editor.org) | `dotfiles` | `EDITOR` and `VISUAL`, for the shell, systemd's user services and Hyprland |
| Fonts | [Noto](https://fonts.google.com/noto) and [Liberation](https://github.com/liberationfonts/liberation-fonts) | `dotfiles` | Liberation Mono in the window groups' tabs |

### Look

| Piece | Program | Role | Notes |
| --- | --- | --- | --- |
| Theme | [Catppuccin](https://catppuccin.com) Mocha (dark) or Latte (light) | `theme` | one palette for Hyprland's borders and tabs, the bar and Alacritty's colours; a layer picks one or changes single colours |
| Apps' dark mode | gsettings ([GLib](https://gitlab.gnome.org/GNOME/glib)) and [dconf](https://gitlab.gnome.org/GNOME/dconf) | `theme` | GTK 3 and 4 and GNOME apps follow the theme's mode |

### System

| Piece | Program | Role | Notes |
| --- | --- | --- | --- |
| Packages | [pacman](https://pacman.archlinux.page), and [yay](https://github.com/Jguer/yay) for the [AUR](https://aur.archlinux.org) | `packages` | with `base-devel` and `git`; a layer adds its own |
| Restore points | [snapper](http://snapper.io), [snap-pac](https://github.com/wesbarnett/snap-pac) and [limine-snapper-sync](https://gitlab.com/Zesko/limine-snapper-sync) | `snapshots` | before and after every pacman transaction and every run, bootable from Limine |
| Hardware | the packages the detected devices need | `hardware` | see below |
| System keyring | [GNOME Keyring](https://gitlab.gnome.org/GNOME/gnome-keyring) and [libsecret](https://gitlab.gnome.org/GNOME/libsecret) | `keyring` | opened by PAM at the login screen and on a text console; VS Code, where installed, is pointed at it |
| Git and SSH | [git](https://git-scm.com), [OpenSSH](https://www.openssh.com), `tess git`, `tess ssh-key` | `git` | the identity and the keys are each machine's, never in a repository; a layer may suggest the identity |
| File manager | [Nautilus](https://apps.gnome.org/Nautilus/) | `file_manager` | its settings through `gsettings`, left alone without a D-Bus session |
| Recent files | gsettings' `org.gnome.desktop.privacy` and a LibreOffice registry file | `recent_files` | `true` gives the lists back their defaults and removes the LibreOffice file |
| Layers | `tess layer` | `layer` | the template of a new layer in `~/.local/share/tesserarch/layer/`, pinned to the release installed |
| Optional modules | `tess module` | `modules` | the machine's choice in `~/.config/tesserarch/modules.yml`; a module's bindings in `~/.config/hypr/modules/` |
| Tmux | [tmux](https://github.com/tmux/tmux), with [tpm](https://github.com/tmux-plugins/tpm), [tmux-resurrect](https://github.com/tmux-plugins/tmux-resurrect) and [tmux-continuum](https://github.com/tmux-plugins/tmux-continuum) at pinned versions | `tmux`, a module | the saved sessions in `~/.local/share/tmux/resurrect` stay when the module is removed |
| Runtimes | [mise](https://mise.jdx.dev) | `mise`, a module | the tools stay in `~/.local/share/mise` and `~/.config/mise` when the module is removed; a module's login-shell settings go in `~/.config/tesserarch/profile.d/` |
| Developer tools | [uv](https://github.com/astral-sh/uv), [Poetry](https://python-poetry.org), [ansible-lint](https://github.com/ansible/ansible-lint), [kubectl](https://kubernetes.io), [Helm](https://helm.sh), [Flux](https://fluxcd.io), [the Kubernetes Python client](https://github.com/kubernetes-client/python), [Freelens](https://github.com/freelensapp/freelens), [OpenTofu](https://opentofu.org), [opencode](https://opencode.ai), [rclone](https://rclone.org) | `python`, `ansible`, `kubernetes`, `opentofu`, `opencode`, `rclone`, modules | each installs its packages and removes them when turned off |
| Local services | [Docker](https://www.docker.com), [Compose](https://github.com/docker/compose) and [Buildx](https://github.com/docker/buildx), `tess services`, `tess volumes`; the panel, [Quickshell](https://quickshell.org) | `docker`, a module; `bar` | the BuildKit cache capped; containers resolve through the host; `docker` without sudo; removing the module keeps the subvolume, the added services and their volumes |
| Backup | `tess backup`, with [age](https://age-encryption.org) and [udisks](https://github.com/storaged-project/udisks) to mount the drive | `backup` | a layer adds its apps' paths in `backup_include_extra` |
| Local secrets | `tess secrets`, with [age](https://age-encryption.org) | `secrets` | the list of files, `tess-secrets.yml`, holds no secret and can be committed |
| Compose key | an XKB option of its own, `tess:shift_caps_compose`, added to the machine's `kb_options`, and [Fcitx5](https://fcitx-im.org) as the input method | `compose_key`, a module | an `~/.XCompose` it replaces stays beside it as a dated backup |
| Tailnet | [Tailscale](https://tailscale.com), `tess tailnet`; `tailscale-routes` on every network change; the panel, [Quickshell](https://quickshell.org) | `tailnet`, a module; `bar` | the subnet routes go off behind the routers in `tailnet_home_gateway_macs` |
| VPN | `tess vpn`; [NetworkManager](https://networkmanager.dev)'s OpenVPN plugin; for SAML profiles, the OpenVPN of [AWS Client VPN](https://aws.amazon.com/vpn/client-vpn-download/), pinned by version and checksum, as a system unit the user may start; `vpn-home-dns` on every network change; [systemd-resolved](https://systemd.io) | `vpn`, a module; `bar` | names resolve through systemd-resolved; the home domains in `vpn_home_dns_domains` stay on the home network's DNS even under a full-tunnel VPN |
| NAS shares | [nfs-utils](https://linux-nfs.org), systemd automounts in `/etc/fstab`, `tess nfs`; `nfs-mounts-release` on every network change | `nfs`, a module | the shares are this machine's, in `/etc/nfs-mounts/shares.json`; disabling the module waits until none is left |
| Synced folders | [Syncthing](https://syncthing.net) as a user service, `tess sync`; the panel, [Quickshell](https://quickshell.org) | `sync`, a module; `bar` | the device ID is generated once and kept; anonymous usage reporting declined |
| AWS SSO | the [AWS CLI](https://aws.amazon.com/cli/), `tess aws`; the panel, [Quickshell](https://quickshell.org) | `aws`, a module; `bar` | the login state comes from the CLI's token cache, never the network; removing the module keeps `~/.aws/config` |
| Provisioning | [Ansible](https://www.ansible.com) | — | the collection `alexkander.tesserarch`, run by `bootstrap.sh` from this repository or from a layer |

The `hardware` role installs, from what it finds:

- always: [`linux-firmware`](https://gitlab.com/kernel-firmware/linux-firmware), [`sof-firmware`](https://www.sofproject.org) (audio), [`mesa`](https://www.mesa3d.org), [`vulkan-icd-loader`](https://github.com/KhronosGroup/Vulkan-Loader);
- the CPU's microcode: [`intel-ucode`](https://github.com/intel/Intel-Linux-Processor-Microcode-Data-Files) or [`amd-ucode`](https://gitlab.com/kernel-firmware/linux-firmware);
- Intel graphics: `vulkan-intel` (Mesa), [`intel-media-driver`](https://github.com/intel/media-driver);
- AMD graphics: `vulkan-radeon` (Mesa);
- NVIDIA graphics: [`nvidia-open`](https://github.com/NVIDIA/open-gpu-kernel-modules) (`nvidia-open-dkms` and the headers when another kernel is installed),
  [`nvidia-utils`](https://www.nvidia.com/en-us/drivers/unix/), [`libva-nvidia-driver`](https://github.com/elFarto/nvidia-vaapi-driver) and their environment variables.

## System keyring

Apps that must remember a secret between runs (VS Code's sign-ins, the key Chromium browsers
encrypt their saved passwords with) ask for a keyring through the Secret Service. The `keyring`
role makes GNOME Keyring that service: its `login` keyring is encrypted with the login password,
and PAM (`/etc/pam.d/login` and `greetd`) opens it when that password is typed at the login screen
or on a text console, and keeps the two in step when `passwd` changes it.

- The first login after the role runs creates the `login` keyring; secrets an app kept in its own
  basic store before are not moved, so VS Code asks to sign in again once.
- With autologin no password is typed, so the keyring stays locked until an app needs it: a window
  then asks for the login password, once per session.

## Git identity and SSH keys

The `git` role sets only what suits every machine, in `~/.gitconfig`: `git_settings`, which a layer
changes with `git_settings_extra`. `merge.ff=only` applies to every repository: one that needs merge
commits sets `git config merge.ff true` in its own clone. Who you are is the machine's, set once with
a command that offers values from the system:

```bash
tess git identity          # Name [from the user account], Email, Machine [<os>-<model>]
tess git show
```

A layer's `git_identity` gives a new machine its first identity the same way, without asking.
`user.name` becomes `Name (machine)`, so the history shows where each commit was made. The machine
is `ID` from `/etc/os-release` and the last word of the first useful DMI field (`product_version`,
then `product_family`, then `product_name`), or the hostname: `arch-13` on a laptop whose
`product_version` is `Laptop 13`. The run says so at the end while git has no email.

Repositories of one organisation can use another identity, chosen by their remote rather than
their folder:

```bash
tess git rule add git@gitlab.com:company/ --email me@company.example   # --name too, if it differs
tess git rule list
tess git rule remove git@gitlab.com:company/
```

A clone takes the rule's identity once it has a remote starting with the prefix; one cloned over
HTTPS needs a rule for that prefix too. Each rule is an `includeIf` in `~/.gitconfig` pointing at a
file in `~/.config/git/identities/`, kept after `[user]` so the default does not override it.

SSH keys are one per destination, created only when asked, and never replaced:

```bash
tess ssh-key new github    # ~/.ssh/github_id_ed25519
tess ssh-key list
tess ssh-key show github
```

`new` prints the public half to add to the forge (with the page to add it at, for `github` and
`gitlab`), and the `~/.ssh/config` lines that would use it. It adds only the key: `~/.ssh/config`
and `known_hosts` stay yours, so the first connection to a host asks to trust it. The key has no
passphrase unless `--passphrase` is given.

## Local secrets

`tess secrets` carries a folder's secrets that no repository versions (`.env` files,
`.claude/settings.local.json`, anything else listed) to another machine in one file encrypted with a
passphrase. It works on the folder it runs in.

```bash
tess secrets init [--name NAME] [--rewrite] [PATH...]   # write tess-secrets.yml, or add what it lacks
tess secrets generate [--purge]           # encrypt the listed files into NAME.secrets.age
tess secrets list [FILE]                  # the files inside an archive
tess secrets show PATH                    # print one of them to stdout; the passphrase prompt is not in it
tess secrets restore '*' ['dir/*'...]     # on the other machine: write the missing ones back
tess secrets restore --one PATH [--overwrite]   # one file, overwriting it after asking
```

- `tess-secrets.yml` holds the archive's name, changes to the folders never entered and the files,
  by path relative to the folder; a directory stands for every file under it. It holds no secret
  and can be committed.
- The folders never entered are `.git`, `node_modules`, the Python environments and the build,
  cache, coverage and test report folders. Under `ignore:` a name adds one, `"!name"` takes a
  default out and `"!*"` drops them all, quoted because YAML reads a bare `!` as a tag. Git
  worktrees are never entered either: each is a checkout of its own.
- `init` only adds the secrets it finds and the file lacks (`.env`, `*.env`, `.env.local`,
  `.env.*.local`, `.claude/settings.local.json`), never taking a line out; `--rewrite` starts the
  file over. With no `tess-secrets.yml` but one archive in the folder, it starts from the archive's
  copy.
- `generate` writes a `tar.gz` of the listed files and `tess-secrets.yml`, encrypted with
  [age](https://age-encryption.org), mode `0600`. When the archive exists, it decrypts it first and
  updates it: listed files it lacks are added, changed ones replaced, and the ones no longer listed
  or no longer here are kept, unless `--purge`. A run that changes nothing leaves the archive alone.
  It asks for the old passphrase, then the new one twice, so a run can also change it.
- `restore` writes the archive's files matching its patterns (quoted, so the shell does not expand
  them: `'*'` for all, `'certs/*'` for a folder) that are missing here. It never overwrites a file:
  one that exists is left as it is, and one whose folder does not exist is skipped. `--one PATH`
  restores a single file by its full path, and asks before overwriting it, unless `--overwrite`.
  Symlinks are never followed; `--from FILE` names another archive.
- When `init` or `generate` changes its file, the previous one is kept as `tess-secrets.yml.bak` or
  `NAME.secrets.age.bak`, replacing the backup before it. Both, and the archive, go in `.gitignore`:
  carry the archive by hand. Without tess it opens with `age -d NAME.secrets.age | tar -xz`.
- tess asks for the passphrases itself and hands them to age through a pseudo-terminal, since age
  reads them only from one. age refuses an empty passphrase, so an empty one stands for the fixed
  `tess-secrets-empty-passphrase`: the file is still an age file, and protects nothing.
- Every command colours each file: added green, changed yellow, unchanged dim, removed red,
  skipped magenta. Every command that opens an archive needs a terminal, for the passphrase.

## Backup to a USB drive

`tess backup` carries what exists only on this machine, and what the bootstrap cannot bring back, to
a removable drive.

```bash
tess backup backup [--to DIR]       # everything below into DIR/tess-backup/HOST-STAMP.tar.age
tess backup list [--from DIR]       # the backups on the drive
tess backup restore [--from DIR] [--archive NAME]   # put the latest one (or NAME) back
tess backup audit                   # what in ~, ~/.config and ~/.local no list decides on
```

- A backup holds:
  - the browsers' profiles and sessions (LibreWolf, Firefox, Chrome, Chromium, Brave, Vivaldi and
    Edge, whichever are here), without their caches;
  - SSH's `config` and `known_hosts`, gnupg, the keyring, AWS, kube, the shell history;
  - this desktop's own settings (`~/.config/tesserarch`, `~/.config/hypr/local.lua`) and Freelens';
  - `Desktop`, `Documents` and `Pictures`;
  - the local services' Docker volumes, through `tess volumes`, when the `docker` module is on;
  - a git bundle of the layer's clone with its `.env`;
  - what the layer adds in `backup_include_extra`, as `{path: .config/Code/User, exclude: [History]}`,
    with `close: <process>` for an app that must be closed first.
- Each backup is a new `tar.gz` encrypted with age. An empty passphrase stands for the fixed
  `tess-backup-empty-passphrase`: the file is still an age file, and protects nothing.
- Without `--to` or `--from` it asks which drive under `/run/media/$USER` to use, and when none is
  mounted offers the removable partitions and mounts the chosen one with `udisksctl`. It waits for a
  browser whose profile it copies to be closed, and first warns about git repositories with work not
  pushed: git is a backup only once pushed. `backup_repositories` names the folders under `~` that
  hold them and `backup_kept_elsewhere` the ones another copy already keeps (a synced folder); both
  stay out of the backup and out of `audit`.
- The drive also gets the `backup` script and a README. A clean install restores with only
  `python`, `age` and `git`: `python3 /run/media/$USER/<drive>/tess-backup/backup restore`. When the
  checkout is missing it is cloned from the bundle, so the repository needs no forge key; then run
  its `bootstrap.sh`.
- `restore` moves what each path replaces to `~/.local/state/tess/backup/displaced/STAMP/` and never
  deletes it. What the backup leaves out on purpose (a cache) is carried over from the copy it
  replaces. The volumes are restored when the docker module is on; otherwise it prints how to
  restore them later.
- `audit`, also printed after each backup, names every entry of `~`, `~/.config`, `~/.local`,
  `~/.local/share` and `~/.local/state` that is neither backed up nor deliberately left out; a layer
  decides on its own in `backup_include_extra` or `backup_decided_extra`.
- Without tess a backup opens with `age -d HOST-STAMP.tar.age | tar -xz`.

## Tailnet and VPN

The `tailnet` module (`tess module enable tailnet`) installs Tailscale and `tess tailnet`, and the
`vpn` module (`tess module enable vpn`) `tess vpn`; both report through `notify-send`. The panel
behind the bar's shield, `SUPER + SHIFT + T` or `SUPER + SHIFT + V`, connects and disconnects both,
from the keyboard or the mouse, and shows only the modules installed. Once per machine, join the tailnet, which opens a
login in the browser. Leave out `--accept-routes`: `tailscale-routes` sets it on every connect and
network change, off at home, and joining with it routes the home network through the tailnet until
then:

```bash
sudo tailscale up --operator=$USER --accept-dns
```

The VPN profiles are this machine's state, in `~/.config/tess-vpn/profiles.json`, which `tess
backup` carries. Register each `.ovpn` by name; one with `auth-federate` (AWS Client VPN) logs in
through the browser, `xdg-open` unless `--browser` names a command such as `'firefox -P work
--new-tab'`:

```bash
tess vpn add <name> <file.ovpn> [--dns-domain DOMAIN]... [--full-tunnel] [--browser COMMAND]
tess vpn list
tess vpn remove <name>
```

The home network is this machine's to know: list its router's MAC and its domains in
`~/.config/tesserarch/vars.yml`. Behind that router the tailnet's subnet routes go off, and the
domains listed stay on the home network's DNS even under a full-tunnel VPN; without them the routes
are always on. On the home network, `sudo tailscale-routes gateways` prints the router's MAC:

```yaml
tailnet_home_gateway_macs:
  - aa:bb:cc:dd:ee:ff
vpn_home_dns_domains:
  - home.example.org
```

## NAS shares

The `nfs` module (`tess module enable nfs`) installs the NFS client and `tess nfs`; the shares themselves are the
machine's, added and removed by hand, and kept in `/etc/nfs-mounts/shares.json`:

```bash
tess nfs add 192.168.1.10:/tank/photos /mnt/nas/photos
tess nfs list
tess nfs remove /mnt/nas/photos
```

`add` and `remove` ask for `sudo`: they write `/etc/fstab`. `add` also pins the share in the
file manager's sidebar (`~/.config/gtk-3.0/bookmarks`), and `remove` unpins it. Nothing mounts at boot; the first
access to the path mounts the share, an idle one unmounts after ten minutes, and with the server
unreachable an access fails after fifteen seconds. The mounts are `hard`, so a server that goes
away mid-use would block whatever touches it: on every network change, a NetworkManager dispatcher
script detaches the shares of a server that stops
answering. Mount points live under `/mnt`, one directory per server; mount each export once and
reach deeper directories through it, since two mounts of one export break hardlinks between them.

## Synced folders

The `sync` module (`tess module enable sync`) installs Syncthing, gives this machine a device ID the first time, starts it
at every login and installs `tess sync`. The peers and folders are the machine's, added by hand:

```bash
tess sync id
tess sync peer add nas <nas's device ID> tcp://192.168.1.10:22000 dynamic
tess sync add <folder ID> ~/Sync nas
tess sync list
tess sync send <folder ID>
tess sync status           # the same, with the transfers in progress, as JSON
```

A peer only talks to devices it lists, so give it this machine's ID (`tess sync id`, also printed by
the role). The folder ID must be the peer's; the path is local. A folder added at an empty or
missing path starts receive-only, so the peer's copy arrives before an old index can send
deletions back; once `tess sync list` shows it up to date, `tess sync send` makes it two-way.
`add` pins the folder in the file manager's sidebar and `remove` unpins it, leaving its files. The
device ID lives in `~/.local/state/syncthing` and changes on a clean install unless that directory
is restored, which `tess backup` carries. The panel, `SUPER + CTRL + ALT + Y` or the bar's arrows,
shows the folders and devices; `Enter` opens the selected folder. The GUI is at
<http://127.0.0.1:8384>.

## Optional modules

Some parts of the desktop are modules: a machine has them only after asking for them, and drops
them whole, packages, files and bindings included. A few nearly every machine wants, such as the
weather, are on until a machine turns them off.

```bash
tess module list                # every module on offer, on or off on this machine
tess module enable NAME         # add it: runs its role through bootstrap.sh (asks for sudo)
tess module disable NAME        # remove it the same way
```

The machine's choice lives in `~/.config/tesserarch/modules.yml`, outside the clone, and
`bootstrap.sh` passes it to every run: each run keeps exactly those modules installed and removes
the others; it lists the modules turned on and, in `modules_off`, those on by default that were
turned off. Without the file, a layer's `modules` and `modules_off` decide. A run removes only a module it installed
on that machine, so a program or a configuration put there by other means stays.

| Module | What it adds |
| --- | --- |
| `ansible` | ansible-lint |
| `aws` | the AWS CLI, `tess aws` and the AWS SSO login panel |
| `compose_key` | `Shift + Caps Lock` as Compose, Omarchy's emoji sequences and Fcitx5 to read them |
| `docker` | Docker, Compose and Buildx in their own Btrfs subvolume, `docker` without sudo, the predefined local services, `tess services` and `tess volumes`; the `docker` group it adds the user to is as good as root, so anything running as the user can take the machine |
| `kubernetes` | kubectl, Helm, Flux, the Kubernetes Python client, and Freelens from the AUR |
| `mise` | mise, its shims on the `PATH` and the tools in `mise_tools` |
| `nfs` | the NFS client, `tess nfs` and the release of a vanished server's shares |
| `opencode` | opencode, the AI coding agent for the terminal |
| `opentofu` | OpenTofu |
| `python` | uv and Poetry |
| `rclone` | rclone, to copy and sync files with cloud storage and remote machines |
| `sync` | Syncthing, `tess sync`, and the bar's arrows and panel |
| `tailnet` | Tailscale, `tess tailnet`, the subnet routes per network, and the bar's shield and panel |
| `vpn` | the NetworkManager OpenVPN plugin, `tess vpn`, AWS Client VPN's SAML tunnels and the home DNS keeper; the bar's shield and panel |
| `weather` | on by default: `tess weather`, the bar's weather and its panel; turning it off keeps the place chosen |
| `tmux` | tmux with Omarchy's keys and theme, sessions that survive a reboot, `tess tmux` and its binding |

## Future features

Planned, not built yet:

- Text from a screen region (OCR), copied to the clipboard.

## Restore points

Snapper takes snapshots of `/` at three moments:

| When | Snapshots | Kept |
| --- | --- | --- |
| Every pacman or yay transaction, updates included | a pre/post pair, described by the command (snap-pac) | `NUMBER_LIMIT` |
| Every run of `site.yml` | one pre/post pair for the whole run, described `site.yml`; none when the run changed nothing on `/` | `NUMBER_LIMIT` |
| Every hour | a timeline snapshot | 5 hourly, 7 daily |

The limits are `snapshots_settings` in `roles/snapshots/defaults/main.yml`. The pacman transactions
inside a run take no pairs of their own: the run sets `SNAP_PAC_SKIP`.

`/home`, `/var/log` and the package cache are their own subvolumes, so they are not in the
snapshots and a rollback leaves them as they are.

Every snapshot is an entry under *Snapshots* in Limine's boot menu, with the kernel it was taken
with (limine-snapper-sync). To go back: boot the snapshot, check it works, then run
`limine-snapper-restore`, or accept the notification it shows. `snapper -c root list` lists them;
`limine-snapper-list` shows those in the boot menu.

## Updating, failed runs and removing it

**Updating.** `tess update run`, or the updates panel, upgrades the packages, the AUR ones and mise's
tools; it does not touch tesserarch. tesserarch itself moves on with `git pull` and `./bootstrap.sh`
in its clone, or, with a layer, with a new `version` in the layer's `requirements.yml`. Read the
[CHANGELOG](CHANGELOG.md) first: an entry marked **Breaking** says what to do.

**When a run fails.** Run it again: every role is safe to repeat. `./bootstrap.sh --tags <role>`
runs one role, `-vvv` shows every step, and `--check --diff` shows what it would do. A run that
stopped leaves its `site.yml` pre snapshot unpaired; `snapper -c root list` shows it, and booting it
from Limine goes back to before the run. An AUR package whose own tests fail builds with its name in
`packages_aur_nocheck`.

**Removing it.** There is no uninstaller. `tess module disable <name>` removes a module. A snapshot
from before the first run, booted from Limine and made permanent with `limine-snapper-restore`,
takes `/` back to before tesserarch; `/home` is not in the snapshots, so the dotfiles stay, each
replaced one beside its dated copy. By hand: `systemctl disable greetd` for the console login, the `pam_gnome_keyring.so` lines in `/etc/pam.d/`, the files in
`/etc/sudoers.d/` named above, `ufw disable`, and the packages with `pacman -Rns`.

## Boot and login screen

Two roles replace the text a boot shows with screens:

- `boot_splash` puts Plymouth in the initramfs, right after `systemd` (or `udev`), so it is up
  before an encrypted disk asks for its passphrase and draws that prompt; `kms` loads the graphics
  driver early for it. The theme is tesserarch's own, the logo on its night colour with a passphrase
  field to match; `boot_splash_theme` picks another, such as `bgrt` for the firmware's logo. `quiet splash` go into
  `/etc/kernel/cmdline`, which the Limine hook reads; a machine without that file is told to add
  them where its boot loader keeps the command line.
- `greeter` makes greetd the login on tty1, drawing ReGreet in cage; it remembers the last user and
  session. No login shell runs there, so Hyprland sets `PATH` and `EDITOR` itself in
  `hyprland.lua`. With `greeter_autologin: true`, greetd logs the user straight into the desktop
  instead, at boot only: logging out brings the login screen.

Both take effect at the next boot: greetd is enabled, not started, as starting it would take tty1
from the running session. If the login screen fails, `CTRL + ALT + F2` gives a text login, where
`sudo systemctl disable greetd` brings tty1's back, and logging in there starts the desktop; a
snapshot from Limine's menu also undoes it.

## Your own layer

`tess layer new ~/repositories/my-layer` starts one, and [docs/layers.md](docs/layers.md) says what
it can hold. A layer adds to the base through variables, so the base's own values stay as they are:

| Variable | What it adds |
| --- | --- |
| `packages_pacman_extra`, `packages_aur_extra` | packages installed after the base's own |
| `packages_aur_nocheck` | AUR packages built without running their tests |
| `packages_default_apps_extra` | the app that opens each file type, by its desktop file, as `{librewolf.desktop: [x-scheme-handler/http, x-scheme-handler/https, text/html]}` |
| `dotfiles_overlay_dirs` | directories copied over the dotfiles, in order: a file at the same path replaces the base's |
| `firewall_allowed` | ports to let in, as `{port: 8080, proto: tcp, comment: ...}`; `firewall_allowed_extra` adds to them |
| `theme_name` | `catppuccin` (dark, the default) or `catppuccin-latte` (light) |
| `theme_palette_extra` | colours changed over the theme's palette, as `{accent: "#f5a97f"}` |
| `calendar_clock_zones`, `calendar_clock_pinned` | the clocks a new machine starts with, as `[{zone: Asia/Tokyo}, {zone: America/New_York, label: NYC}]`, and the zone shown in the bar; a machine that already has its own clocks keeps them |
| `weather_location` | the place a new machine's weather starts at, as `{name: Lisbon, latitude: 38.72, longitude: -9.14}`; a machine that already has its own keeps it |
| `bar_settings_extra` | the bar's settings merged over the base's `bar_settings`, as `{sysmon_gauges: false}` to hide the system monitor's gauges |
| `git_settings_extra` | git settings merged over the base's `git_settings`, as `{core.editor: vim}` |
| `git_identity` | the identity a new machine starts with, as `{name: Ada Lovelace, email: ada@example.org}`; the machine goes in parentheses as with `tess git identity`, and a machine that already has one keeps it |
| `recent_files_remember` | `false` turns off the recent-files lists of GTK apps and LibreOffice and removes the recorded history |
| `backup_include_extra`, `backup_decided_extra` | paths `tess backup` copies, as `[{path: .config/Code/User, exclude: [History]}]`, and paths it leaves out on purpose |
| `aws_sso_sessions`, `aws_sso_profiles` | SSO sessions and profiles the `aws` module adds to `~/.aws/config`, as `{corp: {sso_start_url: https://example.awsapps.com/start, sso_region: eu-west-1}}` and `{dev: {sso_session: corp, sso_account_id: 111111111111, sso_role_name: Developer}}` |
| `backup_repositories`, `backup_kept_elsewhere` | folders under `~` with git repositories, whose unpushed work the backup warns about, and folders another copy keeps; both stay out of the backup |
| `modules` | the optional modules a new machine has, as `[tmux]`; a machine's own `~/.config/tesserarch/modules.yml` wins |
| `modules_off` | the modules on by default that a new machine leaves out, as `[weather]`; the machine's own file wins here too |
| `mise_tools`, `mise_tools_extra` | the tools the `mise` module installs with `mise use --global`, as `[node, pnpm]` |
| `modules_available_extra` | modules the layer offers, by name with a one-line description |
| `greeter_autologin` | `true` logs the user into the desktop at boot, without the login screen |
| `hyprland_settings_extra` | Hyprland settings merged over the base's `hyprland_settings`, as `{general: {gaps_out: 6}, input: {kb_layout: es}}`: only the keys named change |
| `hyprland_bindings_extra` | keys for the base's bindings, by their description, as `{Close window: SUPER + Q}`; an empty string removes the binding |

A machine's own `~/.config/tesserarch/vars.yml` can set the same variables, and wins over the layer.

Anything else in Hyprland (animations, window rules, new bindings) goes in Lua: a layer brings
`~/.config/hypr/layer.lua` through its dotfiles overlay, and what only one machine needs (a monitor's
position or scale, one mouse's sensitivity) goes in `~/.config/hypr/local.lua`, outside every
repository. Both are loaded after the base's configuration, `local.lua` last, and get `bind` and
`mainMod` as arguments:

```lua
local bind, mainMod = ...
hl.monitor({ output = "HDMI-A-1", mode = "preferred", position = "auto-right", scale = 1 })
bind(mainMod .. " + B", "Browser", hl.dsp.exec_cmd("librewolf"))
```

## Tools

`tools/` holds scripts that run from the clone and are never installed. `tools/thermal-test`
measures how a machine cools under sustained CPU load and compares runs, for judging new thermal
paste, a cleaned fan or another kernel by numbers ([docs/thermal-tests.md](docs/thermal-tests.md)).

## Trying it in a VM

`vm/` runs the base in a QEMU/KVM virtual machine before real hardware. On the host:

```bash
sudo pacman -S --needed qemu-desktop edk2-ovmf libarchive jq
ssh-keygen -t ed25519 -N '' -C tesserarch-vm -f ~/.ssh/tesserarch-vm
vm/vm.sh fetch       # the latest Arch ISO, its checksum verified
vm/vm.sh base        # a clean minimal Arch, installed unattended by archinstall, kept read-only
vm/vm.sh fresh       # a throwaway copy of it, booted with 3D (virgl), which Hyprland needs
vm/vm.sh ssh         # a shell in it, to clone the base and run ./bootstrap.sh
```

The disks, the ISO and the firmware variables live in `~/.local/share/tesserarch-vm`, never in
the clone. The guest's user is `arch`; its password comes from `VM_USER_PASSWORD`, a `.env` file in
the clone (ignored by git) or a prompt. `vm/vm.sh` without arguments lists every command and
setting, and `vm/qmp.py` types into the guest's console and takes screenshots of it (with
ImageMagick).

## Credits

tesserarch ships none of these programs: it installs them from Arch's repositories and the AUR,
each under its own licence, and only writes their configuration. The table names the programs the
roles choose, not every library or build tool pacman brings in with them.

The weather comes from [Open-Meteo](https://open-meteo.com), whose data is under CC BY 4.0; the
weather panel names it. Its free API is for non-commercial use: a machine used commercially needs
one of its paid plans, or the `weather` module off (`tess module disable weather`).

The `vpn` module downloads Amazon's AWS Client VPN package for SAML profiles and runs only the
OpenVPN inside it (GPL-2.0); the package as a whole comes under Amazon's own terms, which whoever
enables the module accepts.

| Program | Licence |
| --- | --- |
| Limine | BSD-2-Clause |
| mkinitcpio, snapper | GPL-2.0-only |
| Quickshell | LGPL-3.0-only |
| cryptsetup, Plymouth, pacman, pacman-contrib | GPL-2.0-or-later |
| git | GPL-2.0-only |
| age | BSD-3-Clause |
| PyYAML | MIT |
| AWS CLI | Apache-2.0 |
| Syncthing | MPL-2.0 |
| nfs-utils | GPL-2.0-or-later |
| NetworkManager-openvpn, AWS Client VPN's OpenVPN | GPL-2.0-or-later, GPL-2.0 |
| Fcitx5 | LGPL-2.1-or-later |
| udisks | GPL-2.0-or-later, LGPL-2.0-or-later |
| GNOME Keyring | GPL-2.0-or-later, LGPL-2.1-or-later |
| libsecret | LGPL-2.1-or-later |
| OpenSSH | BSD and ISC licences, MIT, public domain |
| systemd | LGPL-2.1-or-later, GPL-2.0-or-later |
| greetd | GPL-3.0-only |
| ReGreet, Bash, GNU nano, yay, Ansible | GPL-3.0-or-later |
| snap-pac | GPL |
| limine-snapper-sync, limine-mkinitcpio-hook | GPL-3.0 |
| cage, xdg-desktop-portal-hyprland, libva-nvidia-driver, Catppuccin | MIT |
| Hyprland, hyprlock, hypridle, hyprsunset, hyprpicker, sof-firmware | BSD-3-Clause |
| Alacritty | Apache-2.0 or MIT |
| Nautilus | GPL-3.0-or-later |
| Noto, Liberation fonts | SIL Open Font License 1.1 |
| Font Awesome Free | icons CC BY 4.0, fonts SIL Open Font License 1.1 |
| GLib's gsettings, dconf, gsettings-desktop-schemas | LGPL-2.1-or-later |
| Mesa, its Vulkan drivers | MIT, BSD-3-Clause |
| Vulkan loader | Apache-2.0 |
| intel-media-driver | BSD-3-Clause, MIT |
| nvidia-open | MIT, GPL-2.0-only |
| linux-firmware, the CPU microcode, nvidia-utils | their vendors' redistribution licences |
| libnotify | LGPL-2.1-or-later |
| qrencode | its library LGPL-2.1-or-later, the package GPL |
| PipeWire | MIT, LGPL-2.1-or-later |
| WirePlumber, brightnessctl, grim, slurp, wf-recorder, tpm, tmux-resurrect, tmux-continuum, mise | MIT |
| tmux | ISC (BSD-style) |
| kubectl, Helm, Flux, the Kubernetes Python client, Docker, Compose, Buildx | Apache-2.0 |
| OpenTofu | MPL-2.0 |
| opencode, Poetry, Freelens, rclone, Tailscale | MIT |
| uv | MIT or Apache-2.0 |
| ansible-lint | GPL-3.0-or-later |
| satty | MPL-2.0 |
| playerctl | LGPL-3.0-only |
| NetworkManager | GPL-2.0-or-later, LGPL-2.1-or-later |
| ufw | GPL-3.0-only |
| speedtest-cli | Apache-2.0 |
| UPower | GPL-2.0-or-later |
| power-profiles-daemon | GPL-3.0-only |
| BlueZ | GPL-2.0-only |
| wl-clipboard | GPL-3.0-or-later |

Material taken from other projects into this repository, Omarchy's and Catppuccin's, is listed with
its licence in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

## Licence

The code is under the [MIT licence](LICENSE). The wallpapers are under
[CC BY 4.0](roles/wallpapers/LICENSE). The logo, the wordmark and the icons, in `assets/logo/`
(dark and light, with and without their background, as SVG and PNG), are under the MIT licence too.

tesserarch is not affiliated with or endorsed by Arch Linux, Omarchy, Hyprland or any other project
or company it names. Arch Linux and the other names are trademarks of their respective owners.
