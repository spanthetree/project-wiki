<p align="center">
  <img src="docs/logo.svg" alt="project-wiki: Project wiki for coding agents in the browser. wiki, agent-wiki, artifacts, Claude Code, Codex, OpenCode" width="780">
</p>

<p align="center">
  <a href="https://github.com/spanthetree/project-wiki/actions/workflows/checks.yml"><img src="https://img.shields.io/github/actions/workflow/status/spanthetree/project-wiki/checks.yml?branch=main&label=checks&style=flat-square&labelColor=262335&color=36f9f6" alt="checks"></a>
  <a href="https://github.com/spanthetree/project-wiki/releases/latest"><img src="https://img.shields.io/github/v/release/spanthetree/project-wiki?style=flat-square&labelColor=262335&color=ff7edb" alt="latest release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/spanthetree/project-wiki?style=flat-square&labelColor=262335&color=b893ce" alt="MIT license"></a>
  <img src="https://img.shields.io/badge/runs_on-Linux_%7C_WSL-fede5d?style=flat-square&labelColor=262335" alt="runs on Linux and WSL">
</p>

```sh
ghq get spanthetree/project-wiki                                   # or: git clone https://github.com/spanthetree/project-wiki
"$(ghq root)/github.com/spanthetree/project-wiki/install.sh"       # --check, --uninstall
```

A project wiki is a git repo of Markdown pages, one folder per project and per task, that coding agents read at the start of a session and update before they stop. project-wiki keeps those wikis in step with your repos and your agents, and lets you browse wikis and files from a directory you choose. Part of [dotfiles](https://github.com/spanthetree/dotfiles), which installs it, and installable on its own.

- **`wiki`** routes each repo to the wiki that tracks it, gives new repos a project page, and adds Claude Code hooks: a session that starts in a tracked repo (or names one) is told to read the item and to write its handoff. The Claude Code backstop can draft a missing handoff from a transcript.
- **[`wiki handoff`](docs/wiki.md#publishing-and-recovering-handoffs)** saves a dated entry and updates the log. Publishing is opt-in. Independent additions can merge across machines. Search older entries with `wiki search <query> --all`.
- **`agent-wiki start | check`** is the same start and handoff check for any agent (Codex, OpenCode, Claude Code), with no hooks needed.
- **`artifacts`** serves your projects on `127.0.0.1:8765`. It shows recent files by project, your wikis as a filterable tree of items, and Markdown rendered with diagrams, checkboxes and callouts. `artifacts url <file>` prints a file's address. Discovery skips linked Git worktrees.

## Choose your project directory

Atlas defaults to `~/Software`. You can point it wherever your projects live. In
`~/.config/project-wiki/artifacts`, add or update the `root` line. Keep any existing firewall setting.

```ini
root=~/Projects
```

Run `systemctl --user restart artifacts`. The root controls what Atlas discovers and serves, including
what other machines can read if you enabled network access. See [browser settings](docs/artifacts.md#choose-a-root).

If you also use `wiki` and `agent-wiki`, [set `GHQ_ROOT` and your wiki routes](docs/wiki.md#setting-up-a-machine)
to match your checkout locations.

## Docs

| Doc | Covers |
|---|---|
| [Install](docs/install.md) | on its own or through dotfiles, checkout location, forks, per-machine files, uninstall |
| [Wikis](docs/wiki.md) | routes, `wiki` commands, the Claude Code hooks, `agent-wiki`, the shared schema |
| [Artifacts](docs/artifacts.md) | the browser view, who can reach it, the sandbox, a reverse proxy |
| [Layout](docs/layout.md) | what each file in the repo is and where it is linked |
| [Development](docs/development.md) | versioning, checks and CI |
| [Changelog](CHANGELOG.md) | every release |

## Contributing

Pull requests are accepted only for verified bug fixes and interface improvements. For anything else, fork it and maintain your own copy however you like.

## License

[MIT](LICENSE)
