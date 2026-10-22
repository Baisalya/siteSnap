# SurveyCam Play Console subscription runbook

This setup lets the trial change in Google Play Console without publishing an
app update. The app reads the active `annual199` subscription offer from Google
Play and falls back to an eligible active free-trial offer on that base plan.
The server must allow the selected offer ID before activation.

## Current status — 8 October 2026

`monthly25` is Active in 175 regions, no trial: India ₹25/month, higher-price
markets use INR49 as the conversion anchor, others INR25. Customer plan changes
use **Charge immediately**. `annual199` and `launch-1y-free` remain Active.
The server accepts both base plans and currently allows only `launch-1y-free`
as an offer. Add and test a new offer in the API allowlist before activating
either future draft below; changing Console alone is insufficient.

Version **2.0.22 (51)** is in review for Alpha closed testing. Managed publishing
is on, so publish the approved Alpha changes after review. Production remains
**2.0.21 (50)**. See `../LOGBOOK.md` for validation and artifact details.

## Prepared offers

| Offer ID | Trial | Current status | Intended use |
| --- | --- | --- | --- |
| `launch-1y-free` | 1 year | Active | Current launch offer |
| `launch-2m-free` | 2 months | Draft | Use from February 2027 |
| `standard-7d-trial` | 7 days | Draft | Use from April 2027 onward |

All three offers belong to subscription `surveycam_pro`, yearly base plan
`annual199`, and target new customers who have never had this subscription.

## Switch to the two-month trial on 12 February 2027

1. Open Play Console.
2. Select **SurveyCam - Location & Geo Tag**.
3. Open **Monetize with Play → Products → Subscriptions**.
4. Open **SurveyCam Pro** (`surveycam_pro`).
5. Open `launch-2m-free`, click **Activate**, and confirm.
6. Open `launch-1y-free`, click **Deactivate**, and confirm.
7. Return to the subscription list and verify that `launch-2m-free` is Active
   and `launch-1y-free` is Inactive.

## Switch to the seven-day trial on 12 April 2027

1. Open the same **SurveyCam Pro** subscription page.
2. Open `standard-7d-trial`, click **Activate**, and confirm.
3. Open `launch-2m-free`, click **Deactivate**, and confirm.
4. Verify that `standard-7d-trial` is Active and the other trial offers are
   Inactive.

## Important behavior

- Keep only one free-trial offer active at a time. This makes the offer shown
  by the app deterministic.
- Deactivating an offer affects only new purchases. Anyone who already started
  a one-year or two-month trial keeps the trial terms they accepted.
- Do not deactivate the `annual199` base plan. Only switch its offers.
- Trial activation/deactivation can use the existing app's offer fallback,
  but the API allowlist must accept the newly selected offer first.
- The HTTPS purchase-verification endpoint is live. Keep local verification
  disabled in closed-test artifacts intended for promotion to production.

## Closed-test build flags

Use the same secure settings for closed testing and its promoted production artifact:

```text
--dart-define=SURVEYCAM_FREE_LAUNCH_MODE=false
--dart-define=SURVEYCAM_ALLOW_LOCAL_PLAY_VERIFICATION=false
--dart-define=SURVEYCAM_PURCHASE_VERIFICATION_URL=https://baisalya-entitlement-api.baishalya1999.workers.dev/v1/google-play/verify
--dart-define=SURVEYCAM_PRO_MONTHLY_BASE_PLAN_ID=monthly25
```

Use `tool/build_play_subscription_release.ps1` so the closed-test and promoted
production artifact use the same paid configuration. After closed-track billing
QA passes, use **Promote release → Production** on that Alpha release instead of
building a different AAB. The promoted app will keep asking for Google-verified
Pro entitlement whenever a locked Pro feature is opened.

## Closed-test billing checklist

1. In the developer-level Play Console, open **Settings → License testing**.
2. Select the same email lists used by **Closed testing - Alpha** and keep the
   license response set to `RESPOND_NORMALLY`.
3. On an ARM64 Android phone, sign in to Google Play with an account from one
   of those lists.
4. Join the test at
   `https://play.google.com/apps/testing/com.baishalya.surveycam`, then install
   or update SurveyCam from Google Play.
5. Start the Pro checkout and close/back out of the Google Play sheet. Verify
   that the subscription button stops loading and can be tapped again without
   restarting the app.
6. Start checkout again and use Google Play's declining test payment method.
   Verify that an error appears, the button stops loading, and retry works.
7. Also complete one successful test purchase, reopen the app, and verify that
   Pro restores correctly. Cancel the test subscription in Google Play and
   confirm the entitlement refreshes after Play reports the change.

Historical note: the old version 40/39 mixed Alpha release was not suitable for
production promotion. Current candidate 51 supersedes that old instruction;
promote only the exact current candidate after its device QA passes.
