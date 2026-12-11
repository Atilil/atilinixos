#!/usr/bin/env bash
# Prints nix_changed=true|false: whether HEAD changes a path the flake reads since <base-rev>.
# Usage: nix-changed.sh [base-rev]
# When in doubt (no base, all-zero base of a new branch, unknown base), true.
set -uo pipefail

# A module reading a file outside modules/ must add it here.
# .forgejo/ is listed so a CI change tests itself.
nix_paths='^(modules/|flake\.nix$|flake\.lock$|\.forgejo/)'

base=${1-}
changed=true
# --no-renames lists both sides, so a file moved out of modules/ still counts
if [[ -n $base && ! $base =~ ^0+$ ]] && files=$(git diff --name-only --no-renames "$base" HEAD); then
  grep -qE "$nix_paths" <<<"$files" || changed=false
fi
echo "nix_changed=$changed"
