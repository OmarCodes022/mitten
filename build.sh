#!/bin/bash
# Builds build/mitten. It needs only Apple's command line tools: xcode-select --install
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
swiftc -O -wmo -swift-version 5 -target "$(uname -m)-apple-macos14.0" core/*.swift mac/*.swift -o build/mitten
echo "Built $PWD/build/mitten"
