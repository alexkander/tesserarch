# Roles

Every piece of the desktop is an Ansible role in `roles/`, run by `playbooks/site.yml` in order.

- **One role, one piece.** A role does one thing a person would name (the drivers, the snapshots,
  the bar), and its name says which.
- **Tagged with its name.** Every task carries the role's name as its tag, an included file through
  `apply: tags`, so `./bootstrap.sh --tags <role>` runs that piece alone.
- **Variables start with the role's name** (`packages_pacman`, `hardware_kernels`). What a layer or
  a machine may change is in `defaults/main.yml`, with a default that works on any machine; what is
  computed from them is in `vars/main.yml`.
- **A layer adds, it does not replace.** A list a layer may want to grow, or a dictionary of
  settings it may want to change, has a twin ending in `_extra`, empty by default. The role joins a
  list to its twin and merges a dictionary with its twin recursively, so the base's own values stay
  as they are and the layer names only what it changes.
- **A role installs its own packages**, listed in its defaults (`snapshots_pacman`, `snapshots_aur`)
  and installed through the `packages` role's `pacman` and `aur` tasks, so a piece brings everything
  it needs and the `packages` role keeps only the base.
- **Idempotent and checkable.** A second run changes nothing, and `--check --diff` shows what a run
  would do: a command that only reads sets `changed_when: false` and `check_mode: false`, and one
  that writes says when it changed something.
- **Root only where needed.** `become: true` goes on the tasks that need it, never on the play or a
  whole role.
- **What only one system has goes in a file named after it** (`pacman.yml`, `aur.yml`), as the
  [agnostic rule](agnostic.md) asks.
- **A role's commands go under `tess`.** A command a person runs from a terminal is an executable
  `~/.local/lib/tess/<name>`, installed by its role and run as `tess <name>`; it answers `--help`.
- **The README follows the role.** A new role, module or user-facing variable changes the README in
  the same commit: its row in *What it sets up today* (with its shortcut), in *Pieces*, in *Optional
  modules* for a module, in *Your own layer* for a variable a layer would set, and in *Credits* for
  each program it installs with that program's licence; and a line in the CHANGELOG's *Unreleased*.
  A role that runs in every run goes in `playbooks/desktop.yml`, tagged with its name.
