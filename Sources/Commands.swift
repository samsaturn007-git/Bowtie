import AppKit
import Carbon

struct Chord: Codable, Hashable {
    var code: UInt32
    var flags: UInt32
    init(_ code: Int, _ flags: Int = controlKey | optionKey) {
        self.code = UInt32(code)
        self.flags = UInt32(flags)
    }
    init?(event: NSEvent) {
        let f = event.modifierFlags
        guard !f.intersection([.command,.option,.control]).isEmpty else { return nil }
        self.init(Int(event.keyCode), (f.contains(.command) ? cmdKey : 0) | (f.contains(.option) ? optionKey : 0) |
                  (f.contains(.shift) ? shiftKey : 0) | (f.contains(.control) ? controlKey : 0))
    }
    static let special: [UInt32:String] = [123:"←",124:"→",125:"↓",126:"↑",36:"↩",48:"Tab",49:"Space",51:"⌫",53:"Esc",
        122:"F1",120:"F2",99:"F3",118:"F4",96:"F5",97:"F6",98:"F7",100:"F8",101:"F9",109:"F10",103:"F11",111:"F12"]
    static func keyName(_ code: UInt32) -> String {
        if let label = special[code] { return label }
        let source = TISCopyCurrentKeyboardLayoutInputSource().takeRetainedValue()
        if let raw = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) {
            let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue()
            let layout = UnsafeRawPointer(CFDataGetBytePtr(data)!).assumingMemoryBound(to: UCKeyboardLayout.self)
            var dead: UInt32 = 0, length = 0
            var chars = [UniChar](repeating:0,count:8)
            if UCKeyTranslate(layout, UInt16(code), UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                              UInt32(kUCKeyTranslateNoDeadKeysBit), &dead, 8, &length, &chars) == noErr, length > 0 {
                return String(utf16CodeUnits: chars, count: length).uppercased()
            }
        }
        return "Key \(code)"
    }
    var text: String {
        var s = ""
        for (mask,symbol) in [(controlKey,"⌃"),(optionKey,"⌥"),(shiftKey,"⇧"),(cmdKey,"⌘")] where flags & UInt32(mask) != 0 { s += symbol }
        return s + Self.keyName(code)
    }
}
struct Action: Identifiable {
    let id: String
    let name: String
    let section: String
    let chord: Chord?
    var command: String { id.components(separatedBy:"/")[0] }
    static func all(_ style: Int) -> [Action] {
        var results = [Action]()
        let base = [controlKey|optionKey,controlKey|optionKey,optionKey,cmdKey|optionKey][style]
        var section = "Focus"
        func add(_ id: String, _ name: String, _ key: Int? = nil, _ modifiers: Int? = nil) {
            results.append(Action(id:id,name:name,section:section,chord:key.map { Chord($0,modifiers ?? base) }))
        }
        let dirs = ["west","east","north","south"]
        let names = ["left","right","up","down"]
        let arrows = style == 1 ? [4,37,40,38] : [123,124,126,125]
        for i in dirs.indices { add("focus "+dirs[i],"Focus "+names[i],arrows[i]) }
        add("focus first","First column",33)
        add("focus last","Last column",30)
        section = "Move & resize"
        for i in dirs.indices { add("swap "+dirs[i],"Swap "+names[i],arrows[i],base|shiftKey) }
        add("resize","Cycle width",15)
        add("fullwidth","Toggle full width",3)
        add("balance","Match all widths",11)
        add("center","Center column",8)
        add("nextdisplay","Move to next display",45)
        add("nextdisplaysend","Send without following")
        add("step grow","Widen by 5%")
        add("step shrink","Narrow by 5%")
        section = "Stacks & floating"
        add("stack","Stack to the left",1)
        add("unstack","Separate window",1,base|shiftKey)
        add("tabbeddisplay","Toggle tabs",17)
        add("equalize","Equalize heights",29)
        add("manage","Toggle floating",49)
        add("raise floating","Raise floating windows",39)
        add("vertical resize","Cycle stack height")
        add("consume","Stack from the right")
        section = "Layouts"
        for (layout,key) in zip(Layout.allCases,[19,20,123,124,21,23,22,42]) {
            add("layout "+layout.rawValue,layout.name,key,cmdKey|controlKey)
        }
        section = "Jump to column"
        for (i,key) in [18,19,20,21,23,22,26,28,25].enumerated() { add("focus \(i+1)","Column \(i+1)",key) }
        section = "Alternate shortcuts"
        // Leave word navigation and tab switching with the foreground app.
        // Preserve the IDs so users can still record an alternate binding.
        add("focus west/alt","Previous column")
        add("focus east/alt","Next column")
        add("focus south/tab","Next in stack")
        add("focus north/tab","Previous in stack")
        section = "Width presets"
        for i in widths.indices { add("width \(widths[i])",widthNames[i]+" width") }
        section = "Bowtie"
        add("palette","Command palette",40,controlKey|optionKey|cmdKey)
        add("overview","Interactive overview",31,controlKey|optionKey)
        add("builder","Layout builder")
        add("save","Save current arrangement")
        add("rules","Apply Rules Now")
        add("zen","Toggle focus mode",6,controlKey|optionKey)
        add("stash","Add focused window to scratchpad",35,controlKey|optionKey|shiftKey)
        add("scratchpad","Toggle last scratchpad window",35,controlKey|optionKey)
        add("stop","Emergency stop",53,controlKey|optionKey|shiftKey)
        add("undo","Undo layout")
        add("redo","Redo layout")
        add("show","Show workspace")
        add("menu","Show or hide menu bar controls")
        return results
    }
    static func parse(_ tokens: [String]) -> String? {
        if tokens.count == 2, tokens[0] == "workspace", let index = Int(tokens[1]), (1...999).contains(index) {
            return "workspace \(index)"
        }
        if tokens.count == 2, tokens[0] == "jump" { return parse(["focus",tokens[1]]) }
        if tokens.count == 2, tokens[0] == "width", let r = Double(tokens[1]), (0.1...1).contains(r) { return "width \(r)" }
        let value = tokens.joined(separator:" ")
        return all(0).contains { $0.command == value } ? value : nil
    }
    static func parse(_ url: URL) -> String? {
        guard url.scheme == "bowtie", let verb = url.host else { return nil }
        let query = URLComponents(url:url,resolvingAgainstBaseURL:false)?.queryItems ?? []
        let key = ["focus":"direction","swap":"direction","width":"ratio","layout":"name","jump":"column","workspace":"index"]
        return parse([verb] + [query.first { $0.name == key[verb] }?.value].compactMap { $0 })
    }
}

final class HotKeys {
    static let shared = HotKeys()
    var commands = [String]()
    var refs = [EventHotKeyRef]()
    var perform: ((String)->Void)?
    private init() {
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var id = EventHotKeyID()
            guard GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                    nil, MemoryLayout<EventHotKeyID>.size,nil,&id) == noErr, id.signature == 0x424F5754 else { return OSStatus(eventNotHandledErr) }
            let h = HotKeys.shared
            if h.commands.indices.contains(Int(id.id)) { h.perform?(h.commands[Int(id.id)]) }
            return noErr
        },1,&type,nil,nil)
    }
    func clear() {
        for ref in refs { UnregisterEventHotKey(ref) }
        refs.removeAll()
        commands.removeAll()
    }
    private func register(_ chord: Chord) -> EventHotKeyRef? {
        var ref: EventHotKeyRef?
        let id = EventHotKeyID(signature:0x424F5754,id:UInt32(commands.count))
        guard RegisterEventHotKey(chord.code,chord.flags,id,GetApplicationEventTarget(),0,&ref) == noErr else { return nil }
        return ref
    }
    func available(_ chord: Chord) -> Bool {
        guard let ref = register(chord) else { return false }
        UnregisterEventHotKey(ref)
        return true
    }
    func bind(_ actions:[Action]) -> Set<String> {
        clear()
        var failures = Set<String>()
        for a in actions {
            guard let chord = a.chord else { continue }
            if let ref = register(chord) { refs.append(ref); commands.append(a.command) }
            else { failures.insert(a.id) }
        }
        return failures
    }
}
