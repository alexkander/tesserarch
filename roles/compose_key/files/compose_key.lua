local bind, mainMod, settings = ...
local options = settings.kb_options or ""
hl.config({ input = { kb_options = options == "" and "tess:shift_caps_compose" or options .. ",tess:shift_caps_compose" } })
hl.env("INPUT_METHOD", "fcitx")
hl.env("QT_IM_MODULE", "fcitx")
hl.env("XMODIFIERS", "@im=fcitx")
hl.env("SDL_IM_MODULE", "fcitx")
