# TMPlay

TMPlay is a native iOS music player for organizing and playing audio files stored on the device.

## Features

- Import audio files into a local library.
- Read embedded song artwork and search Apple’s catalog for missing covers.
- Display track metadata and artwork through Apple’s native Now Playing interface.
- Reorder songs in the library and in playlists.
- Create and organize playlists.

## Build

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
