#!/usr/bin/env bash
# Install a crontab entry to run the GLaDOS daily check-in.
# Default schedule: 10 0 * * * (local time) = 00:10 CST on this machine

set -euo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CRON_EXPR="10 0 * * *"
JOB_COMMENT="glados-checkin"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --cron)
      [[ -n "${2:-}" ]] || { echo "Error: --cron requires a value" >&2; exit 1; }
      CRON_EXPR="$2"
      shift 2
      ;;
    -h|--help)
      echo "Usage: $0 [--cron <expr>]"
      echo "  --cron   Cron expression in the machine's local timezone (default: '10 0 * * *' = 00:10 CST)"
      exit 0
      ;;
    *)
      echo "Unknown flag: $1" >&2
      exit 1
      ;;
  esac
done

CRON_CMD="$CRON_EXPR $SKILL_DIR/run-daily.sh >> $SKILL_DIR/logs/cron.log 2>&1 # $JOB_COMMENT"

# Check if already installed
if crontab -l 2>/dev/null | grep -qF "# $JOB_COMMENT"; then
  echo "Cron job '$JOB_COMMENT' already exists. Removing old entry first..."
  crontab -l 2>/dev/null | grep -vF "# $JOB_COMMENT" | crontab -
fi

# Add new entry
( crontab -l 2>/dev/null; echo "$CRON_CMD" ) | crontab -

echo "Cron job installed:"
echo "  Schedule: $CRON_EXPR (interpreted in the machine's local timezone)"
echo "  Command:  $SKILL_DIR/run-daily.sh"
echo "  Logs:     $SKILL_DIR/logs/cron.log"
echo ""
echo "Current crontab:"
crontab -l
