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
ok "SessionStart in a tracked repo: start, then handoff" eval 'grep -q "start legacy" <<<"$out" && grep -q "handoff legacy" <<<"$out"'
out=$(printf '{"session_id":"t1","prompt":"also fix addon please"}' | H prompt)
ok "a prompt naming another repo: its item too" grep -q 'tracked as addon' <<<"$out"
ok "  once a session" is "$(printf '{"session_id":"t1","prompt":"addon again"}' | H prompt)" ""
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
ok "  after 30, with tool calls: the same session writes the handoff" eval 'stop | grep -q "\"decision\": \"block\".*handoff"'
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
