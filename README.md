<p align="center">
  <img src="design/AppIcon-1024.png" width="132" height="132" alt="Delivered app icon — a blue speech bubble with five white voice bars on white">
</p>

<h1 align="center">Delivered</h1>

<p align="center">
  <strong>Message beyond.</strong><br>
  A private place to say things to someone who isn’t replying.
</p>

<p align="center">
  <img alt="iPhone · iOS 26+" src="https://img.shields.io/badge/iPhone-iOS%2026%2B-0A84FF?style=flat-square">
  <img alt="SwiftUI and SwiftData" src="https://img.shields.io/badge/SwiftUI%20%2B%20SwiftData-native-0A84FF?style=flat-square">
  <img alt="On-device transcription" src="https://img.shields.io/badge/transcription-on--device-111827?style=flat-square">
  <img alt="Data Not Collected" src="https://img.shields.io/badge/data-not%20collected-111827?style=flat-square">
  <img alt="One-time $0.99" src="https://img.shields.io/badge/App%20Store-%240.99-0A84FF?style=flat-square">
</p>

<p align="center">
  <a href="https://lemon-apps.github.io/"><strong>Website</strong></a> ·
  <a href="https://lemon-apps.github.io/privacy/"><strong>Privacy Policy</strong></a> ·
  <a href="https://lemon-apps.github.io/support/"><strong>Support</strong></a> ·
  <a href="https://github.com/lemon-apps/delivered"><strong>Source Code</strong></a>
</p>

---

<p align="center">
  <img src="docs/app-store/screenshots/01-conversations.png" width="170" alt="Conversation list with God, Dad, My Love, Universe and Note to Self">
  <img src="docs/app-store/screenshots/02-thread-and-transcript.png" width="170" alt="Thread with a voice memo waveform, transcript, typed message and photo">
  <img src="docs/app-store/screenshots/03-search.png" width="170" alt="Search across transcripts, messages and dates">
  <img src="docs/app-store/screenshots/04-backup.png" width="170" alt="Settings with export, restore, support and privacy links">
  <img src="docs/app-store/screenshots/05-recording.png" width="170" alt="Recording in dark mode with a live waveform">
</p>

## A quiet thread to someone who matters

Open a thread with God, a parent who has passed, a friend who is no longer around, or anyone you carry with you. Record a voice memo, type a message, or share a photo. Nobody replies — that’s the point: no judgment, no AI, no noise.

Delivered feels at home on iPhone: Liquid Glass chrome, iMessage-blue bubbles, a floating composer, the native keyboard, and a five-bar voice memo mark shared with the app icon.

## What you can do

| | |
|---|---|
| **Talk** | Record voice memos with one tap, or type in the same thread. Voice memos show a live waveform while recording and a scrubbable waveform with progress during playback. |
| **Read** | On supported devices, voice memos are transcribed on your iPhone. Transcripts open by default, an animated indicator shows while transcription is running, and silent memos say “No audio detected.” Tap the chevron to collapse or expand a transcript. |
| **Find** | Search across memos, transcripts, messages, names and dates. |
| **Share** | Attach photos from your library, take a photo, or choose an image file. Tap a photo to open a full-screen viewer with pinch-to-zoom, double-tap zoom and drag to pan; swipe down to dismiss. |
| **Keep the thread clear** | Messages are grouped by day with small centered date separators, like Messages — Today, Yesterday, or the date. |
| **Copy, select or delete one** | Long-press a typed message, a transcript, a voice memo, or a photo for **Copy**, **Select**, and **Delete** — in that order. Deletes are red and ask for confirmation. |
| **Make it yours** | Tap the avatar and name at the top of a thread to edit that person — or create someone new with a name, photo or emoji in one sheet. Choose a photo, or tap the emoji field to open the **emoji keyboard** and pick any emoji with a background color for a contact avatar, just like Contacts. Initials are the fallback. |
| **Themes** | Change the look across the whole app. Settings → Theme opens **My Themes** and **Presets**: **Glass** (the default iOS glass look), Snowfall, Midnight, Aurora, Rain, Linen, Blush, Sunset and Graphite. Each theme picks a **typeface** — system designs plus bundled Lora, Playfair Display, DM Sans and Caveat — a **bubble color** and a **background** (Default, a live Canvas look, a custom Flat ↔ Rich color or a photo). The whole Theme sheet is a live preview; **+** starts from the current look and saves your own theme, and custom cards have a pencil to edit or delete. Live looks run at up to 60 fps (30 fps in Low Power Mode), pause off-screen and become still frames with Reduce Motion. |
| **Preview links** | Send a link and, while **Link Previews** is on in Settings, Delivered fetches its OpenGraph title, description and image directly from that HTTPS website — an ephemeral, cookie-free request with no Delivered server — and shows a tappable card under the message. Links are tappable in messages, previews stay on this iPhone and travel in exports. Turn Link Previews off to send links as plain text and make no network requests. |
| **Back up** | Export everything as a readable zip to Files, AirDrop, or your own backup — audio, transcripts, messages, photos, people, avatars, **themes**, **link previews** and backgrounds. Restore it on a new iPhone. |
| **Keep close** | Pin the people you talk to most. Pin is warm amber, delete is red, and a full swipe goes to delete with confirmation. |

## Select. Copy. Paste.

<p align="center">
  <img src="docs/feature-screenshots/selection-copy.png" width="300" alt="Selection mode with blue checkmarks, Copy and Delete buttons">
</p>

Long-press a message and choose **Select** — that message is ticked and selection mode opens. Tick any other memos and messages you want, then **Copy** puts their typed text and transcripts on the clipboard in chronological order, one per line — ready to paste straight into an agent or another app. Voice memos without a transcript copy a short placeholder so the order stays clear. **Delete** asks for confirmation before removing anything.

Need just one thing? The same long-press menu has **Copy** first, then **Select**, then **Delete**. Every delete asks for confirmation first.

## Private by design

- **No accounts, no sign-in, no Delivered servers.**
- **No analytics, no crash reporting, no ads, no third-party SDKs.**
- **No subscriptions, no in-app purchases.**
- **On-device transcription** with Apple’s SpeechAnalyzer framework.
- Voice memos, transcripts, messages, photos, avatars, themes, link previews and contact artwork stay in the app’s private sandbox; audio and images are protected with iOS Data Protection.
- Live backgrounds are painted locally with SwiftUI Canvas at up to 60 fps — no video files and no new permissions. Custom photo backgrounds use the same photos picker as attachments, so only the photo you choose is read.
- **Optional Link Previews** are the only network feature. When on (Settings → Links), sending an HTTPS link makes one ephemeral, cookie-free request directly from your iPhone to that website for its title, description and OpenGraph image. There is no Delivered proxy, no account, no cookie jar, no browsing history and no identifier; previews and images stay on this iPhone. Turn Link Previews off for a fully offline app. Private and local-network hosts are never fetched.
- Light and dark mode, Dynamic Type, VoiceOver, and native iOS 26 Liquid Glass.

The App Store privacy label is **Data Not Collected**: the developer runs no server and receives nothing. Standard iOS device backups include app data only if you enable them in iOS. The only network requests the app can make are optional Link Previews sent directly to the website whose link you send — that site sees a request like any browser visit. The Settings sheet links to Support, Privacy Policy, and the Source Code on GitHub, which open in Safari only when you tap them.

## App Store preview

<p align="center">
  <img src="docs/app-store/preview/app-store-gallery.png" width="840" alt="Delivered App Store preview: icon, listing copy, and all five screenshots">
</p>

More: [App Store preview mockups](docs/app-store/preview/) · [listing copy](docs/app-store/listing.md) · [App Review notes](docs/app-store/review-notes.md)

## Building from source

<details>
<summary><strong>Linux build, simulator and device install</strong></summary>

**Requirements:** Linux (x86_64) with the [omarchy-apple-dev](https://github.com/joshuaswarren/omarchy-apple-dev) toolchain (Swift 6.4, xtool, iOS SDK) and an [x86Sim](https://github.com/x86sim/x86sim) simulator or an iPhone.

```bash
# Simulator build
xtool dev build --triple arm64-apple-ios-simulator
x86sim --phone main install xtool/Delivered.app
x86sim --phone main launch io.github.lemon-apps.delivered

# Device build + install (iPhone connected over USB, Developer Mode on)
~/Projects/omarchy-apple-dev/device-run.sh
```

App Store build and upload steps are in [docs/app-store/README.md](docs/app-store/README.md).

</details>

<details>
<summary><strong>Project layout</strong></summary>

```
Sources/Delivered/
  DeliveredApp.swift          app entry point
  Theme.swift                 palette, bubble shape, tinted background
  Models/                     SwiftData models: Contact, Message
  Audio/                      AudioFiles, ThreadModel, RecordingJournal, RecordingRecovery
  Backgrounds/                backgrounds for themes: Flat → Rich color recipes, live
                              Canvas looks, photo files, picker and live preview
  Theme/                      AppTheme, presets, theme store, Themes library, Theme builder
  Links/                      optional link previews: OpenGraph fetcher and parser,
                              preview files, tappable preview card and linkified text
  Resources/Fonts/            bundled OFL fonts (Lora, Playfair Display, DM Sans, Caveat)
                              with their licenses
  Transcription/              on-device SpeechAnalyzer transcription
  Search/                     SearchIndex
  Data/                       Library, ContactPhoto, ImageFiles
  Backup/                     zip export/restore and manifest format (v5)
  Views/                      list, thread, composer, bubbles, waveform, photo viewer,
                              person editor, settings
design/                       app icon source (SVG + 1024 PNG)
docs/app-store/screenshots/   five 6.9-inch App Store screenshots (1320 x 2868)
docs/app-store/preview/       App Store product page and gallery mockups
docs/app-store/demo-assets/   original CC0 demo artwork
```

</details>

<details>
<summary><strong>Fonts</strong></summary>

Themes bundle four typefaces under the SIL Open Font License 1.1: **Lora**, **Playfair Display**, **DM Sans** and **Caveat**. The license texts ship with the fonts in `Sources/Delivered/Resources/Fonts/Licenses/`. The other font choices — System, Rounded, Serif and Mono — are iOS system designs.

</details>

---

<p align="center">
  <sub>Delivered for iPhone · iOS 26 or later · <a href="https://lemon-apps.github.io/privacy/">Privacy</a> · <a href="https://lemon-apps.github.io/support/">Support</a> · <a href="https://github.com/lemon-apps/delivered">Source Code</a><br>
  Preparing for App Store release; source is public on GitHub.</sub>
</p>
