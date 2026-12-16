#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-only
set -euo pipefail
cd "$(dirname "$0")"
rev=3d1afc98e60e8605a5d074bfafc8cf61aaeaf41c
if [ -e Ath10kMac ]; then
  echo 'Ath10kMac already exists. Use a fresh clone or keep your existing checkout.' >&2
  exit 1
fi
tmp=$(mktemp -d ./.upstream.XXXXXX)
trap 'rm -rf "$tmp"' EXIT
git clone --no-checkout https://github.com/jonasw8/Ath10kMac.git "$tmp"
git -C "$tmp" checkout --detach "$rev"
test "$(git -C "$tmp" rev-parse HEAD)" = "$rev"
git -C "$tmp" apply --check "$PWD/Patches/monterey.patch"
git -C "$tmp" apply "$PWD/Patches/monterey.patch"
test -f "$tmp/MacKernelSDK/Library/x86_64/libkmod.a"
mv "$tmp" Ath10kMac
trap - EXIT
