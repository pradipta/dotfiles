#!/usr/bin/env bash
# morning-prep.sh — deterministic parts of the morning routine.
# Handles: (1) ussh cert warm-up (the one MFA), (2) GoLand/Gateway reconnect,
# (3) fetching your open GitHub PRs. The Slack + calendar digest is done by the
# /morning Claude command, which calls this script first.
#
# Usage:
#   morning-prep.sh              # run everything
#   morning-prep.sh cert         # just warm the ussh cert
#   morning-prep.sh goland       # just reconnect GoLand
#   morning-prep.sh prs          # just print open PRs (JSON on stdout)
#   MORNING_LOGIN=cli morning-prep.sh cert   # try terminal MFA instead of browser

set -uo pipefail

DEVPOD_HOST="pradiptas-go.devpod-ind"
GOLAND_PROJECT="/home/user/go-code"
TOOLBOX_APP="JetBrains Toolbox"
USSH_BIN="/opt/uber/bin/ussh"
CERT_RENEW_MARGIN=1800   # renew if the cert expires within this many seconds

say()  { printf '\033[1;36m▸ %s\033[0m\n' "$*"; }
ok()   { printf '\033[1;32m✓ %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m! %s\033[0m\n' "$*"; }

# --- 1. ussh certificate --------------------------------------------------
cert_seconds_left() {
  # Parse "[Valid until <date>, Version N]" from ssh-add -l. Echo seconds left,
  # or nothing if it can't be determined.
  local line until_str exp now
  line=$(ssh-add -l 2>/dev/null | grep -i 'CERT' | head -1) || return
  [[ "$line" =~ Valid\ until\ ([^,]+), ]] || return
  until_str="${BASH_REMATCH[1]}"
  # ssh-add reports UTC, e.g. "Thu 27 Aug 2026 00:09 UTC". macOS `date` can't
  # parse %Z, so strip the trailing " UTC" and parse under TZ=UTC.
  until_str="${until_str% UTC}"
  exp=$(TZ=UTC date -j -f "%a %d %b %Y %H:%M" "$until_str" +%s 2>/dev/null) || return
  now=$(date +%s)
  echo $(( exp - now ))
}

warm_cert() {
  say "Checking ussh certificate…"
  local left; left=$(cert_seconds_left)
  if [[ -n "$left" && "$left" -gt "$CERT_RENEW_MARGIN" ]]; then
    ok "Cert valid for ~$(( left / 3600 ))h $(( (left % 3600) / 60 ))m — no MFA needed."
    return 0
  fi
  warn "Cert missing or expiring soon — renewing now. APPROVE THE MFA PROMPT."
  # IMPORTANT: never pass --ussh-replace here. That removes the current cert
  # *before* fetching a new one, so if the CA is briefly unreachable you're left
  # with no cert at all. A plain login re-issues only when needed and leaves a
  # valid cert untouched. MORNING_LOGIN=cli routes through ussh's terminal MFA
  # flow instead of the browser; default is the normal web flow via ssh.
  local method="${MORNING_LOGIN:-web}"
  # With *no* cert at all, plain `ssh` has nothing to authenticate with, so go
  # straight to the ussh binary — it performs the login and installs the cert.
  if [[ -z "$left" && -x "$USSH_BIN" && "$method" != "cli" ]]; then
    "$USSH_BIN" "$DEVPOD_HOST" true \
      && ok "Cert issued via ussh." \
      || warn "ussh login failed — check VPN, then run 'desk go' manually."
  elif [[ "$method" == "cli" && -x "$USSH_BIN" ]]; then
    "$USSH_BIN" --ussh-login-method cli "$DEVPOD_HOST" true \
      && ok "Cert renewed (cli MFA)." \
      || warn "cli renewal failed — run 'desk go' manually to re-issue."
  else
    ssh -o ConnectTimeout=60 "$DEVPOD_HOST" true \
      && ok "Cert renewed." \
      || warn "Renewal failed — check VPN, then run 'desk go' manually."
  fi
}

# --- 2. GoLand / JetBrains Gateway ---------------------------------------
reconnect_goland() {
  say "Opening JetBrains Toolbox for GoLand on $DEVPOD_HOST ($GOLAND_PROJECT)…"
  # User connects to the devpod GoLand backend from the Toolbox app (Uber TBE
  # plugin manages the backend). Bring Toolbox to the front; the go-code devpod
  # environment is one click from here. Toolbox exposes no CLI/URL scheme to
  # open a specific remote project directly, so this is the reliable entry point.
  open -a "$TOOLBOX_APP" >/dev/null 2>&1 \
    && ok "JetBrains Toolbox opened — pick GoLand on the go-code devpod." \
    || warn "Couldn't open '$TOOLBOX_APP' — is it installed?"
}

# --- 3. Open GitHub PRs ---------------------------------------------------
print_prs() {
  if ! command -v gh >/dev/null 2>&1; then warn "gh not found"; return 1; fi
  # Emitted as JSON so the /morning command can summarize it nicely.
  gh search prs --author=@me --state=open \
    --json title,repository,url,updatedAt,isDraft \
    --limit 30 2>/dev/null
}

main() {
  case "${1:-all}" in
    cert)    warm_cert ;;
    goland)  reconnect_goland ;;
    prs)     print_prs ;;
    all)
      # Cert + GoLand only — the truly mechanical, no-LLM parts.
      # PRs/diffs and the Slack + calendar digest are handled by /morning,
      # which uses the uber-dev code-inbox + slack + google-workspace skills.
      warm_cert
      echo
      reconnect_goland
      ;;
    *) echo "usage: morning-prep.sh [cert|goland|prs|all]"; exit 1 ;;
  esac
}
main "$@"
