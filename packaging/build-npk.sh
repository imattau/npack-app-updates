#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 3 ]]; then
  echo "Usage: packaging/build-npk.sh VERSION PUBLISHER OUTPUT_DIR" >&2
  exit 2
fi

version=$1
publisher=$2
output_dir=$(mkdir -p "$3" && cd "$3" && pwd)
repo_root=$(cd "$(dirname "$0")/.." && pwd)
npack_bin=${NPACK_BIN:-$(command -v npack || true)}

[[ -n "$npack_bin" && -x "$npack_bin" ]] || { echo "npack executable not found; set NPACK_BIN" >&2; exit 1; }
command -v jq >/dev/null || { echo "jq is required" >&2; exit 1; }

work=$(mktemp -d)
cleanup() { rm -rf -- "$work"; }
trap cleanup EXIT

root="$work/root"
mkdir -p "$root/bin" "$root/share/npack-omarchy-updates/plugin/i18n" \
  "$root/share/icons/hicolor/scalable/apps"
install -m 0755 "$repo_root/packaging/activate-plugin.sh" "$root/bin/npack-omarchy-updates-activate"
install -m 0755 "$repo_root/packaging/post-install.sh" "$root/share/npack-omarchy-updates/post-install.sh"
install -m 0644 "$repo_root/manifest.json" "$repo_root/BarWidget.qml" \
  "$repo_root/LICENSE" "$repo_root/README.md" "$root/share/npack-omarchy-updates/plugin/"
install -m 0644 "$repo_root/i18n/en.json" "$root/share/npack-omarchy-updates/plugin/i18n/"
install -m 0644 "$repo_root/packaging/npack-omarchy-updates.svg" \
  "$root/share/icons/hicolor/scalable/apps/npack-omarchy-updates.svg"

manifest="$work/npack-omarchy-updates.json"
jq -n \
  --arg publisher "$publisher" \
  --arg version "$version" \
  --arg artifact "npack-omarchy-updates-${version}-linux-any.npk" \
  --arg date "$(date -u +%F)" \
  '{publisher:$publisher,name:"npack-omarchy-updates",version:$version,
    artifact:$artifact,sha256:"",dependencies:[],conflicts:[],os:"linux",arch:"any",format:"npk",
    runtime_requires:[],provides:[],
    post_install:[{action:"run-script",path:"share/npack-omarchy-updates/post-install.sh"}],
    app:{summary:"Show npack application updates in the Omarchy bar",
      description:"An Omarchy bar widget that checks the current user’s npack packages and opens the npack GUI. Requires npack 0.13.0 or newer. Install with npack --user and allow post-install-script to add and enable the widget automatically. A system install or a pre-existing unmanaged copy needs npack-omarchy-updates-activate.",
      homepage:"https://github.com/lostcause/npack-app-updates",license:"MIT",
      categories:["Omarchy-Plugins","System","PackageManager"],
      icon:"share/icons/hicolor/scalable/apps/npack-omarchy-updates.svg",
      release_date:$date}}' > "$manifest"

mkdir -p "$root/.npack"
cp "$manifest" "$root/.npack/manifest.json"
"$npack_bin" pack "$root" --output "$output_dir/npack-omarchy-updates-${version}-linux-any.npk" --strict
"$npack_bin" manifest "$output_dir/npack-omarchy-updates-${version}-linux-any.npk" \
  --output "$output_dir/npack-omarchy-updates-${version}.manifest.json"
(
  cd "$output_dir"
  sha256sum "npack-omarchy-updates-${version}-linux-any.npk" > SHA256SUMS
)
