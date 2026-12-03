# TMPlay

TMPlay is a music player for audio files you choose on your device.

## Android compatibility — v1.1.0

TMPlay now has an Android-compatible build.

- Import MP3 and other supported audio files with Android's file picker.
- Play full imported tracks.
- Reorder songs by dragging them.
- Use embedded song artwork, with artwork lookup by song title and artist when it is missing.
- Designed for Android 8.0 and later.

[Download TMPlay for Android (APK)](https://raw.githubusercontent.com/tima0890123-glitch/tmplay/main/downloads/TMPlay-Android-v1.1.0.apk)

This is a debug-signed APK, not a Play Store release. Android may ask you to allow installation from the app you used to download it.

## iOS

The iOS app imports audio files from Files, plays full tracks, organizes songs and playlists, and shows artwork in the app and Apple's native Now Playing controls.

[Download TMPlay 1.0.0 for iOS (IPA)](https://github.com/tima0890123-glitch/tmplay/releases/download/v1.0.0/TMPlay.ipa)

Installing an IPA may require signing and device provisioning. You can also build from the Xcode project below with your own signing team.

## Build the iOS app from source

Open `Untitled Project.xcodeproj` in Xcode and choose the `MyApp` scheme. The project targets iOS 18 and later.

For a simulator build from Terminal:

```sh
xcodebuild -project "Untitled Project.xcodeproj" \
  -scheme MyApp \
  -sdk iphonesimulator \
  -configuration Debug \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO build
```

This version plays music you add to TMPlay. It does not import Spotify or YouTube playlists or download music.

## Copyright

All rights reserved. See [LICENSE](./LICENSE).
