# 🍺 Tavern Rush — Gnome Tavern Hackathon (Gno.land)

**Tavern Rush** is an on-chain arcade game: Pip the gnome catches falling ale
mugs, dodges the sour brew, and puts the best 60-second score on a
**Gno.land leaderboard realm**. Built solo by GEMMA WORKS for the
[Gnome Tavern Hackathon](https://dorahacks.io/hackathon/gnome-tavern)
(gaming track, deadline 18 Dec 2026 08:00 WIB).

![Game over — score 210, on-chain submit command ready](shot-gameover.png)

## Play

- **Move:** ← → / A / D, mouse, or touch.
- **Catch:** ale mug **+10**, golden stein **+50**. Chain catches for a combo
  multiplier up to **x3**. Missing a mug resets the combo.
- **Dodge:** sour brew costs **1 life**. 3 lives, 60 seconds.
- Your best score is saved in the browser. After a round, the page under the
  game builds the exact `gnokey` command to submit your score on-chain.

## The on-chain part

Realm `tavernrush` (Gno, Onyx testnet `onyx-1`):

| Function | What it does |
|---|---|
| `SubmitScore(score, name)` | Records a round. Only your **best** score is kept; `games` always grows. Score must be 1–100,000; names ≤ 24 chars, no newlines/`\|`. |
| `SetName(name)` | Sets/clears your display name without a score. |
| `BestScoreOf(addr)`, `PlayerCount()`, `TotalGames()` | Read-only views. |
| `LeaderboardJSON()` | Top-10 board as JSON, for the web page (`vm/qeval_json`). |
| `Render(path)` | gnoweb Markdown view: how to play + top-10 table. |

Names are sanitized with `sanitize.InlineText` before rendering, so a hostile
name can't inject Markdown links or table rows.

The web page reads the live board straight from the Onyx RPC
(`vm/qeval_json`, CORS `*`) and shows the pre-filled `gnokey maketx call`
command after every round. Submitting is a signed transaction, so the game
itself can't sign for you — you run the command, or use the realm's Actions
tab on gnoweb with an Adena wallet.

## Project layout

```
tavern-rush/          Godot game source (project targets Godot 4.7.2)
  main.gd             all game logic + code-drawn art (no external assets)
  main.tscn           main scene
  shell.html          custom web shell: game + on-chain panel
  export_presets.cfg  Web preset (custom shell, canvas resize: none)
realm/                Gno realm
  tavernrush.gno      SubmitScore / SetName / views / Render
  tavernrush_test.gno 6 tests (best-score, validation, Render, JSON)
  gnomod.toml         module gno.land/r/<deployer>/tavernrush
deploy.sh             one-command deploy: proxy -> balance check -> addpkg
rpc-proxy.py          local forwarder so gnokey can reach the Onyx RPC
                      from behind an egress proxy (translates its
                      JSON-RPC POSTs to URI-style GETs)
web/                  exported web build (static files, host anywhere)
verify-web.py         Playwright end-to-end check (menu → play → game over)
GATE-CHECK.md         eligibility + registration + build decision
SUBMIT-CHECKLIST.md   deploy + video + repo + DoraHacks steps (main session)
```

## Run locally

```bash
# Game (needs the built web dir, or open the Godot project in the editor)
python3 -m http.server 8321 -d web   # then open http://localhost:8321

# Realm tests (needs the Gno toolchain built in toolchain/bin)
toolchain/bin/gno test -p 1 -v realm/
```

## Re-export the web build

The source targets Godot **4.7.2**, but the VM only has 4.7.2 **editor** +
4.3 export templates (the 4.7.2 templates `.tpz` is 1.28 GB and the VM disk
quota is full). The shipped `web/` build was exported with the Godot **4.3**
editor from the scratch copy `tavern-rush-43/` (same files, no `.godot/`
metadata changes to the canonical project):

```bash
cp tavern-rush/main.gd tavern-rush-43/main.gd   # after any game change
<godot-4.3> --headless --export-release Web ../web/index.html --path tavern-rush-43
./venv/bin/python verify-web.py   # full 60s playthrough check
```

If 4.7.2 export templates become available, re-export from `tavern-rush/`
with the 4.7.2 editor — no code changes needed.

## Gno toolchain (already built, in `toolchain/`)

- `toolchain/bin/gno`, `toolchain/bin/gnokey` — built from Gno **v1.8.0**
  source with the bundled Go 1.25.4 (`make install.gno install.gnokey`).
- `toolchain/gno-1.8.0/` — full source, kept so `gno test` can resolve the
  imported packages offline. **Do not push `toolchain/` to the public repo**
  (hundreds of MB); see `.gitignore`.
- Note: Gno's RPC client dials hosts directly and ignores the proxy env, so
  `gno mod download` cannot reach the chain from this VM. The imported
  packages (`avl`, `sanitize`, `ufmt`, `testutils`) are seeded in
  `~/.config/gno/pkg/mod/` with marker files; `gno test` runs fully offline.

## Status (8 Dec 2026)

- ✅ Realm: 6/6 tests pass (`gno test -p 1`), `gno fmt` clean.
- ✅ Web build: verified in headless Chromium — full 60s playthrough,
  score bridged to the page (190), submit command built with the **real**
  realm path, zero page errors.
- ✅ Deployer key created (testnet only): `tavern` →
  `g1m6ww6vghwrxp52pv2dpszfktvx9nhu2wxyenwk`. The address is wired into
  `realm/gnomod.toml`, `realm/tavernrush.gno`, `tavern-rush/shell.html`
  and `web/index.html`. The mnemonic + key password are **not** in this
  repo (kept privately by the deployer).
- ✅ Deploy pipeline proven end-to-end **except the last mile**: unsigned
  `addpkg` tx builds offline (`gnokey maketx addpkg -broadcast=false`),
  `gnokey sign` works, and `gnokey query` reaches Onyx through the local
  forwarder `rpc-proxy.py` (the Gno client dials TCP directly, so it
  cannot use an egress proxy on its own; the forwarder translates its
  JSON-RPC POSTs into URI-style GETs the public RPC answers).
- ⏳ Not done yet: fund the key at the Onyx faucet
  (https://faucet.onyx.testnets.gno.land — needs an hCaptcha solve),
  then run `./deploy.sh` (see `SUBMIT-CHECKLIST.md`). The faucet drip and
  the final broadcast are ordinary outbound requests that need a human
  approval in the session that runs them; they were not completed from
  the sandboxed build session.
