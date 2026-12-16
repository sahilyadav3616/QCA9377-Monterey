#!/bin/sh
set -eu
cd "$(dirname "$0")/../Ath10kMac"
m=$(mktemp -d)
trap 'rm -rf "$m"' EXIT
mkdir -p "$m/IOKit"
cp tests/mock_iolib.h "$m/IOKit/IOLib.h"
printf '#pragma once\n#include <cstdint>\nusing UInt8=uint8_t;using UInt16=uint16_t;using UInt32=uint32_t;using UInt64=uint64_t;\n' > "$m/IOKit/IOTypes.h"
python3 tests/extract-production.py "$m/driver_methods.inc"
export ASAN_OPTIONS=detect_leaks=0
for nss in 1 2; do
  for test in capability_limits reconnect_090; do
    "${CXX:-c++}" -std=c++17 -O0 -pthread -fsanitize=address,undefined -DATH10K_MAX_NSS="$nss" -I"$m" -Isrc/kext tests/test_$test.cpp -o "$m/$test"
    "$m/$test"
    echo "Passed $test NSS=$nss"
  done
done
