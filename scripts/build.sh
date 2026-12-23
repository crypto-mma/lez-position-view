#!/usr/bin/env bash
# Build the Basecamp packages into dist/ from this checkout, with every input pinned by
# flake.lock. Needs Docker, and git to list the files.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

scripts/nix.sh -o dist sh -ec '
  build() { nix build "path:/src#$1" --no-update-lock-file --print-build-logs -o "/tmp/$1"; }
  build lgx-portable
  build stablecoin-module-lgx-portable
  cp -L /tmp/lgx-portable/*.lgx /out/stablecoin_position.lgx
  cp -L /tmp/stablecoin-module-lgx-portable/*.lgx /out/stablecoin_module.lgx
  cd /out && sha256sum *.lgx | tee SHA256SUMS
'
