#!/bin/zsh
# Installs Flickshot.
#   curl -fsSL https://raw.githubusercontent.com/lucasjamesss/flickshot/main/install.sh | zsh
#   ... | zsh -s -- --iphone      also builds the iPhone app with Xcode and installs it
set -e
repo=lucasjamesss/flickshot
[[ $(uname) == Darwin && $(sw_vers -productVersion | cut -d. -f1) -ge 14 ]] || { echo "Flickshot needs macOS 14 or later."; exit 1; }

work=$(mktemp -d)
echo "Downloading Flickshot for Mac."
curl -fsSL "https://github.com/$repo/releases/latest/download/Flickshot-Mac.zip" -o "$work/mac.zip"
ditto -xk "$work/mac.zip" "$work"
codesign --verify --strict "$work/Flickshot.app"
pkill -x Flickshot || true
mkdir -p ~/Applications
ditto "$work/Flickshot.app" ~/Applications/Flickshot.app
open ~/Applications/Flickshot.app
echo "Flickshot is in your menu bar: look for the paper plane."

if [[ "$1" == --iphone ]]; then
  xcodebuild -version > /dev/null 2>&1 || { echo "The iPhone app needs Xcode, free in the App Store. Install and open it once, then run this again."; exit 1; }
  source="$HOME/Library/Application Support/Flickshot/source"
  if [[ -d "$source/.git" ]]; then git -C "$source" pull -q --ff-only; else git clone -q --depth 1 "https://github.com/$repo.git" "$source"; fi
  "$source/tools/install_phone.sh"
else
  echo "Now the iPhone app: https://github.com/$repo#iphone"
fi
