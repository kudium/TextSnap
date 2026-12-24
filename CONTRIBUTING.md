# Contributing to TextSnap

Bug reports, documentation improvements and pull requests are welcome.

## Get started

Use macOS 14 or later and a Swift 6 toolchain. Clone the repository, then run:

```sh
swift test
./scripts/build-app.sh
./dist/TextSnap.app/Contents/MacOS/TextSnap --self-test
```

For capture testing, install the app at a permanent path and grant Screen Recording access. Keep its bundle identifier and signing identity stable between local builds.

## Propose a change

Open an issue for substantial features or new engines so we can agree on scope. Keep pull requests focused, describe the user-visible behavior and include relevant validation. Add regression tests for behavioral changes when they provide useful coverage. Screenshots help with interface changes.

Preserve local recognition, clipboard safety and the absence of saved capture history. Do not include personal screenshots, tokens, signing certificates or user documents. Use fictional text for examples.

The core recognition protocol lives in `Sources/TextSnapCore/OCR.swift`. New engines should implement `TextRecognitionEngine` and document their runtime, language support and privacy behavior.

## Report a bug

Include your macOS version, architecture, TextSnap version, recognition mode and steps to reproduce. For permission issues, include the installation path and signing method. Share only images you are comfortable making public; redact private text.

By contributing, you agree that your contributions are licensed under this repository's MIT license.
