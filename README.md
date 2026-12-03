# PinLab — Location Testing & GPX Routes

A LocationLab-style location-testing tool, built as one Flutter codebase
for Android + iOS. Framing is deliberately **developer / QA testing only**:
test location scenarios on your own test device, with your own test accounts.
Stop and restore your real location before navigation, location sharing or
emergency use.

## What it does (v0.1 scaffold)
- Map tap / search / exact coordinates to pick a test location
- Free tier: 3 successful location settings per local day; Pro = unlimited
  (store subscription wiring is a TODO in `lib/main.dart`)
- GPX import + plain-text coordinates (`lib/services/gpx.dart`)
- Favourites / saved routes (next screen after the map)
- Android: real mock location via the OS test provider
  (`android/.../MainActivity.kt`, `ACCESS_MOCK_LOCATION`)
- iOS: **no in-app system spoofing is possible from the App Store sandbox.**
  The iOS build uses Apple's developer location-simulation workflow:
  Developer Mode + pairing (LL Pair-style pairing file on iOS 27+, or
  USB + Setup Assistant on iOS 26). See `docs/ios-pairing.md`.
  The app must be honest about this in its store listing, or Apple
  will reject it under guideline 1.1.6 (fake location trackers).

## Local storage (SQLite, on-device only)
- File `pinlab.db`, one SQLite database, no server, nothing uploaded.
- `favorites` — named test locations, saved from the map screen
  ("Save favourite") and reopened from "Saved / History".
- `routes` + `route_points` — named GPX / coordinate routes, points kept
  in order; deleting a route deletes its points.
- `history` — every successful test-location session, closed with an end
  time when the user restores their real location.
- The free daily quota (3/day) stays in SharedPreferences
  (`lib/services/quota_service.dart`): it is two counters, not a record
  the user browses.
- Code: `lib/services/local_database.dart`, models in
  `lib/models/saved_location.dart`, tests in `test/local_database_test.dart`
  (run on desktop via `sqflite_common_ffi` with an in-memory database).

## Material migration (Flutter 3.50)
- `package:flutter/material.dart` is deprecated in Flutter 3.50; the app
  now imports `package:material_ui/material_ui.dart` (`material_ui` 1.12.0,
  migrated with `dart fix --apply --code=migrate_design_widgets`).
  Minimum Flutter is now 3.47, CI uses 3.50.x.
- `flutter_map` 7.0.2 and other deps still use the old in-SDK Material
  library internally. No `MaterialUiCompatibilityBridge` is added: the
  current screen only uses `TileLayer` + `MarkerLayer`, which do not read
  the old `Theme`. If a future screen uses a legacy package widget that
  reads `Theme.of` / `MaterialLocalizations`, either upgrade that package
  (e.g. `flutter_map` 8.x) or wrap that subtree in the bridge.

## Build locally
```sh
flutter pub get
flutter analyze && flutter test
flutter run                     # Android device / emulator
flutter build appbundle --release
flutter build ipa --release     # needs a Mac + Xcode
```

## Automated publishing — fastlane + GitHub Actions
- Tag a release: `git tag v0.1.0 && git push --tags`
- `.github/workflows/release.yml` builds Android AAB + iOS IPA,
  uploads Android to Google Play **internal** track.
- iOS TestFlight upload (`fastlane ios beta`) is wired in `fastlane/Fastfile`
  but stays commented out in CI until the App Store Connect API key is added.
- **No secrets in git.** Required CI secrets:
  - `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` (Play Console service account)
  - `APP_STORE_CONNECT_API_KEY_ID`, `APP_STORE_CONNECT_API_ISSUER_ID`,
    `APP_STORE_CONNECT_API_KEY` (App Store Connect API key, .p8 contents)

## Accounts / costs (owner pays, nothing auto-charged here)
- Google Play Console: ~$25 one-time
- Apple Developer Program: ~$99/year
- Both are needed before *any* store upload can run. Do not pay until
  the Android build is verified working.

## Store risk, honestly
- Android: mock-location apps are permitted for development/testing;
  games / banking / ride apps may still detect mock locations and ban accounts.
- iOS: Apple guideline 1.1.6 rejects fake location trackers. LocationLab
  got through only as a developer-testing tool on the official simulation
  workflow. A consumer "change your GPS anywhere" listing will be rejected,
  and tricking review can get the developer account expelled.
