# Bowtie 2.0.0 verification (build 10)

Tested December 26, 2026 on Apple silicon with macOS 27.3 and Swift 6.4.4. [Development](../docs/Development.md) lists the commands and prerequisites.

| Area | Observed result |
| --- | --- |
| Native app | Built the Apple silicon app, mounted the DMG read-only and extracted the update ZIP. All 176 entries in each bundle matched the release app, including symlinks, file contents and execute bits. Verified the disk image, Applications link, minimum OS, checksums, helper and deep app signatures. |
| Swift and packaged helper | 1,205 checks passed. Includes 1.x preferences, invalid imports, gallery validation, title filters, widths, saved layouts, changed IDs, duplicate app windows, missing windows, background tabs, drag targets, display profiles and Rust operation parsing. |
| Rust engine | 908 passed, zero failures. One child-process configuration test was marked ignored for the main run and passed in its separate invocation. Includes a simulated second monitor and restoring a background tab without taking focus. |
| Keyboard and model | 66 local Carbon dispatch checks passed. Registered and released all 44 defaults. Playground checks covered workspace switching, scratchpad, focus, Apply Rules Now, command overlays, stop and recovery from a damaged checkpoint. |
| Native previews | Rendered the dashboard, compact and wide sizes, command palette, sample overview, layout builder, saved workspaces and rules. All nine menu states passed with the position indicator connected, including the updated count and centered popover on reopen. Layout tiles, Escape and four rapid open/close cycles passed. |
| Lifecycle | The isolated test killed a disposable helper and checked restart, checkpoint replay, automatic profile selection, overview dispatch, normal stop and stop during startup. |
| Browser | Chromium and Firefox passed the static site and standalone HTML checks. Covered presets, drag stacking, tabs, separation, history, custom and matched widths, local storage, JSON download, keyboard navigation, responsive widths and offline loading. |
| Integrations | All five Raycast scripts emitted the expected URLs in the test harness. Verified the Sparkle signatures on the feed and versioned ZIP, feed bundle identifier and build number. |

## Live desktop and update checks

A test build of the helper accepted only the six numbered AppKit windows from the fixture app. The test used the production Swift model with a private state directory and left the installed 1.x copy alone. That process filter is absent from the shipping helper.

- Saved and restored three two-window stacks. Exercised the drop action, focus mode and title-specific 43% width rule. Verified that scratchpad recall made the minimized window float, then restored it to its original stack.
- Detected the active scroll and gesture tap and the helper’s border and overview overlays. Opening and dismissing overview changed the on-screen overlay list. Synthetic Option-scroll moved the strip and changed focus without forwarding the scroll to the fixture.
- Quit the fixture and let workspace restore launch it. All six staggered windows received new IDs and returned to the saved layout. Emergency stop restored the six original window frames.
- Ran a disposable older host with the bundled Sparkle framework and an isolated preferences domain. The local test served the signed release feed and ZIP on loopback. Both automatic settings defaulted to on. Sparkle installed on quit without a manual update prompt. The installed executable, helper and Info.plist matched the release, and the app passed strict signature verification.

## Published release

GitHub marked [v2.0.0](https://github.com/samsaturn007-git/Bowtie/releases/tag/v2.0.0) as the latest non-prerelease at commit 453eef0. All six GitHub asset digests matched. Downloaded the DMG from the latest link, the versioned ZIP and the standalone playground, and compared each byte for byte with the original. The downloaded DMG passed disk image verification. The public appcast and update ZIP passed Sparkle signature verification.

Ran `python3 Tests/update.py --published` with a disposable build 9 host. Sparkle downloaded build 10 from GitHub and installed it on quit. The new executable, helper and Info.plist matched the release and the updated app passed strict code-signature verification. Bowtie 1.x has no updater and requires a one-time DMG install.

## Post-release live checks

The six-window fixture passed both suites on a regular desktop. One initial test measured the final strip while it was animating. The tests now wait for the fixture to report stable frames before comparing geometry and time out if the windows keep moving.

| Check | Result |
| --- | --- |
| `Tests/targeted.py` | 34 passed. Measured widths, swaps, stacks, tabs, floating, retiling and frames for all eight presets. |
| `Tests/session.py` | 37 passed. Checked navigation, window order, focus, visibility, width matching, undo and redo. The fixture routed CLI URLs to the Swift model in isolation. |
| Installed application | Installed the verified release DMG, checked the app and helper signatures, and launched the playground from Applications. Its menu opened and closed three times. The packaged Raycast palette and overview scripts opened their respective views through macOS URL dispatch. |
| Installed command client | Read 15 snapshots from the isolated helper and recovered after an invalid command. |

## Limits of this run

One built-in display was available. Physical monitor hot-plugging, finger gestures, haptics and Raycast’s host UI remain manual checks. The engine tests simulate multiple displays and gestures. The live window tests used the isolated helper with Accessibility access. The release is ad hoc signed and has no Apple notarization. The older results below apply only to their named versions.

---

# Bowtie 1.3.2 and 1.3.1 verification

Tested December 17, 2026 on Apple silicon with macOS 27.2.1 and a 1470-point built-in display. The two builds have byte-identical window manager helpers. Version 1.3.2 changes the SwiftUI layout buttons.

## Live retest on installed 1.3.2

The installed bundle matched `dist/Bowtie.app` and passed strict signature verification. Accessibility was enabled. Six numbered AppKit windows on a separate Space reported their own frames, including any positions outside the visible area. Several early runs aborted when the active Space changed. Only the subsequent uninterrupted run counts below.

| Check | Result |
| --- | --- |
| `Tests/session.py` | 37 passed. Navigation, all eight presets from a middle column, order, focus visibility, Match All, undo and redo |
| `Tests/targeted.py` | 34 passed. Sizes and groups for every preset, widths, swaps, stacked and tabbed columns, floating and retiling |
| Measured geometry | Half width was 715 points and quarter width was 353. Six formed three columns with two 473 × 416 point windows each. Undo after Match All kept the selected quarter width and restored the other five to half width. |
| Installed menu | The packaged menu command opened and closed the popover three times with six windows and twice with one. Each frame started at (708, 28). Sizes were 386 × 512 and 386 × 388 points respectively. The production controller test separately covers button dispatch, Escape, rapid reopening and all eight rendered buttons. |
| Dashboard keystrokes | Control–Option–Right and Left moved focus from column 3 to 4 and back. Control–Command–6, Command–Z and Shift–Command–Z changed the live layout to Six, Strip and Six. |
| Carbon and helper | 38 default shortcuts registered while stopped. 57 local action dispatch checks passed. The installed helper answered 15 snapshot requests and recovered after a rejected command. |
| Stop and restart | All six original frames matched exactly after Stop. The test app closed and 1.3.2 resumed live management. |
| Regression suites | 1,010 Swift and packaged command checks passed. The engine suite had 906 passes, one ignored test and zero failures. |
| Gesture listener | The installed helper had an enabled macOS input tap for scroll and gesture events. The configured modifier was Option. Three- and four-finger swipes were off. All 86 focused engine tests passed. |

The separate test app received the application-targeted Control–Option–Right events directly. These events did not change focus. This method cannot demonstrate delivery through macOS global hotkeys. An independent registration attempt also succeeded against a known nonexclusive registration, so it cannot establish ownership of a shortcut.

During the physical input check the six windows did not report a change in position or a move between focused test windows. Focus left the fixture for a different Space and later returned. Global shortcut delivery and Option-scroll during that check remain unconfirmed. No gesture preferences were changed.

## Live window tests on 1.3.1

Six disposable AppKit windows reported their own positions and sizes independently of Bowtie. The tests ran with 10-point gaps and margins. The six windows were the only managed windows on the test desktop.

| Check | Result |
| --- | --- |
| Helper and frame checks | 34 passed across all eight presets, six widths, swaps, stacking, tabs, splitting, floating and retiling |
| Installed app URL commands | 37 passed across focus navigation, preset order and visibility, Match All, undo and redo |
| Dashboard keys | Control–Option–Right moved from column 3 to 4. Left returned to 3. Control–Command–6 made three stacks. Command–Z restored Strip and Shift–Command–Z restored Six. |
| Menu | The installed popover measured 386 × 512 points at (680, 28) on three opens. All three closes removed it. |
| Stop and restart | All six windows returned to their original positions and sizes exactly. The fixtures were then closed and Bowtie restarted. |

The first session on 1.3.0 exposed offscreen windows in Trio, Right Stack and Five when applying a preset from the middle of a strip. Width matching could leave columns parked to the left 20 points too wide, and undo could hide the focused window. Version 1.3.1 aligns each preset as a group and gives parked windows room to shrink. All six matched quarter widths measured 353 points. Undo restored five half widths at 715 points and kept the selected quarter width. Redo returned all six to 353 points.

## Menu regression on 1.3.2

The earlier bounds checks missed a rendering problem. Reopening a running menu in the production controller test twice left the layout area empty and put buttons over the header. The new implementation lays out the eight controls in fixed rows. The test now samples the interior of every rendered button on initial display and reopen.

| Check | Result |
| --- | --- |
| `Scripts/preview.sh --popover` | Seven pages, nine menu states with simulated windows, all eight rendered buttons, matching horizontal centers, short display scrolling at 305 points, Escape and four rapid open and close cycles passed |
| Installed Playground | Selected all eight presets with the new buttons, verified the selected layout after each click and reset the demo |
| Installed setup menu | Two opens at (679, 28) with a 386 × 206 point frame and two successful closes |
| Swift and packaged command parsing | 1,010 checks passed |
| Rust engine | 906 passed, 1 ignored, 0 failed. A focused subset of 86 input and scrolling tests also passed. |
| Keyboard transport | 57 local Carbon action IDs dispatched and 38 of 38 default shortcuts registered and released while Bowtie was stopped |
| Packaging | Signature verification, ZIP integrity, installed bundle comparison and archived executable comparison passed |

The previews use simulated windows in the native UI. Compare [the overlap in 1.3.1](Previews/Menu-1.3.1.png) with [the corrected menu in 1.3.2](Previews/Menu-1.3.2.png) and [the workspace](Previews/Workspace-1.3.2.png).

The input tests cover modifier filtering, direction, momentum, edge behavior and reversals. App-targeted automation could not verify global shortcut delivery while another app had focus. Physical trackpad gestures and external displays remain unverified. These builds are ad hoc signed and have not been notarized.

---

# Bowtie 1.3.0 verification

Tested on an Apple silicon Mac running macOS 27.2.1 on December 17, 2026.

| Check | Result |
| --- | --- |
| `Scripts/test.sh --engine` | 1,002 passed, including preset availability, ambiguous window names, history reconciliation and default bindings |
| `Scripts/engine-tests.sh` | 904 passed, 1 ignored, 0 failed |
| `Scripts/transport-test.sh` | 56 local Carbon action IDs passed |
| `Scripts/preview.sh --popover` | All seven pages rendered. The production menu controller passed geometry, reopen and local Escape checks with simulated windows. A separate 305-point-high menu used the scroll fallback. |
| `Scripts/install.sh` | Archived the previous installed app, verified signatures and installed 1.3.0 in Applications. Recursive comparison with dist and executable comparison with the ZIP matched. |
| Installed Playground | Selected Quad, switched a stack to tabs and returned to Quad using Command-Z. |

On the built-in 1470-point-wide display, the status item and menu were centered at the same horizontal position in all nine cases. The menu content was 360 points wide. The popover frame was 386 points wide and remained below the button and above the Dock. Heights ranged from 206 points for setup and stopped states to 599 points with a long error. The running, overflow and reopened states each measured 512 points tall.

The installed build reported that it needs Accessibility permission. No live tiling, physical trackpad or external display tests were run for 1.3.0. A separate attempt to verify the redo and settings key combinations through UI automation timed out. Playground redo passed the programmatic test. The build is ad hoc signed and has not been notarized.

---

# Bowtie 1.2.0 verification

Tested on an Apple silicon Mac running macOS 27.2.1 on December 17, 2026.

| Check | Result |
| --- | --- |
| `Scripts/test.sh --engine` | 826 checks passed, including history rollback, window actions, width matching and shortcut state |
| `Scripts/engine-tests.sh` | 904 passed, 1 ignored, 0 failed |
| `Scripts/transport-test.sh` | 55 local Carbon checks passed |
| `Scripts/preview.sh --popover` | All seven pages rendered, including light and dark workspaces. Compact, wide, tabbed and floating previews and playground undo and redo passed. |
| Build and archive | Strict code signature verification and ZIP integrity passed. The executable and wallpaper in the archive matched the bundle. |

The preview process displayed a temporary macOS status item and popover with simulated window data. Both centers measured 959 points from the left in all six cases on the built-in 1470-point display. Setup and stopped panels measured 378 × 193 points, empty measured 378 × 234, and running, overflow and reopened panels each measured 378 × 523. The content stayed 352 points wide. AppKit can shift the panel body near screen edges.

No live desktop rearrangement or physical gesture tests were run for this release. The older live results below apply to 1.1.1 only.

---

# Bowtie 1.1.1 verification

Tested on an Apple silicon Mac on December 17, 2026. The display used for the live checks was 1470 points wide. Bowtie had 10-point outer margins and a 10-point gap. With these settings, two 715-point windows fit side by side.

## Automated checks

| Area | Run | Result |
| --- | --- | --- |
| Swift planner, settings, command routing, packaged helper | `Scripts/test.sh --engine` | 597 passed |
| Patched Rust engine with simulated displays and input | `Scripts/engine-tests.sh` | 904 passed, 0 failed. The suite runs one nested configuration test only in a child process. |
| Carbon action IDs dispatched inside the test process | `Scripts/transport-test.sh` | 55 passed |
| macOS signing and archive integrity | `codesign --verify --deep --strict dist/Bowtie.app` and `unzip -tq dist/Bowtie.zip` | Passed. Signed ad hoc. |

The gesture regression sends modifier-scroll input to a simulated strip with five windows, confirms focus is stable during the gesture, and checks where it lands after momentum and reversal. The tests cover both edge limits and continuous movement. There is no physical touch injection.

## Six real windows on the final build

All 34 live assertions passed using the packaged helper, Swift layout planner and six disposable AppKit windows. The fixture recorded its own NSWindow frames independently of the engine. Each operation was scoped to the test windows. The harness skipped the planner’s final focus command so it would not repeatedly steal focus. The fixture closed after the test, the engine log was empty and Bowtie stayed running.

| Scenario | Observed result |
| --- | --- |
| Start and restore the strip | All six windows measured 715 × 842 points. |
| Resize | Quarter, third, half, two-thirds, three-quarters and full widths matched within rounding tolerance. |
| Swap, stack, tab, split, unstack | Window order and grouping matched. The two stacked heights plus the gap filled the column. |
| Float and retile | Restored the expected half width and full height. |
| Duo, Trio, Left stack, Right stack, Quad, Five, Six and Strip | All shapes, window order, widths and heights passed. Each tile in Six measured 473 × 416 points. |

The final build also handled a rejected command followed by a successful snapshot on the same connection. The median of 15 warm requests in this run was 0.29 ms.

## Live input

On the earlier build, the Mac user confirmed that Option with two-finger horizontal scrolling and Control–Option–Left and Right felt smooth. The CLI also moved focus from the sixth test window to the fifth and back. An early focus-relative resize reached Dia after the active application changed. Its width was restored to 1489 points. The reusable live test now verifies the fixture bundle ID and all six window IDs before sending any operation.

With the same running window manager and 15 samples per method, median window-list queries took about 5.2 ms when launching a process for each query and 0.4 ms using the persistent client. These are local request timings. They exclude display latency and do not measure Ribbon.

## Scope

Physical three- and four-finger gestures, multi-monitor hardware, and a side-by-side comparison with Ribbon remain unverified. Different apps may enforce minimum sizes. The test windows are standard resizable AppKit windows.
