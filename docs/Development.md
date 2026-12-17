# Developing Bowtie

Start with the [build requirements and installation steps](../README.md#install). Run the scripts below from the repository root. No Xcode project is required.

## Build and packaging

`Scripts/build.sh` builds the window engine, compiles the native interface and packages an ad hoc signed app in `dist/Bowtie.app`. The packaging script also creates `dist/Bowtie.zip`. Both outputs are local builds. Public binary distribution would require Developer ID signing and notarization.

The [engine script](../Scripts/engine.sh) prefers a Rust toolchain in `.build/rustup/toolchains/stable-aarch64-apple-darwin` and otherwise uses PATH. It fetches [Paneru at the pinned revision](https://github.com/karinushka/paneru/tree/b23d219c1158eaa16695014aab3fb8ecbaf396c3), applies [Bowtie.patch](../Engine/Bowtie.patch) and copies [bridge.rs](../Engine/bridge.rs) into the checkout. Packaging copies the [upstream license](../Engine/Paneru-LICENSE.txt) into the app. The helper runs with its own Mach service and receives a graceful exit request on shutdown.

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
