#!/bin/bash
# codesign_app.sh — sign a built MeiMacPlus.app inside-out with ONE identity.
#
# Usage:
#   scripts/codesign_app.sh <path/to/MeiMacPlus.app> "<identity name>" [entitlements]
#
# Shared by CI (.github/workflows/release.yml) and
# scripts/sign_and_notarize.sh, so both sign exactly the same way.
#
# `codesign --deep` is deliberately NOT used. Measured on this bundle, it
# signs the dylibs and frameworks but leaves the privileged helper under
# Contents/Library/LaunchDaemons/ ad-hoc (notarization rejects that), and it
# keeps Xcode's debug-time get-task-allow on nested code.
#
# Order: every Mach-O file → the framework bundles → the app. Only the app
# gets entitlements; nested code ends up with none, as notarization wants.

set -eo pipefail

APP="$1"
IDENTITY="$2"
ENTITLEMENTS="${3:-$(cd "$(dirname "$0")/.." && pwd)/MeiMacPlus/MeiMacPlus.entitlements}"

[ -d "$APP" ] || { echo "usage: $0 <MeiMacPlus.app> <identity> [entitlements]" >&2; exit 2; }
[ -n "$IDENTITY" ] || { echo "ERROR: empty signing identity" >&2; exit 2; }
[ -f "$ENTITLEMENTS" ] || { echo "ERROR: entitlements file not found: $ENTITLEMENTS" >&2; exit 2; }

# Every Mach-O file in the bundle (the vendored hs.* dylibs, LuaSkin's
# binary, MeiHSRuntime.dylib, the hs IPC CLI, the helper, the app binary).
# Executables get the hardened runtime; libraries do not need it.
# NUL-separated so paths with spaces survive; always exits 0.
macho_files() {
  find "$APP" -type f -print0 | while IFS= read -r -d '' bin; do
    /usr/bin/file -b "$bin" | grep -q "Mach-O" && printf '%s\0' "$bin"
  done
  true
}

echo "==> signing $APP with: $IDENTITY"
while IFS= read -r -d '' bin; do
  case "$(/usr/bin/file -b "$bin")" in
    *Mach-O*executable*) runtime=(--options runtime) ;;
    *) runtime=() ;;
  esac
  codesign --force --timestamp "${runtime[@]}" --sign "$IDENTITY" "$bin"
done < <(macho_files)

find "$APP/Contents/Frameworks" -type d -name "*.framework" -depth 2>/dev/null | while read -r framework; do
  codesign --force --timestamp --sign "$IDENTITY" "$framework"
done

# The app: hardened runtime + its entitlements, which keep the TCC identity
# stable and the vendored dylibs loadable under library validation.
codesign --force --options runtime --timestamp \
  --entitlements "$ENTITLEMENTS" --sign "$IDENTITY" "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"

# Hard gate: every Mach-O file must carry the same real signature. One line
# is expected; any "Signature=adhoc" means the signing above missed a file.
summary=$(macho_files | while IFS= read -r -d '' bin; do
  codesign -dvv "$bin" 2>&1 \
    | grep -E "^Authority|^TeamIdentifier|^Signature=adhoc" | tr '\n' ' ' || true
  echo
done | sort | uniq -c)
echo "==> signer of every Mach-O file in the bundle:"
echo "$summary" | sed 's/^/    /'
if echo "$summary" | grep -q "Signature=adhoc"; then
  echo "ERROR: some Mach-O file is still ad-hoc signed — notarization would reject it" >&2
  exit 1
fi
echo "==> signed: $(echo "$summary" | awk '{n += $1} END {print n}') Mach-O files, none ad-hoc"
