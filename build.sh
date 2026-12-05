#!/usr/bin/env bash
# Reproduces dist/ from source: vkd3d-proton v3.0.1 + revert of 76c11d2e.
# Builds inside a throwaway Fedora container with Podman (or Docker), so nothing
# is installed on the host. Output goes to ./build-out/.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK="$HERE/build-work"
OUT="$HERE/build-out"
TAG="v3.0.1"
TAG_COMMIT="3b10bd7a7ec6a7347e616cf8bea59333afec2255"
REVERT="76c11d2e2b90b0a46dc894508e67e2aaacc2c04d"
ENGINE="$(command -v podman || command -v docker || true)"
[ -n "$ENGINE" ] || { echo "Podman or Docker is required." >&2; exit 1; }

rm -rf "$WORK" "$OUT"; mkdir -p "$WORK" "$OUT"
git clone --branch "$TAG" https://github.com/HansKristian-Work/vkd3d-proton.git "$WORK/src"
cd "$WORK/src"
[ "$(git rev-parse HEAD)" = "$TAG_COMMIT" ] || { echo "Tag $TAG does not point to $TAG_COMMIT" >&2; exit 1; }
git submodule update --init --recursive
git fetch --unshallow 2>/dev/null || true
git -c user.name=build -c user.email=build@localhost revert --no-commit "$REVERT"
git diff --cached --binary | cmp - "$HERE/patches/restore-nv-dgc.patch" \
  && echo "Patch matches patches/restore-nv-dgc.patch" \
  || echo "WARNING: generated patch differs from patches/restore-nv-dgc.patch"

"$ENGINE" run --rm -v "$WORK/src:/src:Z" -v "$OUT:/out:Z" registry.fedoraproject.org/fedora:latest bash -c '
set -e
dnf -y -q install mingw64-gcc mingw64-gcc-c++ mingw32-gcc mingw32-gcc-c++ \
  mingw64-winpthreads-static mingw32-winpthreads-static meson ninja-build glslang git python3 wine-devel
git config --global --add safe.directory "*"
cd /src && ./package-release.sh 3.0.1-nvdgc /out --no-package
'
echo "Built DLLs:"
find "$OUT" -name "d3d12*.dll"
echo "Note: binaries are not bit-for-bit reproducible across compiler versions; compare behavior, not hashes."
