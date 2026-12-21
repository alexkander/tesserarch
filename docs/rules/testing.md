# Testing a change

A change is done when it was run, not when it reads right. What to run depends on what it touches;
say in the commit or the hand-off what was run and what was not.

## Always

- `ansible-lint` at the root passes, and `ansible-playbook --syntax-check site.yml` too.
- A shell script passes `bash -n` (and `shellcheck` where installed); a Python one compiles.

## A role, without touching the machine

Run the role alone against a scratch home, never the real one:

```bash
T=$(mktemp -d)
mkdir -p "$T/home/.config" "$T/tmp"
printf -- '- hosts: localhost\n  gather_facts: true\n  roles: [alexkander.tesserarch.<role>]\n' > "$T/p.yml"
ansible-galaxy collection install --force --no-deps -p .collections .
HOME=$T/home XDG_CONFIG_HOME=$T/home/.config XDG_STATE_HOME=$T/home/.local/state \
XDG_DATA_HOME=$T/home/.local/share ANSIBLE_COLLECTIONS_PATH=$PWD/.collections \
ANSIBLE_LOCAL_TEMP=$T/tmp ansible-playbook -i localhost, -c local "$T/p.yml" \
  -e ansible_become=false -e '{"<role>_pacman": []}'
```

- Every `XDG_*` variable points into the scratch home too: a test that moved only `HOME` once
  rewrote the real git identity.
- Package lists are emptied as JSON (`-e '{"x_pacman": []}'`); `-e x=[]` passes the string `[]`.
- Run it twice: the second run reports `changed=0`. For a module, run it with its name in `modules`,
  again without, and check the removal leaves nothing behind.

## A panel

Quickshell runs headless under `sway --headless` with the bar's files copied to a scratch
directory; open the panel through its IPC target, take a screenshot with `grim`, look at it, and
check it from the keyboard as the [panel rules](panels.md) ask. Delete the screenshots after.

## Never without the owner

- No `./bootstrap.sh`, `sudo`, or task with `become` on the owner's real machine: they change the
  system, and sudo asks for a password only the owner types. Write the change, test it as above, and
  give the owner the one command to run.
- Nothing that loads the machine (`tools/thermal-test run`) or changes its network, clipboard,
  dconf settings or user services while the owner works on it.
- The whole playbook runs in the test VM (`vm/vm.sh`), which is the place for what needs root.
