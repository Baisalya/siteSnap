# SurveyCam Play Console subscription runbook

This setup lets the trial change in Google Play Console without publishing an
app update. The app reads the active `annual199` subscription offer from Google
Play and falls back to an eligible active free-trial offer on that base plan.
The server must allow the selected offer ID before activation.

## Current status — 13 December 2026

`monthly25` is Active in 175 regions, no trial: India ₹25/month, higher-price
markets use INR49 as the conversion anchor, others INR25. Customer plan changes
use **Charge immediately**. The yearly `annual199` plan and its `launch-2m-free`
offer are active. The verifier accepts both base plans and both the current
two-month offer and the earlier one-year offer. Add and test any future offer
in the API allowlist before activation.

Production is **2.0.25 (55)**. See [`LOGBOOK.md`](../LOGBOOK.md) for the latest
Alpha release and validation details.

## Prepared offers

| Offer ID | Trial | Current status | Intended use |
| --- | --- | --- | --- |
| `launch-1y-free` | 1 year | Inactive | Preserve verification for existing subscribers |
| `launch-2m-free` | 2 months | Active | Current offer, with no scheduled end |
| `standard-7d-trial` | 7 days | Draft | Requires verifier support and owner approval |

All three offers belong to subscription `surveycam_pro`, yearly base plan
`annual199`, and target new customers who have never had this subscription.

## Switch to the seven-day trial when authorized

1. Open the same **SurveyCam Pro** subscription page.
2. Verify that the deployed API accepts `standard-7d-trial` and existing receipts.
3. Open `standard-7d-trial`, click **Activate**, and confirm.
4. Open `launch-2m-free`, click **Deactivate**, and confirm.
5. Verify that `standard-7d-trial` is Active and the other trial offers are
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
--dart-define=SURVEYCAM_PRO_OFFER_ID=launch-2m-free
--dart-define=SURVEYCAM_PRO_LAUNCH_OFFER_ENDS_AT=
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

Promote only the exact current Alpha candidate after its device QA passes.
