# Sakha — Personal Safety & Live Sharing

Sakha is a Flutter Android application project focused on personal safety, account-based information, and temporary live-location sharing.

## Technology Stack

- Flutter and Dart
- Firebase Authentication
- Cloud Firestore
- Google Sign-In
- Geolocator
- Flutter Map and LatLong2

## Features and Integrations

- Firebase Authentication and Google Sign-In integration.
- User-scoped profile and journey data in Cloud Firestore.
- Location access using Geolocator.
- Map interface using Flutter Map.
- Temporary live-location sharing with expiring links.
- Sharing and external-link support.
- Android SMS and phone-call integration.

These integrations require appropriate Firebase and Android configuration. Emergency communication behavior must be tested before real-world use.

## Getting Started

1. Install Flutter and the Android development tools.
2. Clone this repository.
3. Configure a Firebase Android application.
4. Add your local Firebase configuration file at `android/app/google-services.json`.
5. Configure `lib/firebase_options.dart` for your Firebase project.
6. Run these commands:

```bash
flutter pub get
flutter run
```

## Firebase Configuration

The Firebase Android configuration file is excluded from this repository. Never commit service-account credentials, private keys, or Android signing keys.

Firestore security rules are provided in `firestore.rules`.

## Project Status

Sakha is an active development project. Review Firebase rules, permissions, and emergency communication behavior before deployment.

Sakha is not a replacement for emergency services.
