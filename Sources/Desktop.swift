import SwiftUI

struct Wallpaper: View {
    @Environment(\.colorScheme) var scheme
    private static let coast = Bundle.main.url(forResource: "Coast", withExtension: "png")
        .flatMap(NSImage.init(contentsOf:)) ?? NSImage(contentsOfFile: "Resources/Coast.png")

    var body: some View {
        GeometryReader { geo in
            if let image = Self.coast {
                Image(nsImage: image).resizable().scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .overlay(Color.black.opacity(scheme == .dark ? 0.32 : 0.04))
                    .clipped()
            } else {
                Rectangle().fill(Color.blue.gradient)
            }
        }.accessibilityHidden(true)
    }
}

enum Icons {
    static var images = [String:NSImage]()
    static func image(_ id: String) -> NSImage {
        if let cached = images[id] { return cached }
        var image: NSImage?
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) {
            // Keep the full-color artwork in the simulated desktop even with tinted Dock icons.
            if Strip.samples.contains(where: { $0.bundle_id == id }), let bundle = Bundle(url: url),
               let file = bundle.object(forInfoDictionaryKey: "CFBundleIconFile") as? String,
               let icon = bundle.url(forResource: (file as NSString).deletingPathExtension, withExtension: "icns") {
                image = NSImage(contentsOf: icon)
            }
            if image == nil { image = NSWorkspace.shared.icon(forFile: url.path) }
        }
        let result = image ?? NSImage(systemSymbolName: "macwindow", accessibilityDescription: nil)!
        images[id] = result
        return result
    }
}

struct MiniWindow: View {
    @Environment(\.colorScheme) var theme
    @Environment(\.accessibilityReduceTransparency) var opaque
    @Environment(\.accessibilityReduceMotion) var reduce
    @EnvironmentObject var m: Model
    @LocalState private var hover = false
    let tile: Tile
    let focused: Bool
    let sample: Bool
    var floating = false
    var tabbed = false

    var body: some View {
        GeometryReader { geo in
            let h = max(1, geo.size.height - (tabbed && geo.size.height >= 60 ? 30 : 0))
            let small = h < 110
            let document = sample && geo.size.width >= 154 && h >= 150
            let contentSize = CGSize(width: geo.size.width, height: h)
            let size = min(geo.size.width*0.58, h*0.52, small ? 36 : 66)
            let shape = RoundedRectangle(cornerRadius: small ? 10 : 13)
            let fill = theme == .dark ? Color(hex: 0x222327) : .white
            ZStack(alignment: .topLeading) {
                shape.fill(fill.opacity(opaque || floating ? 1 : focused ? 0.86 : hover ? 0.73 : 0.61))
                    .background { if !opaque { shape.fill(.ultraThinMaterial).opacity(0.70) } }
                if document {
                    SampleDocument(tile: tile, size: contentSize)
                        .opacity(focused || hover || opaque ? 1 : 0.9)
                } else {
                    thumbnail(height: h, icon: size, small: small)
                }
                if h > 58 && geo.size.width > 58 {
                    HStack(spacing: 4) {
                        ForEach([0xFF5E57, 0xFFBA2D, 0x27C840], id: \.self) { c in
                            Circle().fill(focused || hover ? Color(hex: c) : Color.primary.opacity(0.2)).frame(width: 6, height: 6)
                        }
                    }.padding(small ? 8 : 12)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipShape(shape)
            .overlay(shape.stroke(.white.opacity(focused ? 0.95 : 0.52), lineWidth: 1))
            .overlay(shape.inset(by: -3).stroke(focused ? m.prefs.focusColor : .clear, lineWidth: m.prefs.border ? m.prefs.borderWidth : 2.5))
            .compositingGroup()
            .shadow(color: Color.black.opacity(focused ? 0.35 : 0.2), radius: focused ? 10 : 6, y: 5)
            .animation(reduce ? nil : .easeOut(duration: 0.16), value: hover)
            .onHover { hover = $0 }
        }.accessibilityElement(children: .ignore).accessibilityLabel(tile.label)
            .accessibilityAddTraits(focused ? .isSelected : [])
    }

    private func thumbnail(height h: CGFloat, icon size: CGFloat, small: Bool) -> some View {
        VStack(spacing: small ? 1 : 4) {
            Image(nsImage: Icons.image(tile.bundle_id)).resizable().interpolation(.high)
                .frame(width: size, height: size)
                .scaleEffect(hover && !reduce ? 1.06 : 1)
            if h > 67 {
                Text(tile.app_name).font(.system(size: small ? 10.5 : 13, weight: .semibold))
                    .lineLimit(1).padding(.horizontal, 5)
            }
            if h > 132, let title = tile.title, !title.isEmpty, title != tile.app_name {
                Text(title).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    .truncationMode(.middle).padding(.horizontal, 12)
            }
        }.padding(.top, h > 58 ? 8 : 0).frame(maxWidth: .infinity).frame(height: h)
    }
}

private struct Placement: Identifiable {
    let tile: Tile
    let rect: CGRect
    var tabs: [Tile] = []
    var floating = false
    var id: Int { tile.id }
}

struct Desktop: View {
    @Environment(\.colorScheme) var scheme
    @EnvironmentObject var m: Model
    @Environment(\.accessibilityReduceMotion) var reduce

    // Keep window identity across columns so stacking and undo animate the same tiles.
    private func placements(_ strip: Strip, size: CGSize) -> [Placement] {
        let w = size.width, h = size.height - 106
        let gap = 14.0, inset = 24.0
        let widths = strip.columns.map { min(1, max(0.13, $0.width_ratio)) * (w - 2*inset + gap) - gap }
        let focus = strip.index ?? 0
        let target = widths.prefix(focus).reduce(0,+) + Double(focus)*gap + (widths.indices.contains(focus) ? widths[focus]/2 : 0)
        let total = widths.reduce(0,+) + Double(max(0, widths.count-1))*gap
        var x = max(min(inset, w-total-inset), min(inset, w/2-target))
        if let start = strip.presetStart(m.selected) {
            x = inset - widths.prefix(start).reduce(0,+) - Double(start)*gap
        }
        var result: [Placement] = []
        for (i, column) in strip.columns.enumerated() {
            // Keep the breathing room around a complete preset free of adjacent columns.
            defer { x += widths[i] + gap }
            guard x + widths[i] > inset, x < w - inset else { continue }
            let tabs = column.kind == "tabs"
            let windows = tabs ? [column.top] : column.windows
            let spacing = min(12, h / Double(windows.count) * 0.24)
            let step = (h + spacing) / Double(windows.count)
            for (j, tile) in windows.enumerated() {
                let rect = CGRect(x: x, y: 24 + step*Double(j), width: widths[i], height: max(1, step-spacing))
                result.append(Placement(tile: tile, rect: rect, tabs: tabs ? column.windows : []))
            }
        }
        if let tile = strip.floating.first(where: { $0.id == strip.focus }) ?? (strip.columns.isEmpty ? strip.floating.first : nil) {
            result.append(Placement(tile: tile, rect: CGRect(x: w*0.31, y: 24 + h*0.085, width: w*0.38, height: h*0.83), floating: true))
        }
        return result
    }

    var body: some View {
        let strip = m.strip
        GeometryReader { g in
            ZStack(alignment: .topLeading) {
                DesktopBackdrop()
                ForEach(placements(strip, size: g.size)) { item in
                    Button { m.select(item.id) } label: {
                        MiniWindow(tile: item.tile, focused: item.id == strip.focus, sample: !m.running, floating: item.floating, tabbed: item.tabs.count > 1)
                    }
                    .buttonStyle(.plain)
                    .overlay(alignment: .bottom) {
                        if item.tabs.count > 1 && item.rect.height >= 60 {
                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: 3) {
                                    ForEach(item.tabs) { tab in
                                        Button { m.select(tab.id) } label: {
                                            Image(nsImage: Icons.image(tab.bundle_id)).resizable().frame(width: 22, height: 22)
                                                .background(tab.id == item.id ? Color.brand(scheme).opacity(0.24) : .clear, in: Circle())
                                        }.buttonStyle(.plain).help(tab.label).accessibilityLabel(tab.label)
                                    }
                                }
                                Menu("Tabs (\(item.tabs.count))") {
                                    ForEach(item.tabs) { tab in
                                        Button(tab.label) { m.select(tab.id) }
                                    }
                                }.fixedSize().controlSize(.small)
                            }.padding(5)
                        }
                    }
                    .frame(width: item.rect.width, height: item.rect.height)
                    .modifier(StackDrop(tile:item.tile,floating:item.floating))
                    .offset(x: item.rect.minX, y: item.rect.minY)
                    .help(item.tile.label)
                    .transition(reduce || !m.prefs.animate ? .identity : .scale(scale:0.94).combined(with:.opacity))
                }
                if !strip.windows.isEmpty {
                    Switcher(capacity: 10)
                        .padding(.horizontal, 8).padding(.vertical, 5)
                        .glass(RoundedRectangle(cornerRadius: 21))
                        .frame(width: g.size.width, height: g.size.height-13, alignment: .bottom)
                }
            }
            .frame(width: g.size.width, height: g.size.height, alignment: .topLeading)
            .animation(reduce || !m.prefs.animate ? nil : .smooth(duration: 4.8 / m.prefs.speed), value: strip)
        }
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(.primary.opacity(0.14), lineWidth: 1))
    }
}

struct Switcher: View {
    @Environment(\.colorScheme) var scheme
    @EnvironmentObject var m: Model
    @Environment(\.accessibilityReduceMotion) var reduce
    let capacity: Int
    var compact = false
    var dismiss: () -> Void = {}

    var body: some View {
        let strip = m.strip
        let items = strip.windows
        let step: CGFloat = compact ? 40 : 44
        HStack(spacing: 0) {
            if !compact && strip.columns.count > 1 { arrow("focus west", "chevron.left", "Previous column") }
            ScrollViewReader { scroll in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 0) {
                        ForEach(items) { tile in
                            let focused = tile.id == strip.focus
                            let floating = strip.floating.contains(tile)
                            let label = strip.switcherLabel(for: tile)
                            Button { m.select(tile.id); dismiss() } label: {
                                Image(nsImage: Icons.image(tile.bundle_id)).resizable().interpolation(.high)
                                    .frame(width: step-6, height: step-6)
                                    .overlay(alignment: .bottomTrailing) {
                                        if floating {
                                            Image(systemName: "square.on.square.fill").font(.system(size: 9))
                                                .foregroundStyle(.white).padding(3).background(.black, in: Circle())
                                        }
                                    }
                                    .frame(width: step-2, height: step-2)
                                    .background(focused ? Color.brand(scheme).opacity(0.22) : .clear,
                                                in: RoundedRectangle(cornerRadius: 11))
                                    .overlay(alignment: .bottom) {
                                        if focused {
                                            Circle().fill(Color.brand(scheme)).frame(width: 4, height: 4).padding(.bottom, 1)
                                        }
                                    }
                            }.buttonStyle(PressStyle(radius: 11))
                                .frame(width: step, height: step).id(tile.id)
                                .help(label).accessibilityLabel(label).accessibilityAddTraits(focused ? .isSelected : [])
                        }
                    }
                }.frame(width: step * CGFloat(min(items.count, capacity)), height: step)
                    .onChange(of: strip, initial: true) { _, value in
                        if let focus = value.focus {
                            withAnimation(reduce ? nil : .easeOut(duration: 0.2)) { scroll.scrollTo(focus, anchor: .center) }
                        }
                    }
            }
            if !compact && strip.columns.count > 1 { arrow("focus east", "chevron.right", "Next column") }
            if items.count > capacity {
                Menu {
                    ForEach(items) { tile in
                        Button(strip.switcherLabel(for: tile)) { m.select(tile.id); dismiss() }
                    }
                } label: { Image(systemName: "chevron.down.circle").frame(width: 24) }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().accessibilityLabel("All windows")
            }
        }.frame(maxWidth: compact ? .infinity : nil)
    }

    private func arrow(_ command: String, _ symbol: String, _ label: String) -> some View {
        Button { m.run(command) } label: {
            Image(systemName: symbol).font(.system(size: 13, weight: .semibold)).frame(width: 30, height: 32)
        }.buttonStyle(PressStyle(radius: 16)).disabled(!m.strip.allows(command))
            .accessibilityLabel(label).help(m.hint(command, label))
    }
}
