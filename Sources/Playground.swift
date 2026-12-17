import SwiftUI
import UniformTypeIdentifiers

// A scalable desktop backdrop. The curves stay continuous as the panel resizes.
struct DesktopBackdrop: View {
    @Environment(\.colorScheme) var scheme
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let bounds = CGRect(origin: .zero, size: size)
            func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: w * x, y: h * y) }
            func ribbon(_ start: CGFloat, _ end: CGFloat, _ a: CGPoint, _ b: CGPoint,
                        _ colors: [Int], from: CGPoint, to: CGPoint) {
                var path = Path()
                path.move(to: point(0, start))
                path.addCurve(to: point(1, end), control1: a, control2: b)
                path.addLine(to: point(1, 2))
                path.addLine(to: point(0, 2))
                path.closeSubpath()
                context.fill(path, with: .linearGradient(Gradient(colors: colors.map(Color.init(hex:))),
                                                        startPoint: from, endPoint: to))
            }
            context.fill(Path(bounds), with: .linearGradient(
                Gradient(colors: [Color(hex: 0x9DEAEF), Color(hex: 0x3899F7), Color(hex: 0x4234AC)]),
                startPoint: .zero, endPoint: point(0.9, 0.4)))
            ribbon(0.21, -0.4, point(0.36, 0.98), point(0.53, -0.12),
                   [0x2369DD, 0x7AE4FF, 0x337BEE], from: point(0, 0.65), to: point(0.85, 0))
            ribbon(-0.25, 0.35, point(0.18, 0.98), point(0.59, 1.05),
                   [0x0C42C6, 0x4CB9FF, 0xA1F4FE], from: .zero, to: point(0.18, 0.96))
            ribbon(0.81, -0.12, point(0.64, 1.35), point(0.47, 0.09),
                   [0x172B99, 0x2C62E5, 0x8EDBFF], from: point(0.25, 0.7), to: point(0.78, 1.08))
            ribbon(1.18, 0.25, point(0.52, 0.84), point(0.64, 1.21),
                   [0x8665E5, 0x493AC1, 0x242696], from: point(0.76, 1.04), to: point(0.91, 0.44))
        }
        .overlay(.black.opacity(scheme == .dark ? 0.32 : 0))
        .accessibilityHidden(true)
    }
}

// All sample content is local. Live windows never show simulated document contents.
struct SampleDocument: View {
    let tile: Tile
    let size: CGSize
    private static let folder = NSWorkspace.shared.icon(for: .folder)
    private var roomy: Bool { size.width >= 184 && size.height >= 164 }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 3) {
                Image(nsImage: Icons.image(tile.bundle_id)).resizable().frame(width: 17, height: 17)
                Text(tile.app_name).font(.system(size: 10, weight: .semibold))
            }.frame(height: 30)
            Divider()
            Group {
                switch tile.bundle_id {
                case "com.apple.finder": folders
                case "com.apple.Safari": guide
                case "com.apple.Notes": checklist
                case "com.apple.Music": music
                case "com.apple.iCal": calendar
                default: mail
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(nsColor: .textBackgroundColor))
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
    }

    private var folders: some View {
        let names = ["Photos", "Maps", "Tickets", "Journal", "Videos", "Places"]
        let columns = roomy ? 3 : 2
        let side = min(54, size.width / CGFloat(columns) * 0.69, (size.height - 78) / 2.5)
        return Grid(horizontalSpacing: 0, verticalSpacing: 10) {
            ForEach(0..<2, id: \.self) { row in
                GridRow {
                    ForEach(0..<columns, id: \.self) { column in
                        VStack(spacing: 0) {
                            Image(nsImage: Self.folder).resizable().frame(width: side, height: side)
                            Text(names[row * columns + column]).font(.system(size: 9.5, weight: .medium))
                        }.frame(maxWidth: 78)
                    }
                }
            }
        }.padding(.horizontal, 6)
    }

    private var guide: some View {
        ZStack {
            Wallpaper()
            Color.black.opacity(0.15)
            Text("Big Sur").font(.system(size: roomy ? 34 : 25, weight: .medium, design: .serif))
                .tracking(-0.6).foregroundStyle(.white)
                .shadow(color: .black.opacity(0.55), radius: 5, y: 2)
        }
    }

    private var checklist: some View {
        let items = ["Book a cabin", "Download maps", "Pack the camera", "Pick up snacks"]
        return VStack(alignment: .leading, spacing: roomy ? 10 : 6) {
            Text("Road trip").font(.system(size: roomy ? 17 : 14, weight: .bold))
                .padding(.bottom, 2)
            ForEach(0..<(roomy ? 4 : 3), id: \.self) { i in
                HStack(spacing: 6) {
                    Image(systemName: i < 2 ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(i < 2 ? Color.orange : .secondary)
                        .font(.system(size: 12))
                    Text(items[i]).font(.system(size: roomy ? 11 : 9.5))
                }
            }
        }
        .frame(maxWidth: 240, alignment: .leading)
        .padding(.horizontal, roomy ? 20 : 12)
    }

    private var music: some View {
        VStack(spacing: 7) {
            Image(systemName: "music.note").font(.system(size: 24)).foregroundStyle(.white)
                .frame(width: roomy ? 75 : 42, height: roomy ? 75 : 42)
                .background(.pink.gradient, in: RoundedRectangle(cornerRadius: 8))
            Text("Pacific Highway").font(.system(size: 11, weight: .semibold))
            HStack(spacing: 15) {
                Image(systemName: "backward.fill")
                Image(systemName: "play.fill")
                Image(systemName: "forward.fill")
            }.font(.caption)
        }
    }

    private var calendar: some View {
        VStack(spacing: 3) {
            Text("SATURDAY").font(.system(size: 9, weight: .bold)).foregroundStyle(.red)
            Text("14").font(.system(size: roomy ? 50 : 32, weight: .light))
            Text("Drive to Big Sur").font(.system(size: 10, weight: .medium))
        }
    }

    private var mail: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: "envelope.fill").foregroundStyle(.blue).font(.title2)
            Text("Cabin reservation").font(.system(size: 11, weight: .semibold))
            Text("Your stay is confirmed.").font(.system(size: 10)).foregroundStyle(.secondary)
        }
    }
}
