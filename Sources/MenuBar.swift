import SwiftUI

// Keep the status button and the popover in one place, including dismissal
// when macOS closes the popover before delivering a second button press.
final class MenuBar: NSObject, NSPopoverDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let popover = NSPopover()
    private let model: Model
    private var closingEvent: NSEvent?
    private var keyMonitor: Any?
    private var screenObserver: NSObjectProtocol?

    init(model: Model) {
        self.model = model
        super.init()
        guard let button = item.button else { return }
        button.image = StatusGlyph.image
        button.imagePosition = .imageOnly
        button.imageScaling = .scaleNone
        button.alignment = .center
        button.setAccessibilityLabel("Bowtie")
        button.target = self
        button.action = #selector(press)
        button.sendAction(on: [.leftMouseDown, .rightMouseDown])
        popover.behavior = .transient
        popover.animates = false
        popover.delegate = self
        screenObserver = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                                                object: nil, queue: .main) { [weak self] _ in
            self?.close()
        }
        update()
    }

    deinit {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        if let screenObserver { NotificationCenter.default.removeObserver(screenObserver) }
        NSStatusBar.system.removeStatusItem(item)
    }

    func update() {
        item.button?.toolTip = "Bowtie · " + model.status + "\nRight-click to open the workspace"
        item.button?.setAccessibilityValue(model.status)
        // AppKit can detach the popover if the variable-length button is
        // resized while open. Apply the latest column count on dismissal.
        guard !popover.isShown else { return }
        let position = model.running && model.prefs.indicator && model.live.columns.count > 1
            ? model.live.index.map { "\($0 + 1)/\(model.live.columns.count)" } ?? "" : ""
        item.button?.imagePosition = position.isEmpty ? .imageOnly : .imageLeading
        item.button?.font = .monospacedDigitSystemFont(ofSize:11,weight:.medium)
        item.button?.title = position
    }

    @objc func press() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseDown || event?.modifierFlags.contains(.control) == true {
            close()
            model.show?(.workspace)
        } else if !popover.isShown, let event, event === closingEvent {
            closingEvent = nil
        } else {
            toggle()
        }
    }

    func toggle() {
        if popover.isShown { close() }
        else { present() }
    }

    func present() {
        guard let button = item.button, let anchor = button.window, !popover.isShown else { return }
        model.refresh()
        // Size against the screen containing the item, even with a hidden
        // menu bar or a Dock on the bottom of a short secondary display.
        let rect = anchor.convertToScreen(button.convert(button.bounds, to: nil))
        let room = rect.minY - (anchor.screen?.visibleFrame.minY ?? 0) - 40
        let content = QuickPanel(maxHeight: max(160, room), dismiss: { [weak self] in self?.close() })
            .environmentObject(model)
        let controller = NSHostingController(rootView: content)
        popover.contentViewController = controller
        controller.view.layoutSubtreeIfNeeded()
        popover.contentSize = controller.view.fittingSize
        // Let AppKit track the whole button as the position indicator changes
        // its width. A fixed rect would retain the previous button center.
        popover.show(relativeTo: .zero, of: button, preferredEdge: .minY)
        guard popover.isShown else { return }
        button.highlight(true)
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.popover.isShown, event.keyCode == 53 else { return event }
            self.close()
            return nil
        }
    }

    func close() {
        if popover.isShown { popover.close() }
    }

    func popoverDidClose(_ notification: Notification) {
        update()
    }

    func popoverWillClose(_ notification: Notification) {
        closingEvent = NSApp.currentEvent
        item.button?.highlight(false)
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
    }
}
