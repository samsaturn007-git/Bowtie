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
