# Quick Volume

A lightweight Flutter app for Android that adjusts your phone's volume from the screen. It was built for phones whose physical volume buttons are broken or unreliable.

## Features

- Separate controls for **Call, Media, Ringtone, Notification and Alarm** volume
- **+ / −** buttons and sliders that move in 5% steps
- **Live updates** when the volume changes outside the app
- **Quick Settings tile** to open the app from the notification shade
- **Light and black themes**, with your choice saved
- Color-coded cards for each volume type

## Tech Stack

- **Flutter / Dart** for the UI
- **Kotlin** platform channel using Android's `AudioManager`
- `shared_preferences` for saving the theme

## Requirements

- Flutter SDK with Dart 3.11 or later
- Android 7.0 or later

## Getting Started

```bash
git clone https://github.com/BinaraSachithra/quick_sound.git
cd quick_sound
flutter pub get
flutter run
```

To build a release APK:

```bash
flutter build apk --release --split-per-abi
```

The APK files are created in `build/app/outputs/flutter-apk/`. Release signing should be set up before you distribute the app.

## Add the Quick Settings Tile

1. Swipe down twice from the top of the screen.
2. Tap the edit (pencil) icon.
3. Drag the **Volume** tile into your active tiles.

The steps may differ slightly between phones.

## Project Structure

```
lib/main.dart              UI, themes and volume logic
android/app/src/main/
  kotlin/.../MainActivity.kt        Volume control and live updates
  kotlin/.../VolumeTileService.kt   Quick Settings tile
  AndroidManifest.xml               App and tile registration
```

## Known Limitations

- **Android only.**
- Phones have a fixed number of volume levels, so some 5% changes may not change the loudness.
- Ringtone and notification volume are linked on some phones.
- Do Not Disturb may block ringtone changes.
- Call volume cannot be muted, and Bluetooth headset calls may not respond.

## UI

# Black theme
![Black theme](screenshots/dark.jpeg)

# Light theme
![Light theme](screenshots/light.jpeg)

# App Icon
![App Icon](screenshots/App_Icon.jpeg)

## Author

**Binara Sachithra**