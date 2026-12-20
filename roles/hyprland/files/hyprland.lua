hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = 1,
})

local terminal    = "alacritty"

hl.on("hyprland.start", function ()
  hl.exec_cmd("$HOME/.config/hypr/scripts/vm-modeset-fix")
  hl.exec_cmd("quickshell")
end)

-- The login screen starts Hyprland without a login shell, so ~/.bash_profile never sets these.
local home = os.getenv("HOME")
if not (os.getenv("PATH") or ""):find(home .. "/.local/bin", 1, true) then
    hl.env("PATH", home .. "/.local/bin:" .. (os.getenv("PATH") or ""))
end
hl.env("EDITOR", "nano")
hl.env("VISUAL", "nano")

local settings = dofile(os.getenv("HOME") .. "/.config/hypr/settings.lua")

hl.curve("easeOutQuint",   { type = "bezier", points = { {0.23, 1},    {0.32, 1}    } })
hl.curve("easeInOutCubic", { type = "bezier", points = { {0.65, 0.05}, {0.36, 1}    } })
hl.curve("linear",         { type = "bezier", points = { {0, 0},       {1, 1}       } })
hl.curve("almostLinear",   { type = "bezier", points = { {0.5, 0.5},   {0.75, 1}    } })
hl.curve("quick",          { type = "bezier", points = { {0.15, 0},    {0.1, 1}     } })

hl.curve("easy",           { type = "spring", mass = 1, stiffness = 238.1191, damping = 24.21279333 })

hl.animation({ leaf = "global",        enabled = true,  speed = 10,   bezier = "default" })
hl.animation({ leaf = "border",        enabled = true,  speed = 5.39, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows",       enabled = true,  speed = 4.79, spring = "easy" })
hl.animation({ leaf = "windowsIn",     enabled = true,  speed = 4.1,  spring = "easy",         style = "popin 87%" })
hl.animation({ leaf = "windowsOut",    enabled = true,  speed = 1.49, bezier = "linear",       style = "popin 87%" })
hl.animation({ leaf = "fadeIn",        enabled = true,  speed = 1.73, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut",       enabled = true,  speed = 1.46, bezier = "almostLinear" })
hl.animation({ leaf = "fade",          enabled = true,  speed = 3.03, bezier = "quick" })
hl.animation({ leaf = "layers",        enabled = true,  speed = 3.81, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn",      enabled = true,  speed = 4,    bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true,  speed = 1.5,  bezier = "linear",       style = "fade" })
hl.animation({ leaf = "fadeLayersIn",  enabled = true,  speed = 1.79, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true,  speed = 1.39, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces",    enabled = true,  speed = 1.94, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesIn",  enabled = true,  speed = 1.21, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesOut", enabled = true,  speed = 1.94, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "zoomFactor",    enabled = true,  speed = 7,    bezier = "quick" })

hl.gesture({
    fingers = 3,
    direction = "horizontal",
    action = "workspace"
})

local mainMod = "SUPER"

-- The bar's keybindings list runs a binding through hyprctl dispatch, which reads this global.
tesserarch_bindings = {}

local function bind(keys, description, dispatcher, opts)
    keys = settings.bindings[description] or keys
    if keys == "" then return end
    opts = opts or {}
    opts.description = description
    tesserarch_bindings[description] = dispatcher
    return hl.bind(keys, dispatcher, opts)
end

-- Down and up apart: a single send_shortcut can leave the key stuck repeating (hyprwm/Hyprland discussion 14099).
local function sendKeys(mods, key)
    return function()
        hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "down" }))
        hl.timer(function()
            hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "up" }))
        end, { timeout = 50, type = "oneshot" })
    end
end

local function activeIsTerminal()
    local window = hl.get_active_window()
    for _, tag in ipairs(window and window.tags or {}) do
        if tag:gsub("%*$", "") == "terminal" then
            return true
        end
    end
    return false
end

local function inAppOrTerminal(appKeys, terminalKeys)
    return function()
        if activeIsTerminal() then terminalKeys() else appKeys() end
    end
end

bind(mainMod .. " + RETURN", "Terminal", hl.dsp.exec_cmd(terminal))
bind(mainMod .. " + W", "Close window", hl.dsp.window.close())
bind(mainMod .. " + ESCAPE", "Exit Hyprland", hl.dsp.exec_cmd("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"))
bind(mainMod .. " + SPACE", "Launch apps", hl.dsp.exec_cmd("quickshell ipc call launcher toggle"))
bind(mainMod .. " + ALT + SPACE", "Menu", hl.dsp.exec_cmd("quickshell ipc call menu toggle"))
bind(mainMod .. " + K", "Keybindings", hl.dsp.exec_cmd("quickshell ipc call launcher keys"))
bind("XF86AudioRaiseVolume",  "Volume up",       hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+; quickshell ipc call osd volume"), { locked = true, repeating = true })
bind("XF86AudioLowerVolume",  "Volume down",     hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-; quickshell ipc call osd volume"), { locked = true, repeating = true })
bind("XF86AudioMute",         "Mute",            hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle; quickshell ipc call osd volume"), { locked = true })
bind("XF86AudioMicMute",      "Mute microphone", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle; quickshell ipc call osd microphone"), { locked = true })
bind("XF86MonBrightnessUp",   "Brightness up",   hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+; quickshell ipc call osd brightness"), { locked = true, repeating = true })
bind("XF86MonBrightnessDown", "Brightness down", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-; quickshell ipc call osd brightness"), { locked = true, repeating = true })
bind("XF86AudioNext",  "Next track",               hl.dsp.exec_cmd("playerctl next"),       { locked = true })
bind("XF86AudioPause", "Play or pause",            hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
bind("XF86AudioPlay",  "Play or pause (play key)", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
bind("XF86AudioPrev",  "Previous track",           hl.dsp.exec_cmd("playerctl previous"),   { locked = true })
bind(mainMod .. " + CTRL + N", "Network", hl.dsp.exec_cmd("quickshell ipc call network toggle"))
bind(mainMod .. " + CTRL + ALT + B", "Battery", hl.dsp.exec_cmd("quickshell ipc call battery toggle"))
bind(mainMod .. " + CTRL + B", "Bluetooth", hl.dsp.exec_cmd("quickshell ipc call bluetooth toggle"))
bind(mainMod .. " + CTRL + ALT + D", "Calendar", hl.dsp.exec_cmd("quickshell ipc call calendar toggle"))
bind(mainMod .. " + CTRL + ALT + W", "Weather", hl.dsp.exec_cmd("quickshell ipc call weather toggle"))
bind(mainMod .. " + CTRL + L", "Lock screen", hl.dsp.exec_cmd("pidof hyprlock || hyprlock"))
bind(mainMod .. " + CTRL + ALT + C", "Stay awake", hl.dsp.exec_cmd("quickshell ipc call idle toggle"))
bind(mainMod .. " + CTRL + ALT + M", "System monitor", hl.dsp.exec_cmd("quickshell ipc call sysmon toggle"))
bind(mainMod .. " + CTRL + V", "Clipboard history", hl.dsp.exec_cmd("quickshell ipc call clipboard toggle"))
bind("PRINT", "Screenshot", hl.dsp.exec_cmd("$HOME/.local/bin/tess capture screenshot"))
bind(mainMod .. " + ALT + COMMA", "Edit last screenshot", hl.dsp.exec_cmd("$HOME/.local/bin/tess capture edit"))
bind(mainMod .. " + PRINT", "Color picker", hl.dsp.exec_cmd("$HOME/.local/bin/tess capture color"))
bind("ALT + PRINT", "Screen recording", hl.dsp.exec_cmd("$HOME/.local/bin/tess capture record"))
bind(mainMod .. " + CTRL + D", "Displays", hl.dsp.exec_cmd("quickshell ipc call display toggle"))
bind("XF86Display", "Displays (function key)", hl.dsp.exec_cmd("quickshell ipc call display toggle"))
bind(mainMod .. " + CTRL + U", "System updates", hl.dsp.exec_cmd("quickshell ipc call updates toggle"))
bind(mainMod .. " + CTRL + A", "Audio", hl.dsp.exec_cmd("quickshell ipc call audio toggle"))
bind(mainMod .. " + SHIFT + ALT + COMMA", "Notification history", hl.dsp.exec_cmd("quickshell ipc call notifications toggle"))
bind(mainMod .. " + CTRL + ALT + COMMA", "Toggle do not disturb", hl.dsp.exec_cmd("quickshell ipc call notifications toggleQuiet"))
bind(mainMod .. " + CTRL + SPACE", "Next wallpaper", hl.dsp.exec_cmd("quickshell ipc call wallpaper next"))
bind(mainMod .. " + C", "Copy", inAppOrTerminal(sendKeys("CTRL", "C"), sendKeys("CTRL SHIFT", "C")))
bind(mainMod .. " + V", "Paste", inAppOrTerminal(sendKeys("CTRL", "V"), sendKeys("CTRL SHIFT", "V")))
bind(mainMod .. " + X", "Cut", sendKeys("CTRL", "X"))
bind(mainMod .. " + A", "Select all", sendKeys("CTRL", "A"))
bind(mainMod .. " + T", "Toggle window floating", hl.dsp.window.float({ action = "toggle" }))
bind(mainMod .. " + P", "Pseudo-tile window", hl.dsp.window.pseudo())
bind(mainMod .. " + J", "Toggle window split", hl.dsp.layout("togglesplit"))

bind(mainMod .. " + left",  "Focus left",  hl.dsp.focus({ direction = "left" }))
bind(mainMod .. " + right", "Focus right", hl.dsp.focus({ direction = "right" }))
bind(mainMod .. " + up",    "Focus up",    hl.dsp.focus({ direction = "up" }))
bind(mainMod .. " + down",  "Focus down",  hl.dsp.focus({ direction = "down" }))

bind(mainMod .. " + G",                 "Toggle window grouping",         hl.dsp.group.toggle())
bind(mainMod .. " + ALT + G",           "Move active window out of group", hl.dsp.window.move({ out_of_group = true }))
bind(mainMod .. " + ALT + left",        "Move window to group on left",   hl.dsp.window.move({ into_group = "l" }))
bind(mainMod .. " + ALT + right",       "Move window to group on right",  hl.dsp.window.move({ into_group = "r" }))
bind(mainMod .. " + ALT + up",          "Move window to group on top",    hl.dsp.window.move({ into_group = "u" }))
bind(mainMod .. " + ALT + down",        "Move window to group on bottom", hl.dsp.window.move({ into_group = "d" }))
bind(mainMod .. " + ALT + TAB",         "Next window in group",           hl.dsp.group.next())
bind(mainMod .. " + SHIFT + ALT + TAB", "Previous window in group",       hl.dsp.group.prev())
bind(mainMod .. " + CTRL + left",       "Previous tab in group",          hl.dsp.group.prev())
bind(mainMod .. " + CTRL + right",      "Next tab in group",              hl.dsp.group.next())
hl.bind(mainMod .. " + ALT + mouse_down", hl.dsp.group.next())
hl.bind(mainMod .. " + ALT + mouse_up",   hl.dsp.group.prev())

for i = 1, 5 do
    -- By keycode: SUPER + ALT + a digit can arrive as its shifted symbol on some layouts.
    bind(mainMod .. " + ALT + code:" .. (i + 9), "Switch to group window " .. i, hl.dsp.group.active({ index = i }))
    bind(mainMod .. " + " .. i,         "Switch to workspace " .. i,      hl.dsp.focus({ workspace = i }))
    bind(mainMod .. " + SHIFT + " .. i, "Move window to workspace " .. i, hl.dsp.window.move({ workspace = i }))
end

bind(mainMod .. " + S",         "Toggle scratchpad",         hl.dsp.workspace.toggle_special("magic"))
bind(mainMod .. " + ALT + S", "Move window to scratchpad", hl.dsp.window.move({ workspace = "special:magic" }))

bind(mainMod .. " + mouse_down", "Next workspace",     hl.dsp.focus({ workspace = "e+1" }))
bind(mainMod .. " + mouse_up",   "Previous workspace", hl.dsp.focus({ workspace = "e-1" }))

hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Quickshell fades between wallpapers itself; Hyprland's layer fade would add a second one on each Quickshell start.
hl.layer_rule({ match = { namespace = "^wallpaper$" }, no_anim = true, animation = "none" })

hl.window_rule({
    name  = "float-screenshot-editor",
    match = { class = "^(com\\.gabm\\.satty)$" },

    float  = true,
    size   = { "(monitor_w*0.9)", "(monitor_h*0.9)" },
    center = true,
})

hl.window_rule({
    name  = "tag-terminals",
    match = { class = "^(Alacritty)$" },

    tag = "+terminal",
})

hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },

    suppress_event = "maximize",
})

hl.window_rule({
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },

    no_focus = true,
})

hl.window_rule({
    name  = "move-hyprland-run",
    match = { class = "hyprland-run" },

    move  = "20 monitor_h-120",
    float = true,
})

local theme = loadfile(os.getenv("HOME") .. "/.config/hypr/theme.lua")
if theme then theme() end

local modules = io.popen('ls "$HOME"/.config/hypr/modules/*.lua 2>/dev/null')
for path in modules:lines() do
    local module = loadfile(path)
    if module then module(bind, mainMod, settings) end
end
modules:close()

local layer = loadfile(os.getenv("HOME") .. "/.config/hypr/layer.lua")
if layer then layer(bind, mainMod) end

local machine = loadfile(os.getenv("HOME") .. "/.config/hypr/local.lua")
if machine then machine(bind, mainMod) end
