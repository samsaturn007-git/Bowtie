import AppKit
import Carbon

@main
enum TransportTests {
    static func main() throws {
        if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--layout",
           let layout = Layout(rawValue: CommandLine.arguments[2]) {
            let data = FileHandle.standardInput.readDataToEndOfFile()
            var strip = try JSONDecoder().decode(Strip.self, from:data)
            precondition(strip.tiles.count == 6 && strip.tiles.allSatisfy { $0.bundle_id == "app.bowtie.testwindows" })
            strip.focus = strip.tiles.last?.id
            let initial = strip
            strip.arrange(layout)
            print(try strip.operations(from:initial, preset:layout))
            return
        }
        // Exercise our Carbon callback inside this test process. No keystrokes
        // are posted to the system and no commands go to the user’s windows.
        _ = NSApplication.shared
        let model = Model()
        model.prefs = Settings()
        model.resetDemo()
        model.run("layout 4")
        let quad = model.demo
        model.saveSpace("Four",profile:false)
        model.run("layout strip")
        model.run("workspace 1")
        precondition(model.demo == quad)
        model.run("zen")
        precondition(model.demo.focusedColumn?.width_ratio == 1 && model.demo.focusedColumn?.kind == "tabs")
        model.run("zen")
        precondition(model.demo == quad)
        model.run("stash")
        precondition(model.scratch.first?.hidden == true && model.demo.windows.count == 5)
        model.run("scratchpad")
        precondition(model.demo.isFloating && model.demo.windows.count == 6)
        model.toggleScratch(2,remove:true)
        precondition(model.scratch.isEmpty)
        model.run(model.prefs.spaces[0].shortcut)
        precondition(model.demo == quad)
        model.prefs.rules = [Rule(id:"com.apple.Safari",name:"Safari")]
        model.run("rules")
        precondition(model.demo.isFloating)
        model.run("undo")
        precondition(model.demo == quad)
        model.run("palette")
        precondition(model.overlay == .palette)
        model.run("overview")
        precondition(model.overlay == .overview)
        model.busy = true
        model.run("stop")
        precondition(!model.busy && model.requestedStop && !model.prefs.resume)
        model.live = .demo
        model.live.columns[0].windows[0].title = "Confidential"
        precondition(!model.diagnosticReport.contains("Confidential"))
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:temp,withIntermediateDirectories:false)
        defer { try? FileManager.default.removeItem(at:temp) }
        let store = RecoveryStore(directory:temp)
        var saved = model.prefs.spaces[0]
        try store.write(saved)
        saved.name = "Newer"
        saved.launch = true
        try store.write(saved)
        precondition(store.read()?.name == "Newer" && store.read()?.launch == false)
        try Data("partial".utf8).write(to:temp.appendingPathComponent("session.json"))
        precondition(store.read()?.name == "Four")
        store.clear()
        precondition(store.read() == nil)
        print("Workspace, focus, scratchpad, rules, overlays, stop, diagnostics and recovery checks passed")
        let keys = HotKeys.shared
        let actions = Action.all(0)
        var received: [String] = []
        keys.perform = { received.append($0) }
        keys.commands = actions.map(\.command)
        for i in actions.indices {
            var event: EventRef?
            var hotKey = EventHotKeyID(signature:0x424F5754,id:UInt32(i))
            precondition(CreateEvent(nil,OSType(kEventClassKeyboard),UInt32(kEventHotKeyPressed),0,0,&event) == noErr)
            guard let event else { fatalError("Missing test event") }
            precondition(SetEventParameter(event,EventParamName(kEventParamDirectObject),EventParamType(typeEventHotKeyID),
                                           MemoryLayout<EventHotKeyID>.size,&hotKey) == noErr)
            precondition(SendEventToEventTarget(event,GetApplicationEventTarget()) == noErr)
            ReleaseEvent(event)
        }
        precondition(received == actions.map(\.command))
        print("Passed \(received.count) local Carbon dispatch checks")
        keys.clear()
        if CommandLine.arguments.contains("--check-registration") {
            defer { keys.clear() }
            let rejected = keys.bind(actions)
            let count = actions.compactMap(\.chord).count
            print("Registered \(keys.refs.count) of \(count) default shortcuts")
            for action in actions where rejected.contains(action.id) {
                print("Conflict:", action.name, action.chord?.text ?? "")
            }
            if !rejected.isEmpty { throw Failure("Default shortcut conflicts detected") }
            return
        }
        guard CommandLine.arguments.count == 2 else { return }
        let executable = URL(fileURLWithPath:CommandLine.arguments[1])
        let client = try WindowClient(executable:executable)
        defer { client.close() }
        func snapshot() throws {
            let data = try client.request(["bowtie","snapshot"])
            _ = try JSONDecoder().decode(ScreenSet.self,from:data)
        }
        try snapshot()
        var timings = [Double]()
        for _ in 0..<15 {
            let start = ProcessInfo.processInfo.systemUptime
            try snapshot()
            timings.append((ProcessInfo.processInfo.systemUptime-start)*1000)
        }
        print("15 warm snapshot round trips, median ms",timings.sorted()[7],"max ms",timings.max()!)
        do {
            _ = try client.request(["bowtie","invalid"])
            fatalError("Invalid command accepted")
        } catch is Failure {}
        try snapshot()
        print("Stream recovered after invalid command")
    }
}
