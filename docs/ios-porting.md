# iOS / iPadOS port plan

This document tracks the native iOS port of Zero Hour Reforged. The target is an arm64 iOS app using SDL3's Metal GPU backend; it is not a Wine wrapper and it does not reuse the Android APK.

## Device and release target

- Initial device: iPad mini 6 (Apple A15), arm64.
- Minimum deployment target: iOS 16.0.
- Renderer: SDL3 GPU with Metal.
- First deliverable: a development .app / unsigned IPA containing the engine and the fork overlay, but no EA game archives.
- Game data remains the player's own files. The app must expose a clear Files-app import path inside its sandbox.

## Work stages

### I0 — platform and toolchain
- Add an explicit `ZH_PLATFORM_IOS` CMake platform while retaining the shared POSIX device layer.
- Keep macOS-only bundle scripts and macOS deployment flags out of iOS builds.
- Add an iOS arm64 toolchain/configuration and a macOS GitHub Actions runner that can configure and compile the iOS target.
- Cross-build FFmpeg for iOS arm64 (the current POSIX FFmpeg helper only describes macOS/Linux and Android).

### I1 — application entry and lifecycle
- Verify SDL3's iOS entry-point path for the pinned SDL3 revision.
- Build a real iOS application bundle with its own Info.plist, launch assets, orientation policy and bundle identifier.
- Handle suspend/resume and foreground/background transitions without leaving the GPU device bound to a stale drawable.

### I2 — sandbox and game-data import
- Use the app's Documents directory as the writable user-data area.
- Expose Documents through the iOS Files app; the engine creates a visible README on first launch.
- Detect `My Apps/Zero Hour Reforged/` and its sibling `My Apps/Generals/`; the two game folders stay side by side.
- Resolve the game root from the sandbox; never assume a desktop working directory or external filesystem path.
- Keep the engine overlay separate from user-provided game archives.

### I3 — touch and display
- Reuse the SDL finger-event path and audit the existing Android two-thumb controls for iPad layouts.
- Add iPad-safe scaling, safe-area handling, landscape orientation and multitouch testing.
- Preserve mouse/keyboard support for external accessories.

### I4 — packaging and validation
- Produce an arm64 .app and an unsigned IPA artifact for external signing.
- Validate bundle structure, linked frameworks, Metal shader compilation, archive discovery and startup without game data.
- Test on a physical iPad before calling the port playable.

## Known gaps at the start

The bootstrap now adds iOS platform detection, an arm64 app-bundle target, an iOS Info.plist, and an FFmpeg cross-build path. These changes have not yet been compiled on a macOS runner. The game still shares the desktop POSIX entry point; UIKit lifecycle, iOS file import, and runtime path resolution remain unfinished, so the current IPA target is only a compile/package milestone and must not be called playable.

## Status

- [x] Dedicated branch created: `ios/port-bootstrap`
- [x] Repository write access confirmed
- [x] Initial source audit completed
- [x] Initial iOS CMake platform detection and arm64 app-bundle target
- [x] iOS FFmpeg cross-build flags (not yet validated on a Mac runner)
- [x] Unsigned IPA packaging script and iOS Info.plist
- [x] Codemagic workflow for branch builds and tag-triggered MEGA IPA uploads
- [ ] First successful Codemagic iOS compile
- [ ] SDL3 / UIKit application lifecycle validation
- [x] Files-app Documents visibility and `My Apps/Generals` + `My Apps/Zero Hour Reforged` sibling-folder discovery (physical-device validation pending)
- [ ] Touch UI audit
- [ ] IPA installation/signing and physical-device validation


## Codemagic MEGA publishing

The `ios-dev-ipa` workflow uploads each successful unsigned IPA to MEGA when the `mega_credentials` environment-variable group is configured in Codemagic. Add `MEGA_EMAIL` and `MEGA_PASSWORD` as Secret variables in that group. `MEGA_REMOTE_DIR` is optional; it defaults to `/ZeroHourReforgedBuilds`. The workflow also keeps the IPA as a Codemagic artifact and writes the public link to `build-ios/MEGA-link.txt`.
