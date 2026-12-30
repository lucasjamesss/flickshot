# Flickshot

<img src="docs/panel.png" width="290" align="right" alt="The Flickshot panel with the last three screenshots">

Take a screenshot on your iPhone, flick its thumbnail off the screen, and it flies into the corner of your Mac, ready to
drag into any app.

Screenshots you leave alone stay on the phone. There is no account, no server and no cloud: the two apps talk to each
other over encrypted Bluetooth.

## How it works

iOS gives apps no access to the screenshot thumbnail, so Flickshot does not touch it. It looks at two dates that Photos
keeps for each screenshot: when it was **taken** and when it was **saved**. iOS saves a screenshot when its thumbnail goes
away. That is at once after a flick, and after about five seconds if you leave it alone. A short gap means you flicked it.

```
iPhone                                                  Mac
flick → saved early → Flickshot sees the short gap ──▶  thumbnail in the corner → drag it anywhere
                          HEIC, encrypted, Bluetooth
```

- **Awake in the background.** The Mac sends a small Bluetooth signal every four seconds, which keeps the iPhone app
  running so it notices a new screenshot. A channel for the pictures stays open, so nothing has to be set up first.
- **Private.** The Mac makes a 256-bit key and shows it as a QR code. Every picture is encrypted with a key derived from it
  (HKDF, ChaCha20-Poly1305). Old or repeated messages are refused.
- **Small.** About 1,300 lines of Swift, no dependencies.

## Install

You need a Mac with macOS 14 or later, an iPhone with iOS 26 or later, and Xcode 26 for the iPhone app.

**Mac.** Download `Flickshot-Mac.zip` from [Releases](../../releases) and move the app to Applications. It is not notarized
by Apple, so macOS blocks it the first time: open System Settings > Privacy & Security and choose Open Anyway. Or build it
yourself with `tools/install_mac.sh`.

**iPhone.** Apple allows no plain download of iPhone apps, so you build this one with Xcode and your own Apple ID, which
can be a free one.

1. Clone this repository and add your Apple ID in Xcode > Settings > Accounts.
2. Create `Config/Local.xcconfig` with your team ID and a prefix of your own:

   ```
   DEVELOPMENT_TEAM = ABCDE12345
   BUNDLE_PREFIX = com.yourname
   ```

3. Start the Mac app once, so that it has a pairing code.
4. Connect the iPhone, unlock it and run `tools/install_phone.sh`. It installs the app and pairs it with this Mac.
5. On the iPhone, allow full access to photos, and Bluetooth.

To pair with another Mac, click the Flickshot icon in its menu bar, choose the QR symbol and scan the code with the
iPhone's Camera.

Full-Screen Previews must be off on the iPhone (Settings > General > Screen Capture). Otherwise iOS shows no thumbnail.

## Limits

- The iPhone thumbnail only leaves the screen to the left. The phone cannot tell where your Mac stands.
- While the Mac's screen is off the iPhone app is allowed to sleep. A flick from then arrives if the screen comes on
  within two minutes.
- With a free Apple ID the iPhone app stops after seven days. Run `tools/install_phone.sh` again to renew it.
- Do not close Flickshot in the iPhone's app switcher. iOS then stops waking it until you open it again.
- If a screenshot is saved early for another reason, it counts as a flick. You can change the time limit in the app.

## Development

`swift test` runs the tests of the shared code. `tools/make_project.py` writes the Xcode project and
`tools/make_icon.swift` draws the icon.

The quiet look of the Mac app was inspired by [Insomnia](https://github.com/krishhgg/Insomnia).

MIT licence.
