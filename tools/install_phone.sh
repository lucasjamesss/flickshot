#!/bin/zsh
# Builds the iPhone app and installs it on your iPhone, which must be unlocked and connected by cable or Wi-Fi.
# A free Apple ID signs an app for seven days; run this again to start a new week.
#   tools/install_phone.sh [device name or id]
set -e
cd "${0:A:h}/.."
xcodebuild -quiet -project Flickshot.xcodeproj -target Phone -configuration Release -sdk iphoneos \
  -allowProvisioningUpdates SYMROOT="$PWD/build/phone" OBJROOT="$PWD/build/obj-phone" build
app=build/phone/Release-iphoneos/Flickshot.app
device="${1:-$(xcrun devicectl list devices --hide-headers --hide-default-columns --columns Identifier | head -1 | xargs)}"
xcrun devicectl device install app --device "$device" "$app"
echo "Installed. It works until $(security cms -D -i $app/embedded.mobileprovision 2>/dev/null | plutil -extract ExpirationDate raw -)."
