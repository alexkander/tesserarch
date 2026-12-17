# Git and commit messages

## History: rebase and fast-forward, never merge

The history stays linear. Several people and sessions may push to `main`, so:

- **Rebase onto `origin/main` before every push**: `git fetch && git rebase origin/main`.
- **Integrate only by fast-forward.** Never create a merge commit, neither with `git merge` nor
  with a plain `git pull`. Set it once per clone:

  ```bash
  git config pull.rebase true
  git config merge.ff only
  ```

- **When two sessions both have work to push**, they agree on an order: one pushes first, the
  other rebases onto it and pushes, and the first fast-forwards. Both finish on the same commit.
- Never force-push `main`.

## Commit messages: Conventional Commits

Every commit message follows [Conventional Commits](https://www.conventionalcommits.org/):

```
<type>(<scope>): <summary>

<body: why, not what>
```

- **type**: `feat` (something new the desktop does), `fix` (a bug), `docs`, `refactor`, `test`,
  `build` (packages, bootstrap), `ci`, `chore` (anything else).
- **scope**: optional; the role or area touched, such as `snapshots`, `theme`, `bar` or `vm`.
- **summary**: imperative, lower case, no trailing period, at most 72 characters.
- A change that breaks an existing machine or its use adds `!` after the scope and a
  `BREAKING CHANGE:` footer saying what to do.
