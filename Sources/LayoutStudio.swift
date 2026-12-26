import SwiftUI
import UniformTypeIdentifiers

struct LayoutStudio: View {
    @EnvironmentObject var m: Model
    @Environment(\.accessibilityReduceMotion) private var reduce
    @LocalState private var selected = 0
    @LocalState private var replace = false

    var body: some View {
        HStack {
            TextField("Layout name",text:$m.draft.name).frame(maxWidth:220)
            Spacer()
            Button("Import…") { m.importFile(layout:true); selected = 0 }.actionStyle()
            Button("Export…") { m.exportFile(layout:true) }.actionStyle().disabled(!m.draft.valid)
            Button("Save") {
                if m.prefs.layouts.contains(where:{ $0.id == m.draft.id }) { replace = true }
                else { m.prefs.layouts.append(m.draft) }
            }.actionStyle().disabled(!m.draft.valid)
            Button("Apply") {
                let draft = m.draft
                m.edit(completion:{ _ in m.page = .workspace }) { try draft.apply(to:&$0) }
            }.actionStyle(prominent:true).disabled(!m.draft.valid || m.draft.count > m.strip.tiles.count)
        }.alert("Replace the saved layout?",isPresented:$replace) {
            Button("Cancel",role:.cancel) {}
            Button("Replace") {
                if let i = m.prefs.layouts.firstIndex(where:{ $0.id == m.draft.id }) { m.prefs.layouts[i] = m.draft }
            }
        }
        GeometryReader { geo in
            ScrollView(.horizontal) {
                HStack(spacing:10) {
                    ForEach(m.draft.columns.indices,id:\.self) { i in
                        let slot = m.draft.columns[i]
                        Button { selected = i } label: {
                            VStack(spacing:6) {
                                Text("\(i+1)  ·  \(slot.percent)%").font(.callout.weight(.semibold)).foregroundStyle(.white)
                                ForEach(0..<(slot.tabs ? 1 : slot.count),id:\.self) { j in
                                    RoundedRectangle(cornerRadius:9).fill(.white.opacity(i == selected ? 0.96 : 0.62))
                                        .overlay {
                                            if slot.tabs && slot.count > 1 {
                                                Label("\(slot.count) tabs",systemImage:"square.stack").font(.caption.bold()).foregroundStyle(Color.selection)
                                            } else {
                                                Text("\(m.draft.columns.prefix(i).reduce(0) { $0+$1.count } + j + 1)")
                                                    .font(.callout.bold()).foregroundStyle(Color.selection)
                                            }
                                        }
                                }
                            }.padding(6)
                                .frame(width:max(80, (geo.size.width - 18) * CGFloat(slot.percent) / 100 - 10))
                                .background(i == selected ? .black.opacity(0.22) : .clear,in:RoundedRectangle(cornerRadius:13))
                                .overlay(RoundedRectangle(cornerRadius:13).stroke(.white.opacity(i == selected ? 1 : 0.2),lineWidth:2))
                        }.buttonStyle(.plain)
                    }
                }.padding(14).frame(height:geo.size.height)
            }.background { DesktopBackdrop() }.clipShape(RoundedRectangle(cornerRadius:17))
                .animation(reduce || !m.prefs.animate ? nil : .smooth(duration:0.22),value:m.draft.columns)
        }.frame(height:208)
        HStack {
            Text("\(m.draft.count) windows needed · \(m.strip.tiles.count) tiled").foregroundStyle(Color.detail)
            Spacer()
            Button("Add Column") {
                m.draft.columns.append(.init())
                selected = m.draft.columns.count-1
            }.actionStyle().disabled(m.draft.columns.count >= 12)
        }
        if m.draft.columns.indices.contains(selected) {
            SlotControls(slot:slotBinding(at:selected),index:selected,move:move,remove:remove)
                .id(selected)
        }
        if !m.prefs.layouts.isEmpty {
            Heading("My Layouts")
            Card {
                ForEach(m.prefs.layouts) { layout in
                    Line(layout.name,"\(layout.count) windows") {
                        Button("Edit") { load(layout) }.actionStyle()
                        Button("Delete",role:.destructive) { m.prefs.layouts.removeAll { $0.id == layout.id } }.actionStyle()
                    }
                }
            }
        }
        HStack {
            Heading("Community Gallery")
            Spacer()
            if m.loadingGallery { ProgressView().controlSize(.small) }
            Button("Refresh from GitHub") { m.refreshGallery() }.actionStyle().disabled(m.loadingGallery)
        }
        Text("Choose a design to edit. Share exported JSON files without app names or document titles.")
            .font(.callout).foregroundStyle(Color.detail)
        LazyVGrid(columns:[GridItem(.adaptive(minimum:130))],spacing:12) {
            ForEach(m.gallery) { layout in
                Button { load(layout) } label: {
                    VStack(alignment:.leading,spacing:8) {
                        GeometryReader { geo in
                            HStack(spacing:3) {
                                ForEach(layout.columns.indices,id:\.self) { i in
                                    let slot = layout.columns[i]
                                    VStack(spacing:3) {
                                        ForEach(0..<(slot.tabs ? 1 : slot.count),id:\.self) { _ in
                                            RoundedRectangle(cornerRadius:4).fill(Color.selection.opacity(slot.tabs ? 0.58 : 0.92))
                                                .overlay { if slot.tabs { Image(systemName:"square.stack").foregroundStyle(.white) } }
                                        }
                                    }.frame(width:max(1,geo.size.width * CGFloat(slot.percent)/100 - 3))
                                }
                            }
                        }.frame(height:52)
                        Text(layout.name).fontWeight(.medium)
                    }.padding(10).background(.primary.opacity(0.05),in:RoundedRectangle(cornerRadius:12))
                }.buttonStyle(PressStyle())
            }
        }
    }

    func slotBinding(at index: Int) -> Binding<Blueprint.Slot> {
        Binding(get:{ m.draft.columns.indices.contains(index) ? m.draft.columns[index] : .init() },
                set:{ if m.draft.columns.indices.contains(index) { m.draft.columns[index] = $0 } })
    }
    func load(_ design: Blueprint) { selected = 0; m.draft = design }
    func move(_ direction: Int) {
        let next = selected+direction
        guard m.draft.columns.indices.contains(next) else { return }
        m.draft.columns.swapAt(selected,next)
        selected = next
    }
    func remove() {
        guard m.draft.columns.count > 1 else { return }
        let old = selected
        selected = max(0,selected-1)
        m.draft.columns.remove(at:old)
    }
}

private struct SlotControls: View {
    @EnvironmentObject var m: Model
    @Binding var slot: Blueprint.Slot
    let index: Int
    let move: (Int)->Void
    let remove: ()->Void
    var body: some View {
        Card {
            Line("Column \(index+1)") {
                Button { move(-1) } label: { Image(systemName:"arrow.left") }.disabled(index == 0).help("Move left")
                Button { move(1) } label: { Image(systemName:"arrow.right") }.disabled(index+1 >= m.draft.columns.count).help("Move right")
                Button("Remove",action:remove).disabled(m.draft.columns.count == 1)
            }
            Divider()
            Line("Width") {
                Slider(value:Binding(get:{ Double(slot.percent) },set:{ slot.percent = Int($0) }),in:10...100,step:1).frame(width:200)
                Text("\(slot.percent)%").monospacedDigit().frame(width:44)
            }
            Divider()
            Line("Windows") {
                Toggle("Tabs",isOn:$slot.tabs).disabled(slot.count == 1)
                Stepper("\(slot.count)",value:$slot.count,in:1...8).fixedSize()
            }
        }
    }
}

extension Model {
    func refreshGallery() {
        guard !loadingGallery, let url = URL(string:"https://raw.githubusercontent.com/samsaturn007-git/Bowtie/main/docs/gallery.json") else { return }
        loadingGallery = true
        error = nil
        let session = URLSession(configuration:.ephemeral)
        session.dataTask(with:URLRequest(url:url,timeoutInterval:12)) { data,response,_ in
            DispatchQueue.main.async {
                self.loadingGallery = false
                guard let data, (response as? HTTPURLResponse)?.statusCode == 200,
                      let designs = try? Blueprint.readGallery(data) else {
                    self.error = "Couldn’t refresh the gallery. Your existing designs are still available."
                    return
                }
                self.gallery = designs
            }
        }.resume()
        session.finishTasksAndInvalidate()
    }

    func exportFile(layout: Bool) {
        let picker = NSSavePanel()
        picker.allowedContentTypes = [.json]
        picker.nameFieldStringValue = layout ? "Bowtie Layout.json" : "Bowtie Settings.json"
        if !layout { picker.message = "Includes saved workspaces, app identifiers and window titles. Keep this file private." }
        guard picker.runModal() == .OK, let url = picker.url else { return }
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted,.sortedKeys]
            let data = try layout ? encoder.encode(draft) : encoder.encode(prefs)
            try data.write(to:url,options:.atomic)
            error = nil
        } catch { self.error = error.localizedDescription }
    }

    func importFile(layout: Bool) {
        let picker = NSOpenPanel()
        picker.allowedContentTypes = [.json]
        picker.allowsMultipleSelection = false
        guard picker.runModal() == .OK, let url = picker.url else { return }
        do {
            let size = try url.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? Int.max
            guard size <= 8_388_608 else { throw Failure("Choose a JSON file under 8 MB.") }
            let data = try Data(contentsOf:url)
            if layout {
                let next = try JSONDecoder().decode(Blueprint.self,from:data)
                guard next.valid else { throw Failure("Check the layout name, widths and window counts.") }
                draft = next
            } else {
                let next = try Settings.imported(data,replacing:prefs)
                let alert = NSAlert()
                alert.messageText = "Replace settings and saved workspaces?"
                alert.informativeText = "This file contains \(next.spaces.count) workspaces, \(next.layouts.count) layouts and \(next.rules.count) rules. Automatic launching and profile switching will be disabled."
                alert.addButton(withTitle:"Import")
                alert.addButton(withTitle:"Cancel")
                guard alert.runModal() == .alertFirstButtonReturn else { return }
                prefs = next
            }
            error = nil
        } catch { self.error = error.localizedDescription }
    }
}
