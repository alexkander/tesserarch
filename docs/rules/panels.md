# Panels and menus: usable from the keyboard alone

Every panel, menu or picker on the desktop, in Quickshell or anything else, must be fully usable
without the mouse:

- its shortcut opens it with the focus already on the first useful item;
- the arrows (and `j`/`k`, or `Tab` and `Shift + Tab` where a search field takes the letters) move
  between the items, `Enter` acts on the selected one and `Esc` closes it;
- a click outside it closes it, as `Esc` does;
- the selected item is visibly marked, apart from any "active" or "connected" state.

The mouse keeps working too, and hovering moves the same selection. Check a new panel from the
keyboard before calling it done.

## Reaching the compositor

A panel never imports `Quickshell.Hyprland` nor runs `hyprctl`. It asks `Compositor.qml`, which
loads the backend for the compositor it runs in (`CompositorHyprland.qml` today) and offers the
same properties and functions whatever that is. What a panel needs and the wrapper lacks is added
to the wrapper and to every backend, never around them.

## Settings

What a person may want gone from the bar gets a key in `bar_settings` (`roles/bar/defaults/main.yml`),
which the `bar` role writes to `Settings.qml`; the bar reads it as `settings.<key>`, and a layer
changes it through `bar_settings_extra`.

## Colours and fonts

Colours come from `Theme.qml`, which the `theme` role writes from the palette; a panel never
writes a colour of its own.
