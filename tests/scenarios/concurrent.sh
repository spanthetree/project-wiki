# shellcheck shell=bash
# Two independently committing machines with a common bare remote, no external credentials.
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=t@t
git init -q -b main /tmp/one
cd /tmp/one || exit
mkdir -p projects/demo
printf 'id\ttype\ttitle\trepo\tpath\ndemo\tproject\tDemo\t-\tprojects/demo\n' > items.tsv
echo '# Demo' > projects/demo/demo.md
file=projects/demo/handoff.md
printf '# Handoff: demo\n\noriginal\n' > "$file"
echo '# Log' > log.md
git add .
git commit -qm base
git init -q --bare -b main /tmp/remote.git
git remote add origin /tmp/remote.git
git push -qu origin main
git clone -q /tmp/remote.git /tmp/two
for repo in one two; do git -C "/tmp/$repo" config wiki.push true; done
handoff() { PROJECT_WIKIS="/tmp/$1" /d/wiki/wiki handoff demo "$2" <<< "body of $2"; }
step "concurrent handoffs to the same item"
handoff one first
out=$(handoff two second)
ok "merged and pushed" grep -q 'committed and pushed' <<< "$out"
git fetch -q
python3 -I - <<'PY'
import fcntl, os, runpy
wiki = runpy.run_path('/d/wiki/wiki')
lock = os.open('.', os.O_RDONLY)
fcntl.flock(lock, fcntl.LOCK_EX)
before = wiki['git']('.', 'rev-parse', 'HEAD')
assert any('in progress' in w for w in wiki['checkout']('.'))
assert wiki['git']('.', 'rev-parse', 'HEAD') == before
os.close(lock)
wiki['checkout']('.')
assert wiki['git']('.', 'rev-parse', 'HEAD') == wiki['git']('.', 'rev-parse', '@{u}')
PY
ok "one wrapper around the initial stub" is "$(grep -c '^## Before$' "$file")" 1
for title in first second; do
  ok "one entry for $title" is "$(grep -c "^body of $title" "$file")" 1
  ok "log entry for $title" is "$(grep -c "demo: $title" log.md)" 1
done
ok "old text retained" grep -qx original "$file"
ok "no scratch worktree" is "$(git -C /tmp/two worktree list | wc -l)" 1
step "archive and retrieve old text"
printf '## 2025-01-01: large\n\n' >> "$file"
head -c 11000 /dev/zero | tr '\0' x >> "$file"
printf '\n\n## Verification\n\n~~~markdown\n## 2024-02-01: example\n~~~\n' >> "$file"
head -c 11000 /dev/zero | tr '\0' x >> "$file"
printf '\n\n## 2024-01-01: old\n\narchivedneedle\n' >> "$file"
handoff one newest
ok "recent bounded" test "$(wc -c < "$file")" -lt 20000
ok "whole entry archived" grep -qx '## 2025-01-01: large' projects/demo/handoff-archive.md
ok "archive linked" grep -q '(handoff-archive.md)' "$file"
ok "current context" eval 'PROJECT_WIKIS=/tmp/one /d/wiki/wiki context demo | grep -q "body of newest"'
no "default search omits archive" env PROJECT_WIKIS=/tmp/one /d/wiki/wiki search archivedneedle
ok "history still searchable" env PROJECT_WIKIS=/tmp/one /d/wiki/wiki search archivedneedle --all
step "conflicting edits of existing entries need a human"
git -C /tmp/two pull -q --ff-only
sed -i 's/body of newest/edited on one/' "$file"
sed -i 's/body of newest/edited on two/' "/tmp/two/$file"
handoff one left
out=$(handoff two right)
ok "no push on conflict" grep -q 'not pushed: it conflicts' <<< "$out"
ok "local version intact" grep -qx 'edited on two' "/tmp/two/$file"
ok "remote version intact" grep -qx 'edited on one' "$file"
ok "no markers or dirty index" is "$(git -C /tmp/two status --porcelain)" ""
