# SurveyCam logbook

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
