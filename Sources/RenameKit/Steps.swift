import Foundation

/// Art eines Umbenennungsschritts. Die Reihenfolge hier ist die Reihenfolge im „Schritt hinzufügen“-Menü.
public enum StepType: String, Codable, CaseIterable, Sendable {
    case replace, insert, remove, number, date, pattern, changeCase, clean, fileExtension
}

public enum Place: String, Codable, CaseIterable, Sendable {
    case prefix, suffix, replaceName
}

public enum InsertPosition: String, Codable, CaseIterable, Sendable {
    case start, end, index
}

public enum CaseStyle: String, Codable, CaseIterable, Sendable {
    case lower, upper, title, sentence
}

public enum DateSource: String, Codable, CaseIterable, Sendable {
    /// Aufnahmedatum aus dem Foto (EXIF); fehlt es, das Erstellungsdatum.
    case captured, created, modified
}

public enum SpaceHandling: String, Codable, CaseIterable, Sendable {
    case keep, underscore, hyphen, remove
}

public enum ExtensionMode: String, Codable, CaseIterable, Sendable {
    case lower, upper, replace, remove
}

/// Ein Schritt der Umbenennungskette. Bewusst flach gehalten (alle Optionen in einem Typ): das macht Bindungen in
/// der Oberfläche und das Speichern als Vorlage einfach. Jeder Schritt nutzt nur die Felder seiner Art.
public struct RenameStep: Codable, Identifiable, Equatable, Sendable {
    public var id = UUID()
    public var type: StepType
    public var enabled = true

    // Ersetzen
    public var find = ""
    public var replacement = ""
    public var caseSensitive = false
    public var useRegex = false
    public var firstOnly = false

    // Einfügen
    public var text = ""
    public var insertPosition = InsertPosition.start
    /// Zeichen Abstand vom Anfang (bzw. vom Ende, wenn `fromEnd`).
    public var index = 0
    /// Gilt für „Einfügen an Stelle“ und „Entfernen“.
    public var fromEnd = false

    // Entfernen: ab dem wievielten Zeichen (1 = erstes) und wie viele.
    public var removeFrom = 1
    public var removeCount = 1

    // Nummerieren
    public var start = 1
    public var increment = 1
    public var digits = 3
    public var perFolder = false

    // Nummerieren und Datum
    public var place = Place.suffix
    public var separator = "_"

    // Datum
    public var dateSource = DateSource.captured
    public var dateFormat = "yyyy-MM-dd"
    /// Das Format ist von Hand eingegeben (sonst eines aus der Auswahl). Gilt auch für das Datum im Muster.
    public var customDateFormat = false

    // Neuer Name nach Muster: Text mit Platzhaltern, siehe `RenameEngine.fill`. Nummer und Datum nutzen die
    // Felder oben (`start`, `increment`, `digits`, `perFolder`, `dateSource`, `dateFormat`).
    public var pattern = "{name}"

    // Schreibweise
    public var caseStyle = CaseStyle.lower

    // Bereinigen
    public var trim = true
    public var collapseSpaces = true
    public var spaces = SpaceHandling.keep
    public var transliterate = false
    public var removeSpecial = false

    // Erweiterung
    public var extensionMode = ExtensionMode.lower
    public var newExtension = ""

    public init(type: StepType) {
        self.type = type
        if type == .date { place = .prefix }
    }

    /// Vorlagen und die gemerkten Schritte stammen oft aus einer älteren Fassung: Was dort fehlt, bekommt den
    /// Vorgabewert. Ohne das ließe ein neues Feld alle gesicherten Vorlagen unlesbar werden.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(type: try c.decode(StepType.self, forKey: .type))
        func value<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            (try? c.decodeIfPresent(T.self, forKey: key)) ?? fallback
        }
        id = value(.id, id)
        enabled = value(.enabled, enabled)
        find = value(.find, find)
        replacement = value(.replacement, replacement)
        caseSensitive = value(.caseSensitive, caseSensitive)
        useRegex = value(.useRegex, useRegex)
        firstOnly = value(.firstOnly, firstOnly)
        text = value(.text, text)
        insertPosition = value(.insertPosition, insertPosition)
        index = value(.index, index)
        fromEnd = value(.fromEnd, fromEnd)
        removeFrom = value(.removeFrom, removeFrom)
        removeCount = value(.removeCount, removeCount)
        start = value(.start, start)
        increment = value(.increment, increment)
        digits = value(.digits, digits)
        perFolder = value(.perFolder, perFolder)
        place = value(.place, place)
        separator = value(.separator, separator)
        dateSource = value(.dateSource, dateSource)
        dateFormat = value(.dateFormat, dateFormat)
        customDateFormat = value(.customDateFormat, customDateFormat)
        pattern = value(.pattern, pattern)
        caseStyle = value(.caseStyle, caseStyle)
        trim = value(.trim, trim)
        collapseSpaces = value(.collapseSpaces, collapseSpaces)
        spaces = value(.spaces, spaces)
        transliterate = value(.transliterate, transliterate)
        removeSpecial = value(.removeSpecial, removeSpecial)
        extensionMode = value(.extensionMode, extensionMode)
        newExtension = value(.newExtension, newExtension)
    }

    /// Fehlermeldung des regulären Ausdrucks, falls er sich nicht übersetzen lässt.
    public var regexError: String? {
        guard type == .replace, useRegex, !find.isEmpty else { return nil }
        do {
            _ = try NSRegularExpression(pattern: find)
            return nil
        } catch {
            return (error as NSError).localizedDescription
        }
    }

    /// Braucht dieser Schritt das Aufnahmedatum aus den Bilddateien?
    public var needsCaptureDate: Bool {
        guard enabled, dateSource == .captured else { return false }
        return type == .date || (type == .pattern && usesDate)
    }

    /// Kommt im Muster eine Nummer bzw. ein Datum vor? Die Oberfläche zeigt die Einstellungen dazu nur dann.
    public var usesNumber: Bool { RenameEngine.placeholders(in: pattern).contains(.number) }
    public var usesDate: Bool { RenameEngine.placeholders(in: pattern).contains(.date) }
}

/// Was die Regeln über eine Datei wissen müssen. Der Name ist in Stamm und Erweiterung getrennt; Ordner und
/// Dateien ohne Punkt haben eine leere Erweiterung.
public struct FileFacts: Equatable, Sendable {
    public var stem: String
    public var ext: String
    /// Pfad des enthaltenden Ordners – für „je Ordner neu zählen“ und die Prüfung auf doppelte Namen.
    public var folder: String
    public var created: Date?
    public var modified: Date?
    public var captured: Date?

    public init(stem: String, ext: String, folder: String = "", created: Date? = nil, modified: Date? = nil,
                captured: Date? = nil) {
        self.stem = stem
        self.ext = ext
        self.folder = folder
        self.created = created
        self.modified = modified
        self.captured = captured
    }

    /// Zerlegt einen Dateinamen. Ordnernamen werden nicht zerlegt („Urlaub 2.5“ bleibt ganz).
    public init(fileName: String, isDirectory: Bool, folder: String = "", created: Date? = nil,
                modified: Date? = nil, captured: Date? = nil) {
        // Namen von älteren Laufwerken liegen zerlegt vor (a + ¨); zusammengesetzt findet „ä“ auch „ä“.
        let name = fileName.precomposedStringWithCanonicalMapping
        let ns = name as NSString
        let ext = isDirectory ? "" : ns.pathExtension
        // „.gitignore“ hat keine Erweiterung, sondern ist ein Name mit Punkt davor.
        let stem = ext.isEmpty ? name : ns.deletingPathExtension
        self.init(stem: stem.isEmpty ? name : stem, ext: stem.isEmpty ? "" : ext, folder: folder, created: created,
                  modified: modified, captured: captured)
    }

    public var fileName: String { ext.isEmpty ? stem : stem + "." + ext }
}
