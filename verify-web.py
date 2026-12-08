"""Verify the Tavern Rush web build in headless Chromium.

Serves web/ locally, loads the page, screenshots the menu, clicks START,
plays ~65s with mouse sweeps, then checks the game-over screen, the
on-chain panel (score bridge + submit command) and console errors.
Usage: venv/bin/python verify-web.py
"""
import math
import os
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
WEB = os.path.join(HERE, "web")
PORT = 8321
URL = f"http://127.0.0.1:{PORT}/index.html"

sys.path.insert(0, HERE)

from playwright.sync_api import sync_playwright  # noqa: E402


def main():
    server = subprocess.Popen(
        [sys.executable, "-m", "http.server", str(PORT), "-d", WEB],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )
    time.sleep(1.0)
    errors, logs = [], []
    try:
        with sync_playwright() as pw:
            browser = pw.chromium.launch(
                args=["--enable-unsafe-swiftshader", "--no-sandbox"],
            )
            page = browser.new_page(viewport={"width": 1100, "height": 900})
            page.on("console", lambda m: logs.append(f"{m.type}: {m.text}"))
            page.on("pageerror", lambda e: errors.append(str(e)))
            page.goto(URL, timeout=60000)
            # Wait for the Godot engine to boot and hide the status overlay.
            page.wait_for_selector("#status", state="detached", timeout=60000)
            page.wait_for_timeout(3000)
            page.screenshot(path=os.path.join(HERE, "shot-menu.png"))
            print("menu screenshot saved")

            # Click START POURING (game coords 480,428 -> canvas box offset).
            box = page.locator("#canvas").bounding_box()
            assert box, "canvas has no bounding box"
            print("canvas box:", box)
            page.mouse.click(box["x"] + 480, box["y"] + 428)
            page.wait_for_timeout(1000)
            page.screenshot(path=os.path.join(HERE, "shot-playing.png"))
            print("game started, playing screenshot saved")

            # Play: sweep the mouse across the bar for the full 60s round.
            t0 = time.time()
            step = 0
            while time.time() - t0 < 63:
                frac = (math.sin(step * 0.35) + 1) / 2  # 0..1 sweep
                x = box["x"] + 60 + frac * (box["width"] - 120)
                y = box["y"] + box["height"] * 0.8
                page.mouse.move(x, y)
                page.wait_for_timeout(150)
                step += 1
            page.wait_for_timeout(2000)
            page.screenshot(path=os.path.join(HERE, "shot-gameover.png"))
            print("game-over screenshot saved")

            last = page.locator("#last-score").inner_text()
            best = page.locator("#best-score").inner_text()
            cmd = page.locator("#submit-cmd").inner_text()
            board = page.locator("#board").inner_text()
            print("last-score:", last)
            print("best-score:", best)
            print("submit-cmd:", cmd[:200])
            print("board:", board[:200])

            ok_score = last.strip().isdigit() and int(last) > 0
            ok_cmd = cmd.startswith("gnokey maketx call") and last in cmd
            ok_board = ("not deployed yet" in board.lower()
                        or "No scores yet" in board
                        # Pre-deploy, with the real realm path wired in:
                        # qeval fails because the realm is not published yet.
                        or "Could not fetch the live board" in board)
            print("RESULT score-bridge:", "PASS" if ok_score else "FAIL")
            print("RESULT submit-command:", "PASS" if ok_cmd else "FAIL")
            print("RESULT board-fallback:", "PASS" if ok_board else "FAIL")
            print("RESULT pageerrors:", errors if errors else "none")
            severe = [l for l in logs if l.startswith("error")]
            print("RESULT console-errors:", severe if severe else "none")
            browser.close()
            return 0 if (ok_score and ok_cmd and ok_board and not errors) else 1
    finally:
        server.terminate()


if __name__ == "__main__":
    raise SystemExit(main())
