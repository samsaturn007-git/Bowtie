import SwiftUI
import UniformTypeIdentifiers

extension Settings {
    var focusColor: Color {
        border ? Color(hex:Int(borderColor.dropFirst(),radix:16) ?? 0x527AFF) : .white
    }
}

struct WidthField: View {
    @EnvironmentObject var m: Model
    @LocalState private var text = ""
    @FocusState private var editing: Bool
    var body: some View {
        let width = Int(((m.strip.focusedColumn?.width_ratio ?? 0)*100).rounded())
        HStack(spacing:3) {
            TextField("\(width)",text:$text)
                .frame(width:42).multilineTextAlignment(.trailing).focused($editing)
                .accessibilityLabel("Custom width percentage")
                .onSubmit {
                    guard let n = Int(text), (10...100).contains(n) else {
                        m.error = "Enter a percentage from 10 to 100."
                        return
                    }
                    m.run("width \(Double(n)/100)")
                    text = ""
                    editing = false
                }
                .onChange(of:editing) { if !editing { text = "" } }
            Text("%").foregroundStyle(.secondary)
        }.help("Type 10–100 and press Return").disabled(m.strip.index == nil)
    }
}

struct StackDrop: ViewModifier {
    @EnvironmentObject var m: Model
    let tile: Tile
    let floating: Bool
    @LocalState private var target = false
    func body(content: Content) -> some View {
        if floating { content }
        else {
            content.contentShape(Rectangle())
                .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(target ? Color.selection : .clear,lineWidth:4))
                .draggable("bowtie-window-\(tile.id)")
                .dropDestination(for:String.self) { values,_ in
                    guard let value = values.first, value.hasPrefix("bowtie-window-"),
                          let source = Int(value.dropFirst("bowtie-window-".count)), source != tile.id,
                          m.strip.tiles.contains(where:{ $0.id == source }) else { return false }
                    m.edit { try $0.drop(source,onto:tile.id) }
                    return true
                } isTargeted: { target = $0 }
        }
    }
}

struct CommandPalette: View {
    @EnvironmentObject var m: Model
    @LocalState private var query = ""
    @LocalState private var index = 0
    @FocusState private var focused: Bool

    private struct Entry: Identifiable {
        let id: String
        let name: String
        let detail: String
        let icon: String
        let run: ()->Void
    }
    private var entries: [Entry] {
        var choices = [Entry]()
        let percent = query.trimmingCharacters(in:.whitespacesAndNewlines).replacingOccurrences(of:"%",with:"")
        if let n = Int(percent), (10...100).contains(n) {
            choices.append(Entry(id:"percent",name:"Set width to \(n)%",detail:"Width",icon:"arrow.left.and.right") {
                m.run("width \(Double(n)/100)")
            })
        }
        for space in m.prefs.spaces where space.sample != m.running {
            choices.append(Entry(id:space.shortcut,name:space.name,detail:"Workspace",icon:"square.stack") { m.restoreSpace(space) })
        }
        for layout in m.prefs.layouts {
            choices.append(Entry(id:"design "+layout.name,name:layout.name,detail:"My layouts",icon:"rectangle.3.group") {
                m.edit { try layout.apply(to:&$0) }
            })
        }
        for window in m.strip.windows {
            choices.append(Entry(id:"tile \(window.id)",name:m.strip.switcherLabel(for:window),detail:"Focus window",icon:"macwindow") {
                m.select(window.id)
            })
        }
        for action in m.prefs.actions where !action.id.contains("/") && action.section != "Saved workspaces" && action.id != "palette" {
            if !m.running && ["nextdisplay","nextdisplaysend","stop","center","vertical resize","raise floating","consume","equalize"].contains(action.id) { continue }
            choices.append(Entry(id:action.id,name:action.name,detail:action.chord?.text ?? action.section,icon:"command") {
                m.run(action.command)
            })
        }
        for page in Page.allCases {
            choices.append(Entry(id:"page "+page.rawValue,name:page.rawValue,detail:"Go to",icon:page.icon) { m.page = page })
        }
        return choices.filter { row in
            row.id == "percent" || query.split(separator:" ").allSatisfy {
                (row.name + " " + row.detail + " " + row.id).localizedCaseInsensitiveContains(String($0))
            }
        }
    }

    private func choose(_ row: Entry) {
        m.overlay = nil
        row.run()
    }

    var body: some View {
        let rows = entries
        VStack(spacing:0) {
            HStack {
                Image(systemName:"magnifyingglass")
                TextField("Search commands, windows or workspaces",text:$query)
                    .textFieldStyle(.plain).font(.title3).focused($focused)
                    .onChange(of:query) { index = 0 }
                    .onSubmit { if rows.indices.contains(index) { choose(rows[index]) } }
                Button("Esc") { m.overlay = nil }.controlSize(.small)
            }.padding(16)
            Divider()
            ScrollViewReader { scroll in
                ScrollView {
                    LazyVStack(spacing:2) {
                        if rows.isEmpty { ContentUnavailableView.search(text:query) }
                        ForEach(Array(rows.enumerated()),id:\.element.id) { i,row in
                            Button { choose(row) } label: {
                                HStack(spacing:10) {
                                    Image(systemName:row.icon).frame(width:22)
                                    Text(row.name).lineLimit(1)
                                    Spacer()
                                    Text(row.detail).font(.callout)
                                }.padding(.horizontal,12).frame(height:36)
                                    .foregroundStyle(index == i ? .white : Color.primary)
                                    .background(index == i ? Color.selection : .clear,in:RoundedRectangle(cornerRadius:8))
                                    .contentShape(Rectangle())
                            }.buttonStyle(.plain).id(i)
                        }
                    }.padding(8)
                }.frame(height:320)
                .onChange(of:index) { scroll.scrollTo(index) }
                .onChange(of:query) { scroll.scrollTo(0,anchor:.top) }
            }
            Divider()
            Text("↑ ↓  Select       ↩  Run       Type a percentage to resize")
                .foregroundStyle(.secondary).font(.callout).padding(11)
        }.frame(width:520).background(.regularMaterial,in:RoundedRectangle(cornerRadius:18)).shadow(radius:25)
            .onAppear {
                focused = true
                m.paletteMove = { delta in
                    let count = entries.count
                    if count > 0 { index = (index + delta + count) % count }
                }
            }.onDisappear { m.paletteMove = nil }
    }
}

struct SampleOverview: View {
    @EnvironmentObject var m: Model
    @LocalState private var query = ""
    @FocusState private var focused: Bool
    var body: some View {
        let tiles = m.strip.windows.filter { query.isEmpty || $0.label.localizedCaseInsensitiveContains(query) }
        VStack(spacing:14) {
            HStack {
                Text("Overview").font(.title2.bold())
                Spacer()
                TextField("Find a window",text:$query).frame(width:180).focused($focused)
                    .onSubmit { if let first = tiles.first { choose(first.id) } }
                Button("Done") { m.overlay = nil }
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:14),count:3),spacing:14) {
                ForEach(tiles) { tile in
                    let floating = m.strip.floating.contains(tile)
                    Button { choose(tile.id) } label: {
                        MiniWindow(tile:tile,focused:tile.id == m.strip.focus,sample:true,floating:floating)
                            .frame(height:160)
                    }.buttonStyle(.plain).modifier(StackDrop(tile:tile,floating:floating))
                }
            }
            if tiles.isEmpty { Text("No matching windows").padding(24) }
            Text("Select a window to focus it. Drag one onto another to stack them.").font(.callout)
        }.padding(22).frame(width:740).background(.regularMaterial,in:RoundedRectangle(cornerRadius:22))
            .onAppear { focused = true }
    }
    func choose(_ id: Int) { m.overlay = nil; m.select(id) }
}

struct SpacesView: View {
    @EnvironmentObject var m: Model
    @LocalState private var name = ""
    @LocalState private var profile = false
    @LocalState private var deleting: SavedSpace?
    var body: some View {
        if let saved = m.recovery {
            Heading("Recovery")
            Card {
                Line("Restore the last session","\(saved.windows.count) windows · \(saved.desks.count) displays") {
                    Button("Discard") { m.discardRecovery() }.actionStyle()
                    Button("Recover") { m.restoreSpace(saved) }.actionStyle(prominent:true).disabled(!m.running)
                }
            }
        }
        Heading("Save Current Arrangement")
        Card {
            VStack(alignment:.leading,spacing:10) {
                HStack {
                    TextField("Workspace name",text:$name).onSubmit { save() }
                    if m.running {
                        Toggle("All displays",isOn:$profile).toggleStyle(.checkbox)
                    }
                    Button("Save") { save() }.actionStyle(prominent:true).disabled(!name.usableName || m.busy)
                }
                Text(m.running ? "Save window groups, widths, floating positions and focus. All displays creates a workstation profile." :
                        "Playground workspaces use the sample apps. Start Bowtie to save real windows and display profiles.")
                    .font(.callout).foregroundStyle(Color.detail).fixedSize(horizontal:false,vertical:true)
            }.padding(.vertical,14)
        }
        HStack {
            Heading("Saved Workspaces")
            Spacer()
            if m.switchPending { ProgressView().controlSize(.small); Text("Restoring…") }
            Button("Assign Shortcuts") { m.page = .shortcuts }.actionStyle()
        }
        if m.prefs.spaces.isEmpty {
            Card { Line("No workspaces yet","Try a layout in Workspace, then give it a name here.") { Image(systemName:"square.stack") } }
        }
        ForEach(Array(m.prefs.spaces.enumerated()),id:\.element.id) { n,space in
            SpaceCard(space:space,number:n+1,delete:{ deleting = space })
        }
        Heading("Scratchpad")
        Card {
            Line("Keep a window close","Hide a window in the Dock and bring it back with a shortcut.") {
                Button("Add Focused Window") { m.run("stash") }.actionStyle().disabled(m.strip.focusedWindow == nil)
            }
            ForEach(m.scratch) { item in
                Divider()
                Line(item.tile.label) {
                    Button(item.hidden ? "Show" : "Hide") { m.toggleScratch(item.id) }.actionStyle()
                    Button("Release") { m.toggleScratch(item.id,remove:true) }.actionStyle()
                }
            }
        }.alert("Delete \(deleting?.name ?? "workspace")?",isPresented:Binding(get:{deleting != nil},set:{ if !$0 { deleting = nil } })) {
            Button("Cancel",role:.cancel) {}
            Button("Delete",role:.destructive) {
                guard let space = deleting else { return }
                var next = m.prefs
                next.spaces.removeAll { $0.id == space.id }
                next.custom.removeValue(forKey:space.shortcut)
                next.disabled.remove(space.shortcut)
                m.prefs = next
            }
        }
    }

    func save() {
        guard name.usableName else { return }
        m.saveSpace(name,profile:profile && m.running)
        name = ""
    }
}

private struct SpaceCard: View {
    @EnvironmentObject var m: Model
    let space: SavedSpace
    let number: Int
    let delete: ()->Void
    var body: some View {
        let compatible = space.sample != m.running
        let detail = space.sample ? "Playground" : space.isProfile ? "\(space.desks.count) displays" : "Active display"
        Card {
            HStack {
                VStack(alignment:.leading,spacing:5) {
                    Text("\(number)  \(space.name)").font(.headline).lineLimit(1)
                    Text("\(detail) · \(space.windows.count) windows").font(.callout).foregroundStyle(Color.detail)
                }
                Spacer()
                HStack(spacing:-4) {
                    ForEach(space.windows.prefix(6)) { w in
                        Image(nsImage:Icons.image(w.bundle_id)).resizable().frame(width:28,height:28).help(w.label)
                    }
                }
                Button("Restore") { m.restoreSpace(space) }.actionStyle(prominent:true).disabled(!compatible || m.switchPending)
                Menu {
                    Button("Replace with Current Arrangement") { m.saveSpace(space.name,profile:space.isProfile,replacing:space.id) }
                        .disabled(!compatible)
                    Button("Delete…",role:.destructive,action:delete)
                } label: { Image(systemName:"ellipsis.circle") }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            }.padding(.vertical,13)
            if !space.sample {
                Divider()
                HStack(spacing:14) {
                    Toggle("Launch missing apps",isOn:option(\.launch))
                    if space.isProfile { Toggle("Restore on connection",isOn:option(\.automatic)) }
                    Spacer()
                }.toggleStyle(.checkbox).padding(.vertical,10)
            }
        }
    }

    func option(_ key: WritableKeyPath<SavedSpace,Bool>) -> Binding<Bool> {
        Binding(get:{ space[keyPath:key] },set:{ value in
            var spaces = m.prefs.spaces
            for i in spaces.indices {
                if spaces[i].id == space.id { spaces[i][keyPath:key] = value }
                else if key == \SavedSpace.automatic && value && spaces[i].signature == space.signature { spaces[i].automatic = false }
            }
            m.prefs.spaces = spaces
        })
    }
}
