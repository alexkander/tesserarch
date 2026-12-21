# Thermal tests

`tools/thermal-test` measures how a machine cools under sustained CPU load, so that a hardware change
(new thermal paste, a cleaned fan) or a software one (another kernel, a power profile, a driver) can
be judged by numbers rather than by feel. It runs from the checkout and installs nothing: no role
runs it, and it needs only Python's standard library. `stress-ng` and `powerprofilesctl` are used when present.

Two runs are only comparable if they follow the same protocol. This document is that protocol.

## The test

| | |
| --- | --- |
| Phases | 300 s idle, 900 s full load, 300 s cooldown — 25 minutes in all |
| Load | `stress-ng --cpu 0 --cpu-method matrixprod --quiet` when `stress-ng` is on the PATH; otherwise one Python busy loop per CPU |
| Sampling | once a second, through every phase |

- Both loads keep every CPU the process may run on busy, whatever the machine.
- `matrixprod` is a dense floating-point load that keeps the package near its power limit; the Python
  loop is lighter and draws less power. The load used is stored in each run as `load`, and
  `compare` marks two runs with different loads as not comparable. For runs to compare across
  machines, install `stress-ng` first (`sudo pacman -S --needed stress-ng`); the
  tool never installs it.
- The idle phase gives the baseline; the cooldown phase shows how quickly the heat goes.

Each second the tool records:

| Column | Source |
| --- | --- |
| Package and per-core temperature | the `coretemp` hwmon on Intel, `k10temp` or `zenpower` on AMD |
| Average frequency of all CPUs | `/sys/devices/system/cpu/cpu*/cpufreq/scaling_cur_freq` |
| Fan speed | the first hwmon exposing `fan1_input` |
| Package power | difference of the `package-0` powercap counter's `energy_uj` between samples |
| Thermal throttle counters | `/sys/devices/system/cpu/cpu*/thermal_throttle/*_throttle_count` (Intel only) |

The command, the method and the sampling interval are fixed in the tool (`STRESS`, `BURN`,
`SAMPLE_S`). Changing them makes every new run incomparable with the stored ones.

## Conditions

Everything except the change under test must be the same in both runs. The tool records the state it
starts in, prints a warning for the conditions marked *warned*, and stores them all in
`summary.json`.

| Condition | Required | Recorded |
| --- | --- | --- |
| Power | On AC | `ac_online` — warned |
| Battery | Not charging; charging heats the chassis | `battery_status` — warned |
| Uptime | At least 10 minutes since boot, so boot-time work has settled | `uptime_min` — warned |
| Other load | Nothing running: close the browser, stop Docker containers. 1-minute load ≤ 1 | `load_1m` — warned |
| Turbo | Enabled | `turbo` — warned |
| Load | The same in both runs | `load`, `cpus` — warned when it is the Python loop |
| Power profile | The same in both runs | `power_profile`, `governor`, `epp` |
| Room | Same temperature within 1–2 °C; read it from a thermometer and pass `--ambient` | `ambient_c` |
| Placement | Same hard, flat surface, lid open, vents clear, no stand or cooling pad | not recordable |
| Software | A different OS or kernel is fine when that is what is being tested | `os`, `kernel` |

## Running it

```bash
sudo chmod o+r /sys/class/powercap/intel-rapl:0/energy_uj   # power figures
tools/thermal-test run before-repaste --ambient 24.5
sudo chmod o-r /sys/class/powercap/intel-rapl:0/energy_uj   # closed again
tools/thermal-test list
tools/thermal-test compare 2026-10-15-before-repaste 2026-10-15-after-repaste
```

The `chmod` lines are optional: without them the power columns stay empty. The counter is closed
to other users because its readings leak secrets through power analysis (CVE-2020-8694), so it is
opened for the run only, and a reboot closes it too. The tool prints the path of
the counter it found when it cannot read it. Leave the machine untouched for the 25 minutes.

`tools/thermal-test summary <run> [--ambient C]` rebuilds a run's summary and report from
`samples.csv`: for correcting the ambient temperature after the fact, or for picking up metrics added
to the tool later, without repeating the run.

## Where results go

Results are this machine's data, never the repository's. They go to
`$XDG_STATE_HOME/tess/thermal/` (`~/.local/state/tess/thermal/`), or to the folder given with `--dir`
before the command:

```
<dir>/<machine>/<os>/
  <date>-<label>/
    samples.csv                   one row per second
    summary.json                  the metrics, the machine, and the conditions above
    report.md                     the same as a table
  compare-<run_a>-vs-<run_b>.md
```

`<machine>` comes from DMI (vendor and model) and `<os>` from the `ID` of `/etc/os-release`, so another
computer, or another system on the same one, writes beside these results instead of over them.

## For agents

An agent can run the test without asking for anything to be installed:

- Run it in the background: the full protocol takes 25 minutes, longer than one shell command may
  last. `--idle`, `--load` and `--cool` shorten it for a quick check, but a shortened run compares
  only with runs of the same durations.
- Pass `--json` to `run` or `summary` to get the summary as JSON, with the run's folder in `dir`.
- The warnings go to stderr. Report them with the result: a run on battery, with a busy machine or
  with the Python load is not comparable with a clean one.
- Do not run it while the owner is working on the machine: it keeps every CPU at 100 % for the load
  phase. Ask first.
- The power figures need the `chmod` above, which needs `sudo`: ask the owner to run it and to close
  the counter again afterwards, or report power as missing.

## Reading the numbers

- **Compare temperatures at the same power.** A better cooler often lets the CPU draw more power and
  end up as hot as before; the gain is then in watts and clocks, not degrees.
- **Steady state** is the second half of the load phase. Laptops usually reach it power-limited by
  firmware, so it shows temperature and fan speed at a fixed power more than raw cooling capacity.
- **Load min 1-4** sits between the short boost and the firmware's long-term limit, the window where
  cooling matters most — but only when that limit kicks in at the same moment in both runs. Check
  `samples.csv` before trusting those rows.
- **Throttle events** only exist on Intel; on AMD they read 0.
- **Cooldown times** are only useful on machines that cool slowly; a laptop package usually falls below
  60 °C within seconds.
