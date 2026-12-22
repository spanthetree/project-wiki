# Artifacts

`artifacts` (a user service) serves your [project directory](#choose-a-root) over HTTP on port 8765, so pages, reports and notes that tools or
agents write there open in a browser: `artifacts url <file>` prints a file's address.

- **Front page:** recent files by project as rows, newest first, with a preview of the one under the pointer on
  wide screens (filters: docs, proposals, pages, code, images, tests; generated `board.md` files hidden unless you
  ask), and your wikis: each one's items as a tree of projects and their items, filtered by status, type and last
  update, its other pages in a second tab, and a Graph tab: the pages as points in 3D and their links (and `parent`,
  `depends_on`, `blocks`, `concepts`, `entities`) as lines, in a galaxy or network layout. Pick a point, or a name in
  the list beside it, to light up what it links to and open it. `raw/` and the generated index, log and boards are
  left out. Filters live in the address (`#wiki=…&status=open&type=task`, `&tab=graph`).
- **Markdown** is rendered: frontmatter as one line, ```` ```mermaid ```` diagrams, `- [ ]` items as checkboxes
  with an "n of m done" bar, `> [!NOTE]`-style callouts, a Contents list, tables that scroll, and the pages that
  link to it. `?raw` shows the source.
- **Never served:** hidden paths (`.env`, `.git`, anything starting with `.`), private ones (a file others can't
  read, such as a `chmod 600` kubeconfig, or anything in a folder they can't enter) and symlinks outside the configured root.
  The exception is a linked repo: a symlink in a repo's place (`git/<name>`, `host/owner/<name>`) to a git repo kept
  elsewhere. It is served like any repo, with the same rules inside it.

## Choose a root

Atlas uses the `artifacts` service. Its root defaults to `~/Software` and can be wherever your projects live.
To change the directory, edit `~/.config/project-wiki/artifacts`. Keep any existing firewall setting
and add or replace this line.

```ini
root=~/Projects
```

Use an absolute directory or a path starting with `~/`. Spaces are literal. Omit quotes.
Restart with `systemctl --user restart artifacts`. To restore the default, remove the line and restart.
The setting controls recent files, projects, wikis, directory listings and `artifacts url`.
Changing it can change what others can read and break old links. Check access before switching.
The `wiki` command still uses its [own routes](wiki.md) and `GHQ_ROOT`.

Atlas looks for `items.tsv` in direct children, `git/<repo>` and `<host>/<owner>/<repo>`.
Discovery skips linked Git worktrees, so a temporary checkout cannot duplicate its wiki.
Files under the served root can still be opened by path. Keep temporary checkouts outside it,
for example in a unique directory created with `mktemp -d /tmp/agent.XXXXXXXX`.

## Who can reach it

- **This machine only, by default.** It listens on `127.0.0.1`. On WSL, Windows' browsers reach it there too
  (WSL forwards localhost).
- **Other machines:** put a line `firewall=open` in `~/.config/project-wiki/artifacts` and re-run `install.sh`. The
  server then listens on every interface, and `artifacts url` prints the LAN address. On WSL the installer also opens
  the port in the Hyper-V firewall, for private networks only (a UAC prompt, once); take the line out and re-run to
  close it again. On plain Linux your own firewall decides.
- **It has no login.** With the port open, anyone who can reach port 8765 can read every non-hidden, non-private file
  under the configured root; a VPN into your network reaches it too. Don't keep secrets in such files there.
- **Pages run sandboxed.** Everything served from the configured root (HTML files, rendered Markdown, listings) gets
  `Content-Security-Policy: sandbox`, so a page in a repo you cloned can run its own scripts but can't read your
  other files or the front page's API with them.

## Behind a reverse proxy

Put a proxy with its own name (HTTPS on your own domain) in front of port 8765, with `firewall=open` if it runs on
another machine, and write its base address to `~/.config/project-wiki/artifacts-url`, such as
`https://artifacts.home.example`. `artifacts url` then prints that.

To turn it off: `systemctl --user disable --now artifacts`. `install.sh --uninstall` removes it and the firewall rule.
