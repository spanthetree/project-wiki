# Wikis

A project wiki is a git repo with an `items.tsv` at its root: one row per project and per task, each with a folder of
Markdown pages (its main page, `handoff.md`, notes). Agents read the item at the start of a session and write its
handoff at the end. Every wiki follows one shared schema, [`wiki/schema.md`](../wiki/schema.md); a wiki's own
`CLAUDE.md` adds what's particular to it and wins where they differ.

The [browser root](artifacts.md#choose-a-root) controls which wikis appear in the browser. Linked Git worktrees are skipped during discovery.

## items.tsv

The wiki generates it (with its `tools/gen.py`, when it has one; otherwise `wiki` edits it). A header, then one
tab-separated row per item, `-` for an empty field; `path` is the item's folder in the wiki:

```
id	type	title	repo	path
EXAMPLE-10	epic	Widgets everywhere	-	projects/EXAMPLE-10-widgets
EXAMPLE-12	story	Add widget support	github.com/someone/widgets	projects/EXAMPLE-10-widgets/items/EXAMPLE-12-widget-support
```

A `tools/gen.py` must leave `status: removed` items out. `workon` in [dotfiles](https://github.com/spanthetree/dotfiles)
and the artifacts front page read this file, so keep its format.

## Setting up a machine

The `wiki` and `agent-wiki` commands use `GHQ_ROOT` to locate repos. It defaults to `~/Software`.
The [Atlas root](artifacts.md#choose-a-root) controls browser discovery and serving independently.
For example, if your projects live in `~/Projects`, use `root=~/Projects` for Atlas and add the
following to the shell environment that starts your agents.

```sh
export GHQ_ROOT="$HOME/Projects"
```

1. Clone each wiki under your project directory (`ghq get <wiki repo>`).
2. Write `~/.config/project-wiki/wikis`: one line per wiki, its folder, then the repos it takes, as ghq paths with
   shell globs. The first wiki that matches a repo gets it, so a work wiki and a personal one sit side by side:
   ```
   ~/Projects/github.com/<you>/wiki      github.com/<you>/* git/notes
   ~/Projects/git.example.com/team/wiki  git.example.com/*
   ```
   Keep work repos out of a personal wiki's patterns: list `git/<name>` repos one by one rather than `git/*`.
3. Run `install.sh` again. It adds the Claude Code hooks, then `wiki sync` gives every routed repo a project stub.
   Review the stubs in the wiki and commit them.

Claude Code sessions started before step 3 don't have the hooks; new ones do.

## Commands

| Command | Does |
|---|---|
| `wiki list` | the wikis: the routes file, then `$PROJECT_WIKIS` |
| `wiki of <path or id>` | the item for a repo (or a folder in one, a worktree, a linked repo's real folder), and what a session should do |
| `wiki context <path or id>` | what a session needs to start, in one call: the item's page, its parent's, the newest handoff entries (the rest are counted, not shown) and the wiki's `CLAUDE.md` |
| `wiki search <query>` | only the sections that have every word of the query, ignoring case, as `path:line`, the heading trail and the text. Title, alias and heading matches come first; long sections and the total are cut, with the number of matches left out. It searches every wiki (each result says which, when there are several). `--item <id>` keeps to that item's folder, its sub-items included. `--all` adds `raw/`, `log.md`, older handoff entries and archives, and the catalogs (`index.md`, `board.md`). Exit 1 if nothing matches |
| `wiki handoff <id> <title>` | puts the text on stdin at the top of the item's `handoff.md`, dated, in the file's own style, and appends the log entry. Older entries can move to a linked archive |
| `wiki stale` | what has gone stale in each wiki: a checkout behind its remote that can't fast-forward, edits uncommitted for over a day (its worktrees' too), repos with commits newer than their pages, projects missing from `overview.md`, pages over 20 KB. Exit 1 if any |
| `wiki add <repo>` | a project stub in the wiki the repo's path routes it to (`<!-- wiki add: not read yet -->` until a session fills it in); a removed project comes back |
| `wiki remove <repo>` | marks its project `status: removed`: pages kept, out of `items.tsv` |
| `wiki sync` | adds every ghq repo a route takes that isn't in a wiki yet (ghq's layout is read directly when ghq isn't installed) |
| `wiki claude install \| remove \| check` | the hooks and the wikis' folders in `~/.claude/settings.json` (the installer runs these) |

dotfiles' `mkproject`, `getproject` and `addproject` call `wiki add`, and `rmproject` calls `wiki remove`.

## Claude Code hooks

While a wiki is configured, `install.sh` adds four hooks to `~/.claude/settings.json` (and the wikis' folders to
`additionalDirectories`); it leaves every other hook alone. Codex gets the same hooks from agents-dotfiles, with
`agent-wiki codex` as its SessionStart.

- **SessionStart** in a tracked repo, and **UserPromptSubmit** naming one (a path, an item id, a repo name; once per
  session per item): the session is told to run `wiki context`, keep the item's pages current, and run
  `wiki handoff` when done. A repo's worktree counts as the repo, wherever it is (a scratch folder, say); any other folder
  outside the repo root is never tracked.
  - In a wiki, or in the repo root outside any repo, the session gets the wiki's path, its items in progress and how to
    start one.
  - A prompt with looser words (an id without its parent's part, such as `proxmox` for `kubeconfig-proxmox`, or one of
    the page's `aliases`) gets a one-line pointer, once per item.
  - After a compaction, the items the session was told about are repeated.
- **Stop** (the session goes idle): when it has worked on an item and 30 minutes have passed since its last
  handoff (or its start), the hook asks the same session to write the handoff before it stops. That is a few
  thousand tokens in a session that already has the context; it fires at most once per 30 minutes of work, and
  never for a turn with no tool calls. Any writer's handoff resets the clock, so a handoff several sessions share
  can delay it.
- **Worked on** means a tool call names the item (its id, its wiki folder or its repo's path); for the repo the
  session runs in, any tool call counts. An item only mentioned in a prompt, or in another session's message, never
  gets a checkpoint or a backstop.
- **SessionEnd**: when the session worked on an item but didn't touch its handoff, a headless `claude -p` writes one
  from the transcript, in the wiki only, with edit permissions and no commit. Log:
  `~/.local/state/project-wiki/wiki-backstop.log`. It runs with what the transcript says, so treat its handoff as a draft.

## Publishing and recovering handoffs

Pass a short title as one argument and the body on standard input. For example, in a wiki with an item named `demo`:

```sh
printf '%s\n' 'Tests passed. Next, review the installer changes.' | wiki handoff demo "Installer tests"
wiki search "installer changes" --item demo --all
```

By default the files stay local. To publish automatically, run `git config wiki.push true` in the wiki checkout on
each machine. Use a branch with an upstream and finish any pending merge first. **Run the handoff last.** It commits
pending edits throughout the checkout, including other sessions' edits, except for the root `agents/` directory.
Review and commit that [private configuration](https://github.com/spanthetree/agents-dotfiles) separately.

- **Same checkout.** Writers take turns. If a handoff holds the lock, automatic fast-forwarding reports that the
  checkout is behind. Run `wiki context demo` again after the handoff finishes.
- **Different machines.** The publisher fetches and merges before pushing. If Git reports a conflict, the publisher
  can combine independent entries prepended to the same handoff and additions appended to `log.md`. It tries this
  in a temporary worktree. A failed push gets one more fetch and push attempt.
- **Recovery.** Read the final status. A written file may still be uncommitted. If the commit exists but the network
  failed, the next handoff can push it. For conflicting edits, inspect `git status -sb` and
  `git log --oneline --left-right HEAD...@{u}` in the wiki. Resolve the histories in a separate worktree before
  publishing. Keep both authors' entries.

When `handoff.md` exceeds 20,000 bytes, the writer moves older entries to the adjacent `handoff-archive.md`
and links it from the current file. A single large entry can exceed the threshold. The archive is written first.
Default search covers the newest handoff entry. Use `--all` with a search term for earlier entries and archives.

## Checkout freshness

SessionStart does fetch each wiki in the background, and it, `wiki context` and
`wiki stale` fast-forward the checkout to what was fetched. Git refuses that when it would touch an uncommitted edit; the
session is then told the checkout is stale. `wiki context` keeps its output under Claude Code's limit (about 30,000
characters, past which a session sees only a 2 KB preview): a long page is cut, with the sections left out named.

To keep a session out of the wikis, wherever it runs, start it with `PROJECT_WIKI_OFF=1` (`PROJECT_WIKI_OFF=1
claude`): every hook does nothing, and the rule tells the session to leave the wikis alone.

## Any agent: agent-wiki

`agent-wiki start <path or id>` prints the item's context and a digest of its handoff; `agent-wiki check <path or id>
<digest>` exits 0 only once the handoff has changed. Agents without hooks (Codex, OpenCode) are told to run these;
a repo outside the configured repo root, such as `~/dotfiles`, is matched to the item named like its folder.

## Trust

`wiki` runs a wiki's `tools/gen.py` after it changes a page: list only wikis whose code you trust.
