#!/usr/bin/env bash
# tests/lint.sh: the quick checks (seconds, no containers): bash and Python syntax, shellcheck, PowerShell parsing
# (when pwsh is there). CI runs it; run it before committing too.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 2
fail=0
check() { local what=$1; shift; if out=$("$@" 2>&1); then echo "ok    $what"; else echo "FAIL  $what"; sed 's/^/    /' <<<"$out"; fail=1; fi; }
mapfile -t sh < <(git ls-files -co --exclude-standard | grep -E '\.sh$')
py=(wiki/wiki artifacts/artifacts)

check "bash syntax" bash -c 'for f; do bash -n "$f" || exit 1; done' _ "${sh[@]}"
if command -v shellcheck >/dev/null; then check "shellcheck (warnings)" shellcheck -S warning -x "${sh[@]}"
else echo "skip  shellcheck (not installed)"; fi
check "python syntax" /usr/bin/python3 -I -c 'import ast, sys; [ast.parse(open(f).read(), f) for f in sys.argv[1:]]' "${py[@]}"
check "install.sh --help" bash -c './install.sh --help | grep -q -- --uninstall'
if command -v pwsh >/dev/null; then
  check "PowerShell syntax" pwsh -NoProfile -Command '$e = $null; [void][System.Management.Automation.Language.Parser]::ParseFile((Resolve-Path artifacts/firewall.ps1), [ref]$null, [ref]$e); if ($e) { $e; exit 1 }'
else echo "skip  PowerShell syntax (no pwsh)"; fi
exit $fail
