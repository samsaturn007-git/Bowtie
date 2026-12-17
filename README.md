<p align="center">
  <a href="Resources/Workspace.png"><img src="docs/images/Bowtie.webp" width="100%" alt="Bowtie, a scrolling window manager for Mac. The playground shows Finder, Safari and Notes side by side in the Trio layout."></a>
</p>

<p align="center">
  <strong>macOS 14+</strong> &nbsp;·&nbsp; Apple silicon &nbsp;·&nbsp; SwiftUI + Rust &nbsp;·&nbsp; v1.3.3
</p>

<p align="center">
  <a href="#install"><strong>Build and install</strong></a> &nbsp;·&nbsp;
  <a href="#layouts">Layouts</a> &nbsp;·&nbsp;
  <a href="#shortcuts">Shortcuts</a> &nbsp;·&nbsp;
  <a href="#automation">Automation</a> &nbsp;·&nbsp;
  <a href="Resources/Guide.txt">User guide</a>
</p>

**Bowtie puts your Mac windows in a horizontal strip.** Keep your editor wide, stack a terminal under your browser, and scroll sideways to reach the next app. Windows beyond the edge of the screen stay in the strip, right where you left them.

Try it first in the **playground**. Six sample apps take you on a road trip along the California coast. Pick a layout, move a window, or undo the whole experiment without granting access to your desktop.

## From the menu bar

Click the bow tie to focus a window, change its width, or apply a layout. Right-click to open the full workspace. You can close the workspace and keep managing windows from the menu bar.

<img src="docs/images/Controls.webp" width="100%" alt="Dark mode previews. The workspace shows Notes between two stacks. The menu bar panel shows the window switcher, layouts, widths and window actions.">

<p align="center">
  <a href="Resources/Stacks.png">View the workspace</a> &nbsp;·&nbsp;
  <a href="Resources/Menu.png">View the menu</a> &nbsp;·&nbsp;
  <a href="docs/images/Tabs.png">See a tabbed column</a>
</p>

- **Scroll and focus.** Hold <kbd>Option</kbd> and scroll horizontally, use the arrow shortcuts, or pick an app icon to jump straight to a window.
- **Stack, tab, or float.** Put two windows in one column, turn that stack into tabs, or float a window above the strip. Choose **Tile** to bring it back.
- **Set a width once.** Choose ¼, ⅓, ½, ⅔, ¾, or full width. **Match All** applies the selected width to every column.
- **Remember each app.** Give an app a starting width or keep it floating. Add a rule directly from your open apps.
- **Undo a layout.** Step back through layouts, widths, and Match All while the same tiled windows remain in order. Stop Bowtie normally to restore the original frames.

## Layouts

Presets group neighboring windows around the one you’re using. **Five**, for example, keeps a tall window in the middle with two smaller windows on each side. **Strip** separates everything into columns again.

<img src="docs/images/Layouts.webp" width="100%" alt="Eight layouts and their Control–Command shortcuts. Duo 2, Trio 3, Left stack left arrow, Right stack right arrow, Quad 4, Five 5, Six 6 and Strip backslash.">

## Install

Bowtie currently ships as source. You’ll need an **Apple silicon Mac running macOS 14 or later**, Apple Command Line Tools with the **macOS 26 SDK or newer**, Git, and **Rust 1.97.1+** with Cargo. The first build downloads the pinned engine and its dependencies from GitHub and crates.io.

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

1. In **Workspace**, try **Six**, then **Tabs**. Click the small app icons to switch tabs. **Reset** brings back the original road trip.
2. To manage real windows, choose **Allow Access** and enable Bowtie in **System Settings → Privacy & Security → Accessibility**. On some versions of macOS this pane is called **Device Control and Data Access**.
3. Turn off Stage Manager, quit other window managers, and select **Start Bowtie**. For multiple displays, enable **Displays have separate Spaces**.

> [!NOTE]
> Local builds are ad hoc signed and aren’t notarized. Keep the app in Applications. If macOS asks for access again after a rebuild, remove the old Accessibility entry and add the current copy. The installer backs up an existing Bowtie bundle under `.build/` before replacing it.

## Shortcuts

The default style leaves Option–Arrow and Control–Tab available to your editor and browser. Search by action or key in **Shortcuts** to record a different binding, check conflicts, or switch to Vim keys.

| Action | Default keys |
| :--- | :--- |
| Focus a neighbor | <kbd>⌃</kbd> <kbd>⌥</kbd> + arrow |
| Swap with a neighbor | <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>⇧</kbd> + arrow |
| Jump to a column | <kbd>⌃</kbd> <kbd>⌥</kbd> + 1–9 |
| Cycle widths / toggle full width | <kbd>⌃</kbd> <kbd>⌥</kbd> + R / F |
| Stack left / separate | <kbd>⌃</kbd> <kbd>⌥</kbd> + S / Shift–S |
| Toggle tabs / toggle floating | <kbd>⌃</kbd> <kbd>⌥</kbd> + T / Space |
| Choose a grid / side stack | <kbd>⌃</kbd> <kbd>⌘</kbd> + 2–6 / ← or → |
| Return to the strip | <kbd>⌃</kbd> <kbd>⌘</kbd> <kbd>\</kbd> |
| Undo / redo in the workspace | <kbd>⌘</kbd> + Z / Shift–Z |

<details>
<summary><strong>Explore settings</strong> · Shortcuts, Gestures, App Rules and General</summary>

| [Shortcuts](docs/images/Shortcuts.png) | [Gestures](docs/images/Gestures.png) |
| :---: | :---: |
| ![Shortcut styles and key assignments](docs/images/Shortcuts.png) | ![Scroll sensitivity, swipe options and deceleration](docs/images/Gestures.png) |
| **[App Rules](docs/images/AppRules.png)** | **[General](Resources/General.png)** |
| ![Add an application to set its width or float it](docs/images/AppRules.png) | ![General settings for startup and window layout](Resources/General.png) |

</details>

## Automation

With Bowtie running, use the bundled [command-line tool](Scripts/bowtiectl) or a `bowtie://` URL. Each line below is a separate example.

```sh
ctl=/Applications/Bowtie.app/Contents/Resources/bowtiectl
"$ctl" focus east       # Focus the column to the right
"$ctl" width 0.5        # Give the focused column half the screen
"$ctl" layout 4         # Arrange four tiled windows in a grid
"$ctl" menu             # Toggle the menu bar panel
"$ctl" help             # List commands

open 'bowtie://layout?name=3'
open 'bowtie://undo'
```

## Privacy and compatibility

Bowtie uses Accessibility to move and resize windows. The live switcher shows app icons and window titles without capturing window contents. Preferences, engine logs, and layout state stay on your Mac. Saved layouts can contain window titles and app identifiers. See the [user guide](Resources/Guide.txt) for storage locations and setup help.

Apps can enforce minimum window sizes. A force quit or a display change can prevent exact restoration. The engine uses private window server interfaces, so macOS updates may affect compatibility.

## Inside Bowtie

The [SwiftUI and AppKit app](Sources) plans layouts and runs a patched build of [Paneru](https://github.com/karinushka/paneru) as a child process. Bowtie supplies its own settings and state directory. It installs no separate Paneru service.

[Build and test guide](docs/Development.md) · [Verification notes](Tests/Verification.md) · [Engine changes](Engine/Bowtie.patch) · [Paneru MIT license](Engine/Paneru-LICENSE.txt) · [Report an issue](https://github.com/samsaturn007-git/Bowtie/issues)
