export PATH="$HOME/.local/bin:$PATH"
export EDITOR=nano VISUAL=nano

for profile in "${XDG_CONFIG_HOME:-$HOME/.config}"/tesserarch/profile.d/*.sh; do
  [[ -r $profile ]] && . "$profile"
done
unset profile

[[ -f ~/.bashrc ]] && . ~/.bashrc

if [[ -z $WAYLAND_DISPLAY && $XDG_VTNR == 1 && -x ~/.local/bin/start-desktop ]]; then
  exec ~/.local/bin/start-desktop
fi
