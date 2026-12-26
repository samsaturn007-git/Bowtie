import AppKit
import SwiftUI

@main
enum Preview {
    // Only capture the test process's panel. A cached view bitmap omits native glass layers.
    static func capture(_ panel: NSWindow, _ name: String) throws {
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        guard let window = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(panel.windowNumber),
                                                    .boundsIgnoreFraming) else {
            throw Failure("Unable to render preview panel")
        }
        let rep = NSBitmapImageRep(cgImage: window)
        let file = URL(fileURLWithPath: ".build/screen-\(name).png")
        try rep.representation(using: .png, properties: [:])!.write(to: file)
        print(name, panel.frame.size)
        if name == "reopened" || name == "running" {
            try verifyLayoutButtons(rep, in: panel.frame.size)
        }
    }

    // The lazy grid could leave both rows empty on reopen even when all
    // window bounds were correct. Sample the interior of each tile for
    // contrast from its icon and label, in points relative to the panel.
    static func verifyLayoutButtons(_ bitmap: NSBitmapImageRep, in size: NSSize) throws {
        let scale = CGFloat(bitmap.pixelsWide) / size.width
        let inset = (size.width - Metrics.menuWidth) / 2 + Metrics.menuInset
        let strideX = (size.width - 2 * inset + 4) / 4
        for i in 0..<8 {
            let center = inset + strideX * (CGFloat(i % 4) + 0.5) - 2
            let top = size.height - 308 + CGFloat(i / 4) * 58
            var low: CGFloat = 1, high: CGFloat = 0
            for y in stride(from: 6, through: 48, by: 2) {
                for x in stride(from: -20, through: 20, by: 2) {
                    guard let c = bitmap.colorAt(x: Int((center + CGFloat(x)) * scale),
                                                 y: Int((top + CGFloat(y)) * scale))?.usingColorSpace(.sRGB) else { continue }
                    // HSB brightness uses the largest channel, so a saturated blue
                    // selection can read as bright as the white glyph inside it.
                    let luma = 0.2126 * c.redComponent + 0.7152 * c.greenComponent + 0.0722 * c.blueComponent
                    low = min(low, luma)
                    high = max(high, luma)
                }
            }
            guard high - low > 0.18 else { throw Failure("Empty layout button at index \(i)") }
        }
        print("All eight layout buttons rendered in their expected rows")
    }

    static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.applicationIconImage = NSImage(contentsOfFile: "Resources/Bowtie.icns")
        let model = Model()
        model.prefs = Settings()
        model.trusted = false
        let root = PanelView().environmentObject(model).environment(\.appearsActive, true)
        if CommandLine.arguments.contains("--menu-only") { model.live = .demo; try testMenu(model); return }
        let size = NSSize(width: 955, height: 718)
        let panel = NSPanel(contentRect: NSRect(origin: .zero, size: size),
                            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.titlebarAppearsTransparent = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.contentView = NSHostingView(rootView: root)
        panel.setContentSize(size)
        panel.orderBack(nil)
        for (index, page) in [Page.workspace, .general, .shortcuts, .gestures, .rules, .setup, .about, .workspace].enumerated() {
            panel.appearance = NSAppearance(named: index < 4 ? .aqua : .darkAqua)
            if index == 7 { model.run("layout 5") }
            model.page = page
            try capture(panel, String(index))
        }
        panel.appearance = NSAppearance(named: .aqua)
        panel.setContentSize(NSSize(width: 885, height: 655))
        model.run("layout 2")
        try capture(panel, "duo")
        model.run("layout 6")
        model.run("tabbeddisplay")
        try capture(panel, "tabs")
        precondition(model.demo.columns[0].kind == "tabs")
        model.run("undo")
        precondition(model.selected == .six && model.demo.columns[0].kind == "stack")
        model.run("undo")
        precondition(model.selected == .two)
        model.run("manage")
        try capture(panel, "floating")
        model.run("manage")
        precondition(model.demo.floating.isEmpty && model.demo.tiles.count == 6)
        precondition(!model.canRedo)
        model.run("undo")
        precondition(model.canRedo && model.demo.isFloating)
        model.run("redo")
        precondition(model.demo.floating.isEmpty && !model.canRedo)
        model.resetDemo()
        model.run("focus east")
        precondition(!model.canUndo)
        model.run("width 0.75")
        model.run("balance")
        precondition(model.demo.columns.allSatisfy { $0.width_ratio == 0.75 })
        model.run("undo")
        precondition(model.demo.columns.first?.width_ratio == 1/3)
        model.resetDemo()
        precondition(!model.canUndo && !model.canRedo && model.demo == .demo)
        panel.setContentSize(NSSize(width: 1300, height: 800))
        try capture(panel, "wide")
        panel.setContentSize(NSSize(width: 846, height: 598))
        try capture(panel, "compact")
        panel.setContentSize(size)
        panel.appearance = NSAppearance(named: .darkAqua)
        model.page = .workspace
        model.overlay = .palette
        try capture(panel,"palette")
        model.overlay = .overview
        try capture(panel,"overview")
        model.overlay = nil
        model.page = .builder
        try capture(panel,"builder")
        model.saveSpace("Weekend",profile:false)
        model.page = .spaces
        try capture(panel,"spaces")
        model.prefs.rules = [Rule(id:"com.apple.Safari",name:"Safari",treatment:6,title:"Guide",percent:45)]
        model.page = .rules
        try capture(panel,"rules")
        model.page = .workspace
        model.running = true
        model.trusted = true
        try capture(panel, "live-empty")
        model.live = Strip(columns: [Strip.demo.columns[0]], focus: 1)
        try capture(panel, "single")
        model.live = .demo
        try capture(panel, "live")
        panel.appearance = NSAppearance(named: .aqua)
        try capture(panel, "live-light")
        model.live.columns[1].windows[0].app_name = "A very long application name with multiple words"
        model.live.columns[1].windows[0].title = String(repeating: "Window title ", count: 12)
        panel.setContentSize(NSSize(width: 846, height: 598))
        try capture(panel, "long-titles")
        model.live = .demo
        panel.orderOut(nil)
        let short = NSHostingView(rootView: QuickPanel(maxHeight: 305, dismiss: {}).environmentObject(model))
        print("Small display menu", short.fittingSize)
        precondition(short.fittingSize == NSSize(width: Metrics.menuWidth, height: 305))
        let shortPanel = NSPanel(contentRect: NSRect(origin: .zero, size: short.fittingSize),
                                 styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        shortPanel.contentView = short
        shortPanel.orderBack(nil)
        try capture(shortPanel, "short-menu")
        shortPanel.orderOut(nil)
        let menu = NSHostingView(rootView: QuickPanel(dismiss: {}).environmentObject(model).environment(\.appearsActive, true))
        let popup = NSPanel(contentRect: NSRect(origin: .zero, size: menu.fittingSize), styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        popup.contentView = menu
        popup.orderBack(nil)
        try capture(popup, "menu")
        popup.appearance = NSAppearance(named: .aqua)
        try capture(popup, "menu-light")
        popup.orderOut(nil)
        if CommandLine.arguments.contains("--popover") { try testMenu(model) }
    }

    // Opt in to briefly showing a real menu bar item. No helper or AX access required.
    static func testMenu(_ model: Model) throws {
        model.running = false
        model.trusted = false
        let bar = MenuBar(model: model)
        guard let button = bar.item.button else { throw Failure("Missing menu bar button") }
        model.statusChanged = { [weak bar] in bar?.update() }
        defer { model.statusChanged = nil; bar.close() }
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        func verify(_ name: String) throws {
            guard let controller = bar.popover.contentViewController, let window = controller.view.window, let anchor = button.window else {
                throw Failure("Popover was not shown")
            }
            try capture(window, name)
            let buttonFrame = anchor.convertToScreen(button.convert(button.bounds, to: nil))
            let size = controller.view.fittingSize
            print(name, controller.view.frame.size, size, "button center", buttonFrame.midX, "popover center", window.frame.midX)
            fflush(stdout)
            precondition(controller.view.frame.width == Metrics.menuWidth && size.width == Metrics.menuWidth && abs(controller.view.frame.height - size.height) < 1)
            precondition(abs(window.frame.maxY - buttonFrame.minY) < 12, "Detached popover")
            if let screen = anchor.screen {
                precondition(window.frame.minY >= screen.visibleFrame.minY, "Menu extends below the desktop")
                precondition(window.frame.maxY < buttonFrame.midY, "Menu covers the status button")
            }
            // AppKit can shift the body toward the center at screen edges.
            if let screen = anchor.screen, buttonFrame.midX > screen.frame.minX + window.frame.width/2 + 20,
               buttonFrame.midX < screen.frame.maxX - window.frame.width/2 - 20 {
                precondition(abs(window.frame.midX - buttonFrame.midX) < 1, "Off-center popover")
            }
        }
        button.performClick(nil)
        try verify("permission")
        model.trusted = true
        model.running = true
        try verify("running")
        model.live.columns += (7...12).map {
            Column(windows: [Tile(id: $0, app_name: "Mail", bundle_id: "com.apple.mail")])
        }
        model.live.select(12)
        try verify("many")
        model.error = String(repeating: "An error occurred. ", count: 30)
        try verify("error")
        model.error = nil
        model.live = Strip(columns: [Strip.demo.columns[0]], focus: 1)
        try verify("one")
        model.live.preview("manage")
        try verify("float-menu")
        model.live = Strip(columns: [])
        try verify("empty")
        model.running = false
        try verify("stopped")
        button.performClick(nil)
        precondition(!bar.popover.isShown)
        model.live = .demo
        model.running = true
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        precondition(button.title.contains("/6"), "Missing position indicator")
        button.performClick(nil)
        try verify("reopened")
        guard let number = bar.popover.contentViewController?.view.window?.windowNumber,
              let escape = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: number,
                    context: nil, characters: "\u{1b}", charactersIgnoringModifiers: "\u{1b}",
                    isARepeat: false, keyCode: 53) else { throw Failure("Missing popover") }
        NSApp.sendEvent(escape)
        precondition(!bar.popover.isShown, "Escape did not dismiss the menu")
        for _ in 0..<4 {
            button.performClick(nil)
            precondition(bar.popover.isShown, "Menu failed to reopen")
            button.performClick(nil)
            precondition(!bar.popover.isShown, "Repeat press left menu open")
        }
        print("Escape and four rapid open/close cycles passed")
    }
}
