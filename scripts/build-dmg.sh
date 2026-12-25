#!/usr/bin/env bash
set -euo pipefail

# Packages Deskling.app into a clean, distributable Deskling-1.0.0.dmg drag-to-Applications installer.
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="${DESKLING_VERSION:-1.0.0}"
DIST_DIR="${ROOT_DIR}/dist"
APP_BUNDLE="${DIST_DIR}/Deskling.app"
DMG_STAGING="${DIST_DIR}/dmg-staging"
DMG_PATH="${DIST_DIR}/Deskling-${VERSION}.dmg"

if [[ ! -d "${APP_BUNDLE}" ]]; then
  "${ROOT_DIR}/scripts/build-app.sh" "$@"
fi

echo "==> Packaging ${DMG_PATH}..."
rm -rf "${DMG_STAGING}" "${DMG_PATH}"
mkdir -p "${DMG_STAGING}"

cp -R "${APP_BUNDLE}" "${DMG_STAGING}/Deskling.app"
ln -s /Applications "${DMG_STAGING}/Applications"

hdiutil create \
  -volname "Deskling ${VERSION}" \
  -srcfolder "${DMG_STAGING}" \
  -ov \
  -format UDZO \
  "${DMG_PATH}"

rm -rf "${DMG_STAGING}"
echo "✅ Ready-to-install macOS DMG created at: ${DMG_PATH}"
