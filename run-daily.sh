#!/usr/bin/env bash
# Daily headless GLaDOS check-in — systemd timer: 00:10 CST local time
set -euo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PYTHON="/home/hanzj/Workspace/openclaw/custom-skills/feishu-mcp-reauth/.venv/bin/python"
CONFIG_FILE="$SKILL_DIR/config.json"
LOG_DIR="$SKILL_DIR/logs"
mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR/checkin-$(date +%Y%m%d-%H%M%S).log"

send_feishu_notification() {
  local status_label="$1"
  local exit_code="$2"

  "$PYTHON" - "$CONFIG_FILE" "$LOG_FILE" "$status_label" "$exit_code" <<'PY'
import json
import sys
from datetime import datetime
from pathlib import Path
from urllib import error, request

config_path = Path(sys.argv[1])
log_path = Path(sys.argv[2])
status_label = sys.argv[3]
exit_code = int(sys.argv[4])

try:
	config = json.loads(config_path.read_text())
except Exception as exc:
	print(f"[WARN] Failed to load config for Feishu webhook: {exc}", file=sys.stderr)
	sys.exit(0)

webhook_url = (config.get("feishu_webhook_url") or "").strip()
if not webhook_url:
	print("[INFO] Feishu webhook is not configured; skipping notification.")
	sys.exit(0)

log_lines = []
try:
	log_lines = log_path.read_text().splitlines()
except Exception as exc:
	print(f"[WARN] Failed to read log for Feishu webhook: {exc}", file=sys.stderr)

summary_lines = []
for line in reversed(log_lines):
	stripped = line.strip()
	if not stripped:
		continue
	summary_lines.append(stripped)
	if len(summary_lines) == 6:
		break
summary_lines.reverse()

headline = "GLaDOS 签到成功" if exit_code == 0 else "GLaDOS 签到失败"
timestamp = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
body = [
	headline,
	f"时间: {timestamp}",
	f"状态: {status_label}",
	f"退出码: {exit_code}",
]
if summary_lines:
	body.append("日志摘要:")
	body.extend(summary_lines)

payload = json.dumps({"text": "\n".join(body)}).encode("utf-8")
req = request.Request(
	webhook_url,
	data=payload,
	headers={"Content-Type": "application/json"},
	method="POST",
)

try:
	with request.urlopen(req, timeout=20) as response:
		print(f"[INFO] Feishu webhook sent: HTTP {response.status}")
except error.HTTPError as exc:
	print(f"[WARN] Feishu webhook failed: HTTP {exc.code}", file=sys.stderr)
except Exception as exc:
	print(f"[WARN] Feishu webhook failed: {exc}", file=sys.stderr)
PY
}

echo "[$(date '+%Y-%m-%d %H:%M:%S')] GLaDOS daily check-in starting..." | tee "$LOG_FILE"

set +e
"$PYTHON" "$SKILL_DIR/checkin.py" 2>&1 | tee -a "$LOG_FILE"
checkin_status=${PIPESTATUS[0]}
set -e

if [[ "$checkin_status" -eq 0 ]]; then
  final_status="success"
else
  final_status="failure"
fi

echo "[$(date '+%Y-%m-%d %H:%M:%S')] Done. status=$final_status exit_code=$checkin_status" | tee -a "$LOG_FILE"

send_feishu_notification "$final_status" "$checkin_status" | tee -a "$LOG_FILE"

# Keep last 30 logs only
ls -t "$LOG_DIR"/checkin-*.log 2>/dev/null | tail -n +31 | xargs rm -f

exit "$checkin_status"
