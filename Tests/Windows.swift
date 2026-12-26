// Disposable native windows for a live session. No AX privileges or input injection.
import AppKit

let app = NSApplication.shared
app.setActivationPolicy(.regular)
final class Fixture: NSObject, NSApplicationDelegate {
    var windows: [NSWindow] = []
    var last = ""
    let path = CommandLine.arguments.count > 1 ? URL(fileURLWithPath:CommandLine.arguments[1])
        : Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("test-frames.json")
    func applicationDidFinishLaunching(_ note: Notification) {
        // Count only the navigation test chord and horizontal scrolls that
        // reach this fixture. Never observe other apps or record typed keys.
        var arrows = 0, plain = 0, modified = 0
        let counts = path.appendingPathExtension("counts")
        func report() {
            try? "arrows=\(arrows) plain=\(plain) option=\(modified)\n".write(to: counts, atomically: true, encoding: .utf8)
        }
        report()
        NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .scrollWheel]) { event in
            if event.type == .keyDown && (event.keyCode == 123 || event.keyCode == 124)
                && event.modifierFlags.intersection([.command, .control, .option, .shift]) == [.control, .option] {
                arrows += 1
                report()
            } else if event.type == .scrollWheel && event.scrollingDeltaX != 0 {
                if event.modifierFlags.contains(.option) { modified += 1 } else { plain += 1 }
                report()
            }
            return event
        }
        for n in 1...6 {
            let w = NSWindow(contentRect:NSRect(x:100+n*48,y:90+n*32,width:420+n*20,height:260+n*18),
                styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
            w.title = "Bowtie test \(n)"
            w.isReleasedWhenClosed = false
            w.tabbingMode = .disallowed
            w.backgroundColor = NSColor(calibratedHue:Double(n)/7,saturation:0.44,brightness:0.65,alpha:1)
            let label = NSTextField(labelWithString:"\(n)")
            label.font = .systemFont(ofSize:62,weight:.bold)
            label.textColor = .white
            label.alignment = .center
            label.frame = w.contentView!.bounds.insetBy(dx:0,dy:(w.contentView!.bounds.height-85)/2)
            label.autoresizingMask = [.width,.minYMargin,.maxYMargin]
            w.contentView?.addSubview(label)
            windows.append(w)
        }
        app.activate()
        var next = 0
        Timer.scheduledTimer(withTimeInterval:0.45,repeats:true) { t in
            self.windows[next].makeKeyAndOrderFront(nil)
            next += 1
            if next == self.windows.count { t.invalidate() }
        }
        Timer.scheduledTimer(withTimeInterval:0.05,repeats:true) { _ in
            let states = self.windows.enumerated().map { i,w -> [Int] in
                let rect = w.frame
                return [i+1,w.windowNumber,w.isKeyWindow ? 1 : 0,Int(rect.minX),Int(rect.minY),Int(rect.width),Int(rect.height)]
            }
            let data = try! JSONSerialization.data(withJSONObject:states)
            let text = String(decoding:data,as:UTF8.self)
            if text != self.last {
                try? data.write(to:self.path,options:.atomic)
                self.last = text
            }
            if FileManager.default.fileExists(atPath:self.path.path+".finish") { app.terminate(nil) }
        }
    }
}
let fixture = Fixture()
app.delegate = fixture
app.run()
