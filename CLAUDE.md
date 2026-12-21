# CLAUDE.md

Guidance for Claude Code sessions working in this repository. [README.md](README.md) is the human
entry point: purpose, layout, requirements and quickstart.

The rules live in `docs/`, one topic per file. They are not loaded here: read each one when the
work reaches it, as the table says, and before calling that work done.

| Document | Read it when |
| --- | --- |
| [docs/rules/agnostic.md](docs/rules/agnostic.md) | Writing anything that ships: code, defaults, docs or examples. Nothing may describe one machine, one person or one network, and only a thin, named part may depend on Arch or Hyprland |
| [docs/compositors.md](docs/compositors.md) | Adding anything only Hyprland understands, or another compositor: where each Hyprland-only part lives |
| [docs/rules/roles.md](docs/rules/roles.md) | Adding or changing a role: names, tags, variables, defaults, root |
| [docs/rules/modules.md](docs/rules/modules.md) | Adding or changing an optional module: what install and remove do, where it is offered |
| [docs/layers.md](docs/layers.md) | Changing what a layer can do, or `tess layer` and its template in `roles/layer/` |
| [docs/thermal-tests.md](docs/thermal-tests.md) | Running or comparing a thermal test with `tools/thermal-test` |
| [docs/local-services.md](docs/local-services.md) | Adding or changing a predefined local service in `roles/docker/files/services/` |
| [docs/rules/panels.md](docs/rules/panels.md) | Adding or changing anything in Quickshell: the bar, a panel, a menu or a picker |
| [docs/rules/comments.md](docs/rules/comments.md) | Adding or changing a comment in code or configuration |
| [docs/rules/git.md](docs/rules/git.md) | Before every commit and every push |
| [docs/rules/testing.md](docs/rules/testing.md) | Before calling any change done, and before running anything on the owner's machine |
| [docs/rules/releases.md](docs/rules/releases.md) | Releasing a version, or moving a layer to one |
| [docs/decisions.md](docs/decisions.md) | Before any design change: secrets, the bootstrap script, Ansible, layers, Arch, dotfiles |
| [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) | Copying anything from Omarchy itself (`/usr/share/omarchy`): list the file there |
