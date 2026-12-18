export PATH="$HOME/.local/bin:$PATH"
export EDITOR=nano VISUAL=nano

[[ -f ~/.bashrc ]] && . ~/.bashrc

if [[ -z $WAYLAND_DISPLAY && $XDG_VTNR == 1 && -x ~/.local/bin/start-desktop ]]; then
  exec ~/.local/bin/start-desktop
fi
