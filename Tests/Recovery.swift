import AppKit

@main
enum RecoveryTest {
    static func wait(_ why: String, for ready: ()->Bool) {
        let deadline = Date().addingTimeInterval(12)
        while !ready() && Date() < deadline {
            RunLoop.main.run(until:Date().addingTimeInterval(0.05))
        }
        precondition(ready(),why)
    }

    static func main() throws {
        _ = NSApplication.shared
        let root = Engine.root
        let store = RecoveryStore(directory:root)
        let model = Model()
        model.prefs = Settings()
        model.trusted = true
        model.monitoring = true
        // Keep all global hotkeys unregistered during this fixture.
        model.recording = "test"
        defer { model.quit() }
        var strip = Strip.demo
        strip.native_id = 20
        strip.number = 1
        let displays = NSScreen.screens.enumerated().map { index,screen in
            let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as! NSNumber).uint32Value
            return ScreenSet.Display(id:id,active:index == 0,workspaces:[index == 0 ? strip : Strip(columns:[])])
        }
        let snapshot = ScreenSet(displays:displays,focused:2)
        try JSONEncoder().encode(snapshot).write(to:root.appendingPathComponent("snapshot.json"))
        model.start()
        wait("helper startup") { model.running && !model.busy }
        precondition(model.live.focus == 2)
        model.refresh()
        wait("checkpoint") { store.read()?.windows.count == 6 }
        model.saveSpace("Test profile",profile:true)
        wait("profile") { model.prefs.spaces.count == 1 }
        precondition(model.prefs.spaces[0].signature == Model.topology)
        model.prefs.spaces[0].automatic = true
        model.checkWorkstation(force:true)
        let log = root.appendingPathComponent("operations.jsonl")
        wait("automatic profile") { FileManager.default.fileExists(atPath:log.path) && !model.switchPending }
        model.run("overview")
        wait("overview dispatch") { FileManager.default.fileExists(atPath:root.appendingPathComponent("overview").path) }
        model.prefs.spaces[0].automatic = false
        try FileManager.default.removeItem(at:log)
        let original = model.helper!
        kill(original.processIdentifier,SIGKILL)
        wait("restart and reapply checkpoint") {
            model.running && model.helper !== original && model.crashes == 1 && model.recovery == nil &&
                FileManager.default.fileExists(atPath:log.path)
        }
        let operations = try String(contentsOf:log,encoding:.utf8)
        precondition(operations.contains("focus") && operations.contains("2"))
        model.run("stop")
        wait("emergency stop") { model.helper == nil && !model.busy && !model.running }
        precondition(!model.prefs.resume && store.read() == nil)
        model.toggle()
        model.run("stop")
        wait("stop during launch") { model.helper == nil && !model.busy }
        precondition(!model.running && !model.prefs.resume)
        print("Isolated startup, checkpoint, auto profile, overview, forced helper crash, recovery and stop checks passed")
    }
}
