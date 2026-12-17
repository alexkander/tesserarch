# tesserarch

A desktop built from scratch on plain Arch Linux with Hyprland and Quickshell, installing only what
is actually used, published as an Ansible collection that your own desktop builds on.

*Tessera* is a tile of a mosaic: tesserarch is a common base on which everyone sets their own
pieces. This repository is the base. Your desktop is a **layer**, a small repository of your own
that pins a release of the base and adds your own choices. The base never holds anything of one
person, and your layer never has to merge the base's history.

It is built one piece at a time, each one usable on its own.

## Quickstart

On a minimal Arch install, as the everyday user with sudo:

```bash
sudo pacman -S --needed git
git clone https://github.com/alexkander/tesserarch.git ~/repositories/tesserarch
cd ~/repositories/tesserarch
./bootstrap.sh
```

`bootstrap.sh` installs Ansible, installs the collection from the clone and runs `site.yml`. Every
later run can go through the same script with Ansible's own options, such as `--check --diff` to
show what a run would change without changing anything.

Settings for one machine alone go in `~/.config/tesserarch/vars.yml`, outside every repository;
`bootstrap.sh` passes it to every run.

## What it sets up today

| Piece | Choice |
| --- | --- |
| Drivers | found by the bootstrap from the PCI graphics controllers and the CPU, nothing to choose: firmware (`linux-firmware`, `sof-firmware`), the CPU's microcode, Mesa's Vulkan and video drivers for Intel or AMD, and for an NVIDIA GPU from Turing on the open driver (`nvidia-open`, or `nvidia-open-dkms` with the headers when another kernel is installed) with its video decoding. On a laptop where NVIDIA is not the only GPU, the integrated one keeps driving the desktop |
| Packages | official Arch packages with pacman, and AUR packages built with yay, which the bootstrap builds itself the first time one is needed |

## Your own layer

A layer adds packages through variables, so the base's own lists stay as they are:

| Variable | What it adds |
| --- | --- |
| `packages_pacman_extra`, `packages_aur_extra` | packages installed after the base's own |
| `packages_aur_nocheck` | AUR packages built without running their tests |

## Licence

The code is under the [MIT licence](LICENSE).
