import Foundation
import ImageIO

/// Eine geplante Umbenennung: Datei oder Ordner bekommt im selben Ordner einen neuen Namen.
public struct RenameOperation: Equatable, Sendable {
    public var source: URL
    public var newName: String

    public init(source: URL, newName: String) {
        self.source = source
        self.newName = newName
    }

    public var destination: URL { source.deletingLastPathComponent().appendingPathComponent(newName) }
}

/// Ein ausgeführter Schritt auf der Platte. Die Liste in Ausführungsreihenfolge reicht, um alles zurückzunehmen.
public struct RenameRecord: Codable, Equatable, Sendable {
    public var from: URL
    public var to: URL
}

public struct RenameError: LocalizedError {
    public var file: String
    public var underlying: String
    /// Dateien, die nach einem Fehler nicht an ihren alten Platz zurückkonnten – mit ihrem jetzigen Ort. Sie sind
    /// nicht verloren, tragen aber einen anderen Namen. Leer, wenn alles zurückgenommen wurde.
    public var unrestored: [URL] = []
    public var errorDescription: String? {
        guard !unrestored.isEmpty else { return "\(file): \(underlying)" }
        return "\(file): \(underlying)\n\n" + unrestored.map(\.path).joined(separator: "\n")
    }
}

/// „Rückgängig“ kam nicht bis zum Ende. Was schon zurückgenommen ist, bleibt es; `remaining` sind die noch offenen
/// Schritte (in Ausführungsreihenfolge) – damit setzt ein weiterer Versuch genau dort fort.
public struct UndoError: LocalizedError {
    public var file: String
    public var underlying: String
    public var remaining: [RenameRecord]
    public var errorDescription: String? { "\(file): \(underlying)" }
}

public enum Renamer {
    /// Indizes der Vorgänge, deren Zielname schon von einer Datei belegt ist, die nicht selbst umbenannt wird.
    public static func occupied(_ operations: [RenameOperation]) -> Set<Int> {
        let manager = FileManager.default
        var sourceIDs: [NSObjectProtocol]?
        var result = Set<Int>()
        for (i, operation) in operations.enumerated() {
            let destination = operation.destination
            guard manager.fileExists(atPath: destination.path) else { continue }
            // Belegt eine Datei aus dem Stapel den Namen (Tausch, Kette, nur andere Groß-/Kleinschreibung), ist das
            // kein Konflikt. Verglichen wird die Identität der Datei, nicht der Pfad – das stimmt auf jedem Laufwerk.
            if sourceIDs == nil { sourceIDs = operations.compactMap { identifier($0.source) } }
            guard let id = identifier(destination), sourceIDs?.contains(where: { $0.isEqual(id) }) == true else {
                result.insert(i)
                continue
            }
        }
        return result
    }

    /// Ein einzelnes Umbenennen auf der Platte. Für Tests austauschbar, um Fehler an jeder Stelle nachzustellen.
    typealias Mover = (URL, URL) throws -> Void

    /// Benennt um, ohne je etwas zu überschreiben: `renamex_np` mit `RENAME_EXCL` prüft und benennt in einem Schritt
    /// (bei `FileManager.moveItem` liegt zwischen Prüfung und Umbenennen ein kleines Zeitfenster). Kennt das
    /// Laufwerk die Option nicht, übernimmt `moveItem`, das ebenfalls nicht überschreibt.
    static func exclusiveMove(_ from: URL, _ to: URL) throws {
        let result = from.withUnsafeFileSystemRepresentation { source in
            to.withUnsafeFileSystemRepresentation { target -> Int32 in
                guard let source, let target else { return EINVAL }
                return renamex_np(source, target, UInt32(RENAME_EXCL)) == 0 ? 0 : errno
            }
        }
        switch result {
        case 0: return
        case ENOTSUP, EINVAL: try FileManager.default.moveItem(at: from, to: to)
        default: throw NSError(domain: NSPOSIXErrorDomain, code: Int(result))
        }
    }

    /// Benennt um. Geht etwas schief, wird alles bis dahin Ausgeführte zurückgenommen und der Fehler gemeldet.
    /// Rückgabe: die ausgeführten Schritte, für `undo`.
    public static func perform(_ operations: [RenameOperation]) throws -> [RenameRecord] {
        try perform(operations, mover: exclusiveMove)
    }

    static func perform(_ operations: [RenameOperation], mover: Mover) throws -> [RenameRecord] {
        let manager = FileManager.default
        var records: [RenameRecord] = []
        func fail(_ file: String, _ message: String) -> RenameError {
            RenameError(file: file, underlying: message, unrestored: rollback(records, mover: mover))
        }
        func move(_ from: URL, _ to: URL) throws {
            do {
                try mover(from, to)
                records.append(RenameRecord(from: from, to: to))
            } catch {
                throw fail(from.lastPathComponent, error.localizedDescription)
            }
        }
        // Tiefste Ebene zuerst: so bleiben die Pfade von Dateien gültig, deren Ordner ebenfalls umbenannt wird.
        let levels = Dictionary(grouping: operations.filter { $0.newName != $0.source.lastPathComponent }) {
            $0.source.standardizedFileURL.pathComponents.count
        }
        for depth in levels.keys.sorted(by: >) {
            // Erst alle aus dem Weg, deren Zielname noch belegt ist (Tausch, Kette), dann an den endgültigen Platz.
            // Wer ausweichen muss, steht fest, bevor die erste Datei bewegt wird – sonst sähe ein Tausch frei aus.
            var pending: [(current: URL, operation: RenameOperation)] = []
            let level = levels[depth] ?? []
            let blocked = level.map { manager.fileExists(atPath: $0.destination.path) }
            for (operation, isBlocked) in zip(level, blocked) {
                if isBlocked {
                    let parking = parkingURL(for: operation.source)
                    try move(operation.source, parking)
                    pending.append((parking, operation))
                } else {
                    pending.append((operation.source, operation))
                }
            }
            for (current, operation) in pending {
                if manager.fileExists(atPath: operation.destination.path) {
                    throw fail(operation.source.lastPathComponent,
                               "„\(operation.newName)“ ist schon vorhanden / already exists")
                }
                try move(current, operation.destination)
            }
        }
        return records
    }

    /// Nimmt eine Umbenennung zurück (Schritte in umgekehrter Reihenfolge). Hält beim ersten Hindernis an – etwa
    /// wenn der alte Name inzwischen belegt ist – und meldet in `UndoError.remaining`, was noch offen ist.
    public static func undo(_ records: [RenameRecord]) throws {
        try undo(records, mover: exclusiveMove)
    }

    static func undo(_ records: [RenameRecord], mover: Mover) throws {
        let manager = FileManager.default
        for (index, record) in records.enumerated().reversed() {
            let remaining = Array(records[...index])
            guard !manager.fileExists(atPath: record.from.path) || identifier(record.from)?.isEqual(identifier(record.to)) == true
            else {
                throw UndoError(file: record.from.lastPathComponent, underlying: "ist schon vorhanden / already exists",
                                remaining: remaining)
            }
            do {
                try mover(record.to, record.from)
            } catch {
                throw UndoError(file: record.to.lastPathComponent, underlying: error.localizedDescription,
                                remaining: remaining)
            }
        }
    }

    /// Wo ein Eintrag nach dem Umbenennen liegt – berücksichtigt auch umbenannte übergeordnete Ordner.
    public static func finalURL(of original: URL, after operations: [RenameOperation]) -> URL {
        var names: [String: String] = [:]
        for operation in operations { names[operation.source.standardizedFileURL.path] = operation.newName }
        let components = original.standardizedFileURL.pathComponents
        var oldPath = URL(fileURLWithPath: "/")
        var newPath = URL(fileURLWithPath: "/")
        for component in components.dropFirst() {
            oldPath.appendPathComponent(component)
            newPath.appendPathComponent(names[oldPath.path] ?? component)
        }
        return newPath
    }

    /// Aufnahmedatum eines Fotos aus den EXIF-Daten, falls vorhanden.
    public static func captureDate(of url: URL) -> Date? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any],
              let text = (exif[kCGImagePropertyExifDateTimeOriginal] ?? exif[kCGImagePropertyExifDateTimeDigitized])
                as? String else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        return formatter.date(from: text)
    }

    /// Nimmt die bis zum Fehler ausgeführten Schritte zurück. Rückgabe: Orte der Dateien, die nicht zurückkonnten.
    /// Ein misslungener Schritt hält die übrigen nicht auf – jede Datei, die zurück kann, soll zurück.
    private static func rollback(_ records: [RenameRecord], mover: Mover) -> [URL] {
        var stuck: [RenameRecord] = []
        for record in records.reversed() {
            do { try mover(record.to, record.from) } catch { stuck.insert(record, at: 0) }
        }
        // Der jetzige Ort: Blieb auch ein übergeordneter Ordner auf seinem neuen Namen, liegt die Datei darin.
        // Liegt eine Datei noch auf einem Zwischennamen, ist der Ort sichtbar und enthält den alten Namen.
        // Ging eine Datei über einen Zwischennamen weiter, zählt nur ihr letzter Ort.
        return stuck.enumerated().compactMap { index, record in
            var path = record.to.standardizedFileURL.path
            for later in stuck[(index + 1)...] {
                let from = later.from.standardizedFileURL.path, to = later.to.standardizedFileURL.path
                if path == from { return nil }
                if path.hasPrefix(from + "/") { path = to + "/" + path.dropFirst(from.count + 1) }
            }
            return URL(fileURLWithPath: path)
        }
    }

    /// Zwischenname für eine Datei, die ausweichen muss (Tausch, Kette, nur andere Groß-/Kleinschreibung): sichtbar
    /// und mit dem bisherigen Namen darin, damit man die Datei findet, falls der Lauf unterbrochen wird.
    static func parkingURL(for source: URL) -> URL {
        let tag = UUID().uuidString.prefix(8)
        let name = "ren-dodo-\(tag)-\(source.lastPathComponent)"
        return source.deletingLastPathComponent()
            .appendingPathComponent(name.utf8.count <= 255 ? name : "ren-dodo-\(UUID().uuidString)")
    }

    private static func identifier(_ url: URL) -> NSObjectProtocol? {
        var fresh = url
        fresh.removeAllCachedResourceValues()
        return (try? fresh.resourceValues(forKeys: [.fileResourceIdentifierKey]))?.fileResourceIdentifier
            as? NSObjectProtocol
    }
}
