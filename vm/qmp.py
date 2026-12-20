#!/usr/bin/env python3
import json, os, socket, subprocess, sys, time

SOCK = os.path.join(os.environ.get("VM_DIR", os.path.expanduser("~/.local/share/tesserarch-vm")), "qmp.sock")

KEYMAP = {
    " ": "spc", "\n": "ret", "-": "minus", "=": "equal", "/": "slash", ".": "dot",
    ",": "comma", ";": "semicolon", "'": "apostrophe", "[": "bracket_left",
    "]": "bracket_right", "\\": "backslash", "`": "grave_accent", "\t": "tab",
}
SHIFTED = {
    "_": "minus", "+": "equal", "?": "slash", ">": "dot", "<": "comma", ":": "semicolon",
    '"': "apostrophe", "{": "bracket_left", "}": "bracket_right", "|": "backslash",
    "~": "grave_accent", "!": "1", "@": "2", "#": "3", "$": "4", "%": "5", "^": "6",
    "&": "7", "*": "8", "(": "9", ")": "0",
}

def qmp(cmds):
    s = socket.socket(socket.AF_UNIX)
    s.connect(SOCK)
    f = s.makefile("rw")
    f.readline()
    for c in [{"execute": "qmp_capabilities"}] + cmds:
        f.write(json.dumps(c) + "\n"); f.flush()
        while True:
            r = json.loads(f.readline())
            if "return" in r or "error" in r:
                if "error" in r:
                    sys.exit(f"QMP error: {r['error']}")
                break
    s.close()

def hmp(line):
    return {"execute": "human-monitor-command", "arguments": {"command-line": line}}

def keyname(ch):
    if ch.isalpha():
        return ("shift-" if ch.isupper() else "") + ch.lower()
    if ch.isdigit():
        return ch
    if ch in KEYMAP:
        return KEYMAP[ch]
    if ch in SHIFTED:
        return "shift-" + SHIFTED[ch]
    sys.exit(f"cannot type {ch!r}")

USAGE = """Drive the test VM console over QMP (the socket vm/vm.sh opens in VM_DIR).

  qmp.py shot OUT.png          screenshot of the guest display
  qmp.py type 'text'           type text (use \\n for Enter)
  qmp.py key ctrl-c            send one key combo"""

if len(sys.argv) != 3 or sys.argv[1] not in ("shot", "type", "key"):
    sys.exit(USAGE)
cmd = sys.argv[1]
if cmd == "shot":
    ppm = sys.argv[2] + ".ppm"
    qmp([hmp(f"screendump {ppm}")])
    time.sleep(0.3)
    subprocess.run(["magick", ppm, sys.argv[2]], check=True)
    os.remove(ppm)
elif cmd == "type":
    text = sys.argv[2].encode().decode("unicode_escape")
    s = socket.socket(socket.AF_UNIX); s.connect(SOCK); f = s.makefile("rw"); f.readline()
    def send(c):
        f.write(json.dumps(c) + "\n"); f.flush()
        while True:
            r = json.loads(f.readline())
            if "return" in r or "error" in r:
                return r
    send({"execute": "qmp_capabilities"})
    # With the default 100 ms hold, overlapping sendkey calls drop characters.
    for ch in text:
        send(hmp(f"sendkey {keyname(ch)} 20"))
        time.sleep(0.06)
    s.close()
elif cmd == "key":
    qmp([hmp(f"sendkey {sys.argv[2]}")])
