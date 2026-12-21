# Layers

tesserarch is the base; your own desktop is a layer on it. A layer is a small repository of your
own, private or public: it pins a release of the base, decides which optional modules your machines
have, and adds your apps, dotfiles, commands, keyboards and starting values. The base never needs
editing, and its history never mixes with yours.

## Starting one

On a machine with tesserarch installed:

```bash
tess layer new ~/repositories/my-layer
cd ~/repositories/my-layer
./bootstrap.sh
```

`tess layer new` writes the layer with no choices yet, pinned to the release of the base this
machine runs, as a git repository with nothing committed. Push it wherever you keep your
repositories; a new machine then clones it and runs its `bootstrap.sh` instead of the base's.

```bash
git add -A && git commit -m "feat: start my layer"
git remote add origin <your repository's URL>
git push -u origin main
```

A private repository needs the new machine to have access before it clones, such as `gh auth login`
or an SSH key the host knows.

### Switching a machine to its layer

Once a machine runs a layer, it runs only the layer's `bootstrap.sh`. The base's own `bootstrap.sh`
applies the base's inventory, which has no `modules`: on a machine without its own `modules.yml` it
removes the layer's modules, and it neither copies the layer's overlay nor runs its roles. The
base's clone is then needed only to try a change to the base (`TESSERARCH_DIR`), and can be deleted.

## What a layer holds

```
requirements.yml                  the base, pinned by git tag or commit
site.yml                          imports alexkander.tesserarch.site, or its three parts around the layer's roles
bootstrap.sh                      installs Ansible and the pinned base, then runs site.yml
ansible.cfg                       the inventory, and .collections/ as the place the base is installed
inventory/hosts.yml               one host, workstation, provisioning itself
inventory/group_vars/all/main.yml your choices: modules, packages, overlays, starting values
dotfiles/                         optional: an overlay copied over the base's dotfiles
roles/                            optional: roles for what only you want
```

`bootstrap.sh` installs the base again on every run, so moving to a new release is one change to
`version` in `requirements.yml`, then `./bootstrap.sh`. A tag can be moved to another commit and
what it points to runs as root, so a layer that wants the release it reviewed pins its commit
instead: `git rev-parse vX.Y.Z^{}` in a clone of the base. The playbook's host is named `workstation`,
so the layer's inventory names it the same. The base finds the layer through the inventory:
`tess module` runs the layer's `bootstrap.sh` and `tess update` names the layer's commit.

To try a change to the base before releasing it, run the layer against a local clone:

```bash
TESSERARCH_DIR=~/repositories/tesserarch ./bootstrap.sh
```

## Choices

`inventory/group_vars/all/main.yml` sets the variables the base offers; the README's
[Your own layer](../README.md#your-own-layer) lists the main ones, and each role's
`defaults/main.yml` holds the rest. A variable ending in `_extra` adds to the base's list
or settings rather than replacing them:

```yaml
modules: [docker, tmux]
packages_pacman_extra: [gimp]
packages_aur_extra: [visual-studio-code-bin]
packages_default_apps_extra:
  gimp.desktop: [image/x-xcf]
dotfiles_overlay_dirs:
  - "{{ inventory_dir | dirname }}/dotfiles"
calendar_clock_zones:
  - {zone: Asia/Tokyo}
weather_location: {name: Oslo, latitude: 59.91, longitude: 10.75}
hyprland_bindings_extra:
  Close window: SUPER + Q
```

## Adding to the desktop

- **Files.** A directory in `dotfiles_overlay_dirs` mirrors the home directory, and its files are
  copied over the base's dotfiles. `.config/hypr/layer.lua` there holds Hyprland settings and
  bindings beyond the variables, and gets `bind` and `mainMod` as arguments:

  ```lua
  local bind, mainMod = ...
  bind(mainMod .. " + B", "Browser", hl.dsp.exec_cmd("librewolf"))
  ```

- **Commands.** An executable in the overlay's `.local/lib/tess/` becomes a `tess` subcommand of the
  same name: `dotfiles/.local/lib/tess/hello` runs as `tess hello`.
- **Panels.** A QML file in the overlay's `.config/quickshell/plugins/` is loaded by the bar as one
  more panel. Its root is a `Scope`; it reaches the base's components with `import ".."` and makes
  its own `Theme {}` for the colours and `Compositor {}` for the screen and the compositor, and a
  binding in `layer.lua` opens it through an `IpcHandler`. A `barItem` property holding a
  `Component` puts that item in the bar too, beside the base's indicators, once per screen. It
  follows the base's [panel rules](rules/panels.md) like the base's own panels.
- **Roles.** What needs more than a file (packages, files under `/etc`, a service) gets a role in
  the layer's `roles/`, tagged with its name. `site.yml` then imports the base's three playbooks in
  place of `alexkander.tesserarch.site`, with the layer's play between the desktop and the end, so
  the run's snapshot pair and its record cover the layer's roles too. It installs its packages
  through the base's `packages` role:

  ```yaml
  # site.yml
  - name: Take a snapshot before this run
    ansible.builtin.import_playbook: alexkander.tesserarch.begin

  - name: Provision a tesserarch desktop
    ansible.builtin.import_playbook: alexkander.tesserarch.desktop

  - name: Add this layer's own roles
    hosts: workstation
    gather_facts: true
    environment:
      SNAP_PAC_SKIP: "y"
    roles:
      - role: hello
        tags: [hello]

  - name: Record this run and close its snapshot pair
    ansible.builtin.import_playbook: alexkander.tesserarch.finish
  ```

  ```yaml
  # roles/hello/tasks/main.yml
  - name: Install cowsay, with pacman
    ansible.builtin.include_role:
      name: alexkander.tesserarch.packages
      tasks_from: pacman
      apply:
        tags: [hello]
    vars:
      packages_pacman_wanted: [cowsay]
    tags: [hello]
  ```

  A role the layer wants optional follows the base's [module rules](rules/modules.md) and is offered
  by name in `modules_available_extra`, so `tess module` lists, enables and disables it.

## Machine settings

What differs from one machine to another stays on that machine, outside every repository:

- `~/.config/tesserarch/vars.yml`: Ansible variables for this machine alone; they win over the
  layer's. A home network (`tailnet_home_gateway_macs`, `vpn_home_dns_domains`) goes here when only
  some machines use it, and in the layer when all of a person's machines share it.
- `~/.config/tesserarch/modules.yml`: the modules this machine has, written by `tess module enable`
  and `disable`; without it, the layer's `modules` and `modules_off` decide.
- `~/.config/hypr/local.lua`: Hyprland settings for this machine alone, loaded last.

`bootstrap.sh` passes both YAML files to every run when they exist, as extra variables: one set
there replaces the layer's, an `_extra` list included, so repeat the layer's items to keep them.

```yaml
# ~/.config/tesserarch/vars.yml
battery_charge_stop: 80
firewall_allowed:
  - {port: 8080, proto: tcp, comment: dev server for the phone}
```

```yaml
# ~/.config/tesserarch/modules.yml, as tess module writes it
modules: [docker, tmux]
modules_off: [weather]
```
 Starting values (clocks, the
weather's place, the git identity) are written only when the machine has none of its own, and its
commands change them from then on.
