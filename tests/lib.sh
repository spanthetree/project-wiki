#!/usr/bin/env bash
# Runs inside a fresh container (tests/run.sh): bash /repo/tests/lib.sh <scenario>. Copies the repo to /d, sets up the
# helpers below, then sources tests/scenarios/<scenario>.sh. Any failed check stops it.
#   step <text>                print a heading
#   ok <what> <command...>     the command must succeed
#   no <what> <command...>     the command must fail
#   is <actual> <expected>     the two strings must be equal
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive HOME=/root PATH=/root/.local/bin:$PATH
apt-get update -qq >/dev/null
apt-get install -y -qq sudo python3 curl ca-certificates git procps >/dev/null 2>&1
git config --global --add safe.directory '*'
cp -a /repo /d
cd /d

step() { printf '\n== %s\n' "$*"; }
ok() { local what=$1; shift; if "$@"; then echo "  ok: $what"; else echo "  FAILED: $what ($*)"; exit 1; fi; }
no() { local what=$1; shift; if "$@"; then echo "  FAILED: $what (succeeded: $*)"; exit 1; else echo "  ok: $what"; fi; }
is() { [[ $1 == "$2" ]] || { echo "    got: $1"; echo "    expected: $2"; return 1; }; }

# shellcheck source=/dev/null
. "/repo/tests/scenarios/$1.sh"
printf '\npassed: %s\n' "$1"
