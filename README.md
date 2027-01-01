# UVS Flutter UI Prototype

This ZIP includes `lib/`, `assets/`, `android/` and `ios/` folders.

It is an offline interactive UI prototype, not a production messenger. Chat messages are only stored in memory. No backend, authentication, live calls or notifications.

## Setup
Install Flutter and Android SDK (Android) or Flutter and Xcode on macOS (iOS). From the project root:

```sh
flutter create --platforms=android,ios --project-name uvs_premium_messaging .
flutter pub get
flutter analyze
flutter run
```

`flutter create ... .` is recommended to normalize the hand-created native scaffolds to your installed Flutter SDK version. It may update platform files. iOS signing requires Apple configuration. Build has not been validated here because Flutter/Xcode are unavailable.
