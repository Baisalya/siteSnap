# Billing product-query callback guard

`MethodCallHandlerImpl.java` is derived from `in_app_purchase_android 0.5.3`
(BSD-3-Clause; original license included). Only `queryProductDetailsAsync` is
changed: all completions for one query share an atomic single-reply callback,
including synchronous failures. A duplicate/late Billing callback cannot reply
twice to a Pigeon message. A separate query has a separate completion gate.

This addresses Play cluster `8f7f528139f0d5d58702999debe53370`, whose v45 stack
shows `Reply already submitted` from this product-query listener. It does not
change product selection, purchase/restore logic, Billing SDK version, or
entitlements. The root build substitutes the handler without editing pub cache;
settings reject a package version change until this patch is reviewed.

Regression tests exercise duplicate success, error followed by late success,
synchronous failure followed by a callback, and independent queries. Run from
`android/`:

```powershell
.\gradlew.bat :in_app_purchase_android:testDebugUnitTest --tests '*SiteSnapBillingReplyTest' --tests '*MethodCallHandlerTest'
```

Device/Play testing of purchases and restore is still required before rollout.
