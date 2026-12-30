#!/bin/zsh
# Builds the files for a GitHub release into dist/. They carry no personal signature.
set -e
cd "${0:A:h}/.."
out="$PWD/build/release"; mkdir -p dist
plain=(DEBUG_INFORMATION_FORMAT= STRIP_INSTALLED_PRODUCT=YES DEPLOYMENT_POSTPROCESSING=YES DEVELOPMENT_TEAM=
  BUNDLE_PREFIX=io.github.lucasjamesss "OTHER_SWIFT_FLAGS=-file-prefix-map $PWD=.")
xcodebuild -quiet -project Flickshot.xcodeproj -target Mac -configuration Release MAC_SIGN_IDENTITY=- \
  "ARCHS=arm64 x86_64" ONLY_ACTIVE_ARCH=NO $plain SYMROOT="$out/mac" OBJROOT="$out/obj-mac" build
xcodebuild -quiet -project Flickshot.xcodeproj -target Phone -configuration Release -sdk iphoneos CODE_SIGNING_ALLOWED=NO \
  $plain SYMROOT="$out/phone" OBJROOT="$out/obj-phone" build
ditto -ck --keepParent "$out/mac/Release/Flickshot.app" dist/Flickshot-Mac.zip
mkdir -p "$out/ipa/Payload"
ditto "$out/phone/Release-iphoneos/Flickshot.app" "$out/ipa/Payload/Flickshot.app"
ditto -ck --keepParent "$out/ipa/Payload" dist/Flickshot-iPhone.ipa
ls -l dist
