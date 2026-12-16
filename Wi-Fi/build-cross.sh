#!/bin/bash
# GPL-3.0-only. A configured cross-toolchain must already be on PATH.
set -euo pipefail
cd "$(dirname "$0")"
: "${SDK:?Set SDK to the absolute path of the macOS 12.3 SDK}"
test -d "$SDK/System/Library/Frameworks/Kernel.framework/Headers"
make -C Ath10kMac clean
(
cd Ath10kMac
make -j3 SDK="$SDK" ARCH="-target x86_64-apple-macos12.0" MINOS="-mmacosx-version-min=12.0" CC=clang \
    CXX="clang++ -mllvm -disable-atexit-based-global-dtor-lowering" MAX_NSS=1 \
    LD="x86_64-apple-darwin13.4.0-ld" \
    LDFLAGS='-arch x86_64 -syslibroot $(SDK) -platform_version macos 12.0 12.3 -static -kext MacKernelSDK/Library/x86_64/libkmod.a MacKernelSDK/Library/universal/libkmodc++.a' \
    "$PWD/build/out/Ath10kMac.kext/Contents/MacOS/Ath10kMac"
bin=build/out/Ath10kMac.kext/Contents/MacOS/Ath10kMac
llvm-nm -m "$bin" > build/symbols.txt
python3 scripts/check-kext-symbols.py --listing build/symbols.txt
if grep -E 'cxa_atexit| _atexit$' build/symbols.txt; then exit 1; fi
llvm-objdump --macho --section-headers "$bin" | grep __mod_term_func
)
a="QCA9377 Wi-Fi.app/Contents"
mkdir -p "$a/MacOS" "$a/Resources"
cp -R en.lproj "$a/Resources/"
cp Info.plist "$a/"
flags=(-target x86_64-apple-macos12.0 -isysroot "$SDK" -std=c++17 -O2 -fobjc-arc -fblocks -Wall -Wextra -Werror -Wno-deprecated-declarations)
clang++ "${flags[@]}" -c Driver/AthDriver.mm -o Ath10kMac/build/driver.o
clang++ "${flags[@]}" -c Monterey.mm -o Ath10kMac/build/main.o
ld64.lld -arch x86_64 -platform_version macos 12.0 12.3 -syslibroot "$SDK" -o "$a/MacOS/QCA9377WiFi" \
    Ath10kMac/build/main.o Ath10kMac/build/driver.o -framework Cocoa -framework IOKit -framework Security \
    -framework CoreFoundation -framework Foundation -framework AppKit -lSystem -lc++ -lobjc
rcodesign sign "QCA9377 Wi-Fi.app"
python3 Tests/check-app.py
