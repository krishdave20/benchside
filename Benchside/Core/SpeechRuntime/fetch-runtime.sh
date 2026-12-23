#!/bin/sh
# Puts onnxruntime.xcframework next to this script, from Microsoft's own NuGet package.
# Run it once per checkout: sh Benchside/Core/SpeechRuntime/fetch-runtime.sh
#
# 1.28.0 is the last version whose iOS build has no telemetry. Later ones send usage data to
# Microsoft unless told not to, which this app must never do, so the script checks for it.
set -eu

version=1.28.0
sha256=769d1d3ea8ab6cd69f737c9dd4d4462aa4ad0ccfa106eaf506efc40d7bead5db
url="https://api.nuget.org/v3-flatcontainer/microsoft.ml.onnxruntime/$version/microsoft.ml.onnxruntime.$version.nupkg"
inner=runtimes/ios/native/onnxruntime.xcframework.zip

here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

curl -fL --retry 3 -o "$work/package.zip" "$url"
echo "$sha256  $work/package.zip" | shasum -a 256 -c -
unzip -q "$work/package.zip" "$inner" LICENSE ThirdPartyNotices.txt -d "$work"
unzip -q "$work/$inner" -d "$work"

if grep -rq 'events.data.microsoft.com' "$work/onnxruntime.xcframework"; then
    echo "This build contains telemetry. Not installing it." >&2
    exit 1
fi

rm -rf "$here/onnxruntime.xcframework"
cp -R "$work/onnxruntime.xcframework" "$here/"
cp "$work/LICENSE" "$work/ThirdPartyNotices.txt" "$here/onnxruntime.xcframework/"
echo "Installed ONNX Runtime $version."
