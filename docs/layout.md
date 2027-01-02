# Layout

What each file is, and where `install.sh` links it. `~/.agents/rules/` is where agents other than Claude Code (Codex,
OpenCode, through agents-dotfiles) find rules.

| File | Linked to | What |
|---|---|---|
| `install.sh` | | the installer: `--check`, `--uninstall`, `--no-deps` |
| `wiki/wiki` | `~/.local/bin/wiki`, `~/.local/bin/agent-wiki` | keeps wikis in step with repos and Claude Code; as `agent-wiki`, start and check for any agent |
| `wiki/schema.md` | `~/.config/project-wiki/schema.md` | the schema every wiki shares |
| `wiki/claude-rule.md` | `~/.claude/rules/project-wiki.md`, `~/.agents/rules/wiki.md` | tells agents how wikis work here |
| `artifacts/artifacts` | `~/.local/bin/artifacts` | the server; `artifacts url <file>` |
| `artifacts/artifacts.service` | `~/.config/systemd/user/artifacts.service` | runs it (enabled by the installer) |
| `artifacts/ui/` | (read in place) | the front page (plain JS, no build), its favicon and its font, Departure Mono (OFL) |
| `artifacts/claude-rule.md` | `~/.claude/rules/project-wiki-artifacts.md`, `~/.agents/rules/artifacts.md` | tells agents to print a file's address |
| `artifacts/firewall.ps1` | (run elevated on WSL) | the Hyper-V firewall rule for port 8765, private networks only |
| `tests/` | | `lint.sh`, and `run.sh` with its scenarios in fresh Ubuntu containers |

In a wiki checkout, each item has a `handoff.md`. The writer creates `handoff-archive.md` beside it when older
entries move out. Both are wiki content, along with the root `log.md`. See [handoff publishing](wiki.md#publishing-and-recovering-handoffs).

Outside the repo: `~/.local/share/project-wiki/mermaid.min.js` (downloaded), state in
`~/.local/state/project-wiki/` (sessions seen by the hooks, the backstop log, the hooks' own record).
