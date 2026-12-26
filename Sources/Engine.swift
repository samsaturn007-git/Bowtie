import AppKit
import ServiceManagement

enum Engine {
    #if BOWTIE_RECOVERY_TEST
    static let root = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
    static var helper: URL { root.appendingPathComponent("BowtieWindows") }
    #else
    static var helper: URL { Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/BowtieWindows") }
    static let root = FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("Bowtie")
    #endif
    static let config = root.appendingPathComponent("windows.toml")
    static let log = root.appendingPathComponent("engine.log")
    static func process(_ args: [String]) -> Process {
        let p = Process()
        p.executableURL = helper
        p.arguments = args
        p.environment = ["HOME":NSHomeDirectory(),"PATH":"/usr/bin:/bin","XDG_STATE_HOME":root.path,
                         "XDG_CONFIG_HOME":root.path,"PANERU_CONFIG":config.path,"RUST_LOG":"error",
                         "PANERU_MACH_SERVICE":"app.bowtie.mac.windows.\(getuid())",
                         "BOWTIE_PARENT":String(getpid())]
        return p
    }
    static func write(_ settings: Settings) throws {
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        let text = settings.config(reduceMotion:NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        if (try? String(contentsOf:config,encoding:.utf8)) != text { try text.write(to:config,atomically:false,encoding:.utf8) }
    }
    // Calls run on Model's serial command queue. Each response occupies
    // exactly one line. Never replay a timed-out swap, toggle or focus step.
    private static var client: WindowClient?
    static func disconnect() {
        client?.close()
        client = nil
    }
    static func call(_ args: [String]) throws -> Data {
        if client?.isRunning != true { client = try WindowClient() }
        do {
            guard let client else { throw Failure("Window connection unavailable.") }
            return try client.request(args)
        } catch {
            disconnect()
            throw error
        }
    }
    static func snapshot() throws -> Strip {
        let state = try JSONDecoder().decode(ScreenSet.self,from:call(["bowtie","snapshot"]))
        guard let strip = state.current else { throw Failure("No active desktop found.") }
        return strip
    }
    static func apply(_ s: Strip, to old: Strip, preset: Layout?) throws {
        _ = try call(["bowtie","apply",s.operations(from:old, preset:preset)])
    }
}

enum Page: String, CaseIterable {
    case workspace = "Workspace", spaces = "Workspaces", builder = "Layout Builder", general = "General", gestures = "Gestures", shortcuts = "Shortcuts", rules = "App Rules", setup = "Mac Setup", about = "About"
    var icon: String {
        switch self {
        case .workspace: "rectangle.split.2x1"
        case .spaces: "square.stack.3d.up"
        case .builder: "rectangle.3.group"
        case .general: "slider.horizontal.3"
        case .gestures: "hand.draw"
        case .shortcuts: "keyboard"
        case .rules: "square.grid.2x2"
        case .setup: "macbook"
        case .about: "info.circle"
        }
    }
}
final class Model: ObservableObject {
    @Published var page = Page.workspace { didSet { if page != .shortcuts { recording = nil } } }
    @Published var prefs: Settings {
        didSet {
            if let data = try? JSONEncoder().encode(prefs) { UserDefaults.standard.set(data,forKey:"prefs") }
            if prefs.spaces.map(\.id) != oldValue.spaces.map(\.id) || prefs.style != oldValue.style || prefs.custom != oldValue.custom || prefs.disabled != oldValue.disabled { rebind() }
            if prefs.appearance != oldValue.appearance { setAppearance() }
            if prefs.indicator != oldValue.indicator { statusChanged?() }
            guard helper != nil else { return }
            saveWork?.cancel()
            let task = DispatchWorkItem { [weak self] in
                guard let self else { return }
                do { try Engine.write(self.prefs) } catch { self.error = error.localizedDescription }
            }
            saveWork = task
            DispatchQueue.main.asyncAfter(deadline:.now()+0.3,execute:task)
        }
    }
    @Published var trusted = AXIsProcessTrusted() { didSet { statusChanged?() } }
    @Published var running = false { didSet { statusChanged?() } }
    @Published var busy = false { didSet { statusChanged?() } }
    @Published var error: String?
    @Published var demo = Strip.demo
    @Published var live = Strip(columns:[]) { didSet { statusChanged?() } }
    @Published var overlay: ToolOverlay?
    @Published var scratch = [ScratchItem]()
    @Published var focusBackup: Strip?
    @Published var recovery: SavedSpace?
    @Published var switchPending = false
    @Published var gallery = Blueprint.gallery
    @Published var loadingGallery = false
    @Published var draft = Blueprint.gallery.first ?? Blueprint(name:"Custom",columns:[.init()])
    var displayObserver: NSObjectProtocol?
    var workstationTask: DispatchWorkItem?
    var switchTask: DispatchWorkItem?
    var lastTopology = [String]()
    var lastCheckpoint = Date.distantPast
    var lastGoodSnapshot: Date?
    var launchTime = Date()
    var monitoring = false
    var updateCheck: (() -> Void)?
    var updatePolicy: ((Bool) -> Void)?
    @Published var autoUpdate = false
    var paletteMove: ((Int) -> Void)?
    var closeDashboard: (() -> Void)?
    var diagnosticReport: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Dev"
        let last = lastGoodSnapshot?.formatted() ?? "None"
        return """
        Bowtie \(version) · \(ProcessInfo.processInfo.operatingSystemVersionString)
        Status  \(status) · Accessibility  \(trusted ? "allowed" : "off")
        Engine  \(helper?.isRunning == true ? "running" : "stopped") · Retries  \(crashes)
        Snapshot  \(last) · Consecutive failures  \(snapshotFailures)
        Displays  \(NSScreen.screens.count) · Tiled  \(live.tiles.count) · Floating  \(live.floating.count)
        Shortcuts  \(HotKeys.shared.refs.count) active · \(conflicts.count) conflicts
        Recovery  \(recovery == nil ? "clear" : "available")
        """
    }
    @Published var selected: Layout? = .three
    @Published var recording: String? { didSet { if oldValue != recording { rebind() } } }
    @Published var conflicts = Set<String>()
    @Published var recordError: String?
    @Published var canUndo = false
    @Published var canRedo = false
    @Published var login = SMAppService.mainApp.status == .enabled
    var strip: Strip { running ? live : demo }
    var status: String { busy ? (requestedStop ? "Restoring windows…" : "Starting…") : running ? "Running" : trusted ? "Stopped" : "Setup needed" }
    var show: ((Page)->Void)?
    var toggleMenu: (() -> Void)?
    var statusChanged: (()->Void)?
    var panelVisible: (()->Bool)?
    var helper: Process?
    var quitting = false
    private var saveWork: DispatchWorkItem?
    var demoHistory = LayoutHistory()
    private var demoSelection: Layout? = .three
    let queue = DispatchQueue(label:"app.bowtie.actions",qos:.userInitiated)
    // Keep the live selection alongside its history on the serial command queue.
    var history = LayoutHistory()
    var liveSelection: Layout?
    private var polling = false
    private var snapshotFailures = 0
    private let snapshotError = "Bowtie can’t read this desktop. Check Mac Setup if the problem continues."
    private var pendingRefresh: DispatchWorkItem?
    var crashes = 0
    var requestedStop = false
    private var lastSwipe = Date.distantPast
    private var monitor: Any?
    init() {
        prefs = UserDefaults.standard.data(forKey:"prefs").flatMap { try? Settings.decode($0) } ?? Settings()
    }
    func setAppearance() {
        NSApp.appearance = prefs.appearance == 0 ? nil : NSAppearance(named:prefs.appearance == 1 ? .aqua : .darkAqua)
    }
    func boot(resume: Bool = true) {
        setAppearance()
        installMonitoring()
        HotKeys.shared.perform = { [weak self] in self?.run($0) }
        monitor = NSEvent.addLocalMonitorForEvents(matching:[.keyDown,.scrollWheel]) { [weak self] event in
            guard let self else { return event }
            if event.type == .scrollWheel {
                guard !self.running, self.page == .workspace, self.overlay == nil, event.modifierFlags.contains(self.prefs.scrollFlags) else { return event }
                let delta = abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY) ? event.scrollingDeltaX : event.scrollingDeltaY
                if event.momentumPhase.isEmpty, abs(delta) > 0.6, Date().timeIntervalSince(self.lastSwipe) > 0.23 {
                    self.lastSwipe = Date()
                    self.run((delta < 0) == self.prefs.natural ? "focus east" : "focus west")
                }
                return nil
            }
            if self.overlay == .palette, [125,126].contains(event.keyCode) {
                self.paletteMove?(event.keyCode == 125 ? 1 : -1)
                return nil
            }
            if self.overlay != nil {
                if event.keyCode == 53 { self.overlay = nil; return nil }
                return event
            }
            if self.recording != nil { self.capture(event); return nil }
            // Carbon consumes registered system hotkeys before local dispatch.
            // A key delivered directly to our nonactivating panel can bypass
            // Carbon. Handle that key once here, excluding known conflicts.
            if self.page == .workspace, event.window is NSPanel,
               !(event.window?.firstResponder is NSTextView), let key = Chord(event:event),
               let a = self.prefs.actions.first(where: { $0.chord == key && !self.conflicts.contains($0.id) }) {
                self.run(a.command)
                return nil
            }
            if event.window is NSPanel {
                let flags = event.modifierFlags.intersection([.command, .shift, .control, .option])
                if flags == .command && event.charactersIgnoringModifiers == "k" {
                    self.run("palette")
                    return nil
                }
                if flags == .command && event.charactersIgnoringModifiers == "," {
                    self.show?(.general)
                    return nil
                }
                if self.page == .workspace, event.charactersIgnoringModifiers?.lowercased() == "z",
                   flags == .command || flags == [.command, .shift] {
                    let redo = flags.contains(.shift)
                    if redo ? self.canRedo : self.canUndo { self.run(redo ? "redo" : "undo") }
                    return nil
                }
            }
            return event
        }
        Timer.scheduledTimer(withTimeInterval:1.4,repeats:true) { [weak self] _ in
            guard let self else { return }
            let ok = AXIsProcessTrusted()
            if self.trusted != ok {
                self.trusted = ok
                if !ok && self.helper != nil { self.stop() }
            }
            let login = SMAppService.mainApp.status == .enabled
            if self.login != login { self.login = login }
            if self.running { self.refresh() }
        }.tolerance = 0.3
        if recovery != nil {
            error = "The last session ended unexpectedly. Start Bowtie to recover it or discard the checkpoint."
            show?(.spaces)
        } else if resume && prefs.resume && trusted { start() }
    }
    func openFinder() {
        error = nil
        if !NSWorkspace.shared.open(FileManager.default.homeDirectoryForCurrentUser) {
            error = "Couldn’t open Finder. Open a resizable window in another app to get started."
        }
    }
    func requestAccess() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        trusted = AXIsProcessTrustedWithOptions([key:true] as CFDictionary)
        if !trusted { settingsPane("com.apple.preference.security?Privacy_Accessibility") }
    }
    func settingsPane(_ path: String) {
        guard let url = URL(string:"x-apple.systempreferences:"+path), NSWorkspace.shared.open(url) else {
            error = "Couldn’t open this pane. Open System Settings from the Apple menu."
            return
        }
    }
    func setLogin(_ value: Bool) {
        do {
            if value { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            login = SMAppService.mainApp.status == .enabled
            if SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        } catch { self.error = error.localizedDescription }
    }
    func toggle() {
        guard !busy else { return }
        if !trusted { requestAccess() }
        else if running { stop() }
        else { crashes = 0; start() }
    }
    func start() {
        guard helper == nil, !busy, trusted, !quitting else { return }
        demoSelection = selected
        if !scratch.isEmpty {
            if scratch.contains(where:{ $0.element != nil }) { releaseScratch() }
            else { resetDemo(); demoSelection = selected }
        }
        focusBackup = nil
        do {
            error = nil
            requestedStop = false
            try Engine.write(prefs)
            let p = Engine.process(["launch"])
            try? FileManager.default.removeItem(at:Engine.root.appendingPathComponent("previous.log"))
            try? FileManager.default.moveItem(at:Engine.log,to:Engine.root.appendingPathComponent("previous.log"))
            try Data().write(to:Engine.log)
            let log = try FileHandle(forWritingTo:Engine.log)
            p.standardOutput = log
            p.standardError = log
            p.terminationHandler = { [weak self] proc in
                DispatchQueue.main.async { self?.ended(proc) }
            }
            try p.run()
            helper = p
            launchTime = Date()
            busy = true
            rebind()
            queue.async {
                Engine.disconnect()
                self.history = LayoutHistory()
                self.liveSelection = nil
                // The helper registers its port before finishing its first desktop scan.
                Thread.sleep(forTimeInterval:0.24)
                let deadline = Date().addingTimeInterval(8)
                for _ in 0..<15 where Date() < deadline {
                    guard p.isRunning else { return }
                    if let s = try? Engine.snapshot() {
                        DispatchQueue.main.async {
                            guard self.helper === p, p.isRunning, !self.quitting, !self.requestedStop else { return }
                            self.running = true
                            self.snapshotFailures = 0
                            self.busy = false
                            self.prefs.resume = true
                            self.live = s
                            self.canUndo = false
                            self.canRedo = false
                            self.selected = nil
                            self.rebind()
                            self.lastGoodSnapshot = Date()
                            self.checkWorkstation(force:true)
                            if self.crashes > 0, let recovery = self.recovery { self.restoreSpace(recovery) }
                        }
                        return
                    }
                    Thread.sleep(forTimeInterval:0.2)
                }
                if p.isRunning {
                    p.terminate()
                    DispatchQueue.main.asyncAfter(deadline:.now()+6) {
                        if self.helper === p && p.isRunning && !self.running { kill(p.processIdentifier,SIGKILL) }
                    }
                }
            }
        } catch { self.error = error.localizedDescription }
    }
    func stop() {
        guard let p = helper else { return }
        requestedStop = true
        cancelSwitch()
        releaseScratch()
        focusBackup = nil
        prefs.resume = false
        busy = true
        running = false
        selected = demoSelection
        syncHistory(demoHistory)
        conflicts = []
        HotKeys.shared.clear()
        if p.isRunning { p.terminate() }
        DispatchQueue.main.asyncAfter(deadline:.now()+6) { [weak self] in
            guard let self, self.helper === p, p.isRunning, self.requestedStop else { return }
            kill(p.processIdentifier,SIGKILL)
            self.error = "The window engine did not respond to Stop. A recovery checkpoint was kept."
        }
    }
    private func ended(_ p: Process) {
        guard helper === p else { return }
        let expected = requestedStop
        helper = nil
        pendingRefresh?.cancel()
        queue.async { Engine.disconnect() }
        running = false
        conflicts = []
        busy = false
        HotKeys.shared.clear()
        selected = demoSelection
        syncHistory(demoHistory)
        cancelSwitch()
        focusBackup = nil
        if quitting || expected {
            if p.terminationStatus == 0 && recovery == nil { clearCheckpoint() }
            return
        }
        releaseScratch()
        loadRecovery()
        if Date().timeIntervalSince(launchTime) > 120 { crashes = 0 }
        if crashes < 2 && trusted {
            crashes += 1
            busy = true
            rebind()
            DispatchQueue.main.asyncAfter(deadline:.now()+Double(crashes)) { [weak self] in
                guard let self, self.busy, self.helper == nil, !self.requestedStop, !self.quitting else { return }
                self.busy = false
                self.start()
            }
        } else {
            prefs.resume = false
            error = "Window engine stopped. Check access and open the engine log in Mac setup."
            show?(.setup)
        }
    }
    func quit() {
        quitting = true
        cancelSwitch()
        releaseScratch()
        HotKeys.shared.clear()
        if let p = helper, p.isRunning {
            p.terminate()
            DispatchQueue.global().asyncAfter(deadline:.now()+10) {
                if p.isRunning { kill(p.processIdentifier,SIGKILL) }
            }
            p.waitUntilExit()
            if p.terminationStatus == 0 && recovery == nil { clearCheckpoint() }
        }
    }
    func refresh() {
        guard running, !polling, let current = helper else { return }
        polling = true
        queue.async {
            let snapshot = try? Engine.desks()
            let result = snapshot?.first?.strip
            if let result { self.history.reconcile(with: result) }
            let state = self.history
            DispatchQueue.main.async {
                self.polling = false
                guard self.running, self.helper === current else { return }
                guard let result else {
                    self.snapshotFailures += 1
                    if self.snapshotFailures == 4 && current.isRunning {
                        current.terminate()
                        DispatchQueue.main.asyncAfter(deadline:.now()+6) {
                            if self.helper === current && current.isRunning { kill(current.processIdentifier,SIGKILL) }
                        }
                    }
                    if self.snapshotFailures == 2 && self.error == nil { self.error = self.snapshotError }
                    return
                }
                self.snapshotFailures = 0
                if self.error == self.snapshotError { self.error = nil }
                self.lastGoodSnapshot = Date()
                if let snapshot { self.checkpoint(snapshot) }
                if self.live != result { self.live = result }
                self.syncHistory(state)
            }
        }
    }
    func rebind() {
        HotKeys.shared.clear()
        if running && recording == nil { conflicts = HotKeys.shared.bind(prefs.actions) }
        else if busy && !requestedStop && recording == nil {
            conflicts = HotKeys.shared.bind(prefs.actions.filter { $0.command == "stop" })
        } else if !running { conflicts = [] }
    }
    func restoreShortcut(_ id: String) {
        var next = prefs
        next.custom.removeValue(forKey: id)
        next.disabled.remove(id)
        if let chord = next.actions.first(where: { $0.id == id })?.chord,
           let collision = next.actions.first(where: { $0.id != id && $0.chord == chord }) {
            error = "Choose a different shortcut for " + collision.name + " before restoring " + chord.text + "."
            return
        }
        error = nil
        recording = nil
        prefs = next
    }
    func clear(_ id: String) {
        prefs.disabled.insert(id)
        prefs.custom.removeValue(forKey:id)
        recording = nil
        recordError = nil
    }
    func capture(_ e: NSEvent) {
        guard let id = recording else { return }
        if e.keyCode == 53 { recording = nil; recordError = nil; return }
        if [51,117].contains(e.keyCode) { clear(id); return }
        guard let chord = Chord(event:e) else { recordError = "Include Control, Option or Command."; return }
        if let existing = prefs.actions.first(where:{ $0.id != id && $0.chord == chord }) {
            recordError = "Already assigned to \(existing.name)."; return
        }
        guard HotKeys.shared.available(chord) else { recordError = "This shortcut is in use by macOS or another app."; return }
        prefs.custom[id] = chord
        prefs.disabled.remove(id)
        recording = nil
        recordError = nil
    }
    func hint(_ command: String, _ label: String) -> String {
        guard let chord = prefs.actions.first(where: { $0.id == command })?.chord else { return label }
        return label + "   " + chord.text
    }
    func syncHistory(_ value: LayoutHistory) {
        if canUndo != !value.past.isEmpty { canUndo = !value.past.isEmpty }
        if canRedo != !value.future.isEmpty { canRedo = !value.future.isEmpty }
    }
    func resetDemo() {
        guard !running && !busy else { return }
        error = nil
        demo = .demo
        focusBackup = nil
        scratch.removeAll()
        selected = .three
        demoHistory = LayoutHistory()
        syncHistory(demoHistory)
    }
    func select(_ id: Int) {
        guard !busy else { return }
        if !running { demo.select(id); return }
        run("select \(id)")
    }
    func run(_ command: String) {
        if handleWorkspaceCommand(command) { return }
        if command == "show" { show?(.workspace); return }
        if command == "menu" { toggleMenu?(); return }
        guard !busy else { return }
        error = nil
        let arg = String(command.split(separator:" ").last ?? "")
        let layout = command.hasPrefix("layout ") ? Layout(rawValue:arg) : nil
        let defaultWidth = prefs.defaultWidth
        let restoring = command == "undo" || command == "redo"
        let focusOnly = command.hasPrefix("focus ") || command.hasPrefix("select ")
        if !running {
            if restoring {
                demoHistory.restore(redo: command == "redo", current: (demo, selected)) { target in
                    demo = target.strip
                    selected = target.layout
                }
            } else {
                let old = demo
                if let layout {
                    guard demo.allows(layout) else { error = demo.layoutHint(layout); return }
                    demo.arrange(layout, defaultWidth: defaultWidth)
                }
                else if command.hasPrefix("width "), let ratio = Double(arg), let i = demo.index {
                    demo.columns[i].width_ratio = ratio
                } else { demo.preview(command) }
                if demo != old && !focusOnly {
                    demoHistory.record((old, selected))
                    selected = layout
                } else if let layout { selected = layout }
            }
            syncHistory(demoHistory)
            return
        }
        guard let current = helper else { return }
        pendingRefresh?.cancel()
        queue.async {
            guard current.isRunning else { return }
            do {
                let previousLayout = self.liveSelection
                var selection = focusOnly ? previousLayout : layout
                if restoring {
                    let now = try Engine.snapshot()
                    self.history.reconcile(with: now)
                    selection = previousLayout
                    try self.history.restore(redo: command == "redo", current: (now, previousLayout)) { target in
                        try Engine.apply(target.strip, to: now, preset: target.layout)
                        selection = target.layout
                    }
                } else if layout != nil || command.hasPrefix("width ") || command == "balance" {
                    let old = try Engine.snapshot()
                    self.history.reconcile(with: old)
                    guard !old.tiles.isEmpty else { throw Failure("Open a resizable window first.") }
                    var new = old
                    if let layout {
                        guard old.allows(layout) else { throw Failure(old.layoutHint(layout)) }
                        new.arrange(layout, defaultWidth: defaultWidth)
                    }
                    else if let i = old.index {
                        if command == "balance" { new.preview(command) }
                        else if let ratio = Double(arg) { new.columns[i].width_ratio = ratio }
                    } else { throw Failure("Select a tiled window first.") }
                    // Reapplying an unchanged preset still brings the entire
                    // group into view if the user has scrolled away.
                    if new != old || layout != nil {
                        try Engine.apply(new, to: old, preset: layout)
                        if new != old { self.history.record((old, previousLayout)) }
                    }
                } else if command.hasPrefix("select "), let n = Int(arg) {
                    _ = try Engine.call(["bowtie","apply","[{\"focus\":\(n)}]"])
                } else {
                    _ = try Engine.call(["window"] + command.split(separator:" ").map(String.init))
                    if !focusOnly { self.history.discardRedo() }
                }
                self.liveSelection = selection
                let state = self.history
                let appliedLayout = selection
                DispatchQueue.main.async {
                    guard self.helper === current, self.running else { return }
                    self.syncHistory(state)
                    if !focusOnly { self.selected = appliedLayout }
                    guard self.prefs.indicator || self.panelVisible?() == true else { return }
                    self.pendingRefresh?.cancel()
                    let task = DispatchWorkItem { [weak model = self] in model?.refresh() }
                    self.pendingRefresh = task
                    DispatchQueue.main.asyncAfter(deadline:.now()+0.14,execute:task)
                }
            } catch {
                DispatchQueue.main.async { self.error = error.localizedDescription }
            }
        }
    }
}
