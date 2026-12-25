#!/usr/bin/env bash
set -euo pipefail

# Build Deskling.app bundle for macOS 13+ (supports --universal for arm64 + x86_64 release builds)
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="${ROOT_DIR}/dist"
APP_BUNDLE="${DIST_DIR}/Deskling.app"
UNIVERSAL=false
SIGN_IDENTITY="-"

for arg in "$@"; do
  case "$arg" in
    --universal) UNIVERSAL=true ;;
    --sign=*) SIGN_IDENTITY="${arg#*=}" ;;
  esac
done

echo "==> Building Deskling (universal=${UNIVERSAL})..."
cd "${ROOT_DIR}"

if [[ "${UNIVERSAL}" == "true" ]]; then
  swift build -c release --arch arm64 --arch x86_64
  BIN_PATH="${ROOT_DIR}/.build/apple/Products/Release/Deskling"
else
  swift build -c release
  BIN_PATH="$(swift build -c release --show-bin-path)/Deskling"
fi

if [[ ! -f "${BIN_PATH}" ]]; then
  echo "Error: compiled binary not found at ${BIN_PATH}" >&2
  exit 1
fi

rm -rf "${APP_BUNDLE}"
mkdir -p "${APP_BUNDLE}/Contents/MacOS" "${APP_BUNDLE}/Contents/Resources"

cp "${BIN_PATH}" "${APP_BUNDLE}/Contents/MacOS/Deskling"
chmod +x "${APP_BUNDLE}/Contents/MacOS/Deskling"
cp "${ROOT_DIR}/Resources/Info.plist" "${APP_BUNDLE}/Contents/Info.plist"

if [[ -f "${ROOT_DIR}/Resources/AppIcon.icns" ]]; then
  cp "${ROOT_DIR}/Resources/AppIcon.icns" "${APP_BUNDLE}/Contents/Resources/AppIcon.icns"
fi

echo "==> Signing Deskling.app with identity '${SIGN_IDENTITY}'..."
if [[ "${SIGN_IDENTITY}" == "-" ]]; then
  codesign --force --deep --sign - "${APP_BUNDLE}"
else
  codesign --force --deep --options runtime \
    --entitlements "${ROOT_DIR}/Resources/Deskling.entitlements" \
    --sign "${SIGN_IDENTITY}" "${APP_BUNDLE}"
fi

echo "✅ Built installable app bundle: ${APP_BUNDLE}"
