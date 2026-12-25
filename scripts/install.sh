#!/usr/bin/env bash
set -euo pipefail

# One-step macOS installer: builds Deskling.app, installs into /Applications, and launches it!
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "✨ Welcome to Deskling Installer for macOS"

if ! command -v swift >/dev/null 2>&1; then
  echo "⚙️  Apple Command Line Tools are needed once to compile Swift."
  echo "    Launching Apple's official installer prompt now..."
  xcode-select --install || true
  echo "    After installation finishes, run ./scripts/install.sh again!"
  exit 1
fi

chmod +x "${ROOT_DIR}/scripts/build-app.sh"
"${ROOT_DIR}/scripts/build-app.sh"

echo "📦 Installing Deskling.app into /Applications..."
rm -rf "/Applications/Deskling.app"
cp -R "${ROOT_DIR}/dist/Deskling.app" "/Applications/Deskling.app"

echo "🚀 Launching Deskling! Look for the ✨ icon in your top-right Mac Menu Bar."
open "/Applications/Deskling.app"
