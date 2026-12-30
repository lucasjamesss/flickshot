#!/bin/zsh
# Builds the Mac app and starts it from ~/Applications.
set -e
cd "${0:A:h}/.."
xcodebuild -quiet -project Flickshot.xcodeproj -target Mac -configuration Release \
  SYMROOT="$PWD/build/mac" OBJROOT="$PWD/build/obj-mac" build
pkill -x Flickshot || true
mkdir -p ~/Applications
ditto build/mac/Release/Flickshot.app ~/Applications/Flickshot.app
open ~/Applications/Flickshot.app
echo "Flickshot is running. Look for the iPhone symbol in the menu bar."
