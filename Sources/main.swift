import AppKit
import SwiftUI
import Sparkle

final class Dashboard: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command {
            if event.keyCode == 13 { performClose(nil); return true }
            if event.keyCode == 12 { NSApp.terminate(nil); return true }
            if let editor = firstResponder as? NSTextView {
                switch event.charactersIgnoringModifiers {
                case "a": editor.selectAll(nil)
                case "c": editor.copy(nil)
                case "x": editor.cut(nil)
                case "v": editor.paste(nil)
                case "z": editor.undoManager?.undo()
                default: return super.performKeyEquivalent(with: event)
                }
                return true
            }
        }
        return super.performKeyEquivalent(with:event)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let model = Model()
    var menuBar: MenuBar!
    var panel: Dashboard!
    var updater: SPUStandardUpdaterController!
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        updater = SPUStandardUpdaterController(startingUpdater:true,updaterDelegate:nil,userDriverDelegate:nil)
        model.autoUpdate = updater.updater.automaticallyChecksForUpdates && updater.updater.automaticallyDownloadsUpdates
        model.updatePolicy = { [weak self] enabled in
            self?.updater.updater.automaticallyChecksForUpdates = enabled
            self?.updater.updater.automaticallyDownloadsUpdates = enabled
            self?.model.autoUpdate = enabled
        }
        model.updateCheck = { [weak self] in self?.updater.checkForUpdates(nil) }
        model.closeDashboard = { [weak self] in self?.panel.orderOut(nil) }
        menuBar = MenuBar(model: model)
        panel = Dashboard(contentRect:NSRect(x:0,y:0,width:955,height:718),
                          styleMask:[.titled,.closable,.resizable,.miniaturizable,.fullSizeContentView,.nonactivatingPanel],
                          backing:.buffered,defer:false)
        panel.delegate = self
        panel.title = "Bowtie"
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isReleasedWhenClosed = false
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.collectionBehavior = [.moveToActiveSpace,.fullScreenAuxiliary]
        panel.contentView = NSHostingView(rootView:PanelView().environmentObject(model))
        panel.center()
        panel.setFrameAutosaveName("BowtiePanel")
        model.show = { [weak self] in self?.open($0) }
        model.toggleMenu = { [weak self] in self?.menuBar.toggle() }
        model.panelVisible = { [weak self] in self?.panel.isVisible == true || self?.menuBar.popover.isShown == true }
        model.statusChanged = { [weak self] in self?.menuBar.update() }
        let playground = CommandLine.arguments.contains("--playground")
        model.boot(resume: !playground)
        let version = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""
        let updated = UserDefaults.standard.string(forKey: "lastShownBuild") != version
        if model.recovery != nil { open(.spaces) }
        else if playground || updated || !model.prefs.resume || !model.trusted {
            open(.workspace)
            UserDefaults.standard.set(version, forKey: "lastShownBuild")
        }
    }
    func open(_ page:Page) {
        menuBar.close()
        model.page = page
        model.refresh()
        if panel.isMiniaturized { panel.deminiaturize(nil) }
        panel.makeKeyAndOrderFront(nil)
        panel.orderFrontRegardless()
    }
    func applicationShouldHandleReopen(_ sender: NSApplication,hasVisibleWindows flag: Bool) -> Bool {
        open(.workspace)
        return true
    }
    func application(_ application:NSApplication,open urls:[URL]) {
        for url in urls {
            guard let action = Action.parse(url) else { continue }
            if action == "menu" { menuBar.toggle() }
            else if action == "show" { open(.workspace) }
            else if ["palette","builder","overview","save","stop"].contains(action) || model.running { model.run(action) }
            else { open(.workspace); model.error = "Start Bowtie before using automation." }
        }
    }
    func windowDidResignKey(_ notification: Notification) { model.recording = nil }
    func windowWillClose(_ notification:Notification) { model.recording = nil; model.overlay = nil }
    func applicationWillTerminate(_ notification: Notification) { model.quit() }
}
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
