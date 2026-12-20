#!/usr/bin/env bash
# scripts/release.sh - pack the flashable module zip (packaging only, nothing is compiled)
#
# Usage:
#   ./scripts/release.sh                      # dist/<id>-<version>.zip
#   ./scripts/release.sh name.zip             # dist/name.zip
#   VERSION=v2.0.1 ./scripts/release.sh       # version from a tag, versionCode derived
#   PATCHER=/path/to/patcher ./scripts/release.sh
#
# The magellan patcher is closed source and shipped prebuilt:
#   prebuilt/arm64-v8a/patcher (aarch64-linux-android, API 35)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

MODULE_PROP="misc/module.prop"
if [[ ! -f "$MODULE_PROP" ]]; then
  echo "error: $MODULE_PROP not found" >&2
  exit 1
fi

get_prop() { grep -E "^$1=" "$MODULE_PROP" | cut -d= -f2- | tr -d '\r'; }
MOD_ID="$(get_prop id)"
MOD_VERSION="${VERSION:-$(get_prop version)}"
MOD_VERSIONCODE="${VERSION_CODE:-$(get_prop versionCode)}"

# VERSION overridden (git tag / CI) without VERSION_CODE: derive it
if [[ -n "${VERSION:-}" && -z "${VERSION_CODE:-}" ]]; then
  if [[ "$VERSION" =~ ^v?([0-9]+)\.([0-9]+)(\.([0-9]+))? ]]; then
    _maj="${BASH_REMATCH[1]}"
    _min="${BASH_REMATCH[2]}"
    _pat="${BASH_REMATCH[4]:-0}"
    MOD_VERSIONCODE="$(( _maj * 100 + _min * 10 + _pat ))"
  fi
fi

[[ -z "$MOD_ID" ]] && MOD_ID="shade144"
[[ -z "$MOD_VERSION" ]] && MOD_VERSION="v0.0.0"
[[ -z "$MOD_VERSIONCODE" ]] && MOD_VERSIONCODE="0"

if [[ -n "${1:-}" ]]; then
  if [[ "$1" = /* ]]; then OUT_PATH="$1"; else OUT_PATH="dist/$1"; fi
else
  OUT_PATH="dist/${MOD_ID}-${MOD_VERSION}.zip"
fi
mkdir -p "$(dirname "$OUT_PATH")"
[[ "$OUT_PATH" != /* ]] && OUT_PATH="$ROOT/$OUT_PATH"

PATCHER="${PATCHER:-prebuilt/arm64-v8a/patcher}"
if [[ ! -f "$PATCHER" ]]; then
  echo "error: patcher binary not found: $PATCHER" >&2
  exit 1
fi
if command -v file >/dev/null 2>&1; then
  desc="$(file -b "$PATCHER")"
  echo "patcher: $PATCHER (${desc%%,*})"
  if ! grep -q "ARM aarch64" <<< "$desc"; then
    echo "error: patcher is not an aarch64 binary" >&2
    exit 1
  fi
fi

for f in scripts/customize.sh scripts/post-fs-data.sh misc/system.prop; do
  if [[ ! -f "$f" ]]; then
    echo "error: $f not found" >&2
    exit 1
  fi
done

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

echo "module: $MOD_ID $MOD_VERSION ($MOD_VERSIONCODE)"
sed -e "s/^version=.*/version=${MOD_VERSION}/" \
    -e "s/^versionCode=.*/versionCode=${MOD_VERSIONCODE}/" \
    "$MODULE_PROP" > "$STAGE/module.prop"
cp misc/system.prop "$STAGE/system.prop"
cp scripts/customize.sh "$STAGE/customize.sh"
cp scripts/post-fs-data.sh "$STAGE/post-fs-data.sh"
chmod 644 "$STAGE/module.prop" "$STAGE/system.prop" "$STAGE/customize.sh"
chmod 755 "$STAGE/post-fs-data.sh"
mkdir -p "$STAGE/bin"
cp "$PATCHER" "$STAGE/bin/patcher"
chmod 755 "$STAGE/bin/patcher"

# Optional META-INF (not required on modern KernelSU/Magisk/APatch)
if [[ -d META-INF ]]; then
  cp -a META-INF "$STAGE/META-INF"
fi

echo "--- stage contents ---"
(cd "$STAGE" && find . -type f | sort)

# Pack zip (root is stage) - zip -> 7z -> python fallback
rm -f "$OUT_PATH"
if command -v zip >/dev/null 2>&1; then
  (cd "$STAGE" && zip -r -9 -q "$OUT_PATH" .)
elif command -v 7z >/dev/null 2>&1; then
  (cd "$STAGE" && 7z a -tzip -mx=9 "$OUT_PATH" . >/dev/null)
else
  STAGE="$STAGE" OUT_PATH="$OUT_PATH" python3 - <<'PY'
import os, pathlib, zipfile
stage = pathlib.Path(os.environ["STAGE"])
with zipfile.ZipFile(os.environ["OUT_PATH"], "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    for p in sorted(stage.rglob("*")):
        if p.is_file():
            info = zipfile.ZipInfo.from_file(p, p.relative_to(stage).as_posix())
            info.compress_type = zipfile.ZIP_DEFLATED
            z.writestr(info, p.read_bytes(), compresslevel=9)
PY
fi

echo ""
echo "release: $OUT_PATH"
ls -lh "$OUT_PATH"
echo "done - flash via KernelSU/Magisk/APatch"
