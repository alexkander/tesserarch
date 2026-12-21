# Releasing a version

The base is released by tag, and layers pin it, so a release is a promise that what the tag points
to stays there.

1. The CHANGELOG's *Unreleased* entries go under `## X.Y.Z - YYYY-MM-DD`, with an empty
   *Unreleased* above. A change that makes an existing machine or layer do something by hand is
   marked **Breaking** and says what to do; it raises the minor version while the major one is 0.
2. `version` in `galaxy.yml` becomes `X.Y.Z`.
3. One commit, `chore(release): X.Y.Z`, then an annotated tag `vX.Y.Z` on it, pushed with `main`.
   A tag is never moved or deleted once pushed: a mistake is a new release.
4. Every layer the owner keeps moves its `requirements.yml` to the new release, pinned by the tag's
   commit (`git rev-parse vX.Y.Z^{}`), runs `ansible-playbook --syntax-check site.yml` against it,
   and commits `build: pin tesserarch at vX.Y.Z`.
