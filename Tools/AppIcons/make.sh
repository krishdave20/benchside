#!/bin/zsh
# Makes the other app icons from the app's own drawings. It runs on the Mac, with no simulator.
set -e
root=${0:A:h:h:h}
out=$(mktemp -d)
sdk=$(xcrun -sdk macosx --show-sdk-path)
look=$root/Benchside/Features/Look
xcrun swiftc -sdk "$sdk" -swift-version 6 -target arm64-apple-ios17.0-macabi \
  -Fsystem "$sdk/System/iOSSupport/System/Library/Frameworks" -L "$sdk/System/iOSSupport/usr/lib/swift" \
  -parse-as-library -module-name AppIcons -o "$out/icons" "$root/Tools/AppIcons/Icons.swift" \
  "$look"/{Look,AccentChoice,LookChoices,LittleMovements,Stir}.swift "$look"/Labware*.swift
"$out/icons" "$root/Benchside/Resources/Assets.xcassets"
rm -r "$out"
