# Modules

A module is a piece of the desktop a machine has only after asking for it, and drops whole:
packages, files, services and bindings. Everything else is in every machine.

- **Its own role, run in every run.** The role is in `playbooks/site.yml` like any other, and its
  `tasks/main.yml` only chooses: `install.yml` when its name is in `modules`, `remove.yml` when it
  is not and the module was installed here (`roles/tmux/tasks/main.yml` shows how).
- **A mark says it was installed here.** `install.yml` begins by writing
  `~/.local/state/tesserarch/modules/<name>`, so a failed install is still removed, and `remove.yml`
  ends by deleting it. Without the mark
  nothing is removed, so a machine that never had the module keeps the same program or files
  installed by other means.

- **A module of packages alone** includes `roles/modules/tasks/packages.yml` with its name and
  package lists, which marks, installs and removes it (`roles/python/` shows how).
- **Removing undoes installing.** `remove.yml` takes away what `install.yml` put: its packages
  (`--recursive`, so their own dependencies go too), its files, units and bindings. What the user
  made with it (data, a device ID, a list kept on the machine) stays for next time unless keeping it
  would break something, and the README says which. A removal that would lose something refuses and
  says why.
- **On offer by name.** The module adds its name and a one-line description to `modules_available`
  in `roles/modules/defaults/main.yml`; `tess module list` shows them. A layer offers its own in
  `modules_available_extra`.
- **Its bindings go in their own file**, `~/.config/hypr/modules/<name>.lua`, which `hyprland.lua`
  loads with `bind`, `mainMod` and the settings (`settings.kb_options`) as arguments, and which
  `remove.yml` deletes. Writing or deleting it notifies `Reload the compositor`, the `hyprland`
  role's handler, which every role of the desktop play reaches; a layer's role, in a play of its
  own, brings its own copy.
- **Its login-shell settings go in their own file**, `~/.config/tesserarch/profile.d/<name>.sh`,
  which `~/.bash_profile` reads; what the desktop's environment needs goes in its Lua file with
  `hl.env`, as the login screen starts Hyprland without a login shell.
- **Off unless asked for.** A layer lists its modules in `modules`; a machine's
  `~/.config/tesserarch/modules.yml`, written by `tess module enable` and `disable`, wins over it.
- **Or on unless turned off**, for a piece nearly every machine wants: its name is also in
  `modules_on_by_default`, and its `tasks/main.yml` installs it unless it is in `modules_off`
  (`roles/weather/` shows how). `tess module disable` lists it there.
