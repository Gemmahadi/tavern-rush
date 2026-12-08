#!/usr/bin/env python3
"""Record the gameplay segment of the Tavern Rush demo video.

Serves web/ locally, plays a FULL 60s round (menu -> start -> sweeping
play -> game over + on-chain panel with the submit command) and saves
Playwright's video as demo-gameplay.webm (~75s). The full demo video
(see DEMO-VIDEO.md) appends the deploy/terminal + live-board segments
after the realm is deployed.

Usage: venv/bin/python record-demo.py
"""
import math
import os
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
WEB = os.path.join(HERE, "web")
PORT = 8322
URL = f"http://127.0.0.1:{PORT}/index.html"
OUT = os.path.join(HERE, "demo-gameplay.webm")

sys.path.insert(0, HERE)

from playwright.sync_api import sync_playwright  # noqa: E402


def main():
    server = subprocess.Popen(
        [sys.executable, "-m", "http.server", str(PORT), "-d", WEB],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )
    time.sleep(1.0)
    try:
        with sync_playwright() as pw:
            browser = pw.chromium.launch(
                args=["--enable-unsafe-swiftshader", "--no-sandbox"],
            )
            ctx = browser.new_context(
                viewport={"width": 1100, "height": 900},
                record_video_dir=HERE,
                record_video_size={"width": 1100, "height": 900},
            )
            page = ctx.new_page()
            page.goto(URL, timeout=60000)
            page.wait_for_selector("#status", state="detached", timeout=60000)
            page.wait_for_timeout(4000)  # menu on screen
            box = page.locator("#canvas").bounding_box()
            assert box, "canvas has no bounding box"
            # START POURING (game coords 480,428 -> canvas box offset).
            page.mouse.click(box["x"] + 480, box["y"] + 428)
            page.wait_for_timeout(1000)
            # Full 60s round with mouse sweeps.
            t0 = time.time()
            step = 0
            while time.time() - t0 < 63:
                frac = (math.sin(step * 0.35) + 1) / 2
                x = box["x"] + 60 + frac * (box["width"] - 120)
                y = box["y"] + box["height"] * 0.8
                page.mouse.move(x, y)
                page.wait_for_timeout(150)
                step += 1
            page.wait_for_timeout(2000)
            # Type a display name so the submit command shows it.
            page.fill("#player-name", "Pip")
            page.wait_for_timeout(3000)  # game-over panel on screen
            video_path = page.video.path()
            ctx.close()
            browser.close()
            os.replace(video_path, OUT)
            print("saved:", OUT, os.path.getsize(OUT), "bytes")
            return 0
    finally:
        server.terminate()


if __name__ == "__main__":
    raise SystemExit(main())
