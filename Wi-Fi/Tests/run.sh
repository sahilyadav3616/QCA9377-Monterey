#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
d=$(mktemp -d)
trap 'rm -rf "$d"' EXIT
libs=""
if [ "$(uname -s)" != Darwin ]; then libs="-lcrypto"; fi
export ASAN_OPTIONS=detect_leaks=0
for t in security polling_policy scan_freshness; do
    "${CXX:-c++}" -std=c++17 -O1 -fsanitize=address,undefined "Tests/test_$t.cpp" $libs -o "$d/$t"
    "$d/$t"
    echo "$t passed"
done
