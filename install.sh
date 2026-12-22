#!/usr/bin/env bash
# install.sh [--check | --uninstall] [--no-deps]: project-wiki for one user, on Linux or WSL.
#   (none)       link wiki, agent-wiki and artifacts into ~/.local/bin, run the artifacts service, and add the wiki
#                hooks to Claude Code when a wiki is configured. Safe to re-run: it changes only what's out of date.
#   --check      report what's missing or out of date, change nothing (exit 1 if anything is)
#   --uninstall  take all of it out again; your wikis, ~/.config/project-wiki and the apt packages stay
#   --no-deps    skip apt and the mermaid and 3d-force-graph downloads (a caller such as dotfiles installs them)
# Per machine, never in the repo: ~/.config/project-wiki/wikis (which wikis, and the repos each takes),
# ~/.config/project-wiki/artifacts (root=~/Software by default, firewall=open: other machines may connect), ~/.config/project-wiki/artifacts-url.
set -euo pipefail
REPO=$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)
CONF=$HOME/.config/project-wiki
STATE=${XDG_STATE_HOME:-$HOME/.local/state}/project-wiki
SHARE=$HOME/.local/share/project-wiki
MERMAID=https://cdn.jsdelivr.net/npm/mermaid@11/dist/mermaid.min.js
# the wiki Graph tab's library (MIT), pinned: a new version is a new URL and checksum here
FORCEGRAPH=https://cdn.jsdelivr.net/npm/3d-force-graph@1.81.0/dist/3d-force-graph.min.js
FORCEGRAPH_SHA256=3e0376d80761f15157840d08f7d2c76a2e4a2b5564f6b6bb8bb0770206d9e176
# repo file -> link under $HOME. ~/.agents/rules is where agents other than Claude Code look for rules.
LINKS=(
  wiki/wiki                  .local/bin/wiki
  wiki/wiki                  .local/bin/agent-wiki
  wiki/schema.md             .config/project-wiki/schema.md
  wiki/claude-rule.md        .claude/rules/project-wiki.md
  wiki/claude-rule.md        .agents/rules/wiki.md
  artifacts/artifacts        .local/bin/artifacts
  artifacts/artifacts.service .config/systemd/user/artifacts.service
  artifacts/claude-rule.md   .claude/rules/project-wiki-artifacts.md
  artifacts/claude-rule.md   .agents/rules/artifacts.md
)

log() { printf '  %s\n' "$*"; }
warn() { printf '  ! %s\n' "$*" >&2; }
have() { command -v "$1" >/dev/null 2>&1; }
is_wsl() { grep -qi microsoft /proc/version 2>/dev/null; }
user_systemd() { have systemctl && systemctl --user show-environment >/dev/null 2>&1; }

link() {  # link <repo file> <dest under $HOME>: replaces a symlink; anything else is kept, and --uninstall puts it back
  local src=$REPO/$1 dest=$HOME/$2 backup=$STATE/backup/$2
  [[ -L $dest && $(readlink "$dest") == "$src" ]] && return 0
  if [[ -e $dest && ! -L $dest && ! -e $backup ]]; then
    mkdir -p "$(dirname "$backup")" && mv "$dest" "$backup" && log "kept ~/$2 in $STATE/backup"
  elif [[ -e $dest && ! -L $dest ]]; then
    mv "$dest" "$dest.bak.$(date +%Y%m%d%H%M%S)" && log "backed up $dest"
  fi
  mkdir -p "$(dirname "$dest")"
  ln -sfn "$src" "$dest"
  log "linked ~/$2"
}

deps() {
  local missing=() p
  for p in python3 python3-markdown python3-pygments; do
    dpkg-query -W -f='${db:Status-Abbrev}' "$p" 2>/dev/null | grep -q '^ii' || missing+=("$p")
  done
  if ((${#missing[@]})); then
    if have apt-get; then
      log "apt: ${missing[*]}"
      sudo apt-get install -y -qq --no-upgrade "${missing[@]}" >/dev/null
    else
      warn "install ${missing[*]} with your package manager: artifacts shows Markdown as source until then"
    fi
  fi
  if [[ ! -s $SHARE/mermaid.min.js ]]; then  # a local copy: pages load no CDN
    mkdir -p "$SHARE"
    curl -fsSL -o "$SHARE/mermaid.min.js.part" "$MERMAID" && mv "$SHARE/mermaid.min.js.part" "$SHARE/mermaid.min.js" &&
      log "downloaded mermaid.min.js" || warn "mermaid download failed: diagrams show as text (re-run to retry)"
  fi
  local fg=$SHARE/3d-force-graph.min.js
  if [[ ! -s $fg ]] || ! echo "$FORCEGRAPH_SHA256  $fg" | sha256sum -c --status; then
    mkdir -p "$SHARE"
    if curl -fsSL -o "$fg.part" "$FORCEGRAPH" && echo "$FORCEGRAPH_SHA256  $fg.part" | sha256sum -c --status; then
      mv "$fg.part" "$fg" && log "downloaded 3d-force-graph.min.js"
    else
      command rm -f "$fg.part"; warn "3d-force-graph download failed or didn't match its checksum: the wiki Graph tab shows a list only (re-run to retry)"
    fi
  fi
}

migrate() {  # from dotfiles before it split this out (dotfiles 9.0.0): per-machine config and state, moved once
  local f old=$HOME/.config/dotfiles olds=${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles
  for f in wikis artifacts artifacts-url; do
    [[ -f $old/$f && ! -L $old/$f && ! -e $CONF/$f ]] || continue
    mkdir -p "$CONF" && mv "$old/$f" "$CONF/$f" && log "moved ~/.config/dotfiles/$f to ~/.config/project-wiki/"
  done
  for f in wiki-sessions claude-dirs.json wiki-backstop.log; do
    [[ -e $olds/$f && ! -e $STATE/$f ]] || continue
    mkdir -p "$STATE" && mv "$olds/$f" "$STATE/$f"
  done
}

# artifacts: a user service serving the configured root on 127.0.0.1:8765. With firewall=open in ~/.config/project-wiki/artifacts
# it listens on every interface; on WSL, artifacts/firewall.ps1 then lets it through the Hyper-V firewall (private
# networks only), from an elevated PowerShell: a UAC prompt, once. Without the line, a rule left from before goes.
fw_open() { grep -qE '^[[:space:]]*firewall[[:space:]]*=[[:space:]]*open[[:space:]]*(#.*)?$' "$CONF/artifacts" 2>/dev/null; }
FW_RULE="Get-NetFirewallHyperVRule -Name project-wiki-artifacts, dotfiles-artifacts -ErrorAction SilentlyContinue"
fw_rule() { [[ -n $(cd /mnt/c && powershell.exe -NoProfile -Command "$FW_RULE" 2>/dev/null) ]]; }
fw() {  # fw [-Remove]: run artifacts/firewall.ps1 elevated, and wait for it
  local ps; ps=$(wslpath -w "$REPO/artifacts/firewall.ps1")
  (cd /mnt/c && powershell.exe -NoProfile -Command "Start-Process powershell -Verb RunAs -Wait -WindowStyle Hidden -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File','$ps'${1:+,'$1'}") >/dev/null 2>&1
}
setup_artifacts() {
  if user_systemd; then
    systemctl --user daemon-reload
    systemctl --user enable -q artifacts.service && systemctl --user restart artifacts.service  # restart: a new script
    log "artifacts: serving the configured root on port 8765, $(fw_open && echo 'open to other machines' || echo 'this machine only') (artifacts url <file> prints its address)"
  else
    warn "artifacts: no user systemd here; run 'artifacts serve' yourself"
  fi
  is_wsl && have powershell.exe || return 0
  if fw_open && ! fw_rule; then
    log "artifacts: allowing port 8765 through the Hyper-V firewall (private networks; accept the UAC prompt)"
    fw
    fw_rule || warn "artifacts: no firewall rule (UAC prompt declined?); only this PC can reach it. A re-run asks again"
  elif ! fw_open && fw_rule; then
    log "artifacts: removing the Hyper-V firewall rule, no longer needed (accept the UAC prompt)"
    fw -Remove
  fi
}

repoint() {  # each wiki's CLAUDE.md and AGENTS.md: from where dotfiles kept the schema to here. Left uncommitted
  local w f
  while IFS= read -r w; do
    for f in "$w/CLAUDE.md" "$w/AGENTS.md"; do
      [[ -f $f && ! -L $f ]] && grep -qE 'config/dotfiles/wiki-schema\.md|linux/wiki/schema\.md' "$f" || continue
      local before; before=$(sha256sum <"$f")
      sed -i -e 's|~/\.config/dotfiles/wiki-schema\.md|~/.config/project-wiki/schema.md|g' \
        -e 's|https://github\.com/spanthetree/dotfiles/blob/main/linux/wiki/schema\.md|https://github.com/spanthetree/project-wiki/blob/main/wiki/schema.md|g' \
        -e "s|dotfiles' \`linux/wiki/schema\.md\`|project-wiki's \`wiki/schema.md\`|g" "$f"
      if [[ $(sha256sum <"$f") == "$before" ]]; then warn "${f/#$HOME/\~} names dotfiles' old schema path in words this can't rewrite: edit it"
      else log "${f/#$HOME/\~}: points at project-wiki's schema now (commit it in that wiki)"; fi
    done
  done < <("$HOME/.local/bin/wiki" list)
}

setup_claude() {  # the wiki hooks in ~/.claude/settings.json, only while a wiki is configured; then new repos into wikis
  local wiki=$HOME/.local/bin/wiki
  if [[ -z $("$wiki" list) ]]; then "$wiki" claude remove; return 0; fi
  "$wiki" claude check >/dev/null || { "$wiki" claude install; log "Claude Code: wiki hooks (start, prompt, end) and the wikis' folders"; }
  "$wiki" sync
}

do_install() {
  echo "project-wiki: installing from $REPO"
  ((NO_DEPS)) || deps
  migrate
  local i
  for ((i = 0; i < ${#LINKS[@]}; i += 2)); do link "${LINKS[i]}" "${LINKS[i+1]}"; done
  setup_artifacts
  repoint
  setup_claude
  echo "project-wiki: done"
}

do_check() {
  local bad=0 i dest
  for ((i = 0; i < ${#LINKS[@]}; i += 2)); do
    dest=$HOME/${LINKS[i+1]}
    [[ -L $dest && $(readlink "$dest") == "$REPO/${LINKS[i]}" ]] || { warn "$dest: not linked to $REPO/${LINKS[i]}"; bad=1; }
  done
  if [[ -x $HOME/.local/bin/wiki && -n $("$HOME/.local/bin/wiki" list) ]]; then
    "$HOME/.local/bin/wiki" claude check >/dev/null || { warn "Claude Code: wiki hooks out of date"; bad=1; }
  fi
  user_systemd && ! systemctl --user is-active -q artifacts.service && { warn "artifacts.service not running"; bad=1; }
  ((bad)) || echo "project-wiki: up to date"
  return $bad
}

do_uninstall() {
  echo "project-wiki: uninstalling"
  [[ -x $HOME/.local/bin/wiki ]] && "$HOME/.local/bin/wiki" claude remove && log "Claude Code: wiki hooks removed"
  if [[ -L $HOME/.config/systemd/user/artifacts.service ]] && user_systemd; then
    systemctl --user disable -q --now artifacts.service 2>/dev/null || true
    log "artifacts: service stopped and disabled"
  fi
  if is_wsl && have powershell.exe && fw_rule; then
    log "artifacts: removing the Hyper-V firewall rule (accept the UAC prompt)"
    fw -Remove
  fi
  local i dest
  for ((i = 0; i < ${#LINKS[@]}; i += 2)); do  # only links into this repo: anything else there isn't ours
    dest=$HOME/${LINKS[i+1]}
    [[ -L $dest && $(readlink "$dest") == "$REPO/${LINKS[i]}" ]] && command rm -f "$dest" && log "unlinked ~/${LINKS[i+1]}"
    if [[ -e $STATE/backup/${LINKS[i+1]} && ! -e $dest && ! -L $dest ]]; then
      mv "$STATE/backup/${LINKS[i+1]}" "$dest" && log "restored ~/${LINKS[i+1]}"
    fi
  done
  user_systemd && systemctl --user daemon-reload
  command rm -f "$SHARE/mermaid.min.js" "$SHARE/3d-force-graph.min.js"; rmdir "$SHARE" 2>/dev/null || true  # a checkout kept there stays
  echo "project-wiki: removed. Kept: ~/.config/project-wiki, $STATE, your wikis, apt packages"
}

NO_DEPS=0 MODE=do_install
for a in "$@"; do
  case $a in
    --check) MODE=do_check ;;
    --uninstall) MODE=do_uninstall ;;
    --no-deps) NO_DEPS=1 ;;
    -h|--help) sed -n '2,9s/^# \{0,1\}//p' "$0"; exit 0 ;;
    *) echo "install.sh: unknown option $a (--help)" >&2; exit 2 ;;
  esac
done
$MODE
