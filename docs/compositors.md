# Compositors

tesserarch runs on Hyprland, and Hyprland alone is installed today. The rest is kept ready for
another Wayland compositor: what only Hyprland understands sits in the places below, so adding one
means writing a sibling of each, and then letting a variable such as `desktop_compositor` choose
between them in `playbooks/site.yml` and in each split role.

| Place | What is Hyprland's |
| --- | --- |
| the `hyprland` role | the compositor itself, its portal, `hyprland.lua` (settings, bindings, window and layer rules, start hooks) and the session's start command |
| `roles/theme/templates/hyprland.lua.j2`, `hyprlock.conf.j2` | the theme's colours for Hyprland and for hyprlock |
| `roles/bar/files/quickshell/CompositorHyprland.qml` | the bar's backend: workspaces, focused screen, bindings, exit, lock and the paste key; `Compositor.qml` loads it when Hyprland runs |
| `roles/hyprland/files/compositor` | `~/.local/lib/tess/helpers/compositor`, the one place a `tess` command asks the compositor something: `windows` for `tess capture`; `monitors` and `monitor-rules` for `tess display`; `reload` after a module adds or removes its Lua file |
| `roles/idle/tasks/hyprland.yml` | hyprlock and hypridle, and hypridle's service |
| `roles/night_light/tasks/hyprland.yml` | hyprsunset and its service |
| hyprpicker, in the `screenshots` role | the colour picker; it runs on other wlroots compositors too |
| `tess idle apply`, `tess night apply` | they write `hypridle.conf` and `hyprsunset.conf`; the settings they keep in `~/.config/tesserarch` are not tied to any compositor |
| `roles/hyprland/files/scripts/vm-modeset-fix` | a workaround for Hyprland's first mode in a virtual machine |

A new entry goes here in the same change that adds it.
