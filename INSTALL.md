# Setting up Flickshot for someone

This page is for a coding agent such as Claude Code or Codex. A person asked you to set up Flickshot on their Mac and iPhone.

1. Check: macOS 14 or later, an iPhone with iOS 26 or later, and Xcode (`xcodebuild -version`). If Xcode is missing, ask them to
   install it from the App Store and open it once.
2. Ask them to connect the iPhone by cable and unlock it. `xcrun devicectl list devices` must show it as available. The iPhone
   needs Developer Mode: Settings > Privacy & Security > Developer Mode.
3. Read `install.sh`, then run it with `--iphone`. It installs the Mac app, builds the iPhone app with their own Apple ID,
   installs it and pairs the two.
4. If it says that Xcode has no Apple ID, only they can sign in. Never ask for their password.
5. Tell them what to tap on the iPhone: allow **full** access to photos, and Bluetooth. The first time, iOS may also want them to
   trust their own developer name in Settings > General > VPN & Device Management.
6. In Settings > General > Screen Capture on the iPhone, Full-Screen Previews must be off.
7. Let them take a screenshot and flick its thumbnail off the left edge. This shows whether it arrived:

   ```
   /usr/bin/log show --last 5m --predicate 'subsystem == "flickshot"' --style compact
   ```

Tell them plainly: with a free Apple ID the iPhone app stops after seven days, and running step 3 again renews it.
