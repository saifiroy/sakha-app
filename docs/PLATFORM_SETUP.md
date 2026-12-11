# Android and iOS setup notes

This prototype currently requests **foreground location only when SOS is opened**. It does not request microphone or camera access.

## Android

After running `flutter create sakha`, open `android/app/src/main/AndroidManifest.xml`. Add these permission elements as direct children of the `<manifest>` element, above `<application>`:

```xml
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
```

Do not add background location permissions for this prototype; background journey tracking is not implemented. Keep the generated `<application>` and `<activity>` configuration intact. Then run `flutter pub get` and `flutter run`.

## iOS

After `flutter create sakha`, open `ios/Runner/Info.plist`. Add this key/value inside the top-level `<dict>`:

```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>Sakha uses your location when you open SOS so you can include your current position in an emergency message.</string>
```

The current code requests location only after the SOS screen opens. It does not require the always-location capability.

To compile or sign the iOS app, use a Mac with Xcode installed and configured. Flutter's official instructions: https://docs.flutter.dev/platform-integration/ios/setup

## Before any store release

Review each requested permission and remove anything unnecessary. Explain why each permission is required in user-facing language. Test permission-denied, location-disabled, no-network, low-battery, and app-background cases. The app presently does not implement continuous microphone/camera access or background notifications.
