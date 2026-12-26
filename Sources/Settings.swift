import AppKit
import Carbon

struct Rule: Codable, Identifiable {
    let id: String
    let name: String
    var treatment = -1 // -1 floats, 6 uses a custom percentage
    var title: String?
    var percent: Int?
    var background: Bool?
    var ratio: Double { widths.indices.contains(treatment) ? widths[treatment] : Double(percent ?? 50)/100 }
    func matches(_ tile: Tile) -> Bool {
        id == tile.bundle_id && ((title ?? "").isEmpty || (tile.title ?? "").localizedCaseInsensitiveContains(title ?? ""))
    }

    var pattern: String {
        guard let title, !title.isEmpty else { return ".*" }
        let special = "\\.^$|?*+()[]{}"
        return "(?i)" + title.map { (special.contains($0) ? "\\" : "") + String($0) }.joined()
    }
}
struct Settings: Codable {
    var width = 2
    var gap = 10.0
    var margin = 10.0
    var speed = 15.0
    var animate = true
    var center = false
    var follow = false
    var warp = false
    var border = false
    var remember = true
    var restore = false
    var fingers = 0
    var natural = true
    var paging = false
    var haptic = true
    var sensitivity = 0.35
    var brake = 4.0
    var continuous = false
    var style = 0
    var custom: [String:Chord] = [:]
    var disabled = Set<String>()
    var rules = [Rule]()
    var appearance = 0
    var resume = false
    var spaces = [SavedSpace]()
    var layouts = [Blueprint]()
    var customWidth: Int?
    var borderColor = "#527AFF"
    var borderWidth = 2.5
    var indicator = true
    var overviewFingers = 0
    var pageDistance = 2.0
    var scrollKey = "alt"
    var defaultWidth: Double { customWidth.map { Double($0)/100 } ?? widths[width] }
    var actions: [Action] {
        let workspaceActions = spaces.map { Action(id:$0.shortcut,name:$0.name,section:"Saved workspaces",chord:nil) }
        return (Action.all(style) + workspaceActions).map {
            Action(id:$0.id,name:$0.name,section:$0.section,chord:disabled.contains($0.id) ? nil : custom[$0.id] ?? $0.chord)
        }
    }
    func config(reduceMotion: Bool) -> String {
        let m = Int(margin)
        var result = """
        [options]
        focus_follows_mouse = \(follow)
        mouse_follows_focus = \(warp)
        auto_center = \(center)
        remember_display_setups = \(remember)
        preset_column_widths = \(widths)
        animation_speed = \(animate && !reduceMotion ? speed : 0.0)
        sliver_width = 4
        [restore]
        enabled = \(restore)
        [padding]
        top = \(m)
        left = \(m)
        bottom = \(m)
        right = \(m)
        [swipe]
        sensitivity = \(sensitivity)
        deceleration = \(brake)
        continuous = \(continuous)
        [swipe.scroll]
        modifier = "\(scrollKey)"
        window_step = \(paging)
        [swipe.gesture]
        \(fingers > 0 ? "fingers_count = \(fingers)" : "")
        \(overviewFingers > 0 && overviewFingers != fingers ? "overview_fingers = \(overviewFingers)" : "")
        page_distance_cm = \(pageDistance)
        vertical = false
        direction = "\(natural ? "Natural" : "Reversed")"
        paging = \(paging)
        haptics = \(haptic)
        [decorations]
        workspace_menu_status = false
        workspace_popup_status = false
        [decorations.menu]
        enabled = false
        [decorations.tab_indicator]
        enabled = true
        active_color = "#527AFF"
        [decorations.active.border]
        enabled = \(border)
        color = "\(borderColor)"
        width = \(borderWidth)
        [bindings]
        [windows.spacing]
        title = ".*"
        horizontal_padding = \(Int(gap/2))
        vertical_padding = \(Int(gap/2))
        [windows.bowtie]
        title = ".*"
        bundle_id = "app.bowtie.mac"
        floating = true

        """
        // A single default is resolved after matching app rules by Bowtie's engine.
        for (i,rule) in rules.enumerated() {
            let id = Self.quote(rule.id)
            result += "\n[windows.app\(i)]\ntitle = \(Self.quote(rule.pattern))\nbundle_id = \(id)\n"
            result += rule.treatment < 0 ? "floating = true\n" : "width = \(rule.ratio)\n"
            if rule.background == true { result += "dont_focus = true\n" }
        }
        return result + "\n[windows.default_width]\ntitle = \".*\"\nwidth = \(defaultWidth)\n"
    }

    private static func quote(_ raw: String) -> String {
        let safe = raw.components(separatedBy:.controlCharacters).joined(separator:" ")
        return "\"" + safe.replacingOccurrences(of:"\\",with:"\\\\").replacingOccurrences(of:"\"",with:"\\\"") + "\""
    }
}

extension Settings {
    func isModified(_ id: String) -> Bool {
        custom[id] != nil || disabled.contains(id)
    }
}

extension Settings {
    // Fill only absent keys with defaults for 1.x migrations. Invalid values
    // must fail as a unit before replacing any live settings.
    static func decode(_ data: Data) throws -> Settings {
        guard data.count <= 8_388_608,
              var object = try JSONSerialization.jsonObject(with:data) as? [String:Any],
              object["width"] != nil, object["style"] != nil, object["rules"] != nil else {
            throw Failure("Choose a Bowtie settings file under 8 MB.")
        }
        let defaults = try JSONSerialization.jsonObject(with:JSONEncoder().encode(Settings())) as! [String:Any]
        object.merge(defaults) { existing, _ in existing }
        let s = try JSONDecoder().decode(Settings.self,from:JSONSerialization.data(withJSONObject:object))
        guard widths.indices.contains(s.width), (0...3).contains(s.style), (0...2).contains(s.appearance),
              (0...36).contains(s.gap), (0...48).contains(s.margin), (8...24).contains(s.speed),
              (0.1...2).contains(s.sensitivity), (1...10).contains(s.brake), (0.5...6).contains(s.pageDistance),
              [0,3,4].contains(s.fingers), [0,3,4].contains(s.overviewFingers),
              ["alt","ctrl","cmd","ctrl + alt"].contains(s.scrollKey),
              (1...6).contains(s.borderWidth), (10...100).contains(s.customWidth ?? 50),
              s.borderColor.range(of:"^#[0-9a-fA-F]{6}$",options:.regularExpression) != nil, s.borderColor.count == 7,
              Set(s.rules.map(\.id)).count == s.rules.count,
              s.rules.allSatisfy({ !$0.id.isEmpty && $0.id != "app.bowtie.mac" && (-1...6).contains($0.treatment)
                  && (10...100).contains($0.percent ?? 50) && ($0.title ?? "").count <= 256 }),
              Set(s.spaces.map(\.id)).count == s.spaces.count, s.spaces.allSatisfy(\.valid),
              Set(s.layouts.map(\.name)).count == s.layouts.count, s.layouts.allSatisfy(\.valid),
              s.custom.values.allSatisfy({ $0.code < 128 && ($0.flags & UInt32(cmdKey|optionKey|controlKey)) != 0 &&
                  ($0.flags & ~UInt32(cmdKey|optionKey|controlKey|shiftKey)) == 0 }) else {
            throw Failure("The file contains invalid settings, shortcuts or layouts.")
        }
        return s
    }

    static func imported(_ data: Data, replacing current: Settings) throws -> Settings {
        var next = try decode(data)
        next.resume = current.resume
        for i in next.spaces.indices {
            next.spaces[i].launch = false
            next.spaces[i].automatic = false
        }
        return next
    }
}
