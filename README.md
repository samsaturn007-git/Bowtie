<p align="center">
  <a href="Resources/Workspace.png"><img src="docs/images/Bowtie.webp" width="100%" alt="Bowtie, a scrolling window manager for Mac. The playground shows Finder, Safari and Notes side by side in the Trio layout."></a>
</p>

<p align="center">
  <strong>macOS 14+</strong> &nbsp;·&nbsp; Apple silicon &nbsp;·&nbsp; 2.0.0 &nbsp;·&nbsp; <a href="LICENSE">MIT License</a>
</p>

<p align="center">
  <a href="https://github.com/samsaturn007-git/Bowtie/releases/latest/download/Bowtie-Apple-Silicon.dmg"><strong>Download DMG</strong></a> &nbsp;·&nbsp;
  <a href="#product-demo">Watch demo</a> &nbsp;·&nbsp;
  <a href="#install">Install</a> &nbsp;·&nbsp;
  <a href="#layouts">Layouts</a> &nbsp;·&nbsp;
  <a href="#shortcuts">Shortcuts</a> &nbsp;·&nbsp;
  <a href="#automation">Automation</a> &nbsp;·&nbsp;
  <a href="Resources/Guide.txt">User guide</a>
</p>

<p align="center">
  <a href="https://www.scrolllaunch.com/products/bowtie?ref=badge" target="_blank" rel="noopener">
  <img src="https://www.scrolllaunch.com/api/badge/bowtie" alt="Featured on ScrollLaunch" width="188" height="48" loading="lazy" />
</a></p>

## Your desktop, without boundaries.

Scroll through windows. Design your layouts. Switch entire workspaces.

**Bowtie puts your Mac windows in a horizontal strip.** Keep your editor wide, stack a terminal under your browser, and scroll sideways to reach the next app. Windows beyond the edge of the screen stay in the strip, right where you left them.

Try it first in the **playground**. Six sample apps take you on a road trip along the California coast. Pick a layout, move a window, or undo the whole experiment without granting access to your desktop.

### Product demo

Watch Bowtie scroll between four apps, tile them in a grid, and bring one window into focus.

https://github.com/user-attachments/assets/75561245-dfe7-4394-9f76-f02813e1c03e

[Download the 24-second demo](https://github.com/samsaturn007-git/Bowtie/raw/refs/heads/main/docs/video/Bowtie-Demo.mp4) (1080p MP4, 9.6 MB)

### Try Bowtie 2.0

[Install Bowtie](#install) or [build from source](docs/Development.md#build-from-source).

**Try the browser playground** on any desktop. [Download the standalone playground](https://github.com/samsaturn007-git/Bowtie/releases/download/v2.0.0/Bowtie-Playground.html) and open the HTML file in your browser. Use the arrow keys or swipe, drag a window onto another, save a workspace, then export a JSON layout to the Mac app. The demo runs offline.

- **Workspaces** save window order, widths, stacks, tabs, floating frames and focus. Assign a shortcut, launch missing apps or save a profile for all connected displays.
- **Overview** opens with Control–Option–O. Search by title, navigate with the arrows and press Return. Escape cancels.
- **Command palette** opens with Command–K in the dashboard or Control–Option–Command–K while tiling. Search actions and windows, or enter a percentage.
- **Layout Builder** lets you mix columns, stacks and tabs. Import a design, customize it and [contribute it to the gallery](docs/Gallery.md).
- **Focus mode** expands the current column and tabs its stack. Use Control–Option–Z again to restore it. **Emergency stop** uses Control–Option–Shift–Escape.

[View the builder](docs/images/Builder.png) · [Open the 2.0 guide](Resources/Guide.txt) · [Raycast scripts](Raycast)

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
- **Set a width once.** Choose ¼, ⅓, ½, ⅔, ¾, full width, or enter 10–100%. **Match All** applies the selected width to every column.
- **Remember each app.** Set a starting width, float a window or open it in the background. Filter by title and use Apply Rules Now for existing windows.
- **Undo a layout.** Step back through layouts, widths, and Match All while the same tiled windows remain in order. Stop Bowtie normally to restore the original frames.

## Layouts

Presets group neighboring windows around the one you’re using. **Five**, for example, keeps a tall window in the middle with two smaller windows on each side. **Strip** separates everything into columns again.

<img src="docs/images/Layouts.webp" width="100%" alt="Eight layouts and their Control–Command shortcuts. Duo 2, Trio 3, Left stack left arrow, Right stack right arrow, Quad 4, Five 5, Six 6 and Strip backslash.">

## Install

**[Download Bowtie for Apple silicon](https://github.com/samsaturn007-git/Bowtie/releases/latest/download/Bowtie-Apple-Silicon.dmg)** · macOS 14 or later · [Release notes and checksum](https://github.com/samsaturn007-git/Bowtie/releases/latest)

1. Quit any running copy of Bowtie. Open the downloaded DMG and drag **Bowtie** to **Applications**.
2. Eject the disk image and open **Bowtie** from Applications.
3. Try the playground. In **Workspace**, choose **Six**, then **Tabs**. Click the small app icons to switch tabs.

> [!IMPORTANT]
> This build is ad hoc signed and hasn’t been notarized by Apple. If macOS says it can’t verify the developer, check that you downloaded this release from this repository. If you trust the app, go to **System Settings → Privacy & Security**, find Bowtie, and choose **Open Anyway**. See [Apple’s first-open guide](https://support.apple.com/en-us/102445). If macOS reports damage or malware, stop and don’t open it.

**Upgrading from 1.x?** Install the DMG once. Bowtie 2.0 automatically checks GitHub and downloads signed updates for installation on quit. You can disable **Automatic updates** in **General** and use **Check Now** whenever you like.

### Manage your windows

Choose **Allow Access** and enable Bowtie in **System Settings → Privacy & Security → Accessibility**. On some versions of macOS this pane is called **Device Control and Data Access**. If an update invalidates an existing grant, remove the old entry and add the current app from Applications.

Turn off Stage Manager, quit other window managers, and select **Start Bowtie**. For multiple displays, enable **Displays have separate Spaces**. You can use the playground without granting access.

Developers can also [build from source](docs/Development.md#build-from-source).

## Shortcuts

The default style leaves Option–Arrow and Control–Tab available to your editor and browser. Search by action or key in **Shortcuts** to record a different binding, check conflicts, or switch to Vim keys.

| Action | Default keys |
| :--- | :--- |
| Command palette / overview | ⌃⌥⌘K / ⌃⌥O |
| Focus mode | ⌃⌥Z |
| Stash a window / toggle the last scratchpad | ⌃⌥⇧P / ⌃⌥P |
| Emergency stop | ⌃⌥⇧Esc |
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
"$ctl" workspace 1     # Restore the first saved workspace
"$ctl" overview        # Toggle interactive overview
"$ctl" help             # List commands

open 'bowtie://layout?name=3'
open 'bowtie://undo'
```

For Raycast, add the [Script Commands](https://github.com/raycast/script-commands) directory at `/Applications/Bowtie.app/Contents/Resources/Raycast` in Raycast settings. Use the number shown next to a saved workspace. The scripts expect an installation in Applications.

## Privacy and compatibility

Bowtie uses Accessibility to move and resize windows. The dashboard switcher uses icons and titles. Interactive overview can show live previews if macOS already grants screen recording access. Otherwise it uses icons and titles. Preferences, engine logs, and layout state stay on your Mac. Saved layouts can contain window titles and app identifiers. Settings exports include that private information. Share Layout Builder exports instead. Manual gallery refreshes and automatic [Sparkle](https://sparkle-project.org/documentation/) updates contact GitHub. No account or analytics are required. See the [user guide](Resources/Guide.txt) for storage locations and setup help.

Apps can enforce minimum window sizes. A force quit or a display change can prevent exact restoration. The engine uses private window server interfaces, so macOS updates may affect compatibility.

## Inside Bowtie

**Follow one command from the menu bar to a window.** Start with the actions in [Commands.swift](Sources/Commands.swift), look at how [Workspace.swift](Sources/Workspace.swift) represents the windows, then compare [the engine interface](Sources/Engine.swift) with [the playground](Sources/Playground.swift). The playground is a useful way to inspect layout behavior before granting Accessibility access.

For a concrete test, put two apps in adjacent columns, change the width of one and move focus across the boundary. Watch which window gains focus and which part of the strip stays visible. The [verification notes](Tests/Verification.md) cover checks on a real desktop.

The [SwiftUI and AppKit app](Sources) plans layouts and runs a patched build of [Paneru](https://github.com/karinushka/paneru) as a child process. Bowtie supplies its own settings and state directory. It installs no separate Paneru service.

[Build and test guide](docs/Development.md) · [Verification notes](Tests/Verification.md) · [Engine changes](Engine/Bowtie.patch) · [Paneru MIT license](Engine/Paneru-LICENSE.txt) · [Report an issue](https://github.com/samsaturn007-git/Bowtie/issues)

## License

Bowtie is open source under the [MIT License](LICENSE). Paneru retains its [own MIT license](Engine/Paneru-LICENSE.txt). See the [third-party notices](Engine/ThirdPartyNotices.txt) for the engine’s dependencies.
