#!/bin/bash
# language: bash, file: build.sh, target: macOS with Xcode CLT (no Theos needed)
# Builds ffesp.dylib straight with clang. Run: chmod +x build.sh && ./build.sh
set -euo pipefail
cd "$(dirname "$0")"

SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
clang++ -arch arm64 \
  -isysroot "$SDK" \
  -miphoneos-version-min=12.0 \
  -fobjc-arc -std=c++17 -O2 \
  -Wno-unused-function \
  -dynamiclib \
  -Wl,-install_name,@executable_path/ffesp.dylib \
  -framework UIKit -framework QuartzCore -framework CoreGraphics \
  -o ffesp.dylib ffesp.mm

strip -S ffesp.dylib 2>/dev/null || true
echo "[ok] $(pwd)/ffesp.dylib  ($(wc -c < ffesp.dylib) bytes)"
