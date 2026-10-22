# SurveyCam

SurveyCam is a Flutter mobile app for capturing proof-based photos and videos with GPS, date, time, notes, and watermark overlays. It is built for field surveys, site inspections, work proof, delivery verification, and location-backed documentation.

## Current Position

SurveyCam includes Google Play Billing with server-verified Pro entitlement. The checked-in default remains free-launch mode; the owner-authorized Play release script explicitly builds secure paid bundles.

Current mode:

- Premium gates remain centralized in `PremiumPolicy`.
- Play subscription: `surveycam_pro`, yearly `annual199` and monthly `monthly25`.
- Annual launch offer: one free year, then the localized annual renewal price.
- Monthly: no trial, India ₹25/month; higher-price markets use a ₹49 conversion anchor.
- Version 2.0.22 (51) is in review for Alpha closed testing, with managed publishing on. Production remains 2.0.21 (50).
- Current validation and release details are recorded in [LOGBOOK.md](LOGBOOK.md).

## Core Features

- Camera capture with overlay watermark
- Video capture with overlay processing
- GPS latitude, longitude, altitude, and address support
- Date and time watermark
- Weather and sensor-based overlay fields where available
- Basic note and extra note handling
- Saved note history for reusable field notes
- Local gallery for captured media
- Project folders for organizing field captures
- PDF proof report export from selected gallery captures
- Custom PDF report title, project name, and photo-wise descriptions
- Local proof manifest and diagnostics support
- Privacy-focused local storage

## Premium-Ready Features

These features are prepared as future SurveyCam Pro candidates:

- Custom company logo
- Saved note templates
- Project folders
- PDF proof reports
- Custom watermark colors, text, and logo
- Tamper-evident proof IDs and verification

PDF proof reports are implemented for the free launch and remain connected to the premium policy so they can become a Pro feature later. During export, users can choose a report template, edit the report title, enter a project name, and add a separate description for each selected photo.

Premium gates are centralized in:

```text
lib/core/monetization/premium_policy.dart
lib/core/monetization/premium_feature.dart
```

The source default uses free launch mode. Secure Play builds disable it explicitly and use the live purchase-verification API; they do not trust local purchase data alone. Complete real-device closed-test purchase/restore QA before promoting the tested AAB to production.

## Project Folders

Project folder code lives in:

```text
lib/features/projects/
```

Users can select an active project from the camera or gallery. New captures are assigned to that active project, and the gallery can filter media by project.

## Privacy

SurveyCam is designed around local-first storage. Captures, notes, project assignments, and proof information remain on the device unless the user manually shares or exports them.

## Built With

- Flutter
- Dart
- Camera plugins
- GPS/location services
- Local device storage
- Riverpod state management

## Development

Install dependencies:

```bash
flutter pub get
```

Run static analysis:

```bash
flutter analyze
```

Run tests:

```bash
flutter test
```

## Next release steps

1. After Google review, publish the approved Alpha changes; managed publishing is on.
2. Test monthly/yearly checkout, purchase, restore, cancellation and expiry with Play license testers.
3. Complete real-device camera, video, gallery and PDF checks.
4. Promote the exact tested AAB to production after closed-test QA passes.
