#!/bin/bash
# Builds build/Waterbox.ipa (unsigned; Sideloadly signs it). Needs macOS with
# Xcode, Go and XcodeGen.
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="${VERSION:-1.0.0}"
BUILD="${BUILD:-1}"
rm -rf build Waterbox.xcodeproj
mkdir -p build/core

sdk="$(xcrun --sdk iphoneos --show-sdk-path)"
(cd core && CGO_ENABLED=1 GOOS=ios GOARCH=arm64 \
  CC="$(xcrun --sdk iphoneos --find clang) -arch arm64 -isysroot $sdk -miphoneos-version-min=15.0" \
  go build -trimpath -ldflags="-s -w" -buildmode=c-archive -o ../build/core/libwaterbox.a ./bridge)

xcodegen generate
xcodebuild -project Waterbox.xcodeproj -scheme Waterbox -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath build/derived \
  MARKETING_VERSION="$VERSION" CURRENT_PROJECT_VERSION="$BUILD" \
  CODE_SIGNING_ALLOWED=NO build

mkdir -p build/Payload
cp -R build/derived/Build/Products/Release-iphoneos/Waterbox.app build/Payload/
(cd build && zip -qry Waterbox.ipa Payload)
echo "Built build/Waterbox.ipa"
