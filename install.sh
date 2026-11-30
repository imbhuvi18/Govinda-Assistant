#!/data/data/com.termux/files/usr/bin/bash
# Govinda Assistant Android bridge installer for Termux.
# Downloads the latest GitHub release asset and runs its bundled setup script.
set -Eeuo pipefail

REPO="imbhuvi18/Govinda-Assistant"
ASSET="govinda-chrome-android-har-unlimited.zip"
INSTALL_ROOT="${HOME}/Govinda-Releases"
TMP_DIR=""

say() { printf '\n[Govinda installer] %s\n' "$*"; }
die() { printf '\n[Govinda installer] ERROR: %s\n' "$*" >&2; exit 1; }
cleanup() { [ -z "$TMP_DIR" ] || rm -rf "$TMP_DIR"; }
trap cleanup EXIT

[ -n "${PREFIX:-}" ] && [ -x "${PREFIX}/bin/pkg" ] || die "Run this script inside Termux on Android."

say "Installing download and extraction tools..."
pkg update -y
pkg install -y curl jq unzip nodejs android-tools termux-api

say "Requesting the latest GitHub release..."
RELEASE_JSON="$(curl -fsSL "https://api.github.com/repos/${REPO}/releases/latest")" \
  || die "Could not retrieve the GitHub release. Check your internet connection."
TAG="$(printf '%s' "$RELEASE_JSON" | jq -r '.tag_name // empty')"
DOWNLOAD_URL="$(printf '%s' "$RELEASE_JSON" | jq -r --arg asset "$ASSET" '.assets[]? | select(.name == $asset) | .browser_download_url' | head -n 1)"
[ -n "$TAG" ] || die "GitHub did not return a latest release tag."
[ -n "$DOWNLOAD_URL" ] || die "Release ${TAG} does not contain ${ASSET}."

DEST="${INSTALL_ROOT}/${TAG}"
mkdir -p "$DEST"
TMP_DIR="$(mktemp -d)"
ZIP_PATH="${TMP_DIR}/${ASSET}"

say "Downloading ${ASSET} (${TAG})..."
curl -fL --retry 3 --retry-delay 2 "$DOWNLOAD_URL" -o "$ZIP_PATH" \
  || die "Download failed."
unzip -tq "$ZIP_PATH" >/dev/null || die "The downloaded ZIP failed its integrity check."

say "Extracting without deleting previous release folders..."
unzip -oq "$ZIP_PATH" -d "$DEST"
SETUP_SCRIPT="$(find "$DEST" -type f -name setup-termux.sh -print -quit)"
[ -n "$SETUP_SCRIPT" ] || die "Could not find setup-termux.sh inside the release ZIP."
BRIDGE_DIR="$(dirname "$SETUP_SCRIPT")"
[ -f "${BRIDGE_DIR}/start.sh" ] && [ -f "${BRIDGE_DIR}/server.js" ] \
  || die "The release is missing start.sh or server.js."

say "Granting shared-storage access (Android will ask for permission if needed)..."
termux-setup-storage || true

say "Running the bridge's own dependency setup..."
bash "$SETUP_SCRIPT"

cat <<MSG

============================================================
Govinda installation completed.
Release: ${TAG}
Bridge folder: ${BRIDGE_DIR}

NEXT STEPS (each phone, once per setup):
1. Open Android Settings > Developer options > Wireless debugging.
2. Turn Wireless debugging ON and tap 'Pair device with pairing code'.
3. In another Termux session/window, run:
     adb pair 127.0.0.1:PAIRING_PORT
   Enter the pairing code shown by Android.
4. Return to the main Wireless debugging screen and note its IP address & Port.
   Then run:
     adb connect 127.0.0.1:PORT
5. Open Chrome on the phone, then start Govinda:
     cd "${BRIDGE_DIR}" && bash start.sh

Keep Termux running while using the bridge. The first ADB pairing is interactive;
the installer cannot complete it automatically. HAR files may contain login
cookies, tokens, and personal data; keep them private.
============================================================
MSG
