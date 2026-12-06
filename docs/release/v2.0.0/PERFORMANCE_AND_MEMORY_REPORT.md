# Performance & Memory Report — Simple AAC v2.0.0 (`2.0.0+18`)

## 1. Build Mode Verification
- **True Release-Mode DEV APK (`SimpleAAC-v2.0.0-Final-DEV.apk`):**
  - `package="lk.yasas.simpleaac.dev"`, `versionCode=18`, `versionName="2.0.0"`, `NOT debuggable` (R8 minified, AOT `libapp.so`), signed with `Android Debug` (`SHA-1: 22e77b722fb06ba5f253d06d42b7b884dfac8a59`).
- **`largeHeap` Check:** Verified `android:largeHeap="true"` is **NOT** enabled in `AndroidManifest.xml`.

## 2. True Release-Mode Galaxy A34 (`SM_A346E`) Measurements vs Profile Baseline
| Metric | Profile DEV (`2.0.0+17`) | True Release-Mode (`2.0.0+18`) | Delta |
|---|---|---|---|
| **Cold Start (`am start -W`)** | Not measured | `TotalTime: 1248 ms` (`WaitTime: 1288 ms`) | — |
| **Warm/Hot Resume (`am start -W`)** | Not measured | `TotalTime: 118 ms` (`WaitTime: 125 ms`) | — |
| **Idle TOTAL PSS (`dumpsys meminfo`)** | `287,763 KB` (~`281 MiB`) | **`239,187 KB` (`233.6 MiB`)** | **`-48,576 KB` (`-47.4 MiB`)** |
| **Idle TOTAL RSS** | Not recorded | `336,554 KB` (`328.7 MiB`) | — |
| **Idle Java / Native / Graphics** | Not recorded | `26,048 KB` / `35,220 KB` / `112,138 KB` | — |
| **Post-Navigation TOTAL PSS** | Not recorded | **`212,741 KB` (`207.8 MiB`)** | **`-26,446 KB` vs Idle** |
| **Post-Navigation Java / Native / Graphics** | Not recorded | `5,136 KB` / `39,180 KB` / `96,938 KB` | — |
| **Crashes / ANRs / OOMs (`logcat`)** | — | **`0` in `lk.yasas.simpleaac.dev`** | — |

## 3. Low-RAM Hardware & Remaining Performance Gates
| Gate | Status | Notes |
|---|---|---|
| 1 GB / 2 GB Physical Low-RAM Devices | **NOT TESTED** | No 1 GB / 2 GB physical hardware available. |
| 1 GB / 2 GB Android Emulator | **NOT TESTED** | Local Android SDK (`/home/yasas/.local/opt/android-sdk`) has no `emulator/` binary or `system-images/` installed. |
| Bounded Backup/Import Memory Guards | **PASS** | Streaming chunked I/O (256 KiB / 64 KiB, 250 MiB cap) verified in automated tests. |
