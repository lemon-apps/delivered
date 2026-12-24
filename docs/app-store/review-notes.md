# App Review notes — Delivered

Copy this into App Store Connect → App Review Information → Notes.

---

Delivered needs no account or sign-in. All data stays on the device and the app contains no
networking code, analytics, ads, or purchases.

How to test:

1. Launch the app. On the first screen you can create a person by tapping “Who do you want to
   talk to?” (or the + button). A name is required. Tap “Add Photo or Emoji” to choose a photo,
   an emoji with a background color (Contacts-style), or keep their initials.
2. Open the thread and tap the microphone button to record a voice memo. The first time, iOS asks
   for microphone permission. Tap the stop button to finish; the memo appears as a bubble.
3. Tap play on a bubble to listen to a voice memo; tap again to pause, or tap/drag the waveform
   to scrub. Tap the duration/chevron on the bubble to show or hide the transcript. (On-device
   transcription uses Apple's Speech framework and is available on supported devices; if it
   isn't available the panel says “No transcript yet.”)
4. Type in the message field (native iOS keyboard) and tap the blue arrow inside the field to send
   a message.
5. Tap + beside the message field to attach a photo or GIF:
   - Photos opens the system photo picker (photos and animated GIFs; no photo-library permission,
     only the items selected are shared). Tap photos, then Open/Add; thumbnails appear above the
     composer and the blue arrow sends them. GIFs from Photos keep animating.
   - Take Photo uses the system camera (on devices with a camera; iOS asks for camera permission
     the first time).
   - Choose File opens the system file picker for image files.
   Tap the small × on a thumbnail to remove it before sending. Up to 5 photos/GIFs at a time.
   Tapping a sent photo opens a full-screen viewer with pinch and double-tap zoom; drag to pan.
6. Tapping the gray voice-memo bars inside the message field starts recording; a live waveform,
   timer, cancel (×) and red stop button appear inside the same capsule. Cancel discards; stop
   saves. Calls/Siri/locking/backgrounding stop and save a partial memo labeled “Interrupted”.
7. Tap ⋯ (top right) → Settings → Export Everything to create a zip backup via the system share
   sheet (includes audio, transcripts, messages, photos and avatars); Restore from Export brings
   it back. The Settings sheet also links to Support and Privacy Policy (opens Safari).
8. Search at the top of the main screen finds words in transcripts, typed messages, names, and
   dates (for example “December 23”).
9. Long-press a person or a bubble to see delete and pin options. Deletions ask for confirmation.
   Swipe left on a person to Pin (orange) or Delete (red); a full swipe goes to Delete with
   confirmation.
10. Tap ⋯ → Select Messages to enter selection mode. Tap messages to tick them, then Copy puts
    their typed text and transcripts on the clipboard in chronological order, one per line
    (voice memos without a transcript copy a short placeholder); Delete asks for confirmation
    before removing the selected items. Select All / Deselect All and Done are in the bar.

There is no server-side content, no user-generated content shared with others, and no way to
contact or message other users. Photos, GIFs, microphone audio and camera captures are processed
entirely on device; the app has no networking code.

---
