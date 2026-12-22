# Install

Linux or WSL, as your own user (it asks for `sudo` only to install missing apt packages). Needs `git`, `python3` and
`curl`; user systemd runs the artifacts server where it's available.

## On its own

```sh
ghq get spanthetree/project-wiki
"$(ghq root)/github.com/spanthetree/project-wiki/install.sh"
```

Without [ghq](https://github.com/x-motemen/ghq), clone it anywhere and run `install.sh` from there. Re-run it after
a `git pull`: it changes only what's out of date.

| Option | Does |
|---|---|
| (none) | apt `python3-markdown python3-pygments` if missing, a local `mermaid.min.js`, the links ([layout](layout.md)), the artifacts service, and the Claude Code hooks while a wiki is configured |
| `--check` | reports what's missing or out of date, changes nothing; exit 1 if anything is |
| `--uninstall` | takes it all out again (see below) |
| `--no-deps` | skips apt and the mermaid download, for a caller that installs them itself |

[Choose the directory Atlas serves](artifacts.md#choose-a-root) and [configure your wiki routes](wiki.md#setting-up-a-machine).

## Through dotfiles

[dotfiles](https://github.com/spanthetree/dotfiles) installs it as one entry in its `packages.yaml`: `install.cmd`
clones this repo and runs `install.sh`, and `install.cmd --uninstall` runs `install.sh --uninstall`.

- **Where the checkout goes.** As a ghq project, `$GHQ_ROOT/github.com/spanthetree/project-wiki`, when ghq is set
  up; otherwise `~/.local/share/project-wiki/repo`. It is a real git checkout either way, so changes made on one
  machine can be committed and pulled on the others.
- **Updates.** The installer clones the repo when it's missing. Afterwards it pulls only when the checkout is on
  its branch, has no local changes and can fast-forward; otherwise it leaves it alone and says why. It never
  overwrites your work.
- **Forks.** The entry installs `github.com/spanthetree/project-wiki`. To install your own fork, change the URL in
  that entry (or in a per-machine `~/.config/dotfiles/packages.yaml`), or remove the entry to go without it.

Machines that had dotfiles before it split project-wiki out (dotfiles 8.x) move over on their next
`install.cmd`: the old links go, and `install.sh` moves `~/.config/dotfiles/{wikis,artifacts,artifacts-url}` to
`~/.config/project-wiki/`, and points each wiki's `CLAUDE.md` at the schema's new place (left uncommitted
in the wiki). Nothing to do by hand.

## Per-machine files

None of these are in the repo; each machine has its own.

| File | Says |
|---|---|
| `~/.config/project-wiki/wikis` | which wikis this machine has, and the repos each takes ([wikis](wiki.md)) |
| `~/.config/project-wiki/artifacts` | `root=~/Projects` selects the served directory (default `~/Software`). `firewall=open`: other machines may reach the artifacts server ([artifacts](artifacts.md)) |
| `~/.config/project-wiki/artifacts-url` | the server's address behind a reverse proxy |
| `PROJECT_WIKIS` | more wikis, colon-separated (they take no new repos) |

## Uninstall

`install.sh --uninstall` takes out the Claude Code hooks (only its own), stops and disables the artifacts service,
removes the WSL firewall rule, the links and the mermaid copy, and puts back any file a link replaced. It keeps your wikis, `~/.config/project-wiki`, the
state in `~/.local/state/project-wiki` and the apt packages.
