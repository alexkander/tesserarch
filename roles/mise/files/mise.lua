local shims = os.getenv("HOME") .. "/.local/share/mise/shims"
if not (os.getenv("PATH") or ""):find(shims, 1, true) then
    hl.env("PATH", shims .. ":" .. (os.getenv("PATH") or ""))
end
