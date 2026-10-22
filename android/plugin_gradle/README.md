# Pinned plugin built-in Kotlin migrations

These build scripts are derived from the package versions below. They remove
the legacy Kotlin Android plugin and redundant plugin buildscript classpaths.
AGP 9 supplies built-in Kotlin; the root build sets Java/Kotlin targets to 17.
Flutter >=3.47 is required. The settings-level Kotlin 2.4.0 `apply false`
declaration upgrades AGP 9.1's bundled 2.2.10 compiler to meet Flutter's minimum;
none of the Android modules apply legacy KGP.
Runtime source code, native dependencies and camera versions are unchanged.

| Package | Version | License |
| --- | --- | --- |
| camera_android_camerax | 0.7.1+2 | BSD-3-Clause |
| ffmpeg_kit_flutter_new_https_gpl | 2.6.2 | LGPL-3.0 (native HTTPS/GPL variant retains its own GPL obligations) |
| flutter_foreground_task | 9.2.2 | MIT |
| in_app_update | 4.2.5 | MIT |
| safe_device | 1.4.1 | MIT |

Original package licenses are included alongside these scripts. Settings select
these scripts as each plugin's build file while preserving its upstream project
directory, so relative source/manifest/resource/ProGuard paths still work. The
pub cache is never modified. Version checks fail explicitly when a dependency
changes: compare its new upstream build script and update or remove the patch.
Remove a patch once its upstream package migrates, after camera/runtime QA.

Migration reference:
https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-plugin-authors
