#!/usr/bin/env bash
set -euo pipefail

RAW_BASE="${SECOND_BRAIN_BOOTSTRAP_BASE:-https://raw.githubusercontent.com/danabrams/second-brain-remote-bootstrap/main}"
PUBKEY_URL="${SECOND_BRAIN_PUBKEY_URL:-$RAW_BASE/controller-second-brain.pub}"
REMOTE_NAME="${SECOND_BRAIN_REMOTE_NAME:-mac-mini}"
EXPORT_ROOT="${SECOND_BRAIN_EXPORT_ROOT:-$HOME/.second-brain-export}"
ENABLE_REMOTE_LOGIN=0

usage() {
  cat <<'USAGE'
Usage: remote-setup.sh [--enable-remote-login]

Sets up this remote dev machine for second-brain capture:
  - installs the controller Mac public SSH key in ~/.ssh/authorized_keys
  - creates ~/.second-brain-export/codex
  - backs up ~/.codex/state_5.sqlite for rsync, when sqlite3 is available
  - reports Codex and Claude Code session paths

Environment overrides:
  SECOND_BRAIN_BOOTSTRAP_BASE  Raw GitHub base URL
  SECOND_BRAIN_PUBKEY_URL      Direct URL for the controller public key
  SECOND_BRAIN_REMOTE_NAME     Friendly remote name
  SECOND_BRAIN_EXPORT_ROOT     Export cache root
USAGE
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --enable-remote-login)
      ENABLE_REMOTE_LOGIN=1
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
  shift
done

require_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "Missing required command: $1" >&2
    exit 1
  fi
}

require_command curl

tmp_key="$(mktemp)"
trap 'rm -f "$tmp_key"' EXIT

echo "Fetching controller public key from $PUBKEY_URL"
curl -fsSL "$PUBKEY_URL" -o "$tmp_key"

if ! grep -Eq '^(ssh-ed25519|ssh-rsa) ' "$tmp_key"; then
  echo "Downloaded public key does not look like an SSH public key." >&2
  exit 1
fi

mkdir -p "$HOME/.ssh"
chmod 700 "$HOME/.ssh"
touch "$HOME/.ssh/authorized_keys"
chmod 600 "$HOME/.ssh/authorized_keys"

marker_begin="# second-brain-controller begin"
marker_end="# second-brain-controller end"
existing="$(mktemp)"
trap 'rm -f "$tmp_key" "$existing"' EXIT

awk -v begin="$marker_begin" -v end="$marker_end" '
  $0 == begin {skip=1; next}
  $0 == end {skip=0; next}
  skip != 1 {print}
' "$HOME/.ssh/authorized_keys" > "$existing"

{
  cat "$existing"
  echo "$marker_begin"
  cat "$tmp_key"
  echo "$marker_end"
} > "$HOME/.ssh/authorized_keys"
chmod 600 "$HOME/.ssh/authorized_keys"

mkdir -p "$EXPORT_ROOT/codex"

if command -v sqlite3 >/dev/null 2>&1 && [ -f "$HOME/.codex/state_5.sqlite" ]; then
  sqlite3 "$HOME/.codex/state_5.sqlite" ".backup $EXPORT_ROOT/codex/state_5.sqlite"
  echo "Backed up Codex state DB to $EXPORT_ROOT/codex/state_5.sqlite"
else
  echo "Codex state DB backup skipped; sqlite3 or ~/.codex/state_5.sqlite was not found."
fi

if [ "$ENABLE_REMOTE_LOGIN" -eq 1 ]; then
  if command -v systemsetup >/dev/null 2>&1; then
    echo "Enabling macOS Remote Login. You may be prompted for sudo."
    sudo systemsetup -setremotelogin on
  else
    echo "systemsetup not found; enable Remote Login manually."
  fi
fi

echo
echo "Second brain remote setup complete for $REMOTE_NAME."
echo "Detected user: $(id -un)"
echo "Hostname: $(hostname)"
echo "Local hostname candidate: $(hostname -s).local"
echo
echo "Expected paths:"
echo "  Codex sessions: $HOME/.codex/sessions"
echo "  Claude Code projects: $HOME/.claude/projects"
echo "  Export cache: $EXPORT_ROOT"
echo
echo "On the controller Mac, set config/sources.json remote host to one of:"
echo "  $(id -un)@$(hostname)"
echo "  $(id -un)@$(hostname -s).local"
echo "  or your Tailscale SSH hostname"

