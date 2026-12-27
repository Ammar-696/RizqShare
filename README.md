# RizqShare
Mobile Computing • BSIT • Flutter and Dart

A small food rescue app for an Android classroom demo. Emerald and Mint Material 3, Provider for app state, simple Dart models and screen files. Local, Firebase Spark and optional Cloud Functions modes share the same screens. For the connected Android project use Firebase Spark.

## Final Android build

For the Firebase version, open the folder containing pubspec.yaml and choose RizqShare Firebase Spark in VS Code. The Android package is com.example.rizqshare. Restore your own android/app/google-services.json before building from the source archive. This workspace already has the file. Keep it out of public repositories.

    flutter pub get
    flutter run --dart-define=SPARK=true
    flutter build apk --debug --dart-define=SPARK=true

The universal APK is generated at build/app/outputs/flutter-apk/app-debug.apk. Windows Application Control blocked the Flutter release compiler on the build machine. The supplied APK is a debug build for classroom installation. Use a separate production signing key before publishing. Select Donor or Recipient before signing in. One Spark account supports both modes. On later launches, choose a mode to continue with the saved session. Tap the mode in the top bar or Switch role in Profile to change modes. Sign out explicitly to change accounts. Favorites and appearance preferences stay on this device.

## Run locally on Windows
Use Flutter 3.50.0 (Dart 3.14), JDK 17 and Android Studio with the Android SDK and command-line tools. The project includes a Gradle 9.5.0 wrapper. Keep Flutter outside OneDrive to avoid build cache locks. Open the folder containing pubspec.yaml in VS Code. Start an Android emulator and run these commands in Terminal.

    flutter doctor
    flutter pub get
    flutter analyze
    flutter test
    flutter run

If Windows blocks flutter_tester.exe, run the same workflow tests and a startup check on the emulator. Use the device ID shown by `flutter devices`.

    flutter test integration_test/demo_test.dart -d emulator-5554

If necessary use flutter doctor --android-licenses and install any missing SDK platforms shown by Gradle. First build needs internet. For a class install use flutter build apk --debug and copy build/app/outputs/flutter-apk/app-debug.apk to your Android device. This is a development build.

## Two-minute walkthrough in local mode
1. Select Donor. Tap Donate. Add a meal, description including allergens, positive servings and a public pickup point. Select tags and deadline. A photo is optional. Post it.
2. Open Activity and select the new listing to edit. Delete a separate test listing to demonstrate CRUD.
3. In Profile choose Switch role. Select Recipient. Search by name, use the filters or open Map. Tap a listing and claim. Read the four-digit PIN. Activity also shows your claimed listing.
4. Switch back to Donor. Open Activity, Active, then enter the PIN. Try 0000 first to demonstrate validation. Confirm with the correct PIN. Check Completed and the meal counter on both profiles.

Demo accounts are local role switches without passwords. Listings, demo photos and PINs are saved on the device using SharedPreferences. Use small test images and fictional data. Clear app storage to restore sample meals after they expire. Example distances start in Islamabad. Enter a pickup address or select GPS. The Map tab displays pickup pins on OpenStreetMap when no Google Maps key is configured. Tap a pin to open the listing. Time remaining refreshes every 15 seconds. Filters are stored per device. If a search is empty clear the filters, update location and check deadlines.

## Firebase Spark for Android

Register com.example.rizqshare and put google-services.json in android/app. Enable Email/Password and create the default Firestore database. Publish firestore.spark.rules in the Firestore Rules tab of your dedicated project. The following CLI command replaces its active Firestore rules, so review existing rules first.

    firebase deploy --config firebase.spark.json --only firestore:rules --project rizqshare-de202
    flutter run --dart-define=SPARK=true

In VS Code choose **RizqShare Firebase Spark**. Plain flutter run keeps the local workflow. Accounts and listings are separate from the local data. Use two accounts to test a handoff because members cannot claim their own listings. New profiles store Member. Existing Donor and Recipient profiles work in both modes without migration. Listings and photos are visible to signed-in users. Use public pickup addresses. Spark stores photos up to 300 KB in listing documents, so large feeds can consume quota quickly. Address lookup uses the device geocoder. Scheduled reminders and server push alerts require the Functions configuration below. Four-digit pickup codes are suitable for classroom exercises. A production service should limit incorrect attempts on a trusted backend.

For local tests, start Auth and Firestore with the Firebase CLI and a compatible Java runtime, then run the Android test in a second terminal. This uses Android emulator host alias 10.0.2.2.

    firebase emulators:start --config firebase.spark.json --only "auth,firestore" --project rizqshare-de202
    flutter test integration_test/spark_test.dart --dart-define=SPARK=true -d emulator-5554

The separate rules test uses the Firestore emulator on port 8188 and the demo-rizqshare namespace. Install firebase and @firebase/rules-unit-testing for Node, then run node test/spark_rules.cjs.

## Android Cloud Functions setup (alternative backend)
Use your own Firebase project. No passwords, service accounts or working API keys are bundled. Check pricing and quotas before enabling paid services. The Functions, scheduler, Storage and Google Maps configuration can require billing. Do not deploy rules over an unrelated existing project.

1. Register Android application com.example.rizqshare in Firebase. Put google-services.json inside android/app. Enable Email/Password sign-in, Firestore, Storage and Cloud Messaging. Use a device with Play Services.
2. Install Node 22 and Firebase CLI. Run firebase login. In the project root run npm install --prefix functions. Enable Geocoding API. Create functions/.env containing GEOCODING_KEY=your_server_key. Restrict this key to Geocoding, keep it on the server and set a quota. For public deployment move it to Secret Manager.
3. From the root run firebase deploy --project YOUR_PROJECT_ID --only functions,firestore:rules,storage. Functions use the default us-central1 region. Client writes go through the operate callable. Private PINs stay in a separate collection. Use the supplied rules together with the functions.
4. For Google Maps, enable Maps SDK for Android. Create an Android-restricted key for the package and signing SHA-1, then add MAPS_API_KEY=your_android_key to android/local.properties. Get signing details with gradlew.bat signingReport from android after your first build. Stop and rebuild.
5. Run flutter run --dart-define=CLOUD=true. Android automatically selects Google Maps when the key is present, including in local mode. For an APK use the same flags with flutter build apk --debug. The default build always uses demo mode.
6. Register one donor and two recipients. Use separate devices for simultaneous sessions. Recipient Profile must save current location for nearby alerts. Grant notifications. A new post within 10 km triggers an alert. A claim alerts the donor. A scheduled function checks every minute for deadlines within 30 minutes. Foreground alerts use snackbars. One push token is stored per account.
7. Optional administrator: register a dedicated account, then manually set its users document role to Admin in Firebase Console. Sign in again. Review feedback and mark charities verified in Profile after independent checking. Remove inappropriate listings through Activity. Users cannot self-assign Admin. Verification is an administrative flag, not a requirement for all recipients.

## Architecture and optional Functions backend limitations
- lib/main.dart starts the app. lib/widgets/ui.dart contains shared styling and components. lib/screens holds login, dashboard, filters, activity, editor, details, map and profile. lib/models/food.dart computes availability. lib/services/store.dart manages the shared state. lib/services/spark_store.dart implements direct Firestore operations. functions/index.js implements the cloud operations.
- In the optional Functions backend, users/{uid} stores profile, role, optional notification location and token. foods/{id} stores listing details, coordinates, photo link, owner, recipient, timestamps and status. Claims are fields on the listing. pins/{id} holds the PIN and retry limit. feedback contains submitted notes. Photos use Storage under photos/{uid}. Removed photos require separate storage cleanup.
- Available → Claimed → Completed. An unfinished listing expires at its pickup deadline. In Functions mode the cloud transaction decides who wins a simultaneous claim. In Functions mode five wrong PINs trigger a five-minute cooldown. Completed listings count servings toward both users' impact.
- The feed loads the collection for a small semester demonstration. All signed-in users can read listing data, including pickup coordinates. Only publish public meeting locations. Photos with download URLs can be shared. The donor supplies freshness and allergy information. The app cannot verify food safety.
- No payments, delivery hiring, live courier tracking or AI food scanning. Android is the primary target. iOS needs macOS, signing and separate Firebase, APNs and Google Maps configuration before a cloud build.
- Course submission also requires your instructor-approved proposal, report, real screenshots, presentation, live demonstration and individual viva. Use your own run results.

## Credits
Flutter Material icons and Flutter platform templates from the Flutter SDK. Packages and licenses are listed in pubspec.yaml and on https://pub.dev/packages/ followed by the package name. Firebase Authentication, Firestore, Storage, Functions, Messaging, Google Maps and Geocoding are Google services. Preserve their attribution and respect service quotas.

## Version 1.1.0

The pickup address has a Get directions button. A confirmed handoff opens a receipt showing the meal and serving count. Profile includes About RizqShare. When Firestore serves a cached feed, the app shows a warning and Retry action. Reconnect before posting or changing a pickup. A connection interrupted during an operation can delay confirmation. Check Activity before repeating the action.

## Updated classroom build

Install the same updated Spark build on both phones and publish the matching firestore.spark.rules before testing. Legacy Recipient clients can still reserve without a timestamp, but contact sharing requires the updated app. The optional Functions configuration needs the updated functions/index.js deployed separately.

- Tap the sort icon on Home to order meals by newest, nearest or earliest deadline. Nearest uses the demo location or requests GPS.
- The bell shows current pickup activity and reminders in the final 30 minutes. Read markers and profile pictures stay on this device per account. The bell reflects current listings, so a cancelled claim disappears. Spark does not send background alerts.
- Save a phone number in Profile. During an active claim, each person can explicitly share their number and open the dialer for the other person's shared number. Use fictional numbers for demos. Spark restricts contact reads to the matching reservation. Old contact documents can remain in Firestore after access ends. A number already viewed or copied cannot be recalled.
- Recipients can cancel a current claim in pickup details. The meal reopens and the PIN is removed. Contact sharing requires a reservation created with the updated build.
- Profile shows completed servings by category, completed pickups and current reservations. Feedback goes to administrators in connected modes and stays on-device in local mode.
- Food safety guidance in the editor and pickup details draws on [WHO's Five keys to safer food](https://www.who.int/docs/librariesprovider2/default-document-library/5keys_en.pdf).
