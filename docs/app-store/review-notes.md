# App Review notes — Delivered

Copy this into App Store Connect → App Review Information → Notes.

---

Delivered needs no account or sign-in. All data stays on the device; there are no Delivered
servers, analytics, ads, or purchases. The only network feature is optional Link Previews
(Settings → Links, on by default): when you send an HTTPS link, the app requests that page and
its OpenGraph image directly from the linked website using an ephemeral, cookie-free URLSession
request (HTTPS only, private/local hosts refused), and stores the title, description and image
on the device with the message. Nothing is sent to the developer or any proxy. Turning Link
Previews off makes no network requests and leaves links as plain text. Custom fonts are
bundled in the app under the SIL Open Font License; no fonts are downloaded.

How to test:

1. Launch the app. On the first screen you can create a person by tapping “Who do you want to
   talk to?” (or the floating + button). A name is required. In the New Person sheet, enter the
   name above the Photo/Emoji toggle; choose a photo, or pick any emoji from the emoji keyboard
   with a background color (Contacts-style); leave it on an empty photo to keep their initials.
   For themes, open the gear (Settings) → **Theme**. **Presets** includes Glass (the default iOS
   glass look), Snowfall, Midnight, Aurora, Rain, Linen, Blush, Sunset and Graphite; tap one to
   apply it across the app. **+** opens the New Theme sheet (live full-sheet preview) where you
   choose Name, Font (system designs plus bundled Lora, Playfair Display, DM Sans and Caveat),
   Bubble Color and Background (Looks — Default plus Snowfall, Starfield, Aurora, Rain; Color —
   Hue, Gradient Flat → Rich, Light ↔ Dark, Match Avatar; Photo — photo picker with Dim/Blur).
   **Create** saves it under My Themes and applies it; custom cards have a pencil to edit or
   delete. Live backgrounds are drawn locally with Canvas at up to 60 fps and respect Reduce
   Motion. Themes are stored only on this device.
2. Open the thread and tap the microphone button to record a voice memo. The first time, iOS asks
   for microphone permission. Tap the stop button to finish; the memo appears as a bubble.
3. Tap play on a bubble to listen to a voice memo; tap again to pause, or tap/drag the waveform
   to scrub. Transcripts are expanded by default; tap the chevron on a memo to collapse or expand
   its transcript. (On-device transcription uses Apple's Speech framework and is available on
   supported devices; while transcribing, the panel shows an animated three-dot indicator, and
   a recording with no recognized speech says “No audio detected.” If transcription isn't
   available the panel says “No transcript yet.”)
4. Type in the message field (native iOS keyboard) and tap the arrow inside the field to send
   a message. If the text contains an HTTPS link and Link Previews is on (Settings → Links), the
   app fetches that page's title, description and OpenGraph image directly from the site and
   shows a tappable preview card under the bubble; URLs in the text are tappable too. No
   permission prompt is needed for this. Toggle Link Previews off to send links as plain text
   with no network requests.
5. Tap + beside the message field to attach a photo:
   - Photos opens the system photo picker (no photo-library permission, only the items selected
     are shared). Tap photos, then Open/Add; thumbnails appear above the composer and the blue
     arrow sends them.
   - Take Photo uses the system camera (on devices with a camera; iOS asks for camera permission
     the first time). Camera photos keep their portrait/landscape orientation.
   - Choose File opens the system file picker for image files.
   Tap the small × on a thumbnail to remove it before sending. Up to 5 photos at a time.
   Tapping a sent photo opens a full-screen viewer with pinch-to-zoom, double-tap zoom, drag
   to pan, and swipe down to dismiss.
6. Tapping the gray voice-memo bars inside the message field starts recording; a live waveform,
   timer, cancel (×) and red stop button appear inside the same capsule. Cancel discards; stop
   saves. Calls/Siri/locking/backgrounding stop and save a partial memo labeled “Interrupted”.
7. Tap the gear (Settings) at the top right of the main screen → Export Everything to create a
   zip backup via the system share sheet (includes audio, transcripts, messages, photos,
   avatars, themes, link previews and their images); Restore from Export brings it back. The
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
    short placeholder); Delete asks for confirmation before removing the selected items. Select
    All / Deselect All and Done are in the bar.

There is no server-side content, no user-generated content shared with others, and no way to
contact or message other users. Photos, microphone audio and camera captures are processed
entirely on device; the app has no networking code.

---
