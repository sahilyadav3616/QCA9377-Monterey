# Build and verify

## Check the download

From the repository root on macOS, run the following commands.

```sh
(cd distribution && shasum -a 256 -c SHA256SUMS.txt)
python3 tools/verify.py
```

The verifier reads the ZIP without running the packaged code. It checks the outer digest, component manifests, Intel executables, OpenCore paths, Darwin version bounds and matching source files. These checks cannot establish that a kext will boot on your machine.

## Build Wi-Fi

Use a path without spaces, Python 3 and Xcode with the macOS 12.3 SDK. The release was cross-compiled on Linux. The native Mac build is an alternative that still needs confirmation on macOS.

```sh
cd Wi-Fi
bash prepare.sh
bash build-mac.sh
```

The preparation script checks out the pinned Ath10kMac 0.0.98 source and applies the [Monterey diff](Wi-Fi/Patches/monterey.patch). The connection engine from Ath10k Connectivity 2.0.0 is in [Driver](Wi-Fi/Driver). The script stops if the upstream folder already exists. For an offline build, extract `Wi-Fi/Source.zip` from the distribution, change into its `src` folder and skip preparation. This source already includes the patch.

The build outputs are `Ath10kMac/build/out/Ath10kMac.kext` and `QCA9377 Wi-Fi.app`. The source template kext lacks a compiled executable. [Toolchain versions and cross-build instructions](Wi-Fi/BUILD.txt) describe the original build. Keep the output outside the internal EFI while testing.

Run the following host tests from the prepared Wi-Fi directory. Linux requires OpenSSL development headers and a C++ compiler with ASan and UBSan.

```sh
sh Tests/run.sh
sh Tests/link.sh
(cd Ath10kMac && python3 -m unittest discover -s tests -p 'test_*.py' && sh tests/run-board-tests.sh)
```

## Build the Bluetooth reader

From the repository root on macOS, use the following commands.

```sh
cd Bluetooth
xcrun clang -arch x86_64 -mmacosx-version-min=12.0 -std=c11 -O2 -Wno-deprecated-declarations Source/ReadQCA.c -framework IOKit -framework CoreFoundation -o ReadQCA
codesign --sign - --force ReadQCA
sh Check-Bluetooth.command
```

The reader limits controller queries to USB 0CF3:E500 revision 0001. It does not upload firmware or take exclusive control of the device. The distribution includes unmodified BlueToolFixup and a separate source archive from Acidanthera. See [Bluetooth instructions](Bluetooth/START-HERE.txt) for release hashes.
