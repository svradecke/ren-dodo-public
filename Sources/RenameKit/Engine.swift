import Foundation

/// Warum ein neuer Name nicht vergeben werden kann.
public enum NameProblem: Equatable, Sendable {
    case empty
    case invalidCharacters
    case tooLong
    /// Zwei Einträge der Liste bekämen im selben Ordner denselben Namen.
    case duplicate
    /// Im Ordner liegt schon eine andere Datei mit diesem Namen.
    case exists
}

/// Platzhalter im Schritt „Neuer Name nach Muster“. Im Muster stehen sie in geschweiften Klammern, deutsch oder
/// englisch, Groß-/Kleinschreibung egal: {name}, {nummer}/{number}, {datum}/{date}, {ordner}/{folder}.
public enum Placeholder: CaseIterable, Sendable {
    case name, number, date, folder

    public var words: [String] {
        switch self {
        case .name: return ["name"]
        case .number: return ["nummer", "number"]
        case .date: return ["datum", "date"]
        case .folder: return ["ordner", "folder"]
        }
    }

    init?(word: String) {
        let word = word.lowercased()
        guard let match = Self.allCases.first(where: { $0.words.contains(word) }) else { return nil }
        self = match
    }
}

public enum RenameEngine {
    /// Wendet die eingeschalteten Schritte der Reihe nach auf alle Einträge an und liefert die neuen Dateinamen
    /// (mit Erweiterung), in der Reihenfolge der Eingabe.
    public static func newNames(for files: [FileFacts], steps: [RenameStep]) -> [String] {
        var current = files
        for step in steps where step.enabled {
            var counters: [String: Int] = [:]
            for i in current.indices {
                let key = step.perFolder ? current[i].folder : ""
                let position = counters[key, default: 0]
                counters[key] = position + 1
                apply(step, to: &current[i], position: position)
            }
        }
        return current.map(\.fileName)
    }

    /// Prüft die neuen Namen ohne Zugriff auf die Platte: leer, unzulässige Zeichen, zu lang, doppelt.
    /// `oldNames` und `folders` laufen parallel zu `newNames`. Unveränderte Einträge zählen bei „doppelt“ mit,
    /// weil sie den Namen im Ordner belegen.
    public static func problems(oldNames: [String], newNames: [String], folders: [String]) -> [NameProblem?] {
        var counts: [String: Int] = [:]
        func key(_ i: Int) -> String { folders[i] + "/" + newNames[i].lowercased() }
        for i in newNames.indices { counts[key(i), default: 0] += 1 }
        return newNames.indices.map { i in
            let name = newNames[i]
            if name == oldNames[i] { return counts[key(i), default: 0] > 1 ? .duplicate : nil }
            if name.isEmpty || name == "." || name == ".." { return .empty }
            if name.contains("/") || name.contains(":") || name.contains("\0") { return .invalidCharacters }
            if name.utf8.count > 255 { return .tooLong }
            if counts[key(i), default: 0] > 1 { return .duplicate }
            return nil
        }
    }

    // MARK: - Einzelne Schritte

    static func apply(_ step: RenameStep, to file: inout FileFacts, position: Int) {
        switch step.type {
        case .replace:
            file.stem = replace(in: file.stem, step: step)
        case .insert:
            file.stem = insert(step.text, into: file.stem, step: step)
        case .remove:
            file.stem = remove(from: file.stem, step: step)
        case .number:
            let number = step.start + position * step.increment
            file.stem = place(padded(number, digits: step.digits), in: file.stem, step: step)
        case .date:
            guard let date = date(for: file, source: step.dateSource) else { return }
            let text = format(date, step.dateFormat)
            // Ein leeres eigenes Format fügt nichts ein – auch kein Trennzeichen.
            guard !text.isEmpty else { return }
            file.stem = place(text, in: file.stem, step: step)
        case .pattern:
            file.stem = fill(step.pattern, file: file, step: step, position: position)
        case .changeCase:
            file.stem = changeCase(file.stem, style: step.caseStyle)
        case .clean:
            file.stem = clean(file.stem, step: step)
        case .fileExtension:
            // Ordner und Dateien ohne Erweiterung bleiben, wie sie sind – außer es wird eine neue gesetzt.
            switch step.extensionMode {
            case .lower: file.ext = file.ext.lowercased()
            case .upper: file.ext = file.ext.uppercased()
            case .remove: file.ext = ""
            case .replace:
                let ext = step.newExtension.trimmingCharacters(in: CharacterSet(charactersIn: ". "))
                if !file.ext.isEmpty { file.ext = ext }
            }
        }
    }

    static func padded(_ number: Int, digits: Int) -> String {
        String(format: "%0\(max(1, min(digits, 12)))d", number)
    }

    private static let placeholderRegex = try! NSRegularExpression(pattern: "\\{([A-Za-z]+)\\}")

    /// Die bekannten Platzhalter, die in einem Muster vorkommen.
    public static func placeholders(in pattern: String) -> Set<Placeholder> {
        let ns = pattern as NSString
        let matches = placeholderRegex.matches(in: pattern, range: NSRange(location: 0, length: ns.length))
        return Set(matches.compactMap { Placeholder(word: ns.substring(with: $0.range(at: 1))) })
    }

    /// Setzt die Platzhalter des Musters ein. Unbekanntes in Klammern bleibt stehen, damit die Vorschau den
    /// Tippfehler zeigt. Fehlt das Datum, bleibt die Stelle leer.
    static func fill(_ pattern: String, file: FileFacts, step: RenameStep, position: Int) -> String {
        let ns = pattern as NSString
        var result = ""
        var cursor = 0
        for match in placeholderRegex.matches(in: pattern, range: NSRange(location: 0, length: ns.length)) {
            guard let placeholder = Placeholder(word: ns.substring(with: match.range(at: 1))) else { continue }
            result += ns.substring(with: NSRange(location: cursor, length: match.range.location - cursor))
            cursor = match.range.location + match.range.length
            switch placeholder {
            case .name: result += file.stem
            case .number: result += padded(step.start + position * step.increment, digits: step.digits)
            case .date: result += date(for: file, source: step.dateSource).map { format($0, step.dateFormat) } ?? ""
            case .folder: result += (file.folder as NSString).lastPathComponent
            }
        }
        return result + ns.substring(from: cursor)
    }

    static func replace(in text: String, step: RenameStep) -> String {
        guard !step.find.isEmpty else { return text }
        let pattern = step.useRegex ? step.find : NSRegularExpression.escapedPattern(for: step.find)
        let template = step.useRegex ? step.replacement
                                     : NSRegularExpression.escapedTemplate(for: step.replacement)
        guard let regex = try? NSRegularExpression(pattern: pattern,
                                                   options: step.caseSensitive ? [] : [.caseInsensitive]) else {
            return text
        }
        let whole = NSRange(text.startIndex..., in: text)
        if step.firstOnly {
            guard let first = regex.firstMatch(in: text, range: whole) else { return text }
            let replacement = regex.replacementString(for: first, in: text, offset: 0, template: template)
            return (text as NSString).replacingCharacters(in: first.range, with: replacement)
        }
        return regex.stringByReplacingMatches(in: text, range: whole, withTemplate: template)
    }

    static func insert(_ addition: String, into text: String, step: RenameStep) -> String {
        switch step.insertPosition {
        case .start: return addition + text
        case .end: return text + addition
        case .index:
            let offset = max(0, min(step.index, text.count))
            let at = step.fromEnd ? text.index(text.endIndex, offsetBy: -offset)
                                  : text.index(text.startIndex, offsetBy: offset)
            return String(text[..<at]) + addition + String(text[at...])
        }
    }

    static func remove(from text: String, step: RenameStep) -> String {
        var characters = Array(text)
        guard step.removeCount > 0, step.removeFrom >= 1, step.removeFrom <= characters.count else { return text }
        let count = min(step.removeCount, characters.count - step.removeFrom + 1)
        if step.fromEnd {
            let upper = characters.count - step.removeFrom + 1
            characters.removeSubrange((upper - count)..<upper)
        } else {
            characters.removeSubrange((step.removeFrom - 1)..<(step.removeFrom - 1 + count))
        }
        return String(characters)
    }

    static func place(_ addition: String, in text: String, step: RenameStep) -> String {
        switch step.place {
        case .prefix: return addition + step.separator + text
        case .suffix: return text + step.separator + addition
        case .replaceName: return addition
        }
    }

    static func date(for file: FileFacts, source: DateSource) -> Date? {
        switch source {
        case .captured: return file.captured ?? file.created ?? file.modified
        case .created: return file.created ?? file.modified
        case .modified: return file.modified ?? file.created
        }
    }

    /// Datum als Text. Das Format folgt den üblichen Kürzeln (yyyy Jahr, MM Monat, dd Tag, HH Stunde, mm Minute,
    /// ss Sekunde); Text in einfachen Anführungszeichen wird wörtlich übernommen.
    public static func format(_ date: Date, _ pattern: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = pattern
        // Doppelpunkt und Schrägstrich sind in Dateinamen nicht erlaubt.
        return formatter.string(from: date).replacingOccurrences(of: ":", with: "-")
            .replacingOccurrences(of: "/", with: "-")
    }

    static func changeCase(_ text: String, style: CaseStyle) -> String {
        switch style {
        case .lower: return text.lowercased()
        case .upper: return text.uppercased()
        case .title: return text.capitalized
        case .sentence:
            let lower = text.lowercased()
            guard let first = lower.firstIndex(where: \.isLetter) else { return lower }
            return lower.replacingCharacters(in: first...first, with: lower[first].uppercased())
        }
    }

    static func clean(_ text: String, step: RenameStep) -> String {
        var result = text
        if step.transliterate {
            for (from, to) in [("ä", "ae"), ("ö", "oe"), ("ü", "ue"), ("Ä", "Ae"), ("Ö", "Oe"), ("Ü", "Ue"),
                               ("ß", "ss"), ("æ", "ae"), ("Æ", "Ae"), ("ø", "o"), ("Ø", "O")] {
                result = result.replacingOccurrences(of: from, with: to)
            }
            result = result.folding(options: .diacriticInsensitive, locale: Locale(identifier: "en_US_POSIX"))
        }
        if step.removeSpecial {
            let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: " -_.()"))
            result = String(String.UnicodeScalarView(result.unicodeScalars.filter(allowed.contains)))
        }
        if step.collapseSpaces {
            result = result.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        }
        if step.trim { result = result.trimmingCharacters(in: .whitespaces) }
        switch step.spaces {
        case .keep: break
        case .underscore: result = result.replacingOccurrences(of: " ", with: "_")
        case .hyphen: result = result.replacingOccurrences(of: " ", with: "-")
        case .remove: result = result.replacingOccurrences(of: " ", with: "")
        }
        return result
    }
}
