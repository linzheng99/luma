#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
./Scripts/package.sh --verify-ui
root=$(mktemp -d "${TMPDIR:-/tmp}/Luma.XXXXXXXX")
echo "UI test files and screenshots in $root"
mkdir -p "$root"/{Preview,Kamakura,Transparent,Empty,Broken}
cp Resources/Ermine.png "$root/Transparent/Ermine.png"
printf 'not an image' > "$root/Broken/Unreadable.png"
swift Scripts/Fixtures.swift "$root/Kamakura"
build="${LUMA_VERIFY_BUILD:-$PWD/.build}"
LUMA_TEST_ROOT="$root" "$build/Verification/Luma QA.app/Contents/MacOS/Luma" 2>&1 | tee "$root/test.log"
