#!/bin/zsh
# Builds a universal build/CmdLingo.app and build/CmdLingo-<version>.zip. Needs only the Xcode Command Line Tools.
set -euo pipefail
cd "${0:A:h}/.."
APP=build/CmdLingo.app
rm -rf build && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
[[ -f Resources/AppIcon.icns ]] || swift Scripts/make-icon.swift
for arch in arm64 x86_64; do
  swiftc -swift-version 6 -Osize ${=SWIFT_FLAGS:-} -target $arch-apple-macos14 -o build/CmdLingo-$arch Sources/*.swift
done
lipo -create build/CmdLingo-* -output "$APP/Contents/MacOS/CmdLingo" && rm build/CmdLingo-*
strip -x "$APP/Contents/MacOS/CmdLingo"
cp Resources/Info.plist "$APP/Contents/"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
# Sign with the stable CmdLingo identity when present, so macOS keeps permissions across
# updates and the in-app updater accepts the build. Falls back to ad-hoc signing.
SIGNING=~/.cmdlingo-signing
KEYCHAIN=$SIGNING/signing.keychain-db
SIGN=(--sign -)
if [[ -f $KEYCHAIN ]]; then
  security unlock-keychain -p "$(<$SIGNING/keychain-password)" $KEYCHAIN
  trap 'security lock-keychain $KEYCHAIN' EXIT # never leave the signing key unlocked
  SIGN=(--sign "CmdLingo Code Signing" --keychain $KEYCHAIN)
fi
codesign --force $SIGN --options runtime "$APP"
codesign --verify --strict "$APP"
VERSION=$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)
(cd build && ditto -c -k --keepParent CmdLingo.app "CmdLingo-$VERSION.zip")
echo "Built $APP ($(du -sh "$APP" | cut -f1)) and build/CmdLingo-$VERSION.zip"
