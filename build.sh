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
swiftc App/SignedParts.swift Tests/SignedPartsChecks.swift -o "$stage/signed-parts-checks"
"$stage/signed-parts-checks"
swiftc -O App/SnowField.swift Tests/SnowFieldChecks.swift -o "$stage/snow-field-checks"
"$stage/snow-field-checks"
xcodegen generate
xcodebuild -project TezSign.xcodeproj -scheme TezSign -configuration Release -destination 'generic/platform=iOS' -derivedDataPath "$stage/Build" CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build
mkdir "$stage/Payload"
app="$stage/Payload/TezSign.app"
ditto "$stage/Build/Build/Products/Release-iphoneos/TezSign.app" "$app"
plutil -lint "$app/Info.plist"
lipo "$app/TezSign" -verify_arch arm64
# UpdatePolicy.swift shu ID’ni kutadi.
test "$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")" = "uz.tezstore.tezsign"
plutil -extract CFBundleIcons.CFBundleAlternateIcons.AppIconWinter xml1 -o /dev/null "$app/Info.plist" \
    || echo "::warning::Yangi yil ikonkasi Info.plist ichida topilmadi"
# Sign a copy of the app with the bundled Zsign code: the profile must stay inside.
crypto="$(brew --prefix openssl@3)"
if [ ! -d "$crypto/include/openssl" ]; then brew install openssl@3; fi
code=Zsign/src
clang++ -std=c++17 -O1 -w -I"$code" -I"$code/common" -I"$crypto/include" Tests/SigningChecks.cpp \
    "$code"/{archo,bundle,macho,openssl,signing}.cpp "$code"/common/{base64,fs,json,log,sha,timer,util}.cpp \
    -L"$crypto/lib" -lcrypto -o "$stage/signing-checks"
ditto "$app" "$stage/Check/TezSign.app"
"$stage/signing-checks" "$stage/Check/TezSign.app"
out="$PWD/TezSign-unsigned.ipa"
(cd "$stage" && /usr/bin/zip -qry TezSign.ipa Payload && unzip -tq TezSign.ipa)
cp "$stage/TezSign.ipa" "$out"
