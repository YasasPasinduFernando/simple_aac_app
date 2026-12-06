# Performance & Memory Report — Simple AAC v2.0.0 (`2.0.0+19`)

## 1. Build Mode & Manifest Audit
- **Release-Mode DEV APK (`SimpleAAC-v2.0.0-Final-DEV-v19.apk`):** `lk.yasas.simpleaac.dev`, `versionCode=19`, `NOT debuggable` (R8 minified, AOT `libapp.so`).
- **`largeHeap` Check:** Verified `android:largeHeap="true"` is **NOT** enabled in `AndroidManifest.xml`.

## 2. True Release-Mode Galaxy A34 (`SM_A346E`) Measurements
| Metric | Profile DEV (`+17`) | Release-Mode (`+18`) | Release-Mode (`+19`) |
|---|---|---|---|
| **Cold Start (`am start -W`)** | Not measured | `1248 ms` | **`409 ms`** (`WaitTime: 413 ms`) |
| **Idle TOTAL PSS (`dumpsys meminfo`)** | `287,763 KB` (~`281 MiB`) | `239,187 KB` (`233.6 MiB`) | **`230,671 KB` (`225.3 MiB`)** |
| **Idle TOTAL RSS** | Not recorded | `336,554 KB` (`328.7 MiB`) | **`324,685 KB` (`317.1 MiB`)** |
| **Idle Java / Native / Graphics** | Not recorded | `26,048` / `35,220` / `112,138 KB` | **`25,212` / `34,100` / `109,657 KB`** |
| **Crashes / ANRs / OOMs (`logcat`)** | — | `0` | **`0`** |

## 3. Low-RAM Hardware Status
- **1 GB / 2 GB Physical Devices & Emulators:** **NOT TESTED** (no physical low-RAM hardware attached; local Android SDK has no emulator binary or system images).
