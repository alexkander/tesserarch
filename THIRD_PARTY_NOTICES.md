# Third-party notices

## Omarchy

<https://github.com/omacom/omarchy>, MIT licence. These files hold material taken from it:

| File | What comes from Omarchy |
| --- | --- |
| `roles/hyprland/files/hyprland.lua` | A few settings and the key-sending helper of Omarchy's Hyprland configuration |
| `roles/compose_key/files/XCompose` | Omarchy's emoji Compose sequences, unchanged |
| `roles/compose_key/files/xkb/`, `roles/compose_key/files/fcitx5/`, `roles/compose_key/files/*.service`, `roles/compose_key/files/fcitx.conf` | Omarchy's `Shift + Caps Lock` XKB option, renamed, its Fcitx5 settings, user unit, D-Bus activation and environment |
| `roles/tmux/files/tmux.conf` | Omarchy's `tmux.conf`: its key bindings and theme, with the help popup changed and this repo's settings added at the end |
| `roles/theme/vars/catppuccin.yml`, `roles/theme/vars/catppuccin-latte.yml` | The colour names and values of Omarchy's `catppuccin` and `catppuccin-latte` themes |
| `roles/docker/defaults/main.yml`, `roles/docker/tasks/install.yml` | Omarchy's Docker daemon settings (bridge, DNS, log limits) and its resolved listener on the Docker bridge |

```
Copyright (c) David Heinemeier Hansson

Permission is hereby granted, free of charge, to any person obtaining
a copy of this software and associated documentation files (the
"Software"), to deal in the Software without restriction, including
without limitation the rights to use, copy, modify, merge, publish,
distribute, sublicense, and/or sell copies of the Software, and to
permit persons to whom the Software is furnished to do so, subject to
the following conditions:

The above copyright notice and this permission notice shall be
included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE
LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION
OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION
WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
```

## Catppuccin

<https://github.com/catppuccin/catppuccin>, MIT licence. The colours of
`roles/theme/vars/catppuccin.yml` (Mocha) and `roles/theme/vars/catppuccin-latte.yml` (Latte) are
Catppuccin's palette.

```
MIT License

Copyright (c) 2021 Catppuccin

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```
