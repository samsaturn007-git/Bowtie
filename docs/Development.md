# Developing Bowtie

Run these scripts from the repository root. No Xcode project is required. For the prebuilt DMG, see [Install](../README.md#install).

## Build from source

You’ll need an **Apple silicon Mac running macOS 14 or later**, Apple Command Line Tools with the **macOS 26 SDK or newer**, Git, and **Rust 1.97.1+** with Cargo. The first build downloads the pinned engine and its dependencies from GitHub and crates.io. [Scripts/sparkle.sh](../Scripts/sparkle.sh) downloads Sparkle 2.11.1 from its GitHub release, checks the archive against a pinned SHA-256 digest and caches the framework in .build.

```sh
git clone https://github.com/samsaturn007-git/Bowtie.git
cd Bowtie
Scripts/build.sh
Scripts/test.sh --engine
```

After the checks pass, quit any running copy of Bowtie and install the app.

```sh
Scripts/install.sh
open /Applications/Bowtie.app --args --playground
```

The installer backs up the previous app under `.build/` before replacing it.

## Build and packaging

`Scripts/build.sh` builds the window engine, compiles the native interface and packages an ad hoc signed app in `dist/Bowtie.app`. The packaging script also creates `dist/Bowtie.zip`. Both outputs are local builds. The downloadable DMG uses the same ad hoc signing process. Developer ID signing and Apple notarization are separate steps.

The [engine script](../Scripts/engine.sh) prefers a Rust toolchain in `.build/rustup/toolchains/stable-aarch64-apple-darwin` and otherwise uses PATH. It fetches [Paneru at the pinned revision](https://github.com/karinushka/paneru/tree/b23d219c1158eaa16695014aab3fb8ecbaf396c3), applies [Bowtie.patch](../Engine/Bowtie.patch) and [Displays.patch](../Engine/Displays.patch) in order, then copies [bridge.rs](../Engine/bridge.rs) into the checkout. Packaging copies the [upstream license](../Engine/Paneru-LICENSE.txt) into the app. The helper runs with its own Mach service and receives a graceful exit request on shutdown.

## Create a disk image

The release build sets `MACOSX_DEPLOYMENT_TARGET=14.0` and `RUSTFLAGS="--remap-path-prefix=$HOME=/build"` before running `Scripts/build.sh` to keep the local home path out of Rust diagnostics. When updating the engine, review the bundled [third-party notices](../Engine/ThirdPartyNotices.txt) against the locked dependencies.

After testing the app, use Python 3 and dmgbuild on macOS to package it with the Finder background and Applications shortcut.

```sh
python3 -m venv .build/dmg-tools
.build/dmg-tools/bin/python -m pip install dmgbuild==2.0.0
.build/dmg-tools/bin/dmgbuild -s Scripts/dmg.py Bowtie dist/Bowtie-Apple-Silicon.dmg
hdiutil verify dist/Bowtie-Apple-Silicon.dmg
(cd dist && shasum -a 256 Bowtie-Apple-Silicon.dmg > Bowtie-Apple-Silicon.dmg.sha256)
```

Mount the finished DMG, drag the app to a temporary directory, and verify the copied app and its helper with `codesign --verify --deep --strict --verbose`. Check the release version before uploading both files.

## Interface

The switcher uses Liquid Glass on macOS 26 and later and standard materials on earlier versions. Motion and translucency follow the Mac’s Reduce Motion and Reduce Transparency settings. The first launch after an update shows the workspace even with automatic resume enabled. To start in the playground for one launch, quit Bowtie and run `open /Applications/Bowtie.app --args --playground`.

## Checks without live tiling

`Scripts/test.sh` alone runs local layout, shortcut, settings and routing checks. The `--engine` flag also parses all the action commands, generated configurations and layout operations with the packaged Rust binary without attaching to a desktop. `Scripts/preview.sh` renders the SwiftUI views to PNGs in `.build`. Add `--popover` to briefly display a temporary status item and test its position and size across nine states using simulated windows. Use `--menu-only` for just the menu checks.

## Input and window tests

Run `Scripts/engine-tests.sh` after building to run the patched engine suite with an isolated home directory. Pass `swipe scroll paging trackpad gesture` to focus on input handling. `Scripts/transport-test.sh` sends Carbon events inside the test process and checks each action ID. It does not simulate system keystrokes. Pass the absolute path of the packaged BowtieWindows helper to also measure snapshot round trips and test recovery from a rejected command while Bowtie is running.

With Bowtie stopped, run `Scripts/transport-test.sh --check-registration` to register and release all default shortcuts and list any conflicts. The menu preview checks the rendered buttons on initial display and reopen. For the installed app on the primary display, compile `swiftc Tests/MenuFrames.swift -o .build/menu-frames` and use `.build/menu-frames --open` or `--closed` after toggling the menu to check its bounds and visibility.

## Live verification

Run `Scripts/live-test.sh` with Bowtie running, the default 10-point margins and gap, half-width windows and a bottom or hidden Dock. This uses Python 3, temporarily opens six numbered AppKit windows on the active desktop, checks their actual frames, and closes them on exit. It exercises the layout planner, command pipe, widths, swaps, stacking, tabs, floating and retiling. It only issues operations for verified fixture IDs and omits focus changes. Keep the desktop active until it finishes. To close the fixture manually, run `touch .build/test-frames.json.finish`.

For an end-to-end test of the installed app, run `Scripts/session-test.sh` on an empty Space on the primary display with the same settings. Keep that Space active and let the test control focus. It opens six temporary windows and uses Bowtie’s URL commands to test navigation, preset visibility, focus, width matching, undo and redo. It checks that only the six test windows are managed on the active desktop before each command and closes them on exit.

With the installed app running, compile `swiftc Tests/InputHealth.swift -o .build/input-health` and run `.build/input-health` to check the helper’s scroll and gesture event tap. This checks subscription and enabled status only. The disposable window app writes aggregate counts for Control–Option–Left/Right and horizontal scroll events delivered to its own windows to `.build/test-frames.json.counts`. It does not record other keystrokes or monitor other applications.

To check physical input, focus a middle column. Use Control–Option–Left and Right and confirm each press advances by one column. Hold Option while scrolling horizontally with two fingers. Check a slow drag, a quick reversal, and a flick. When motion settles, the focused column should be visible. Check that unmodified scrolling stays in the foreground app. Three- and four-finger gestures need separate testing with compatible macOS gesture settings.

For a full manual test, save your work, close conflicting managers and use normal resizable test windows. Start Bowtie after granting access, open and close windows, exercise swaps, stacks, tabs and grids, toggle floating, drag across displays, try the gestures and stop Bowtie. Check that the original frames return. Apps can enforce minimum dimensions or ignore Accessibility commands. The manager cannot guarantee an exact restore after a force quit or a display change.

## Bowtie 2.0 checks

Run these from the checkout after building. The transport registration check assumes Bowtie is stopped.

```sh
Scripts/test.sh --engine
Scripts/engine-tests.sh
Scripts/transport-test.sh --check-registration
Scripts/preview.sh --popover
Scripts/recovery-test.sh
Scripts/automation-test.sh
```

The recovery test compiles a dedicated test executable with a temporary support directory. It launches a disposable Python fixture, terminates that fixture and checks the restored session. Production builds always use the bundled helper. The automation test routes the Raycast scripts through a copy of bowtiectl that prints URLs locally without opening them.

For the browser test, install Node and Playwright with Chromium and Firefox. The test also accepts CHROMIUM_BIN and FIREFOX_BIN for existing browser installations.

```sh
npm install --prefix .build/web playwright
.build/web/node_modules/.bin/playwright install chromium firefox
export NODE_PATH="$PWD/.build/web/node_modules"
node Tests/playground.cjs
Scripts/playground.py
node Tests/playground.cjs dist/Bowtie-Playground.html
```

Open [index.html](index.html) directly in a browser or serve the project root and navigate to /docs/. The static source uses the existing wallpaper in Resources. Scripts/playground.py produces a single HTML download with the wallpaper, styles and script embedded. It uses Python 3 and the standard library.

## Signed updates

Automatic update checks and downloads default to on. Users can disable both in General. Bowtie uses the [Sparkle framework](https://sparkle-project.org/documentation/), a pinned public EdDSA key and an HTTPS feed at [docs/appcast.xml](appcast.xml). The feed on main must point to a published archive. A public key is safe to distribute. Keep the matching private key in the release maintainer’s login Keychain under account `app.bowtie.mac` and retain a secure backup outside the repository.

1. Bump both version strings in Resources/Info.plist. Build and test the app, including a live window session.
2. Run `Scripts/appcast.sh` on the signing Mac. It checks the configured public key, generates a versioned ZIP and appcast in dist, and verifies the signed feed, bundle identifier, build number and archive signature. Leave the generated XML unchanged. With Bowtie closed, run `python3 Tests/update.py` to test an automatic installation into a disposable copy. This step does not publish anything.
3. Attach the versioned ZIP alongside the DMG and checksum in the matching GitHub release. Confirm the ZIP URL and compare the downloaded file with the local archive.
4. Copy dist/appcast.xml to docs/appcast.xml and commit the feed only after the asset is accessible. Run `python3 Tests/update.py --published` against the public feed. Apple Developer ID signing and notarization remain separate release steps.

For forks, configure a separate feed URL, release URL prefix, gallery URL and signing identity before distribution. See [Sparkle’s signing instructions](https://sparkle-project.org/documentation/#3-segue-for-security-concerns).
