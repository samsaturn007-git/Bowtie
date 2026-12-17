import AppKit

// Integration probe for the packaged app. Read only Bowtie's on-screen
// rectangles, without retaining titles, pixels or data from other apps.
let apps = NSRunningApplication.runningApplications(withBundleIdentifier: "app.bowtie.mac")
guard apps.count == 1, let pid = apps.first?.processIdentifier else {
    fatalError("Expected one running copy of Bowtie")
}
let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
let rects = windows.compactMap { info -> CGRect? in
    guard info[kCGWindowOwnerPID as String] as? Int32 == pid,
          let bounds = info[kCGWindowBounds as String] as? [String: Any] else { return nil }
    return CGRect(dictionaryRepresentation: bounds as CFDictionary)
}
for frame in rects {
    print("Bowtie", frame)
}
// macOS may host the status item in a different process. The in-process
// preview harness checks centering against the button. Here we check the
// visible panel itself, using Quartz coordinates on the primary display.
let menus = rects.filter { (360...395).contains($0.width) && $0.height > 100 }
if CommandLine.arguments.contains("--open") {
    guard menus.count == 1, let menu = menus.first, let screen = NSScreen.screens.first else {
        fputs("Expected one Bowtie popover on the primary display\n", stderr)
        exit(1)
    }
    let visible = screen.visibleFrame
    let bar = screen.frame.maxY - visible.maxY
    guard menu.minY >= max(0, bar - 10), menu.minY <= max(bar, NSStatusBar.system.thickness) + 12,
          menu.minX >= visible.minX, menu.maxX <= visible.maxX,
          menu.maxY <= screen.frame.maxY - visible.minY else {
        fputs("Menu is outside the expected screen area\n", stderr)
        exit(1)
    }
} else if CommandLine.arguments.contains("--closed"), !menus.isEmpty {
    fputs("The menu is still visible\n", stderr)
    exit(1)
}
