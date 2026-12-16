# FamKey

A free iPhone app for a family to share cars: which car is free, who has it, and where each key is.

See `CLAUDE.md` for the full product brief.

## Run it

1. Open `FamKey.xcodeproj` in Xcode (iOS 17+ target, SwiftUI).
2. Choose the **FamKey** scheme and an iPhone simulator, then press **Run**.
3. Without Firebase set up, join with code **DEMO42** to load a sample family with 5 cars,
   or choose **Create Family** to start empty (you become the admin and can add cars in Family → Manage Cars).

Run the tests with **Product → Test** (⌘U).

## Backend: Firebase

The app picks its backend at launch:

| Situation | Backend |
| --- | --- |
| `FamKey/GoogleService-Info.plist` exists | Firebase (shared with the family) |
| Launch argument `-useFirebaseEmulator` | Local Firebase emulator on your Mac |
| No plist, or `-useLocalBackend` | On-device only (`InMemoryBackend`, demo code DEMO42 works) |

### One-time Firebase setup

1. In the [Firebase console](https://console.firebase.google.com) create a project (the free Spark plan is enough).
2. Add an iOS app with bundle ID `com.kirtanvasani.FamKey` and download `GoogleService-Info.plist`
   into the `FamKey/` folder. It is in `.gitignore`; don't commit it.
3. **Build → Authentication → Sign-in method**: enable **Google**, **Email/Password**, **Anonymous**
   and **Phone** (Phone is only for the phone sign-in kept for later; see below).
   After enabling Google, download `GoogleService-Info.plist` again: it then contains `CLIENT_ID`.
   Its `REVERSED_CLIENT_ID` must be listed as a URL scheme in `FamKey-Info.plist`, so Google can return to the app.
   Sending real SMS may need the project on the Blaze (pay as you go) plan. For testing without SMS, add
   numbers with fixed codes under **Phone → Phone numbers for testing**.
4. **Build → Firestore Database**: create the database (production mode, a region near you, e.g. `asia-south1`).
5. Upload the security rules (they decide who may read and write what). `.firebaserc` names the real
   project `prod` (`famkey-ios-app`); the default stays the emulator's `demo-famkey`.
   Run `firebase login` once, then `firebase deploy --only firestore --project prod`.
6. In Xcode → FamKey target → Signing & Capabilities, pick your Team. A free Personal Team works:
   the app uses no capabilities that need the paid program.
7. If you use a different Firebase project, update the URL scheme in `FamKey-Info.plist`:
   `app-` plus `GOOGLE_APP_ID` from `GoogleService-Info.plist` with `:` replaced by `-`.

### Accounts

People sign in with **Google** or **email and password** (both free, no SMS). Each Google account or email
has its own FamKey account, so it opens its own family on any iPhone. "Forgot password" sends a free reset
email from Firebase. Someone already in a family without either can add one from Profile → Account, which
keeps their family. The phone-number sign-in below is still in the code,
ready for when paid SMS is set up, but the first screen only offers Google.

Every phone starts with an anonymous Firebase account. Signing in with a phone number and SMS code is the
first onboarding step (it can be skipped only against the emulator). It ties that account to the number, so
after a reinstall or on a new iPhone, signing in with the same number goes straight back to their family.
Without push notifications, Firebase checks the app with a short reCAPTCHA web page before sending the SMS.
`users/{uid}` stores which family an account belongs to for this. People who joined before signing in
can do it from Family → Account.

**Until SMS is set up** (`FirebaseSetup.usesOTPBypass = true`), the code is always `0000` and no SMS is sent.
Each phone number still gets its own Firebase account, made with Email/Password behind the scenes
(`919876543210@phone.famkey.invalid`; no email is sent). So your number opens your family, and any other
number is offered Join or Create. Anyone can type any number, so this is for family testing only.
When SMS works, set `usesOTPBypass` to `false`: the first real sign-in for each number moves its account
onto the phone number and removes the password, so families carry over.

### Offline

Firestore keeps a copy of the family's data on the phone, so the screens still show the last state with no
connection. A banner at the top says the phone is offline and since when. Taking, returning, handing off and
booking use transactions (all-or-nothing checks on Google's servers that stop two people taking the same car),
so they need a connection and show "You're offline" instead of being queued.

### Deleting an account

Profile → Delete account (only shown for online families; Apple requires it for App Store apps).
The person must first return any car and leave their keys on a hook. Deleting removes their membership,
their bookings, `users/{uid}` and the Firebase sign-in (people signed in with a phone number confirm with a
fresh SMS code). If they are the last member, the whole family
is deleted. After changing `firestore.rules`, deploy again with `firebase deploy --only firestore --project prod`.

### Testing against the emulator (no real project needed)

Needs Java (`brew install openjdk@21`) and the Firebase CLI (`npm install -g firebase-tools`).

```bash
export PATH=/opt/homebrew/opt/openjdk@21/bin:$PATH
firebase emulators:exec --only auth,firestore "TEST_RUNNER_FAMKEY_EMULATOR=1 xcodebuild test -project FamKey.xcodeproj -scheme FamKey -destination 'platform=iOS Simulator,name=iPhone 17'"
```

To click around: `firebase emulators:start --only auth,firestore`, then run the app with the
`-useFirebaseEmulator` launch argument (Edit Scheme → Run → Arguments). Two simulators can act as two family members.

## Project layout

| Folder | What's in it |
| --- | --- |
| `FamKey/Models` | Data model from CLAUDE.md (Household, Member, Car, CarKey, Trip, Reservation) |
| `FamKey/Domain` | Pure rules with no UI: taking/returning, key hand-off, double-booking, list summaries |
| `FamKey/Services/Protocols` | `CarRepository`, `KeyRepository`, `TripRepository`, `ReservationRepository`, `HouseholdRepository` |
| `FamKey/Services/Local` | `InMemoryBackend`, the on-device backend for demos and previews |
| `FamKey/Services/Firebase` | `FirestoreBackend` (transactions for take/return/hand-off/reserve) |
| `firestore.rules` | Who may read and change what in Firestore |
| `FamKey/Features` | SwiftUI screens and their ViewModels |
| `FamKey/Preview` | Preview data, including a failing backend for error states |
| `FamKeyTests` | Swift Testing unit tests |

The Xcode project uses folder-synced groups: any file added under `FamKey/` or `FamKeyTests/` is picked up automatically.

## Sharing with the family through AppBox (ad hoc)

Ad hoc builds only install on iPhones registered in your Apple Developer account, so this needs the paid
($99/year) Apple Developer Program.

1. Collect each family iPhone's UDID (AppBox or https://get.udid.io can help) and add them under
   Certificates, Identifiers & Profiles → Devices.
2. In Xcode → FamKey target → Signing & Capabilities, select your Team. Change the bundle ID if
   `com.kirtanvasani.FamKey` is taken.
3. Choose **Any iOS Device (arm64)**, then **Product → Archive**.
4. In the Organizer, **Distribute App → Release Testing (Ad Hoc)** and export the `.ipa`.
5. Drag the `.ipa` into AppBox and share the link. Rebuild and re-upload when you add a new device.

Include `GoogleService-Info.plist` in the archive so family phones share data.
