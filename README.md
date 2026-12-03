
# TMPlay

TMPlay is a native iOS player for audio files you choose on your device. It keeps songs, playlists, artwork, and playback controls together in one library.

## Features

- Import MP3 and other supported audio files from the Files picker.
- Play full tracks from your imported files.
- Create playlists and organize your library.
- Drag songs to reorder them in the library and playlists.
- Show artwork embedded in a music file; when it is missing, look up artwork by song title and artist when available.
- Show song details and artwork in the app and Apple's native Now Playing controls.

This version plays music you add to TMPlay. It does not import Spotify or YouTube playlists or download music.

## Download

[Download TMPlay 1.0.0 IPA](https://github.com/tima0890123-glitch/tmplay/releases/download/v1.0.0/TMPlay.ipa)

Installing an IPA may require signing and device provisioning. If it cannot be installed on your device, open the Xcode project below and build it with your own signing team.

## Build from source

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

## Copyright

All rights reserved. See [LICENSE](./LICENSE).
