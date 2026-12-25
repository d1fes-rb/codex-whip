#!/usr/bin/env bash
set -euo pipefail

if [ "$(uname -s)" != "Darwin" ]; then
  echo "CxWhip only supports macOS 12+." >&2
  exit 1
fi

REPO="d1fes-rb/codex-whip"
RELEASE_URL="https://github.com/${REPO}/releases/latest/download/CxWhip-macOS.zip"
SOURCE_URL="https://github.com/${REPO}/archive/refs/heads/main.tar.gz"
INSTALL_APP="$HOME/Applications/CxWhip.app"
BIN_DIR="$HOME/.local/bin"
BIN_LINK="$BIN_DIR/cxwhip"

TMP_DIR="$(mktemp -d)"
cleanup() { rm -rf "$TMP_DIR"; }
trap cleanup EXIT

mkdir -p "$HOME/Applications" "$BIN_DIR"

echo "Installing CxWhip..."

INSTALLED=0
if curl -fsSL "$RELEASE_URL" -o "$TMP_DIR/CxWhip-macOS.zip" 2>/dev/null; then
  if ditto -x -k "$TMP_DIR/CxWhip-macOS.zip" "$TMP_DIR/release" 2>/dev/null && [ -d "$TMP_DIR/release/CxWhip.app" ]; then
    xattr -cr "$TMP_DIR/release/CxWhip.app" 2>/dev/null || true
    rm -rf "$INSTALL_APP"
    cp -R "$TMP_DIR/release/CxWhip.app" "$INSTALL_APP"
    INSTALLED=1
  fi
fi

if [ "$INSTALLED" -eq 0 ]; then
  if ! command -v swiftc >/dev/null 2>&1; then
    echo "Pre-built release not found and swiftc is missing. Install Xcode Command Line Tools with: xcode-select --install" >&2
    exit 1
  fi
  echo "No pre-built release zip found yet — building from source..."
  curl -fsSL "$SOURCE_URL" -o "$TMP_DIR/source.tar.gz"
  tar -xzf "$TMP_DIR/source.tar.gz" -C "$TMP_DIR"
  SRC_DIR="$(find "$TMP_DIR" -maxdepth 1 -type d -name 'codex-whip-*' | head -n 1)"
  if [ -z "$SRC_DIR" ]; then
    echo "Failed to unpack source archive." >&2
    exit 1
  fi
  make -C "$SRC_DIR" build
  rm -rf "$INSTALL_APP"
  cp -R "$SRC_DIR/CxWhip.app" "$INSTALL_APP"
fi

ln -sf "$INSTALL_APP/Contents/MacOS/CxWhip" "$BIN_LINK"

pkill -x CxWhip 2>/dev/null || true
open -g "$INSTALL_APP"

echo "Installed CxWhip to $INSTALL_APP"
echo "CLI linked at $BIN_LINK"
case ":${PATH}:" in
  *":${BIN_DIR}:"*) ;;
  *) echo "Tip: add ~/.local/bin to your PATH to use 'cxwhip' anywhere." ;;
esac
