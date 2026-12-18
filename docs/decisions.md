# Decisions

Design decisions for this repository, in the order they were taken. Each one says what was decided
and why.

## 1. Secrets never enter the repository

Nothing secret is versioned: no token, password, key or private address, in code, defaults or docs.
What a machine needs to keep secret stays on that machine, where the command that uses it keeps it,
and a layer passes its settings as variables, never as values copied into this repository.

## 2. The bootstrap script is minimal; provisioning does the rest

The script that initializes a workstation does only what the provisioning tool cannot do for
itself: install that tool, ask the few questions provisioning needs answered, and hand over to it.
Everything else (packages, configuration files, services) belongs to the provisioning tool, Ansible
(decision 3), where it is idempotent, can be checked with a dry run, and runs one step at a time.

## 3. Ansible is the provisioning engine

Provisioning is Ansible against `localhost` in pull mode: the machine provisions itself, with no
external control node. The bootstrap script installs the `ansible` package from the official
repositories and runs the playbook; every step after that is a role, tagged with its name,
idempotent and runnable on its own.

Why: `--check --diff` shows what a run would change before it does, and a role can be run alone
with `--tags`.

## 4. A base and layers: this repository is an Ansible collection

This repository is the base, published as the Ansible collection `alexkander.tesserarch`. A person's
own desktop is a layer: a small repository of their own that pins the base by git tag in its
`requirements.yml`, imports `alexkander.tesserarch.site` and sets the variables that make it theirs,
such as the packages it adds.

Why: a template repository mixes the base's history with the person's own, and every update of the
base becomes a merge. A pinned dependency keeps the two histories apart: the layer moves to a new
release of the base by changing one tag, and nothing personal ever lives in the base.

## 5. Pure Arch: official repositories, Arch's kernel, the AUR through yay

Packages come only from Arch's own `core`, `extra` and `multilib`, through Arch's mirrors, and the
kernel is Arch's `linux`. What is not there comes from the AUR, built with `yay`, which the
`packages` role builds from the AUR itself.

Not used: repositories that replace Arch's binaries with builds of their own, or add their own
kernel and prebuilt AUR packages.

Why: Arch's own packages are the ones its bug trackers and wiki describe, and a kernel built outside
Arch is the first suspect when a machine that runs plain Arch fine misbehaves. Arch is the base
system today, not a requirement of the design: what only Arch has stays in the places the agnostic
rule names.

## 6. Dotfiles are copies, not symlinks

The `dotfiles` role copies `roles/dotfiles/files/<path>` to `~/<path>`, and each role that owns a
program's configuration copies its own the same way. A copy keeps the desktop working when the
checkout moves or is deleted, and `--check --diff` shows a pending change before it lands. The cost
is that an edit in the repository reaches `$HOME` only on the next run. A file replaced by a copy is
kept beside it with a timestamp suffix.
