#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
APP="$ROOT/build/RexOpener.app"
INSTALL_DIR="${REX_OPENER_INSTALL_DIR:-$HOME/Applications}"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$ROOT/Info.plist" "$APP/Contents/Info.plist"
swiftc -O "$ROOT/main.swift" -o "$APP/Contents/MacOS/RexOpener"
codesign --force --sign - "$APP"

mkdir -p "$INSTALL_DIR"
rm -rf "$INSTALL_DIR/RexOpener.app"
cp -R "$APP" "$INSTALL_DIR/RexOpener.app"
echo "Built and installed $INSTALL_DIR/RexOpener.app"
