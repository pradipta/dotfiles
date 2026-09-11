#!/usr/bin/env bash
# wow-prep.sh — deterministic parts of the week-on-week (WoW) doc routine.
# Handles: (1) Monday-anchored week math, (2) the Friday reminder LaunchAgent,
# (3) backing up the doc before a rewrite. The actual data pull (Phabricator /
# GitHub / uPlan), the questions, and the doc write are done by the /wow
# Claude command, which calls this script first.
#
# Usage:
#   wow-prep.sh weeks [N]     # JSON: the last N Monday-anchored weeks (default 6)
#   wow-prep.sh current       # just this week's Monday, as YYYY-MM-DD
#   wow-prep.sh backup <md>   # copy a downloaded doc into the timestamped backup dir
#   wow-prep.sh notify        # fire the macOS reminder (used by launchd)
#   wow-prep.sh install       # install + load the Friday LaunchAgent
#   wow-prep.sh uninstall     # unload + remove it
#   wow-prep.sh status        # is the agent loaded, when does it next fire

set -uo pipefail

DOC_URL="https://docs.google.com/document/d/1iYMmBVnQ3pzrYOMedEjZTApGA1GnfPu_Yl8jFOCU8F8/edit"
BACKUP_DIR="$HOME/Documents/google-workspace/wow_backups"
AGENT_LABEL="com.pradipta.wow-reminder"
AGENT_PLIST="$HOME/Library/LaunchAgents/${AGENT_LABEL}.plist"
SELF="$HOME/.claude/scripts/wow-prep.sh"

say()  { printf '\033[1;36m▸ %s\033[0m\n' "$*"; }
ok()   { printf '\033[1;32m✓ %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m! %s\033[0m\n' "$*"; }

# --- 1. week math ---------------------------------------------------------
# Weeks are Monday-anchored to match the doc's "# Week of <Mon DD, YYYY>" headings.
current_monday() { date -j -v-mon +%Y-%m-%d; }

weeks_json() {
  local n="${1:-6}" i mon sun label
  printf '[\n'
  for (( i=0; i<n; i++ )); do
    mon=$(date -j -v-mon -v-$(( i * 7 ))d +%Y-%m-%d)
    sun=$(date -j -v+6d -f "%Y-%m-%d" "$mon" "+%Y-%m-%d")
    label=$(date -j -f "%Y-%m-%d" "$mon" "+%b %d, %Y")
    printf '  {"heading": "Week of %s", "monday": "%s", "sunday": "%s"}' "$label" "$mon" "$sun"
    [[ $i -lt $(( n - 1 )) ]] && printf ','
    printf '\n'
  done
  printf ']\n'
}

# --- 2. backup ------------------------------------------------------------
# The Docs API has no prepend, so /wow rewrites the whole doc to keep it
# newest-first. Always snapshot the downloaded markdown before that happens.
backup_doc() {
  local src="${1:-}"
  [[ -z "$src" || ! -f "$src" ]] && { warn "usage: wow-prep.sh backup <downloaded.md>"; return 1; }
  mkdir -p "$BACKUP_DIR"
  local dest="$BACKUP_DIR/wow_$(date +%Y%m%d_%H%M%S).md"
  cp "$src" "$dest" && ok "Backed up to $dest"
  # keep the 12 most recent snapshots
  ls -1t "$BACKUP_DIR"/wow_*.md 2>/dev/null | tail -n +13 | while read -r old; do rm -f "$old"; done
}

# --- 3. Friday reminder ---------------------------------------------------
notify() {
  local mon; mon=$(current_monday)
  local label; label=$(date -j -f "%Y-%m-%d" "$mon" "+%b %d")
  osascript -e "display notification \"Run /wow to fill the week of ${label}.\" with title \"WoW doc\" subtitle \"Weekly log is waiting\" sound name \"Glass\"" \
    && ok "Reminder fired for week of $label." \
    || warn "osascript failed — check Notification permissions for your terminal."
}

install_agent() {
  [[ -x "$SELF" ]] || warn "$SELF is not executable yet — run: chmod +x $SELF"
  mkdir -p "$(dirname "$AGENT_PLIST")"
  # Friday 16:47. Off the :00/:30 marks on purpose so it doesn't land in the
  # same instant as every other calendar job on the machine.
  cat > "$AGENT_PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>            <string>${AGENT_LABEL}</string>
  <key>ProgramArguments</key>
  <array>
    <string>/bin/bash</string>
    <string>${SELF}</string>
    <string>notify</string>
  </array>
  <key>StartCalendarInterval</key>
  <dict>
    <key>Weekday</key> <integer>5</integer>
    <key>Hour</key>    <integer>16</integer>
    <key>Minute</key>  <integer>47</integer>
  </dict>
  <key>RunAtLoad</key>        <false/>
  <key>StandardOutPath</key>  <string>/tmp/wow-reminder.log</string>
  <key>StandardErrorPath</key><string>/tmp/wow-reminder.log</string>
</dict>
</plist>
PLIST
  launchctl unload "$AGENT_PLIST" >/dev/null 2>&1
  launchctl load "$AGENT_PLIST" \
    && ok "Reminder installed — fires Fridays at 16:47." \
    || warn "launchctl load failed; plist is at $AGENT_PLIST"
}

uninstall_agent() {
  launchctl unload "$AGENT_PLIST" >/dev/null 2>&1
  rm -f "$AGENT_PLIST" && ok "Reminder removed."
}

status_agent() {
  if launchctl list | grep -q "$AGENT_LABEL"; then
    ok "Reminder is loaded (Fridays 16:47)."
    launchctl list "$AGENT_LABEL" 2>/dev/null | grep -Ei 'LastExitStatus|PID' || true
  else
    warn "Reminder is NOT loaded. Install with: bash $SELF install"
  fi
  echo "Doc: $DOC_URL"
}

main() {
  case "${1:-weeks}" in
    weeks)     weeks_json "${2:-6}" ;;
    current)   current_monday ;;
    backup)    backup_doc "${2:-}" ;;
    notify)    notify ;;
    install)   install_agent ;;
    uninstall) uninstall_agent ;;
    status)    status_agent ;;
    *) echo "usage: wow-prep.sh [weeks N|current|backup <md>|notify|install|uninstall|status]"; exit 1 ;;
  esac
}
main "$@"
