# Keyboards

The optional `qmk` module builds, flashes, draws and shows the QMK keyboards a layer declares.
`tess module enable qmk` installs the QMK CLI and toolchain, `qmk_firmware` at a pinned release
(`qmk_firmware_version`), keymap-drawer, `tess keyboard`, the layout panel and a binding per
keyboard; `tess module disable qmk` removes them. The module names no keyboard: the keymaps and the
declarations are the layer's.

## Declaring a keyboard

The layer keeps a QMK userspace, `qmk/` at its root by default (`qmk_userspace_dir`), with its
keymaps under `keyboards/<keyboard>/keymaps/<keymap>/`, and lists its keyboards in `qmk_boards`.
The first one is the default of every `tess keyboard` command.

```yaml
qmk_boards:
  corne:
    title: Corne layout                  # the panel's title and the binding's name
    keyboard: crkbd/rev1                 # as qmk compile -kb takes it
    keymap: mine                         # as qmk compile -km takes it
    layout: LAYOUT_split_3x6_3           # the drawing's layout macro, from qmk info
    layers: [BASE, NAV, SYM]             # the keymap's layer enum, in order, without the underscore
    columns: 12                          # keys per row in the drawing
    split: true                          # flash one half at a time
    controllers:                         # optional: one image per controller, as qmk -e values
      promicro: []
      elitec: [BOOTLOADER=atmel-dfu]
    overview: {layers: [BASE, SYM, NAV], columns: 2}   # optional: the panel's first page
    layer_pages: true                    # optional: one more page per layer
    drawings: "{{ playbook_dir }}/docs/corne"           # optional: default <userspace>/drawings/<name>
    shortcut: SHIFT + K                  # optional: SUPER + this opens the panel
```

The keymap's layers are an enum whose names start with `_` (`_BASE`, `_NAV`); `layers` lists them in
the same order, because keymap-drawer only reads numbered layers.

## Commands

```bash
tess keyboard list                     # the declared keyboards
tess keyboard build [BOARD]            # one image per controller, or the one named by --controller
tess keyboard flash [BOARD] [left|right] [--controller C]
tess keyboard draw [BOARD] [--output DIR]
tess keyboard show [BOARD]             # the layout panel; Esc closes it
tess keyboard doctor                   # qmk doctor
```

- **Flashing.** `flash` compiles, then waits for the keyboard to enter its bootloader: press its
  reset button when it says so. A split board is flashed one half at a time, both in turn unless
  one is named. Both halves run the same image; with `EE_HANDS` off, the half on USB acts as the
  left one.
- **Drawing.** `draw` turns the keymap into `keymap.yaml` and SVGs in the board's `drawings`, offline.
  The labels come from the userspace's `keymap-drawer.yaml` when it has one, otherwise from the
  module's own, which holds keymap-drawer's defaults with shorter names. A custom keycode needs a
  label in the userspace's file.
- **The panel.** `show` opens the drawings in a Quickshell panel: the overview first, dark, then one
  page per layer when `layer_pages` is on. `←`/`→`, `h`/`l` or `Tab` move between pages, a digit
  jumps to one, and `Esc`, a click outside or the same binding closes it. Qt draws keymap-drawer's
  CSS wrong, so the panel shows PNGs rendered with librsvg, cached in `~/.cache/tess/keyboard/`.
