# Delivered

A private place to say things to someone who isn't replying. Voice memos, typed messages, and
photos to someone you carry with you — God, a parent who has passed, a friend who is gone. No
replies, no AI, no accounts. Everything stays on your iPhone.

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
  Theme.swift                 blue palette, bubble shape, tinted background
  Models/                     SwiftData models: Contact, Message (text, voice, photo/GIF)
  Audio/                      AudioFiles, ThreadModel (record, playback, waveform, interruptions), RecordingJournal/Recovery
  Transcription/              on-device SpeechAnalyzer transcription
  Search/                     SearchIndex
  Data/                       Library (deletes), ContactPhoto, ImageFiles (photo/GIF storage + decode)
  Backup/                     zip export/restore and manifest format (v2 adds images/)
  Views/                      conversation list, thread, composer, bubbles, waveform, photo viewer, avatar editor, camera, settings
  Assets.xcassets/            AppIcon (compiled by actool)
  PrivacyInfo.xcprivacy       privacy manifest
Info.plist                    microphone + camera purpose strings
xtool.yml                     bundle ID + Info.plist path
design/                       icon source (AppIcon.svg, 1024 PNG)
docs/screenshots/             milestone screenshots
docs/app-store/               listing, review notes, screenshots, submission checklist
```

## Privacy

Delivered has no networking code, no accounts, no analytics, no ads, and no third-party
dependencies. Voice memos, transcripts, messages, photos and GIFs live in the app's sandbox on
the device. Photos/GIFs are picked through the system photo/file pickers; the camera is only used
when you choose Take Photo.
