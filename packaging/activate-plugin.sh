#!/usr/bin/env bash
set -euo pipefail

plugin_id="case.npack-updates"
source_dir="$(dirname "$(readlink -f "$0")")/../share/npack-omarchy-updates/plugin"
plugins_dir="${HOME:?HOME is not set}/.config/omarchy/plugins"
target="$plugins_dir/$plugin_id"

if ! command -v omarchy >/dev/null 2>&1; then
  echo "omarchy is not installed or omarchy is not on PATH" >&2
  exit 1
fi
if [[ ! -d "$source_dir" ]]; then
  echo "npack plugin payload is missing: $source_dir" >&2
  exit 1
fi
if [[ -e "$target" || -L "$target" ]]; then
  echo "$target already exists; remove or rename it before activating this npack copy" >&2
  exit 1
fi

mkdir -p "$plugins_dir"
stage=$(mktemp -d "$plugins_dir/.npack-activate.XXXXXX")
cleanup() { rm -rf -- "$stage"; }
trap cleanup EXIT
cp -a "$source_dir/." "$stage/"
omarchy plugin validate "$stage"
mv -- "$stage" "$target"
trap - EXIT
omarchy plugin enable "$plugin_id"
echo "Activated $plugin_id."
