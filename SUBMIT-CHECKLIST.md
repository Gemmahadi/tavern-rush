# Tavern Rush — Submit Checklist (main session)

Deadline: **18 Dec 2026 08:00 WIB** (01:00 UTC). DoraHacks account:
**hacker9280** (Google gemmahadi@gmail.com, session saved). Everything below
is still to do — nothing here has been deployed, pushed, or submitted.

## 0. What is already built and verified (29 Nov 2026)

- Realm `realm/tavernrush.gno` — 6/6 `gno test` pass, `gno fmt` clean.
- Web build `web/` (Godot 4.3 export of the 4.7.2-targeted source) — full
  60s Playwright playthrough verified, score bridged to the page, zero
  console/page errors. See `verify-web.py`, `shot-menu.png`,
  `shot-gameover.png`.
- Toolchain `toolchain/bin/gno` + `gnokey` (Gno v1.8.0) already built.
- The realm + page still carry the placeholder `your-g1-address` — every
  step below replaces it with the real deployer address.

## 1. Wallet + faucet (Adi, ~10 min)

- [ ] Create a key (on Adi's machine, or any machine with `gnokey`):
  `toolchain/bin/gnokey add tavern` — **write down the mnemonic, keep it
  private**. Get the address: `toolchain/bin/gnokey query <address>` or
  `gnokey list`.
- [ ] Fund it: https://faucet.gno.land — paste the `g1…` address, pick
  **Onyx testnet**, submit.
- [ ] Confirm: `toolchain/bin/gnokey query bank/balances/<g1addr> -remote https://rpc.latest.testnets.gno.land:443`
  (needs > 0 ugnot; deploy costs gas + a storage deposit).

## 2. Deploy the realm to Onyx testnet (chain-id `onyx-1`)

- [ ] In `realm/gnomod.toml`, replace `your-g1-address` with the real `g1…`
  address (same string in `tavernrush.gno` doc comments is only a comment,
  but update it too for consistency).
- [ ] Deploy from `realm/`:
  ```
  toolchain/bin/gnokey maketx addpkg \
    -pkgpath "gno.land/r/<G1ADDR>/tavernrush" -pkgdir . \
    -gas-fee 5000ugnot -gas-wanted 5000000 \
    -chainid onyx-1 -remote https://rpc.latest.testnets.gno.land:443 tavern
  ```
- [ ] Verify the realm page renders:
  `https://onyx.testnets.gno.land/r/<G1ADDR>/tavernrush` — should show the
  leaderboard ("No scores yet") and the Source tab with `tavernrush.gno`.
- [ ] Verify the JSON view works (this is what the game page fetches):
  ```
  python3 -c "print('0x' + ('gno.land/r/<G1ADDR>/tavernrush.LeaderboardJSON()').encode().hex())"
  # then GET https://rpc.onyx.testnets.gno.land:443/abci_query?path=vm/qeval_json&data=<that hex>
  # expect: {"results":[{"V":{"@type":"/gno.StringValue","value":"[]"}}]}
  ```
- [ ] Submit one test score by hand:
  ```
  toolchain/bin/gnokey maketx call -pkgpath "gno.land/r/<G1ADDR>/tavernrush" \
    -func SubmitScore -args 100 -args "Pip" \
    -gas-fee 2000ugnot -gas-wanted 2000000 \
    -chainid onyx-1 -remote https://rpc.latest.testnets.gno.land:443 tavern
  ```
  Then reload the realm page — the board must show Pip / 100.

## 3. Point the game at the deployed realm

- [ ] In `web/index.html` (the exported file — edit the copy that gets
  hosted, and also `tavern-rush/shell.html` so re-exports keep it):
  replace **both** `your-g1-address` occurrences (`TAVERN_REALM` and
  `TAVERN_GNOWEB`) with the real `g1…` address.
- [ ] Reload the hosted game page: the board must now show Pip / 100
  (fetched live), and the submit command must contain the real realm path.
- [ ] Play one round in a real browser, copy the submit command, run it
  with `gnokey` — your new score must appear on the board. This is the
  end-to-end proof for the demo video.

## 4. Host the game

- [ ] Upload the contents of `web/` (static files, no server code needed)
  to `https://gemmaworks.web.id/tavern-rush/` (or any static host).
- [ ] Open it in a real desktop + mobile browser: menu → play → game over
  → panel. Note: headless screenshots in this repo look slightly blurry
  (SwiftShader); confirm crispness on a real browser before recording.

## 5. Public repo

- [ ] `git init` in `~/workspace/prize-runs/gnome-tavern/` (or push to an
  existing repo) and push to **GitHub public**. `.gitignore` is already in
  place — it excludes `toolchain/` (hundreds of MB), `venv/`,
  `tavern-rush-43/` and `web-shell/`.
- [ ] Check the repo on github.com in a logged-out window: README renders,
  `realm/` + `tavern-rush/` + `web/` are all visible, no secrets
  (no mnemonics, no keystore, no passwords — none exist in this folder).
- [ ] Repo URL to use in the submission: `https://github.com/Gemmahadi/tavern-rush`
  (create it under Adi's account; adjust if the name differs).

## 6. Demo video (mandatory)

- [ ] Record in a **real browser** (not headless): 60–90 seconds.
  Suggested script: menu → start → catch a few mugs + one golden stein →
  dodge a sour brew → game over → panel shows the score + copy the submit
  command → run the `gnokey` command in a terminal (or show the Actions
  tab) → reload the page, the score is on the live board.
- [ ] Upload to YouTube **Unlisted** (channel Gemma Hadi, as with CatchLog).
- [ ] Keep the raw recording until after judging (21 Dec).

## 7. Submit on DoraHacks

- [ ] Open https://dorahacks.io/hackathon/gnome-tavern as **hacker9280**,
  click **Submit Build**.
- [ ] Fill in: repo link (step 5), live game URL (step 4), realm URL
  `https://onyx.testnets.gno.land/r/<G1ADDR>/tavernrush`, demo video URL
  (step 6). Track: gaming. Description: 60-second gnome bartender arcade,
  score + leaderboard stored in a Gno realm on Onyx testnet.
- [ ] **Adi checks the finished submission first** (standing rule: final
  send of a prize entry goes to Adi for a check), then submit.
- [ ] Confirm the submission shows as submitted; it can be edited until
  the 18 Dec 08:00 WIB deadline.

## 8. After submitting

- [ ] Judging 18–21 Dec, winners 21 Dec, KYC by 22 Dec, payout 23–24 Dec
  (GNOT). Keep the game + realm live: the retention prize (up to 2× the
  upfront prize at months 3 and 6) needs monthly deploys, 50/100 unique
  addresses, adoption by ≥1 other project, and an active community — not
  guaranteed, don't count on it.
- [ ] If the realm needs a fix after deploy, it is a NEW `addpkg` under a
  new path (realms are immutable once published) — then update the game
  page's `TAVERN_REALM` to match.

## Gotchas found during the build (don't re-learn these)

- Gno's RPC client ignores proxy env vars and dials directly — `gno mod
  download` cannot work from this VM. Tests run offline via seeded
  packages in `~/.config/gno/pkg/mod/` + marker files (see README).
- In Gno tests, `testing.SetRealm(...)` must be called **directly in the
  test body**, not in a helper — a helper's override is undone on return.
- The old test bug: `SubmitScore` reported "new personal best!" only after
  `best` was already updated, so it could never fire — fixed, with a
  regression test.
- The 4.7.2 export templates `.tpz` is 1.28 GB and the VM disk quota is
  full — that's why the shipped web build is a Godot 4.3 export. The
  4.3-template `.tpz` in `~/workspace/cpn/dl/` is actually 4.3, not 4.7.2.
- Disk quota is a btrfs qgroup: `df` shows free space while writes fail
  with EDQUOT. If writes start failing again, free space first (see
  `~/AGENTS.md` disk-quota entry) — never build in `/tmp` (wiped on restart).
