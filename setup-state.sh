#!/usr/bin/env bash
# One-time headed first-run — log in to GLaDOS in the Playwright browser
# to capture session state for subsequent headless runs.
set -euo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PYTHON="/home/hanzj/Workspace/openclaw/custom-skills/feishu-mcp-reauth/.venv/bin/python"

echo "Opening headed browser for GLaDOS login..."
"$PYTHON" "$SKILL_DIR/checkin.py" --headed

echo ""
echo "Login state saved. You can now run headless daily check-ins."
