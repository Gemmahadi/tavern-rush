#!/usr/bin/env bash
# Tavern Rush — deploy the realm to the Onyx testnet (chain-id onyx-1).
#
# Prerequisites (once):
#   1. A funded deployer key in the local gnokey keybase, e.g.:
#        gnokey add tavern            # keep the mnemonic private
#      Fund it at https://faucet.onyx.testnets.gno.land (hCaptcha, pick
#      Onyx / 100 GNOT). The deploy costs gas + a storage deposit.
#   2. The deployer address wired into realm/gnomod.toml,
#      realm/tavernrush.gno, tavern-rush/shell.html and web/index.html
#      (already done for the `tavern` key in this repo).
#   3. gnokey + gno on PATH, or set GNOKEY/GNO to the toolchain binaries
#      (toolchain/bin/gnokey in this repo's build VM).
#
# Why rpc-proxy.py: gnokey's RPC client dials TCP directly and ignores
# proxy env vars, and the public Gno RPC gateway only answers URI-style
# GETs (it hangs on JSON-RPC POSTs). The proxy listens on
# http://127.0.0.1:26657, translates gnokey's JSON-RPC POSTs into GETs,
# and forwards them through the egress proxy. This script starts it if
# it is not already running.
#
# Usage: ./deploy.sh [key-name]        (default key-name: tavern)
# The script prompts for the key password interactively (twice: once to
# build the tx, once to sign). Nothing secret is printed or stored.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KEY="${1:-tavern}"
GNOKEY="${GNOKEY:-$HERE/toolchain/bin/gnokey}"
REMOTE="${REMOTE:-http://127.0.0.1:26657}"
CHAINID="onyx-1"
REALM_DIR="$HERE/realm"

if [ ! -x "$GNOKEY" ]; then
  echo "gnokey not found at $GNOKEY (set GNOKEY=... or install it)" >&2
  exit 1
fi

# 0. RPC forwarder.
if ! curl -fsS -m 10 "$REMOTE/status" >/dev/null 2>&1; then
  echo "== starting rpc-proxy.py on 127.0.0.1:26657"
  (cd "$HERE" && nohup python3 rpc-proxy.py 26657 \
    > /tmp/rpc-proxy.log 2>&1 &)
  sleep 2
  curl -fsS -m 10 "$REMOTE/status" >/dev/null \
    || { echo "rpc-proxy did not come up; see /tmp/rpc-proxy.log" >&2; exit 1; }
fi

ADDR="$("$GNOKEY" list 2>/dev/null | grep -E "^[0-9]+\. $KEY " \
  | sed -E 's/.*addr: ([a-z0-9]+).*/\1/' | head -1)"
if [ -z "$ADDR" ]; then
  echo "key '$KEY' not found in the keybase (gnokey list)" >&2
  exit 1
fi
echo "== deployer: $KEY ($ADDR)"

# 1. Balance (must be > 0 ugnot).
echo "== balance"
"$GNOKEY" query "bank/balances/$ADDR" -remote "$REMOTE"
echo "(empty data above = unfunded: use the faucet first)"

# 2. Account number + sequence (needed to sign).
echo "== account"
ACCT_JSON="$("$GNOKEY" query "auth/accounts/$ADDR" -remote "$REMOTE")"
read -r ACCT_NUM ACCT_SEQ <<< "$(python3 - "$ACCT_JSON" <<'EOF'
import json, sys
raw = sys.argv[1]
data = ""
for line in raw.splitlines():
    if line.startswith("data:"):
        data = line[5:].strip().strip('"')
        break
if not data:
    sys.exit("no account data (unfunded address?)")
acct = json.loads(data)
base = acct.get("BaseAccount", acct)
print(base.get("account_number", base.get("AccountNumber", 0)),
      base.get("sequence", base.get("Sequence", 0)))
EOF
)"
echo "account_number=$ACCT_NUM sequence=$ACCT_SEQ"

# 3. Build the unsigned addpkg tx (offline, no RPC needed).
PKGPATH="gno.land/r/$ADDR/tavernrush"
echo "== building unsigned addpkg tx for $PKGPATH"
UNSIGNED="$(mktemp)"
"$GNOKEY" maketx addpkg -broadcast=false \
  -pkgpath "$PKGPATH" -pkgdir "$REALM_DIR" \
  -gas-fee 5000ugnot -gas-wanted 5000000 \
  -chainid "$CHAINID" -remote "$REMOTE" "$KEY" \
  > "$UNSIGNED"
echo "unsigned tx: $UNSIGNED ($(wc -c < "$UNSIGNED") bytes)"

# 4. Sign it (offline).
SIGNED="$(mktemp)"
cp "$UNSIGNED" "$SIGNED"
echo "== signing (account $ACCT_NUM, sequence $ACCT_SEQ)"
"$GNOKEY" sign -tx-path "$SIGNED" \
  -account-number "$ACCT_NUM" -account-sequence "$ACCT_SEQ" \
  -chainid "$CHAINID" "$KEY"
echo "signed tx: $SIGNED"

# 5. Broadcast through the proxy.
echo "== broadcasting"
if "$GNOKEY" broadcast "$SIGNED" -remote "$REMOTE"; then
  echo
  echo "DEPLOYED: https://onyx.testnets.gno.land/r/$ADDR/tavernrush"
  echo "Verify: reload the realm page (leaderboard: 'No scores yet'),"
  echo "then submit a test score per SUBMIT-CHECKLIST.md step 2."
else
  echo
  echo "Broadcast failed. The public RPC gateway hangs on JSON-RPC POSTs"
  echo "and drops very long GET URLs, so broadcasting the ~18KB addpkg tx"
  echo "from behind an egress proxy can fail even though queries work."
  echo "Fallbacks (in order):"
  echo "  a. Re-run this script from a machine with direct internet"
  echo "     (gnokey maketx addpkg -broadcast=true ... tavern)."
  echo "  b. Approve the outbound POST in the session that runs this"
  echo "     script, then re-run it."
  echo "The signed tx is preserved at: $SIGNED"
  exit 1
fi
