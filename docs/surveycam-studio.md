# SurveyCam Studio rollout

## Visit reports and team review · Local QA

Version 2.0.29 (59) gates capture with all five designs. The [English and Hindi listing draft](visit-plans-listing-draft.md) is separate from the v57 listing.

| Plan | What the customer gets |
| --- | --- |
| Free | Classic capture and previews of five Studio templates |
| Pro | Project folders, notes, Classic branding, proof reports, the existing stamp and signer fields |
| Studio | All Pro tools, five resizable branded designs, match a previous photo, Before & After PDFs, site checklist and separate client sign-off |
| Business | All Studio tools plus employee seats and admin-controlled branding. With the updated Worker, site warnings, review decisions, retake feedback and employee submission totals |

### Try the QA profiles

Open Premium in **SurveyCam QA 59**. These actions change a simulated plan only. They cannot cancel or renew a real Google Play subscription.

| Check | Action | Expected result |
| --- | --- | --- |
| Pro | Select Free in QA. In Personal, choose Monthly or Yearly. | Selecting the card changes the price and terms. Only the subscription button starts checkout. |
| Studio | Select Free and tap See Studio. | Monthly and yearly prices appear. Studio includes Pro. |
| Upgrade | Select a paid monthly or yearly Pro profile and tap See Studio. Repeat with Pro trial. | Only a matching paid period has a crossed-out price and a first-period discount. The regular renewal price remains visible. Trial profiles see standard prices. |
| Business | Select Free. In Business, choose a billing period and team size. | The team total updates. Tap Subscribe to review the size, recurring price and separate billing before confirming. |
| Cancel checkout | Choose a profile, reopen QA, turn on **Cancel next checkout**, then close the sheet. Try subscribing. | The app shows cancellation and keeps existing access. The next attempt can succeed. On Business, confirm the local order to trigger this simulation. Dismissing the confirmation leaves the switch armed. |

For Play license testing, verify checkout cancellation both before and after the return to the app, declined and pending payments, restore after restart, and turning off renewal. A cancelled checkout does not grant access. A verified subscription with renewal turned off keeps access through its paid period. Confirm the actual end date in Google Play. Test a real Studio replacement with a paid Pro plan and verify there is no second personal renewal. Use a separate Business purchase to verify admin management and employee access.

1. Select **Premium → QA → Studio**. Use **Camera → Templates → Match a previous photo** to align a new shot. The guide stays out of the saved media. Tap the same entry to remove it.
2. In Gallery, select two photos. Open **PDF → Studio report tools**. Switch on Before & After, check the preview order and swap if needed. Edit tasks, mark completed items, and enter a client name. Generate the PDF and have the client sign. The existing company signature is independent. Both are visible signature images. The checklist is scoped to this report.
3. Choose Business admin. Open **Business → Site boundary** to set or disable one site centre and radius (50–5000 m). Check the employee profile on or off site. The app warns if outside, uncertain or missing a recent fix. It never blocks stopping a recording. This is a foreground warning only.
4. As Business employee, share a Gallery report yourself and opt in to a review request. As admin, open **Business → Report reviews**, match its proof ID to the PDF appendix, then approve or request a retake. Reopen as the employee and refresh for the decision. A retake uses a newly generated report. No background photo uploads or push notifications.
5. The QA app simulates a team on one phone. The API counts submissions by linked seat over 30 days. Counts include repeat captures in different reports. They do not measure attendance or all camera activity. Employees see the most recent 100 submissions. Removing a seat also removes its history.

### Before enabling cross-device reviews

Apply `migrations/0002_site_reviews.sql` to the Business D1 binding before deploying the updated Worker. Test an owner and a linked employee on separate devices, including a removed seat and an older app build. Confirm public privacy disclosures, Data safety and review retention. Only after that, use the optional `-TeamReviews` switch of the secure release script to show team review marketing before purchase. The switch does not grant access. Signed-in accounts require a verified team response with `reviewTools`. Keep the existing paid product IDs, trial terms and localized Play prices.

The camera opens in Classic until a template is selected. The Templates button saves a choice across restarts. Free and Pro users can preview all five designs. Photo and video capture with either logo requires Studio or Business. A Studio logo is independent of both existing title and logo presets. An enabled custom classic preset remains a separate watermark. Switching templates does not migrate a Pro purchase or consume a new paid plan.

## Local QA changes after Alpha 57

In Templates, choose a new design. **Watermark size** appears immediately below the preview for Studio and Business, including linked seats. The range is 60% to 115% in 5% steps. Reset returns to 100%. Apply commits the choice. Classic is unchanged. Pro and free accounts use 100% even if an earlier Studio subscription saved a different size. The stored preference is local and restored when eligible.

All five cards use the same portrait and landscape reference. The maximum default width matches Classic's 75% text width plus 3% padding on each side. Tall cards have a 40% height limit relative to the short side before the user scale is applied. The layout measures the complete location and notes, then wraps text and positions the remaining rows.

Templates → Colors & opacity and Overlay Settings → Visual Appearance share the same saved controls. Swatches select the custom palette. Use template colors restores the original design without erasing Classic settings. Low contrast text is adjusted for legibility. Opacity changes panels while keeping the logo, map and text visible. White and black are free. Premium colors retain their existing Pro and reward rules.

Map Pin shows 64% of the tile's longer axis, previously 42%. Roads stays the default. Selecting Satellite and applying with coordinates enabled requests a 256 px true-colour [ESA WorldCover 2021](https://esa-worldcover.org/en/data-access) Sentinel-2 tile via [Terrascope WMTS](https://wmts.terrascope.be/?SERVICE=WMTS&REQUEST=GetCapabilities). This is historical imagery. The app draws the current pin locally. Missing imagery falls back to OpenFreeMap, then GPS-only. Both sources share the 24-file cache with distinct names. The full satellite credit is in Map Pin → Satellite → Map credits. The image uses the 2021 [dataset citation](https://doi.org/10.5281/zenodo.7254221) and license reference in a single line. Confirm that the compact citation is acceptable for standalone media before production. The source is licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

Check the public privacy disclosure, Data safety and store copy for Terrascope before releasing a new build. Keep the v57 listing kit paired with its existing binary.

## Store and verifier

- Keep `surveycam_pro`, `monthly25`, `annual199`, `launch-1y-free` and `launch-2m-free` unchanged.
- SurveyCam changes are deployed in `baisalya-entitlement-api` with a separate D1 team database. The Worker matches the exact product and requires Play to return an allowed base plan with either standard pricing or a matching one-period upgrade offer.
- Use a separate auto-renewing product `surveycam_studio`. The India prices are ₹49 for `monthly49` and ₹499 for `annual499`. Checkout displays the localized renewal prices from Play. Studio includes Pro benefits. Both products have separate restore handling, expiry and storage. A confirmed upgrade passes the current purchase into Play as a replacement.
- Build paid releases with `tool/build_play_subscription_release.ps1`. The source default keeps Play checkout off. Never accept a Studio receipt through local-only verification.
- Map Pin sends the requested map area to OpenFreeMap when coordinates are enabled. The device draws the exact pin, caches up to 24 small tiles and includes OpenMapTiles and OpenStreetMap credits. Review the published privacy disclosure before release. See [OpenFreeMap attribution](https://openfreemap.org/#attribution).

## Closed testing

1. Update a Play-installed Pro build in place. Check both older and newer trial receipts, active Pro monthly and annual, both custom presets, and a free account. Verify that Pro alone cannot replace the Studio badge.
2. Open each template, then compare camera, photo preview, saved JPEG, realtime video and fallback video. Check portrait, landscape, selfies, notes, units, DMS, disabled GPS, offline capture and missing sensors.
3. Preview both logo options on Free and Pro. Dismiss the prompt to cancel capture. Choose **Use Classic** to switch back to Classic and retain the saved logo. Confirm that the next capture does not prompt again. Stopping video must never show checkout.
4. Verify both Studio plans with Play license testers. Check checkout cancellation, pending payment, restore after reinstall, expiry, refund, grace period and offline use. Confirm checkout never starts a recording by itself.
5. Check a Play-confirmed replacement for each billing period, including remaining credit and the next billing date. Ensure there is one personal renewal. Check the separate legacy Pro receipt if both products already exist on the device. Promote only the tested artifact.

## Worldwide activation, 20 December 2026

Play Console shows 175 regions on each new plan and offer. Both Studio plans, both upgrade offers and all eight Business plans are active. Google Play approved 2.0.27 (57) and the release was published to the existing closed Alpha track. It is available to selected testers in one region. Production stays on version 56. Indian prices are exact overrides. Use Play prices elsewhere. For Serbia, the introductory monthly price is RSD 10 because automatic rounding matched the full RSD 49.

| Paid Pro base | One redemption | First Studio period | Following periods |
| --- | --- | --- | --- |
| monthly25 | pro-month-10 | ₹10 for one month | ₹49 monthly |
| annual199 | pro-year-149 | ₹149 for one year | ₹499 yearly |

Google Play must return the upgrade offer for the matching billing period. The verifier must also identify an active paid base phase. The app shows standard Studio pricing during a free trial or an unknown phase. Verify upgrade eligibility on other purchase surfaces before production. Play applies remaining credit at checkout, which can change the renewal date.

## Business

The camera Templates sheet opens SurveyCam Business. One purchasing administrator can reserve employee seats, set a common logo and template, apply a project label and revoke employees. Business is separately billed. Joining a team does not cancel personal subscriptions.

| Seats | Monthly | Annual |
| --- | --- | --- |
| 5 | ₹199 | ₹1,999 |
| 10 | ₹349 | ₹3,499 |
| 25 | ₹749 | ₹7,499 |
| 50 | ₹1,299 | ₹12,999 |

Products use surveycam_business_ followed by the seat count. Their base plan IDs are monthly and annual. Seat reservations expire after 24 hours. Each invite can be used once. A linked device refreshes on startup and resume, then every 10 minutes in the foreground. A verified session lasts at most 15 minutes offline. The administrator must refresh after renewal. A revoked purchase can retain its last verified entitlement through the recorded expiry if the owner never reconnects. Implement Play events before broad release if instant refund enforcement is required. A new purchase token creates a separate team.

Before launch, test with two Play devices, including timed expiry, brand changes and seat replacement. Verify privacy disclosures for team data and location map requests. No real purchase or camera recording was made by automated checks.
