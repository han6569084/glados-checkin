#!/usr/bin/env bash
# Daily headless GLaDOS check-in — cron: 10 16 * * * (= 00:10 CST)
set -euo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PYTHON="/home/hanzj/Workspace/openclaw/custom-skills/feishu-mcp-reauth/.venv/bin/python"
LOG_DIR="$SKILL_DIR/logs"
mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR/checkin-$(date +%Y%m%d-%H%M%S).log"

echo "[$(date '+%Y-%m-%d %H:%M:%S')] GLaDOS daily check-in starting..." | tee "$LOG_FILE"

"$PYTHON" "$SKILL_DIR/checkin.py" 2>&1 | tee -a "$LOG_FILE"

echo "[$(date '+%Y-%m-%d %H:%M:%S')] Done." | tee -a "$LOG_FILE"

# Keep last 30 logs only
ls -t "$LOG_DIR"/checkin-*.log 2>/dev/null | tail -n +31 | xargs rm -f
