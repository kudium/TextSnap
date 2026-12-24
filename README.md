<p align="center">
  <img src="docs/icon.png" width="96" alt="TextSnap icon">
</p>

<h1 align="center">TextSnap</h1>
<p align="center">Select text anywhere on your screen. Copy it instantly. Keep it on your Mac.</p>

<p align="center">
  <a href="https://github.com/kudium/TextSnap/actions/workflows/ci.yml"><img src="https://github.com/kudium/TextSnap/actions/workflows/ci.yml/badge.svg" alt="macOS build and tests"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="MIT license"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-black.svg" alt="Requires macOS 14 or later">
  <img src="https://img.shields.io/badge/Swift-6-orange.svg" alt="Swift 6 toolchain">
</p>

TextSnap is a free, open-source macOS menu bar app inspired by tools like TextSniper. Press **⌘⇧2**, drag around text in an image, a PDF, a video frame, or another app, and paste it with **⌘V**. Recognition runs locally with Apple Vision.

## See TextSnap in action

Select an address in a screenshot, then paste the recognized text into notes.

[![TextSnap captures an address from an image and pastes the recognized text into notes](docs/demo.gif)](https://github.com/kudium/TextSnap/releases/download/v0.1.0/TextSnap-demo.mp4)

[Watch the 16-second demo with sound](https://github.com/kudium/TextSnap/releases/download/v0.1.0/TextSnap-demo.mp4).

## What you get

- **Global shortcut:** Command + Shift + 2 by default, with presets and custom shortcut recording.
- **Automatic copying:** recognized text goes straight to your clipboard.
- **Fast local OCR:** Fast mode by default, with optional Accurate mode for difficult text.
- **Editable preview:** inspect the last capture and make corrections before copying again.
- **Flexible output:** preserve line breaks or join text into a paragraph; toggle spelling correction for codes.
- **A native menu bar app:** optional confirmation sound and launch at login.
- **No accounts or cloud OCR:** no network requests, capture files, or text history during normal use.

## Download and install

**[Download TextSnap for macOS](https://github.com/kudium/TextSnap/releases/download/v0.1.0/TextSnap-0.1.0-universal-macOS.zip)**

Requires **macOS 14 or later**. The universal app supports **Apple silicon and Intel Macs**. No Xcode, Swift toolchain or Node.js installation is needed.

1. Download and unzip the app.
2. Move **TextSnap.app** into **Applications**.
3. Open TextSnap and grant Screen Recording access when asked.
4. Press **⌘⇧2**, select text and paste with **⌘V**.

The download is **Developer ID signed and notarized by Apple**, with the approval ticket stapled to the app. It passes Gatekeeper verification and does not require **Open Anyway**. macOS may still show its normal first-open confirmation, and you must grant Screen Recording access separately when asked. If you downloaded an earlier copy of v0.1.0 before notarization, download the updated ZIP.

[Release notes](https://github.com/kudium/TextSnap/releases/tag/v0.1.0) and [SHA-256 checksums](https://github.com/kudium/TextSnap/releases/download/v0.1.0/SHA256SUMS.txt) are available alongside the download. You can verify the ZIP by downloading both files into the same folder and running `shasum -a 256 -c SHA256SUMS.txt` there.

## Build from source

For development, you need **macOS 14 or later** and a **Swift 6 toolchain**, such as Xcode 16 or later. There are no third-party package dependencies. Both Apple silicon and Intel Macs can build from source using Apple's supported toolchain.

```sh
git clone https://github.com/kudium/TextSnap.git
cd TextSnap
swift test
./scripts/build-app.sh
ditto dist/TextSnap.app /Applications/TextSnap.app
open /Applications/TextSnap.app
```

Keep TextSnap at `/Applications/TextSnap.app` for daily use. The build script signs with an available Apple Development certificate, or uses an ad hoc signature when none is available. Rebuilding an ad hoc signed copy can require granting screen access again. You can select your own certificate with `SIGNING_IDENTITY`:

```sh
SIGNING_IDENTITY="Your signing identity" ./scripts/build-app.sh
```

To build the universal release ZIP, run `./scripts/build-release.sh` with a Developer ID Application certificate available in your keychain. The script builds both architectures, signs with the hardened runtime, runs the OCR self-test and creates checksums in `dist/release`. Set `SIGNING_IDENTITY` to select a certificate. If you have stored `notarytool` credentials, set `NOTARY_PROFILE` to submit, staple and package a notarized app. Never commit signing keys or notarization credentials.

## Capture your first text

<p align="center">
  <img src="docs/screenshots/welcome.png" width="560" alt="TextSnap welcome window explaining the shortcut and automatic clipboard copying">
</p>

1. Open TextSnap and find its text-viewfinder icon in the menu bar.
2. Press **Command + Shift + 2**.
3. When macOS asks, grant TextSnap access in **System Settings > Privacy & Security > Screen Recording**, or **Screen & System Audio Recording**. Reopen the app if macOS requests it.
4. Drag around text. Press Escape to cancel.
5. Paste with **Command + V**.

TextSnap captures a still image of the selected region. It does not record video or audio. Accessibility permission is not required.

The menu also offers **Read Text from Image**, **Show Last Text**, **Settings**, and **How to Use TextSnap**. If another app owns your shortcut, choose a different one in Settings.

## Make it yours

<p align="center">
  <img src="docs/screenshots/settings.png" width="470" alt="TextSnap settings with shortcut recording, Fast or Accurate recognition, text formatting and launch at login">
</p>

**Fast** is the default. It avoids a size-dependent startup stall in Vision's accurate reader on some Macs. Fast mode can be less precise with casing, small text, or difficult images. Choose **Accurate** when quality matters more than speed; on affected Macs it can take around thirty seconds.

Disable spelling correction for serial numbers, codes and exact identifiers. Recognition can still make mistakes, so review important text. Complex columns and tables may need editing.

<p align="center">
  <img src="docs/screenshots/preview.png" width="560" alt="Editable captured-text preview showing fictional example text">
</p>

## Privacy and limitations

- Captures and recognized text stay on your Mac. Normal captures are not saved to disk.
- The last capture stays in memory until you quit. Copied text remains in the system clipboard and may be retained by your clipboard manager.
- Empty results and failed recognition preserve the existing clipboard.
- A selection stays on one display. Displays with different origins and scale factors are supported.
- Protected content may appear blank under macOS capture restrictions.
- The compatibility OCR model supports English, French, Italian, German, Spanish, Portuguese and Chinese. Other scripts may need a future engine adapter.

The current engine is **Apple Vision**. PaddleOCR is not bundled, and Node.js is not required. The recognition interface supports future adapters and platforms.

## Development

```sh
swift test
./scripts/build-app.sh
./dist/TextSnap.app/Contents/MacOS/TextSnap --self-test
```

The self-test recognizes a generated two-line image and verifies an isolated test clipboard. It does not read or modify your general clipboard or request screen access.

For an end-to-end capture check, launch the installed app with `--capture-self-test` after granting its normal Screen Recording permission. Quit an existing instance first. It captures only a generated test card, checks recognition and an isolated clipboard, and writes timing and status to `/tmp/TextSnap-capture-test.json`.

```sh
open /Applications/TextSnap.app --args --capture-self-test
```

Documentation screenshots are exports of the actual native interface with fictional sample text. To regenerate them, quit TextSnap, then run:

```sh
open /Applications/TextSnap.app --args --documentation-screenshots "$PWD/docs/screenshots"
```

This command needs screen access and exports only TextSnap's documentation windows. It never reads or changes the general clipboard.

| Folder | Purpose |
| --- | --- |
| `Sources/TextSnap` | Menu bar app, screen capture, selection, settings and preview |
| `Sources/TextSnapCore` | OCR adapter, image preparation, formatting, shortcuts and clipboard helpers |
| `Tests` | OCR, clipboard, shortcut and display geometry checks |
| `scripts` | App bundle and icon generation |
| `docs` | Icon and native interface screenshots |

See [CONTRIBUTING.md](CONTRIBUTING.md) to help, or [open an issue](https://github.com/kudium/TextSnap/issues) with a bug or feature request. The macOS workflow builds the app, runs tests and executes the OCR self-test.

## License

[MIT](LICENSE). Built by [Kudium](https://github.com/kudium).
