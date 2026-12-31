<h1><img src=".github/banner.png" width="100%" alt="Flickshot: swipe an iPhone screenshot onto your Mac"></h1>

<img src="docs/panel.png" width="290" align="right" alt="The Flickshot panel with the last three screenshots">

Take a screenshot on your iPhone, flick its thumbnail off the screen, and it flies into the corner of your Mac, ready to
drag into Claude, Cursor or any other app.

Screenshots you leave alone stay on the phone. There is no account, no server and no cloud: the two apps talk to each
other over encrypted Bluetooth.

**Status:** version 0.1, new and tried on one iPhone 13 (iOS 26) and one Mac (macOS 26). The first real flick arrived. The
connection has been made faster since, and that part has not been timed on a phone yet.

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

**Let your coding agent do it.** Paste this into Claude Code or Codex:

> Set up https://github.com/lucasjamesss/flickshot for me. Follow INSTALL.md in it.

**Or do it yourself.** This installs the Mac app (macOS 14 or later):

```sh
curl -fsSL https://raw.githubusercontent.com/lucasjamesss/flickshot/main/install.sh | zsh
```

### iPhone

Apple allows no plain download of iPhone apps outside the App Store, so there are two ways. Both need iOS 26 and a free Apple ID.

- **With Xcode.** Connect and unlock the iPhone, then run the line above with ` -s -- --iphone` at the end. It builds the app,
  installs it and pairs it with your Mac.
- **Without Xcode.** Install [Flickshot-iPhone.ipa](../../releases/latest) with a sideloading app such as AltStore. Then click the
  paper plane in the Mac's menu bar, choose the QR symbol and scan the code with the iPhone's Camera.

On the iPhone, allow full access to photos, and Bluetooth. Full-Screen Previews must be off (Settings > General > Screen Capture),
otherwise iOS shows no thumbnail.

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
