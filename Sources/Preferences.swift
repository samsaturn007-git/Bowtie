import SwiftUI
import UniformTypeIdentifiers

private struct AppearancePicker: View {
    @Binding var selection: Int
    @Environment(\.colorScheme) var scheme
    private let names = ["System", "Light", "Dark"]

    var body: some View {
        HStack(spacing: 12) {
            ForEach(names.indices, id: \.self) { index in
                let selected = selection == index
                Button { selection = index } label: {
                    VStack(spacing: 6) {
                        DesktopBackdrop()
                            .environment(\.colorScheme, .light)
                            .frame(width: 70, height: 44)
                            .overlay(alignment: .bottom) {
                                HStack(spacing: 0) {
                                    if index != 2 { sample(dark: false) }
                                    if index != 1 { sample(dark: true) }
                                }
                                .frame(width: 54, height: 36)
                                .clipShape(UnevenRoundedRectangle(topLeadingRadius: 5, topTrailingRadius: 5))
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .overlay {
                                if selected {
                                    RoundedRectangle(cornerRadius: 10).inset(by: -2)
                                        .stroke(Color.brand(scheme), lineWidth: 2)
                                }
                            }
                        Text(names[index]).font(.callout.weight(selected ? .semibold : .regular))
                    }.padding(3)
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(names[index] + " appearance")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    private func sample(dark: Bool) -> some View {
        VStack(spacing: 0) {
            (dark ? Color(hex: 0x49494B) : Color(hex: 0xE4E6ED)).frame(height: 10)
            (dark ? Color(hex: 0x242426) : Color.white)
        }
    }
}

struct General: View {
    @EnvironmentObject var m: Model
    var body: some View {
        Heading("Startup & Appearance")
        Card {
            Line("Open at login","Bowtie resumes tiling if it was running when you quit.") {
                Toggle("Open at login",isOn:Binding(get:{m.login},set:m.setLogin)).labelsHidden()
            }
            Divider()
            Line("Appearance") {
                AppearancePicker(selection: $m.prefs.appearance)
            }
        }
        Heading("Window Layout")
        Card {
            Line("New column width") {
                Picker("New column width",selection:$m.prefs.width) {
                    ForEach(widths.indices,id:\.self) { i in Text(widthNames[i]).tag(i) }
                }.labelsHidden().pickerStyle(.segmented).frame(width:244).disabled(m.prefs.customWidth != nil)
            }
            Divider()
            Line("Custom default width") {
                if let percent = m.prefs.customWidth {
                    Stepper("\(percent)%",value:Binding(get:{ percent },set:{ m.prefs.customWidth = $0 }),in:10...100)
                }
                Toggle("Custom width",isOn:Binding(get:{ m.prefs.customWidth != nil },set:{
                    m.prefs.customWidth = $0 ? Int((m.prefs.defaultWidth*100).rounded()) : nil
                })).labelsHidden()
            }
            Divider()
            Line("Show column position in menu bar") { Toggle("Position",isOn:$m.prefs.indicator).labelsHidden() }
            Divider()
            Line("Window gap","Applies to newly managed windows.") {
                Slider(value:$m.prefs.gap,in:0...36,step:2).frame(width:192).accessibilityLabel("Window gap")
                Text("\(Int(m.prefs.gap)) pt").monospacedDigit().frame(width:40, alignment: .trailing)
            }
            Divider()
            Line("Screen margins") {
                Slider(value:$m.prefs.margin,in:0...48,step:1).frame(width:192).accessibilityLabel("Screen margins")
                Text("\(Int(m.prefs.margin)) pt").monospacedDigit().frame(width:40, alignment: .trailing)
            }
            Divider()
            Line("Center focused column") { Toggle("Center focused column",isOn:$m.prefs.center).labelsHidden() }
            Divider()
            Line("Highlight focused window") { Toggle("Highlight focused window",isOn:$m.prefs.border).labelsHidden() }
            Divider()
            if m.prefs.border {
                Line("Border color and thickness") {
                    ForEach(["#527AFF","#25B876","#FF9635","#D35CF6","#EF466C"],id:\.self) { hex in
                        Button { m.prefs.borderColor = hex } label: {
                            Circle().fill(Color(hex:Int(hex.dropFirst(),radix:16)!)).frame(width:21,height:21)
                                .overlay { if hex == m.prefs.borderColor { Image(systemName:"checkmark").foregroundStyle(.white) } }
                        }.buttonStyle(.plain).accessibilityLabel(hex)
                    }
                    Stepper("\(m.prefs.borderWidth,specifier:"%.1f") pt",value:$m.prefs.borderWidth,in:1...6,step:0.5)
                }
                Divider()
            }
            Line("Animate windows", "Drag right for faster movement. Reduce Motion turns animations off.") {
                Slider(value:$m.prefs.speed,in:8...24,step:1).frame(width:179).accessibilityLabel("Animation speed").disabled(!m.prefs.animate)
                Toggle("Animate windows",isOn:$m.prefs.animate).labelsHidden()
            }
        }
        Heading("Focus & Displays")
        Card {
            Line("Focus follows pointer") { Toggle("Focus follows pointer",isOn:$m.prefs.follow).labelsHidden() }
            Divider()
            Line("Move pointer with keyboard focus") { Toggle("Move pointer with keyboard focus",isOn:$m.prefs.warp).labelsHidden() }
            Divider()
            Line("Remember display arrangements","Recover each layout when a display reconnects.") { Toggle("Remember display arrangements",isOn:$m.prefs.remember).labelsHidden() }
            Divider()
            Line("Resume previous layout","Match windows when Bowtie starts. Session data stays on this Mac.") { Toggle("Resume previous layout",isOn:$m.prefs.restore).labelsHidden() }
        }
        Heading("Settings & Updates")
        Card {
            Line("Back up settings","Includes rules, shortcuts, layouts and saved workspaces.") {
                Button("Import…") { m.importFile(layout:false) }.actionStyle()
                Button("Export…") { m.exportFile(layout:false) }.actionStyle()
            }
            Divider()
            Line("Automatic updates","Check GitHub and download signed updates to install on quit.") {
                Button("Check Now…") { m.updateCheck?() }.actionStyle()
                Toggle("Automatic updates",isOn:Binding(get:{ m.autoUpdate },set:{ m.updatePolicy?($0) })).labelsHidden()
            }
        }
    }
}
struct Gestures: View {
    @EnvironmentObject var m: Model
    var body: some View {
        Heading("Trackpad & Mouse")
        Card {
            Line("Two-finger scroll","Hold the modifier and scroll sideways. Mouse wheels work too.") {
                Picker("Scroll modifier",selection:$m.prefs.scrollKey) {
                    Text("Option").tag("alt")
                    Text("Control").tag("ctrl")
                    Text("Command").tag("cmd")
                    Text("Control–Option").tag("ctrl + alt")
                }.labelsHidden().frame(width:155)
            }
            Divider()
            Line("Finger swipe","Move the strip without holding Option.") {
                Picker("Finger swipe",selection:$m.prefs.fingers) {
                    Text("Off").tag(0); Text("3 fingers").tag(3); Text("4 fingers").tag(4)
                }.labelsHidden().pickerStyle(.segmented).frame(width:244)
            }
            Divider()
            Line("Swipe up for overview","Use a different finger count from the horizontal swipe.") {
                Picker("Overview swipe",selection:$m.prefs.overviewFingers) {
                    Text("Off").tag(0)
                    Text("3 fingers").tag(3).disabled(m.prefs.fingers == 3)
                    Text("4 fingers").tag(4).disabled(m.prefs.fingers == 4)
                }.labelsHidden().pickerStyle(.segmented).frame(width:244)
                    .onChange(of:m.prefs.fingers) { if m.prefs.fingers == m.prefs.overviewFingers { m.prefs.overviewFingers = 0 } }
            }
            Divider()
            Line("Natural finger direction") { Toggle("Natural finger direction",isOn:$m.prefs.natural).labelsHidden() }
            Divider()
            Line("One column at a time","Step between columns instead of scrolling freely.") { Toggle("One column at a time",isOn:$m.prefs.paging).labelsHidden() }
            if m.prefs.paging {
                Divider()
                Line("Swipe distance per column") {
                    Stepper("\(m.prefs.pageDistance,specifier:"%.1f") cm",value:$m.prefs.pageDistance,in:0.5...6,step:0.5)
                }
                Divider()
                Line("Haptic feedback on finger swipes") { Toggle("Haptic feedback on finger swipes",isOn:$m.prefs.haptic).labelsHidden() }
            }
        }
        if m.prefs.fingers > 0 || m.prefs.overviewFingers > 0 { GestureAdvice() }
        Heading("Motion")
        Card {
            Line("Sensitivity") {
                Slider(value:$m.prefs.sensitivity,in:0.1...2,step:0.05).frame(width:192).accessibilityLabel("Sensitivity")
                Text(m.prefs.sensitivity,format:.number.precision(.fractionLength(2))).monospacedDigit().frame(width:40, alignment: .trailing)
            }
            Divider()
            Line("Deceleration","Higher values stop the strip sooner.") { Slider(value:$m.prefs.brake,in:1...10,step:0.5).frame(width:192).accessibilityLabel("Deceleration")
                Text(m.prefs.brake, format: .number.precision(.fractionLength(1))).monospacedDigit().frame(width:40, alignment: .trailing)
            }
            Divider()
            Line("Scroll past edges","Leave space beside the first and last columns.") { Toggle("Scroll past edges",isOn:$m.prefs.continuous).labelsHidden() }
        }
        Button("Reset Gestures") {
            let d = Settings()
            m.prefs.overviewFingers = 0; m.prefs.scrollKey = d.scrollKey; m.prefs.pageDistance = d.pageDistance
            m.prefs.fingers = 0; m.prefs.sensitivity = d.sensitivity; m.prefs.brake = d.brake
            m.prefs.paging = false; m.prefs.natural = true; m.prefs.continuous = false; m.prefs.haptic = true
        }.actionStyle()
    }
}
struct GestureAdvice: View {
    @EnvironmentObject var m: Model
    var dragging: Bool {
        ["com.apple.AppleMultitouchTrackpad","com.apple.driver.AppleBluetoothMultitouch.trackpad"].contains {
            UserDefaults.standard.persistentDomain(forName:$0)?["TrackpadThreeFingerDrag"] as? Bool == true
        }
    }
    var body: some View {
        Card {
            Line("Trackpad gestures", "Free up the matching swipe in More Gestures if macOS switches Spaces instead.") {
                Button("Trackpad…") { m.settingsPane("com.apple.Trackpad-Settings.extension") }.actionStyle()
            }
            if m.prefs.fingers == 3 || dragging && m.prefs.fingers == 0 {
                Divider()
                Line(dragging ? "Three Finger Drag detected" : "Three Finger Drag", "Choose a different drag style before using a three-finger swipe.") {
                    Button("Pointer Control…") { m.settingsPane("com.apple.preference.universalaccess?Mouse") }.actionStyle()
                }
            }
        }
    }
}
struct Shortcuts: View {
    @EnvironmentObject var m: Model
    @LocalState private var query = ""
    @LocalState private var confirm = false
    @LocalState private var filter = ShortcutFilter.all

    private enum ShortcutFilter: String, CaseIterable {
        case all = "All", changed = "Modified", unassigned = "Unassigned", conflicts = "Conflicts"
    }

    private func matches(_ action: Action) -> Bool {
        guard query.isEmpty || action.name.localizedCaseInsensitiveContains(query)
            || action.section.localizedCaseInsensitiveContains(query)
            || action.chord?.text.localizedCaseInsensitiveContains(query) == true else { return false }
        switch filter {
        case .all: return true
        case .changed: return m.prefs.isModified(action.id)
        case .unassigned: return action.chord == nil
        case .conflicts: return m.conflicts.contains(action.id)
        }
    }

    var body: some View {
        Card {
            Line("Shortcut style","Individual recordings override this style.") {
                Picker("Shortcut style",selection:$m.prefs.style) {
                    Text("⌃⌥ Arrows").tag(0); Text("⌃⌥ Vim").tag(1); Text("⌥").tag(2); Text("⌘⌥").tag(3)
                }.labelsHidden().pickerStyle(.segmented).frame(width:244)
            }
            Divider()
            HStack(spacing: 12) {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Find an action or shortcut", text: $query).textFieldStyle(.plain)
                    if !query.isEmpty {
                        Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }
                            .buttonStyle(.plain).accessibilityLabel("Clear search")
                    }
                }.padding(.horizontal, 10).frame(height: 30)
                    .background(.primary.opacity(0.055), in: Capsule())
                Picker("Show shortcuts", selection: $filter) {
                    ForEach(ShortcutFilter.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.labelsHidden().frame(width: 128)
                Button("Reset All…") { confirm = true }.actionStyle()
            }.padding(.vertical, 12)
        }.onChange(of: filter) { m.recording = nil }
        .onChange(of: query) { m.recording = nil }
        .onChange(of: m.prefs.style) { m.recording = nil }
        .alert("Reset every shortcut?",isPresented:$confirm) {
            Button("Reset",role:.destructive) { m.recording = nil; m.prefs.custom = [:]; m.prefs.disabled = []; m.prefs.style = 0; filter = .all }
            Button("Cancel",role:.cancel) {}
        }
        Text("Click a shortcut to record. Press Escape to cancel or Delete to clear it.").font(.callout).foregroundStyle(.secondary)
        if m.prefs.style == 2 {
            Label("Option–Arrow replaces word navigation while Bowtie is running.", systemImage: "info.circle")
                .font(.callout).foregroundStyle(.secondary)
        }
        if !m.conflicts.isEmpty { Label("Some shortcuts couldn’t register. Choose new keys for the highlighted rows.",systemImage:"exclamationmark.triangle").foregroundStyle(.orange) }
        let actions = m.prefs.actions.filter(matches)
        let sections = actions.reduce(into:[String]()) { if !$0.contains($1.section) { $0.append($1.section) } }
        if sections.isEmpty {
            if !query.isEmpty { ContentUnavailableView.search(text: query) }
            else {
                ContentUnavailableView(filter == .conflicts ? "No conflicts" : "No matching shortcuts",
                                       systemImage: filter == .conflicts ? "checkmark.circle" : "keyboard")
            }
        }
        ForEach(sections,id:\.self) { section in
            Heading(section)
            let group = actions.filter { $0.section == section }
            Card {
                ForEach(group) { a in
                    if a.id != group.first?.id { Divider() }
                    BindingRow(action:a)
                }
            }
        }
    }
}
struct BindingRow: View {
    @EnvironmentObject var m: Model
    let action: Action
    var body: some View {
        let active = m.recording == action.id
        HStack {
            if m.conflicts.contains(action.id) { Image(systemName:"exclamationmark.triangle.fill").foregroundStyle(.orange) }
            Text(action.name)
            Spacer()
            if active, let message = m.recordError { Text(message).font(.caption).foregroundStyle(.orange) }
            if m.prefs.isModified(action.id) && !active {
                Button { m.restoreShortcut(action.id) } label: {
                    Image(systemName: "arrow.counterclockwise").foregroundStyle(.secondary)
                }.buttonStyle(.plain).help("Restore default shortcut").accessibilityLabel("Restore " + action.name)
            }
            Button { m.recordError = nil; m.recording = active ? nil : action.id } label: {
                Text(active ? "Press keys…" : action.chord?.text ?? "Record")
                    .font(.system(size: 12.5, weight: .medium)).tracking(0.7)
                    .foregroundStyle(active ? Color.white : .primary)
                    .frame(minWidth: 84, minHeight: 25)
                    .background(active ? Color.selection : Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 7))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(.primary.opacity(0.1)))
            }.buttonStyle(PressStyle(radius: 7)).accessibilityLabel("Record " + action.name).accessibilityValue(active ? "Recording" : action.chord?.text ?? "Unassigned")
            Button { m.clear(action.id) } label: { Image(systemName:"xmark.circle").foregroundStyle(.secondary) }.buttonStyle(.plain).help("Clear shortcut").accessibilityLabel("Clear " + action.name).disabled(action.chord == nil && !active)
        }.padding(.vertical, 8)
    }
}
struct Rules: View {
    let height: CGFloat
    @EnvironmentObject var m: Model
    func add() {
        let picker = NSOpenPanel()
        picker.directoryURL = URL(fileURLWithPath:"/Applications")
        picker.allowedContentTypes = [.applicationBundle]
        picker.allowsMultipleSelection = true
        picker.prompt = "Add apps"
        guard picker.runModal() == .OK else { return }
        var skipped = [String]()
        for url in picker.urls {
            if let id = Bundle(url:url)?.bundleIdentifier, id != Bundle.main.bundleIdentifier, !m.prefs.rules.contains(where: { $0.id == id }) {
                m.prefs.rules.append(Rule(id:id,name:url.deletingPathExtension().lastPathComponent))
            } else { skipped.append(url.deletingPathExtension().lastPathComponent) }
        }
        m.error = skipped.isEmpty ? nil : "Skipped duplicate or unsupported apps: " + skipped.joined(separator: ", ")
    }
    var body: some View {
        if m.prefs.rules.isEmpty {
            VStack(spacing: 10) {
                HStack(spacing: -8) {
                    ForEach(Strip.samples.prefix(3)) { tile in
                        Image(nsImage: Icons.image(tile.bundle_id)).resizable().frame(width: 70, height: 70)
                            .rotationEffect(.degrees(Double(tile.id - 2) * 10))
                            .offset(y: tile.id == 2 ? -7 : 0)
                    }
                }.padding(.bottom, 8).accessibilityHidden(true)
                Text("No App Rules").font(.title2.bold())
                Text("All apps use your general settings. Add a rule to set an app’s starting width or keep its windows floating.")
                    .foregroundStyle(.secondary).multilineTextAlignment(.center)
                    .frame(maxWidth: 324).fixedSize(horizontal: false, vertical: true)
                addButton.controlSize(.large).padding(.top, 8)
            }.frame(maxWidth: .infinity, minHeight: max(300, height - 96))
        } else {
            HStack {
                Text("Rules apply when a window joins Bowtie.").foregroundStyle(.secondary)
                Spacer()
                Button("Apply Rules Now") { m.run("rules") }.actionStyle(prominent:true)
            }
            ruleList
        }
    }

    private var ruleList: some View {
        Card {
            ForEach($m.prefs.rules) { $rule in
                HStack(spacing:12) {
                    Image(nsImage:Icons.image(rule.id)).resizable().frame(width:30,height:30)
                    Text(rule.name).lineLimit(1).truncationMode(.middle).help(rule.id)
                    Spacer()
                    Picker("Window rule for " + rule.name,selection:$rule.treatment) {
                        Text("Always float").tag(-1)
                        Text("Custom width").tag(6)
                        ForEach(widthNames.indices,id:\.self) { i in Text(widthNames[i]+" width").tag(i) }
                    }.labelsHidden().frame(width:150)
                    Button { let id = rule.id; m.prefs.rules.removeAll { $0.id == id } } label: { Image(systemName:"minus.circle") }.buttonStyle(.plain).accessibilityLabel("Remove rule for " + rule.name)
                }.padding(.vertical, 12)
                HStack {
                    TextField("Title contains (optional)",text:Binding(get:{ rule.title ?? "" },set:{ rule.title = String($0.prefix(256)) }))
                    if rule.treatment == 6 {
                        Stepper("\(rule.percent ?? 50)%",value:Binding(get:{ rule.percent ?? 50 },set:{ rule.percent = $0 }),in:10...100)
                            .fixedSize()
                    }
                    Toggle("Open in background",isOn:Binding(get:{ rule.background ?? false },set:{ rule.background = $0 })).toggleStyle(.checkbox)
                }.padding(.bottom,12)
                Divider()
            }
            addButton.padding(.vertical, 12)
        }
    }

    private var addButton: some View {
        HStack {
            Button(action: add) { Label("Add Application…", systemImage: "plus") }.actionStyle(prominent: true)
            if m.running {
                let apps = m.live.windows.reduce(into: [Tile]()) { list, tile in
                    guard !tile.bundle_id.isEmpty, tile.bundle_id != Bundle.main.bundleIdentifier,
                          !list.contains(where: { $0.bundle_id == tile.bundle_id }),
                          !m.prefs.rules.contains(where: { $0.id == tile.bundle_id }) else { return }
                    list.append(tile)
                }
                if !apps.isEmpty {
                    Menu("Add Open App") {
                        ForEach(apps) { app in
                            Button(app.app_name) {
                                m.prefs.rules.append(Rule(id: app.bundle_id, name: app.app_name))
                            }
                        }
                    }.fixedSize()
                }
            }
        }
    }
}
struct Setup: View {
    @EnvironmentObject var m: Model
    var body: some View {
        Heading("Window Access")
        Card {
            Line(m.trusted ? "Accessibility allowed" : "Allow Bowtie to control windows",
                 m.trusted ? "Bowtie can move and resize windows on this Mac." : "Enable Bowtie under Privacy & Security → Accessibility or Device Control and Data Access. Return here and start Bowtie.") {
                Button(m.trusted ? (m.running ? "Stop Bowtie" : "Start Bowtie") : "Allow Access…") { m.toggle() }.actionStyle(prominent: !m.running).disabled(m.busy)
            }
            Divider()
            if !m.trusted {
                Line("Already enabled?", "After an update, remove the old Bowtie entry in System Settings, then add this copy and enable it.") {
                    Button("Show in Finder") {
                        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
                    }.actionStyle()
                }
                Divider()
            }
            Line("Stage Manager","Turn it off and quit other tiling apps to avoid competing window moves.") {
                Button("Desktop & Dock…") { m.settingsPane("com.apple.Desktop-Settings.extension") }.actionStyle()
            }
        }
        Heading("Displays")
        Card {
            ForEach(NSScreen.screens,id:\.self) { screen in
                Line(screen.localizedName,"\(Int(screen.frame.width)) × \(Int(screen.frame.height)) points") { Image(systemName:"display").font(.title2) }
                Divider()
            }
            Line("Use separate Spaces","Each display gets its own strip. Use Move to next display in Shortcuts to send the focused window.") {
                Button("Displays…") { m.settingsPane("com.apple.Displays-Settings.extension") }.actionStyle()
            }
        }
        Heading("Gesture Compatibility")
        GestureAdvice()
        Heading("Troubleshooting")
        Card {
            Line("Diagnostics","This report excludes window titles and document paths.") {
                Button("Copy Report") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(m.diagnosticReport,forType:.string)
                }.actionStyle()
            }
            Text(m.diagnosticReport).font(.system(.callout,design:.monospaced)).textSelection(.enabled)
                .frame(maxWidth:.infinity,alignment:.leading).padding(.bottom,12)
            Divider()
            Line("Engine log","The previous session is kept in previous.log.") {
                Button("Open Log") { NSWorkspace.shared.open(Engine.log) }.actionStyle().disabled(!FileManager.default.fileExists(atPath:Engine.log.path))
            }
        }
    }
}
struct About: View {
    var body: some View {
        VStack(spacing:6) {
            Mark().frame(width:105,height:105)
            Text("Bowtie").font(.system(size:28,weight:.bold,design:.default))
            Text("Version \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Dev") · Apple silicon").foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity).padding(.vertical, 27)
        Card {
            Line("Local by design","Bowtie keeps settings on this Mac. No sign-in, subscription or analytics.") { Image(systemName:"lock.shield") }
            Divider()
            Line("Window engine","Built with Paneru, released under the MIT License.") {
                Button("Notices") { NSWorkspace.shared.open(Bundle.main.resourceURL!.appendingPathComponent("Paneru.txt")) }.actionStyle()
            }
            Divider()
            Line("Automation","Use bowtie:// URLs or the bundled bowtiectl tool. See the guide for examples.") {
                Button("Open Guide") { NSWorkspace.shared.open(Bundle.main.resourceURL!.appendingPathComponent("Guide.txt")) }.actionStyle()
            }
        }
    }
}
