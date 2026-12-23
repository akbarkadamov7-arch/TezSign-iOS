#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
stage="$(mktemp -d)"
swiftc App/UpdatePolicy.swift Tests/UpdateChecks.swift -o "$stage/update-checks"
"$stage/update-checks"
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
