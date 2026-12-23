#!/usr/bin/env bash
# Run a command in a pinned Nix container against a copy of this checkout. Needs Docker and a git clone.
#
#   scripts/nix.sh [-o <dir>] <command...>
#
# The checkout is copied to /src: tracked files and new files that aren't ignored. With -o,
# whatever the command leaves in /out is copied to <dir>. The Nix store and Nix's caches live in
# a Docker volume, so a second run only builds what changed. NIX_VOLUME names it.
set -euo pipefail

image="nixos/nix:2.31.2@sha256:29fc5fe207f159ceb0143c25c19c774062fee02ce5eda118f3067547b3054894"
volume="${NIX_VOLUME:-logosview-nix}"
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

out=""
if [ "${1:-}" = -o ]; then
  mkdir -p "$2"
  out="$(cd "$2" && pwd)"
  shift 2
fi

# The caches are the ones the Logos repositories name in their own docs and flakes.
nix_config="experimental-features = nix-command flakes
extra-substituters = https://cache.nix.logos.co/public https://logos-co.cachix.org
extra-trusted-public-keys = public:zaDAOkd+E3cQyFm9J7qejQYd9HoLJc1SJvnk68hNWeI= logos-co.cachix.org-1:12K8609ho1pCt0erUQrOrs/KmOuhWq/EhVwhzQRb35E=
filter-syscalls = false"

sources() {
  (cd "$root" && git ls-files -z -co --exclude-standard \
    | COPYFILE_DISABLE=1 tar --no-xattrs --null -T - -c -f -)
}

# The command's own output goes to stderr, so stdout can carry the results.
sources | docker run --rm -i --name "logosview-build-$$" -v "$volume:/nix" \
  -e NIX_CONFIG="$nix_config" -e XDG_CACHE_HOME=/nix/.cache \
  -e LOGOS_BASECAMP -e LOGOS_TEST_TIMEOUT "$image" sh -c '
    mkdir -p /src /out && tar -x -f - -C /src && cd /src && { "$@"; } >&2 && tar -c -f - -C /out .
  ' sh "$@" | if [ -n "$out" ]; then tar -x -f - -C "$out"; else cat >/dev/null; fi
