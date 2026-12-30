#!/bin/zsh
# Builds the iPhone app, installs it on your iPhone and pairs it with this Mac if the Mac app has run here.
# The iPhone must be unlocked and connected by cable or Wi-Fi. A free Apple ID signs an app for seven days;
# run this again to start a new week.
#   tools/install_phone.sh [device name or id]
set -e
cd "${0:A:h}/.."

# First time on this Mac: take the team from the Apple ID that is signed in to Xcode, and a name of its own for the app.
if [[ ! -f Config/Local.xcconfig ]]; then
  team=$(security find-certificate -c "Apple Development" -p 2>/dev/null | openssl x509 -noout -subject -nameopt multiline 2>/dev/null \
    | awk '/organizationalUnitName/ {print $3}')
  if [[ -z "$team" ]]; then
    echo "Xcode has no Apple ID yet. Open Xcode > Settings > Accounts, add your Apple ID (a free one works),"
    echo "choose Manage Certificates > + > Apple Development, then run this again."
    exit 1
  fi
  printf 'DEVELOPMENT_TEAM = %s\nBUNDLE_PREFIX = dev.%s\n' "$team" "${team:l}" > Config/Local.xcconfig
fi
echo "Building the iPhone app. This takes about a minute."
xcodebuild -quiet -project Flickshot.xcodeproj -target Phone -configuration Release -sdk iphoneos \
  -allowProvisioningUpdates SYMROOT="$PWD/build/phone" OBJROOT="$PWD/build/obj-phone" build
app=build/phone/Release-iphoneos/Flickshot.app
device="${1:-$(xcrun devicectl list devices --hide-headers --hide-default-columns --columns Identifier | head -1 | xargs)}"
xcrun devicectl device install app --device "$device" "$app" > /dev/null

start=()
code="$HOME/Library/Application Support/Flickshot/pairing"
[[ -f "$code" ]] && start=(--pair "flickshot://pair?key=$(base64 -i "$code" | tr '+/' '-_' | tr -d '=\n')")
opened=no
for try in 1 2 3; do   # right after an install the iPhone can need a moment
  # The output is hidden because it repeats the pairing code.
  if xcrun devicectl device process launch --terminate-existing --device "$device" \
    "$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")" "${start[@]}" > /dev/null 2>&1; then opened=yes; break; fi
  sleep 4
done
[[ $opened == yes ]] || echo "It could not be opened. Unlock the iPhone and run this again."
echo "Installed. It works until $(security cms -D -i $app/embedded.mobileprovision 2>/dev/null | plutil -extract ExpirationDate raw -)."
