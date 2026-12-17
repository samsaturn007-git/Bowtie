import SwiftUI
import AppKit

// Use the property wrapper explicitly with the standalone SDK.
typealias LocalState<Value> = SwiftUI.State<Value>

enum Metrics {
    static let inset: CGFloat = 24
    static let rowInset: CGFloat = 16
    static let menuInset: CGFloat = 16
    static let menuWidth: CGFloat = 360
    static let radius: CGFloat = 12
    static let sidebarWidth: CGFloat = 208
}

extension Color {
    init(hex: Int) {
        self.init(.sRGB, red: Double(hex >> 16 & 255)/255, green: Double(hex >> 8 & 255)/255,
                  blue: Double(hex & 255)/255, opacity: 1)
    }

    static func brand(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x69B7FF) : Color(hex: 0x0066CC)
    }
    static let selection = Color(hex: 0x0066D6)
    static let detail = Color(nsColor: NSColor(name: nil) { appearance in
        let dark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        return NSColor(srgbRed: dark ? 0.74 : 0.36, green: dark ? 0.74 : 0.36,
                       blue: dark ? 0.77 : 0.39, alpha: 1)
    })
    static var panel: Color { Color(nsColor: .windowBackgroundColor) }
    static func surface(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x2D2D2F) : .white
    }
}

struct MaterialView: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.blendingMode = .behindWindow
        view.material = .sidebar
        view.state = .active
        return view
    }
    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

private struct GlassSurface<S: Shape>: ViewModifier {
    let shape: S
    @Environment(\.accessibilityReduceTransparency) var opaque
    @Environment(\.colorScheme) var scheme
    @ViewBuilder func body(content: Content) -> some View {
        if opaque {
            content.background(Color.surface(scheme), in: shape)
                .overlay(shape.stroke(.primary.opacity(0.16), lineWidth: 1))
        } else if #available(macOS 26.0, *) {
            content.glassEffect(.regular, in: shape)
        } else {
            content.background(.regularMaterial, in: shape)
                .overlay(shape.stroke(.white.opacity(0.25), lineWidth: 1))
        }
    }
}

extension View {
    func glass<S: Shape>(_ shape: S) -> some View {
        modifier(GlassSurface(shape: shape))
    }

    @ViewBuilder func actionStyle(prominent: Bool = false) -> some View {
        if prominent {
            self.buttonStyle(.borderedProminent).tint(Color.selection)
        } else {
            self.buttonStyle(.bordered)
        }
    }
}

struct Mark: View {
    static let icon: NSImage = Bundle.main.url(forResource: "Bowtie", withExtension: "icns")
        .flatMap(NSImage.init(contentsOf:)) ?? NSApp.applicationIconImage
    var body: some View {
        Image(nsImage: Self.icon).resizable().interpolation(.high).accessibilityHidden(true)
    }
}

struct Card<Content: View>: View {
    @Environment(\.colorScheme) var scheme
    @Environment(\.colorSchemeContrast) var contrast
    @ViewBuilder let content: Content
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Metrics.radius)
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(.horizontal, Metrics.rowInset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.surface(scheme), in: shape)
            .overlay(shape.strokeBorder(.primary.opacity(contrast == .increased ? 0.36 : 0.09), lineWidth: 0.75))
    }
}

struct Line<Content: View>: View {
    var title: String
    var detail: String?
    @ViewBuilder let content: Content
    init(_ title: String, _ detail: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.detail = detail
        self.content = content()
    }
    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                if let detail {
                    Text(detail).font(.callout).foregroundStyle(Color.detail).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 4)
            content
        }.padding(.vertical, 10).frame(minHeight: 44)
    }
}

struct Heading: View {
    let name: String
    var body: some View {
        Text(name).font(.headline).accessibilityAddTraits(.isHeader)
    }
    init(_ name: String) { self.name = name }
}

struct PressStyle: ButtonStyle {
    var radius: CGFloat = 8
    @Environment(\.isEnabled) var enabled
    @Environment(\.accessibilityReduceMotion) var reduce
    @LocalState private var hover = false
    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        return configuration.label
            .contentShape(Rectangle())
            .overlay(RoundedRectangle(cornerRadius: radius)
                .fill(.primary.opacity(enabled && (hover || pressed) ? (pressed ? 0.14 : 0.07) : 0))
                .allowsHitTesting(false))
            .opacity(enabled ? 1 : 0.42)
            .animation(reduce ? nil : .easeOut(duration: 0.1), value: hover)
            .onHover { hover = $0 }
    }
}

// Draw presets and width fractions at the same optical weight in both surfaces.
struct LayoutGlyph: View {
    let layout: Layout
    var selected = false
    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(layout.shape.enumerated()), id: \.offset) { index, height in
                VStack(spacing: 2) {
                    ForEach(0..<height, id: \.self) { _ in
                        let tile = RoundedRectangle(cornerRadius: 2.3)
                        tile.fill(.foreground.opacity(selected ? 1 : 0.78))
                    }
                }.opacity(layout == .strip && (index == 0 || index == 3) ? 0.42 : 1)
            }
        }.accessibilityHidden(true)
    }
}

struct LayoutPicker: View {
    @EnvironmentObject var m: Model
    @Environment(\.accessibilityReduceMotion) var reduce
    @Environment(\.colorScheme) var scheme
    var small = false
    var hovered: Binding<Layout?>?
    var dismiss: () -> Void = {}

    var body: some View {
        let gap: CGFloat = small ? 4 : 8
        // A lazy grid can lay out its cells at the popover origin when
        // AppKit reopens the menu. All eight buttons are always visible.
        let count = small ? 4 : 8
        let layouts = Layout.allCases
        VStack(spacing: gap) {
            ForEach(0..<((layouts.count + count - 1) / count), id: \.self) { row in
                HStack(spacing: gap) {
                    ForEach(layouts.dropFirst(row * count).prefix(count)) { layout in
                        choice(layout)
                    }
                }
            }
        }.animation(reduce ? nil : .easeOut(duration: 0.16), value: m.selected)
    }

    private func choice(_ layout: Layout) -> some View {
        let key = "layout " + layout.rawValue
        let enabled = m.strip.allows(layout)
        let active = enabled && m.selected == layout &&
            (layout == .strip || m.strip.presetStart(layout) != nil)
        return Button { m.run(key); dismiss() } label: {
            VStack(spacing: small ? 4 : 6) {
                LayoutGlyph(layout: layout, selected: active)
                    .frame(width: small ? 28 : 36, height: small ? 18 : 24)
                    .foregroundStyle(active ? Color.white : Color.primary.opacity(0.72))
                Text(layout.name).font(.system(size: small ? 11 : 11.5, weight: active ? .semibold : .medium))
                    .foregroundStyle(active ? Color.white : Color.primary)
                    .lineLimit(1).minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity).frame(height: small ? 54 : 66)
            .background(active ? Color.selection : Color.primary.opacity(scheme == .dark ? 0.095 : 0.055),
                        in: RoundedRectangle(cornerRadius: small ? 10 : 13))
        }
        .buttonStyle(PressStyle(radius: small ? 10 : 13))
        .disabled(!enabled)
        .onHover { inside in
            if inside { hovered?.wrappedValue = layout }
            else if hovered?.wrappedValue == layout { hovered?.wrappedValue = nil }
        }
        .accessibilityHint(m.strip.layoutHint(layout))
        .accessibilityAddTraits(active ? .isSelected : [])
        .help(m.hint(key, m.strip.layoutHint(layout)))
    }
}

struct WidthPicker: View {
    @EnvironmentObject var m: Model
    @Environment(\.accessibilityReduceMotion) var reduce
    @Environment(\.colorScheme) var scheme
    @Namespace private var selection
    var small = false
    var dismiss: () -> Void = {}
    var body: some View {
        let ratio = m.strip.index.map { m.strip.columns[$0].width_ratio } ?? 0
        HStack(spacing: 0) {
            ForEach(widths.indices, id: \.self) { i in
                let active = abs(widths[i] - ratio) < 0.015
                let key = "width \(widths[i])"
                Button { m.run(key); dismiss() } label: {
                    HStack(spacing: 7) {
                        if !small {
                            RoundedRectangle(cornerRadius: 3)
                                .strokeBorder(lineWidth: 1.2)
                                .frame(width: 21, height: 14)
                                .overlay(alignment: .leading) {
                                    RoundedRectangle(cornerRadius: 1.3)
                                        .frame(width: 17 * widths[i], height: 10).padding(.leading, 2)
                                }.foregroundStyle(active ? Color.brand(scheme) : .secondary)
                        }
                        Text(widthNames[i]).foregroundStyle(active ? Color.brand(scheme) : Color.primary).font(.system(size: i == 5 ? 12 : 16, weight: active ? .semibold : .medium))
                    }
                    .frame(maxWidth: .infinity).frame(height: small ? 27 : 32)
                    .background {
                        if active {
                            Capsule()
                                .fill(scheme == .dark ? Color(hex: 0x414144) : .white)
                                .shadow(color: .black.opacity(0.18), radius: 1.5, y: 1)
                                .matchedGeometryEffect(id: "width", in: selection)
                        }
                    }
                }.buttonStyle(PressStyle(radius: 18)).disabled(m.strip.index == nil)
                .help(m.hint(key, widthDescriptions[i]))
                .accessibilityLabel(widthDescriptions[i])
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }.padding(3).background(.primary.opacity(0.07), in: Capsule())
            .animation(reduce ? nil : .snappy(duration: 0.22), value: ratio)
    }
}

enum StatusGlyph {
    static let image: NSImage = {
        let image = NSImage(size:NSSize(width:22,height:18),flipped:false) { _ in
            NSColor.black.setFill()
            for side in [1.0,-1.0] {
                let wing = NSBezierPath()
                func point(_ x:Double,_ y:Double) -> NSPoint { NSPoint(x:11+side*x,y:9+y) }
                wing.move(to:point(2.7,3))
                wing.line(to:point(8.3,6.6))
                wing.curve(to:point(10.4,5.2),controlPoint1:point(9.8,7.5),controlPoint2:point(10.4,6.5))
                wing.line(to:point(10.4,-5.2))
                wing.curve(to:point(8.3,-6.6),controlPoint1:point(10.4,-6.5),controlPoint2:point(9.8,-7.5))
                wing.line(to:point(2.7,-3))
                wing.close(); wing.fill()
            }
            NSBezierPath(roundedRect:NSRect(x:9.4,y:5.4,width:3.2,height:7.2),xRadius:1,yRadius:1).fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Bowtie"
        return image
    }()
}
