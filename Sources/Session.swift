import AppKit

enum ToolOverlay { case palette, overview }

extension Settings {
    var scrollFlags: NSEvent.ModifierFlags {
        switch scrollKey {
        case "ctrl": return .control
        case "cmd": return .command
        case "ctrl + alt": return [.control,.option]
        default: return .option
        }
    }
    var scrollLabel: String {
        ["ctrl":"Control", "cmd":"Command", "ctrl + alt":"Control–Option"][scrollKey] ?? "Option"
    }
}

extension Engine {
    static func displayKey(_ id: UInt32) -> String {
        guard let uuid = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue() else { return "display-\(id)" }
        return CFUUIDCreateString(nil,uuid) as String
    }

    // Active display first. Other displays contribute only their visible Space.
    static func desks() throws -> [Desk] {
        let snapshot = try JSONDecoder().decode(ScreenSet.self,from:call(["bowtie","snapshot"]))
        guard snapshot.current != nil else { throw Failure("No active desktop found.") }
        let displays = snapshot.displays.sorted { $0.active && !$1.active }
        return displays.compactMap { screen in
            guard let strip = screen.workspaces.first(where:\.active) else { return nil }
            return Desk(key:displayKey(screen.id ?? 0),strip:strip.cleaned(focus:snapshot.focused),bounds:screen.frame)
        }
    }

    static func rearrange(_ old: [Desk], _ next: [Desk]) throws {
        for json in try Arrangement.batches(from:old,to:next) {
            _ = try call(["bowtie","apply",json])
        }
    }
}

// Use the exact Accessibility window behind a helper ID, including when
// multiple documents share a title. Never minimize an entire application.
@_silgen_name("_AXUIElementGetWindow")
private func windowNumber(_ element: AXUIElement, _ id: UnsafeMutablePointer<CGWindowID>) -> AXError

struct ScratchItem: Identifiable {
    let tile: Tile
    var element: AXUIElement?
    var hidden: Bool
    var id: Int { tile.id }

    static func locate(_ tile: Tile) throws -> AXUIElement {
        for app in NSRunningApplication.runningApplications(withBundleIdentifier:tile.bundle_id) {
            let root = AXUIElementCreateApplication(app.processIdentifier)
            var raw: CFTypeRef?
            AXUIElementSetMessagingTimeout(root,0.5)
            guard AXUIElementCopyAttributeValue(root,kAXWindowsAttribute as CFString,&raw) == .success,
                  let windows = raw as? [AXUIElement] else { continue }
            for window in windows {
                var id: CGWindowID = 0
                if windowNumber(window,&id) == .success && Int(id) == tile.id { return window }
            }
        }
        throw Failure("The scratchpad window is no longer available.")
    }

    func setHidden(_ value: Bool) throws {
        guard let element else { return }
        guard AXUIElementSetAttributeValue(element,kAXMinimizedAttribute as CFString,
                                           value ? kCFBooleanTrue : kCFBooleanFalse) == .success else {
            throw Failure("This window couldn’t change its minimized state. Check its Dock icon.")
        }
        if !value { AXUIElementPerformAction(element,kAXRaiseAction as CFString) }
    }
}

extension Model {
    func handleWorkspaceCommand(_ command: String) -> Bool {
        switch command {
        case "stop":
            if helper != nil { stop() }
            else if busy { requestedStop = true; busy = false; prefs.resume = false; HotKeys.shared.clear() }
        case "palette":
            if overlay == .palette { overlay = nil }
            else { show?(page); overlay = .palette }
        case "overview":
            if running, let process = helper {
                closeDashboard?()
                queue.async {
                    guard process.isRunning else { return }
                    do { _ = try Engine.call(["overview"]) }
                    catch { DispatchQueue.main.async { self.error = error.localizedDescription } }
                }
            } else { show?(.workspace); overlay = .overview }
        case "builder": show?(.builder)
        case "save": show?(.spaces)
        case "rules":
            let rules = prefs.rules
            edit(completion:{ _ in self.page = .workspace }) { $0.applyRules(rules) }
        case "zen":
            let backup = focusBackup
            edit(completion:{ old in self.focusBackup = backup == nil ? old : nil }) { current in
                if let backup {
                    guard current.tiles.map(\.id) == backup.tiles.map(\.id), current.native_id == backup.native_id else {
                        DispatchQueue.main.async { self.focusBackup = nil }
                        throw Failure("Windows changed during focus mode. Select a layout to continue.")
                    }
                    current.columns = backup.columns
                    current.focus = backup.focus
                } else { try current.enterFocusMode() }
            }
        case "stash": stash()
        case "scratchpad":
            if let item = scratch.last { toggleScratch(item.id) }
            else { error = "Add a window to the scratchpad first."; show?(.spaces) }
        default:
            guard command.hasPrefix("workspace ") else { return false }
            let ref = String(command.dropFirst(10))
            let space: SavedSpace?
            if let index = Int(ref), index > 0, index <= prefs.spaces.count { space = prefs.spaces[index-1] }
            else { space = prefs.spaces.first { $0.id.uuidString == ref } }
            if let space { restoreSpace(space) }
            else { error = "Workspace not found."; show?(.spaces) }
        }
        return true
    }

    func edit(completion: @escaping (Strip)->Void = { _ in }, _ change: @escaping (inout Strip) throws -> Void) {
        guard !busy else { return }
        error = nil
        if !running {
            do {
                let before = demo
                var result = demo
                try change(&result)
                if before != result {
                    demoHistory.record((before,selected))
                    demo = result
                    selected = nil
                    syncHistory(demoHistory)
                }
                completion(before)
            } catch { self.error = error.localizedDescription }
            return
        }
        guard let process = helper else { return }
        queue.async {
            guard process.isRunning else { return }
            do {
                guard let old = try Engine.desks().first else { throw Failure("No visible desktop.") }
                var next = old
                try change(&next.strip)
                if next != old {
                    try Engine.rearrange([old],[next])
                    self.history.reconcile(with:old.strip)
                    if next.strip.tiles.map(\.id) == old.strip.tiles.map(\.id) {
                        self.history.record((old.strip,self.liveSelection))
                    } else { self.history = LayoutHistory() }
                    self.liveSelection = nil
                }
                DispatchQueue.main.async {
                    guard self.helper === process, self.running else { return }
                    completion(old.strip)
                    self.selected = nil
                    self.refresh()
                }
            } catch { DispatchQueue.main.async { self.error = error.localizedDescription; self.refresh() } }
        }
    }

    func saveSpace(_ raw: String, profile: Bool, replacing id: UUID? = nil) {
        let name = raw.trimmingCharacters(in:.whitespacesAndNewlines)
        guard name.usableName, !prefs.spaces.contains(where:{ $0.name.caseInsensitiveCompare(name) == .orderedSame && $0.id != id }) else {
            error = "Use a unique workspace name of up to 80 characters."
            return
        }
        func store(_ desks: [Desk]) {
            var space = SavedSpace(name:name,desks:desks,sample:!running,isProfile:profile)
            guard space.valid else { error = "Open a window before saving."; return }
            if let id, let index = prefs.spaces.firstIndex(where:{ $0.id == id }) {
                space.id = id
                space.launch = prefs.spaces[index].launch
                space.automatic = prefs.spaces[index].automatic && space.signature == prefs.spaces[index].signature
                prefs.spaces[index] = space
            } else { prefs.spaces.append(space) }
            error = nil
        }
        if !running { store([Desk(key:"sample",strip:demo)]); return }
        guard let process = helper else { return }
        queue.async {
            do {
                let desks = try Engine.desks()
                DispatchQueue.main.async {
                    guard self.running, self.helper === process else { return }
                    if profile && desks.count != NSScreen.screens.count {
                        self.error = "Each display needs a visible desktop to save a profile."
                    } else { store(profile ? desks : Array(desks.prefix(1))) }
                }
            } catch { DispatchQueue.main.async { self.error = error.localizedDescription } }
        }
    }

    func cancelSwitch() {
        switchTask?.cancel()
        switchTask = nil
        workstationTask?.cancel()
        switchPending = false
    }

    func restoreSpace(_ space: SavedSpace) {
        guard space.sample == !running else {
            error = space.sample ? "Stop tiling to switch to a playground workspace." : "Start Bowtie to restore this workspace."
            show?(.spaces)
            return
        }
        guard !busy, !switchPending else { return }
        error = nil
        focusBackup = nil
        if !running {
            edit { strip in
                let result = try space.restore(on:[Desk(key:"sample",strip:strip)])
                strip = result.desks[0].strip
            }
            return
        }
        guard let process = helper else { return }
        if space.isProfile && space.signature != Self.topology {
            error = "Connect the displays saved with this profile first."
            return
        }
        switchPending = true
        let deadline = Date().addingTimeInterval(8)
        func attempt(_ launching: [String]?) {
            guard self.helper === process, self.running, self.switchPending else { return }
            self.queue.async {
                guard process.isRunning else { return }
                do {
                    let all = try Engine.desks()
                    let current = space.isProfile ? all : Array(all.prefix(1))
                    let pending = launching ?? (space.launch ? space.missingApps(on:current) : [])
                    if !pending.isEmpty && Date() < deadline && space.awaitingWindows(for:pending,on:current) {
                        DispatchQueue.main.async {
                            guard self.helper === process, self.running, self.switchPending else { return }
                            if launching == nil {
                                let config = NSWorkspace.OpenConfiguration()
                                config.activates = false
                                for id in pending {
                                    if NSRunningApplication.runningApplications(withBundleIdentifier:id).isEmpty,
                                       let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier:id) {
                                        NSWorkspace.shared.openApplication(at:url,configuration:config)
                                    }
                                }
                            }
                            let retry = DispatchWorkItem { attempt(pending) }
                            self.switchTask = retry
                            DispatchQueue.main.asyncAfter(deadline:.now()+0.4,execute:retry)
                        }
                        return
                    }
                    let target = try space.restore(on:current)
                    try Engine.rearrange(current,target.desks)
                    self.history = LayoutHistory()
                    self.liveSelection = nil
                    DispatchQueue.main.async {
                        guard self.helper === process, self.running else { return }
                        self.switchPending = false
                        self.switchTask = nil
                        self.selected = nil
                        if target.missing > 0 { self.error = "\(target.missing) saved windows were unavailable. Other windows were restored." }
                        if self.recovery?.id == space.id && target.missing == 0 { self.discardRecovery() }
                        self.refresh()
                    }
                } catch {
                    DispatchQueue.main.async {
                        guard self.helper === process else { return }
                        self.switchPending = false
                        self.switchTask = nil
                        self.error = error.localizedDescription
                        self.refresh()
                    }
                }
            }
        }
        attempt(nil)
    }

    func stash() {
        guard !busy else { return }
        if running { edit(completion:{ self.addScratch($0.focusedWindow) }) { _ in } }
        else { addScratch(demo.focusedWindow) }
    }

    private func addScratch(_ tile: Tile?) {
        guard let tile else { error = "Select a window first."; return }
        if let index = scratch.firstIndex(where: { $0.id == tile.id }) {
            if !scratch[index].hidden { toggleScratch(tile.id) }
            return
        }
        do {
            let item = ScratchItem(tile:tile,element:running ? try ScratchItem.locate(tile) : nil,hidden:false)
            scratch.append(item)
            toggleScratch(tile.id)
        } catch { self.error = error.localizedDescription }
    }

    func toggleScratch(_ id: Int, remove: Bool = false) {
        guard let index = scratch.firstIndex(where:{ $0.id == id }) else { return }
        let item = scratch[index]
        let hide = !item.hidden && !remove
        do {
            try item.setHidden(hide)
            if !running {
                let keep = Set(demo.tiles.map(\.id)).subtracting([id])
                demo.columns = demo.columns.compactMap { $0.retaining(keep) }
                demo.floating.removeAll { $0.id == id }
                if hide { demo.focus = demo.tiles.first?.id ?? demo.floating.first?.id }
                else { demo.floating.append(item.tile); demo.select(id) }
                demoHistory = LayoutHistory()
                syncHistory(demoHistory)
            } else if !hide && !remove {
                revealScratch(item.tile)
            } else { refresh() }
            scratch.remove(at:index)
            if !remove { scratch.append(ScratchItem(tile:item.tile,element:item.element,hidden:hide)) }
        } catch {
            if remove { scratch.remove(at:index) }
            self.error = error.localizedDescription
        }
    }

    // A minimized window can take a few layout passes to reappear. Only
    // place it while its scratchpad entry still requests a visible window.
    private func revealScratch(_ tile: Tile, attempts: Int = 6) {
        guard let process = helper else { return }
        DispatchQueue.main.asyncAfter(deadline:.now()+0.15) {
            guard self.running, self.helper === process,
                  self.scratch.contains(where:{ $0.id == tile.id && !$0.hidden }) else { return }
            self.queue.async {
                guard process.isRunning else { return }
                do {
                    let desks = try Engine.desks()
                    guard let desk = desks.first(where:{ desk in
                        desk.strip.windows.contains { $0.id == tile.id && $0.bundle_id == tile.bundle_id }
                    }), let bounds = desk.bounds else {
                        if attempts > 1 {
                            DispatchQueue.main.async { self.revealScratch(tile,attempts:attempts-1) }
                        }
                        return
                    }
                    let frame = WindowFrame(x:bounds.x+bounds.width/5,y:bounds.y+bounds.height/6,
                                            width:bounds.width*3/5,height:bounds.height*2/3)
                    let ops: [[String:Any]] = [
                        ["set_floating":["window":tile.id,"floating":true] as [String:Any]],
                        ["set_frame":["window":tile.id,"frame":frame.json] as [String:Any]],
                        ["focus":tile.id]
                    ]
                    let json = String(decoding:try JSONSerialization.data(withJSONObject:ops),as:UTF8.self)
                    _ = try Engine.call(["bowtie","apply",json])
                    DispatchQueue.main.async { self.refresh() }
                } catch { DispatchQueue.main.async { self.error = error.localizedDescription } }
            }
        }
    }

    func releaseScratch() {
        for item in scratch where item.hidden { try? item.setHidden(false) }
        scratch.removeAll()
    }

    static var topology: [String] {
        NSScreen.screens.compactMap {
            ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber).map { Engine.displayKey($0.uint32Value) }
        }.sorted()
    }

    func checkWorkstation(force: Bool = false) {
        guard running else { return }
        workstationTask?.cancel()
        let task = DispatchWorkItem { [weak self] in
            guard let self, self.running else { return }
            let topology = Self.topology
            guard force || topology != self.lastTopology else { return }
            self.lastTopology = topology
            if self.recovery == nil, let profile = self.prefs.spaces.first(where:{
                $0.isProfile && !$0.sample && $0.automatic && $0.signature == topology
            }) { self.restoreSpace(profile) }
        }
        workstationTask = task
        DispatchQueue.main.asyncAfter(deadline:.now()+1.5,execute:task)
    }

    func installMonitoring() {
        monitoring = true
        loadRecovery()
        displayObserver = NotificationCenter.default.addObserver(forName:NSApplication.didChangeScreenParametersNotification,
                                                                  object:nil,queue:.main) { [weak self] _ in self?.checkWorkstation() }
    }

    func checkpoint(_ desks: [Desk]) {
        guard monitoring, !switchPending, recovery == nil, Date().timeIntervalSince(lastCheckpoint) >= 5,
              desks.count == NSScreen.screens.count else { return }
        let saved = SavedSpace(name:"Last session",desks:desks,isProfile:desks.count > 1)
        guard saved.valid else { return }
        lastCheckpoint = Date()
        do { try RecoveryStore(directory:Engine.root).write(saved) }
        catch { self.error = "Couldn’t save the recovery checkpoint. Check disk space." }
    }

    func loadRecovery() {
        recovery = RecoveryStore(directory:Engine.root).read()
    }

    func clearCheckpoint() {
        guard monitoring else { return }
        RecoveryStore(directory:Engine.root).clear()
    }

    func discardRecovery() {
        recovery = nil
        clearCheckpoint()
        error = nil
    }
}

struct RecoveryStore {
    let directory: URL
    private var files: [URL] { ["session.json","session.previous.json"].map { directory.appendingPathComponent($0) } }
    func read() -> SavedSpace? {
        for file in files {
            if let data = try? Data(contentsOf:file),
               var saved = try? JSONDecoder().decode(SavedSpace.self,from:data), saved.valid {
                saved.launch = false
                saved.automatic = false
                return saved
            }
        }
        return nil
    }
    func write(_ space: SavedSpace) throws {
        let encoded = try JSONEncoder().encode(space)
        if let old = try? Data(contentsOf:files[0]) {
            if let previous = try? JSONDecoder().decode(SavedSpace.self,from:old), previous.valid {
                if previous.desks == space.desks && previous.name == space.name { return }
                try old.write(to:files[1],options:.atomic)
            }
        }
        try encoded.write(to:files[0],options:.atomic)
    }
    func clear() { for file in files { try? FileManager.default.removeItem(at:file) } }
}
