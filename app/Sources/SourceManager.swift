import SwiftUI
import UniformTypeIdentifiers

private struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    let backup: SourceBackup

    init(_ backup: SourceBackup) { self.backup = backup }

    init(configuration: ReadConfiguration) throws {
        backup = try JSONDecoder().decode(SourceBackup.self, from: configuration.file.regularFileContents ?? Data())
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: try JSONEncoder().encode(backup))
    }
}

struct SourceManager: View {
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) private var dismiss
    @Binding var order: SourceOrder
    @State private var exporting = false
    @State private var importing = false
    @State private var pending: SourceBackup?
    @State private var errorText: String?
    let restore: (SourceBackup) -> Void

    var body: some View {
        NavigationView {
            List {
                Picker(L("Sort sources"), selection: $order) {
                    Text(L("Manual")).tag(SourceOrder.manual)
                    Text("A–Z").tag(SourceOrder.ascending)
                    Text("Z–A").tag(SourceOrder.descending)
                }.pickerStyle(.segmented)
                group(true)
                group(false)
                Section {
                    Button(L("Export backup")) { exporting = true }.disabled(state.sources.isEmpty)
                    Button(L("Import backup")) { importing = true }
                } footer: {
                    Text(L("Backups contain full source URLs, which may include private tokens. Keep them private."))
                }
            }
            .navigationTitle(L("Manage sources"))
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("Done")) { dismiss() } } }
            .fileExporter(isPresented: $exporting,
                          document: BackupDocument(SourceBackup(state.sources, order: order)),
                          contentType: .json, defaultFilename: "SayoSign-sources") { result in
                if case .failure(let error) = result { errorText = error.localizedDescription }
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                do {
                    let url = try result.get()
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    let data = try Data(contentsOf: url)
                    let backup = try JSONDecoder().decode(SourceBackup.self, from: data)
                    guard backup.version == 1, !backup.entries.isEmpty,
                          backup.entries.allSatisfy({ SourceBackup.link($0.url) != nil }) else {
                        throw CocoaError(.fileReadCorruptFile)
                    }
                    pending = backup
                } catch { errorText = error.localizedDescription }
            }
            .alert(L("Import backup"), isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
                   presenting: pending) { backup in
                Button(L("Import")) { dismiss(); restore(backup) }
                Button(L("Cancel"), role: .cancel) {}
            } message: { backup in
                Text(L("Restore order and pins, keep other sources and contact new repositories only. Import trusted files only."))
                + Text("\n\(backup.entries.count) " + L("Sources"))
            }
            .alert(L("Error"), isPresented: Binding(get: { errorText != nil }, set: { _ in errorText = nil })) {
                Button(L("OK")) {}
            } message: { Text(errorText ?? "") }
        }.navigationViewStyle(.stack)
    }

    @ViewBuilder private func group(_ pinned: Bool) -> some View {
        let rows = order.arrange(state.sources).filter { ($0.pinned == true) == pinned }
        if !rows.isEmpty {
            Section(header: Text(pinned ? L("Pinned") : L("Sources"))) {
                ForEach(rows) { source in
                    HStack {
                        Text(source.name)
                        Spacer()
                        Button {
                            guard let i = state.sources.firstIndex(where: { $0.id == source.id }) else { return }
                            state.sources[i].pinned = !pinned
                            state.save()
                        } label: { Image(systemName: pinned ? "pin.slash" : "pin") }
                        .buttonStyle(.borderless)
                        .accessibilityLabel(pinned ? L("Unpin") : L("Pin"))
                    }.moveDisabled(order != .manual)
                }.onMove { offsets, target in
                    var moved = rows
                    moved.move(fromOffsets: offsets, toOffset: target)
                    let other = state.sources.filter { ($0.pinned == true) != pinned }
                    state.sources = pinned ? moved + other : other + moved
                    state.save()
                }
            }.environment(\.editMode, .constant(order == .manual ? .active : .inactive))
        }
    }
}
