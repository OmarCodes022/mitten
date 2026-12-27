#!/bin/bash
# Builds build/mitten.zip for a release: one program for Apple chips and for Intel.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
for chip in arm64 x86_64; do
    swiftc -O -wmo -swift-version 5 -target "$chip-apple-macos14.0" core/*.swift mac/*.swift -o "build/mitten-$chip"
done
lipo -create build/mitten-arm64 build/mitten-x86_64 -output build/mitten
rm build/mitten-arm64 build/mitten-x86_64
codesign --force --sign "${MITTEN_SIGN:--}" --identifier mitten build/mitten
rm -f build/mitten.zip
(cd build && cp ../LICENSE . && zip -q mitten.zip mitten LICENSE && rm LICENSE && shasum -a 256 mitten.zip)
