# App Review notes — Delivered

Copy this into App Store Connect → App Review Information → Notes.

---

Delivered needs no account or sign-in. All data stays on the device and the app contains no
networking code, analytics, ads, or purchases.

How to test:

1. Launch the app. On the first screen you can create a person by tapping “Who do you want to
   talk to?” (or the + button). A name is required; a photo is optional.
2. Open the thread and tap the microphone button to record a voice memo. The first time, iOS asks
   for microphone permission. Tap the stop button to finish; the memo appears as a bubble.
3. Tap play on a bubble to listen to a voice memo. Tap the duration/chevron on the bubble to
   show or hide the transcript. (On-device transcription uses Apple’s Speech framework and is
   available on supported devices; if it isn’t available the panel says “No transcript yet.”)
4. Type in the message field (native iOS keyboard) and tap the blue arrow to send a message.
5. Tap + beside the message field to attach a photo or GIF:
   - Photos opens the system photo picker (photos and animated GIFs; no photo-library permission,
     only the items selected are shared). Tap photos, then Open/Add; thumbnails appear above the
     composer and the blue arrow sends them. GIFs from Photos keep animating.
   - Take Photo uses the system camera (on devices with a camera; iOS asks for camera permission
     the first time).
   - Choose File opens the system file picker for image files.
   Tap the small × on a thumbnail to remove it before sending. Up to 5 photos/GIFs at a time.
6. Tap ⋯ (top right) → Export Everything to create a zip backup via the system share sheet
   (includes audio, transcripts, messages, photos and GIFs); Restore from Export brings it back.
7. Search at the top of the main screen finds words in transcripts, typed messages, names, and
   dates (for example “December 23”).
8. Long-press a person or a bubble to see delete and pin options. Deletions ask for confirmation.

There is no server-side content, no user-generated content shared with others, and no way to
contact or message other users. Photos, GIFs, microphone audio and camera captures are processed
entirely on device; the app has no networking code.

---
