# SurveyCam logbook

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
