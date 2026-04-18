#!/usr/bin/env bash
set -euo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SYSTEMD_TEMPLATE_DIR="$SKILL_DIR/systemd"
UNIT_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
SERVICE_NAME="glados-checkin.service"
TIMER_NAME="glados-checkin.timer"
SERVICE_TEMPLATE="$SYSTEMD_TEMPLATE_DIR/$SERVICE_NAME"
TIMER_TEMPLATE="$SYSTEMD_TEMPLATE_DIR/$TIMER_NAME"
ON_CALENDAR="*-*-* 00:10:00"
JOB_COMMENT="glados-checkin"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --on-calendar)
      [[ -n "${2:-}" ]] || { echo "Error: --on-calendar requires a value" >&2; exit 1; }
      ON_CALENDAR="$2"
      shift 2
      ;;
    -h|--help)
      echo "Usage: $0 [--on-calendar <expr>]"
      echo "  --on-calendar   systemd OnCalendar expression in local time"
      echo "                  default: '*-*-* 00:10:00'"
      exit 0
      ;;
    *)
      echo "Unknown flag: $1" >&2
      exit 1
      ;;
  esac
done

mkdir -p "$UNIT_DIR"

escaped_skill_dir=$(printf '%s\n' "$SKILL_DIR" | sed 's/[\/&]/\\&/g')
escaped_on_calendar=$(printf '%s\n' "$ON_CALENDAR" | sed 's/[\/&]/\\&/g')

sed \
  -e "s/__SKILL_DIR__/$escaped_skill_dir/g" \
  "$SERVICE_TEMPLATE" > "$UNIT_DIR/$SERVICE_NAME"

sed \
  -e "s/__ON_CALENDAR__/$escaped_on_calendar/g" \
  "$TIMER_TEMPLATE" > "$UNIT_DIR/$TIMER_NAME"

if crontab -l 2>/dev/null | grep -qF "# $JOB_COMMENT"; then
  echo "Removing legacy cron entry '$JOB_COMMENT'..."
  crontab -l 2>/dev/null | grep -vF "# $JOB_COMMENT" | crontab -
fi

systemctl --user daemon-reload
systemctl --user enable --now "$TIMER_NAME"

linger_state=$(loginctl show-user "$USER" -p Linger --value 2>/dev/null || true)
if [[ "$linger_state" != "yes" ]]; then
  echo "Warning: linger is not enabled for $USER." >&2
  echo "Run 'sudo loginctl enable-linger $USER' to allow user timers to run without login." >&2
fi

echo "Installed systemd user timer:"
echo "  Unit dir:    $UNIT_DIR"
echo "  Service:     $SERVICE_NAME"
echo "  Timer:       $TIMER_NAME"
echo "  OnCalendar:  $ON_CALENDAR"
echo "  Persistent:  true"
echo ""
systemctl --user status "$TIMER_NAME" --no-pager --lines=8 || true
echo ""
systemctl --user list-timers "$TIMER_NAME" --no-pager || true
