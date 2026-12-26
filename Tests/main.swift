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
for a in Action.all(0) where !a.command.hasPrefix("layout ") && !a.command.hasPrefix("width ") && a.section != "Bowtie" {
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

// 2.0. Use the same model and typed Rust wire decoder as the app.
func expectFailure(_ message: String, _ run: () throws -> Void) {
    do { try run(); check(false,message) }
    catch { check(true,message) }
}
check(Blueprint.gallery.count >= 4,"Missing gallery")
for design in Blueprint.gallery {
    var test = Strip.demo
    try design.apply(to:&test)
    check(test.tiles == Strip.demo.tiles && test.focus == 2, "Layout builder lost windows")
    check(test.columns.prefix(design.columns.count).map { $0.windows.count } == design.columns.map(\.count),"Builder shape")
    let roundTrip = try JSONDecoder().decode(Blueprint.self,from:JSONEncoder().encode(design))
    check(roundTrip == design,"Layout export")
    try verify(["check",test.operations(from:.demo)])
}
for bad in [Blueprint.Slot(count:0), .init(count:9), .init(percent:9), .init(percent:101), .init(count:Int.max)] {
    let invalid = Blueprint(name:"Custom",columns:[bad])
    check(!invalid.valid,"Invalid slot")
    var test = Strip.demo
    expectFailure("Invalid design applied") { try invalid.apply(to:&test) }
    check(test == .demo,"Partial layout")
}
for source in 1...6 {
    for destination in 1...6 where source != destination {
        var test = Strip.demo
        try test.drop(source,onto:destination)
        check(test.columns.count == 5 && test.focusedColumn?.windows.map(\.id) == [destination,source],"Wrong stack")
        check(test.windows.map(\.id).sorted() == Array(1...6),"Lost a window during drag")
        expectFailure("Same-column drop") { try test.drop(source,onto:destination) }
    }
}
var from = Strip.demo
from.native_id = 432
from.number = 1
var target = from
try target.drop(5,onto:2)
target.preview("tabbeddisplay")
target.columns[0].width_ratio = 0.42
target.preview("swap west")
let original = Desk(key:"a",strip:from)
let named = SavedSpace(name:"Reading",desks:[Desk(key:"a",strip:target)])
let plan = try named.restore(on:[original])
check(plan.missing == 0 && plan.desks[0].strip == target,"Saved workspace restore")
func singleBatch(from old: [Desk], to new: [Desk]) throws -> String {
    let batches = try Arrangement.batches(from:old,to:new)
    check(batches.count == 1,"Expected one layout request")
    return batches[0]
}
let wire = try singleBatch(from:[original],to:plan.desks)
check(wire.contains("place") && wire.contains("stack") && wire.contains("reveal_tab") && wire.contains("set_width"),"Incomplete workspace operations")
try verify(["check",wire])
try verify(["check",singleBatch(from:plan.desks,to:[original])])
try verify(["verify","overview"])
var zen = target
try zen.enterFocusMode()
check(zen.focusedColumn?.width_ratio == 1 && zen.focusedColumn?.kind == "tabs","Focus mode")
let refA = Tile(id:10,app_name:"Editor",bundle_id:"org.test.editor",title:"A")
let refB = Tile(id:11,app_name:"Editor",bundle_id:"org.test.editor",title:"B")
var changedA = refA, changedB = refB
changedA.id = 13
changedA.title = "A changed"
changedB.id = 12
let editors = SavedSpace(name:"Drafts",desks:[Desk(key:"a",strip:Strip(columns:[Column(kind:"stack",windows:[refA,refB])],focus:11))])
var docs = Desk(key:"a",strip:Strip(columns:[Column(windows:[changedB]),Column(windows:[changedA]),Column(windows:[Strip.samples[0]])]))
let launching = editors.missingApps(on:[original])
check(!editors.awaitingWindows(for:launching,on:[docs]),"All launched windows ready")
let restored = try editors.restore(on:[docs])
check(restored.desks[0].strip.windows.map(\.id) == [13,12,1],"Changed window IDs stole exact matches")
check(restored.desks[0].strip.focus == 12,"Changed window focus")
docs.strip.columns.remove(at:1)
check(editors.awaitingWindows(for:launching,on:[docs]),"Wait for the second document after launch")
check(!editors.awaitingWindows(for:editors.missingApps(on:[docs]),on:[docs]),"Existing partial sessions restore immediately")
let partial = try editors.restore(on:[docs])
check(partial.missing == 1 && partial.desks[0].strip.tiles.map(\.id) == [12,1],"Partial workspace")
expectFailure("Unmatched windows") { _ = try editors.restore(on:[original]) }
check(editors.missingApps(on:[original]) == ["org.test.editor"],"Deduplicate launches")
var left = from, right = from
left.columns = Array(from.columns.prefix(3))
right.native_id = 456
right.columns = Array(from.columns.suffix(3))
right.focus = nil
let first = Desk(key:"a",strip:left), second = Desk(key:"b",strip:right)
var profile = SavedSpace(name:"Studio",desks:[first,second],launch:true,automatic:true,isProfile:true)
expectFailure("Missing display") { _ = try profile.restore(on:[first]) }
let swapped = [Desk(key:"b",strip:left),Desk(key:"a",strip:right)]
let rearranged = try profile.restore(on:swapped)
check(rearranged.desks.map { $0.strip.tiles } == [right.tiles,left.tiles],"Display identity")
let profileOps = try singleBatch(from:swapped,to:rearranged.desks)
check(profileOps.contains("456") && profileOps.contains("432"),"Missing display destinations")
try verify(["check",profileOps])
expectFailure("Stale desktop") { _ = try Arrangement.batches(from:[original],to:[second]) }

var advanced = Settings()
advanced.customWidth = 47
advanced.border = true
advanced.borderWidth = 4.5
advanced.borderColor = "#EF466C"
advanced.rules = [Rule(id:"com.apple.Safari",name:"Safari",treatment:6,title:"(Road) [1] + \\ \"",percent:42,background:true),
                  Rule(id:"com.apple.Notes",name:"Notes")]
advanced.spaces = [profile]
advanced.layouts = Blueprint.gallery
advanced.custom[profile.shortcut] = Chord(12)
advanced.resume = true
var matching = from
matching.columns[1].windows[0].title = "Plan (road) [1] + \\ \" test"
let initialRules = matching
matching.applyRules(advanced.rules)
check(matching.floating.map(\.id) == [3] && matching.columns[1].width_ratio == 0.42,"Apply rules now")
let applied = try singleBatch(from:[Desk(key:"a",strip:initialRules)],to:[Desk(key:"a",strip:matching)])
try verify(["check",applied])
let retile = try Arrangement.batches(from:[Desk(key:"a",strip:matching)],to:[Desk(key:"a",strip:initialRules)])
check(retile.count == 2 && retile[0].contains("set_floating") && !retile[0].contains("place") && retile[1].contains("place"),"Finish retiling before placement")
for batch in retile { try verify(["check",batch]) }
var noTitleMatch = from
noTitleMatch.applyRules(advanced.rules)
check(noTitleMatch.columns[1].width_ratio == from.columns[1].width_ratio,"Rule matched the wrong title")
for modifier in ["ctrl","alt","cmd","ctrl + alt"] {
    advanced.scrollKey = modifier
    advanced.fingers = 3
    advanced.overviewFingers = 4
    let config = advanced.config(reduceMotion:true)
    check(config.contains("overview_fingers = 4") && config.contains("animation_speed = 0.0") && config.contains("width = 0.47"),"Advanced config")
    try verify(["validate",config])
}
let encoded = try JSONEncoder().encode(advanced)
let decodedSettings = try Settings.decode(encoded)
check(decodedSettings.spaces == [profile] && decodedSettings.layouts == advanced.layouts,"Backup round trip")
check(decodedSettings.actions.first { $0.id == profile.shortcut }?.chord == Chord(12),"Workspace shortcuts")
let imported = try Settings.imported(encoded,replacing:Settings())
check(!imported.resume && !imported.spaces[0].automatic && !imported.spaces[0].launch,"Imported settings caused automatic side effects")
let legacy = try Settings.decode(Data(#"{"style":1,"width":3,"rules":[{"id":"app.one","name":"One","treatment":1}]}"#.utf8))
check(legacy.style == 1 && legacy.width == 3 && legacy.spaces.isEmpty && legacy.rules.first?.ratio == widths[1],"1.x migration")
for invalid in ["{}","[]","bad"] {
    expectFailure("Malformed settings") { _ = try Settings.decode(Data(invalid.utf8)) }
}
for key in ["style","width","appearance","customWidth","pageDistance","borderWidth","fingers","gap"] {
    var object = try JSONSerialization.jsonObject(with:encoded) as! [String:Any]
    object[key] = -1
    expectFailure("Invalid preference \(key)") { _ = try Settings.decode(JSONSerialization.data(withJSONObject:object)) }
}
for verb in ["palette","overview","zen","rules","builder","save","stash","scratchpad","stop"] {
    check(Action.parse(URL(string:"bowtie://"+verb)!) == verb,"Missing URL for "+verb)
}
check(Action.parse(URL(string:"bowtie://workspace?index=1")!) == "workspace 1","Workspace route")
for ref in ["0","-3","1000","1%20stop","99999999999999999999999"] {
    check(Action.parse(URL(string:"bowtie://workspace?index="+ref)!) == nil,"Unsafe workspace URL")
}
for list in [[], [Blueprint.gallery[0],Blueprint.gallery[0]], [Blueprint(name:"Unsafe",columns:[.init(percent:0)])]] {
    expectFailure("Invalid gallery accepted") { _ = try Blueprint.readGallery(JSONEncoder().encode(list)) }
}
var background = target
background.select(6)
let oldTabs = background
background.columns[0].selected = 0
background.columns[0].windows[0].frame = WindowFrame(x:0,y:0,width:620,height:380)
let tabOps = try singleBatch(from:[Desk(key:"a",strip:oldTabs)],to:[Desk(key:"a",strip:background)])
check(tabOps.contains("reveal_tab") && !tabOps.contains("unstack"),"Changed frame rebuilt the tab group")
try verify(["check",tabOps])
print("Passed \(checks) checks")
