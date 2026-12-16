#!/bin/bash
# GPL-3.0-only. Build into local folders only. Run from a path without spaces.
set -euo pipefail
cd "$(dirname "$0")"
case "$PWD" in *' '*) echo "Use a source path without spaces for GNU Make."; exit 1;; esac
command -v python3 >/dev/null
xcrun --sdk macosx --show-sdk-path
make -C Ath10kMac clean
make -C Ath10kMac MAX_NSS=1 kext
k=Ath10kMac/build/out/Ath10kMac.kext/Contents/MacOS/Ath10kMac
xcrun nm -ju "$k" > Ath10kMac/build/imports.txt
if grep -Eq 'cxa_atexit|^_atexit$|stack_chk|chkstk' Ath10kMac/build/imports.txt; then
  echo 'Unexpected user runtime in the kext. Do not load this build.'
  exit 1
fi
xcrun otool -l "$k" | grep '__mod_term_func'
app='QCA9377 Wi-Fi.app'
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/"
cp -R en.lproj "$app/Contents/Resources/"
xcrun --sdk macosx clang++ -arch x86_64 -mmacosx-version-min=12.0 -std=c++17 -O2 -fobjc-arc -fblocks \
    -Wall -Wextra -Werror=unguarded-availability -Wno-deprecated-declarations \
    Monterey.mm Driver/AthDriver.mm -framework Cocoa -framework IOKit -framework Security \
    -o "$app/Contents/MacOS/QCA9377WiFi"
codesign --force --sign - "$app"
codesign --verify --strict --verbose=2 "$app"
echo "Built Ath10kMac/build/out/Ath10kMac.kext and $app"
