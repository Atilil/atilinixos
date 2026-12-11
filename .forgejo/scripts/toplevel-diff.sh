#!/usr/bin/env bash
# Markdown report comparing each host's toplevel between two commits of this clone.
# Usage: toplevel-diff.sh <base-rev> <head-rev> [head-toplevels] (needs jq, nvd, nix-diff)
# head-toplevels: "host drvPath" lines already evaluated from head-rev, so head is not evaluated again.
set -eo pipefail

base_rev=$1
head_rev=$2
head_toplevels_file=$3
# Forgejo sets no comment limit, but a huge report is unreadable and slow to render
max_chars=60000

clip() {
  local out
  out=$(cat)
  if ((${#out} > $1)); then printf '%s\n… (tronqué)\n' "${out:0:$1}"; else printf '%s\n' "$out"; fi
}

hosts_of() {
  nix eval --raw "git+file://$PWD?rev=$1#nixosConfigurations" --apply 'c: toString (builtins.attrNames c)'
}

# Prints "drvPath outPath"
toplevel() {
  nix build --no-link --json "$1" | jq -r '.[0] | "\(.drvPath) \(.outputs.out)"'
}

toplevel_ref() {
  echo "git+file://$PWD?rev=$1#nixosConfigurations.$2.config.system.build.toplevel"
}

list_head_hosts() {
  if [[ -n $head_toplevels_file ]]; then
    cut -d' ' -f1 "$head_toplevels_file" | tr '\n' ' '
  else
    hosts_of "$head_rev"
  fi
}

head_ref() {
  if [[ -n $head_toplevels_file ]]; then
    awk -v h="$1" '$1 == h { print $2 "^*" }' "$head_toplevels_file"
  else
    toplevel_ref "$head_rev" "$1"
  fi
}

# Head sha in the title: a stale PR comment from a failed run shows its own push
echo "### Toplevels de \`${head_rev:0:7}\` contre \`${base_rev:0:7}\`"
echo
if [[ -z $base_rev ]]; then
  echo "Base absente, pas de comparaison."
  exit 0
fi
if ! base_hosts=$(hosts_of "$base_rev") || ! head_hosts=$(list_head_hosts); then
  echo "Échec de l'éval des hosts, pas de comparaison."
  exit 0
fi
budget=$((max_chars / ($(wc -w <<<"$head_hosts") + 1)))

for host in $base_hosts; do
  [[ " $head_hosts " == *" $host "* ]] || echo "- **$host** : retiré"
done
for host in $head_hosts; do
  if [[ " $base_hosts " != *" $host "* ]]; then
    echo "- **$host** : nouveau host"
    continue
  fi
  if ! base_toplevel=$(toplevel "$(toplevel_ref "$base_rev" "$host")"); then
    echo "- **$host** : échec du build de la base"
    continue
  fi
  if ! head_toplevel=$(toplevel "$(head_ref "$host")"); then
    echo "- **$host** : échec du build"
    continue
  fi
  read -r base_drv base_out <<<"$base_toplevel"
  read -r head_drv head_out <<<"$head_toplevel"
  if [[ $head_drv == "$base_drv" ]]; then
    echo "- **$host** : identique"
    continue
  fi
  echo "- **$host** : différent"
  echo
  echo '```'
  nvd diff "$base_out" "$head_out" 2>&1 | clip $((budget / 3)) || true
  echo '```'
  echo
  # nix-diff explains a changed drvPath even when nvd sees no package change
  echo "<details><summary>nix-diff</summary>"
  echo
  echo '```'
  nix-diff "$base_drv" "$head_drv" 2>&1 | clip $((budget / 2)) || true
  echo '```'
  echo
  echo "</details>"
  echo
done
