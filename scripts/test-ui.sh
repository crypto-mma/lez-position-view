#!/usr/bin/env bash
# Run the UI tests (tests/*.mjs) in Basecamp 0.4.2's test launcher, headless, in a container.
#
#   scripts/test-ui.sh [arguments for Basecamp's dev launcher]
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

# The commit the 0.4.2 release was built from. The release itself has no test inspector.
export LOGOS_BASECAMP="${LOGOS_BASECAMP:-github:logos-co/logos-basecamp/12e35064e0342d8be94341efe8768a4fcddb9f19}"
export LOGOS_TEST_TIMEOUT="${LOGOS_TEST_TIMEOUT:-300}"
scripts/nix.sh nix run "path:/src#ui-tests" --no-update-lock-file -- \
  --module /src/tests/wallet-opener "$@"
