# Changelog

Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versions: [SemVer](https://semver.org/), tagged `vX.Y.Z`.

## Unreleased

- Concurrent handoffs share a checkout lock with automatic fast-forwards. When publishing is enabled, independent
  handoff and log additions can merge across machines. Conflicting edits stay local for review.
- Long handoffs move older entries into a linked `handoff-archive.md`. Include them with `wiki search <query> --all`.

- `wiki context <id>` prints what a session needs to start, and `wiki handoff <id> <title>` writes a dated handoff entry
  and its log line, in one call each. The hooks, the rule and the schema point to them: fewer calls and tokens per session.
- `wiki search <query>` prints only the matching sections of the wikis' current pages, best first and capped, instead of
  whole files. `--item <id>` searches one item, `--all` the raw sources, the log and old handoffs too. `wiki context`
  ends with a pointer to it.
- `git config wiki.push true` in a wiki lets `wiki handoff` commit and push it, all but its `agents/` folder. Off by default. The hooks
  leave committing to it, where they used to forbid any commit.
- `wiki stale` lists what has gone stale: a checkout behind its remote, edits left uncommitted, repos ahead of their pages,
  projects the overview lacks, pages over 20 KB. `lint` starts with it, and sessions get the parts that concern them.
- The hooks fetch each wiki and fast-forward its checkout when no uncommitted edit is in the way.
- Sessions started in a wiki or in the repo root get its path, items in progress and how to start one. Looser prompts get a
  pointer (an id without its parent's part, or a page's new `aliases` field), and items are repeated after a compaction.
- `wiki context` cuts long pages, so its output is never replaced by a preview.
- A favicon for the artifacts pages: a globe in the logo's colors.
- Set `root=` in `~/.config/project-wiki/artifacts` to browse files wherever your projects live. The default is `~/Software`.
- Skip linked Git worktrees when discovering wikis, projects and recent files.
- Recognize home-relative paths under a custom `GHQ_ROOT` in agent prompts.
- Update the logo subtitle and README alt text.
- A **Stop** hook: a session that has worked 30 minutes since its item's last handoff writes one when it goes idle.
  Re-run `install.sh` to add it to `~/.claude/settings.json`.
- A worktree outside the repo root (in a scratch folder, say) counts as its main repo, for the hooks, `wiki of` and
  `agent-wiki`.
- `PROJECT_WIKI_OFF=1` keeps a session out of the wikis: every hook does nothing.
- Codex: `agent-wiki codex` records the session's item, so `wiki hook prompt|stop|session-end` work there too; the
  SessionEnd backstop recognizes Codex's tool calls.
- The schema's log adds an `update` op.
- The Stop checkpoint and the SessionEnd backstop count an item as worked on only when a tool call names it (its
  id, wiki folder or repo path), or for the session's own repo any tool call. A mention in a prompt no longer
  triggers a handoff.
- Sessions already running when this lands get the same: their session files are rebuilt from the wiki at the next
  Stop or SessionEnd, and the item of the session's working directory counts any tool call.

## [1.2.1] - 2026-12-20

### Fixed

- The artifacts viewer drops a type filter the open wiki has no items of. Such a filter, carried over from another
  wiki or a bookmark, has no chip to turn it off, and it hid every item.

## [1.2.0] - 2026-12-20

### Added

- A wiki's **Graph** tab on the artifacts front page: its pages as glowing points in 3D, and their links as lines
  (Markdown links, and the `parent`, `depends_on`, `blocks`, `concepts` and `entities` fields). Galaxy (fixed spiral
  arms, one per kind of page) or network (force) layout; pick a page to light up its neighbours and see why each is
  linked, then open it. A list beside it works without WebGL. Data: `/.artifacts/api/graph?wiki=<path>`. `install.sh`
  downloads its library, [3d-force-graph](https://github.com/vasturiano/3d-force-graph) 1.81.0 (MIT), pinned by
  checksum; re-run it on existing machines.

## [1.1.0] - 2026-12-19

### Added

- `install.sh` points each configured wiki's `CLAUDE.md` and `AGENTS.md` at the schema's new place
  (`~/.config/project-wiki/schema.md`, and this repo on GitHub) where they still name dotfiles' old one, so a
  machine moving from dotfiles needs no manual step. The change is left in the wiki's working tree to commit.

### Changed

- The rules for other agents are linked into `~/.agents/rules/` always, not only where `~/.agents` already exists:
  installed before agents-dotfiles, they were missed until a re-run.

## [1.0.1] - 2026-12-19

### Fixed

- A file a link replaces is kept in `~/.local/state/project-wiki/backup/` and put back by `--uninstall`. Before, it
  was renamed to `<file>.bak.<time>` and left there.

## [1.0.0] - 2026-12-19

Split out of [dotfiles](https://github.com/spanthetree/dotfiles) 8.7.1, with its history.

### Added

- `install.sh`: installs on its own, on any Linux or WSL (`--check`, `--uninstall`, `--no-deps`). It installs its
  apt packages and the mermaid copy itself.
- The artifacts server runs on plain Linux too, not only WSL: it listens on loopback unless `firewall=open`.
- `agent-wiki` matches a repo outside the repo root to the item named like its folder (before: `~/dotfiles` only).

### Changed

- Per-machine files moved from `~/.config/dotfiles/` to `~/.config/project-wiki/` (`wikis`, `artifacts`,
  `artifacts-url`), the shared schema link to `~/.config/project-wiki/schema.md`, state to
  `~/.local/state/project-wiki/`, the mermaid copy to `~/.local/share/project-wiki/`. `install.sh` moves the old
  files once.
- The Claude rules are linked as `~/.claude/rules/project-wiki.md` and `project-wiki-artifacts.md`.
- The WSL firewall rule is `project-wiki-artifacts`; the old `dotfiles-artifacts` rule is removed with it.

[1.2.1]: https://github.com/spanthetree/project-wiki/compare/v1.2.0...v1.2.1
[1.2.0]: https://github.com/spanthetree/project-wiki/compare/v1.1.0...v1.2.0
[1.1.0]: https://github.com/spanthetree/project-wiki/compare/v1.0.1...v1.1.0
[1.0.1]: https://github.com/spanthetree/project-wiki/compare/v1.0.0...v1.0.1
[1.0.0]: https://github.com/spanthetree/project-wiki/releases/tag/v1.0.0
