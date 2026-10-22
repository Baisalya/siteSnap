# SurveyCam Agent Notes

## Product Direction

SurveyCam is a GPS/time/photo proof camera app for field work. The owner has enabled secure Play subscriptions. The checked-in source default remains free-launch mode; the owner-authorized release script builds paid bundles using server verification.

## Current Premium Strategy

- Preserve the free-launch source default unless explicitly instructed otherwise.
- Premium-ready features should be gated through `PremiumPolicy`.
- Google Play Billing, purchase/restore checks and the live entitlement API are implemented. Never enable local-only purchase verification in a promotable release.
- Purchase/subscription status feeds:

```text
lib/core/monetization/premium_policy.dart
```

Set `freeLaunchMode` to `false` only after billing restore/purchase checks are implemented and tested.

As of 8 October 2026, `monthly25` is Active in 175 regions: India ₹25/month,
higher-price markets use ₹49 as the conversion anchor, and other regions ₹25.
Monthly has no trial; customer plan/offer changes use **Charge immediately**.
Keep `annual199` and `launch-1y-free` intact unless the owner requests changes.
Version 2.0.22 (51) is in review for Alpha closed testing with managed publishing
on; production remains 2.0.21 (50). Use `LOGBOOK.md` for current release evidence.
Publish approved Alpha changes and complete real-device QA before promoting the
same tested AAB to production. Do not rebuild solely for promotion.

## Premium Feature Candidates

The current premium feature enum is in:

```text
lib/core/monetization/premium_feature.dart
```

Prepared Pro feature buckets:

- Project folders
- PDF proof reports, currently implemented and free during launch
- Custom company branding/logo/colors
- Saved note templates
- Proof verification/tamper-evident IDs

## Project Folder Implementation

Project folder code lives under:

```text
lib/features/projects/
```

Storage is lightweight and uses `SharedPreferences`:

```text
lib/features/projects/data/project_storage.dart
```

The active project is selected from the camera/gallery UI. Captures are assigned by normalized file path, and the gallery filters files by the active project.

## Save Flow Notes

Project assignment is wired into image/video processing jobs:

```text
lib/core/services/image_processing_job.dart
lib/core/services/video_processing_job.dart
lib/core/services/background_video_task.dart
lib/features/overlay/presentation/overlay_viewmodel.dart
lib/features/camera/presentation/camera_viewmodel.dart
```

If save paths change in future, make sure project assignment follows the final saved file path, not only the temporary capture path.

## PDF Proof Reports

PDF report generation lives in:

```text
lib/core/services/pdf_proof_report_service.dart
```

The gallery selection toolbar exposes PDF export. It supports standard and compact report templates, lets the user edit the report title/project name, collects a separate description for each selected capture, embeds selected photo previews, includes file details, and adds a report proof ID derived from selected file hashes.

The feature is available in free-launch builds and checked through `PremiumFeature.pdfReports`. Secure paid builds use verified Pro/rewarded access through the centralized policy.

## Monetization Release Checklist

1. Preserve existing product/base-plan IDs and granted trial terms.
2. Keep server allowlists aligned with enabled plans/offers; test lifecycle handling.
3. Build secure paid bundles with `tool/build_play_subscription_release.ps1`.
4. Test purchase/restore/cancel/expiry with Play license testers in closed testing.
5. Promote the exact tested artifact to production only after device QA passes.

## Testing Expectations

Before finishing any future change, run:

```text
flutter analyze
flutter test
```

Existing relevant tests:

```text
test/core/services/pdf_proof_report_service_test.dart
test/project_provider_test.dart
test/saved_notes_provider_test.dart
test/gallery_repository_test.dart
```

Add focused tests when changing project assignment, premium gates, gallery filtering, proof IDs, or save processing.

## Implementation Preferences

- Keep app size small.
- Prefer lightweight local storage unless cloud sync is explicitly requested.
- Avoid adding heavy SDKs until needed.
- Keep premium gates centralized instead of scattering hardcoded purchase checks.
- Preserve the free launch behavior unless the owner explicitly asks to enable monetization.
