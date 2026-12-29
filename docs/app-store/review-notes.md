# App Review notes — Delivered

Copy this into App Store Connect → App Review Information → Notes.

---

Delivered needs no account or sign-in. All data stays on the device; there are no Delivered
servers, analytics, ads, or purchases. Reminders are local notifications scheduled on the device
with Apple's UserNotifications framework; no push server is used. The only network feature is optional Link Previews
(Settings → Links, on by default): when you send an HTTPS link, the app requests that page and
its OpenGraph image directly from the linked website using an ephemeral, cookie-free URLSession
request (HTTPS only, private/local hosts refused), and stores the title, description and image
on the device with the message. Nothing is sent to the developer or any proxy. Turning Link
Previews off makes no network requests and leaves links as plain text. Theme fonts and
wallpapers are bundled in the app (fonts under the SIL Open Font License); themes are local
presets, and the app does not fetch Nostr events, relays, or fonts.

How to test:

1. Launch the app. On the first screen you can create a person by tapping “Who do you want to
   talk to?” (or the floating + button). A name is required. In the New Person sheet, enter the
   name above the Photo/Emoji toggle; choose a photo, or pick any emoji from the emoji keyboard
   with a background color (Contacts-style); leave it on an empty photo to keep their initials.
   Themes are per conversation: open a thread and tap the avatar/name at the top to open Edit
   Person → **Theme**. The live picker offers **Glass** (the default iOS 26 glass look) plus
   twelve presets ported from Ditto: The Quest, MS Paint, Kawaii, Pink, Sky, Motherboard, Ocean,
   Galaxy, Forest, Clear Sky Vibes, Quiet Horizon, and Silent Torii. Each theme sets the font
   (Inter, Comfortaa, Cherry Bomb One, Silkscreen, Nunito, Courier Prime, DM Sans, Merriweather,
   or Lora — all bundled), bubble color, text color, and full-bleed wallpaper. Tap a theme to
   preview it live and Done; Save writes it to that conversation only. Home, Settings, and other
   threads stay Glass. Tap **+ New** in the picker to build a **custom theme** with the same
   effects: a name, any bundled font, Background/Text/Bubbles color pickers, and a wallpaper
   (None, a bundled scene, or a photo from the library with a Wallpaper wash slider). The
   builder previews live; Create saves it right after Glass in the picker, where its pencil
   edits or deletes it. Deleting a custom theme returns conversations using it to Glass. Custom
   themes, their photo wallpapers, and all selections stay on this device and travel in Export
   Everything. Nothing is fetched; no events, relays, or downloads are involved.
2. Open the thread and tap the microphone button to record a voice memo. The first time, iOS asks
   for microphone permission. Tap the stop button to finish; the memo appears as a bubble. While
   recording, the screen is kept awake so auto-lock doesn't interrupt the memo; if AirPods or a
   Bluetooth headset are connected, their mic is used. Tap the camera button next to the
   microphone (or + → Camera) to open the standard system camera with Photo and Video modes; a
   recorded video comes back to the composer tray and sends as a tappable video bubble that plays
   full screen and is transcribed on-device with the same transcript panel as voice memos.
   Existing videos can also be picked from Photos.
3. Tap play on a bubble to listen to a voice memo; tap again to pause, or tap/drag the waveform
   to scrub. Transcripts are expanded by default; tap the chevron on a memo to collapse or expand
   its transcript. (On-device transcription uses Apple's Speech framework and is available on
   supported devices; while transcribing, the panel shows an animated three-dot indicator, and
   a recording with no recognized speech says “No audio detected.” If transcription isn't
   available the panel says “No transcript yet.”)
4. Type in the message field (native iOS keyboard). Return adds a new line; tap the arrow
   inside the field to send a message. If the text contains an HTTPS link and Link Previews is on (Settings → Links), the
   app fetches that page's title, description and OpenGraph image directly from the site and
   shows a tappable preview card under the bubble; URLs in the text are tappable too. No
   permission prompt is needed for this. Toggle Link Previews off to send links as plain text
   with no network requests.
5. Tap + beside the message field to attach a photo or video:
   - Photos opens the system photo picker (no photo-library permission, only the items selected
     are shared). Tap photos or videos, then Open/Add; thumbnails appear above the composer and the blue
     arrow sends them.
   - Camera uses the system camera with Photo and Video modes (on devices with a camera; iOS asks
     for camera and, for video, microphone permission the first time). Camera photos keep their
     portrait/landscape orientation.
   - Choose File opens the system file picker for image files.
   Tap the small × on a thumbnail to remove it before sending. Up to 5 photos at a time.
   Tapping a sent photo opens a full-screen viewer with pinch-to-zoom, double-tap zoom, drag
   to pan, and swipe down to dismiss.
6. Tapping the gray voice-memo bars inside the message field starts recording; a live waveform,
   timer, cancel (×) and red stop button appear inside the same capsule. Cancel discards; stop
   saves. Auto-lock is prevented during recording; calls/Siri/backgrounding/manual locking stop
   and save a partial memo labeled “Interrupted”.
7. Tap the gear (Settings) at the top right of the main screen → Export Everything to create a
   zip backup via the system share sheet (includes audio, transcripts, messages, photos,
   avatars, conversation themes, custom themes and their photo wallpapers, checklist state, link
   previews and their images); Restore from Export brings it back. The
   Settings sheet also links to Support, Privacy Policy, and the Source Code on GitHub (opens
   Safari).
8. Search at the top of the main screen finds words in transcripts, typed messages, names, and
   dates (for example “December 23”). Messages in a thread are grouped by day with small centered
   date separators (“Today”, “Yesterday”, or the date).
9. Tap the avatar and name at the top of a thread to edit that person. Long-press a person for
   Edit, Pin, or Delete. Long-press a typed message, a transcript, a voice memo, or a photo for
   Copy, Select, then Delete; every delete asks for confirmation. Swipe left on a person to Pin
   (orange) or Delete (red); a full swipe goes to Delete with confirmation.
10. Long-press a message and choose Select to enter selection mode with that message ticked.
    Tap other messages to tick them, then Copy puts their typed text and transcripts on the
    clipboard in chronological order, one per line (voice memos without a transcript copy a
    short placeholder); Delete asks for confirmation before removing the selected items. Combine
    merges selected text messages into one bubble separated by new lines, or selected voice
    memos into one memo in order with a 0.5 s pause between clips (one kind at a time). Select
    All / Deselect All and Done are in the bar.
11. To-do shorthand: type a message whose non-empty lines each start with `--` (for example
    `-- Water the plants`, Return, `-- Call Mom`) and tap the send arrow. iPhone Smart
    Punctuation may turn `--` into an em dash (`—`) or en dash (`–`) while typing; Delivered
    accepts `--`, `—` and `–` at the start of each line, so the shorthand works with the real
    keyboard. It appears as one checklist bubble. Tap an item to strike it through; tap again
    to undo. The checked state persists across relaunch and travels in Export Everything.

12. Long-press a message, video, voice memo, or photo and choose Remind. Pick a quick time
    (Tonight, Tomorrow, Next week, In 1 year) or any custom date and time, then Set Reminder.
    The first time, iOS asks for notification permission. A small reminder badge appears under
    the message; tap it to edit or remove the reminder. When the local notification fires, tap it
    to open that thread, scroll to that message, and highlight it. Notifications are scheduled
    locally on the device; nothing is sent to a server.

There is no server-side content, no user-generated content shared with others, and no way to
contact or message other users. Photos, microphone audio and camera captures are processed
entirely on device. The only network feature is the optional, user-triggered Link Previews
described above (direct HTTPS requests to the linked website; no Delivered server, proxy,
account, cookies, or analytics).

---
