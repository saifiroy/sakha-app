# Store publishing roadmap (not ready-to-publish yet)

**Founder credit in app:** Zaid Roy · zaidsaifixyz@gmail.com. Use this as a public support contact only if you are ready to receive and respond to app-user enquiries at that address.

This source package is a prototype. Finish and test the real safety workflows before publishing it as a safety service.

## Google Play (Android)

1. Build and test the release version on real devices; use `flutter build appbundle --release` for a Play upload after configuring the release signing key.
2. Create a Play Console developer account: https://play.google.com/console/ . Google's current guidance requires the account owner to be at least 18 and lists a US$25 one-time registration fee; use the official checkout and eligibility rules for your region: https://support.google.com/googleplay/android-developer/answer/6112435/
3. Prepare the app listing, screenshots, category, support contact, privacy policy, age/content declarations and Data safety form. Remember that the developer contact email is public.
4. Explain all microphone, location, camera, notification and background behavior truthfully. Request only permissions the final app truly uses.
5. For personal accounts created after November 13, 2023, Google currently requires at least 12 testers to remain opted in to a closed test for 14 continuous days before applying for production access. Check the live account requirements: https://support.google.com/googleplay/android-developer/answer/14151465
6. Complete any required Android-device verification, resolve testing findings, apply for production access if required, then submit the release for review.

## Apple App Store (iOS)

**You cannot build and sign the final iOS App Store package on a Windows laptop alone.** You need a Mac running Xcode, access to an Apple Developer account, and a compatible iPhone/simulator for testing. Official Flutter setup: https://docs.flutter.dev/platform-integration/ios/setup

1. On a Mac, install Xcode and complete Flutter's iOS setup.
2. Enroll in the Apple Developer Program if you want App Store distribution. The standard membership is US$99/year (local pricing may vary); enrollment requires an Apple Account with two-factor authentication and the legal age of majority in your region. Check Apple's current terms: https://developer.apple.com/help/account/membership/program-enrollment/
3. Open `ios/Runner.xcworkspace` in Xcode. Set a unique Bundle Identifier and select your developer team under Signing & Capabilities.
4. Add only the permission descriptions actually needed by the finished app. Apple requires clear purpose strings for protected resources such as location, microphone and camera: https://developer.apple.com/help/app-review/guideline-reference/5-1-1-purpose-strings
5. Test on real iPhones, including permission denial, low-power mode, app backgrounding, screen lock and connectivity loss.
6. Create the app record in App Store Connect: https://appstoreconnect.apple.com/ . Add app name, description, screenshots, support URL, privacy policy, age rating and privacy disclosures.
7. Build the signed iOS archive with Flutter/Xcode and upload it to App Store Connect. Apple supports upload and TestFlight distribution through its official workflow: https://developer.apple.com/help/app-store-connect/get-started/app-store-connect-workflow
8. Test using TestFlight, complete compliance questions, choose the build, submit to App Review, and address reviewer feedback.

## Age and account ownership

Do not falsify your age or identity to create a developer account. If you are below the required age, ask an eligible parent/guardian or adult to handle account ownership, contracts, identity checks, payments and store submissions, while you continue learning and preparing the project with their permission. Google states the Play Console account owner must be at least 18; Apple requires the legal age of majority in the enrolment region.

## Before publishing Sakha as a safety app

Do not advertise this prototype as capable of always-on listening, automatically contacting every trusted contact, sending alerts to police, continuous background tracking, camera recording, or video calling. Those capabilities are not implemented here. A production launch needs a secure backend, verified contact identities, APNs/FCM notifications, server-side timers, privacy controls and evidence-based reliability tests.
