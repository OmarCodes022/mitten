#!/bin/bash
# Tests the logic with a pretended Mac. It controls no app and needs no permission.
set -euo pipefail
cd "$(dirname "$0")"
out="$(mktemp -d)"
trap 'rm -rf "$out"' EXIT
swiftc -swift-version 5 -target "$(uname -m)-apple-macos14.0" core/*.swift tests/*.swift -o "$out/tests"
"$out/tests"
