import AppKit

// Read event tap metadata, never events. Scope to the installed Bowtie
// helper so an unrelated app's tap can't satisfy the check.
let helper = CommandLine.arguments.dropFirst().first ?? "/Applications/Bowtie.app/Contents/Helpers/BowtieWindows"
var count: UInt32 = 0
guard CGGetEventTapList(0, nil, &count) == .success, count > 0 else { exit(1) }
var taps = [CGEventTapInformation](repeating: CGEventTapInformation(), count: Int(count))
guard CGGetEventTapList(count, &taps, &count) == .success else { exit(1) }
for tap in taps.prefix(Int(count)) {
    var path = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
    guard proc_pidpath(tap.tappingProcess, &path, UInt32(path.count)) > 0,
          String(cString: path) == helper else { continue }
    let scroll = tap.eventsOfInterest & (1 << CGEventType.scrollWheel.rawValue) != 0
    let gestures = tap.eventsOfInterest & (1 << NSEvent.EventType.gesture.rawValue) != 0
    print("Bowtie input tap enabled", tap.enabled, "scroll", scroll, "gesture", gestures)
    if tap.enabled && scroll && gestures { exit(0) }
}
fputs("No active Bowtie scroll and gesture tap found\n", stderr)
exit(1)
