# Tavern Rush — Demo Video Plan (mandatory for submission)

Target: 60–90 seconds, recorded in a **real browser** if possible (the
headless recording below is SwiftShader-blurry; re-record the gameplay
segment in a real browser before the final upload when you can).

## Already recorded

`demo-gameplay.webm` (81.4s, 7.9 MB, 1100×900) — full 60s round, recorded
8 Dec 2026 with `record-demo.py` (Playwright, headless Chromium):
menu → start → sweeping play (score 270 mid-round) → TIME'S UP, score 350
(new best) → on-chain panel with the submit command carrying the real
realm path. Verified frame by frame (menu / playing / game over).

Trim for the final video: drop the first ~8s (Godot loading splash) and
the last ~2s. Suggested ffmpeg (keeps 8s–79s, ~71s):

```bash
ffmpeg -y -ss 8 -to 79 -i demo-gameplay.webm -c copy demo-gameplay-trimmed.webm
```

## Full script (after the realm is deployed)

| # | Shot | Length | How |
|---|---|---|---|
| 1 | Title card: "Tavern Rush — on-chain arcade on Gno.land" | 3s | Text overlay on the menu shot |
| 2 | Gameplay: catch mugs + one golden stein, dodge a sour brew | ~20s | `demo-gameplay.webm` trimmed (8s–28s) |
| 3 | Game over → panel shows score + submit command | ~8s | `demo-gameplay.webm` (70s–79s) |
| 4 | Terminal: run the submit command, tx succeeds | ~10s | Screen-record `gnokey maketx call ...` (see below) |
| 5 | Reload the game page: live board shows the new score | ~8s | Screen-record the hosted game page |
| 6 | Realm page on gnoweb: leaderboard table with the score | ~8s | Screen-record `https://onyx.testnets.gno.land/r/<addr>/tavernrush` |
| 7 | End card: repo + play links | 3s | Text overlay |

Total ≈ 60s. No voiceover needed; add captions naming each step.

## Segment 4 — the exact command (after deploy)

```bash
gnokey maketx call -pkgpath "gno.land/r/g1m6ww6vghwrxp52pv2dpszfktvx9nhu2wxyenwk/tavernrush" \
  -func SubmitScore -args 350 -args "Pip" \
  -gas-fee 2000ugnot -gas-wanted 2000000 \
  -chainid onyx-1 -remote https://rpc.latest.testnets.gno.land:443 tavern
```

(Use the score from the recorded round; run it from a machine with
direct internet, or through `rpc-proxy.py` — see `deploy.sh`.)

## Assembly + upload

```bash
# Concatenate the trimmed gameplay with the terminal/board clips
# (all clips must share codec/size; re-encode to mp4 first if needed):
ffmpeg -y -i demo-gameplay-trimmed.webm -c:v libx264 -pix_fmt yuv420p gameplay.mp4
ffmpeg -y -i gameplay.mp4 -i terminal.mp4 -i board.mp4 \
  -filter_complex "[0:v][1:v][2:v]concat=n=3:v=1:a=0[outv]" \
  -map "[outv]" tavern-rush-demo.mp4
```

Upload the final `tavern-rush-demo.mp4` to YouTube **Unlisted** (channel
Gemma Hadi) and paste the URL into the DoraHacks submission. Keep the raw
clips until after judging (21 Dec).
