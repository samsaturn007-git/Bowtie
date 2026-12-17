import AppKit

struct Rule: Codable, Identifiable {
    let id: String
    let name: String
    var treatment = -1 // -1 floats, otherwise index into width presets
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
    var actions: [Action] {
        Action.all(style).map {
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
        modifier = "alt"
        window_step = \(paging)
        [swipe.gesture]
        \(fingers > 0 ? "fingers_count = \(fingers)" : "")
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
        color = "#527AFF"
        width = 2.5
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
            let id = rule.id.replacingOccurrences(of:"\\",with:"\\\\").replacingOccurrences(of:"\"",with:"\\\"")
            result += "\n[windows.app\(i)]\ntitle = \".*\"\nbundle_id = \"\(id)\"\n"
            result += rule.treatment < 0 ? "floating = true\n" : "width = \(widths[rule.treatment])\n"
        }
        return result + "\n[windows.default_width]\ntitle = \".*\"\nwidth = \(widths[width])\n"
    }
}

extension Settings {
    func isModified(_ id: String) -> Bool {
        custom[id] != nil || disabled.contains(id)
    }
}
