#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
stage="$(mktemp -d)"
xcodegen generate
xcodebuild -project TezSign.xcodeproj -scheme TezSign -configuration Release -destination 'generic/platform=iOS' -derivedDataPath "$stage/Build" CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build
mkdir "$stage/Payload"
app="$stage/Payload/TezSign.app"
ditto "$stage/Build/Build/Products/Release-iphoneos/TezSign.app" "$app"
plutil -lint "$app/Info.plist"
lipo -verify_arch arm64 "$app/TezSign"
out="$PWD/TezSign-unsigned.ipa"
(cd "$stage" && /usr/bin/zip -qry TezSign.ipa Payload && unzip -tq TezSign.ipa)
cp "$stage/TezSign.ipa" "$out"
