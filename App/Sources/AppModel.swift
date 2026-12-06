import AppKit
import Observation
import RenameKit
import SwiftUI

/// Ein Eintrag der Liste: Datei oder Ordner mit dem, was die Regeln brauchen.
struct FileItem: Identifiable, Equatable {
    let id = UUID()
    var url: URL
    var isDirectory: Bool
    var created: Date?
    var modified: Date?
    var captured: Date?
    var capturedLoaded = false

    var name: String { url.lastPathComponent }
    var folder: String { url.deletingLastPathComponent().path }

    init(url: URL) {
        self.url = url
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey, .creationDateKey,
                                                       .contentModificationDateKey])
        // Programme und andere Pakete sind technisch Ordner, werden aber wie Dateien behandelt (mit Erweiterung).
        isDirectory = (values?.isDirectory ?? false) && !(values?.isPackage ?? false)
        created = values?.creationDate
        modified = values?.contentModificationDate
    }
}

/// Eine Zeile der Vorschau.
struct PreviewRow: Identifiable {
    var item: FileItem
    var newName: String
    var problem: NameProblem?

    var id: UUID { item.id }
    var oldName: String { item.name }
    var changed: Bool { newName != item.name }
    var folderName: String { item.url.deletingLastPathComponent().lastPathComponent }
    var modified: Date { item.modified ?? .distantPast }
}

struct Preset: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var steps: [RenameStep]
}

/// Was nach einer Umbenennung gebraucht wird, um sie zurückzunehmen und das Ergebnis zu zeigen.
struct Completed {
    var records: [RenameRecord]
    var originalItems: [FileItem]
    var renamedURLs: [URL]
}

enum FolderChoice { case contents, recursive, folderItself }

@MainActor
@Observable
final class AppModel {
    static let shared = AppModel()

    var items: [FileItem] = [] { didSet { refresh() } }
    var steps: [RenameStep] = [] { didSet { saveSteps(); refresh() } }
    private(set) var rows: [PreviewRow] = []
    var selection = Set<UUID>()
    var sortOrder: [KeyPathComparator<PreviewRow>] = []
    var presets: [Preset] = [] { didSet { savePresets() } }

    /// Ausgeführte Umbenennungen, jüngste zuletzt.
    private(set) var history: [Completed] = []
    /// Ergebnis der letzten Umbenennung, solange die Liste danach leer ist.
    var lastResult: Completed?
    var errorMessage: String?
    /// Hinzugefügte Ordner, für die noch gefragt wird, was umbenannt werden soll.
    var pendingFolders: [URL] = []

    private var loadingCaptureDates = false
    private let defaults = UserDefaults.standard
    private let backupNotice = OneTimeNotice(key: "backupHintSeen")
    /// Hinweis „Vorher ein Backup machen“ unter dem Knopf: bis zum ersten erfolgreichen Umbenennen.
    var showBackupHint = OneTimeNotice(key: "backupHintSeen").isPending

    private init() {
        if let data = defaults.data(forKey: "steps"), let saved = LossyDecoder.decode(RenameStep.self, from: data)?.items,
           !saved.isEmpty {
            steps = saved
        } else {
            steps = [RenameStep(type: .replace)]
        }
        // Vorlagen sind gesicherte Arbeit des Nutzers: Was diese Fassung nicht lesen kann, wird übersprungen und die
        // Rohfassung einmal beiseitegelegt – sonst überschriebe das nächste Speichern sie endgültig.
        if let data = defaults.data(forKey: "presets") {
            let saved = LossyDecoder.decode(Preset.self, from: data)
            if (saved?.skipped ?? 1) > 0, defaults.data(forKey: "presets-unreadable") == nil {
                defaults.set(data, forKey: "presets-unreadable")
            }
            presets = saved?.items ?? []
        }
    }

    #if DEBUG
    /// Beispielschritte für den Schnappschuss der Oberfläche (siehe AppDelegate).
    static var demoSteps: [RenameStep] {
        var replace = RenameStep(type: .replace)
        replace.find = "IMG_"
        replace.replacement = "Urlaub_"
        var clean = RenameStep(type: .clean)
        clean.transliterate = true
        clean.spaces = .underscore
        var number = RenameStep(type: .number)
        number.digits = 2
        var date = RenameStep(type: .date)
        date.dateSource = .modified
        var ext = RenameStep(type: .fileExtension)
        ext.extensionMode = .lower
        var insert = RenameStep(type: .insert)
        insert.insertPosition = .index
        insert.enabled = false
        return [replace, clean, number, date, ext, insert]
    }

    static var patternSteps: [RenameStep] {
        var pattern = RenameStep(type: .pattern)
        pattern.pattern = L("{ordner} {datum} {nummer} ({name})", "{folder} {date} {number} ({name})")
        pattern.dateSource = .modified
        pattern.customDateFormat = true
        pattern.dateFormat = "dd.MM.yy"
        var date = RenameStep(type: .date)
        date.dateSource = .modified
        date.place = .suffix
        return [pattern, date]
    }
    #endif

    // MARK: - Vorschau

    var changedCount: Int { rows.filter(\.changed).count }
    var problemCount: Int { rows.filter { $0.problem != nil }.count }
    var canRename: Bool { changedCount > 0 && problemCount == 0 }
    var canUndo: Bool { !history.isEmpty }

    private func refresh() {
        let facts = items.map {
            FileFacts(fileName: $0.name, isDirectory: $0.isDirectory, folder: $0.folder, created: $0.created,
                      modified: $0.modified, captured: $0.captured)
        }
        let names = RenameEngine.newNames(for: facts, steps: steps)
        var problems = RenameEngine.problems(oldNames: items.map(\.name), newNames: names, folders: items.map(\.folder))
        // Auf der Platte nachsehen, ob ein neuer Name schon von einer fremden Datei belegt ist.
        let changed = items.indices.filter { names[$0] != items[$0].name }
        let occupied = Renamer.occupied(changed.map { RenameOperation(source: items[$0].url, newName: names[$0]) })
        for position in occupied where problems[changed[position]] == nil { problems[changed[position]] = .exists }
        rows = items.indices.map { PreviewRow(item: items[$0], newName: names[$0], problem: problems[$0]) }
        loadCaptureDatesIfNeeded()
    }

    /// Das Aufnahmedatum steht in den Bilddateien selbst; gelesen wird es erst, wenn ein Schritt es braucht.
    private func loadCaptureDatesIfNeeded() {
        guard !loadingCaptureDates, steps.contains(where: \.needsCaptureDate) else { return }
        let wanted = items.filter { !$0.capturedLoaded }.map { ($0.id, $0.url, $0.isDirectory) }
        guard !wanted.isEmpty else { return }
        loadingCaptureDates = true
        Task {
            let dates = await Task.detached(priority: .userInitiated) {
                var result: [UUID: Date] = [:]
                for (id, url, isDirectory) in wanted where !isDirectory {
                    if let date = Renamer.captureDate(of: url) { result[id] = date }
                }
                return result
            }.value
            let ids = Set(wanted.map(\.0))
            var updated = items
            for i in updated.indices where ids.contains(updated[i].id) {
                updated[i].captured = dates[updated[i].id]
                updated[i].capturedLoaded = true
            }
            loadingCaptureDates = false
            items = updated
        }
    }

    // MARK: - Liste

    func chooseFiles() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = L("Hinzufügen", "Add")
        panel.message = L("Dateien oder Ordner zum Umbenennen auswählen", "Choose files or folders to rename")
        if panel.runModal() == .OK { add(panel.urls) }
    }

    /// Dateien kommen sofort in die Liste; bei Ordnern wird gefragt, was gemeint ist.
    func add(_ urls: [URL], at index: Int? = nil) {
        var files: [URL] = []
        var folders: [URL] = []
        for url in urls where url.isFileURL {
            let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
            if values?.isDirectory == true, values?.isPackage != true { folders.append(url) } else { files.append(url) }
        }
        append(files, at: index)
        if !folders.isEmpty { pendingFolders = folders }
    }

    func addFolders(_ choice: FolderChoice) {
        let folders = pendingFolders
        pendingFolders = []
        let manager = FileManager.default
        var urls: [URL] = []
        for folder in folders {
            switch choice {
            case .folderItself:
                urls.append(folder)
            case .contents:
                let contents = (try? manager.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey],
                                                                 options: [.skipsHiddenFiles])) ?? []
                urls += contents.filter(Self.isFile).sorted(by: Self.finderOrder)
            case .recursive:
                let walker = manager.enumerator(at: folder, includingPropertiesForKeys: [.isDirectoryKey],
                                                options: [.skipsHiddenFiles, .skipsPackageDescendants])
                var found: [URL] = []
                while let url = walker?.nextObject() as? URL { if Self.isFile(url) { found.append(url) } }
                urls += found.sorted(by: Self.finderOrder)
            }
        }
        append(urls)
    }

    private static func isFile(_ url: URL) -> Bool {
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
        return values?.isDirectory != true || values?.isPackage == true
    }

    private static func finderOrder(_ a: URL, _ b: URL) -> Bool {
        a.path.localizedStandardCompare(b.path) == .orderedAscending
    }

    private func append(_ urls: [URL], at index: Int? = nil) {
        var known = Set(items.map { $0.url.standardizedFileURL.path })
        let fresh = urls.filter {
            FileManager.default.fileExists(atPath: $0.path) && known.insert($0.standardizedFileURL.path).inserted
        }
        guard !fresh.isEmpty else { return }
        lastResult = nil
        if let index, items.indices.contains(index) {
            sortOrder = []
            items.insert(contentsOf: fresh.map { FileItem(url: $0) }, at: index)
        } else {
            items += fresh.map { FileItem(url: $0) }
        }
    }

    func removeSelected() {
        items.removeAll { selection.contains($0.id) }
        selection = []
    }

    func clear() {
        items = []
        selection = []
    }

    func sort() {
        guard !sortOrder.isEmpty else { return }
        let order = rows.sorted(using: sortOrder).map(\.id)
        let byID = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })
        items = order.compactMap { byID[$0] }
    }

    /// Verschiebt die markierten Einträge um eine Zeile – die Reihenfolge bestimmt die Nummerierung.
    func moveSelection(by offset: Int) {
        var list = items
        let indices = list.indices.filter { selection.contains(list[$0].id) }
        guard !indices.isEmpty else { return }
        for i in offset < 0 ? indices : indices.reversed() {
            let target = i + offset
            guard list.indices.contains(target), !selection.contains(list[target].id) else { continue }
            list.swapAt(i, target)
        }
        sortOrder = []
        items = list
    }

    /// Etwas wurde mit der Maus fallen gelassen – auf eine Stelle der Liste (`row`) oder auf einen Schritt (`step`).
    /// Ein Schritt nimmt den Platz des Schritts ein, auf dem er landet; Zeilen wandern vor die Zielzeile, und zwar
    /// die ganze Markierung, wenn eine markierte Zeile gezogen wird; Dateien aus dem Finder kommen in die Liste.
    @discardableResult
    func handleDrop(_ drops: [ListDrop], row: Int? = nil, step: UUID? = nil) -> Bool {
        if let dragged = drops.lazy.compactMap({ $0.id("step:") }).first {
            guard let step, let from = steps.firstIndex(where: { $0.id == dragged }),
                  let to = steps.firstIndex(where: { $0.id == step }), from != to else { return false }
            var list = steps
            list.moveElement(at: from, ontoElementAt: to)
            steps = list
            return true
        }
        let rowIDs = Set(drops.compactMap { $0.id("item:") })
        if !rowIDs.isEmpty {
            guard let row else { return false }
            let moving = rowIDs.isDisjoint(with: selection) ? rowIDs : selection
            var list = items
            list.moveElements(toOffset: row) { moving.contains($0.id) }
            sortOrder = []
            items = list
            return true
        }
        let urls = drops.compactMap(\.url).filter(\.isFileURL)
        guard !urls.isEmpty else { return false }
        add(urls, at: row)
        return true
    }

    func revealInFinder(_ urls: [URL]) {
        NSWorkspace.shared.activateFileViewerSelecting(Array(urls.prefix(200)))
    }

    // MARK: - Schritte und Vorlagen

    func addStep(_ type: StepType) {
        var step = RenameStep(type: type)
        // Ein Muster, das gleich etwas zeigt – mit den Platzhaltern in der Sprache der Oberfläche.
        if type == .pattern { step.pattern = L("{name}_{nummer}", "{name}_{number}") }
        steps.append(step)
    }

    func removeStep(_ id: UUID) { steps.removeAll { $0.id == id } }

    func moveStep(_ id: UUID, by offset: Int) {
        guard let i = steps.firstIndex(where: { $0.id == id }), steps.indices.contains(i + offset) else { return }
        steps.swapAt(i, i + offset)
    }

    func savePreset(named name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        presets.removeAll { $0.name == trimmed }
        presets.append(Preset(name: trimmed, steps: steps))
        presets.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func apply(_ preset: Preset) {
        steps = preset.steps.map { var step = $0; step.id = UUID(); return step }
    }

    func delete(_ preset: Preset) { presets.removeAll { $0.id == preset.id } }

    private func saveSteps() {
        if let data = try? JSONEncoder().encode(steps) { defaults.set(data, forKey: "steps") }
    }

    private func savePresets() {
        if let data = try? JSONEncoder().encode(presets) { defaults.set(data, forKey: "presets") }
    }

    // MARK: - Umbenennen und Rückgängig

    func rename() {
        refresh()   // der Stand auf der Platte kann sich seit der letzten Vorschau geändert haben
        guard canRename else { return }
        let operations = rows.filter(\.changed).map { RenameOperation(source: $0.item.url, newName: $0.newName) }
        do {
            let records = try Renamer.perform(operations)
            let done = Completed(records: records, originalItems: items,
                                 renamedURLs: operations.map { Renamer.finalURL(of: $0.source, after: operations) })
            history.append(done)
            selection = []
            items = []
            lastResult = done
            backupNotice.markSeen()
            showBackupHint = false
        } catch let error as RenameError where !error.unrestored.isEmpty {
            // Selten: Nach dem Fehler konnten nicht alle Dateien zurück. Sie sind da, aber unter einem anderen Namen.
            errorMessage = L("Das Umbenennen ist fehlgeschlagen, und nicht alle Dateien ließen sich zurückbenennen. Keine Datei ist verloren; diese liegen jetzt hier:\n\n",
                             "Renaming failed, and not all files could be renamed back. No file is lost; these are now here:\n\n")
                + error.localizedDescription
            items = []
            selection = []
        } catch {
            errorMessage = L("Es wurde nichts umbenannt.\n\n", "Nothing was renamed.\n\n") + error.localizedDescription
            refresh()
        }
    }

    func undoLastRename() {
        guard let last = history.last else { return }
        do {
            try Renamer.undo(last.records)
            history.removeLast()
            lastResult = nil
            selection = []
            items = last.originalItems
        } catch let error as UndoError {
            // Was schon zurückgenommen ist, bleibt es; ein weiterer Versuch setzt bei den offenen Schritten fort.
            history[history.count - 1].records = error.remaining
            errorMessage = L("Die Umbenennung ließ sich nicht vollständig zurücknehmen. Nach dem Beheben setzt „Rückgängig“ an dieser Stelle fort.\n\n",
                             "The renaming could not be undone completely. Once that is fixed, “Undo” continues from here.\n\n")
                + error.localizedDescription
        } catch {
            errorMessage = L("Die Umbenennung ließ sich nicht vollständig zurücknehmen.\n\n",
                             "The renaming could not be undone completely.\n\n") + error.localizedDescription
        }
    }
}
