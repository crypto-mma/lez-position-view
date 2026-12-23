#!/usr/bin/env bash
# Break the screen on purpose, one way at a time, and check that the UI tests notice.
#
#   scripts/test-ui.sh --broken
#
# Runs in the container that scripts/test-ui.sh starts. "$@" is the command that runs the UI tests.
set -uo pipefail

tests=("$@")
missed=0

broken() { # broken <what> <file> <text> <replacement> <the test that has to fail>
  local source
  source="$(cat "src/qml/$2")"
  if [[ "$source" != *"$3"* ]]; then
    echo "MISSED: $1 ($2 no longer has the text to break)"
    missed=1
    return
  fi
  rm -rf /tmp/broken && cp -r src/qml /tmp/broken
  printf '%s\n' "${source/"$3"/"$4"}" >"/tmp/broken/$2"
  "${tests[@]}" --qml-source stablecoin_position=/tmp/broken >/tmp/broken.log 2>&1
  if grep -aF "$5" /tmp/broken.log | grep -aq "✗"; then
    echo "noticed: $1"
  else
    echo "MISSED: $1"
    grep -aE "✓|✗|passed|rror" /tmp/broken.log | tail -20
    missed=1
  fi
}

broken "the verdict is the wrong way round" PositionSection.qml \
  'return position.safe ?' 'return !position.safe ?' "position below the minimum"
broken "a position exactly at the minimum is called above it" PositionSection.qml \
  'position.margin.raw === "0"' 'false' "position exactly at the minimum"
broken "figures stay under another typed address" Main.qml \
  'position: root.shownPosition' 'position: root.position' "another address typed"
broken "the next owner starts with the last owner's figures" Main.qml \
  'position = { state: "loading" };' '' "the next owner"
broken "the figures don't say whose they are" PositionSection.qml \
  'root.position.ownerId ?? ""' '""' "healthy position"
broken "the debt is shown as the required collateral" PositionSection.qml \
  'root.position.required?.text' 'root.position.debt?.text' "healthy position"
broken "a missing position looks like a failed read" PositionSection.qml \
  'case "not_found": return qsTr("Position not found");' '' "position not found"
broken "a chain clock in the future is not reported" Words.qml \
  'Math.abs(time.behindMs)' 'time.behindMs' "chain clock far ahead"
broken "a failed read in the list counts as no position" WalletPositions.qml \
  'failed = failed.concat([next]);' '{}' "a failed read is never"
broken "the list is read without asking" WalletPositions.qml \
  'spacing: Theme.spacing.medium' 'onReadyChanged: if (ready) list(); spacing: 0' "reads nothing until asked"
broken "the list doesn't say that it stops at 20 accounts" WalletPositions.qml \
  'accounts.publicCount > total' 'false' "many accounts"
broken "the redemption rate has the wrong direction" ProtocolSection.qml \
  'case 1: return' 'case -1: return' "open wallet: shows"
broken "the estimate never reaches the minimum" EstimateSection.qml \
  'after > horizon.days * 86400000' 'true' "estimate: the ratio"
broken "a missing program is not reported" Main.qml \
  'visible: root.protocol.state !== "ok"' 'visible: false' "no program configured"
broken "the page doesn't load" Main.qml \
  'property bool ready: false' 'property bol ready: false' "no program configured"
exit "$missed"
