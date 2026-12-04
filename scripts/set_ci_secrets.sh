#!/bin/bash
# set_ci_secrets.sh — put the four signing secrets into GitHub in one go.
#
# Usage:
#   scripts/set_ci_secrets.sh <path/to/DeveloperID.p12> [owner/repo]
#
# Asks for the .p12's password, the Apple ID and an app-specific password
# (account.apple.com → Sign-In and Security → App-Specific Passwords), and
# sets the same four secrets MeiPic and MeiPDF use:
#   MACOS_CERTIFICATE_P12_BASE64, MACOS_CERTIFICATE_PASSWORD, APPLE_ID,
#   APPLE_APP_PASSWORD
# Nothing secret is printed, written to disk or passed on a command line:
# every value travels through a pipe into `gh secret set`.

set -euo pipefail

P12="${1:-}"
REPO="${2:-}"

[ -n "$P12" ] && [ -f "$P12" ] || { echo "usage: $0 <path/to/DeveloperID.p12> [owner/repo]" >&2; exit 2; }
gh auth status >/dev/null 2>&1 || { echo "Run 'gh auth login' first." >&2; exit 1; }
GH=(gh secret set)
if [ -n "$REPO" ]; then GH+=(-R "$REPO"); fi

# ask VAR "prompt:" — reads a hidden value into VAR
ask() {
  printf '%s ' "$2"
  IFS= read -rs "$1"
  printf '\n'
}

echo "==> the certificate"
ask P12PASSWORD ".p12 export password:"
# Only a Developer ID Application certificate can sign a DMG for notarization;
# check before anything is uploaded.
SUBJECT=""
SUBJECT="$(P12PASSWORD="$P12PASSWORD" /usr/bin/openssl pkcs12 -in "$P12" -nokeys -passin env:P12PASSWORD 2>/dev/null \
  | /usr/bin/openssl x509 -noout -subject 2>/dev/null)" || SUBJECT=""
case "$SUBJECT" in
  *"Developer ID Application"*)
    echo "    ${SUBJECT#subject=}" ;;
  "")
    echo "ERROR: could not open $P12 with that password. Nothing was uploaded." >&2
    exit 1 ;;
  *)
    echo "ERROR: not a Developer ID Application certificate, so CI cannot sign a DMG with it:" >&2
    echo "       ${SUBJECT#subject=}" >&2
    echo "       Export the 'Developer ID Application' certificate from Keychain Access instead." >&2
    echo "       Nothing was uploaded." >&2
    exit 1 ;;
esac
/usr/bin/base64 -i "$P12" | "${GH[@]}" MACOS_CERTIFICATE_P12_BASE64
printf '%s' "$P12PASSWORD" | "${GH[@]}" MACOS_CERTIFICATE_PASSWORD
unset P12PASSWORD

echo "==> notarization: the Apple ID of the developer account"
ask APPLE_ID "Apple ID:"
printf '%s' "$APPLE_ID" | "${GH[@]}" APPLE_ID
unset APPLE_ID

echo "==> its app-specific password (account.apple.com → Sign-In and Security → App-Specific Passwords)"
ask APPLE_APP_PASSWORD "App-specific password:"
printf '%s' "$APPLE_APP_PASSWORD" | "${GH[@]}" APPLE_APP_PASSWORD
unset APPLE_APP_PASSWORD

echo "==> secrets on GitHub:"
if [ -n "$REPO" ]; then gh secret list -R "$REPO"; else gh secret list; fi
echo "Done. Pre-flight with: gh workflow run release.yml --ref main"
