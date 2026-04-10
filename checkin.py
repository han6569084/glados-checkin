#!/usr/bin/env python3
"""GLaDOS daily check-in automation via Playwright."""

import asyncio
import json
import sys
from datetime import datetime
from pathlib import Path

from playwright.async_api import async_playwright

SKILL_DIR = Path(__file__).parent
STATE_FILE = SKILL_DIR / "state" / "glados_session.json"
CONFIG_FILE = SKILL_DIR / "config.json"

CHECKIN_SELECTORS = [
    "button:has-text('Check In')",
    "button:has-text('CheckIn')",
    "button:has-text('CHECK IN')",
    "button:has-text('签到')",
    "[class*='checkin'] button",
    "[class*='check-in'] button",
    "button[class*='checkin']",
    "button[class*='check-in']",
    # GLaDOS v2 / v3 common patterns
    ".ant-btn:has-text('Check')",
    "a:has-text('Check In')",
]


async def run(headed: bool = False):
    config = json.loads(CONFIG_FILE.read_text())
    checkin_url = config["checkin_url"]
    timeout = config.get("timeout_ms", 30000)

    ts = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    print(f"[{ts}] GLaDOS checkin starting — headed={headed}")

    async with async_playwright() as p:
        launch_opts = {"headless": not headed}
        ctx_opts = {}
        if STATE_FILE.exists():
            ctx_opts["storage_state"] = str(STATE_FILE)
            print(f"[{ts}] Loaded state from {STATE_FILE}")

        browser = await p.chromium.launch(**launch_opts)
        context = await browser.new_context(**ctx_opts)
        page = await context.new_page()

        try:
            await page.goto(checkin_url, wait_until="networkidle", timeout=timeout)

            if headed:
                print("请在浏览器中完成登录，登录后直接按 Enter …")
                input()
                # Navigate to the check-in page again after login
                await page.goto(checkin_url, wait_until="networkidle", timeout=timeout)

            # Try clicking a check-in button
            clicked = False
            for sel in CHECKIN_SELECTORS:
                try:
                    btn = page.locator(sel).first
                    if await btn.is_visible(timeout=2000):
                        text = await btn.inner_text()
                        await btn.click()
                        await page.wait_for_timeout(2000)
                        print(f"[OK] Clicked button: '{text.strip()}' ({sel})")
                        clicked = True
                        break
                except Exception:
                    continue

            if not clicked:
                # Dump all visible buttons to help debug
                btns = await page.locator("button").all_inner_texts()
                print(f"[WARN] No check-in button found. Visible buttons: {btns[:10]}")

            # --- Try API fallback ---
            # Some GLaDOS builds expose /api/user/checkin as a GET
            title = await page.title()
            url_now = page.url
            print(f"[INFO] Page: {title!r}  url={url_now}")

            # Save updated state
            STATE_FILE.parent.mkdir(exist_ok=True)
            await context.storage_state(path=str(STATE_FILE))
            ts2 = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
            print(f"[{ts2}] State saved — done.")

        except Exception as e:
            print(f"[ERROR] {e}", file=sys.stderr)
            raise
        finally:
            await context.close()
            await browser.close()


if __name__ == "__main__":
    asyncio.run(run(headed="--headed" in sys.argv))
