import Foundation

struct WindowFrame: Codable, Equatable {
    var x: Int, y: Int, width: Int, height: Int
    var json: [String:Int] { ["x":x,"y":y,"width":width,"height":height] }

    func fitted(to display: WindowFrame) -> WindowFrame {
        let w = max(1,min(width,display.width)), h = max(1,min(height,display.height))
        return WindowFrame(x:max(display.x,min(x,display.x+display.width-w)),
                           y:max(display.y,min(y,display.y+display.height-h)),width:w,height:h)
    }
}

// A shareable layout has no app names, window titles or launch instructions.
struct Blueprint: Codable, Equatable, Identifiable {
    struct Slot: Codable, Equatable {
        var count = 1
        var percent = 50
        var tabs = false
    }
    var name: String
    var columns: [Slot]
    var id: String { name }
    var count: Int { columns.reduce(0) { $0 + $1.count } }
    var valid: Bool {
        name.usableName && (1...12).contains(columns.count) &&
        columns.allSatisfy { (1...8).contains($0.count) && (10...100).contains($0.percent) }
    }
    static var gallery: [Blueprint] = {
        let url = Bundle.main.url(forResource:"gallery",withExtension:"json") ?? URL(fileURLWithPath:"docs/gallery.json")
        guard let data = try? Data(contentsOf:url),
              let list = try? readGallery(data) else { return [] }
        return list
    }()

    static func readGallery(_ data: Data) throws -> [Blueprint] {
        guard data.count <= 524_288 else { throw Failure("Gallery too large.") }
        let list = try JSONDecoder().decode([Blueprint].self,from:data)
        guard (1...200).contains(list.count), Set(list.map(\.name)).count == list.count,
              list.allSatisfy(\.valid) else { throw Failure("Invalid layout gallery.") }
        return list
    }

    func apply(to strip: inout Strip) throws {
        guard valid else { throw Failure("Invalid layout. Check the column counts and widths.") }
        let tiles = strip.tiles
        guard tiles.count >= count else { throw Failure("\(name) needs \(count) tiled windows.") }
        let old = strip.columns
        var offset = 0
        strip.columns = columns.map { slot in
            defer { offset += slot.count }
            return Column(kind:slot.count == 1 ? "single" : slot.tabs ? "tabs" : "stack",
                          width_ratio:Double(slot.percent)/100,windows:Array(tiles[offset..<(offset+slot.count)]))
        }
        let remaining = Set(tiles.dropFirst(offset).map(\.id))
        strip.columns += old.compactMap { $0.retaining(remaining) }
        if let focus = strip.focus, strip.index != nil { strip.select(focus) }
        else { strip.select(tiles[0].id) }
    }
}

extension String {
    var usableName: Bool {
        !trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && count <= 80 && rangeOfCharacter(from:.controlCharacters) == nil
    }
}

extension Column {
    func retaining(_ ids: Set<Int>) -> Column? {
        let kept = windows.filter { ids.contains($0.id) }
        guard !kept.isEmpty else { return nil }
        return Column(kind:kept.count == 1 ? "single" : kind,width_ratio:width_ratio,
                      selected:kept.firstIndex(of:top) ?? 0, windows:kept)
    }
}

extension Strip {
    mutating func drop(_ source: Int, onto destination: Int) throws {
        guard source != destination, let tile = tiles.first(where: { $0.id == source }),
              let a = columns.firstIndex(where:{ $0.windows.contains(tile) }),
              let b = columns.firstIndex(where:{ $0.windows.contains { $0.id == destination } }),
              a != b else { throw Failure("Drag a tiled window onto a different column.") }
        columns[b].windows.append(tile)
        if columns[b].kind != "tabs" { columns[b].kind = "stack" }
        let keep = Set(columns[a].windows.map(\.id)).subtracting([source])
        if let rest = columns[a].retaining(keep) { columns[a] = rest }
        else { columns.remove(at:a) }
        select(source)
    }

    mutating func applyRules(_ rules: [Rule]) {
        for window in windows {
            guard let rule = rules.first(where:{ $0.matches(window) }) else { continue }
            if let i = columns.firstIndex(where:{ $0.windows.contains(window) }) {
                if rule.treatment < 0 {
                    let ids = Set(columns[i].windows.map(\.id)).subtracting([window.id])
                    if let rest = columns[i].retaining(ids) { columns[i] = rest }
                    else { columns.remove(at:i) }
                    floating.append(window)
                } else { columns[i].width_ratio = rule.ratio }
            } else if rule.treatment >= 0 {
                floating.removeAll { $0.id == window.id }
                columns.append(Column(width_ratio:rule.ratio,windows:[window]))
            }
        }
    }

    mutating func enterFocusMode() throws {
        guard let i = index, let focus else { throw Failure("Select a tiled window first.") }
        columns[i].width_ratio = 1
        if columns[i].windows.count > 1 { columns[i].kind = "tabs" }
        select(focus)
    }
}

// The stable screen key is a display UUID. Space numbers and window IDs are
// only hints from the snapshot, never trusted as targets from an imported file.
struct Desk: Codable, Equatable {
    var key: String
    var strip: Strip
    var bounds: WindowFrame?
}

struct SavedSpace: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var desks: [Desk]
    var launch = false
    var automatic = false
    var sample = false
    var isProfile: Bool = false
    var windows: [Tile] { desks.flatMap { $0.strip.windows } }
    var shortcut: String { "workspace \(id.uuidString)" }
    var signature: [String] { desks.map(\.key).sorted() }
    var valid: Bool {
        guard name.usableName, (1...16).contains(desks.count),
              Set(signature).count == desks.count, !windows.isEmpty,
              Set(windows.map(\.id)).count == windows.count else { return false }
        return desks.allSatisfy { desk in
            desk.key.usableName && desk.strip.columns.allSatisfy {
                !$0.windows.isEmpty && $0.windows.indices.contains($0.selected) &&
                (0.01...10).contains($0.width_ratio) && ["single","stack","tabs"].contains($0.kind)
            }
        }
    }

    func missingApps(on current: [Desk]) -> [String] {
        let open = Set(current.flatMap { $0.strip.windows.map(\.bundle_id) })
        return Set(windows.map(\.bundle_id)).subtracting(open).filter { !$0.isEmpty && $0 != "app.bowtie.mac" }.sorted()
    }

    // Apps can open several windows over the course of a launch. Only wait
    // for apps absent at the start, so existing partial sessions stay fast.
    func awaitingWindows(for launching: [String], on current: [Desk]) -> Bool {
        let expected = Dictionary(grouping:windows,by:\.bundle_id)
        let open = Dictionary(grouping:current.flatMap { $0.strip.windows },by:\.bundle_id)
        return launching.contains { (open[$0]?.count ?? 0) < (expected[$0]?.count ?? 0) }
    }

    // Reserve exact matches across the whole arrangement before falling back
    // to another document of the same app. Consume each candidate only once.
    func restore(on current: [Desk]) throws -> (desks: [Desk], missing: Int) {
        guard !current.isEmpty, !isProfile || current.map(\.key).sorted() == signature else {
            throw Failure("Connect the displays saved with this profile first.")
        }
        var pool = current.flatMap { $0.strip.windows }
        var matches = [Int:Tile]()
        for pass in 0...2 {
            for ref in windows where matches[ref.id] == nil {
                guard let index = pool.firstIndex(where: { candidate in
                    guard candidate.bundle_id == ref.bundle_id,
                          !ref.bundle_id.isEmpty || candidate.app_name == ref.app_name else { return false }
                    switch pass {
                    case 0: return candidate.id == ref.id && candidate.title == ref.title
                    case 1: return candidate.title == ref.title && !(ref.title ?? "").isEmpty
                    default: return true
                    }
                }) else { continue }
                matches[ref.id] = pool.remove(at:index)
            }
        }
        guard !matches.isEmpty else { throw Failure("No saved windows found. Open the apps or enable automatic launching.") }
        let leftovers = Set(pool.map(\.id))
        var result = current
        for i in current.indices {
            let source = current[i].strip
            guard let saved = desks.first(where:{ !isProfile || $0.key == current[i].key })?.strip else { continue }
            var next = source
            next.columns = saved.columns.compactMap { c in
                let group = c.windows.compactMap { matches[$0.id] }
                guard !group.isEmpty else { return nil }
                let top = matches[c.top.id]?.id
                return Column(kind:group.count == 1 ? "single" : c.kind, width_ratio:min(1,max(0.1,c.width_ratio)),
                              selected:group.firstIndex { $0.id == top } ?? 0,windows:group)
            } + source.columns.compactMap { $0.retaining(leftovers) }
            next.floating = saved.floating.compactMap { ref in
                guard var tile = matches[ref.id] else { return nil }
                if let bounds = current[i].bounds, let frame = ref.frame { tile.frame = frame.fitted(to:bounds) }
                return tile
            } + source.floating.filter { leftovers.contains($0.id) }
            next.focus = nil
            if let id = saved.focus.flatMap({ matches[$0]?.id }) { next.select(id) }
            result[i].strip = next
        }
        return (result,windows.count - matches.count)
    }
}

// Untouched columns keep native tab
// groups. Moving a stack across displays requires splitting it before Place.
enum Arrangement {
    static func batches(from old: [Desk], to new: [Desk]) throws -> [String] {
        let before = old.flatMap { $0.strip.windows.map(\.id) }
        let after = new.flatMap { $0.strip.windows.map(\.id) }
        guard old.map(\.key) == new.map(\.key), Set(before) == Set(after),
              Set(after).count == after.count, before.count == after.count else {
            throw Failure("The desktop changed. Try the arrangement again.")
        }
        var ops = [[String:Any]]()
        let formerFloats = Set(old.flatMap { $0.strip.floating.map(\.id) })
        let floats = new.flatMap { $0.strip.floating }
        let floatIDs = Set(floats.map(\.id))
        let reorder = old.map { $0.strip.tiles.map(\.id).filter { !floatIDs.contains($0) } } !=
            new.map { $0.strip.tiles.map(\.id).filter { !formerFloats.contains($0) } } ||
            !formerFloats.isSubset(of:floatIDs)
        for i in old.indices {
            let next = new[i].strip
            for c in old[i].strip.columns where !next.columns.contains(where: { $0.windows.map(\.id) == c.windows.map(\.id) && $0.kind == c.kind }) {
                for w in c.windows.dropFirst().reversed() { ops.append(["unstack":w.id]) }
            }
        }
        // The native re-tile observer restores a window to its previous slot
        // at the end of the request. Let that finish before placing or
        // stacking it, otherwise it will pop out of its new stack.
        let retile: [[String:Any]] = formerFloats.subtracting(floatIDs).sorted().map { id in
            ["set_floating":["window":id,"floating":false] as [String:Any]]
        }
        for i in new.indices {
            let s = new[i].strip
            for (j,c) in s.columns.enumerated() {
                let anchor = c.windows[0].id
                if reorder, let space = s.native_id, let number = s.number {
                    ops.append(["place":["window":anchor,"space":space,"workspace":number,"index":j] as [String:Any]])
                }
                let prior = old[i].strip.columns.first { $0.windows.map(\.id) == c.windows.map(\.id) && $0.kind == c.kind }
                if prior == nil {
                    for member in c.windows.dropFirst() {
                        if old.count > 1, let space = s.native_id, let number = s.number,
                           !old[i].strip.tiles.contains(where:{ $0.id == member.id }) {
                            ops.append(["place":["window":member.id,"space":space,"workspace":number,"index":j+1] as [String:Any]])
                        }
                        ops.append(["stack":["window":member.id,"onto":anchor,"tabs":c.kind == "tabs"] as [String:Any]])
                    }
                }
                if c.kind == "tabs" && c.windows.count > 1 && prior?.top.id != c.top.id {
                    ops.append(["reveal_tab":c.top.id])
                }
                if prior?.width_ratio != c.width_ratio || reorder {
                    ops.append(["set_width":["window":anchor,"ratio":c.width_ratio] as [String:Any]])
                }
            }
        }
        for w in floats {
            if !formerFloats.contains(w.id) { ops.append(["set_floating":["window":w.id,"floating":true] as [String:Any]]) }
            if let frame = w.frame, old.flatMap({ $0.strip.floating }).first(where: { $0.id == w.id })?.frame != frame {
                ops.append(["set_frame":["window":w.id,"frame":frame.json] as [String:Any]])
            }
        }
        if let focus = new.compactMap({ $0.strip.focus }).first, after.contains(focus) { ops.append(["focus":focus]) }
        return try [retile,ops].filter { !$0.isEmpty }.map {
            String(decoding:try JSONSerialization.data(withJSONObject:$0),as:UTF8.self)
        }
    }
}
