# Shipping Delivered to the App Store

Everything in this folder is ready to paste into App Store Connect. What's left needs your paid
Apple Developer account and your login, so the checklist below splits "already done" from "your
steps".

## Already prepared

| Item | Where |
|---|---|
| App name, subtitle, promo text, description, keywords | [`listing.md`](listing.md) |
| App Review notes | [`review-notes.md`](review-notes.md) |
| Privacy label answers (Data Not Collected), age rating, price, EU exclusion, export compliance | [`listing.md`](listing.md) |
| Privacy policy (live) | https://lemon-apps.github.io/privacy/ |
| Support page (live) | https://lemon-apps.github.io/support/ |
| Site source (public repo) | https://github.com/lemon-apps/lemon-apps.github.io |
| App icon (1024 px, blue gradient, no alpha; asset catalog) | `Sources/Delivered/Assets.xcassets/AppIcon.appiconset/` (source: `design/AppIcon.svg`) |
| App Store screenshots, 6.9-inch iPhone, 1320×2868 | [`screenshots/`](screenshots/) |
| Mockups of the App Store page and full gallery | [`preview/`](preview/) |
| Privacy manifest (`PrivacyInfo.xcprivacy`) | `Sources/Delivered/PrivacyInfo.xcprivacy` |
| Conversation themes ported from Ditto (12 presets + Glass): per-conversation theme choice, bundled fonts and wallpapers | `Sources/Delivered/Theme/`, `Sources/Delivered/Resources/Fonts/`, `Sources/Delivered/Resources/Themes/` |
| Custom themes: builder (name, font, background/text/bubble colors, bundled or photo wallpaper), library + pencil edit/delete, wallpapers in `Documents/ThemeWallpapers` | `Sources/Delivered/Theme/ThemeBuilderView.swift`, `CustomThemeStore.swift`, `ThemeWallpaperFiles.swift` |
| To-do `--` shorthand: checklist bubbles, persisted tap-to-strike state, Smart Punctuation dashes (`--`/`—`/`–`), export | `Sources/Delivered/Models/TodoList.swift`, `Sources/Delivered/Views/TodoBubble.swift` |
| Optional Link Previews: OpenGraph metadata/image fetch, cached previews, export (v8) | `Sources/Delivered/Links/` |
| Video: system camera (Photo + Video), Photos video picker, video bubbles + full-screen player, on-device transcription of video audio | `Sources/Delivered/Data/VideoFiles.swift`, `Sources/Delivered/Data/PickedMovie.swift`, `Sources/Delivered/Views/CameraPicker.swift`, `VideoBubble.swift`, `VideoPlayerView.swift` |
| Reminders: long-press Remind, quick picks + DatePicker, local notifications, badge edit/remove, notification tap deep link to thread/message | `Sources/Delivered/Reminders/`, `Sources/Delivered/Views/ReminderSheet.swift` |
| Bundle ID | `io.github.lemon-apps.delivered` |
| Code repo (public) | https://github.com/lemon-apps/delivered |

Screenshot set (in order):

1. `01-conversations.png` — list with God, Dad, My Love 💙 (emoji avatar on a pink circle), Universe and Note to Self (original light/star artwork, photo, emoji, initials), previews, floating glass search
2. `02-thread-and-transcript.png` — iMessage-blue bubbles, voice-memo waveforms + progress, both transcripts expanded by default, typed message, photo; voice-memo bars inside the wide composer capsule
3. `03-search.png` — search for “garden”
4. `04-backup.png` — Settings: Export Everything / Restore from Export plus Support and Privacy Policy links
5. `05-recording.png` — recording in the floating glass composer with live waveform, cancel and stop, shown in dark mode

## Your steps

### 1. Apple Developer Program and App Store Connect

1. Enrol in the Apple Developer Program as an individual ($99/year) if you haven't already.
2. Enrol in the **App Store Small Business Program** (15% commission):
   https://developer.apple.com/app-store/small-business-program/
3. In App Store Connect → **Users and Access → Integrations → Team Keys**, create a key with
   the **App Manager** role. Save the `.p8` file somewhere private (for example
   `~/.appstoreconnect/private_keys/`). Note the **Key ID** and **Issuer ID**.
4. Make sure the Bundle ID `io.github.lemon-apps.delivered` exists. Either:
   - create it in https://developer.apple.com/account/resources/identifiers → **Identifiers → +**
     → App IDs → App, Bundle ID **Explicit**: `io.github.lemon-apps.delivered`; or
   - run the upload command below once, which registers the bundle ID through the API.

### 2. Build and upload from this Linux machine

```bash
cd ~/Projects/Delivered

ASC_KEY_PATH=~/.appstoreconnect/private_keys/AuthKey_XXXXXXXXXX.p8 \
ASC_ISSUER_ID=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx \
ASC_KEY_ID=XXXXXXXXXX \
  ~/Projects/omarchy-apple-dev/ship.sh --upload
```

What `ship.sh` does:

- builds the Release app for iOS, compiles the **AppIcon** set into `Assets.car`, hoists
  `PrivacyInfo.xcprivacy` to the bundle root, stamps version/build info (`BUILD_NUMBER` defaults
  to a UTC timestamp so each upload increases);
- creates/reuses the **Apple Distribution** certificate, registers the bundle ID, makes the
  **App Store provisioning profile**, signs inside-out with `rcodesign`;
- validates the `.ipa` offline (bundle layout, icon, entitlements, hashes) — any `FAIL` stops it;
- uploads to App Store Connect and prints Apple's processing result.

Without any `ASC_*` variables it builds a **TEST-signed** `.ipa` that proves the pipeline but is
rejected by Apple; useful for checking a build locally.

> Apple's Xcode/SDK terms expect release builds on Apple hardware. If you would rather not ship
> from Linux, the same repo can be archived in Xcode on a borrowed Mac (`xcodebuild` / Organizer)
> — nothing in the project needs to change. Keep the Mac as the fallback if you want the most
> conservative path.

### 3. Create the app record

In App Store Connect → **Apps → + → New App** (the API cannot do this step):

- Platform: iOS
- Name: **Delivered**
- Primary language: English (U.S.)
- Bundle ID: `io.github.lemon-apps.delivered`
- SKU: `delivered-001`
- User Access: Full Access

Then, in the app's **App Information**:

- Privacy Policy URL: `https://lemon-apps.github.io/privacy/`
- Category: **Lifestyle** (primary)
- Price: **$0.99** (choose your base price tier in Pricing and Availability)

### 4. Fill in the version page

From [`listing.md`](listing.md):

- Subtitle, Promotional Text, Description, Keywords, Support URL, Marketing URL
- Copyright: `2026 Delivered`
- Screenshots: drag the five files from `screenshots/` into the **6.9-inch** iPhone slot
- App Review Information → Notes: paste from [`review-notes.md`](review-notes.md)
- App Privacy: **Data Not Collected** (answer "No, we do not collect data")
- Age Rating: answer None to all → expected 4+
- Export Compliance: **No** (standard iOS Data Protection only, no custom cryptography)
- Availability: all countries **except the EU** (list of countries in `listing.md`)
- Price: **$0.99**

### 5. TestFlight

1. Once the uploaded build finishes processing (status **VALID**), it appears in TestFlight.
2. **Internal testing** (you and up to 100 team members): create an internal group, add yourself
   (invite email arrives), install TestFlight on your iPhone and open the invite. Internal
   testers must be users in App Store Connect → Users and Access (roles: Admin, App Manager,
   Developer, or Marketing).
3. **External testing** (friends who are not team members): create an external group, add their
   email addresses or a public link. The first build sent to external testers needs a quick **Beta
   App Review** (usually a day or less).
4. Test the real-device things that only an iPhone can show: microphone feel, interruptions,
   on-device transcription (SpeechAnalyzer), Face ID via the system's "Require Face ID".

### 6. Submit

1. On the version page choose the processed build under **Build**.
2. **What's New in This Version**: `First release.`
3. **Submit for Review**. Release option: **Manually release this version** (recommended).
4. If approved, click **Release** in App Store Connect. The app usually appears on the App Store
   within a few hours.

## Known gaps before submitting

- **On-device transcription** compiles and is wired to SpeechAnalyzer, but the simulator cannot
  run SpeechAnalyzer (`isAvailable == false`). Verify real transcription on a physical iPhone in
  TestFlight before review and note it in review notes only if it works there.
- **Camera** (`Take Photo` in the + menu) uses the standard system camera picker and only appears
  on devices with a camera; the simulator hides the option. Verify it once on a physical iPhone.
- **Interruption audio** was simulated by backgrounding (saved an Interrupted memo); verify a real
  phone call/Siri/lock interruption and pinch-zoom in the photo viewer on a physical iPhone.
- **Force-quit while recording**: recordings are PCM `.wav`; normal backgrounding/locking saves an
  Interrupted memo, and an abrupt crash/kill is recovered on next launch by repairing the WAV
  header from the raw samples (verified in the simulator).
- **Source** is public at https://github.com/lemon-apps/delivered and is linked from Settings →
  Source Code; the site/support page links to it as well.
- **Conversation themes** were verified in the simulator: Glass plus all twelve Ditto-ported
  presets (The Quest, MS Paint, Kawaii, Pink, Sky, Motherboard, Ocean, Galaxy, Forest, Clear Sky
  Vibes, Quiet Horizon, Silent Torii), bundled fonts and wallpapers loading offline, the live
  full-sheet picker preview, picking a theme in Edit Person → Theme, saving it to one
  conversation only while Home/Settings and other threads stay Glass, automatic bubble-text
  contrast (e.g. dark text on Ocean's teal bubbles, white on the rest), themed editor preview,
  cancellation discarding the draft, and resetting to Glass. No events, relays or theme network
  requests are used.
- **Custom themes** were verified in the simulator: **+ New** in the picker opened the live
  builder, seeded from the current look; created a theme with a name, Comfortaa, a ColorPicker
  background change, a bundled wallpaper, then a photo from the Photos library (processed into
  `Documents/ThemeWallpapers`); verified live preview and wallpaper-wash slider, **Create**
  saved and selected it, **Done → Save** applied it to one conversation, relaunch persisted it,
  the pencil reopened the builder with all values restored, renaming saved in place, deleting
  returned the conversation to Glass and removed the wallpaper file, and a v7 export/restore
  round-trip brought back the custom theme, its photo wallpaper and the conversation using it.
  Test theme, conversation edits, wallpaper file and export zip were cleaned up afterwards.
- **Recording + Combine** were verified in the simulator: selecting two existing voice memos and
  combining appended them in chronological order with a 0.5 s pause into one valid `.m4a`
  (12 s + 7 s → 22.45 s) and removed the originals; selecting two text messages combined them into
  one bubble with a newline separator; mixing text and voice memos showed the one-kind hint. The
  AirPods/Bluetooth mic preference (`.allowBluetoothHFP` + preferred Bluetooth input) and the
  screen wake-lock (`isIdleTimerDisabled` while recording) need a physical iPhone with AirPods to
  confirm. Recordings now use PCM `.wav` instead of `.m4a` so an interrupted or killed session can be
  repaired from the raw samples: verified in the simulator with normal stop, lock interruption, and
  an abrupt kill mid-recording (the next launch repaired the WAV header, created an interrupted memo
  and played it), with existing `.m4a` memos still working.
- **Video** was verified in the simulator using a Photos-library video (the simulator hides the
  live camera source): picking it from the Photos picker, importing it into the pending tray with a
  poster thumbnail and duration, sending it into a video bubble, playing it full screen with the
  standard player, collapsing/expanding its transcript panel, and persisting the `.mov` in
  `Documents/Videos`. The system camera (Photo/Video toggle), camera button beside voice memo, and
  video mic routing need a physical iPhone; video transcription uses the same on-device
  SpeechAnalyzer path after extracting the soundtrack with AVAssetExportSession and should be
  verified on device.
- **Reminders** were verified in the simulator: long-press **Remind** on a text message and on a
  video, quick picks and DatePicker in the sheet, notification permission, badge under the
  message, schedule persisted in SwiftData, local notification delivered both foreground and with
  the app terminated, and tapping the banner opened the right thread, scrolled to and highlighted
  the message (including cold launch). Badge edit/remove UI and notification cancel on delete were
  exercised in code paths; test rescheduling/removal and actual delivery timing on device.
- **To-do `--` shorthand** was verified in the simulator: typing `-- item` lines with the
  software keyboard (Return adds a new line, arrow sends), sending as a checklist bubble, tapping
  items to strike/undo, state surviving relaunch, rendering in Glass and themed conversations,
  long-press delete, and a v6 export/restore round-trip after deleting the conversation that
  restored its Pink theme and checked item. A physical-iPhone test exposed that iOS Smart
  Punctuation turns typed `--` into an em dash; the parser now accepts `--`, `—` and `–` at the
  start of each line (verified in the simulator with em-dash item lines). Test messages were
  removed and defaults restored.
- **Link Previews** were verified in the simulator against real HTTPS links (GitHub, Apple):
  sending a link fetched title/description/OG image directly (no proxy) into `Documents/LinkPreviews`,
  rendered the preview card and linkified text, persisted across relaunch, and a v5
  export/restore round-trip restored preview metadata and images. Verify throttled/offline/
  timeout behavior and real dev-site variations on a physical iPhone in TestFlight.
- **Privacy**: the only outbound network code is `Sources/Delivered/Links/LinkPreviewFetcher.swift`
  (HTTPS-only, private/local host rejection, no cookies/cache/credentials, 450 KB HTML /
  2.5 MB image caps); it runs only when Link Previews is on and a sent text contains a safe
  HTTPS link. Turn the toggle off for a fully offline app. App Privacy remains Data Not
  Collected (no developer server, no collection); the policy page discloses direct site
  requests for Link Previews.
- Export format is now **v8** (v1–v7 still restore; retired background/app-theme fields from older files are ignored; v7 added `customThemes` and `themes/` wallpapers, and v8 adds `videos/`, `video`, `videoWidth`, `videoHeight` and `reminderAt`).

- **"A year ago today"** and **in-app lock** are intentionally not in v1 (use iOS's long-press →
  Require Face ID).
