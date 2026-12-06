import AppKit
import RenameKit
import SwiftUI

struct MainView: View {
    @Bindable var model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(spacing: 0) {
            HSplitView {
                StepsPane(model: model)
                    .frame(minWidth: 330, idealWidth: 350, maxWidth: 380)
                    .background(Color(nsColor: .windowBackgroundColor))
                Group {
                    if model.items.isEmpty { EmptyListView(model: model) } else { FileTable(model: model) }
                }
                .frame(minWidth: 460, maxWidth: .infinity, maxHeight: .infinity)
            }
            Divider()
            BottomBar(model: model)
        }
        .frame(minWidth: 820, minHeight: 480)
        .dropDestination(for: URL.self) { urls, _ in
            model.add(urls)
            return true
        }
        .toolbar {
            ToolbarItemGroup {
                Button { model.chooseFiles() } label: {
                    Label(L("Hinzufügen", "Add"), systemImage: "plus.rectangle.on.folder")
                }
                .help(L("Dateien oder Ordner hinzufügen (⌘O)", "Add files or folders (⌘O)"))
                Button { model.removeSelected() } label: {
                    Label(L("Aus Liste entfernen", "Remove from List"), systemImage: "minus.circle")
                }
                .disabled(model.selection.isEmpty)
                .help(L("Markierte Einträge aus der Liste nehmen – die Dateien bleiben unberührt",
                        "Remove selected items from the list – the files stay untouched"))
                Button { model.clear() } label: {
                    Label(L("Liste leeren", "Clear List"), systemImage: "xmark.circle")
                }
                .disabled(model.items.isEmpty)
                .help(L("Liste leeren – die Dateien bleiben unberührt", "Clear the list – the files stay untouched"))
                Button { openWindow(id: "help") } label: {
                    Label(L("Hilfe", "Help"), systemImage: "questionmark.circle")
                }
                .help(L("Hilfe (⌘?)", "Help (⌘?)"))
            }
        }
        .confirmationDialog(folderQuestion, isPresented: folderQuestionShown, titleVisibility: .visible) {
            Button(L("Dateien im Ordner", "Files in the Folder")) { model.addFolders(.contents) }
            Button(L("Dateien einschließlich Unterordnern", "Files Including Subfolders")) { model.addFolders(.recursive) }
            Button(L("Den Ordner selbst", "The Folder Itself")) { model.addFolders(.folderItself) }
            Button(L("Abbrechen", "Cancel"), role: .cancel) { model.pendingFolders = [] }
        } message: {
            Text(L("Was soll umbenannt werden?", "What should be renamed?"))
        }
        .alert(L("Das hat nicht geklappt", "That did not work"), isPresented: errorShown) {
            Button("OK") { model.errorMessage = nil }
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    private var folderQuestion: String {
        let folders = model.pendingFolders
        if folders.count == 1, let name = folders.first?.lastPathComponent {
            return L("Ordner „\(name)“ hinzufügen", "Add folder “\(name)”")
        }
        return L("\(folders.count) Ordner hinzufügen", "Add \(folders.count) folders")
    }

    private var folderQuestionShown: Binding<Bool> {
        Binding(get: { !model.pendingFolders.isEmpty }, set: { if !$0 { model.pendingFolders = [] } })
    }

    private var errorShown: Binding<Bool> {
        Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })
    }
}

/// Leere Liste: Ablagefläche – und direkt nach dem Umbenennen das Ergebnis mit „Rückgängig“.
struct EmptyListView: View {
    var model: AppModel

    var body: some View {
        VStack(spacing: 18) {
            if let result = model.lastResult {
                VStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 44)).foregroundStyle(.green)
                    Text(result.renamedURLs.count == 1
                         ? L("1 Eintrag umbenannt", "1 item renamed")
                         : L("\(result.renamedURLs.count) Einträge umbenannt", "\(result.renamedURLs.count) items renamed"))
                        .font(.title2.weight(.semibold))
                    HStack {
                        Button(L("Im Finder zeigen", "Show in Finder")) { model.revealInFinder(result.renamedURLs) }
                        Button(L("Rückgängig", "Undo")) { model.undoLastRename() }
                    }
                }
                .padding(.bottom, 8)
            }
            VStack(spacing: 10) {
                Image(systemName: "arrow.down.doc").font(.system(size: 36)).foregroundStyle(.secondary)
                Text(model.lastResult == nil
                     ? L("Dateien oder Ordner hierher ziehen", "Drag files or folders here")
                     : L("Weitere Dateien oder Ordner hierher ziehen", "Drag more files or folders here"))
                    .font(.title3)
                Button(L("Dateien auswählen …", "Choose Files…")) { model.chooseFiles() }
            }
            .padding(36)
            .frame(maxWidth: 420)
            .overlay(RoundedRectangle(cornerRadius: 14)
                .strokeBorder(.tertiary, style: StrokeStyle(lineWidth: 2, dash: [7, 6])))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .controlBackgroundColor))
    }
}

/// Die Vorschau: bisheriger und neuer Name nebeneinander.
struct FileTable: View {
    @Bindable var model: AppModel

    var body: some View {
        Table(of: PreviewRow.self, selection: $model.selection, sortOrder: $model.sortOrder) {
            TableColumn(L("Bisheriger Name", "Current Name"), value: \.oldName) { row in
                HStack(spacing: 6) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: row.item.url.path))
                        .resizable().frame(width: 16, height: 16)
                    Text(row.oldName).lineLimit(1).truncationMode(.middle)
                }
            }
            .width(min: 140, ideal: 280)
            TableColumn(L("Neuer Name", "New Name"), value: \.newName) { row in
                HStack(spacing: 5) {
                    if let problem = row.problem {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red)
                        Text(row.newName.isEmpty ? "–" : row.newName).foregroundStyle(.red)
                            .lineLimit(1).truncationMode(.middle)
                            .help(problem.text)
                    } else if row.changed {
                        Text(row.newName).fontWeight(.medium).lineLimit(1).truncationMode(.middle)
                    } else {
                        Text(row.newName).foregroundStyle(.tertiary).lineLimit(1).truncationMode(.middle)
                    }
                }
                .help(row.problem?.text ?? row.newName)
            }
            .width(min: 140, ideal: 280)
            TableColumn(L("Ordner", "Folder"), value: \.folderName) { row in
                Text(row.folderName).foregroundStyle(.secondary).lineLimit(1).help(row.item.folder)
            }
            .width(min: 50, ideal: 90, max: 240)
            TableColumn(L("Geändert", "Modified"), value: \.modified) { row in
                Text(row.item.modified.map { $0.formatted(date: .numeric, time: .shortened) } ?? "–")
                    .foregroundStyle(.secondary).monospacedDigit()
            }
            .width(min: 90, ideal: 120, max: 160)
        } rows: {
            // Zeilen lassen sich mit der Maus an eine andere Stelle ziehen; Dateien aus dem Finder landen dort,
            // wo sie fallen gelassen werden.
            ForEach(model.rows) { row in
                TableRow(row).draggable(ListDrop.item(row.id))
            }
            .dropDestination(for: ListDrop.self) { index, drops in
                model.handleDrop(drops, row: index)
            }
        }
        .onChange(of: model.sortOrder) { model.sort() }
        .contextMenu(forSelectionType: UUID.self) { ids in
            if !ids.isEmpty {
                Button(L("Im Finder zeigen", "Show in Finder")) {
                    model.revealInFinder(model.items.filter { ids.contains($0.id) }.map(\.url))
                }
                Button(L("Aus Liste entfernen", "Remove from List")) {
                    model.selection = ids
                    model.removeSelected()
                }
            }
        }
        .onDeleteCommand { model.removeSelected() }
    }
}

/// Fußzeile: was passieren wird, „Rückgängig“ und der Knopf zum Umbenennen.
struct BottomBar: View {
    var model: AppModel

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    if model.problemCount > 0 {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red)
                    }
                    Text(status)
                }
                Text(AppInfo.line).font(.caption).foregroundStyle(.tertiary)
            }
            Spacer()
            if model.canUndo {
                Button(L("Letzte Umbenennung rückgängig", "Undo Last Renaming")) { model.undoLastRename() }
            }
            VStack(alignment: .trailing, spacing: 4) {
                Button { model.rename() } label: {
                    Text(model.changedCount > 0 ? L("\(model.changedCount) umbenennen", "Rename \(model.changedCount)")
                                                : L("Umbenennen", "Rename"))
                        .frame(minWidth: 110)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!model.canRename)
                if model.showBackupHint {
                    Text(L("ren-dodo ändert nur Namen und kann jede Umbenennung zurücknehmen, solange es läuft. Für wichtige Ordner vorher ein Backup machen.",
                           "ren-dodo only changes names and can undo every rename while it is running. Back up important folders first."))
                        .font(.caption).foregroundStyle(.secondary)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: 300, alignment: .trailing)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private var status: String {
        let total = model.items.count
        if total == 0 { return L("Keine Einträge in der Liste", "No items in the list") }
        var parts = [total == 1 ? L("1 Eintrag", "1 item") : L("\(total) Einträge", "\(total) items")]
        switch model.changedCount {
        case 0: parts.append(L("keiner wird umbenannt", "none will be renamed"))
        case 1: parts.append(L("1 wird umbenannt", "1 will be renamed"))
        default: parts.append(L("\(model.changedCount) werden umbenannt", "\(model.changedCount) will be renamed"))
        }
        if model.problemCount > 0 {
            parts.append(model.problemCount == 1
                         ? L("1 Problem – erst beheben, dann umbenennen", "1 problem – fix it before renaming")
                         : L("\(model.problemCount) Probleme – erst beheben, dann umbenennen",
                             "\(model.problemCount) problems – fix them before renaming"))
        }
        return parts.joined(separator: " · ")
    }
}
