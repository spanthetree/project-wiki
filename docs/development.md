# Development

## Checks

- `tests/lint.sh`: bash and Python syntax, shellcheck, PowerShell parsing (with pwsh). Seconds; run it before every commit.
- `tests/run.sh [-i image] [-v] [scenario]`: each scenario in fresh `ubuntu:24.04` and `ubuntu:26.04` containers (needs
  docker). `artifacts` tests the default root, a custom root and linked worktree discovery; `wiki` covers the commands, hooks, `agent-wiki`, the move from
  dotfiles' layout and uninstall.
  Run `tests/run.sh concurrent` for handoff and log merging, checkout locking, archival, historical search and
  conflicts that require manual resolution. It uses two clones and a temporary bare remote. Add to a scenario for each change rather than testing by hand.
- CI (`.github/workflows/checks.yml`) runs both, and gitleaks over the whole history.

## Releasing

Semver: a new feature is minor, a fix is patch, a change that needs manual steps on existing machines is major.

1. Add a `## [X.Y.Z] - date` section to `CHANGELOG.md`, and its compare link at the bottom.
2. Commit, then `git tag -a vX.Y.Z -m vX.Y.Z && git push && git push --tags`.
3. `gh release create vX.Y.Z --title vX.Y.Z --notes-file <the section> --verify-tag --latest`.
