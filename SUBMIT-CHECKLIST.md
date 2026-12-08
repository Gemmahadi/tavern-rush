# Tavern Rush — Submit Checklist (main session)

Deadline: **18 Dec 2026 08:00 WIB** (01:00 UTC). DoraHacks account:
**hacker9280** (Google gemmahadi@gmail.com, session saved).

## 0. What is already done (8 Dec 2026, build session)

- Repo **public and pushed**: https://github.com/Gemmahadi/tavern-rush
  (main `a62bbb5f`; 32 files: game + realm + web build + deploy tooling).
- Realm `realm/tavernrush.gno` — 6/6 `gno test` pass, `gno fmt` clean.
- Web build `web/` — full 60s Playwright playthrough verified with the
  **real** realm path in the submit command (score 190), zero page errors.
- Deployer key `tavern` created (testnet only):
  `g1m6ww6vghwrxp52pv2dpszfktvx9nhu2wxyenwk` — wired into
  `realm/gnomod.toml`, `realm/tavernrush.gno`, `tavern-rush/shell.html`,
  `web/index.html`. Mnemonic + key password are kept privately, NOT in
  the repo. **Do not create a second key** — the realm path is bound to
  this address.
- Deploy pipeline proven except the last mile: unsigned `addpkg` tx
  builds offline, `gnokey sign` works, `gnokey query` reaches Onyx
  through `rpc-proxy.py` (needed: gnokey dials TCP directly, ignoring
  the egress proxy; the public RPC also only answers URI-style GETs).
- Demo gameplay segment recorded: `demo-gameplay.webm` (81s, score 350)
  + full assembly plan in `DEMO-VIDEO.md`.
- **Still to do:** fund the key (step 1) → deploy (step 2, one command:
  `./deploy.sh`) → point-check the game (step 3) → host the game
  (step 4) → final video assembly (step 6) → submit on DoraHacks
  (step 7). Step 5 (public repo) is DONE.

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

- [x] Key created 8 Dec 2026 (build session): `tavern` →
  `g1m6ww6vghwrxp52pv2dpszfktvx9nhu2wxyenwk`. Mnemonic + password are
  kept privately by the build session, NOT in the repo.
- [ ] Fund it: https://faucet.onyx.testnets.gno.land — paste the `g1…`
  address, pick **Onyx testnet**, solve the hCaptcha, submit 100 GNOT.
  (The faucet's API is `POST {jsonrpc:"2.0",method:"drip",
  params:[address,"100000000ugnot"],meta:{captcha:<hcaptcha-token>}}` —
  the token only comes from solving the captcha in a browser. The
  build session could not complete this: outbound POSTs from the
  sandbox are held for approval, and the captcha needs a browser.)
- [ ] Confirm: `toolchain/bin/gnokey query bank/balances/<g1addr> -remote http://127.0.0.1:26657`
  (with `rpc-proxy.py` running — see `deploy.sh`; it starts the proxy
  itself). Needs > 0 ugnot; deploy costs gas + a storage deposit.

## 2. Deploy the realm to Onyx testnet (chain-id `onyx-1`)

- [x] `realm/gnomod.toml` already carries the real `g1…` address.
- [ ] Run `./deploy.sh` (from this repo root; key `tavern` by default).
  It starts `rpc-proxy.py` if needed, checks the balance, builds the
  unsigned `addpkg` tx, signs it with the on-chain account
  number/sequence, and broadcasts. It prompts for the key password.
  If broadcast fails with a 502 (the public RPC hangs on JSON-RPC
  POSTs and drops ~18KB GET URLs from behind an egress proxy), run the
  same deploy from a machine with direct internet instead — the signed
  tx is preserved and the command is printed by the script.
  Manual equivalent (needs direct internet, no proxy):
  ```
  toolchain/bin/gnokey maketx addpkg \
    -pkgpath "gno.land/r/<G1ADDR>/tavernrush" -pkgdir realm/ \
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

- [x] **DONE 8 Dec 2026:** https://github.com/Gemmahadi/tavern-rush
  (public, main `a62bbb5f`). README renders, `realm/` + `tavern-rush/` +
  `web/` + `deploy.sh` + `rpc-proxy.py` all visible, no secrets
  (no mnemonics, no keystore, no passwords — none exist in this folder).
  Local git history and the GitHub API-made history have different SHAs
  by design — **do not force-push**.
- [ ] Re-check the repo page in a logged-out window before submitting.

## 6. Demo video (mandatory)

- [x] Gameplay segment recorded 8 Dec 2026: `demo-gameplay.webm` (81s,
  full round, score 350) via `record-demo.py`. Full script + assembly
  in `DEMO-VIDEO.md`.
- [ ] After deploy, record the terminal + live-board segments (see
  `DEMO-VIDEO.md`), assemble `tavern-rush-demo.mp4` (~60s), upload to
  YouTube **Unlisted** (channel Gemma Hadi).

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
