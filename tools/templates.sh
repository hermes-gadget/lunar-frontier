#!/usr/bin/env bash
# Keep downloaded toolchains separate from the project and the user's editor.
set -euo pipefail
cache="${LF_CACHE:-$HOME/.cache/lunar-frontier}"
out="$cache/data/godot/export_templates/4.8.stable"
file=Godot_v4.8-stable_export_templates.tpz
checksum=1a9f118018565249d83751c9278940b08c1c00bf5c02951a55741a122cefed497fe7178832ec3818b3887f7adab03b0e4f07b0526080325292d2a08679f7e307
mkdir -p "$out"
cd "$cache"
if [[ ! -f "$file" ]]; then
    curl --location --fail --retry 3 --show-error --silent --continue-at - \
        "https://github.com/godotengine/godot-builds/releases/download/4.8-stable/$file" -o "$file.part"
    echo "$checksum  $file.part" | sha512sum --check
    mv "$file.part" "$file"
fi
echo "$checksum  $file" | sha512sum --check
unzip -jo "$file" "templates/linux_*x86_64" "templates/windows_*x86_64*.exe" "templates/version.txt" -d "$out"
chmod +x "$out"/linux_*x86_64
