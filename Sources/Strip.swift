import Foundation

enum Layout: String, CaseIterable, Identifiable {
    case two="2", three="3", left="2+1", right="1+2", four="4", five="5", six="6", strip="strip"
    var id: String { rawValue }
    var shape: [Int] {
        switch self {
        case .two: [1,1]
        case .three: [1,1,1]
        case .left: [2,1]
        case .right: [1,2]
        case .four: [2,2]
        case .five: [2,1,2]
        case .six: [2,2,2]
        case .strip: [1,1,1,1]
        }
    }
    var minimumWindows: Int { self == .strip ? 1 : shape.reduce(0, +) }
    var summary: String {
        switch self {
        case .two: "Two columns side by side"
        case .three: "Three equal columns"
        case .left: "Two windows on the left, one on the right"
        case .right: "One window on the left, two on the right"
        case .four: "Two rows of two windows"
        case .five: "One tall window between two stacks"
        case .six: "Two rows of three windows"
        case .strip: "Separate all windows into columns at your default width"
        }
    }
    var name: String {
        switch self {
        case .two: "Duo"
        case .three: "Trio"
        case .left: "Left stack"
        case .right: "Right stack"
        case .four: "Quad"
        case .five: "Five"
        case .six: "Six"
        case .strip: "Strip"
        }
    }
}
let widths = [0.25, 1.0/3, 0.5, 2.0/3, 0.75, 1.0]
let widthNames = ["¼","⅓","½","⅔","¾","Full"]

let widthDescriptions = ["Quarter width", "One third width", "Half width", "Two thirds width", "Three quarters width", "Full width"]

struct Tile: Codable, Identifiable, Equatable {
    var id: Int
    var app_name: String
    var bundle_id: String
    var title: String? = nil
    var frame: WindowFrame? = nil
    var label: String {
        guard let title, !title.isEmpty, title != app_name else { return app_name }
        return app_name + " — " + title
    }
}
struct Column: Codable, Equatable {
    var kind = "single"
    var width_ratio = 0.5
    var selected = 0
    var windows: [Tile]
    var top: Tile { windows[windows.indices.contains(selected) ? selected : 0] }
}
struct ScreenSet: Codable {
    struct Display: Codable {
        var id: UInt32? = nil
        var frame: WindowFrame? = nil
        var active: Bool
        var workspaces: [Strip]
    }
    var displays: [Display]
    var focused: Int?
    var current: Strip? {
        guard let s = displays.first(where: \.active)?.workspaces.first(where: \.active) else { return nil }
        return s.cleaned(focus: focused)
    }
}
extension Strip {
    func cleaned(focus: Int?) -> Strip {
        var s = self
        s.focus = focus
        s.columns.removeAll { $0.windows.isEmpty || $0.kind == "fullscreen" }
        s.floating.removeAll { $0.bundle_id == "app.bowtie.mac" }
        if s.focusedWindow == nil { s.focus = nil }
        return s
    }
}
struct Strip: Codable, Equatable {
    var native_id: UInt64? = nil
    var number: UInt32? = nil
    var active = true
    var columns: [Column]
    var focus: Int?
    var floating: [Tile] = []
    var tiles: [Tile] { columns.flatMap(\.windows) }
    var index: Int? { columns.firstIndex { c in c.windows.contains { $0.id == focus } } }
    static let samples = [
        Tile(id: 1, app_name: "Finder", bundle_id: "com.apple.finder"),
        Tile(id: 2, app_name: "Safari", bundle_id: "com.apple.Safari"),
        Tile(id: 3, app_name: "Notes", bundle_id: "com.apple.Notes"),
        Tile(id: 4, app_name: "Music", bundle_id: "com.apple.Music"),
        Tile(id: 5, app_name: "Calendar", bundle_id: "com.apple.iCal"),
        Tile(id: 6, app_name: "Mail", bundle_id: "com.apple.mail")
    ]
    static var demo: Strip {
        Strip(columns: samples.map { Column(width_ratio: 1/3, windows: [$0]) }, focus: 2)
    }
    mutating func select(_ id: Int) {
        focus = id
        if let i = index, let j = columns[i].windows.firstIndex(where: { $0.id == id }) { columns[i].selected = j }
    }
    // Pin the preview to the complete preset while focus is inside it. The
    // strip can also contain unrelated columns on either side of this group.
    func presetStart(_ layout: Layout?) -> Int? {
        guard let layout, let focus = index else { return nil }
        if layout == .strip {
            // Start with the focused column, filling unused room at the
            // right edge with whole neighbours when possible.
            var start = focus
            var span = columns[focus...].reduce(0.0) { $0 + $1.width_ratio }
            while start > 0 && span + columns[start - 1].width_ratio <= 1.002 {
                start -= 1
                span += columns[start].width_ratio
            }
            return start
        }
        let shape = layout.shape
        guard columns.count >= shape.count else { return nil }
        let first = max(0, focus - shape.count + 1)
        let last = min(focus, columns.count - shape.count)
        let candidates = (first...last).filter { start in
            shape.indices.allSatisfy { offset in
                let column = columns[start + offset]
                return column.windows.count == shape[offset] && column.kind != "tabs"
                    && abs(column.width_ratio - 1 / Double(shape.count)) < 0.015
            }
        }
        let ideal = focus - (shape.count - 1) / 2
        return candidates.min { abs($0 - ideal) < abs($1 - ideal) }
    }

    // Repack the contiguous group around focus. Extra windows remain accessible on the strip.
    mutating func arrange(_ layout: Layout, defaultWidth: Double = 0.5) {
        let all = tiles
        guard !all.isEmpty else { return }
        let current = all.firstIndex { $0.id == focus } ?? 0
        let count = layout == .strip ? all.count : min(all.count, layout.shape.reduce(0,+))
        let start = max(0, min(current - (count - 1)/2, all.count - count))
        var result = [Column]()
        var offset = start
        for height in layout.shape where offset < start+count && layout != .strip {
            let next = min(offset + height, start+count)
            let group = Array(all[offset..<next])
            result.append(Column(kind: group.count > 1 ? "stack" : "single", windows: group))
            offset = next
        }
        let ratio = 1 / Double(max(1,result.count))
        for i in result.indices { result[i].width_ratio = ratio }
        // Keep whole stacks, tabs and remembered widths outside the preset.
        // A stack crossing the boundary retains just its unselected members.
        func outside(_ slice: ArraySlice<Tile>) -> [Column] {
            if layout == .strip {
                return slice.map { Column(width_ratio:defaultWidth, windows:[$0]) }
            }
            let ids = Set(slice.map(\.id))
            return columns.compactMap { c in
                let members = c.windows.filter { ids.contains($0.id) }
                guard !members.isEmpty else { return nil }
                let top = members.firstIndex(of:c.top) ?? 0
                return Column(kind:members.count > 1 ? c.kind : "single", width_ratio:c.width_ratio,
                              selected:top, windows:members)
            }
        }
        columns = outside(all[..<start]) + result + outside(all[offset...])
        select(all[current].id)
    }

    // Flatten from the bottom up so unstack inserts each sibling in its original order.
    func operations(from old: Strip, preset: Layout? = nil) throws -> String {
        guard tiles.map(\.id) == old.tiles.map(\.id) else { throw Failure("Windows changed. Choose the layout again.") }
        var ops = [[String:Any]]()
        // Avoid retiling unaffected apps and preserve native tabs. Resize a
        // changed stack once after its members have been brought together.
        let before = Dictionary(uniqueKeysWithValues:old.columns.map { ($0.windows.map(\.id),$0) })
        let after = Dictionary(uniqueKeysWithValues:columns.map { ($0.windows.map(\.id),$0) })
        for column in old.columns where after[column.windows.map(\.id)]?.kind != column.kind {
            for w in column.windows.dropFirst().reversed() { ops.append(["unstack":w.id]) }
        }
        for c in columns {
            let anchor = c.windows[0].id
            let prior = before[c.windows.map(\.id)]
            let changed = prior?.kind != c.kind
            if changed {
                for w in c.windows.dropFirst() {
                    ops.append(["stack":["window": w.id, "onto":anchor, "tabs": c.kind == "tabs"] as [String:Any]])
                }
            }
            if changed || abs((prior?.width_ratio ?? 0)-c.width_ratio) > 0.00001 {
                ops.append(["set_width":["window":anchor, "ratio":c.width_ratio] as [String:Any]])
            }
        }
        if let start = presetStart(preset) {
            ops.append(["align_left": columns[start].windows[0].id])
        }
        if let focus { ops.append(["focus":focus]) }
        return String(decoding:try JSONSerialization.data(withJSONObject: ops), as: UTF8.self)
    }

    mutating func preview(_ action: String) {
        if action == "manage", let f = floating.firstIndex(where: { $0.id == focus }) {
            columns.append(Column(windows:[floating.remove(at:f)]))
            return
        }
        guard let i = index else {
            if let first = tiles.first { select(first.id) }
            return
        }
        let j = columns[i].selected
        let count = columns[i].windows.count
        let sign = action.contains("west") || action.contains("north") ? -1 : 1
        switch action {
        case "focus west","focus east","focus first","focus last":
            let dest = action == "focus first" ? 0 : action == "focus last" ? columns.count-1 : i+sign
            if columns.indices.contains(dest) { select(columns[dest].top.id) }
        case "focus north","focus south":
            select(columns[i].windows[(j+sign+count)%count].id)
        case "swap west","swap east":
            if columns.indices.contains(i+sign) { columns.swapAt(i, i+sign) }
        case "swap north","swap south":
            if columns[i].windows.indices.contains(j+sign) {
                columns[i].windows.swapAt(j,j+sign)
                columns[i].selected = j+sign
            }
        case "step grow": columns[i].width_ratio = min(1, columns[i].width_ratio + 0.05)
        case "step shrink": columns[i].width_ratio = max(0.1, columns[i].width_ratio - 0.05)
        case "resize": columns[i].width_ratio = widths.first { $0 > columns[i].width_ratio + 0.01 } ?? widths[0]
        case "fullwidth": columns[i].width_ratio = columns[i].width_ratio == 1 ? 0.5 : 1
        case "balance":
            let width = columns[i].width_ratio
            for k in columns.indices { columns[k].width_ratio = width }
        case "stack" where i > 0:
            let moved = columns.remove(at:i)
            columns[i-1].windows += moved.windows
            columns[i-1].kind = "stack"
            select(moved.top.id)
        case "manage" where count > 0, "unstack" where count > 1:
            let w = columns[i].windows.remove(at:j)
            columns[i].selected = 0
            if count == 2 { columns[i].kind = "single" }
            if count == 1 { columns.remove(at:i) }
            if action == "manage" { floating.append(w) }
            else { columns.insert(Column(windows:[w]),at:i+1) }
        case "tabbeddisplay" where count > 1: columns[i].kind = columns[i].kind == "tabs" ? "stack" : "tabs"
        default:
            let parts = action.split(separator:" ")
            if parts.count == 2, let n = Int(parts[1]), columns.indices.contains(n-1) { select(columns[n-1].top.id) }
        }
    }
}
struct Failure: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

extension Strip {
    var windows: [Tile] { tiles + floating }
    var focusedWindow: Tile? { windows.first { $0.id == focus } }
    var focusedColumn: Column? { index.map { columns[$0] } }
    var isFloating: Bool { floating.contains { $0.id == focus } }

    func allows(_ layout: Layout) -> Bool {
        tiles.count >= layout.minimumWindows && !isFloating
    }

    func layoutHint(_ layout: Layout) -> String {
        if isFloating { return "Tile the floating window or choose a tiled window first." }
        if !allows(layout) { return "\(layout.name) needs \(layout.minimumWindows) tiled windows." }
        return layout.summary
    }

    func allows(_ command: String) -> Bool {
        switch command {
        case "manage", "nextdisplay": return focusedWindow != nil
        case "stack", "swap west", "focus west": return (index ?? 0) > 0
        case "swap east", "focus east": return index.map { $0+1 < columns.count } ?? false
        case "unstack", "tabbeddisplay": return (focusedColumn?.windows.count ?? 0) > 1
        case "balance": return index != nil && columns.count > 1
        default: return index != nil
        }
    }
}

// Keep the two histories separate so a practice edit can never reach the desktop.
struct LayoutHistory {
    typealias Entry = (strip: Strip, layout: Layout?)
    private(set) var past = [Entry]()
    private(set) var future = [Entry]()

    mutating func record(_ entry: Entry) {
        past.append(entry)
        if past.count > 20 { past.removeFirst() }
        future.removeAll()
    }

    mutating func discardRedo() { future.removeAll() }

    // Restoring across a window close, reorder or Space change would target
    // the wrong group. Keep history only for the current ordered set.
    mutating func reconcile(with strip: Strip) {
        let ids = strip.tiles.map(\.id)
        if let last = past.last ?? future.last, last.strip.tiles.map(\.id) != ids {
            self = LayoutHistory()
        }
    }

    // Commit only when the helper accepts the restore.
    mutating func restore(redo: Bool, current: Entry, apply: (Entry) throws -> Void) rethrows {
        guard let target = redo ? future.last : past.last else { return }
        try apply(target)
        if redo {
            future.removeLast()
            past.append(current)
        } else {
            past.removeLast()
            future.append(current)
        }
    }
}

extension Strip {
    func switcherLabel(for tile: Tile) -> String {
        let matches = windows.filter { $0.label == tile.label }
        var text = tile.label
        if matches.count > 1, let i = matches.firstIndex(where: { $0.id == tile.id }) {
            text += " (\(i + 1) of \(matches.count))"
        }
        if floating.contains(tile) { text += " (floating)" }
        return text
    }

    var overview: String {
        let count = windows.count
        if count == 0 { return "Live desktop" }
        let windowText = count == 1 ? "1 window" : "\(count) windows"
        let columnText = columns.count == 1 ? "1 column" : "\(columns.count) columns"
        return "Live desktop · \(windowText) · \(columnText)"
    }

    var position: String {
        if isFloating { return "Floating" }
        guard let index else { return "" }
        return "Column \(index + 1) of \(columns.count)"
    }
}
