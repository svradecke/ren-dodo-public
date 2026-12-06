import AppKit
import RenameKit
import SwiftUI

/// Oberflächentexte: deutsch, wenn der Mac deutsch eingestellt ist, sonst englisch.
let isGerman = (Locale.preferredLanguages.first ?? "de").hasPrefix("de")
func L(_ de: String, _ en: String) -> String { isGerman ? de : en }

/// Was sich auf Liste und Schritte ziehen lässt: Dateien aus dem Finder (`url`) oder eine Zeile bzw. ein Schritt
/// des eigenen Fensters (`text`, als „item:<ID>“ oder „step:<ID>“).
struct ListDrop: Transferable {
    var url: URL?
    var text: String?

    static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation(importing: { (url: URL) in ListDrop(url: url) })
        ProxyRepresentation(importing: { (text: String) in ListDrop(text: text) })
    }

    static func item(_ id: UUID) -> String { "item:" + id.uuidString }
    static func step(_ id: UUID) -> String { "step:" + id.uuidString }

    func id(_ prefix: String) -> UUID? {
        guard let text, text.hasPrefix(prefix) else { return nil }
        return UUID(uuidString: String(text.dropFirst(prefix.count)))
    }
}

enum AppInfo {
    static let name = "ren-dodo"
    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–" }
    static var build: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "–" }
    static var copyright: String { Bundle.main.object(forInfoDictionaryKey: "NSHumanReadableCopyright") as? String ?? "" }
    /// „ren-dodo 1.0 (Build 12) · © 2026 …“ – steht unten im Fenster.
    static var line: String { "\(name) \(version) (Build \(build)) · \(copyright)" }

    /// Seite mit Download, Hilfe, Datenschutz und Nutzungsbedingungen.
    static var website: URL { URL(string: L("https://fu-sion.info/ren-dodo/", "https://fu-sion.info/ren-dodo/en/"))! }

    /// Quelltext im öffentlichen Repository.
    static var sourceURL: URL { URL(string: "https://github.com/svradecke/ren-dodo-public")! }

    /// „Über ren-dodo“: das übliche Fenster, ergänzt um den Hinweis, dass das Programm kostenlos ist.
    @MainActor static func showAbout() {
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        let base: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
            .foregroundColor: NSColor.labelColor,
            .paragraphStyle: style,
        ]
        let credits = NSMutableAttributedString(
            string: L("Kostenlose Software. Es gelten die Nutzungsbedingungen:\n",
                      "Free software, provided at no charge. The terms of use apply:\n"), attributes: base)
        var link = base
        link[.link] = website
        credits.append(NSAttributedString(string: website.absoluteString.replacingOccurrences(of: "https://", with: ""),
                                          attributes: link))
        credits.append(NSAttributedString(
            string: L("\nren-dodo ist Open Source (MIT-Lizenz): ", "\nren-dodo is open source (MIT License): "), attributes: base))
        var sourceLink = base
        sourceLink[.link] = sourceURL
        credits.append(NSAttributedString(string: L("Quelltext auf GitHub", "Source code on GitHub"), attributes: sourceLink))
        credits.append(NSAttributedString(
            string: L("\nLizenzen enthaltener Software: Menü „Hilfe“ ▸ „Lizenzen“.",
                      "\nLicenses of included software: menu “Help” ▸ “Licenses”."), attributes: base))
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
        NSApp.activate(ignoringOtherApps: true)
    }
}

extension StepType {
    var title: String {
        switch self {
        case .replace: return L("Ersetzen", "Replace")
        case .insert: return L("Text einfügen", "Insert Text")
        case .remove: return L("Zeichen entfernen", "Remove Characters")
        case .number: return L("Nummerieren", "Number")
        case .date: return L("Datum einfügen", "Insert Date")
        case .pattern: return L("Neuer Name nach Muster", "New Name from Pattern")
        case .changeCase: return L("Groß-/Kleinschreibung", "Change Case")
        case .clean: return L("Bereinigen", "Clean Up")
        case .fileExtension: return L("Erweiterung ändern", "Change Extension")
        }
    }

    var symbol: String {
        switch self {
        case .replace: return "arrow.left.arrow.right"
        case .insert: return "text.insert"
        case .remove: return "delete.left"
        case .number: return "number"
        case .date: return "calendar"
        case .pattern: return "curlybraces"
        case .changeCase: return "textformat"
        case .clean: return "sparkles"
        case .fileExtension: return "doc.badge.ellipsis"
        }
    }
}

extension NameProblem {
    var text: String {
        switch self {
        case .empty: return L("Der Name wäre leer.", "The name would be empty.")
        case .invalidCharacters: return L("Der Name enthält „/“ oder „:“ – das ist nicht erlaubt.",
                                          "The name contains “/” or “:”, which is not allowed.")
        case .tooLong: return L("Der Name ist zu lang.", "The name is too long.")
        case .duplicate: return L("Mehrere Einträge bekämen diesen Namen.", "Several items would get this name.")
        case .exists: return L("Im Ordner gibt es schon eine Datei mit diesem Namen.",
                               "The folder already contains a file with this name.")
        }
    }
}
