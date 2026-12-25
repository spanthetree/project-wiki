# Project wikis

Repos under the configured repo root (`GHQ_ROOT`, default `~/Software`) can be tracked in a project wiki (project-wiki's `wiki` command, routes in
`~/.config/project-wiki/wikis`). Hooks tell a session about the wiki item when it starts in a tracked repo, or when a
prompt names one. When neither happened and the work turns to a repo under that root (you `cd` into one,
or the user points you at its files), run `wiki of <path>`. If it prints an item, do what it says: `wiki context <id>`
first, the item's pages kept current as you work, and `wiki handoff <id> "<title>"` (text on stdin) when the work is
done or the user wraps up. Several repos in one session: each gets its own handoff. A worktree outside that root
counts as its main repo. A session started with `PROJECT_WIKI_OFF=1` in its environment stays out of the wikis:
no `wiki of`, no start, no handoff, unless the user asks in that session.

To find something in the wikis, run `wiki search <words>` before reading or grepping whole files: it prints only the
matching sections of current pages (`--item <id>` for one item, `--all` for raw sources, the log and old handoffs too).

Every wiki's schema is two files: the shared one, `~/.config/project-wiki/schema.md` (operations, page kinds,
frontmatter, rules), then the wiki's own `CLAUDE.md`, which wins where they differ. Read both before changing a
wiki's pages, except through `wiki handoff`. A convention for every wiki goes in the shared file (project-wiki's `wiki/schema.md`); one for a
single wiki goes in its `CLAUDE.md`.

In any wiki:

- No secrets in it: name where a secret lives, never its value.
- Each wiki keeps to its own kind of content (work or personal). Never copy one wiki's content into another, or into
  a public repo such as dotfiles.
- Code lives in its repos, on a branch named after the item's folder, never in the wiki. Record the branch and PRs
  on the item.
- Don't commit or push a wiki unless the user asks. `wiki handoff` does it by itself where the user has allowed it.
