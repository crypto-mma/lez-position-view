#!/usr/bin/env bash
# Start a throwaway local LEZ chain with the stablecoin program on it and three positions: one
# well above the minimum ratio, one just above it and one below it. The market price is about
# 0.9375, so the program sets a rising redemption price. Runs until stopped (Ctrl-C or kill).
#
#   LEZ_DIR=<LEZ checkout> LEZ_PROGRAMS_DIR=<lez-programs checkout> e2e/local-chain.sh <out dir>
#
# Needs cargo, jq and python3 on PATH, and three programs built from source (versions in the
# README):
#   in LEZ_DIR:  cargo build --release --locked --features standalone,prove -p sequencer_service
#                cargo build --release --locked -p wallet
#   in SPEL's spel-cli, and put it on PATH:
#                cargo build --release --locked --features risc0-zkvm/prove
# The "prove" features run programs in-process. Without them RISC Zero's r0vm is needed, which
# has no Linux arm64 release. SEQUENCER_BIN and WALLET_BIN override where the first two are.
#
# The sequencer runs in RISC Zero dev mode, so proofs are faked. Everything stays in <out dir>,
# including the wallet (password "e2e", LEZ's public debug key). When ready it writes
# <out dir>/chain.json.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
: "${LEZ_DIR:?set LEZ_DIR to a logos-execution-zone checkout}"
: "${LEZ_PROGRAMS_DIR:?set LEZ_PROGRAMS_DIR to a lez-programs checkout}"
out="${1:?usage: local-chain.sh <out dir>}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"

UNIT=000000000000000000 # 18 decimals
export WORK_DIR="$out/chain"
# shellcheck source=/dev/null
source "$LEZ_PROGRAMS_DIR/e2e/lib/chain.sh"

# The programs that run on the public testnet, checked against the ImageIDs published in
# lez-programs DEPLOYMENTS.md.
[ -f "$out/programs/stablecoin.bin" ] || python3 -I "$here/fetch_programs.py" "$out/programs"
for name in token twap_oracle stablecoin; do
  image="$(spel program-id "$out/programs/$name.bin" | grep -oiE '[0-9a-f]{64}' | head -1)"
  [ -n "$image" ] && grep -q "$image" "$LEZ_PROGRAMS_DIR/DEPLOYMENTS.md" \
    || chain_fail "$name.bin has ImageID '$image', which DEPLOYMENTS.md doesn't list"
  chain_log "$name.bin has the published ImageID $image"
done

chain_init
chain_start

account() { # account <label>: a new public wallet account, by label
  wallet account new public --label "$1" >>"$LOG_DIR/accounts.log" 2>&1
  wallet account id --account-id "$1" 2>/dev/null | grep -oE '[1-9A-HJ-NP-Za-km-z]{32,44}' | head -1
}

admin="$(account admin)"
oracle_source="$(account oracle-source)"
collateral_def="$(account collateral-def)"
collateral="$(account collateral-holding)"

manifest="$out/deployment.json"
chain_log "Deploying the token, oracle and stablecoin programs..."
# 0.9375 in Q64.64, which the oracle rounds to its own steps, and a gain that turns the gap to 1
# into 2e-12 per millisecond, 6.5% a year.
chain_step deploy env REPO_ROOT="$LEZ_PROGRAMS_DIR" STABLECOIN_MANIFEST_OUT="$manifest" \
  STABLECOIN_ORACLE_INITIAL_PRICE=17293822569102704640 \
  STABLECOIN_PROPORTIONAL_GAIN=32000000000000000 \
  STABLECOIN_BIN="$out/programs/stablecoin.bin" TWAP_BIN="$out/programs/twap_oracle.bin" \
  TOKEN_BIN="$out/programs/token.bin" FEE_PAYER="$FEE_PAYER" STABLECOIN_ADMIN="$admin" \
  STABLECOIN_ORACLE_SOURCE="$oracle_source" COLLATERAL_DEFINITION="$collateral_def" \
  COLLATERAL_HOLDING="$collateral" STABLECOIN_MINIMUM_DEBT_AMOUNT="10$UNIT" \
  STABLECOIN_DEBT_CEILING="1000000$UNIT" bash "$LEZ_PROGRAMS_DIR/scripts/deploy-stablecoin.sh"

field() { jq -er ".$1" "$manifest"; }
stablecoin="$(field stablecoinProgramId)"
token="$(field tokenProgramId)"
engine="$(field engine)"
stablecoin_def="$(field stablecoinDefinition)"
surplus="$(field surplusHolding)"
clock="$(field clock)"
twap="$(field twapOracleProgramId)"
oracle="$(field marketPriceOracle)"

vault_of() { # vault_of <owner>: the account that holds that position's collateral
  (cd "$LEZ_PROGRAMS_DIR" && RISC0_SKIP_BUILD=1 cargo run -q -p stablecoin_program \
    --example stablecoin_pdas -- "$stablecoin" "$1") | awk '$1 == "position_vault" { print $2; exit }'
}

send() { # send <log name> <idl> <program> <spel send arguments...>
  local name="$1" idl="$2" program="$3"
  shift 3
  chain_step "$name" spel --idl "$LEZ_PROGRAMS_DIR/artifacts/$idl-idl.json" \
    --program "$program" --fee-payer "$FEE_PAYER" send "$@"
}

chain_log "Opening the positions..."
borrowed="$(account stablecoin-holding)"
send init-holding token "$token" --root "$borrowed" --signer "$borrowed" \
  -- initialize-holding --definition "$stablecoin_def"

open_position() { # open_position <label> <collateral> <debt>: echoes the owner
  local owner vault
  owner="$(account "$1")"
  vault="$(vault_of "$owner")"
  send "$1-open" stablecoin "$stablecoin" --root "$owner" --signer "$owner" \
    --signer "$collateral" --no-auto-actors --actor "$engine@$stablecoin" \
    --actor "$vault@$token" --actor "$collateral_def@$token" --actor "$collateral@$token" \
    -- open-position --collateral-holding "$collateral" --initial-collateral-amount "$2$UNIT"
  send "$1-borrow" stablecoin "$stablecoin" --root "$owner" --signer "$owner" \
    --no-auto-actors --actor "$engine@$stablecoin" --actor "$clock" \
    --actor "$stablecoin_def@$token" --actor "$surplus@$token" --actor "$borrowed@$token" \
    -- generate-debt --to "$borrowed" --amount "$3$UNIT"
  echo "$owner"
}
healthy="$(open_position healthy-owner 600 200)" # 300%
close="$(open_position close-owner 51 25)"       # 204%
low="$(open_position low-owner 320 200)"         # 160%

# Raising the minimum from 150% to 200% leaves the last position below it.
send raise-minimum stablecoin "$stablecoin" --root "$admin" --signer "$admin" \
  --no-auto-actors --actor "$engine@$stablecoin" \
  -- set-minimum-collateralization-ratio --new-ratio 2000000000000000000000000000

send update-rate stablecoin "$stablecoin" --root "$engine" --no-auto-actors --actor "$clock" \
  --actor "$oracle@$twap" -- update-redemption-rate

jq -n --arg rpc "http://127.0.0.1:3040" --arg stablecoin "$stablecoin" \
  --arg twap "$twap" --arg engine "$engine" --arg oracle "$oracle" --arg healthy "$healthy" \
  --arg close "$close" --arg low "$low" --arg missing "$borrowed" --arg admin "$admin" \
  --arg wallet "$LEE_WALLET_HOME_DIR" \
  '{rpc: $rpc, stablecoinProgram: $stablecoin, twapOracleProgram: $twap, engine: $engine,
    oracle: $oracle,
    owners: {healthy: $healthy, nearMinimum: $close, belowMinimum: $low, none: $missing},
    admin: $admin, wallet: $wallet}' >"$out/chain.json"
chain_log "Ready: $out/chain.json"
wait "$SEQ_PID"
