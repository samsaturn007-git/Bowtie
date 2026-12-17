import Foundation

var checks = 0
func check(_ result: Bool, _ message:String) {
    precondition(result,message)
    checks += 1
}
let engine = CommandLine.arguments.contains("--engine")
func verify(_ args: [String]) throws {
    guard engine else { return }
    let p = Process()
    p.executableURL = URL(fileURLWithPath:"dist/Bowtie.app/Contents/Helpers/BowtieWindows")
    p.arguments = ["send-cmd","bowtie"] + args
    try p.run()
    p.waitUntilExit()
    check(p.terminationStatus == 0, "Rejected by engine: \(args)")
}
for n in 1...6 {
    for position in 1...n {
        var row = Strip.demo
        row.columns = Array(row.columns.prefix(n))
        row.select(position)
        for layout in Layout.allCases {
            check(row.allows(layout) == (layout == .strip || n >= layout.shape.reduce(0, +)),
                  "Incorrect preset availability")
            var next = row
            next.arrange(layout)
            check(next.tiles == row.tiles, "Window lost or moved out of order")
            check(next.focus == position,"Focus lost")
            check(next.columns.allSatisfy { !$0.windows.isEmpty && $0.width_ratio > 0 && $0.width_ratio <= 1 }, "Invalid bounds")
            if layout != .strip && n >= layout.shape.reduce(0,+) {
                let start = next.presetStart(layout)
                check(start != nil, "Missing preset preview for \(layout.name)")
                if let start, let focused = next.index {
                    check((start..<(start + layout.shape.count)).contains(focused), "Focused column outside visible group")
                }
            }
            if n == 6 && position == 3 {
                let ops = try next.operations(from:row, preset:layout)
                let decoded = try JSONSerialization.jsonObject(with: Data(ops.utf8)) as! [[String: Any]]
                let expected = next.columns[next.presetStart(layout)!].windows[0].id
                check(decoded.dropLast().last?["align_left"] as? Int == expected &&
                      decoded.last?["focus"] as? Int == position, "Preset must anchor independently of focus")
                try verify(["check",ops])
                try verify(["check",row.operations(from:next)])
                if layout != .strip {
                    check(next.columns.filter { $0.windows.count == 2 }.count == layout.shape.filter { $0 == 2 }.count,"Wrong height")
                }
            }
        }
    }
}
var row = Strip.demo
row.preview("stack")
check(row.columns.count == 5 && row.columns[0].windows.count == 2,"Stack")
row.preview("tabbeddisplay")
check(row.columns[0].kind == "tabs","Tabs")
row.preview("focus north")
check(row.focus == 1,"Tab focus")
row.preview("unstack")
check(row.columns.count == 6,"Unstack")
row.preview("manage")
check(row.floating.count == 1,"Float")
row.preview("manage")
check(row.tiles.count == 6,"Retile")
for style in 0...3 {
    let keys = Action.all(style).compactMap(\.chord)
    check(keys.count == Set(keys).count,"Duplicate default shortcut")
}
check(Action.all(0).filter { $0.section == "Alternate shortcuts" }.allSatisfy { $0.chord == nil },
      "Default bindings must leave word navigation and tab switching alone")
check(Action.parse(URL(string: "bowtie://redo")!) == "redo", "Missing redo route")
for a in Action.all(0) where !a.command.hasPrefix("layout ") && !a.command.hasPrefix("width ") && !["show","menu","undo","redo"].contains(a.command) {
    try verify(["verify","window"]+a.command.split(separator:" ").map(String.init))
}
for fingers in [0,3,4] {
    var settings = Settings()
    settings.rules = [Rule(id:"com.apple.Safari",name:"Safari"),Rule(id:"com.apple.mail",name:"Mail",treatment:0)]
    settings.fingers = fingers
    settings.disabled.insert("focus east")
    let copy = try JSONDecoder().decode(Settings.self,from:JSONEncoder().encode(settings))
    check(copy.actions.first { $0.id == "focus east" }?.chord == nil, "Cleared binding lost")
    let cfg = settings.config(reduceMotion:fingers == 3)
    check(cfg.contains("fingers_count") == (fingers > 0),"Finger setting")
    try verify(["validate",cfg])
}
let urls = ["focus?direction=east":"focus east","layout?name=2+1":"layout 2+1","jump?column=4":"focus 4","width?ratio=0.75":"width 0.75"]
for (url,expected) in urls { check(Action.parse(URL(string:"bowtie://"+url)!) == expected,"Bad URL: "+url) }
for bad in ["width?ratio=nan","quit","jump?column=0","layout?name=7","stack;quit"] {
    check(Action.parse(URL(string:"bowtie://"+bad)!) == nil,"Unsafe URL")
}
var saved = Strip.demo
saved.preview("stack")
saved.preview("tabbeddisplay")
saved.select(6)
var changed = saved
changed.arrange(.two)
check(saved.columns[0] == changed.columns[0], "Preset disturbed an unrelated tab group")
let delta = try JSONSerialization.jsonObject(with:Data(changed.operations(from:saved).utf8)) as! [[String:Any]]
check(delta.count == 3 && delta.allSatisfy { $0["stack"] == nil && $0["unstack"] == nil }, "Redundant grid operations")
let noChanges = try JSONSerialization.jsonObject(with:Data(saved.operations(from:saved).utf8)) as! [[String:Any]]
check(noChanges.count == 1 && noChanges[0]["focus"] as? Int == 6, "No-op layout changed sizes")


var strip = Strip.demo
check(strip.focusedWindow?.id == 2, "Initial window")
check(strip.allows("stack") && !strip.allows("unstack"), "Stack affordances")
strip.preview("stack")
check(strip.allows("unstack") && strip.allows("tabbeddisplay"), "Grouped affordances")
strip.preview("manage")
check(strip.isFloating && strip.windows.count == 6, "Switcher includes floating windows")
check(!strip.allows(Layout.two), "Layout would act on unrelated windows while floating")
check(!strip.allows("balance") && strip.allows("manage"), "Floating actions")
strip.preview("manage")
check(!strip.isFloating && !strip.allows("focus east"), "Restored focus at last column")
strip.columns[0].width_ratio = 0.25
let uneven = strip
strip.preview("balance")
check(strip.columns.allSatisfy { $0.width_ratio == 0.5 }, "Match focused width")
try verify(["check", strip.operations(from: uneven)])
try verify(["check", uneven.operations(from: strip)])

var history = LayoutHistory()
history.record((.demo, .three))
var quad = Strip.demo
quad.arrange(.four)
do {
    try history.restore(redo: false, current: (quad, .four)) { _ in throw Failure("Rejected") }
    check(false, "Rejection did not propagate")
} catch {
    check(history.past.count == 1 && history.future.isEmpty, "Failed restore consumed history")
}
history.restore(redo: false, current: (quad, .four)) { target in
    check(target.layout == .three && target.strip == .demo, "Undo lost original selection")
}
history.restore(redo: true, current: (.demo, .three)) { target in
    check(target.layout == .four && target.strip == quad, "Redo lost grouping")
}
history.restore(redo: false, current: (quad, .four)) { _ in }
history.record((.demo, .three))
check(history.future.isEmpty, "New changes must discard redo")
for _ in 0..<30 { history.record((quad, .four)) }
check(history.past.count == 20, "Bounded history")
history.reconcile(with: quad)
check(history.past.count == 20, "Regrouping lost history")
history.reconcile(with: Strip(columns: []))
check(history.past.isEmpty && history.future.isEmpty, "Stale undo after windows changed")

let sampleJSON = """
{"focused":2,"displays":[{"active":true,"workspaces":[{"active":true,"columns":[],
"floating":[{"id":2,"app_name":"Bowtie","bundle_id":"app.bowtie.mac"},
{"id":3,"app_name":"Notes","bundle_id":"com.apple.Notes","title":"Draft"}]}]}]}
"""
let screen = try JSONDecoder().decode(ScreenSet.self, from: Data(sampleJSON.utf8)).current
check(screen?.windows.map(\.id) == [3] && screen?.focus == nil, "Do not include Bowtie in its own switcher")
check(screen?.windows.first?.label == "Notes — Draft", "Missing title in switcher")
var repeated = Strip.demo
repeated.floating = [Tile(id: 7, app_name: "Safari", bundle_id: "com.apple.Safari")]
check(repeated.switcherLabel(for: repeated.floating[0]) == "Safari (2 of 2) (floating)", "Ambiguous duplicate window")

var preferences = Settings()
check(!preferences.isModified("undo"), "Default is unmodified")
preferences.disabled.insert("undo")
check(preferences.isModified("undo"), "Disabled assignment counts as modified")
preferences.custom["resize"] = Chord(1)
check(preferences.isModified("resize"), "Custom binding counts as modified")
print("Passed \(checks) checks")
