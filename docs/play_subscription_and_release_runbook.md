# SurveyCam Play subscription and update runbook

This document is the production checklist for the subscription and mandatory
update code in the app. The checked-in default remains free-launch mode so a
missing Play Console product or verification service cannot lock out existing
users.

For a shorter, non-technical Play Console checklist, see
[`owner_play_console_guide.md`](owner_play_console_guide.md).

## Current subscription configuration — 13 December 2026

Play Console shows `surveycam_pro` with `annual199` and `monthly25` active.
The annual `launch-2m-free` offer is active for eligible new customers in 175
regions, with a two-month trial and an open-ended signup window. The earlier
`launch-1y-free` offer is inactive for new signups. The live verifier accepts
receipts from both offers, preserving existing one-year entitlements.

The secure build prefers the active two-month offer. Its signup deadline is
empty to match Play. See [`LOGBOOK.md`](../LOGBOOK.md) for the current Alpha
release and its validation.

## Historical Play status — 2 November 2026

Owner-authorized **2.0.25 (55)** was uploaded unchanged and submitted to the
existing **Alpha closed testing** track. Publishing overview confirms
**Changes in review**, one change: **Closed testing - Alpha / 55 (2.0.25) /
Start full rollout**. Google quick checks were still running at capture.
**Managed publishing is on**; testers continue receiving v54 until Google
approves v55 and the approved Alpha change is published. Production remains
**53 / 2.0.23**. No production rollout was performed.

After approval, publish the Alpha change within the owner's authorized scope,
test the exact Play-delivered v55 (including purchase/restore), then obtain the
owner's production direction before promotion. Preserve the same tested AAB.
Review proof is in `build/play_releases/SurveyCam-2.0.25-v55-alpha-in-review.jpg`
and `.txt`; detailed submission evidence is in [`LOGBOOK.md`](../LOGBOOK.md).

## v55 artifact and QA — 2 November 2026

**2.0.25+55** includes the portrait lens-switch fix, front landscape-start HUD
fix, a guarded fast-concat correction for variable average FPS, and mitigation
of the Play-reported OEM main-thread sensor dispatch ANR. Native sensors now
dispatch on worker loopers and deliver guarded results on the main looper.
Full evidence and unresolved GPU/ART ANR limits are in
[`LOGBOOK.md`](../LOGBOOK.md). Live Console production was **53 / 2.0.23**;
v54 is available on Alpha, while production remains v53.

Analyzer clean; **274 Flutter tests passed, 2 skipped**, and **17 Android unit
tests passed**. The signed secure candidate is
`build/play_releases/SurveyCam-2.0.25-v55.aab` (**127,151,734 bytes**), SHA-256
`D94898ADEE4EC62A106DFF44CFB029AF61F494A65688BA36511A3D1F97376B80`.
Bundletool validation, manifest 55 / 2.0.25, all 459 signed content entries and
the established upload certificate were verified. Mapping and checks are
archived next to the bundle. The earlier before-save-review v55 build is
superseded. The verified bundle has now been uploaded and submitted as described
above; approval and Alpha publication remain pending.

Second-device QA on M2103K19I / Android 13 confirmed installation, launch and
fully decodable saved back-to-front video with upright GPS/branding. Motorola
then reconnected and received QA version 55: both switch directions pass saved
frame inspection and full video/audio decode. Stop-to-gallery was **5.123 s**
back-to-front and **4.298 s** front-to-back, versus earlier indicative baselines
of **11.262 s** and **13.965 s**; logs confirm stream-copy concat for both.
These short debug checks are not a controlled performance benchmark or Play
billing QA. After the submitted Alpha release is approved/published, check
purchase/restore and promote the same tested AAB only under production
authorization. Do not rebuild solely for promotion.

## Orientation QA — 1 November 2026

Normal front-camera recordings started directly in either landscape direction
were reproduced on Motorola edge 60 stylus / Android 16 using installed v54:
the scene was upright but the GPS card and watermark were rotated 180 degrees.
The source fix now limits the front landscape HUD half-turn to portrait-start
recordings; landscape-start clips preserve the recording-relative orientation.
Upload and segment-health checks use the same rule. Analyzer is clean and
**273 Flutter tests passed, 2 skipped**, including four uploaded-raster checks
for landscape-left/right with mirroring on/off.

Fixed-device QA passed with the separate `com.baishalya.surveycam.qa` debug
package: saved front-camera video, GPS card and branding are upright in both
landscape directions and portrait, with mirroring off. All three H.264/AAC
clips decode completely. Mirror on/off raster checks pass automatically;
mirror-on device playback and portrait-start transitions remain additional
closed-track checks. Details and local evidence paths are in
[`LOGBOOK.md`](../LOGBOOK.md).

The owner requested the next release as **2.0.25+55**; see the current candidate
above. The archived v54 AAB below does not contain this landscape-start fix
and remains unchanged.

## Latest local release — 28 October 2026

Version **2.0.24+54** packages the portrait back-to-front recording fix. Realtime
segments must not receive the legacy front-camera 180-degree correction during
merging. The immediately preceding fix QA is reused: analyzer clean, **268 tests
passed, 2 skipped**; focused video suite **21 passed**. The secure paid release
script built `build/play_releases/SurveyCam-2.0.24-v54.aab` (**127,148,451 bytes**).
Bundletool validation passed; the manifest confirms **54 / 2.0.24** and package
`com.baishalya.surveycam`. Signature verification passed, all **459** signed
content entries authenticated, and the upload certificate matches prior releases.

SHA-256:
`1416CEC86C0BA6FC1CA1518CEDD71BB09558FAD2556AA871EAB2B1B0511C99C1`.
Build/verification logs, manifest, R8 mapping and release notes are saved beside
the versioned bundle. Paid gates use the existing HTTPS verifier; local Play
verification is disabled. Source free-launch defaults are unchanged.

Real-device QA and Play upload remain pending. Use the portrait lens-switch
checklist below before production promotion, and promote the exact tested AAB.
See [`LOGBOOK.md`](../LOGBOOK.md) for this session's build evidence. Live Play
status has not been rechecked; the older store state below is historical.

## Historical store log — 8 October 2026

Version **2.0.22+51** is built and submitted to **Alpha closed testing**; live
Publishing overview shows **Changes in review**. Managed publishing is on.
After approval, publish the Alpha changes, complete real-device QA, and promote
the exact tested artifact to production. Production remains **2.0.21+50**.

`monthly25` is Active in 175 regions: India ₹25/month; higher-price markets use
an INR49 conversion anchor; others INR25. Google Play supplies localized prices.
Monthly has no trial and customer plan changes use **Charge immediately**.
The annual plan and one-year launch trial are unchanged. The live verifier now
accepts both base plans. Full evidence: [`LOGBOOK.md`](../LOGBOOK.md) and
[`release-51.md`](../artifacts/monthly-plan/release-51.md).

The dated sections below are historical records, not the latest release status.

## AI start here: choose one action

If the owner's current request does not already say what to do, ask which of
these three jobs is wanted:

1. QA/testing only.
2. Generate the secure subscription AAB only.
3. Store action only: upload an existing AAB to Closed testing or promote the
   exact tested Closed release to Production.

The AAB command never runs analysis or the test suite, and the QA command never
generates an AAB.
When the owner says the current source has already been tested, build with the
default packaging-only command and record that QA was reused. Run fresh QA only
when explicitly requested, when source/dependency/build configuration changed
after the recorded QA, or when no usable QA evidence exists and the owner
chooses to run it. Upload and promotion reuse the existing artifact and must
never trigger a rebuild.

QA-only commands:

```powershell
flutter pub get
flutter analyze --no-pub
flutter test --no-pub
```

## Camera stability regression gate (September 2026)

The post-v48 source guards late native focus/photo replies after engine detach,
serializes recording transitions, and uses finalized video segments for lens
switches instead of rebinding an active CameraX 1.5.3 recorder. MediaStore,
storage and process-exit queries now run off the Android UI thread. Keep
`share_plus >=13.3.0` for its Android share-cache IO ANR fix.

Native regression tests (from `android/`):

```powershell
.\gradlew.bat :camera_android_camerax:testDebugUnitTest --tests '*SiteSnap*' --tests '*CameraControlTest' :app:testDebugUnitTest --tests '*BackgroundPlatformCallsTest'
```

Before rollout, test rapid record/stop, front/back switching followed immediately
by Stop/Home/lock, returning to the app, tap-focus then exit, and sharing a large
video. Verify saved segments, audio, overlays and front mirroring. Segment-based
switching may briefly pause capture and require background merging. Do not claim
the system-Binder/no-focused-window or missing-stack `nativePollOnce` ANRs are
resolved without new device/Play evidence. No store rollout is performed by QA.

### Portrait lens-switch orientation regression (28 October 2026)

Realtime CameraX segments already contain oriented camera pixels, GPS card and
branding. During background merging, never apply the legacy front-camera
portrait half-turn to a segment with `realtimeOverlayApplied=true`, including
when its strict health check degraded. The correction remains available only
for legacy, unmirrored, front-only portrait-up segments. Mixed-lens native files
also remain excluded. Keep these decisions centralized in
`VideoWatermarkProcessor.shouldApplyFrontCameraPortraitCorrection`.

Before promoting the new artifact, install it from Alpha and check saved-file
playback for each of these cases with the phone held portrait-up:

1. Start on back, switch to front, then stop. Both portions, GPS card and
   SurveyCam watermark must stay upright, with continuous playable audio.
2. Start on back, switch to front, switch back, then stop. Check all portions.
3. Start directly on front and stop; repeat with front-to-back switching.
4. Repeat with front video mirroring enabled and disabled. Verify the intended
   mirror behavior and readable overlays.
5. Repeat switch followed immediately by Stop, Home, or lock, then resume and
   check the finalized save. Also check both landscape orientations and
   portrait-down to guard existing orientation behavior.

Record device model/Android version, mirror setting and results. Automated
regressions cover the merge correction decision, queue marker persistence and
generated rotation filter; they do not establish a physical-device pass.

Validation recorded 2026-09-26: analyzer clean; 198 Flutter tests, 15 native
camera tests and 4 native background-IO tests passed. The 10 membership UI tests
also passed with `SURVEYCAM_FREE_LAUNCH_MODE=false`.

### Built-in Kotlin and Billing reply guard (30 September 2026)

Android now uses AGP 9 built-in Kotlin. Repo-owned build scripts in
`android/plugin_gradle/` migrate the five pinned legacy plugins without changing
their runtime source or editing pub cache. `settings.gradle` checks their
versions before substituting build scripts. Keep Flutter >=3.47 and the Kotlin
2.4.0 **apply false** compiler-classpath declaration: AGP 9.1's bundled Kotlin
2.2.10 fails Flutter 3.47's minimum-version check. No module applies legacy KGP.

A live Play Console review of **2–30 September 2026**, with data last updated
30 September at 03:30 as displayed by Play, found five active crash clusters:
two old v34 CameraX codec clusters, v31 FlutterJNI detach, v45 Billing duplicate
reply, and the Recorder STOPPING cluster affecting v34/v45/v48 (**13 events,
7 users**, last occurred 43 hours ago). These reports do not validate the
unreleased local fixes. The Recorder lifecycle and engine-detach patches remain
in place; their earlier device evidence is recorded below.

The v45 Billing report `8f7f528139f0d5d58702999debe53370` specifically shows
`Reply already submitted` in `queryProductDetailsAsync`. The current upstream
0.5.3 handler also has no completion guard. `android/billing_patch/` now wraps
the per-query callback with an atomic single-reply gate shared by success and
synchronous failure. Purchase/restore and entitlement behavior are unchanged.
The package is pinned at 0.5.3 and version-checked; review the patch on upgrades.

The **All ANRs** active list contains two reports, both v34, one event/user each:

- `ec9e87839035817b75219a12cad8b4f1`: sharing file-copy timeout, last occurred
  17 days ago. The installed `share_plus 13.3.0` moves share-cache IO to an IO
  dispatcher; keep the minimum package version above. Large-share device stress
  is still required before claiming production resolution.
- `ea9681da1e371fbbfc5086d558c382cf`: no-focused-window startup timeout, last
  occurred 22 days ago. Its Itel/Android 14 trace still waits in system Binder
  `setTaskDescription` during Flutter status-bar setup. No new actionable
  app-code root cause was established. The older missing-stack report remains
  unverified; it is not in the active list inspected today.

Validation: final analyzer clean; **207 Flutter tests**, **31 camera/platform-IO
tests**, and **48 Billing tests** (44 upstream handler tests plus 4 new
regressions) passed. New tests cover duplicate success, error then late success,
synchronous failure then late callback, and independent queries. The upstream
test-only `Log` stub is supplemented with `getStackTraceString` for the failure
case. KGP migration debug APK and final minified release APK builds passed
without the original KGP warning. The final local release APK is
`build/app/outputs/flutter-apk/app-release.apk` (2.0.20+49, default free-launch
configuration); it is not the secure paid AAB required for a store rollout.
No new physical-device QA, AAB upload, or Play rollout was performed.

Additional native Billing regression command (from `android/`):

```powershell
.\gradlew.bat :in_app_purchase_android:testDebugUnitTest --tests '*SiteSnapBillingReplyTest' --tests '*MethodCallHandlerTest'
```

### Startup task-description Binder mitigation (1 October 2026)

The owner requested a new **secure paid** release (annual199, existing verifier)
and the startup mitigation, superseding the free-launch default for this AAB.
Version is now **2.0.21+50**.

The exact Itel Android 14 trace in cluster `ea9681da1e371fbbfc5086d558c382cf`
is `FlutterActivity.onCreate -> PhoneWindow.setStatusBarColor ->
Activity.setTaskDescription -> ActivityClient -> BinderProxy.transactNative`.
The installed Flutter engine still invokes this window setter before API 35.
Android's window-color callback publishes optional Recents task metadata
synchronously, even when the color is unchanged.

Source references: [installed Flutter engine's startup setter](https://github.com/flutter/flutter/blob/5f77625673248ee5846fbcaf5d3e1a3878386fd7/engine/src/flutter/shell/platform/android/io/flutter/embedding/android/FlutterActivity.java#L817)
and [Android 14 window callback](https://github.com/aosp-mirror/platform_frameworks_base/blob/android-14.0.0_r1/core/java/com/android/internal/policy/PhoneWindow.java#L3857).

`MainActivity.setTaskDescription` now deliberately omits that optional RPC.
SurveyCam has a static manifest label/icon, so Android's default Recents identity
is sufficient. Actual status/navigation-bar updates still execute. Runtime
Recents title/icon/color overrides are intentionally ignored, including Flutter
application-switcher metadata and later SystemChrome color changes. Do not
replace this with a delayed main-thread call: that would move the same Binder
wait into another frame. If dynamic Recents branding is added, review this policy.

Regression tests exercise the real framework PhoneWindow callbacks on API 24,
34 and 35, with unpatched Activity controls on 34/35 proving that the RPC method
would otherwise be reached. They check that SurveyCam retains its window colors,
omits the framework task-description method on repeated updates, and also omits
Flutter application-switcher metadata. Run from `android/`:

```powershell
.\gradlew.bat :app:testDebugUnitTest --tests '*StartupTaskDescriptionTest' --tests '*BackgroundPlatformCallsTest'
```

This removes the app-side call found in the supplied startup ANR. It does not
prove all system Binder waits are resolved. No Itel physical-device reproduction
or post-release Play evidence is available; production resolution remains to be
confirmed after rollout. The missing-stack historical ANR remains unverified.

Fresh validation: analyzer clean, **207 Flutter tests**, **10 paid-mode
membership tests**, and **15 native app tests** passed (11 startup regressions
across API 24/34/35 plus 4 background-platform tests). The previously recorded
27 native CameraX and 48 Billing regressions remain applicable; their source
was not changed by this startup mitigation. No Android device stayed attached
for a new device smoke test. Logs are under `build/startup-binder-*.log`.

### Packaged release candidate: 50 (2.0.21)

Built 1 October 2026 with `tool/build_play_subscription_release.ps1`, preserving
the existing secure paid configuration: free launch disabled, local Play
verification disabled, `surveycam_pro` / `annual199`, existing launch offer,
public HTTPS verifier and production rewarded AdMob unit. The first build was
interrupted by a Gradle daemon stop command; the packaging retry succeeded
with daemon reuse disabled. No app source changed between the two attempts.

- Upload file: `build/play_releases/SurveyCam-2.0.21-v50.aab`
  (**126,654,465 bytes**, approximately 120.8 MiB).
- SHA-256: `f78a3c2397508c2ca41229e35277dd06b61fd800e750ea09a19e2d3137469329`.
- `bundletool 1.18.3 validate` succeeded. The manifest confirms package
  `com.baishalya.surveycam`, version 50 / 2.0.21, minSdk 24, targetSdk 36,
  MainActivity, SurveyCam label and the launcher icon.
- `jarsigner` reports `jar verified`; the upload certificate matches the v49
  release. An additional JarFile verification read and authenticated all
  **459 signed content entries**. Standard self-signed upload-key and ZIP
  stream-ordering diagnostics are retained in the signature log.
- Release bytecode contains a returning `setTaskDescription` override; R8's
  mapping retains this method in MainActivity. The original KGP warning is
  absent from the successful build log.
- R8 mapping: `build/play_releases/SurveyCam-2.0.21-v50-mapping.txt`.
- Suggested store notes: `build/play_releases/SurveyCam-2.0.21-v50-release-notes.txt`.
- Bundle validation, manifest and signature logs are saved alongside the AAB.
  No upload, review submission or rollout was performed.

### Historical physical-device failure: badd68f (27 September 2026)

Do not treat commit `badd68f` as release-cleared: its minified APK reproduced the
same `Recorder.onConfigured()` STOPPING assertion on a Motorola edge 60 stylus
running Android 16. This QA did not generate an AAB or change any Play release.

The test APK used the separate package `com.baishalya.surveycam.qa`, label
`SurveyCam QA badd68f`, local-only version `2.0.19-qa-badd68f` / code 49, debug
signing, and `SURVEYCAM_FREE_LAUNCH_MODE=true`. It is NOT Play version 49, and
does not validate billing/rewarded ads. The production v48 installation and its
data were not replaced, cleared, or uninstalled.

- First cold launch returned `Status: ok`, 1682 ms Activity launch time (not a
  camera-ready benchmark). Six non-empty QA videos were found in MediaStore,
  including a 29.157-second recording. Rapid capture taps were exercised, but
  some were gated while busy; six rapid cycles must not be claimed as passed.
- The remaining fatal crash occurred at 00:09:33 IST. Logs show front-camera
  recording, activity inactive at 00:09:26, camera/source detached at 00:09:28,
  Dart requesting Stop at 00:09:29, and a new surface requested while the native
  Recorder was still STOPPING at 00:09:33. `ApplicationExitInfo` independently
  records `APP CRASH(EXCEPTION)`. Native Activity/CameraX lifecycle rebinding is
  not serialized by the Dart session queue; this is the next investigation
  target, not a verified complete root-cause fix.
- Heavy tests were stopped at battery 15%, battery temperature 44 C and Android
  thermal status 3. Repeated cold-start, controlled switch/Stop/Home stress,
  media playback/audio/mirroring and large-share validation remain incomplete.
- Local evidence, mapping and APK are in ignored `build/phone_stress_20260926/`.
  APK SHA-256:
  `6d29d8e38110afce44e4c8e76c7bfaec9f4dfe118e295d6fa2008a0894070d78`.
  Keep raw logs/screenshots local; they may contain location/media details.
- Fresh `flutter analyze --no-pub` and all 198 `flutter test --no-pub` tests
  passed after recording these findings. Unit tests do not override the failed
  physical-device gate. Final QA exit history contains the recorded exception
  and a later background low-memory kill, with no ANR entry; that is not proof
  that the historical ANRs are fixed.

The two ambiguous Play ANRs were rechecked for the displayed last-28-day window:

- `ea9681da1e371fbbfc5086d558c382cf`: v34 (2.0.12), Itel A90 / Android 14,
  one user/event. No-focused-window trace waits in system Binder
  `setTaskDescription`, called by FlutterActivity status-bar setup. This shows
  where startup waited, not proof that the OS alone caused it or that it is fixed.
- `a6de15e9a91794d45b55e1a9282d0460`: v34 (2.0.12), Tecno Camon 40 / Android 16,
  one user/event; Play still says `Stack trace not available`. No actionable
  app-code root cause can be established from that report.

Neither report supplies evidence of recurrence on v48 in the displayed window,
but absence of reports does not establish a fix. Separately, the Recorder crash
cluster now lists v48 among affected versions (12 events / 7 users across the
cluster). That connected-device failure blocked `badd68f`; see the subsequent
targeted fix and verification below.

Android diagnostic guidance:
<https://developer.android.com/topic/performance/anrs/diagnose-and-fix-anrs>.
Input-dispatch `nativePollOnce` signatures can be late/idle samples; slow Binder
ANRs require system/thread evidence to distinguish app work from system delay.

### STOPPING fix and targeted device verification (27 September 2026)

The follow-up fix disables persistent recordings and binds CameraX through a
native lifecycle owner. Native `onPause` requests Stop before camera teardown;
if the Activity stops/resumes before Finalize, camera reactivation stays blocked
until Finalize. Both regular and realtime-overlay binds use that owner. This
does not block the Android UI thread or suppress the Recorder assertion.

The Dart lifecycle Stop is latched across coalesced Home/resume notifications,
so the finalized video still reaches the save path. The pinned
`camera_android_camerax 0.7.1+2` adapter also fails promptly if Finalize arrives
before Start instead of waiting forever for Start. Keep the native patches,
adapter and tests together when upgrading the camera plugin.

Device QA exposed a separate first-frame `double.clamp` error when MediaQuery
was temporarily zero-sized. Processing-bubble bounds now handle zero/small
windows; the final APK's startup log no longer contains that error.

Verification:

- `flutter analyze`: no issues. `flutter test`: **207 passed**.
- Native regression suite: **31 passed** (27 CameraX, 4 background IO).
- Final minified QA APK: `com.baishalya.surveycam.qa`, local-only version code
  50 / `2.0.19-qa-lifecycle-fix`, debug signing, free-launch mode. This is NOT a
  Play v50 release and does not test billing or real rewarded ads.
- APK SHA-256:
  `aba7b62af76a5eb5cc1041febb34630228d483e437f405380f81b0b13b3fffee`.
- Motorola edge 60 stylus / Android 16, final APK installed at 15:04 IST:
  recording/Home/resume, switch/Home, normal Stop, switch/immediate Stop, and
  startup/Home/resume followed by a successful new recording all completed.
  Five non-empty videos were saved: 876, 1719, 700, 566 and 500 ms. One initial
  automation attempt failed to select video mode and is not counted as a pass.
- Two saved samples contain 1080x1920 H.264 video and AAC audio; the switch/Home
  sample decoded without errors. This checks media integrity, not a full
  visual/audio-quality or front-mirroring certification.
- Final capture log contains no new fatal exception, STOPPING assertion or
  Flutter exception; exit history has no new crash/ANR since installation.
  The old 00:09 crash remains in historical exit records and was not cleared.
- Thermal state varied from 1 to 3. Long stress loops were stopped; after the
  owner's request to proceed, only brief targeted cases were run, with Home
  between cases. This is bounded reproduction testing, not a long soak or
  multi-device guarantee. The two ambiguous historical Play ANRs remain
  unverified, as do long recordings and large-share stress.
- Production v48 and existing data were untouched. The QA app remains installed.
  Evidence stays local under ignored `build/phone_stress_20260926/`:
  `qa-final-logcat.log`, `qa-final-exit-info.log`, `qa-final-media.log`,
  `stress-fixed-results.log`, `final-ui-fix-build-tests.log`, and
  `mapping-lifecycle-final.txt`. Do not publish location-bearing logs/media.

Use a secure paid AAB for the next closed release; never upload the QA APK.
Recheck purchase/restore and rewarded-ad flows through Play before production.

### Packaged release candidate: 49 (2.0.20)

Built 27 September 2026 with `tool/build_play_subscription_release.ps1`, using
secure purchase verification, free-launch disabled and the existing rewarded
AdMob unit. Play Console showed v48 on production and alpha during this check;
no upload, review submission or rollout was performed.

- Upload file: `build/play_releases/SurveyCam-2.0.20-v49.aab` (126,654,523 bytes).
- SHA-256: `73b957ec15462f62d35246df881a0af0c0bc73e06ff5408a18e122d23c241217`.
- `bundletool 1.18.3 validate` succeeded; the bundle manifest confirms package
  `com.baishalya.surveycam`, version code 49 / name 2.0.20, minSdk 24 and targetSdk
  36. The previous AAB also declares minSdk 24; this change does not lower it.
- Signature verification succeeded; signer matches the previous release AAB.
  `AD_ID` permission and the production AdMob application ID are present.
- Additional paid-mode membership UI tests: **10 passed**. Actual billing,
  rewarded-ad delivery and Play-install smoke testing remain closed-track QA.
- R8 mapping: `build/play_releases/SurveyCam-2.0.20-v49-mapping.txt`.

## Play Console subscription

| Item | Required value | Notes |
|---|---|---|
| Product ID | `surveycam_pro` | Must match `SURVEYCAM_PRO_PRODUCT_ID`. |
| Base plan ID | `annual199` | Auto-renewing, yearly billing, available in every intended country. |
| India base price | ₹199/year | Let Google Play create localized prices, then review them country by country. The numeric amount cannot literally be ₹199 in every currency. |
| Current annual offer ID | `launch-2m-free` | Play-managed **New customer acquisition**, two months free followed by the annual base plan. Play has no scheduled signup deadline. |
| Prior annual offer ID | `launch-1y-free` | Inactive for new signups. Continue verifying existing trial receipts. |
| Grace period/account hold | Enabled | Configure these in Play Console and make the verification service return the current entitlement state. |
| License testers | Owner plus QA accounts | Test accounts must accept the Play testing invitation. |

The app reads the title, trial phase, renewal price, and currency directly from
Google Play. Do not hardcode the displayed worldwide price.

## India rewarded ads

SurveyCam uses an explicit rewarded-ad choice for non-Pro users whose current
GPS country resolves to India. Other countries remain subscription-only. If
country or ad consent cannot be verified, the app fails closed to the Pro
option. Never replace this flow with surprise interstitials on camera launch,
the shutter, or navigation.

For the future app and console changes required to expand rewarded ads beyond
India, see [`all_country_ads_expansion_runbook.md`](all_country_ads_expansion_runbook.md).

| Item | Required value |
|---|---|
| AdMob Android app ID | `ca-app-pub-1529558529658186~9917498367` |
| Rewarded ad unit | `ca-app-pub-1529558529658186/7575240208` |
| Debug ad unit | Google's rewarded test unit, selected automatically in debug builds |

Before Closed testing, complete these console items:

1. In AdMob **Privacy & messaging**, publish the required consent message.
2. In Play Console **App content → Ads**, declare that the app contains ads.
3. Update Play Console **Data safety** for Google Mobile Ads data handling.
4. Test reward earned, early dismissal, no-fill/offline, consent, Pro ad bypass,
   and India/non-India behavior on Play-installed accounts.
5. Once the production Play listing is searchable, link the SurveyCam AdMob app
   to that listing and complete AdMob app readiness review.

## Secure purchase verification

Production subscription builds require an HTTPS endpoint passed as
`SURVEYCAM_PURCHASE_VERIFICATION_URL`. The endpoint must use the Google Play
Developer API on the server; a Play service-account credential must never be
included in the APK/AAB.

Current production verifier:

```text
https://baisalya-entitlement-api.baishalya1999.workers.dev/v1/google-play/verify
```

Request body:

```json
{
  "packageName": "com.baishalya.surveycam",
  "productId": "surveycam_pro",
  "purchaseToken": "token-from-google-play",
  "purchaseId": "optional-order-id"
}
```

Response body:

```json
{
  "valid": true,
  "active": true,
  "expiresAtMs": 1817673600000,
  "message": null
}
```

The server should validate the package, product, purchase state, expiry,
cancellation, grace period, account hold, and token ownership. It should inspect
acknowledgement state but allow a valid new unacknowledged purchase so the app
can acknowledge it immediately after verification.
Rate-limit the endpoint and log only redacted token identifiers. The app grants
Pro only after an active response and caches the result for a maximum seven-day
offline grace period.

## Build modes

| Purpose | Build command/configuration | Result |
|---|---|---|
| Current safe production rollout | Normal `flutter build appbundle --release` | Free-launch mode remains enabled; all prepared Pro features continue working. |
| Internal Play license test only | Add `--dart-define=SURVEYCAM_FREE_LAUNCH_MODE=false --dart-define=SURVEYCAM_ALLOW_LOCAL_PLAY_VERIFICATION=true` | Tests checkout/restore without a backend. Never promote this artifact to production. |
| Secure closed test and production | Run `tool/build_play_subscription_release.ps1` | Pro gates use the deployed verifier and local verification remains disabled. |

Other optional defines are:

```text
SURVEYCAM_PRO_PRODUCT_ID=surveycam_pro
SURVEYCAM_PRO_BASE_PLAN_ID=annual199
SURVEYCAM_PRO_OFFER_ID=launch-2m-free
SURVEYCAM_PRO_LAUNCH_OFFER_ENDS_AT=
SURVEYCAM_ADMOB_REWARDED_ID=ca-app-pub-1529558529658186/7575240208
SURVEYCAM_REQUIRED_UPDATE_GAP=2
SURVEYCAM_REQUIRED_UPDATE_PRIORITY=4
SURVEYCAM_REQUIRED_UPDATE_STALENESS_DAYS=14
```

## Generate the paid Play release

Play Console production releases use an Android App Bundle (`.aab`), not a
sideload APK. Increment the `+buildNumber` in `pubspec.yaml`, then run:

```powershell
.\tool\build_play_subscription_release.ps1
```

The command restores dependencies, builds the AAB, and records its size/hash.
It never runs `flutter analyze` or `flutter test`. Run the QA-only commands in
the earlier section as a separate action when fresh QA is requested.

The build command creates:

```text
build/app/outputs/bundle/release/app-release.aab
```

Equivalent command:

```powershell
flutter build appbundle --release `
  --dart-define=SURVEYCAM_FREE_LAUNCH_MODE=false `
  --dart-define=SURVEYCAM_ALLOW_LOCAL_PLAY_VERIFICATION=false `
  --dart-define=SURVEYCAM_PURCHASE_VERIFICATION_URL=https://baisalya-entitlement-api.baishalya1999.workers.dev/v1/google-play/verify `
  --dart-define=SURVEYCAM_PRO_PRODUCT_ID=surveycam_pro `
  --dart-define=SURVEYCAM_PRO_BASE_PLAN_ID=annual199 `
  --dart-define=SURVEYCAM_PRO_MONTHLY_BASE_PLAN_ID=monthly25 `
  --dart-define=SURVEYCAM_PRO_OFFER_ID=launch-2m-free `
  '--dart-define=SURVEYCAM_PRO_LAUNCH_OFFER_ENDS_AT=' `
  --dart-define=SURVEYCAM_ADMOB_REWARDED_ID=ca-app-pub-1529558529658186/7575240208
```

Never include the Google service-account JSON or private key in this command,
repository, APK, or AAB. The app bundle contains only the public HTTPS verifier
URL.

## Closed test to production without losing monetization

1. Upload the secure AAB to **Closed testing → Alpha** and send it for review.
2. Install through the closed-test Play link with a license tester.
3. Verify purchase, cancellation, pending payment, restore, reinstall, expiry,
   grace period, an offline/server-error retry, rewarded access, early ad
   dismissal, no-fill, Pro ad bypass, and India/non-India behavior.
4. Keep `surveycam_pro`, both active base plans (`annual199`, `monthly25`), and
   the current eligible offer `launch-2m-free` available. Preserve verification
   for existing `launch-1y-free` receipts.
5. From the tested Alpha release choose **Promote release → Production**. Promote
   the same artifact; do not rebuild it with different defines.
6. Review production countries and rollout, then send the production promotion
   for review. With Managed publishing on, publish after approval.

Promotion preserves the compiled paid configuration. Eligible new customers
see Google Play's two-month free trial at checkout, then renew at the annual
price shown by Play unless they cancel. Ineligible customers see the Play
price for the chosen plan. SurveyCam opens checkout when the user selects a
locked Pro feature.

Production promotion is a Play Console action only. Do not run Flutter tests or
the AAB build script during promotion; use the exact Alpha artifact and its
recorded version/hash.

## Safe rollout order

| Stage | Track/rollout | Required QA and exit condition |
|---|---|---|
| 1. Updater foundation | Release build 35 with free-launch mode; internal, closed, then staged production | Update check never blocks debug, non-Play installs, or offline users. Flexible update downloads and completes. |
| 2. Product setup | Play Console subscription and launch offer | Product and localized prices appear for license testers in every target region. |
| 3. Billing QA | Internal/closed track only | New purchase, pending payment, cancellation, restore after reinstall, multiple devices, offline cache, expiry, grace period, and account hold all pass. |
| 4. Monetization launch | Secure-verification build, 5% then 20%, 50%, 100% | Crash/ANR, checkout failure, verification error, restore failure, refund, and conversion dashboards stay healthy at each gate. |
| 5. Mandatory update | Publish a newer build to all intended users before enforcing it | Confirm Play returns the update on real Play-installed devices. Use update priority 4+ for an immediately required next build, or allow the two-build/14-day safety thresholds to apply. |
| 6. Rollback readiness | Keep the last good AAB and remote verification service backwards compatible | If billing or update metrics regress, halt the staged rollout. Do not disable an already-installed client by taking the verifier offline. |

Mandatory update state cannot be dismissed. If Google's immediate flow is not
allowed, the app opens its Play listing and stays blocked. An initial update
check failure does not lock an offline user; after a required update has been
confirmed in the current session, a retry failure cannot bypass it.

Official references:

- <https://developer.android.com/google/play/billing/integrate.html>
- <https://developer.android.com/google/play/billing/test>
- <https://support.google.com/googleplay/android-developer/answer/12154973>
- <https://developer.android.com/guide/playcore/in-app-updates>
- <https://developer.android.com/guide/playcore/in-app-updates/test>
- <https://support.google.com/googleplay/android-developer/answer/6346149>
