#!/usr/bin/env bash
# Installs a copy of GE-Proton with the patched vkd3d-proton (NV_dgc path restored)
# as a new Steam compatibility tool. The original GE-Proton is not modified.
#
# Usage: ./install.sh [BASE_PROTON_FOLDER_NAME]
#   default base: GE-Proton11-16 (folder name in compatibilitytools.d, with or without -x86_64)
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_NAME="${1:-GE-Proton11-16}"
TOOL_NAME="${BASE_NAME%-x86_64}-nvdgc"
DISPLAY_NAME="${BASE_NAME%-x86_64} + vkd3d 3.0.1 NV DGC"

die() { echo "ERROR: $*" >&2; exit 1; }

# 1. Find Steam (native or Flatpak).
STEAM=""
for d in "$HOME/.local/share/Steam" "$HOME/.steam/steam" "$HOME/.var/app/com.valvesoftware.Steam/.local/share/Steam"; do
  if [ -d "$d/steamapps" ]; then STEAM="$(readlink -f "$d")"; break; fi
done
[ -n "$STEAM" ] || die "Steam folder not found."
CT="$STEAM/compatibilitytools.d"
echo "Steam: $STEAM"

# 2. Find the base GE-Proton.
SRC=""
for n in "$BASE_NAME" "$BASE_NAME-x86_64" "${BASE_NAME%-x86_64}"; do
  if [ -f "$CT/$n/proton" ]; then SRC="$CT/$n"; break; fi
done
[ -n "$SRC" ] || die "$BASE_NAME not found in $CT. Install it with ProtonPlus first (or pass another GE-Proton folder name)."
VKD="files/lib/wine/vkd3d-proton"
[ -d "$SRC/$VKD/x86_64-windows" ] || die "$SRC has no $VKD folder; unsupported Proton layout."
echo "Base Proton: $SRC"

# 3. Verify the DLLs shipped in this repo.
(cd "$HERE/dist" && sha256sum -c --quiet SHA256SUMS) || die "DLL checksum mismatch in dist/."

# 4. Steam must be closed (it rewrites its config and caches the tool list).
if pgrep -x steam >/dev/null 2>&1 || pgrep -f 'steamwebhelper' >/dev/null 2>&1; then
  die "Please quit Steam completely first (Steam menu > Exit), then run this again."
fi

# 5. Copy and patch.
DEST="$CT/$TOOL_NAME"
if [ -e "$DEST" ]; then
  echo "Replacing existing $DEST"
  chmod -R u+w "$DEST"; rm -rf "$DEST"
fi
echo "Copying base Proton (this may take a minute)..."
cp -a --reflink=auto "$SRC" "$DEST"
chmod -R u+w "$DEST/$VKD" "$DEST/compatibilitytool.vdf" "$DEST/version"
cp "$HERE/dist/x64/d3d12.dll" "$HERE/dist/x64/d3d12core.dll" "$DEST/$VKD/x86_64-windows/"
cp "$HERE/dist/x86/d3d12.dll" "$HERE/dist/x86/d3d12core.dll" "$DEST/$VKD/i386-windows/"
echo " v3.0.1-nvdgc vkd3d-proton (3.0.1 + revert 76c11d2e, NV_dgc restored)" > "$DEST/$VKD/version"

# Rename the tool so Steam lists it separately.
OLD_INTERNAL="$(grep -oE '^\s*"[^"]+"\s*// Internal name' "$DEST/compatibilitytool.vdf" | grep -oE '"[^"]+"' | tr -d '"')"
sed -i "s|\"$OLD_INTERNAL\" // Internal name|\"$TOOL_NAME\" // Internal name|; s|\"display_name\" \"[^\"]*\"|\"display_name\" \"$DISPLAY_NAME\"|" "$DEST/compatibilitytool.vdf"
# Bump the version string so Proton refreshes the DLLs in existing game prefixes.
read -r STAMP _ < "$SRC/version"
echo "$((STAMP + 1)) $TOOL_NAME" > "$DEST/version"

echo
echo "Installed: \"$DISPLAY_NAME\""
echo "Next:"
echo "  1. Start Steam."
echo "  2. Game > Properties > Compatibility > force \"$DISPLAY_NAME\"."
echo "  3. Launch options (recommended for GTX 10-series laptops):"
echo "       MANGOHUD_CONFIG=fps_limit=40 mangohud VKD3D_CONFIG=nodxr %command%"
echo "To uninstall: delete $DEST"
