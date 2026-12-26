import SwiftUI

struct PanelView: View {
    @EnvironmentObject var m: Model
    @Environment(\.accessibilityReduceTransparency) var opaque
    @Environment(\.colorScheme) var scheme

    var body: some View {
        HStack(spacing: 0) {
            Sidebar()
                .frame(width: Metrics.sidebarWidth)
                .background {
                    if !opaque { MaterialView() }
                    (scheme == .dark ? Color(hex: 0x24262B) : Color(hex: 0xEDF1F7))
                        .opacity(opaque ? 1 : 0.78)
                }
            Divider()
            VStack(spacing: 0) {
                header
                if m.error != nil { ErrorMessage().padding(.bottom, 12) }
                GeometryReader { geo in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 10) {
                            switch m.page {
                            case .workspace: Workspace(height: geo.size.height)
                            case .spaces: SpacesView()
                            case .builder: LayoutStudio()
                            case .general: General()
                            case .gestures: Gestures()
                            case .shortcuts: Shortcuts()
                            case .rules: Rules(height: geo.size.height)
                            case .setup: Setup()
                            case .about: About()
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.bottom, 16)
                    }
                    .id(m.page)
                }
            }
            .frame(maxWidth: m.page == .workspace ? 1060 : 780)
            .padding(.horizontal, Metrics.inset)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .disabled(m.overlay != nil)
        .overlay {
            if let tool = m.overlay {
                ZStack {
                    Color.black.opacity(0.28).onTapGesture { m.overlay = nil }
                    if tool == .palette { CommandPalette() }
                    else { SampleOverview() }
                }
            }
        }
        .background(scheme == .dark ? Color(hex: 0x1C1C1E) :
                        m.page == .workspace ? .white : Color(hex: 0xF6F6F8))
        .frame(minWidth: 846, minHeight: 598)
        .ignoresSafeArea(.container, edges: .top)
        .toggleStyle(.switch)
        .tint(Color.brand(scheme))
    }

    var header: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(m.page.rawValue).font(.system(size: 23, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                if m.page == .workspace {
                    Text(m.busy ? m.status : m.running ? m.strip.overview :
                            "Playground · Try layouts with sample windows.")
                        .font(.callout).foregroundStyle(Color.detail).lineLimit(1)
                }
            }
            Spacer()
            if m.page == .workspace {
                Button { m.run("overview") } label: {
                    Label("Overview",systemImage:"rectangle.grid.2x2")
                }.actionStyle().controlSize(.large).help(m.hint("overview","Open overview"))
            }
            Button { m.run("palette") } label: {
                Image(systemName:"command").frame(width:22)
            }.actionStyle().controlSize(.large).help(m.hint("palette","Command palette")).accessibilityLabel("Command palette")
            if m.page == .workspace && !m.busy && !m.strip.windows.isEmpty {
                HistoryButtons()
                if !m.running {
                    Button { m.resetDemo() } label: {
                        Label("Reset", systemImage: "arrow.counterclockwise")
                    }.actionStyle().controlSize(.large).help("Reset the playground and clear its history")
                }
            }
        }
        .frame(height: m.page == .workspace ? 78 : 68)
    }
}

private struct ErrorMessage: View {
    @EnvironmentObject var m: Model
    var body: some View {
        if let error = m.error {
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                Text(error).font(.callout).lineLimit(4).help(error).textSelection(.enabled)
                Spacer(minLength: 0)
                Button { m.error = nil } label: {
                    Image(systemName: "xmark").frame(width: 24, height: 24)
                }.buttonStyle(PressStyle()).accessibilityLabel("Dismiss error")
            }.padding(8).background(.orange.opacity(0.11), in: RoundedRectangle(cornerRadius: 10))
        }
    }
}

private struct Sidebar: View {
    @Environment(\.colorScheme) var scheme
    @EnvironmentObject var m: Model
    @Environment(\.accessibilityReduceMotion) var reduce
    @Namespace private var selection

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                Mark().frame(width: 41, height: 41)
                Text("Bowtie").font(.system(size: 20, weight: .bold))
            }.padding(.leading, 5).padding(.bottom, 13)
            ForEach(Page.allCases, id: \.self) { page in
                if page == .general || page == .setup {
                    Text(page == .general ? "Settings" : "Support")
                        .font(.system(size: 11.5, weight: .semibold)).foregroundStyle(.secondary)
                        .padding(.leading, 12).padding(.top, 10).padding(.bottom, 4)
                        .accessibilityAddTraits(.isHeader)
                }
                let active = m.page == page
                Button { m.page = page } label: {
                    HStack(spacing: 9) {
                        Image(systemName: page.icon).font(.system(size: 14, weight: .medium))
                            .foregroundStyle(active ? Color.white : Color.brand(scheme)).frame(width: 20)
                        Text(page.rawValue).font(.system(size: 13.5, weight: active ? .semibold : .regular))
                        Spacer()
                        if page == .setup && !m.trusted || page == .shortcuts && !m.conflicts.isEmpty {
                            Image(systemName: "exclamationmark.circle.fill")
                                .foregroundStyle(active ? Color.white : .orange)
                                .accessibilityLabel(page == .setup ? "Setup needed" : "Shortcut conflicts")
                        }
                    }.padding(.horizontal, 11).frame(height: 32)
                        .foregroundStyle(active ? Color.white : Color.primary)
                        .background {
                            if active {
                                RoundedRectangle(cornerRadius: 11).fill(Color.selection)
                                    .matchedGeometryEffect(id: "page", in: selection)
                            }
                        }
                }.buttonStyle(PressStyle(radius: 11)).accessibilityAddTraits(active ? .isSelected : [])
            }
            Spacer(minLength: 8)
            VStack(alignment: .leading, spacing: 7) {
                Divider().padding(.bottom, 7)
                HStack(spacing: 7) {
                    StatusDot()
                    Text(m.status).font(.headline)
                }
                Text(m.running ? "Stop Bowtie to restore your windows." : m.trusted ? "Start Bowtie to arrange your windows." : "Allow Accessibility to move and resize windows.")
                    .font(.callout).foregroundStyle(Color.detail).fixedSize(horizontal: false, vertical: true)
                Button { m.toggle() } label: {
                    Text(m.busy ? "Please wait…" : m.running ? "Stop Bowtie" : m.trusted ? "Start Bowtie" : "Allow Access…")
                        .frame(maxWidth: .infinity)
                }.actionStyle(prominent: !m.running).controlSize(.large).disabled(m.busy).padding(.top, 5)
            }.padding(.horizontal, 7)
        }
        .padding(.top, 34).padding(.horizontal, 12).padding(.bottom, 18)
        .animation(reduce ? nil : .easeOut(duration: 0.18), value: m.page)
    }
}

private struct StatusDot: View {
    @EnvironmentObject var m: Model
    var body: some View {
        Circle().fill(m.busy ? Color.secondary : m.running ? .green : m.trusted ? Color.secondary : .orange)
            .frame(width: 8, height: 8).accessibilityHidden(true)
    }
}

struct HistoryButtons: View {
    var compact = false
    @EnvironmentObject var m: Model
    var body: some View {
        HStack(spacing: 0) {
            ForEach([false, true], id: \.self) { redo in
                Button { m.run(redo ? "redo" : "undo") } label: {
                    Image(systemName: redo ? "arrow.uturn.forward" : "arrow.uturn.backward")
                        .frame(width: compact ? 32 : 36, height: compact ? 28 : 32)
                }.buttonStyle(PressStyle(radius: 14))
                    .disabled(redo ? !m.canRedo : !m.canUndo)
                    .help(redo ? "Redo layout   ⇧⌘Z" : "Undo layout   ⌘Z")
                    .accessibilityLabel(redo ? "Redo" : "Undo")
            }
        }.background(.primary.opacity(0.065), in: Capsule())
    }
}

private struct Workspace: View {
    @EnvironmentObject var m: Model
    @LocalState private var hoveredLayout: Layout?
    let height: CGFloat

    private var layoutGuidance: String {
        let strip = m.strip
        guard strip.tiles.count > 1 else { return "Open another window to use layouts." }
        guard let layout = hoveredLayout else { return "\(strip.tiles.count) tiled windows" }
        return m.hint("layout " + layout.rawValue, strip.layoutHint(layout))
    }

    var body: some View {
        let strip = m.strip
        if m.busy {
            ProgressView(m.status).frame(maxWidth: .infinity).frame(height: height * 0.7)
        } else if strip.windows.isEmpty {
            EmptyDesktop(height: height)
        } else {
            let compact = height < 580
            let floating = strip.isFloating
            let showLayouts = strip.tiles.count > 1
            let toolsHeight: CGFloat = floating ? 152 : showLayouts ? (compact ? 250 : 282) : 204
            VStack(spacing: compact ? 5 : 9) {
                Desktop().frame(height: min(610, max(228, height - toolsHeight)))
                WindowTools()
            }
            Divider()
            if floating {
                Line("Floating window", "Tile this window to include it in a layout.") {
                    Button("Tile Window") { m.run("manage") }.actionStyle(prominent: true)
                }
            } else {
                VStack(alignment: .leading, spacing: compact ? 7 : 10) {
                    HStack {
                        Heading("Layouts")
                        Spacer()
                        Text(layoutGuidance).font(.callout).foregroundStyle(Color.detail).lineLimit(1)
                    }
                    if showLayouts {
                        LayoutPicker(hovered: $hoveredLayout)
                            .onDisappear { hoveredLayout = nil }
                    }
                }
                VStack(alignment: .leading, spacing: compact ? 6 : 9) {
                    HStack {
                        Heading("Column Width")
                        Spacer()
                        WidthField()
                        Button("Match All") { m.run("balance") }
                            .controlSize(.small).disabled(!strip.allows("balance"))
                            .help(m.hint("balance", "Match all columns to the focused width"))
                    }
                    WidthPicker()
                }.padding(.top, compact ? 0 : 4)
                if !compact || strip.index == nil {
                    Label(strip.index == nil ? "Select a window above to change its width." :
                            "Hold \(m.prefs.scrollLabel) and scroll sideways to move between columns.",
                          systemImage: strip.index == nil ? "cursorarrow" : "option")
                        .font(.callout).foregroundStyle(Color.detail)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }
}

private struct EmptyDesktop: View {
    @EnvironmentObject var m: Model
    let height: CGFloat
    var body: some View {
        ZStack {
            DesktopBackdrop()
            VStack(spacing: 8) {
                Image(nsImage: Icons.image("com.apple.finder")).resizable().frame(width: 58, height: 58)
                Text("Ready for your first window").font(.title3.bold())
                Text("Open a resizable window on this desktop.\nBowtie will arrange it automatically.")
                    .foregroundStyle(.primary).multilineTextAlignment(.center)
                Button("Open Finder") { m.openFinder() }.actionStyle(prominent: true)
                    .controlSize(.large).padding(.top, 8)
            }.padding(.vertical, 24).padding(.horizontal, 32)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22))
                .shadow(color: .black.opacity(0.22), radius: 20, y: 6)
        }
        .frame(height: max(268, height - 216)).clipShape(RoundedRectangle(cornerRadius: 20))
        Heading("Getting Started")
        Card {
            Line("Arrange two windows", "Open a second window, then choose Duo to see them side by side.") {
                LayoutGlyph(layout: .two).frame(width: 32, height: 21).foregroundStyle(.secondary)
            }
            Divider()
            Line("Switch columns", "Hold \(m.prefs.scrollLabel) and scroll sideways, or use your focus shortcuts.") {
                Button("Shortcuts") { m.page = .shortcuts }.actionStyle()
            }
            Divider()
            Line("Missing a window?", "Check for a minimized or full-screen window, or review your setup.") {
                Button("Mac Setup") { m.page = .setup }.actionStyle()
            }
        }
    }
}

private struct WindowTools: View {
    @EnvironmentObject var m: Model
    var compact = false
    var dismiss: () -> Void = {}

    func perform(_ id: String) { m.run(id); dismiss() }

    var body: some View {
        let strip = m.strip
        HStack(spacing: 2) {
            if !compact {
                HStack(spacing: 7) {
                    if let tile = strip.focusedWindow {
                        Image(nsImage: Icons.image(tile.bundle_id)).resizable().frame(width: 27, height: 27)
                        Text(tile.app_name).fontWeight(.semibold).lineLimit(1).help(tile.label)
                        Text(strip.position).font(.callout).foregroundStyle(Color.detail).fixedSize()
                    } else { Text("Select a window").foregroundStyle(.secondary) }
                }
                Spacer(minLength: 6)
            }
            tool("stack", "square.stack.3d.up", "Stack", hint: "Stack to the left")
            tool("unstack", "rectangle.split.2x1", "Unstack", hint: "Move this window into its own column")
            let tabs = strip.focusedColumn?.kind == "tabs"
            tool("tabbeddisplay", "macwindow.on.rectangle", tabs ? "Split" : "Tabs", hint: tabs ? "Show as stack" : "Show stacked windows as tabs")
            tool("manage", "square.on.square", strip.isFloating ? "Tile" : "Float", hint: strip.isFloating ? "Return window to the strip" : "Keep this window outside the strip")
            Menu {
                Button(m.focusBackup == nil ? "Enter Focus Mode" : "Exit Focus Mode") { perform("zen") }
                Button("Add to Scratchpad") { perform("stash") }
                Button("Open Scratchpad") { dismiss(); m.show?(.spaces) }
                Divider()
                Button("Swap Left") { perform("swap west") }.disabled(!strip.allows("swap west"))
                Button("Swap Right") { perform("swap east") }.disabled(!strip.allows("swap east"))
                Button("Match All Widths") { perform("balance") }.disabled(!strip.allows("balance"))
                if m.running {
                    Divider()
                    Button("Move to Next Display") { perform("nextdisplay") }
                        .disabled(NSScreen.screens.count < 2 || !strip.allows("nextdisplay"))
                }
            } label: {
                Image(systemName: "ellipsis.circle").font(.system(size: 15)).frame(width: 28, height: 30)
            }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                .help("More window actions").accessibilityLabel("More window actions")
        }.frame(height: 32)
    }

    func tool(_ id: String, _ icon: String, _ title: String, hint: String) -> some View {
        Button { perform(id) } label: {
            HStack(spacing: compact ? 3 : 5) {
                Image(systemName: icon).font(.system(size: compact ? 11 : 13))
                Text(title).font(.system(size: compact ? 11 : 12, weight: .medium)).lineLimit(1)
            }
            .padding(.horizontal, compact ? 2 : 8)
            .frame(maxWidth: compact ? .infinity : nil).frame(height: 30)
        }.fixedSize(horizontal: !compact, vertical: false).buttonStyle(PressStyle()).disabled(!m.strip.allows(id))
            .help(m.hint(id, hint)).accessibilityHint(hint)
    }
}

struct QuickPanel: View {
    @EnvironmentObject var m: Model
    @Environment(\.colorScheme) var scheme
    var maxHeight: CGFloat = 600
    let dismiss: () -> Void

    var body: some View {
        ViewThatFits(in: .vertical) {
            contents.fixedSize(horizontal: false, vertical: true)
            ScrollView { contents }.frame(height: maxHeight)
        }
        .frame(width: Metrics.menuWidth)
        .frame(maxHeight: maxHeight)
        .fixedSize(horizontal: false, vertical: true)
        .background(scheme == .dark ? Color(hex: 0x252527) : Color(hex: 0xFAFAFC))
        .tint(Color.brand(scheme))
    }

    var contents: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 9) {
                Mark().frame(width: 40, height: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Bowtie").font(.system(size: 15, weight: .semibold))
                    HStack(spacing: 5) {
                        StatusDot()
                        Text(m.status).font(.callout).foregroundStyle(Color.detail)
                    }
                }
                Spacer()
                if m.trusted {
                    Button(m.running ? "Stop Bowtie" : "Start Bowtie") { m.toggle() }
                        .actionStyle(prominent: !m.running).disabled(m.busy)
                        .help(m.running ? "Stop tiling and restore window positions" : "Arrange windows on your desktop")
                } else {
                    Button("Allow Access…") { dismiss(); m.requestAccess() }.actionStyle(prominent: true)
                }
            }
            if m.error != nil { ErrorMessage() }
            Divider()
            if m.busy {
                ProgressView().controlSize(.small).frame(maxWidth: .infinity, minHeight: 44)
            } else if m.running {
                if !m.live.windows.isEmpty {
                    controls
                } else {
                    VStack(spacing: 8) {
                        Image(nsImage: Icons.image("com.apple.finder")).resizable().frame(width: 44, height: 44)
                        Text("No windows on this desktop").font(.headline)
                        Button("Open Finder") { dismiss(); m.openFinder() }.actionStyle()
                    }.frame(maxWidth: .infinity).padding(.vertical, 6)
                }
            } else {
                Text(m.trusted ? "Start Bowtie to arrange your windows, or try a layout in the playground." :
                        "Allow Accessibility to arrange your windows. You can try the playground without access.")
                    .foregroundStyle(Color.detail).fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            HStack(spacing: 5) {
                Button { dismiss(); m.show?(.workspace) } label: {
                    Label(m.running ? "Open Workspace" : "Open Playground", systemImage: "rectangle.split.2x1")
                        .fontWeight(.medium).padding(.horizontal, 5).frame(height: 30)
                }.buttonStyle(PressStyle())
                Spacer()
                Button { dismiss(); m.show?(.general) } label: {
                    Image(systemName: "gearshape").frame(width: 30, height: 30)
                }.buttonStyle(PressStyle()).help("Settings   ⌘,").accessibilityLabel("Settings")
                Menu {
                    Button("Command Palette") { dismiss(); m.run("palette") }
                    Button("Overview") { dismiss(); m.run("overview") }
                    Button("Layout Builder") { dismiss(); m.show?(.builder) }
                    Menu("Workspaces") {
                        Button("Manage Workspaces…") { dismiss(); m.show?(.spaces) }
                        ForEach(m.prefs.spaces.filter { $0.sample != m.running }) { space in
                            Button(space.name) { dismiss(); m.restoreSpace(space) }
                        }
                    }
                    Divider()
                    Button("Keyboard Shortcuts") { dismiss(); m.show?(.shortcuts) }
                    Button("Mac Setup") { dismiss(); m.show?(.setup) }
                    Button("About Bowtie") { dismiss(); m.show?(.about) }
                    Divider()
                    Button("Quit Bowtie") { NSApp.terminate(nil) }.keyboardShortcut("q")
                } label: {
                    Image(systemName: "ellipsis").frame(width: 28, height: 30)
                }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                    .help("More options and Quit").accessibilityLabel("More options and Quit")
            }
        }.padding(Metrics.menuInset).frame(width: Metrics.menuWidth)
    }

    @ViewBuilder private var controls: some View {
        let strip = m.live
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Heading(strip.focusedWindow?.app_name ?? "Select a window").lineLimit(1)
                Text(strip.position).font(.callout).foregroundStyle(Color.detail).fixedSize()
                Spacer(minLength: 0)
                HistoryButtons(compact: true)
            }
            Switcher(capacity: 7, compact: true, dismiss: dismiss)
                .padding(.vertical, 4)
                .background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 14))
        }
        if strip.isFloating {
            Button("Tile Window") { m.run("manage"); dismiss() }.actionStyle(prominent: true)
                .frame(maxWidth: .infinity)
        } else {
            if strip.tiles.count > 1 {
                Heading("Layouts")
                LayoutPicker(small: true, dismiss: dismiss)
            } else {
                Text("Open a second window to use layouts.").font(.callout).foregroundStyle(Color.detail)
            }
            Heading("Column Width")
            WidthPicker(small: true, dismiss: dismiss)
            WindowTools(compact: true, dismiss: dismiss)
        }
    }
}
