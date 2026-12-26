# App Review notes — Delivered

Copy this into App Store Connect → App Review Information → Notes.

---

Delivered needs no account or sign-in. All data stays on the device and the app contains no
networking code, analytics, ads, or purchases.

How to test:

1. Launch the app. On the first screen you can create a person by tapping “Who do you want to
   talk to?” (or the floating + button). A name is required. In the New Person sheet, enter the
   name above the Photo/Emoji toggle; choose a photo, or pick any emoji from the emoji keyboard
   with a background color (Contacts-style); leave it on an empty photo to keep their initials.
   Below the avatar controls, tap the **Background** row to give this thread a backdrop — the
   whole edit sheet previews it live. **Looks** holds the standard backdrop plus four live looks
   (Snowfall, Starfield, Aurora, Rain) drawn locally with Canvas; they pause when the app is
   inactive and become still frames with Reduce Motion. **Color** shapes a custom color with one
   Hue slider, a Gradient slider (Flat → Rich), a Light ↔ Dark slider, and Match Avatar.
   **Photo** uses the system photo picker with Dim and Blur sliders. Backgrounds are stored only
   on this device.
2. Open the thread and tap the microphone button to record a voice memo. The first time, iOS asks
   for microphone permission. Tap the stop button to finish; the memo appears as a bubble.
3. Tap play on a bubble to listen to a voice memo; tap again to pause, or tap/drag the waveform
   to scrub. Transcripts are expanded by default; tap the chevron on a memo to collapse or expand
   its transcript. (On-device transcription uses Apple's Speech framework and is available on
   supported devices; while transcribing, the panel shows an animated three-dot indicator, and
   a recording with no recognized speech says “No audio detected.” If transcription isn't
   available the panel says “No transcript yet.”)
4. Type in the message field (native iOS keyboard) and tap the blue arrow inside the field to send
   a message.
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
   avatars and thread backgrounds); Restore from Export brings it back. The Settings sheet also
   links to Support, Privacy Policy, and the Source Code on GitHub (opens Safari).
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
