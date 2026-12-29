# shellcheck shell=bash  # sourced by tests/lib.sh
# wiki: repos kept in step with the wiki their path routes them to, Claude Code's hooks, agent-wiki, and install.sh:
# the move from dotfiles' layout, the hooks only while a wiki is configured, --check and --uninstall.
export GHQ_ROOT=$HOME/Projects
S=$GHQ_ROOT
WK=$S/github.com/tester/notes
row() { awk -F'\t' -v r="$1" '$4 == r {print $1}' "$WK/items.tsv"; }  # row <repo>: its item's id

step "install, as a machine set up by dotfiles before the split"
mkdir -p "$WK" ~/.config/dotfiles ~/.local/state/dotfiles/wiki-sessions && git -C "$WK" init -q
printf 'id\ttype\ttitle\trepo\tpath\n' > "$WK/items.tsv"; printf '# Log\n' > "$WK/log.md"
printf '# for tests\n%s  github.com/tester/new*  git/*\n' "$WK" > ~/.config/dotfiles/wikis
echo 'firewall=open' > ~/.config/dotfiles/artifacts
mkdir -p ~/.agents ~/.claude
printf '{"theme":"dark","hooks":{"Stop":[{"hooks":[{"type":"command","command":"mine"}]}]}}\n' > ~/.claude/settings.json
printf '%s\n' "Read [dotfiles' \`linux/wiki/schema.md\`](https://github.com/spanthetree/dotfiles/blob/main/linux/wiki/schema.md)" \
  '(linked to `~/.config/dotfiles/wiki-schema.md`), then this file.' > "$WK/CLAUDE.md"
./install.sh --no-deps </dev/null
ok "the wiki's CLAUDE.md points at the new schema" is "$(cat "$WK/CLAUDE.md")" \
"Read [project-wiki's \`wiki/schema.md\`](https://github.com/spanthetree/project-wiki/blob/main/wiki/schema.md)
(linked to \`~/.config/project-wiki/schema.md\`), then this file."
ok "config moved to ~/.config/project-wiki" eval 'test -f ~/.config/project-wiki/wikis -a -f ~/.config/project-wiki/artifacts -a ! -e ~/.config/dotfiles/wikis'
ok "  state too" test -d ~/.local/state/project-wiki/wiki-sessions
ok "wiki, agent-wiki, schema and rules linked" eval 'test -x ~/.local/bin/wiki -a -x ~/.local/bin/agent-wiki -a -L ~/.config/project-wiki/schema.md -a -L ~/.claude/rules/project-wiki.md'
ok "  and for other agents" test -L ~/.agents/rules/wiki.md
ok "a wiki is configured: our four hooks, theirs kept, the wiki's folder allowed" /usr/bin/python3 -c "
import json; d = json.load(open('$HOME/.claude/settings.json'))
assert sorted(d['hooks']) == ['SessionEnd', 'SessionStart', 'Stop', 'UserPromptSubmit'] and d['theme'] == 'dark'
assert d['permissions']['additionalDirectories'] == ['$WK']"
ok "--check: up to date" ./install.sh --check
command rm ~/.claude/rules/project-wiki.md
no "--check: a missing link" ./install.sh --check

step "wiki: repos into the wiki their path routes them to"
mkdir -p "$S/github.com/tester/newone" && git -C "$S/github.com/tester/newone" init -q
wiki add "$S/github.com/tester/newone" >/dev/null
ok "add: a routed repo gets a project stub" is "$(row github.com/tester/newone)" newone
ok "  page, handoff and a log entry" eval "grep -q 'not read yet' '$WK/projects/newone/newone.md' && test -f '$WK/projects/newone/handoff.md' && grep -q 'sync | newone added' '$WK/log.md'"
mkdir -p "$S/github.com/tester/other" && git -C "$S/github.com/tester/other" init -q
wiki add "$S/github.com/tester/other" >/dev/null
ok "  a repo no route takes: left out" is "$(row github.com/tester/other)" ""
wiki remove "$S/github.com/tester/newone" >/dev/null
ok "remove: out of items.tsv" is "$(row github.com/tester/newone)" ""
ok "  its page kept, marked removed" grep -q '^status: removed' "$WK/projects/newone/newone.md"
mkdir -p "$S/git/Legacy" && git -C "$S/git/Legacy" init -q
ok "sync: a repo cloned some other way joins (no ghq: its layout)" eval "wiki sync >/dev/null && [[ \$(row git/Legacy) == legacy ]]"
no "  the wiki itself never does" grep -q notes "$WK/items.tsv"
ok "of <path>: the item, and what a session should do" eval "wiki of '$S/git/Legacy' | grep -q 'tracked as legacy'"
git -C "$S/git/Legacy" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
git -C "$S/git/Legacy" worktree add -q --detach .claude/worktrees/rc  # where Remote Control puts a session
ok "  from a worktree: its main repo's" eval "wiki of '$S/git/Legacy/.claude/worktrees/rc' | grep -q 'tracked as legacy'"
mkdir -p /tmp/addon && git -C /tmp/addon init -q && ln -s /tmp/addon "$S/git/Addon"  # a repo that lives elsewhere
wiki add "$S/git/Addon" >/dev/null
ok "  from a linked repo's real folder (a session's cwd): the link's" eval "wiki of /tmp/addon | grep -q 'tracked as addon'"
git -C "$S/git/Legacy" worktree add -q --detach /tmp/scratch/wt  # a worktree in a session's scratch folder
ok "  from a worktree outside the repo root: its main repo's" eval "wiki of /tmp/scratch/wt | grep -q 'tracked as legacy'"
mkdir -p /tmp/scratch/plain && git -C /tmp/scratch/plain init -q
no "  a repo of its own outside the root: not tracked" wiki of /tmp/scratch/plain

step "context and handoff"
HO=$WK/projects/legacy/handoff.md
wiki handoff legacy "First  title" <<<$'- **State:** built\n\n- **Next:** ship' >/dev/null
ok "handoff: a dated entry on top, what was there kept" eval "sed -n 3p '$HO' | grep -qx \"## $(date +%F): First title\" && grep -q 'not started' '$HO'"
ok "  logged, with a link" eval "grep -q 'handoff | legacy: First title' '$WK/log.md' && grep -q '(projects/legacy/handoff.md)' '$WK/log.md'"
printf '# Handoff: legacy\n\n- **State (2026-01-02):** two\n  - more\n- **Files:** x\n- **2026-01-01:** one\n\n## Old\n\nz\n' > "$HO"
wiki handoff legacy New <<<$'line\n\n- point' >/dev/null
ok "  a file of dated bullets gets a bullet, its text indented" is "$(sed -n 3,9p "$HO")" "- **$(date +%F) (New):**
  line

  - point

- **State (2026-01-02):** two
  - more"
printf '# Handoff: legacy\n\nUndated state.\n\n- **2026-01-01:** one\n' > "$HO"
wiki handoff legacy Top <<<x >/dev/null
ok "  undated text at the top: the new entry goes above it" is "$(grep -n '^## \|^Undated' "$HO" | tr '\n' ' ')" "3:## $(date +%F): Top 7:## Before 9:Undated state. "
cp "$HO" /tmp/ho
no "  empty text refused" eval "wiki handoff legacy Empty </dev/null 2>/dev/null"
no "  an unknown item too" eval "echo x | wiki handoff nosuch T 2>/dev/null"
ok "  and nothing changed" cmp "$HO" /tmp/ho
{ printf '# Handoff: legacy\n\n## Newest\n\n- **2026-01-03:** inside\n\n'; head -c 5000 /dev/zero | tr '\0' x; printf '\n\n## Older\n\nhidden\n'; } > "$HO"
printf '# Rules\nrule one\n' > "$WK/CLAUDE.md"
out=$(wiki context "$S/git/Legacy")
ok "context: page, newest entry whole, rules" eval 'grep -q "^id: legacy" <<<"$out" && grep -q "inside" <<<"$out" && grep -q "rule one" <<<"$out"'
ok "  points to wiki search" grep -q '^Find anything else: wiki search' <<<"$out"
ok "  older entries counted, not shown" eval 'grep -q "(1 older entries" <<<"$out" && ! grep -q hidden <<<"$out"'
mkdir -p "$WK/projects/legacy/items/legacy-t"
printf -- '---\nid: legacy-t\ntype: task\ntitle: "t"\nparent: legacy\nstatus: open\n---\ntask text\n' > "$WK/projects/legacy/items/legacy-t/legacy-t.md"
printf 'legacy-t\ttask\tt\t-\tprojects/legacy/items/legacy-t\n' >> "$WK/items.tsv"
ok "  a task: its parent's page too" eval 'wiki context legacy-t | grep -q "^id: legacy$" && wiki context legacy-t | grep -q "task text"'
no "  an unknown item" wiki context nosuch
cp "$WK/projects/legacy/legacy.md" /tmp/page
{ printf '\n'; for i in $(seq 900); do echo "line $i of a long page"; done; printf '\n## Far down\n\nburied\n'; } >> "$WK/projects/legacy/legacy.md"
out=$(wiki context legacy)
ok "  a long page is cut, naming the sections left out" eval 'grep -q "^(cut: .*sections: Far down)" <<<"$out" && ! grep -q "^buried" <<<"$out"'
ok "  and the whole stays under Claude Code's output limit" test "${#out}" -lt 28000

step "search"
SW=/tmp/search/wiki; SP=$SW/projects/shop
mkdir -p "$SP/items/till" "$SW/raw/shop" "$SW/concepts"
printf 'id\ttype\ttitle\trepo\tpath\nshop\tproject\tShop\t-\tprojects/shop\ntill\ttask\tTill\t-\tprojects/shop/items/till\n' > "$SW/items.tsv"
printf -- '---\nid: shop\ntitle: "Shop"\naliases: [bodega]\n---\n# Shop\n\nIntro.\n\n## Paint\n\nMentions a Walrus here.\n\n```sh\n# not a heading\n```\n\n## Other\n\nunrelated\n' > "$SP/shop.md"
printf '# Zoo\n\n## Walrus care\n\n### Food\n\nfish\n' > "$SW/concepts/zoo.md"
printf -- '---\nid: till\ntitle: "Till"\n---\n# Till\n\nwalrus drawer\n' > "$SP/items/till/till.md"
printf '# Handoff: shop\n\n## 2026-01-02: new\n\ncurrentfact\n\n## 2026-01-01: old\n\noldfact\n' > "$SP/handoff.md"
printf '# Archive\n\narchivedfact\n' > "$SP/handoff-archive.md"
printf '# Log\n\nloggedfact\n' > "$SW/log.md"
printf '# Raw\n\nrawfact\n' > "$SW/raw/shop/a.md"
Q() { PROJECT_WIKIS=/tmp/search/wiki wiki search "$@" 2>/dev/null; }
out=$(Q walrus)
ok "search: a heading match first, with what's under it" eval 'head -1 <<<"$out" | grep -q "zoo.md:3  Zoo > Walrus care$" && grep -qx fish <<<"$out"'
ok "  a body match, ignoring case: path:line, trail, only its section" eval 'grep -q "shop.md:10  Shop > Paint$" <<<"$out" && grep -q "a Walrus here" <<<"$out" && ! grep -q unrelated <<<"$out"'
ok "  a # line in a code block is no heading" grep -qx '# not a heading' <<<"$out"
ok "  several wikis: each result says which" eval '! grep "^==>" <<<"$out" | grep -vqF "==> [/tmp/search/wiki] "'
no "  one wiki: no label" eval 'wiki search legacy | grep -qF "==> ["'
ok "  an alias" eval 'Q bodega | head -1 | grep -q "shop.md:6  Shop$"'
ok "  every word, wherever it is on the way to the section" eval 'Q shop walrus | grep -q "Shop > Paint$" && ! Q walrus nosuchword'
ok "--item: only its pages" eval 'Q walrus --item till | grep -q "till.md:" && ! Q walrus --item till | grep -q "shop.md:\|zoo.md:"'
no "  an unknown item" Q walrus --item nosuch
ok "the newest handoff entry is searched" eval 'Q currentfact | grep -q "handoff.md:3 "'
for w in oldfact archivedfact loggedfact rawfact; do
  no "  $w: not by default" Q "$w"
  ok "  with --all" eval "Q $w --all | grep -qx $w"
done
ok "  --item --all: its raw sources, not the log" eval 'Q rawfact --item shop --all >/dev/null && ! Q loggedfact --item shop --all'
{ printf '# Big\n\n'; for i in $(seq 500); do echo "filler $i"; done; echo 'needle here'; for i in $(seq 40); do printf '\n## Part %s\n\nhaystack %s\n' "$i" "$(head -c 900 /dev/zero | tr '\0' x)"; done; } > "$SW/concepts/big.md"
out=$(Q needle)
ok "a long section is cut around the match" eval 'grep -qx "needle here" <<<"$out" && grep -q "big.md:503 " <<<"$out" && grep -q "^(cut: the section is lines 2-" <<<"$out" && (( ${#out} < 2000 ))'
out=$(Q haystack)
ok "the output is capped, and says how much is left out" eval '(( ${#out} < 11000 )) && grep -q "^([0-9]* more matches not shown: add a word, or --item" <<<"$out"'
ok "no match: exit 1, nothing on stdout" eval '! Q nosuchword && [[ -z $(Q nosuchword) ]]'

step "stale, and a checkout that keeps up"
G() { git -c user.name=t -c user.email=t@t "$@"; }
printf '# Overview\n[a](projects/addon/addon.md)\n' > "$WK/overview.md"
out=$(wiki stale) && exit 1
ok "stale: a page too long, a project the overview lacks" eval 'grep -q "legacy.md: .* KB, over" <<<"$out" && grep -q "^- legacy: not in overview" <<<"$out" && ! grep -q "addon: not in overview" <<<"$out"'
cp /tmp/page "$WK/projects/legacy/legacy.md"
printf '# Handoff: legacy\n\n## 2026-01-01: old\n\nx\n' > "$HO"
sed -i 's/^updated:.*/updated: 2026-01-01/' "$WK/projects/legacy/legacy.md"
ok "  a repo with commits newer than its pages" eval 'wiki stale | grep -q "legacy: 1 commits in git/Legacy since its pages were updated (2026-01-01)"'
ok "  context says so too" eval 'wiki context legacy | grep -q "^STALE: legacy: 1 commits"'
G -C "$WK" add -A && G -C "$WK" commit -qm one && git init -q --bare /tmp/wk.git
git -C "$WK" remote add origin /tmp/wk.git && git -C "$WK" push -qu origin HEAD
git clone -q /tmp/wk.git /tmp/wk2 && echo new > /tmp/wk2/new.md && G -C /tmp/wk2 add -A && G -C /tmp/wk2 commit -qm two && git -C /tmp/wk2 push -q
echo mine >> "$WK/log.md"
wiki stale >/dev/null || true
ok "  behind the remote: fast-forwarded, an uncommitted edit elsewhere kept" eval 'test -f "$WK/new.md" && tail -1 "$WK/log.md" | grep -qx mine'
echo theirs >> /tmp/wk2/log.md && G -C /tmp/wk2 commit -qam three && git -C /tmp/wk2 push -q
ok "  the same file changed on both sides: left alone, and reported" eval 'wiki stale | grep -q "1 commits behind its remote" && tail -1 "$WK/log.md" | grep -qx mine'
touch -d '2 days ago' "$WK/log.md"
ok "  edits left uncommitted for over a day" eval 'wiki stale | grep -q "1 files with uncommitted edits"'

step "handoff commits and pushes, only where allowed"
git -C "$WK" config user.name t && git -C "$WK" config user.email t@t
was=$(git -C "$WK" rev-parse HEAD)
wiki handoff legacy Off <<<x >/dev/null
ok "off by default: nothing committed" test "$(git -C "$WK" rev-parse HEAD)" = "$was"
git -C "$WK" config wiki.push true
out=$(wiki handoff legacy Clash <<<x)
ok "  a conflict with the remote: committed, not pushed, no markers in the checkout" eval 'grep -q "not pushed: it conflicts" <<<"$out" && test -z "$(git -C "$WK" status --porcelain)" && ! grep -q "<<<<" "$WK/log.md"'
echo 'log.md merge=union' > "$WK/.gitattributes" && echo page > "$WK/other.md"
out=$(wiki handoff legacy Both <<<x)
ok "  both sides' log lines merged, every edit pushed" eval 'grep -q "committed and pushed" <<<"$out" && git -C /tmp/wk.git show HEAD:log.md | grep -qx theirs && git -C /tmp/wk.git show HEAD:log.md | grep -qx mine && git -C /tmp/wk.git cat-file -e HEAD:other.md'
mkdir "$WK/agents" && echo rule > "$WK/agents/tracked.md" && G -C "$WK" add agents && G -C "$WK" commit -qm agents
echo edited >> "$WK/agents/tracked.md" && echo new > "$WK/agents/untracked.md"
echo staged > "$WK/agents/staged.md" && git -C "$WK" add agents/staged.md
mkdir -p "$WK/concepts/agents" && echo page > "$WK/concepts/agents/page.md"
git -C "$WK" status --porcelain agents > /tmp/agents-before
out=$(wiki handoff legacy Agents <<<x)
ok "  agents/ at the root left out, edited, staged or new, and said so" eval 'grep -q "committed and pushed" <<<"$out" && grep -q "agents has edits, left uncommitted" <<<"$out" && git -C "$WK" status --porcelain | cmp -s - /tmp/agents-before && test "$(git -C /tmp/wk.git show HEAD:agents/tracked.md)" = rule'
ok "  a folder of that name elsewhere is a page like any other" git -C /tmp/wk.git cat-file -e HEAD:concepts/agents/page.md
G -C "$WK" add agents && G -C "$WK" commit -qm "agents, reviewed"
out=$(wiki handoff legacy Reviewed <<<x)
ok "  committed by hand: the next handoff pushes it, with nothing to say" eval '! grep -q "left uncommitted" <<<"$out" && git -C /tmp/wk.git cat-file -e HEAD:agents/untracked.md'
git -C "$WK" remote set-url origin /tmp/gone.git
out=$(wiki handoff legacy Offline <<<x)
ok "  remote unreachable: committed, and said so" eval 'grep -q "not pushed: git fetch failed" <<<"$out" && test -z "$(git -C "$WK" status --porcelain)"'
git -C "$WK" remote set-url origin /tmp/wk.git && git -C "$WK" config --unset wiki.push

step "Claude Code hooks"
ln -s "$S/git/Legacy" "$S/alias"
out=$(printf '{"session_id":"custom-root","prompt":"check ~/Projects/alias"}' | wiki hook prompt)
ok "prompt recognizes a home-relative path under GHQ_ROOT" grep -q 'tracked as legacy' <<<"$out"
mkdir -p /tmp/stub && printf '#!/bin/sh\necho "claude $*"\n' > /tmp/stub/claude && chmod +x /tmp/stub/claude
H() { PATH=/tmp/stub:$PATH wiki hook "$1"; }
printf '{"type":"assistant","message":{"content":[{"type":"tool_use","input":{"command":"ls"}}]}}\n{"type":"user","tools":[{"input_schema":{"type":{"enum":["x"]}}}]}\n' > /tmp/tr.jsonl  # a type that is no string: skipped
printf '{"type":"user","message":{"content":"addon %s"}}\n{"type":"assistant","message":{"content":[{"type":"tool_use","input":{"file_path":"%s/git/Addon/x"}}]}}\n' "$S/git/Addon" "$S" > /tmp/tr-addon.jsonl
printf '# Rules\n' > "$WK/CLAUDE.md"  # a wiki with operations: start <id>, handoff <id>
out=$(printf '{"session_id":"t1","cwd":"%s","transcript_path":"/tmp/tr.jsonl"}' "$S/git/Legacy" | H session-start)
ok "SessionStart in a tracked repo: context, then handoff" eval 'grep -q "wiki context legacy" <<<"$out" && grep -q "wiki handoff legacy" <<<"$out"'
ok "  leaves committing to wiki handoff" grep -q 'push the wiki yourself.*wiki handoff. does it where the owner allowed' <<<"$out"
out=$(printf '{"session_id":"t1","prompt":"also fix addon please"}' | H prompt)
ok "a prompt naming another repo: its item too" grep -q 'tracked as addon' <<<"$out"
ok "  once a session" is "$(printf '{"session_id":"t1","prompt":"addon again"}' | H prompt)" ""
ok "  after a compaction: its item again, and the other repo's" eval "printf '{\"session_id\":\"t1\",\"source\":\"compact\",\"cwd\":\"$S/git/Legacy\"}' | H session-start | grep -q 'tracked as legacy.*tracked as addon'"
out=$(printf '{"session_id":"w1","cwd":"%s"}' "$WK" | H session-start)
ok "SessionStart in the wiki itself: how to start an item" grep -q 'wiki context <id>.*index.md' <<<"$out"
ok "  in the repo root too" eval "printf '{\"session_id\":\"w2\",\"cwd\":\"$S\"}' | H session-start | grep -q 'is the live copy'"
ok "  outside it: nothing" is "$(printf '{"session_id":"w3","cwd":"/tmp"}' | H session-start)" ""
sed -i 's/^status: .*/&\naliases: [spare parts, bin]/' "$WK/projects/addon/addon.md"
hint() { printf '{"session_id":"%s","prompt":"%s"}' "$1" "$2" | H prompt; }
ok "a prompt with a page's alias: a pointer to it" eval 'hint h1 "look at the Spare-Parts list" | grep -q "may be about addon"'
ok "  once a session, and never counted as worked on" eval '[[ -z $(hint h1 "spare parts") ]] && ! grep -q "\"id\": \"addon\"" ~/.local/state/project-wiki/wiki-sessions/h1.json'
ok "  a short alias, or part of a word: nothing" is "$(hint h2 "the bin has spare partsy things")" ""
touch "$WK/projects/legacy/handoff.md"
cp ~/.local/state/project-wiki/wiki-sessions/t1.json ~/.local/state/project-wiki/wiki-sessions/t1b.json
printf '{"session_id":"t1","transcript_path":"/tmp/tr.jsonl"}' | H session-end; sleep 1
no "SessionEnd: none for an item only mentioned, never in a tool call" grep -q 'wiki item addon' ~/.local/state/project-wiki/wiki-backstop.log
printf '{"session_id":"t1b","transcript_path":"/tmp/tr-addon.jsonl"}' | H session-end; sleep 1
ok "  a headless handoff for an item a tool call named, without one" grep -q 'claude -p .*wiki item addon' ~/.local/state/project-wiki/wiki-backstop.log
no "  none for the one that had it" grep -q 'wiki item legacy' ~/.local/state/project-wiki/wiki-backstop.log
ok "PROJECT_WIKI_OFF: no hook says anything" is "$(printf '{"session_id":"off","cwd":"/tmp/scratch/wt"}' | PROJECT_WIKI_OFF=1 H session-start)" ""
printf '{"session_id":"t2","cwd":"/tmp/scratch/wt"}' | H session-start >/dev/null
stop() { printf '{"session_id":"t2","transcript_path":"/tmp/tr.jsonl"%s}' "${1-}" | H stop; }
ok "Stop: nothing before 30 minutes of work" is "$(stop)" ""
SF=~/.local/state/project-wiki/wiki-sessions/t2.json
/usr/bin/python3 -c "import json,time; d=json.load(open('$SF')); d['start']=time.time()-3600; json.dump(d,open('$SF','w'))"
touch -d '2 hours ago' "$WK/projects/legacy/handoff.md"
ok "  after 30, with tool calls: the same session writes the handoff" eval 'stop | grep -q "\"decision\": \"block\".*commit it yourself: .wiki handoff. does"'
ok "  then not again until 30 more" is "$(stop)" ""
/usr/bin/python3 -c "import json; d=json.load(open('$SF')); d['checkpoint']=0; json.dump(d,open('$SF','w'))"
ok "  never while a stop hook is running" is "$(stop ',"stop_hook_active":true')" ""
ok "  nor with no new tool calls" is "$(stop)" ""
OLD=~/.local/state/project-wiki/wiki-sessions/old.json  # a session file from before marks
/usr/bin/python3 -c "import json,time; json.dump({'start': time.time()-3600, 'items': [{'wiki': '$WK', 'id': 'legacy', 'handoff': '$WK/projects/legacy/handoff.md'}]}, open('$OLD','w'))"
touch -d '2 hours ago' "$WK/projects/legacy/handoff.md"
ok "  a session file from before marks: rebuilt, its cwd's item counts any tool call" eval "printf '{\"session_id\":\"old\",\"cwd\":\"$S/git/Legacy\",\"transcript_path\":\"/tmp/tr.jsonl\"}' | H stop | grep -q 'on legacy'"
ok "  and gets its marks" grep -q '"marks"' "$OLD"
printf '{"session_id":"t4","prompt":"what about addon?"}' | H prompt >/dev/null
SF4=~/.local/state/project-wiki/wiki-sessions/t4.json
/usr/bin/python3 -c "import json,time; d=json.load(open('$SF4')); d['start']=time.time()-3600; json.dump(d,open('$SF4','w'))"
touch -d '2 hours ago' "$WK/projects/addon/handoff.md"
ok "  an item only mentioned: no checkpoint for tool calls elsewhere" is "$(printf '{"session_id":"t4","transcript_path":"/tmp/tr.jsonl"}' | H stop)" ""
ok "  one once a tool call names it" eval 'printf "{\"session_id\":\"t4\",\"transcript_path\":\"/tmp/tr-addon.jsonl\"}" | H stop | grep -q "on addon"'

step "agent-wiki: start and check, for any agent"
digest=$(agent-wiki start legacy | tail -1 | awk '{print $NF}')
no "unchanged handoff rejected" agent-wiki check legacy "$digest"
echo updated >> "$WK/projects/legacy/handoff.md"
ok "changed accepted" agent-wiki check legacy "$digest"
mkdir -p ~/elsewhere/legacy/sub && git -C ~/elsewhere/legacy init -q  # a repo outside ghq's tree, as ~/dotfiles
ok "a repo outside the configured root: its item by folder name" eval "agent-wiki start ~/elsewhere/legacy/sub | grep -q 'tracked as legacy'"
out=$(printf '{"session_id":"cx","cwd":"/tmp/scratch/wt"}' | agent-wiki codex)
ok "Codex's SessionStart from a worktree outside the root: the item" grep -q 'tracked as legacy' <<<"$out"
ok "  recorded for its other hooks" grep -q '"id": "legacy"' ~/.local/state/project-wiki/wiki-sessions/cx.json
ok "  PROJECT_WIKI_OFF: nothing" is "$(printf '{"session_id":"cx2","cwd":"/tmp/scratch/wt"}' | PROJECT_WIKI_OFF=1 agent-wiki codex)" ""

step "uninstall"
./install.sh --uninstall </dev/null >/dev/null
ok "claude remove: only ours out" is "$(tr -d ' \n' < ~/.claude/settings.json)" '{"theme":"dark","hooks":{"Stop":[{"hooks":[{"type":"command","command":"mine"}]}]}}'
no "unlinked" eval 'test -e ~/.local/bin/wiki -o -e ~/.agents/rules/wiki.md -o -e ~/.config/project-wiki/schema.md'
ok "config kept" test -f ~/.config/project-wiki/wikis
