# Delivered

A private place to say things to someone who isn't replying. Voice memos and typed messages to
someone you carry with you — God, a parent who has passed, a friend who is gone. No replies, no
AI, no accounts. Everything stays on your iPhone.

This repository is currently private while the app is prepared for release.

## Requirements

- Linux (x86_64) with the toolchain from [omarchy-apple-dev](https://github.com/joshuaswarren/omarchy-apple-dev)
  installed: Swift 6.4, xtool, the iOS SDK, and a Darwin/Xcode toolchain
- An iPhone, or the [x86Sim](https://github.com/x86sim/x86sim) simulator (used during development)

## Build and run on the simulator

```bash
xtool dev build --triple arm64-apple-ios-simulator
# then, with an x86Sim phone booted named "main":
x86sim --phone main install xtool/Delivered.app
x86sim --phone main launch io.github.lemon-apps.delivered
```

## Build for a device

```bash
xtool dev build --triple arm64-apple-ios
```

Or use `~/Projects/omarchy-apple-dev/device-run.sh` for install + debugger.

## App Store build

See [docs/app-store/README.md](docs/app-store/README.md).

## Project layout

```
Sources/Delivered/
  DeliveredApp.swift          app entry point
  Models/                     SwiftData models: Contact, Message
  Audio/                      AudioFiles, ThreadModel (record, play, transcription trigger)
  Transcription/              on-device SpeechAnalyzer transcription
  Search/                     SearchIndex
  Data/                       Library (deletes), ContactPhoto
  Backup/                     zip export/restore and manifest format
  Views/                      conversation list, thread, editor, settings, bubbles
  Assets.xcassets/            AppIcon (compiled by actool)
  PrivacyInfo.xcprivacy       privacy manifest
Info.plist                    microphone purpose string
xtool.yml                     bundle ID + Info.plist path
design/                       icon source (AppIcon.svg, 1024 PNG)
docs/screenshots/             milestone screenshots
docs/app-store/               listing, review notes, screenshots, submission checklist
```

## Privacy

Delivered has no networking code, no accounts, no analytics, no ads, and no third-party
dependencies. Voice memos, transcripts and messages live in the app's sandbox on the device.
