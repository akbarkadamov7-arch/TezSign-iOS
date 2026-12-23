#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [ "$(xcrun --sdk iphoneos --show-sdk-version | cut -d. -f1)" -lt 26 ]; then
    selected="$(python3 - <<'PY'
from pathlib import Path
import re
apps = [p for p in Path("/Applications").glob("Xcode_26*.app") if "beta" not in p.name.lower()]
print(max(apps, key=lambda p: tuple(map(int,re.findall(r'\d+',p.name)))) / "Contents/Developer")
PY
)"
    export DEVELOPER_DIR="$selected"
fi
xcodebuild -version
test "$(xcrun --sdk iphoneos --show-sdk-version | cut -d. -f1)" -ge 26
stage="$(mktemp -d)"
swiftc App/UpdatePolicy.swift Tests/UpdateChecks.swift -o "$stage/update-checks"
"$stage/update-checks"
swiftc App/Season.swift Tests/SeasonChecks.swift -o "$stage/season-checks"
"$stage/season-checks"
xcodegen generate
xcodebuild -project TezSign.xcodeproj -scheme TezSign -configuration Release -destination 'generic/platform=iOS' -derivedDataPath "$stage/Build" CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build
mkdir "$stage/Payload"
app="$stage/Payload/TezSign.app"
ditto "$stage/Build/Build/Products/Release-iphoneos/TezSign.app" "$app"
plutil -lint "$app/Info.plist"
lipo "$app/TezSign" -verify_arch arm64
out="$PWD/TezSign-unsigned.ipa"
(cd "$stage" && /usr/bin/zip -qry TezSign.ipa Payload && unzip -tq TezSign.ipa)
cp "$stage/TezSign.ipa" "$out"
