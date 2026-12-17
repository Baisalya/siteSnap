# Sensor dispatch mitigation

Play cluster `ffb8fbb47d5d47067b9a81d4cb75ed55` (v53, POCO C75,
Android 14) blocks the UI thread in OEM `SystemSensorManager` sensor dispatch,
which calls `DisplayManager.getDisplays` through Binder before the listener.

These small source replacements retain sensors_plus 7.1.0 and flutter_compass
0.8.1 APIs, move framework dispatch onto dedicated HandlerThreads, and post
EventSink results to the main looper. Cancel/detach invalidates the listener
before unregistering and quitting the worker, dropping late results. Compass
filter state belongs to each subscription and sensor values are copied before
Android reuses them. Rotation-vector devices no longer register unused fallback
accelerometer/magnetometer listeners. MainActivity's one-shot environment reads
also register with a worker handler and retain main-thread result handling.

`android/settings.gradle` guards upstream versions. `android/build.gradle`
replaces only the two source files without editing the pub cache. Licenses are
included here. Native regression coverage is in `SensorDispatchTest.kt`.

This is a mitigation for the reported dispatch path, not proof that the OEM
system service or all production ANRs are fixed. Confirm on affected hardware
and monitor Android vitals after the tested bundle is released.
