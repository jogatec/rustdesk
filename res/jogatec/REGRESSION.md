# Regression surface

- `flutter/lib/main.dart`: wraps only the main interactive app in the campaign shell and chooses the TV home on Android TV; service entry points and auxiliary remote windows are not wrapped.
- `flutter/lib/common.dart`: a non-awaited campaign notification on outgoing connection entry points; no connection data, credentials or transport code is changed.
- `flutter/pubspec.yaml`/lock: pinned Ed25519 implementation plus direct SHA256 dependency, required for signed manifests and integrity checks.
- Android `build.gradle`: JOGATEC application identity and explicit unsigned fallback only when persistent signing is absent; no debug key for published packages.
- Android manifest/resources/MainActivity and notification/accessibility display strings: branding, TV launcher/hardware declarations and local TV capability detection only. Namespace/JNI package remains upstream to preserve FFI symbol compatibility; distribution applicationId is JOGATEC.
- New feature modules contain campaign/cache/timing, TV navigation and update validation. Campaign and update failures never alter the support configuration.
- Workflows reuse the Windows Rust DLL and bridge from the verified canonical-key build. Android compiles Rust once per ABI and Flutter once for a universal package. Rust communication core, ID storage, settings and address-book code are unchanged.
- Physical OS/device compatibility, OEM capture/control and installation/update preservation must be confirmed in pilot before broader distribution. Matrix states build evidence separately from real runtime testing.
