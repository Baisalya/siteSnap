# SurveyCam logbook

## 26 December 2026 — Alpha 60 published and installed from Google Play

- [Submission 97](https://play.google.com/console/u/0/developers/5460679172245008351/app/4975912241459281854/publishing/submission-activity/97/details)
  was published to closed Alpha at 12:44 IST. Play's pre-launch report
  showed one completed test with zero stability, performance or accessibility
  issues. Production was still 2.0.26 (56).
- Updated the Motorola from 59 to 60 via Google Play. Android reported
  version 2.0.30 (60) with installer com.android.vending. Camera opened.
  The Studio checkout did not show a test card or test order. No order
  was confirmed. No license testing lists were enabled at this check.
- The owner requested production promotion. Keep the same Alpha bundle.
  Purchase, active restore, cancellation and expiry with a Play license
  tester are pending before promotion.

## 26 December 2026 — 2.0.30 (60) sent to closed Alpha

- [Publishing overview](https://play.google.com/console/u/0/developers/5460679172245008351/app/4975912241459281854/publishing)
  confirmed one change sent for review at approximately 10:44 IST. The only
  row was Closed testing - Alpha 60 (2.0.30), Start full rollout. Managed
  publishing remains on. No listing edits, price changes or production
  promotion. Release 59 remains the last confirmed live Alpha.
- The new AAB includes the plan badge and template heading fixes tested on
  the Motorola. Business opens the team tab directly. English and Hindi notes
  accompany the release. Estimated new install size 30.7 MB, down 1.12 KB.
  No phone or tablet exclusions. The rollout preview counted zero targeted
  active installs. Confirm the tester is opted in when checking availability.
- Secure release script with TeamReviews, server verification and local
  purchase verification disabled. File `build/play_releases/SurveyCam-2.0.30-v60.aab`
  has 128,831,815 bytes. SHA-256
  `F0135C748CEDBA4528A95F48B48766CB70E73957F8D27E9F6EE1C07D0EF859D5`.
  Bundletool and signer checks passed. Matched the v59 certificate and
  verified 459 signed entries. Confirmed the new badge strings, capture
  prompts, product IDs and verifier URL in all three native builds.
- Flutter analysis clean. Default 318 passed, 3 skipped. Paid 320 passed,
  1 skipped. On Play-installed v59, Restore Studio found no active Studio
  subscription. The Google Play Studio monthly sheet opened, Back displayed
  Purchase cancelled, and the account remained free. No test card or test
  order indicator appeared. No charge or trial was confirmed.
- After approval, publish the approved Alpha change and verify the same
  v60 artifact from Play. Use license testers to check purchase, active
  restore, Pro replacement, renewal, expiry and refund before production.
  Live account and team data were not changed during these checks.

### Store listing comparison

- In Play Console, Store listings → Visitors and Unique user install clicks,
  grouped by Traffic source. Matched Tuesday/Wednesday pairs for December
  8–9, 15–16 and 22–23. Search visitors were 20, 26 and 14. Search install
  clicks were 17, 24 and 11. Overall visitors were 60, 62 and 31. These are
  short samples. They cannot establish a causal effect of the new copy.
- The separate All device acquisitions report across all sources yielded
  43, 35 and 22 for the same pairs. Latest listing data ended December 23,
  with device data through December 24. Local comparison files are under
  `output/play-store/SurveyCam-2026-12-*.csv`. Compare at least two complete
  weeks with the same weekday mix before changing the listing again.

## 26 December 2026 — Alpha 59 published and Motorola retest

- Play Console showed [submission 96](https://play.google.com/console/u/0/developers/5460679172245008351/app/4975912241459281854/publishing/submission-activity/96/details)
  as Published for closed Alpha and Store Listing. Alpha 59 (2.0.29) was
  available to selected testers from December 22 at 02:38. The English
  description retained the owner's SEO opening, 3,834 characters, the five
  preview choices and the Studio/Business requirement. No price was added.
  No publishing changes were queued. Production promotion stays with the owner.
- On the Motorola, the Google Play installation of 59 already had Map Pin
  selected. With free access, both the photo and video shutters showed
  Subscribe to Studio. Cancel returned to camera. MediaStore contained no
  new SurveyCam media for the test window. Returned to Photo with Map Pin.
  The Play-installed app showed monthly and annual options for Pro, Studio
  and all four Business sizes. No checkout, purchase, trial or live plan
  replacement was performed. The app's paid lifecycle still needs testing
  with license testers.
- Installed the distinct debug APK `build/qa/SurveyCam-QA-59-UI.apk` over the
  previous QA package. Verified Studio Active, Business Active, direct team
  navigation and both light template headings on the phone. Restored the
  simulated Studio profile. These badge and contrast changes are **not**
  in the published v59 AAB. They remain in local source for a later release.
- Source after UI changes passed Flutter analysis, 318 default tests
  (3 skipped) and 320 paid tests (1 skipped). No new Play artifact uploaded.

## 22 December 2026 — Alpha 2.0.29 (59) and the store listing

- Rechecked [Publishing overview](https://play.google.com/console/u/0/developers/5460679172245008351/app/4975912241459281854/publishing)
  after the owner restored the English description. Kept the owner's title,
  short description, search terms and use cases. Clarified Classic, previews,
  the five template names and Studio/Business capture in the full description.
  Saved both English versions under `output/play-store/v59/`. On December 22
  the corrected submission restarted review. Play listed closed Alpha 59,
  English short/full descriptions and Hindi full description in review.
  Managed publishing remained on. No production release was submitted.
- The exact uploaded file is `build/play_releases/SurveyCam-2.0.29-v59.aab`,
  128,833,357 bytes, SHA-256
  `6E23FBF2E352C7494BCF5BDE79C8582FCEB0C1C55C98349CD473486CE36B799E`.
  Secure paid build with TeamReviews, server verification and the v58 upload
  certificate. Signed-entry verification passed for 459 entries. Verified the
  final copy, products and verification endpoint in all three native libraries.
  Play estimated 30.7 MB for a new install and a 5.82 KB difference, with no
  phone or tablet support losses. Existing Alpha audience retained. The track
  preview counted zero targeted active installs.
- The gate now checks the template independently of logo choice. Preview is
  available on every plan. Photo, recording start and stills during recording
  require Studio or Business for all five designs. Cancel and plan navigation
  do not capture. Classic preserves both Pro presets and the saved Studio logo.
  Stop is independent of the gate. A plan expiry cannot leave the premium
  design in the save settings.
- Before upload, analyze passed, 315 default tests passed (3 skipped), 317
  paid tests passed (1 skipped), and 22 focused tests including the added
  expiry/restore regression passed. Billing and team verification used
  simulated profiles for QA. No real payment was made.
- Motorola Edge 60 Stylus, isolated QA 59 updated in place from QA 57.
  Free Project Sheet and monthly Pro Field Metrics blocked both shutters
  with different prompts. Use Classic saved a video. Paid monthly Pro saw the
  introductory offer and regular renewal. Studio saved a JPEG and MP4.
  Business admin opened the boundary dialog and report queue. Employee mode
  locked Field Metrics to the demo team. The preview showed the logo and
  employee ID. A JPEG and MP4 were saved. Returned QA to Studio.
- Device checks still needed on the Play-installed Alpha include real checkout,
  restore, expiry, cancellation and live team sync. The two-device local team
  tests from v58 are recorded below. The website remains local only.

### Post-upload QA changes

- The reviewed AAB predates the camera badge and contrast corrections.
  Active Business and Studio have distinct labels in source. Business opens
  its own tab. Both template headings now have explicit light text. These
  presentation changes require a later version code to ship.

## 21 December 2026 — Business two-device QA, 15:25 IST

- Ran 27 checks twice with the Motorola Edge 60 Stylus (Android 16)
  and SurveyCam_Business_API35 (Android 15 emulator). Both devices
  passed 13 admin checks and 14 employee checks with roles reversed.
  The emulator startup wait timed out, but both runs completed as
  confirmed by the device and server logs.
- Used an isolated debug test entry point with unchanged v58 Business
  controller and boundary logic, two separate app sandboxes, and a
  shared local Miniflare Worker running the API router and both D1
  migrations. Simulated billing, report IDs and GPS readings. No live
  customer data, real purchase or live D1 writes were used for the test.
- Verified invite and join, saved employee session, branding and site
  updates, boundary warnings, retake reason, approval, activity totals,
  five-seat capacity, removal on refresh, replacement and leave.
  Both runs correctly rejected duplicate submissions, repeated review
  decisions, sixth seats, removed sessions and reused invitations.
- Evidence under `build/qa/business-v58/` in `admin-phone.log` and
  `employee-phone.log`. Removed only the temporary team test package
  and port forwards. Kept the existing QA apps on the phone.
- Still verify the Play-installed Alpha UI with license testers,
  including payment lifecycle, actual signed PDFs, physical GPS and
  production team sync. No release or deployment change in this run.

## 21 December 2026 — 2.0.28 (58) submitted to closed Alpha

- Google Play confirmed one change sent for review at about 15:11 local
  time. [Publishing overview](https://play.google.com/console/u/0/developers/5460679172245008351/app/4975912241459281854/publishing)
  showed **Closed testing - Alpha, 58 (2.0.28), Start full rollout** in
  Changes in review with quick checks running and managed publishing on.
  Retained the existing tester audience. The rollout preview showed zero
  active installs targeted. No production or public listing submission.
- Play estimated 30.7 MB for new installs with an 80.8 KB difference from
  v57. Phone and tablet support counts were unchanged. The signed bundle
  is `build/play_releases/SurveyCam-2.0.28-v58.aab` (128,805,386 bytes).
  SHA-256 `E9C2FB4E043B5087F0744F52078D40A5175C17CF4032DB6B769F9E155D9A67ED`.
  Built with `tool/build_play_subscription_release.ps1 -TeamReviews`.
  Bundle validation and signing checks passed. The upload certificate
  matches v57. All 35 FFmpeg files matched v57 by size and CRC.
- Analysis clean. Default Flutter suite passed 309 with 3 skips. Paid
  Flutter suite passed 311 with 1 skip. Android app and billing suites
  passed 17 and 66 respectively. Server verification and team reviews
  are enabled. QA purchase simulation is excluded from this artifact.
- Deployed the shared Worker version `95640ee3-1e3d-43ae-8c78-9b918d09d500`
  after applying D1 migration `0002_site_reviews.sql`. Team and seat
  counts were preserved. All 151 Worker tests and live smoke checks passed.
- After approval, publish only Alpha and verify tester opt-in. Test the
  Play-installed build with license testers for checkout, upgrade offer,
  cancellation, renewal, restore and expiry. Check captured photos and
  videos, signed PDFs, site warnings and owner/employee reviews across
  two devices. Review map credit, privacy and Data safety for imagery
  and team metadata before production. Leave promotion of the same
  tested bundle and the [listing draft](docs/visit-plans-listing-draft.md)
  to the owner.

## 21 December 2026 — Premium checkout QA, 11:06

- Installed the updated SurveyCam QA 57 on the Motorola. Verified Android
  debug signing, package isolation and an exact installed APK SHA-256 match
  `38566FA2C455A3DD4EBD282C8E1DFC4534705D33752EAA82A341AD413443CF2C`.
  Cold start and camera initialization succeeded with no startup faults.
- Personal and Business now share plan selection cards. Checkout is a
  separate action. Studio revalidates the displayed offer and replacement.
  Business shows total pricing, confirmation and owner management.
  QA has a one-use **Cancel next checkout** switch. See the
  [manual test guide](docs/surveycam-studio.md). Local Flutter renders
  are in `build/qa/pay-*.png`.
- Flutter analysis clean. Default suite passed 309 with 3 configuration
  skips. Paid selection passed 62 with 1 configuration skip. Both isolated
  QA tests passed, including cancellation, retry and visual rendering.
  All 151 backend tests passed, including the exact cancellation expiry.
- Only simulated checkout was exercised. Live Play purchases, renewal
  cancellation, restore and two-device review still need license testing.
  No deployment, AAB rebuild or Play release. v57 AAB hash unchanged.

## 21 December 2026 — Studio visits and Business reviews, local QA

- Replaced the earlier QA APK with debug SHA-256
  `0F8B17CD196F2FB73861FA4C9DF9656C346775A48E4FB9CCCC4529F43D7AD566`.
  Installed on Motorola Edge 60 Stylus at 10:55. The installed base APK
  hash matched, cold launch succeeded, CameraX was ready and startup logs
  showed no Flutter errors. QA profiles simulate payments and team data.
- Pro retains Classic branding, its PDF stamp and signature. Studio adds
  a camera reference guide, a paired photo comparison, per-report tasks
  and a separate client signature. Business includes those capabilities,
  the existing shared branding lock and new optional team tools.
- App analysis clean. Default suite passed 304 with 3 configuration skips.
  Paid selection passed 34 with 1 configuration skip. Isolated profile
  test passed including discounts, review request and retake. Worker
  typecheck and lint passed. All 150 tests passed with one worker.
- No Worker deployment, live migration, store changes or new AAB. The
  original v57 AAB hash still matches. Before real team rollout, see
  [setup and QA](docs/surveycam-studio.md) and the separate
  [listing draft](docs/visit-plans-listing-draft.md). Remaining device
  checks include signed PDF sharing, on-site GPS warnings, two-device
  review and real Google Play checkout, restore and expiry.

## 21 December 2026 — Studio watermark QA only

- No new AAB, listing upload, Play release or changes to live subscriptions.
  Alpha 57 predates these edits. Its existing local bundle still has SHA-256
  `A747F86B5395D2A34C88D069AEAD6E4FA83BFF99F1A0FD569059ECCFA3973DD8`.
- Kept **Colors & opacity** in Templates and the shared appearance settings.
  Five cards wrap longer addresses, size against the shorter frame edge in
  both orientations and scale together. Studio and Business can select
  60–115%. Free and Pro use the 100% default. Classic stays separate.
- Map Pin defaults to Roads. The wider view also supports optional 2021
  satellite imagery with a single citation line and full in-app map credits.
  Review exported media attribution, public privacy and Data safety before
  a future release. See [Studio notes](docs/surveycam-studio.md).
- Flutter analysis clean. Full suite including one local preview render
  passed 301 checks with three configuration skips. Paid configuration
  passed 28 focused checks plus two monthly plan checks with one free-mode
  skip. Isolated QA profile, upgrade and invite simulation passed separately.
  Inspected portrait, landscape and five-card previews in `build/qa`.
- Verified debug signature and package for `build/qa/SurveyCam-QA-57.apk`,
  SHA-256 `E3B72CE2922477B15A969E52A262B3FD0059B638BA19B63A94AE04836FB1D49D`.
  The Motorola opened the previous QA build with colors on 20 December.
  It was disconnected for the shorter credit update. Reconnect and run
  `.\build\qa\Install-SurveyCamQA.ps1` for this exact local APK. Check
  captured photos and videos on device. Real Play billing lifecycle checks
  and two-device team tests remain separate from the QA simulation.

## 20 December 2026 — Manual QA without a subscription

- Run `.\tool\run_qa.ps1` from PowerShell in this repository with an authorized
  ARM64 phone. With multiple devices, use `-Device <serial>`. Add `-CheckUI`
  to run the profile and invite smoke test before installation. The script
  uses locally cached dependencies and a temporary project without signing
  secrets. It builds a debug APK under `build/qa/SurveyCam-QA-57.apk` and
  installs only `com.baishalya.surveycam.studioqa` (SurveyCam QA 57).
- First launch starts in Studio. Review privacy and permissions on the phone.
  Open the camera membership badge or My Subscription in settings, then
  **Premium → QA**. The last chosen profile persists on this device.
- Studio unlocks Pro and template branding. Try custom logos, photo and video,
  PDF reports, project folders and saved notes. Free tests the capture prompt.
  Pro monthly/yearly show the corresponding first-period upgrade. Pro trial
  shows regular Studio prices. Prices, purchase buttons and restores are
  simulated. The QA app uses test reward ads.
- Choose Business admin and open the Business tab. Edit branding, invite
  an employee and copy the local code. Switch QA to Free, open Business and
  join with that code on the same device. Check the assigned watermark.
  Choose Business employee for a shortcut. Team data and codes stay local.
  The sample plan, renewal dates and team changes are test fixtures. Real
  media capture uses the phone's normal storage.
- Motorola Edge 60 Stylus installed v57 successfully. Cold launch returned
  Status ok. CameraX opened the rear camera and Flutter reported veryHigh
  initialization. No Flutter startup exception, overflow or crash in the
  observed process logs. No manual recording or capture performed in this run.
  Flutter analyze clean. 290 tests passed and 3 skipped. The separate QA
  profile, upgrade and one-time invite widget test also passed.
- This is separate from Alpha 57 and cannot validate real Play purchases,
  subscription lifecycle, live team synchronization or production performance.
  No change to release signing, server entitlements or public distribution.

## 20 December 2026 — v57 Studio and Business published to closed Alpha

- Google Play approved 2.0.27 (57). Published the single approved change
  **Closed testing - Alpha / 57 (2.0.27) / Start full rollout**. Play reported
  **Changes published** and **Available to selected testers**. The existing
  track is active in one region with 100% of its selected audience. The
  pre-release estimate was zero targeted installs. No tester list changes.
  Managed publishing remains on. Production remains 2.0.26 (56).
  [Alpha details](https://play.google.com/console/u/0/developers/5460679172245008351/app/4975912241459281854/tracks/4700342060638237009/releases/43/details)
- Premium separates Personal and Business. Camera templates include Map Pin,
  Field Metrics, Site Log, Minimal Time and Project Sheet. The SurveyCam logo
  is free. Custom template branding requires Studio or team access. Existing
  Classic logo and title presets remain separate. Map Pin uses OpenFreeMap.
- Activated ten new base plans and two Studio offers in 175 regions. Existing
  Pro plans and trial terms remain unchanged. Indian prices for Studio are
  ₹49 monthly or ₹499 yearly. A matching paid Pro plan and Play offer allow
  a first period for ₹10 or ₹149, then normal Studio renewal. The app uses
  Play replacement with the prior purchase. Trials pay regular Studio prices.
  Other regions use local Play prices. See [rollout notes](docs/surveycam-studio.md).
- Business adds shared branding, project, template and work IDs, single-use
  invites, seat tracking and revocation. Monthly/yearly India pricing per
  team with one administrator is ₹199/₹1,999 for 5 employees, ₹349/₹3,499
  for 10, ₹749/₹7,499 for 25 and ₹1,299/₹12,999 for 50. Billed separately.
  Worker 2c2559cb-3438-4333-b72b-6c314c51f201 uses surveycam-business D1.
  The administrator must refresh after renewal. Without Play events, a
  refunded owner who stays offline can retain access until recorded expiry.
- Built with tool/build_play_subscription_release.ps1 and server verification.
  Source defaults remain free. Uploaded build/play_releases/SurveyCam-2.0.27-v57.aab
  (128,308,891 bytes). SHA-256
  `A747F86B5395D2A34C88D069AEAD6E4FA83BFF99F1A0FD569059ECCFA3973DD8`.
  Bundletool validation passed. Package com.baishalya.surveycam, SDK 24–36
  (minimum and target), 459 signed entries and same upload signer as v56.
  Play typical download 30.6 MB (+176 KB), no devices lost. Mapping, test logs
  and release notes are together under build/play_releases.
- Flutter analyze clean. Free tests 290 passed, 3 skipped. Paid tests 292
  passed, 1 skipped. Native Android app and billing tests 17 + 66 passed.
  Backend tests 150 passed. Motorola Edge 60 Stylus passed all 16 integration
  checks on retry after an ADB installation failure. Isolated studioqa build
  covered templates, free fallback, sample photo and video frames, Premium
  tabs, dashboard, price and renewal UI, map download and cache. This run
  used test accounts and fixtures. No live checkout or camera recording.
- [English and Hindi store copy](docs/play-store-2.0.27.md), release notes
  and three 1080×1920 JPGs are in output/play-store/SurveyCam-v57-Store-Kit.zip.
  The Field Metrics image uses an AI-generated scene with the app renderer.
  The two Premium views use demo account data. The public listing is unchanged.
- Before owner promotion, check the Play-installed upgrade from 56, actual
  photo and video capture, paid and trial accounts, checkout, replacement
  credit and renewal, restore, cancellation, refunds and expiry with license
  testers. Verify invites, shared edits and seat revocation on two devices.
  Review privacy and Data safety disclosures for team records and map requests.
  Promote the same Alpha artifact after QA. No production rollout was requested.

## 13 December 2026 — v56 CameraX stability release for Alpha

- Submitted **2.0.26 (56)** for review on the existing **Closed testing - Alpha**
  track at **100% of the existing tester audience**. Play Console listed the
  only submitted change as **56 (2.0.26) / Start full rollout** under **Changes
  in review**. Managed publishing is on. Production remains **2.0.25 (55)**
  and the owner will handle promotion.
- v55 issue `5a27cadd44367caeae1fd5720fcd4ead` showed three CameraX crashes.
  The regression test reproduced `CameraXLibrary.g.kt:1219` before the guard
  and passed afterward. The provider callback now checks the plugin registrar
  on the main executor before replying to Flutter. The separate Vivo/Android
  12 no-focused-window ANR has an idle main-thread trace and an unconfirmed
  cause.
- Play lists `annual199` and `monthly25` as active. Annual `launch-2m-free`
  gives eligible new customers two free months and has no signup deadline.
  The old `launch-1y-free` offer is inactive for new signups. The entitlement
  Worker deployment history records support for both trial receipt IDs.
  The production health endpoint reported Google Play enabled and the live
  verifier rejected a synthetic invalid token. Existing trial receipts remain
  eligible for verification.
- The secure script selects `launch-2m-free`, with server verification enabled
  and local purchase verification disabled. The Pro screen displays the free
  period and renewal price from Play, and shows a signup countdown when a
  deadline is configured.
- Analyzer clean. Flutter: paid **276 passed, 1 skipped** and free-launch
  **274 passed, 3 skipped**. The **31 targeted CameraX**, **17 Android app**
  and **48 native billing tests** passed. The
  unrelated upstream `bindToLifecycle` test also fails on the pre-fix source
  because its mocked owner has no lifecycle.
- Verified bundle `build/play_releases/SurveyCam-2.0.26-v56.aab`,
  **127,151,118 bytes**, SHA-256
  `4AEFCACC1AAB6B77549701FA9EDF852F7530EA4917E8F449D3DAF63D8343EA14`.
  Bundletool validated package `com.baishalya.surveycam`, version **56 / 2.0.26**,
  min SDK 24 and target SDK 36. All 459 content entries verified signed with
  the established upload certificate. Mapping and validation logs are stored
  next to the bundle. The mapped release contains the callback guard and all
  three ABI libraries contain the current offer, renewal copy and verifier URL.
  Play validated the bundle with zero devices losing support, a typical
  new-download size of 30.4 MB, and both R8 mapping and native debug symbols.
- Play review status: [Publishing overview][v56-publishing]. Alpha release:
  [56 (2.0.26)][v56-alpha]. Publish the approved Alpha change from Publishing
  overview when Google completes review.
- Install the Play-delivered Alpha artifact for camera lifecycle, purchase,
  restore and subscription lifecycle QA before promoting this exact bundle.

[v56-publishing]: https://play.google.com/console/u/0/developers/5460679172245008351/app/4975912241459281854/publishing
[v56-alpha]: https://play.google.com/console/u/0/developers/5460679172245008351/app/4975912241459281854/tracks/4700342060638237009/releases/42/details

## 2 November 2026 — Owner-authorized v55 Alpha submission

Owner explicitly requested release to closed testing through the open Console.
Rechecked the archived v55 AAB hash before upload: unchanged
`D94898ADEE4EC62A106DFF44CFB029AF61F494A65688BA36511A3D1F97376B80`.
The live Alpha track is active in one country/region, with **54 / 2.0.24**
already available to selected testers since Nov 1, 02:55 as displayed by Console.
Production remains **53 / 2.0.23**. The prior local-artifact notes describe
the earlier upload session only; v54 has since reached Alpha.

The previously unavailable ART ANR trace now loads: Tecno / Android 12, v53,
main thread `FlutterJNI.dispatchPlatformMessage` from obfuscated
`onSensorChanged` / `SystemSensorManager`. This adds sensor-path evidence;
the cluster is not proven fixed by v55. No additional code or rebuild was made.

- Uploaded the unchanged **127,151,734-byte** secure v55 AAB to the existing
  Alpha track (track ID `4700342060638237009`), entered release name
  **55 (2.0.25)** and en-US notes for landscape HUD orientation, faster lens-
  switch saves, sensor handling and the portrait switch fix. v54 was not
  retained in the new release. Console validation showed **Ready to release**,
  no devices losing support, 30.4 MB typical fresh install and 6.75 MB update.
- Saved the release at **100% of the existing Alpha audience**, opened
  Publishing overview and submitted its only pending change for review.
  Verified **Changes in review -> Closed testing - Alpha -> 55 (2.0.25) ->
  Start full rollout** on Nov 2 around 11:55–12:00 IST. Google quick checks were
  still running (up to 7 minutes remaining at the evidence capture).
- **Managed publishing remains on.** This is a submitted closed-track release,
  not yet available to testers. After Google approval, publish the approved
  Alpha change under the owner's existing closed-testing release authorization,
  then install the exact Play-delivered v55 and complete billing/device QA.
  Production remains **53 / 2.0.23**; no production rollout was requested or
  performed. Do not rebuild the bundle for promotion.
- Screenshot and DOM evidence are saved as
  `build/play_releases/SurveyCam-2.0.25-v55-alpha-in-review.jpg` and `.txt`.
  No source change or rebuild occurred in this submission session.

## 2 November 2026 — v55 switch-save performance and Android vitals review

Owner expanded v55 QA to cover slow front/back recording saves and Play
crashes/ANRs, then connected a second phone for installation/testing.

### Findings and changes

- On Motorola edge 60 stylus, two sealed CameraX segments had identical
  H.264 High/level 40, dimensions, pixel format, time bases, AAC configuration
  and encoder extradata hashes. Their average rates differed (26.46 vs 27.78
  fps). The old 0.01-fps comparison rejected stream-copy and re-encoded the
  entire recording with libx264. The compatibility gate now accepts differing
  average FPS only when nonempty video/audio encoder configuration hashes
  also match, retaining existing geometry/rotation/codec/time-base guards.
  Probe requests include `-show_data_hash sha256`. Unknown or differing
  configurations still fall back to encoding. Added a focused regression.
- Before-fix short switch tests on Motorola: front-to-back stop-to-gallery
  **13.965 s**, back-to-front **11.262 s**, polled at 500 ms. An earlier
  19.993-s back-to-front measurement included cache-copy overhead during the
  recording and is not a like-for-like benchmark. An interrupted USB run is
  retained only as codec evidence, not a timing benchmark.
- Read live Play Console, all versions/categories over Oct 4–Nov 1, data
  updated Nov 1 at 12:30 PM. Production is **53 / 2.0.23** (Oct 16), not the
  locally installed v54. Seven clusters / nine events: current v53 has three
  ANR clusters (one event each); crashes listed are legacy v28 and v34.
- Current v53 Binder ANR `ffb8fbb47d5d47067b9a81d4cb75ed55`, POCO C75 /
  Android 14, blocks the main thread inside OEM `SystemSensorManager` sensor
  dispatch -> `DisplayManager.getDisplays` -> Binder. Repo-owned, version-
  guarded replacements for sensors_plus 7.1.0 and flutter_compass 0.8.1 now
  register callbacks on worker HandlerThreads, copy reused sensor data and
  deliver EventSink messages on main with cancel/detach guards. Compass
  subscription filter state is isolated; unused fallback sensors are omitted
  when the rotation-vector sensor exists. MainActivity's one-shot environment
  callbacks also use a worker looper. Pub cache is unchanged; licenses and
  explanation are under `android/sensor_patch/`.
- v53 ANR `7fe9eae46f36d75b3524b21fd7b5f8e4`, Infinix SMART 9 / Android 14
  32-bit, waits for Flutter surface creation while raster is in Mali/libz.
  No safe app-specific root cause established; no speculative renderer switch.
  v53 ART cluster `fdcf3239f10317b7d53875b8361c2989` has no available stack
  trace (Console returned an error and remained unavailable after reload).
  The sensor change is a mitigation, not a claim that all ANRs are fixed.

### Validation and artifact

- `flutter analyze`: no issues. `flutter test`: **274 passed, 2 skipped**.
- `:app:testDebugUnitTest`: **17 passed**, including two new sensor dispatch
  tests for worker/main delivery, copied values and cancellation/restart.
  QA APK built successfully. Prior landscape/portrait device QA below still
  applies; no source orientation changes were made during this save review.
- Desktop validation of the exact concat command on the two captured Motorola
  variable-FPS segments passes full video/audio decode with timestamp passthrough
  and all **2,872 video packet DTS values strictly increase**. The normal null
  muxer's inferred frame-rate time base emitted rounding warnings for both an
  original segment and its join; using the demux time base eliminates them.
  This verifies stream/timestamp compatibility, not Android save performance.
- Second phone **M2103K19I, Android 13, arm64**: current-fix separate QA package
  installed and launched. Owner completed first-run privacy consent. Camera,
  location and microphone are granted. Xiaomi blocks ADB input injection, so
  owner operates recording controls while files are inspected over USB.
  Saved 6.441-s and 12.240-s H.264/AAC clips fully decode without errors;
  the back-to-front clip's beginning/end GPS card and branding are upright.
  Reverse-switch request on Xiaomi was not completed before disconnection;
  both directions and precise timing were subsequently verified on Motorola.
- Motorola reconnected later on Nov 2. Installed QA **55 /
  2.0.25-qa-switch-save**, launched, and automatically recorded both directions.
  Fixed back-to-front saved in **5.123 s** after stop; front-to-back in
  **4.298 s** (500-ms gallery polling). Both app logs explicitly confirm
  `Video segments finalized with stream-copy concat.` Compared with the
  earlier short baselines, these are indicative improvements, not a controlled
  benchmark: ambient conditions and clip durations differ. Saved clips are
  **6.180 s** / **7.727 s**, 1080x1920 H.264/AAC, with complete error-free
  video/audio decode using the demux time base. Beginning/end frames show
  upright GPS/branding through both lens changes. The phone was resting at an
  angle; this is not an additional physical left/right landscape pose test.
  No FATAL/Unhandled Exception/AssertionError appears in the captured QA log.
  Worker sensor/compass/environment threads are present on-device. Camera was
  released by returning home after QA. The original Play app was preserved.
- Secure paid script rebuilt final local candidate **2.0.25+55**:
  `build/play_releases/SurveyCam-2.0.25-v55.aab`, **127,151,734 bytes**,
  SHA-256 `D94898ADEE4EC62A106DFF44CFB029AF61F494A65688BA36511A3D1F97376B80`.
  Bundletool validation passed; manifest confirms package
  `com.baishalya.surveycam`, version **55 / 2.0.25**. All **459** content
  entries verified signed; upload certificate SHA-256 is
  `80:52:56:62:BB:CA:47:AF:5E:21:3C:34:D3:92:E2:92:4C:ED:7D:99:EA:48:BC:57:5E:20:82:DB:19:BA:ED:E1`.
  R8 mapping and validation/certificate/manifest logs are archived beside it.
  Server verification is enabled and local purchase verification disabled;
  checked-in free-launch defaults remain unchanged.
- No Play upload/submission/rollout was performed. Targeted debug device checks
  above are complete; test the exact AAB through closed testing before promotion;
  debug QA packages do not establish Play purchase/restore behavior.
- Local evidence: `build/switch_save_20261101/`. Earlier v55 candidate
  `SurveyCam-2.0.25-v55-before-save-review.aab` is superseded and must not ship.

## 1 November 2026 — Front landscape-start fix (2.0.25+55)

Owner requested physical-device reproduction and a fix for normal front-camera
recordings started directly in landscape-left/right.

### Reproduction and source fix

- Connected Motorola edge 60 stylus, Android 16. Installed package metadata
  reported **2.0.24 (54)**; it was used for the before-fix recordings.
- Both baseline saved files were 1920x1080 H.264 with AAC audio and no MP4
  display rotation. Camera imagery was upright, but the GPS card and SurveyCam
  watermark were upside down. Native logs showed `portraitDown` HUD uploads
  for both landscape starts, with CameraX geometry rotation 0 and 180 respectively.
- The front-camera HUD half-turn was unconditional for a current landscape
  pose, even when the recording had started on an already upright landscape
  encoder canvas. It now also checks the recording-start physical orientation.
  Landscape-start clips keep their recording-relative HUD orientation; the
  existing portrait-start-to-landscape correction is retained.
- Raster upload and segment-health verification use the same start-aware rule.
  Added full landscape-start orientation coverage and four bridge tests comparing
  the actual uploaded GPS/logo PNG with an upright landscape raster for both
  directions and mirror modes.
- Device evidence remains local in ignored `build/front_landscape_20261101/`.
  Baselines: `baseline-right.mp4` (4.930 s), `baseline-left.mp4` (4.397 s),
  extracted frames and `baseline-logcat.log`.

### Validation status

- Focused Flutter regressions: **21 passed**.
- `flutter analyze --no-pub`: no issues. `flutter test --no-pub`:
  **273 passed, 2 skipped**. Logs are saved in the device-evidence directory.
- QA debug APK built successfully; installed separately without replacing v54.
  On-device front-camera clips with mirroring off passed saved-frame inspection:
  landscape-right **2.853 s**, landscape-left **3.431 s**, portrait **3.337 s**.
  Camera image, GPS card and branding are upright in all three. Landscape clips
  are 1920x1080; portrait is 1080x1920. All contain H.264/AAC and fully decode
  without video/audio errors. Logs confirm `portraitUp` HUD uploads for both
  landscape starts. No new fatal/Unhandled Exception/AssertionError was found
  in the captured QA app log.
- Mirror on/off is covered by four automated raster checks; mirror-on and
  portrait-start orientation transitions were not newly exercised on-device.
  These are brief targeted recordings on one device, not full release/billing QA.
- The QA APK uses a separate `com.baishalya.surveycam.qa` package, debug signing
  and free-launch defaults. It is labelled `SurveyCam QA landscape`, local-only
  version `2.0.24-qa-front-landscape` / code 54. That local QA code is not a
  second Play v54 release. Fixed clips, frames, probe/decode logs and the APK
  are in the same evidence directory.
- Owner confirmed the next store release is **55**. Source version advanced to
  **2.0.25+55**, retaining the earlier v54 portrait back-to-front merge fix.
  Secure AAB packaging is in progress using the existing release script and
  the same server-verification configuration. The archived v54 AAB is unchanged.
  No Play upload, review submission or production rollout has been performed.

## 28 October 2026 — Portrait video lens-switch fix (2.0.24+54)

Owner requested a new secure Play AAB after the portrait recording fix.
Source version advanced from **2.0.23+53** to **2.0.24+54**.

### Change

- When a recording starts on the back camera and switches to front in
  portrait-up, background merging no longer applies the legacy 180-degree
  front-camera correction to an already composited realtime segment. This
  keeps the front video, GPS card and SurveyCam watermark upright.
- Use each segment's `realtimeOverlayApplied` marker, including degraded-health
  segments; preserve the legacy raw front-camera correction and the exclusion
  for mixed-lens native files.
- Regression coverage includes back/front/back segments, queue JSON marker
  persistence, degraded overlay health and rotation filter generation.

### Validation

- Reused the immediately preceding fix validation from this session:
  `flutter analyze` clean; `flutter test --no-pub` **268 passed, 2 skipped**.
  The focused video-watermark suite passed all **21 tests**.
- Packaging uses `tool/build_play_subscription_release.ps1`: paid gates enabled,
  local Play verification disabled, existing HTTPS entitlement verifier,
  `surveycam_pro`, `monthly25`, `annual199`, `launch-1y-free` and rewarded unit.
  Checked-in free-launch defaults remain unchanged.
- No source/dependency changes after that QA other than version metadata and
  release documentation. Packaging does not rerun the test suite.
- Secure release build succeeded with `tool/build_play_subscription_release.ps1`.
- Real-device playback QA is pending. No Play upload, review submission or
  production rollout has been performed in this session. Follow the portrait
  lens-switch checklist in `docs/play_subscription_and_release_runbook.md`,
  then promote the exact tested Alpha artifact without rebuilding.

### Artifact and verification

- Upload file: `build/play_releases/SurveyCam-2.0.24-v54.aab`.
  Standard build output: `build/app/outputs/bundle/release/app-release.aab`.
- Size: **127,148,451 bytes** (121.3 MiB).
- SHA-256:
  `1416CEC86C0BA6FC1CA1518CEDD71BB09558FAD2556AA871EAB2B1B0511C99C1`.
- `bundletool 1.18.3 validate` passed. Dumped manifest confirms
  `com.baishalya.surveycam`, version **54 / 2.0.24**, minSdk 24, targetSdk 36.
- `jarsigner`: `jar verified`; independent JarFile verification authenticated
  all **459 signed content entries**. Upload-certificate SHA-256 matches the
  recorded v49/v50 signer:
  `80:52:56:62:BB:CA:47:AF:5E:21:3C:34:D3:92:E2:92:4C:ED:7D:99:EA:48:BC:57:5E:20:82:DB:19:BA:ED:E1`.
  Standard self-signed upload-certificate, missing timestamp and ZIP stream-order
  diagnostics are retained in the signature log; all JarFile content verified.
- Build log, bundle validation, manifest, signature, certificate, signed-entry
  verification, R8 mapping and release notes are saved alongside the upload file
  with the `SurveyCam-2.0.24-v54-` prefix.
- The previous standard-output bundle was preserved locally as
  `build/play_releases/pre-v54-DD732AE0BB0F.aab` before packaging.

## Version 52 — Note History Access & PDF Company Authorisation Release (2.0.23+52)

Version **2.0.23+52** release candidate incorporating Note History Access controls and PDF Company Authorisation (Stamps & Signatures).

### Included Features & Changes

- **Note History Access**:
  - Free users can view, choose, and delete the latest 7 notes in history.
  - Pro (Monthly or Yearly) & Rewarded users unlock full history, text search, and favourites.
- **PDF Company Authorisation**:
  - Expandable company authorisation section in PDF proof report editor (Stamp, Signature, or both).
  - Saved company stamps library stored locally in app documents directory with SharedPreferences metadata.
  - Authorised reports use Version 3 proof identity binding company metadata and stamp/signature hashes.
- **Monetization & Plans**:
  - Full support for `monthly25` (₹25/month) and `annual199` base plans with live entitlement API verification.
  - India rewarded ads integration preserved with closed fail-safe checks.

### Validation & Artifact

- `flutter analyze`: clean, 0 issues found.
- `flutter test`: 256 passed, 2 skipped (conditional free/paid tests).
- **Built Version 2.0.23+52 AAB**:
  - Path: `build\app\outputs\bundle\release\app-release.aab`
  - Size: `127,124,489` bytes (121.2 MB)
  - SHA-256: `163BCD673733DAF4910D352931BB0DA61426E3F282EB18C8C82B34DC329BD6BB`

## 8 October 2026 — Monthly plans and closed-test release 51

Owner decisions: India ₹25/month; higher-price markets ₹49/month equivalent;
other supported countries use ₹25 as the conversion anchor. Monthly has no
trial. Customer base-plan/offer changes use **Charge immediately**.

### Completed

- Play Console `surveycam_pro` / `monthly25`: Monthly, auto-renewing, Active
  in 175 countries/regions. Local currency prices, tax and rounding are managed
  by Google Play. India INR25; US USD0.49; UK GBP0.49; Canada CAD0.69;
  Australia AUD0.79; UAE AED1.99 per month.
- Existing `annual199` and `launch-1y-free` remain Active. Existing trial users
  retain their agreed free period and annual renewal terms. Adding monthly does
  not charge them or migrate them automatically. Legacy `annual-199` stays Inactive.
- App has a monthly/yearly chooser using the selected plan's own Play offer
  token and localized terms. Existing Pro users manage their subscription in
  Google Play. Compact-screen loading and launch-badge overflow were fixed.
- Entitlement API accepts `annual199` and `monthly25`; monthly active, grace,
  canceled, expired and hold states have regression coverage. Deployment
  `be04603f-11c0-40f5-ac7e-9fd20023c40c` serves 100% traffic. Other apps stay disabled.
- Built **2.0.22+51**, secure paid configuration, local verification disabled.
  AAB: `artifacts/monthly-plan/SurveyCam-2.0.22-51-closed-test.aab`.
  Size 126,747,311 bytes; SHA-256
  `B14AC1B16E290B139AACBBC3AF0035EF0894F0CC6E94BBED21C2895EEE8D4809`.
- Owner completed the remaining Play Console steps. Live Publishing overview
  confirms **Closed testing — Alpha, 51 (2.0.22), Start full rollout, Changes in review**.
  Managed publishing is **on**. The release is not yet available to testers.
  Production remains **2.0.21 (50)**; no production rollout was started.

### Validation

- Flutter analysis: no issues.
- Free-mode suite: 219 passed, 2 paid-only tests skipped.
- Paid-mode suite: 220 passed, 1 free-only test skipped.
- API: typecheck/lint and all 94 tests passed; dry-run passed.
- Live API health and rejection of a synthetic invalid token passed.
- Release AAB build passed. No new physical-device billing/camera QA was performed.

### Remaining

1. Wait for Google review. With managed publishing on, publish the approved
   Alpha changes from Publishing overview when ready.
2. Install via the existing closed-test opt-in link and verify monthly price,
   yearly trial, purchase, restore, cancellation, pending/offline and expiry.
   Check camera/photo/video/PDF workflows on real devices.
3. After closed-test QA passes, promote the exact tested build to production.
   Do not rebuild or claim production availability before that gate passes.

Evidence and full local price list: `artifacts/monthly-plan/`.
Backend deployment details: `../baisalya-entitlement-api/DEPLOYMENT_LOG.md`.

Existing unrelated working-tree changes were preserved; no Git commit was created.
