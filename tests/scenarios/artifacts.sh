# shellcheck shell=bash  # sourced by tests/lib.sh
# artifacts: the configured root over HTTP with Markdown rendered and hidden paths refused; project wikis; links and --uninstall.
# No systemd or Windows in the container: the service and firewall steps skip, so the server is started by hand.
step "install"
./install.sh </dev/null
ok "artifacts linked" test -x ~/.local/bin/artifacts
ok "unit linked" test -L ~/.config/systemd/user/artifacts.service
ok "Claude rule linked" test -L ~/.claude/rules/project-wiki-artifacts.md
ok "  and for other agents" test -L ~/.agents/rules/artifacts.md
ok "mermaid downloaded" test -s ~/.local/share/project-wiki/mermaid.min.js
ok "3d-force-graph downloaded, checksum matched" test -s ~/.local/share/project-wiki/3d-force-graph.min.js
ok "Markdown deps from apt" /usr/bin/python3 -I -c 'import markdown, pygments'
ok "--check: up to date (no systemd here: the service isn't checked)" ./install.sh --check

step "serving"
default_root=$HOME/Software
mkdir -p "$default_root"/p/.git "$default_root"/p/d
printf '# Title\n\n```python\nx = 1\n```\n\nSee https://example.com/doc. Not `https://example.com/code`. \"From https://example.com/q?p=1\"\n' > "$default_root"/p/notes.md
printf -- '# D\n\n- [x] one\n- [ ] two\n\n> [!WARNING]\n> careful\n\n## A\n\n## B\n\n### C\n\n| x |\n|---|\n| 1 |\n' > "$default_root"/p/dress.md
echo 'print(1)' > "$default_root"/p/s.py
echo '<h1>r</h1>' > "$default_root"/p/r.html
echo SECRET=1 > "$default_root"/p/.env
ln -s /etc/passwd "$default_root"/p/leak
mkdir -p /tmp/addon/.git /tmp/notrepo "$default_root"/git && echo '# A' > /tmp/addon/a.md && echo x > /tmp/notrepo/n.txt
ln -s /tmp/addon "$default_root"/git/addon; ln -s /tmp/notrepo "$default_root"/git/notrepo  # a repo kept elsewhere; not a repo
echo 'token: x' > "$default_root"/p/creds.yaml && chmod 600 "$default_root"/p/creds.yaml  # as a kubeconfig
mkdir "$default_root"/p/cache && echo a > "$default_root"/p/cache/c.txt && chmod 750 "$default_root"/p/cache
# a project wiki: items.tsv, an item page with frontmatter and a diagram, a page linking to it
w="$default_root"/w; mkdir -p $w/projects/P/items/I "$default_root"/github.com/me/r
printf 'id\ttype\ttitle\trepo\tpath\nP\tproject\tThe project\t-\tprojects/P\nI\ttask\tAn item\tgithub.com/me/r\tprojects/P/items/I\nJ\ttask\tGone\tgithub.com/me/gone\t../../etc\n' > $w/items.tsv
printf -- '---\nid: I\ntype: task\nstatus: open # comment\nparent: P\nrepo: github.com/me/r\nissue: https://github.com/me/r/issues/1\nconcepts: [c]\ndepends_on: [Q]\n---\n# I\n\n```mermaid\nflowchart LR\n  a --> b\n```\n' > $w/projects/P/items/I/I.md
printf '# P\n\n- [I](items/I/I.md)\n' > $w/projects/P/P.md
echo notes > $w/projects/P/items/I/notes.md
mkdir -p $w/concepts $w/sources $w/raw/P/assets/2026-01-01-page  # the wiki's other pages, and an artifact filed in raw/
printf '# A concept\n' > $w/concepts/c.md
printf '# Source: a page\n\n- [raw](../raw/P/assets/2026-01-01-page/) of https://claude.ai/artifact/Own1; also https://claude.ai/artifact/Other2\n' > $w/sources/s.md
printf '<!DOCTYPE html><title>Lab page</title><h1>x</h1>' > $w/raw/P/assets/2026-01-01-page/index.html
ARTIFACTS_PORT=18765 artifacts serve 2>/dev/null &
for _ in $(seq 20); do curl -s -o /dev/null localhost:18765 && break; sleep 0.25; done
get() { curl -s -o /dev/null -w '%{http_code} %{content_type}' "localhost:18765$1"; }
ok "Markdown rendered" eval 'curl -s localhost:18765/p/notes.md | grep -q "<h1 id=\"title\">Title</h1>"'
ok "code highlighted" eval 'curl -s localhost:18765/p/notes.md | grep -q codehilite'
ok "bare URLs linked" eval 'curl -s localhost:18765/p/notes.md | grep -q "See <a href=\"https://example.com/doc\" target=\"_blank\" rel=\"noopener\">https://example.com/doc</a>\."'
ok "  quoted, and other sites open in a new tab (the front page frames pages)" eval 'curl -s localhost:18765/p/notes.md | grep -q "href=\"https://example.com/q?p=1\" target=\"_blank\" rel=\"noopener\">https://example.com/q?p=1</a>\\\""'
ok "  a frontmatter issue link too" eval 'curl -s localhost:18765/w/projects/P/items/I/I.md | grep -q "href=\"https://github.com/me/r/issues/1\" target=\"_blank\""'
no "  not in code" eval 'curl -s localhost:18765/p/notes.md | grep -q "href=\"https://example.com/code"'
ok "?raw: the source" test "$(get '/p/notes.md?raw')" = '200 text/plain; charset=utf-8'
ok "scripts as text" test "$(get /p/s.py)" = '200 text/plain; charset=utf-8'
ok "hidden file refused" test "$(get /p/.env)" = '404 text/html;charset=utf-8'
ok "hidden dir refused" test "$(get /p/.git/)" = '404 text/html;charset=utf-8'
ok "symlink out of the default root refused" test "$(get /p/leak)" = '404 text/html;charset=utf-8'
ok "linked repo (git/<name> to a repo elsewhere) served" test "$(get /git/addon/a.md)" = '200 text/html; charset=utf-8'
ok "  a linked folder that isn't a repo isn't" test "$(get /git/notrepo/n.txt)" = '404 text/html;charset=utf-8'
ok "private file (chmod 600) refused" test "$(get /p/creds.yaml)" = '404 text/html;charset=utf-8'
ok "  in a private folder too" test "$(get /p/cache/c.txt)" = '404 text/html;charset=utf-8'
no "  neither listed" eval 'page /p/ | grep -qE "creds|cache"'
no "listing hides dotfiles" eval 'curl -s localhost:18765/p/ | grep -q "\.env"'
page() { curl -s "localhost:18765$1"; }
ok "wiki lists its items" eval 'page /w/ | grep -q "<a href=\"/w/projects/P/items/I/I.md\">An item</a>"'
ok "item's repo linked" eval 'page /w/ | grep -q "<a href=\"/github.com/me/r/\">"'
ok "item's other pages linked" eval 'page /w/ | grep -q "items/I/notes.md\">notes<"'
ok "uncloned repo marked" eval 'page /w/ | grep -q "github.com/me/gone, not cloned"'
no "path out of the wiki not linked" eval 'page /w/ | grep -q "etc/J.md"'
ok "frontmatter as a header" eval 'page /w/projects/P/items/I/I.md | grep -q "<b>status</b> <span class=\"chip open\">open</span></span><span><b>parent</b> <a href=\"/w/projects/P/P.md\">P</a>"'
ok "tasks as checkboxes" eval 'page /p/dress.md | grep -q "<li class=\"task\"><input type=\"checkbox\" disabled checked> one"'
ok "  with progress under the title" eval 'page /p/dress.md | grep -q "</h1><div class=\"progress\"><span>1 of 2 done</span><i style=\"--p:50%\">"'
ok "callouts" eval 'page /p/dress.md | grep -q "<blockquote class=\"callout warning\"><p><strong>Warning</strong> careful"'
ok "contents of h2/h3" eval 'page /p/dress.md | grep -q "<nav class=\"toc\"><b>Contents</b><a href=\"#a\" class=\"l2\">A</a><a href=\"#b\" class=\"l2\">B</a><a href=\"#c\" class=\"l3\">C</a></nav>"'
ok "tables scroll" eval 'page /p/dress.md | grep -q "<div class=\"scroll\"><table>"'
no "frontmatter not in the body" eval 'page /w/projects/P/items/I/I.md | grep -q "id: I"'
ok "diagram for mermaid" eval 'page /w/projects/P/items/I/I.md | grep -q "<pre class=\"mermaid\">flowchart LR"'
ok "mermaid served" test "$(get /.artifacts/mermaid.min.js)" = '200 text/javascript; charset=utf-8'
ok "backlinks" eval 'page /w/projects/P/items/I/I.md | grep -q "Linked from <a href=\"/w/projects/P/P.md\">"'
csp() { curl -sI "localhost:18765$1" | grep -qi '^content-security-policy: sandbox allow-scripts'; }
ok "files from the default root sandboxed (no origin: their scripts can't read the API)" csp /p/r.html
ok "  rendered Markdown too" csp /p/notes.md
no "  not the front page" csp /
ok "font loads in a sandboxed page" eval 'curl -sI localhost:18765/.artifacts/fonts/departure-mono.woff2 | grep -qi "^access-control-allow-origin: \*"'
ok "loopback only without firewall=open" grep -q ' 0100007F:494D 00000000:0000 0A ' /proc/net/tcp  # 127.0.0.1:18765, listening
ok "front page" eval 'page / | grep -q "/.artifacts/api/recent"'
ok "?ls lists the default root" eval 'page "/?ls" | grep -q "href=\"p/\""'
ok "recent files" eval 'page /.artifacts/api/recent | grep -q "\"url\":\"/p/notes.md\",\"name\":\"notes.md\",\"project\":\"p\",\"kind\":\"md\""'
no "recent: no hidden files" eval 'page /.artifacts/api/recent | grep -q "\.env"'
no "recent: no link out" eval 'page /.artifacts/api/recent | grep -q "/p/leak"'
ok "recent: linked repos' files" eval 'page /.artifacts/api/recent | grep -q "/git/addon/a.md"'
no "recent: nothing private" eval 'page /.artifacts/api/recent | grep -qE "creds|/cache/"'
ok "wikis" eval 'page /.artifacts/api/wikis | grep -q "\"id\":\"I\",\"type\":\"task\",\"title\":\"An item\",\"depth\":1,\"repo\":\"github.com/me/r\",\"cloned\":true"'
ok "  with their status, updated date and parent, for the filters" eval 'page /.artifacts/api/wikis | grep -q "\"status\":\"open\",\"updated\":\"\",\"parent\":\"P\""'
ok "wikis: the other pages, by title and group" eval 'page /.artifacts/api/wikis | grep -q "\"path\":\"concepts/c.md\",\"group\":\"concepts\",\"title\":\"A concept\""'
ok "  artifacts filed in raw/, by <title>, with the live link of the source page that files them" eval 'page /.artifacts/api/wikis | grep -q "\"group\":\"artifacts\",\"title\":\"Lab page\",\"artifacts\":\[\"https://claude.ai/artifact/Own1\"\]"'
ok "  a source page with its own claude.ai link" eval 'page /.artifacts/api/wikis | grep -q "\"title\":\"Source: a page\",\"artifacts\":\[\"https://claude.ai/artifact/Own1\"\]"'
no "  not the items' own pages" eval 'page /.artifacts/api/wikis | grep -q "\"path\":\"projects/P/items/I/notes.md\""'
ok "graph: pages as nodes" eval 'page "/.artifacts/api/graph?wiki=w" | grep -q "{\"id\":\"projects/P/items/I/I.md\",\"title\":\"I\",\"group\":\"items\",\"type\":\"task\",\"url\":\"/w/projects/P/items/I/I.md\"}"'
ok "  Markdown links as edges" eval 'page "/.artifacts/api/graph?wiki=w" | grep -q "{\"source\":\"projects/P/P.md\",\"target\":\"projects/P/items/I/I.md\",\"kinds\":\[\"link\"\]}"'
ok "  frontmatter too: parent and concepts" eval 'page "/.artifacts/api/graph?wiki=w" | grep -q "\"target\":\"concepts/c.md\",\"kinds\":\[\"concept\"\]},{\"source\":\"projects/P/items/I/I.md\",\"target\":\"projects/P/P.md\",\"kinds\":\[\"parent\"\]}"'
ok "  names that match no page listed" eval 'page "/.artifacts/api/graph?wiki=w" | grep -q "\"missing\":\[\"projects/P/items/I/I.md: depends_on Q\"\]"'
no "  not raw/" eval 'page "/.artifacts/api/graph?wiki=w" | grep -q "raw/"'
ok "  only a wiki" test "$(get '/.artifacts/api/graph?wiki=p')" = '404 text/html;charset=utf-8'
ok "  in the default root" test "$(get '/.artifacts/api/graph?wiki=../..')" = '404 text/html;charset=utf-8'
ok "graph library served" test "$(get /.artifacts/3d-force-graph.min.js)" = '200 text/javascript; charset=utf-8'
ok "projects: ghq repos, linked ones too" eval 'page /.artifacts/api/recent | grep -q "\"projects\":\[\"git/addon\",\"github.com/me/r\"\]"'
ok "one project's files" eval 'page "/.artifacts/api/recent?project=p" | grep -q "\"url\":\"/p/notes.md\""'
ok "no project out of the default root" test "$(get '/.artifacts/api/recent?project=../..')" = '404 text/html;charset=utf-8'
ok "font served" test "$(get /.artifacts/fonts/departure-mono.woff2)" = '200 font/woff2'
ok "favicon served" test "$(get /.artifacts/favicon.svg)" = '200 image/svg+xml'
ok "  at the address browsers try by default too" test "$(get /favicon.ico)" = '200 image/svg+xml'
ok "  named by the front page" eval 'page / | grep -q "rel=\"icon\""'
ok "  and by rendered pages" eval 'page /p/notes.md | grep -q "rel=\"icon\""'
ok "nothing else under /.artifacts" test "$(get /.artifacts/fonts/../index.html)" = '404 text/html;charset=utf-8'
ok "?raw: HTML source" test "$(get '/p/r.html?raw')" = '200 text/plain; charset=utf-8'
ok "url: this machine by default" test "$(artifacts url "$default_root/p/notes.md")" = http://127.0.0.1:8765/p/notes.md
no "url outside the default root" artifacts url /etc/passwd
no "url of a private file" artifacts url "$default_root"/p/creds.yaml
ok "url of a file in a linked repo's real folder: through the link" eval 'artifacts url /tmp/addon/a.md | grep -q "/git/addon/a.md$"'
mkdir -p ~/.config/project-wiki && echo 'https://artifacts.home.example/' > ~/.config/project-wiki/artifacts-url  # behind a proxy (per machine)
ok "url: the proxy's address when set" test "$(artifacts url "$default_root/p/notes.md")" = https://artifacts.home.example/p/notes.md
command rm -f ~/.config/project-wiki/artifacts-url
kill %1; wait %1 2>/dev/null || true
step "custom root and linked worktrees"
root="$HOME/Projects [local]"
repo="$root/git/wiki"
mkdir -p "$repo"
git init -q "$repo"
cp "$w/items.tsv" "$repo/"
echo original > "$repo/index.md"
git -C "$repo" add .
git -C "$repo" -c user.name=Test -c user.email=test@example.org commit -qm fixture
git -C "$repo" worktree add -q --detach "$root/git/duplicate"
echo 'root=~/Projects [local]' > ~/.config/project-wiki/artifacts
ARTIFACTS_PORT=18765 artifacts serve 2>/dev/null &
for _ in $(seq 20); do curl -s -o /dev/null localhost:18765 && break; sleep 0.25; done
ok "wiki discovered" grep -Fq '"path":"git/wiki"' <<< "$(page /.artifacts/api/wikis)"
no "linked checkout omitted from wikis" grep -Fq duplicate <<< "$(page /.artifacts/api/wikis)"
no "linked checkout omitted from projects and files" grep -Fq duplicate <<< "$(page /.artifacts/api/recent)"
ok "root label" grep -Fq '"root":"~/Projects [local]"' <<< "$(page /.artifacts/api/recent)"
ok "custom listing" grep -Fq '<h1>~/Projects [local]' <<< "$(page '/?ls')"
ok "custom URL" test "$(artifacts url "$repo/index.md")" = http://127.0.0.1:8765/git/wiki/index.md
no "default outside custom root" artifacts url "$default_root/p/notes.md"
ok "old path unavailable" test "$(get /p/notes.md)" = '404 text/html;charset=utf-8'
kill %1; wait %1 2>/dev/null || true
echo 'root=relative' > ~/.config/project-wiki/artifacts
no "relative root rejected" artifacts url "$default_root/p/notes.md"
mkdir -p ~/.config/project-wiki && printf 'firewall = open  # other machines too\n' > ~/.config/project-wiki/artifacts
ok "url with firewall=open: the LAN address" eval '[[ $(artifacts url "$default_root/p/notes.md") =~ ^http://[0-9.]+:8765/p/notes.md$ ]]'
command rm ~/.config/project-wiki/artifacts

step "uninstall"
./install.sh --uninstall </dev/null >/dev/null
no "unlinked" test -e ~/.local/bin/artifacts
no "rule unlinked" test -e ~/.claude/rules/project-wiki-artifacts.md
no "mermaid removed" test -e ~/.local/share/project-wiki/mermaid.min.js
no "  3d-force-graph too" test -e ~/.local/share/project-wiki/3d-force-graph.min.js
