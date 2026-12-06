import XCTest
@testable import RenameKit

final class EngineTests: XCTestCase {
    private func facts(_ names: [String], folder: String = "/a") -> [FileFacts] {
        names.map { FileFacts(fileName: $0, isDirectory: false, folder: folder) }
    }

    private func run(_ names: [String], _ configure: (inout RenameStep) -> Void, type: StepType) -> [String] {
        var step = RenameStep(type: type)
        configure(&step)
        return RenameEngine.newNames(for: facts(names), steps: [step])
    }

    func testSplitsNameAndExtension() {
        XCTAssertEqual(FileFacts(fileName: "Foto.JPG", isDirectory: false).stem, "Foto")
        XCTAssertEqual(FileFacts(fileName: "Foto.JPG", isDirectory: false).ext, "JPG")
        XCTAssertEqual(FileFacts(fileName: "archiv.tar.gz", isDirectory: false).stem, "archiv.tar")
        XCTAssertEqual(FileFacts(fileName: ".gitignore", isDirectory: false).fileName, ".gitignore")
        XCTAssertEqual(FileFacts(fileName: ".gitignore", isDirectory: false).ext, "")
        XCTAssertEqual(FileFacts(fileName: "Urlaub 2.5", isDirectory: true).stem, "Urlaub 2.5")
        XCTAssertEqual(FileFacts(fileName: "LIESMICH", isDirectory: false).fileName, "LIESMICH")
    }

    func testReplacePlain() {
        XCTAssertEqual(run(["IMG_001.jpg", "img_002.jpg"], { $0.find = "IMG_"; $0.replacement = "Urlaub " }, type: .replace),
                       ["Urlaub 001.jpg", "Urlaub 002.jpg"])
        XCTAssertEqual(run(["IMG_001.jpg", "img_002.jpg"],
                           { $0.find = "IMG_"; $0.replacement = "U"; $0.caseSensitive = true }, type: .replace),
                       ["U001.jpg", "img_002.jpg"])
        // Sonderzeichen sind ohne „Regulärer Ausdruck“ wörtlich gemeint, auch im Ersatztext.
        XCTAssertEqual(run(["a.b (1).txt"], { $0.find = " (1)"; $0.replacement = "$1" }, type: .replace), ["a.b$1.txt"])
        XCTAssertEqual(run(["a-a-a.txt"], { $0.find = "a"; $0.replacement = "b"; $0.firstOnly = true }, type: .replace),
                       ["b-a-a.txt"])
        // Die Erweiterung bleibt unberührt.
        XCTAssertEqual(run(["jpg.jpg"], { $0.find = "jpg"; $0.replacement = "x" }, type: .replace), ["x.jpg"])
    }

    func testReplaceRegex() {
        XCTAssertEqual(run(["2024-03-09 Rechnung.pdf"],
                           { $0.find = #"(\d{4})-(\d{2})-(\d{2})"#; $0.replacement = "$3.$2.$1"; $0.useRegex = true },
                           type: .replace), ["09.03.2024 Rechnung.pdf"])
        var broken = RenameStep(type: .replace)
        broken.find = "(["
        broken.useRegex = true
        XCTAssertNotNil(broken.regexError)
        XCTAssertEqual(RenameEngine.newNames(for: facts(["a.txt"]), steps: [broken]), ["a.txt"])
    }

    func testInsertAndRemove() {
        XCTAssertEqual(run(["abc.txt"], { $0.text = "X"; $0.insertPosition = .start }, type: .insert), ["Xabc.txt"])
        XCTAssertEqual(run(["abc.txt"], { $0.text = "X"; $0.insertPosition = .end }, type: .insert), ["abcX.txt"])
        XCTAssertEqual(run(["abc.txt"], { $0.text = "X"; $0.insertPosition = .index; $0.index = 1 }, type: .insert),
                       ["aXbc.txt"])
        XCTAssertEqual(run(["abc.txt"], { $0.text = "X"; $0.insertPosition = .index; $0.index = 1; $0.fromEnd = true },
                           type: .insert), ["abXc.txt"])
        XCTAssertEqual(run(["abc.txt"], { $0.text = "X"; $0.insertPosition = .index; $0.index = 99 }, type: .insert),
                       ["abcX.txt"])

        XCTAssertEqual(run(["IMG_1234.jpg"], { $0.removeFrom = 1; $0.removeCount = 4 }, type: .remove), ["1234.jpg"])
        XCTAssertEqual(run(["IMG_1234.jpg"], { $0.removeFrom = 1; $0.removeCount = 2; $0.fromEnd = true }, type: .remove),
                       ["IMG_12.jpg"])
        XCTAssertEqual(run(["abcdef.txt"], { $0.removeFrom = 2; $0.removeCount = 2; $0.fromEnd = true }, type: .remove),
                       ["abcf.txt"])
        XCTAssertEqual(run(["ab.txt"], { $0.removeFrom = 2; $0.removeCount = 9 }, type: .remove), ["a.txt"])
        XCTAssertEqual(run(["ab.txt"], { $0.removeFrom = 5; $0.removeCount = 1 }, type: .remove), ["ab.txt"])
    }

    func testNumbering() {
        XCTAssertEqual(run(["a.jpg", "b.jpg", "c.jpg"], { _ in }, type: .number), ["a_001.jpg", "b_002.jpg", "c_003.jpg"])
        XCTAssertEqual(run(["a.jpg", "b.jpg"],
                           { $0.place = .prefix; $0.start = 10; $0.increment = 5; $0.digits = 2; $0.separator = " " },
                           type: .number), ["10 a.jpg", "15 b.jpg"])
        XCTAssertEqual(run(["a.jpg", "b.jpg"], { $0.place = .replaceName; $0.digits = 1 }, type: .number),
                       ["1.jpg", "2.jpg"])
    }

    func testNumberingPerFolder() {
        var step = RenameStep(type: .number)
        step.perFolder = true
        step.digits = 1
        let files = [FileFacts(fileName: "a.txt", isDirectory: false, folder: "/x"),
                     FileFacts(fileName: "b.txt", isDirectory: false, folder: "/y"),
                     FileFacts(fileName: "c.txt", isDirectory: false, folder: "/x")]
        XCTAssertEqual(RenameEngine.newNames(for: files, steps: [step]), ["a_1.txt", "b_1.txt", "c_2.txt"])
    }

    func testDate() {
        var components = DateComponents()
        (components.year, components.month, components.day, components.hour, components.minute) = (2025, 7, 4, 13, 5)
        let date = Calendar.current.date(from: components)!
        var step = RenameStep(type: .date)
        step.dateSource = .modified
        let file = FileFacts(fileName: "Foto.jpg", isDirectory: false, modified: date)
        XCTAssertEqual(RenameEngine.newNames(for: [file], steps: [step]), ["2025-07-04_Foto.jpg"])
        // Doppelpunkte aus dem Format dürfen nicht im Dateinamen landen.
        step.dateFormat = "HH:mm"
        step.place = .suffix
        XCTAssertEqual(RenameEngine.newNames(for: [file], steps: [step]), ["Foto_13-05.jpg"])
        // Aufnahmedatum fehlt: Erstellungsdatum, sonst Änderungsdatum.
        step.dateSource = .captured
        step.dateFormat = "yyyy"
        step.place = .replaceName
        XCTAssertEqual(RenameEngine.newNames(for: [file], steps: [step]), ["2025.jpg"])
        // Kein Datum bekannt: Name bleibt.
        XCTAssertEqual(RenameEngine.newNames(for: facts(["x.jpg"]), steps: [step]), ["x.jpg"])
    }

    func testCustomDateFormat() {
        var components = DateComponents()
        (components.year, components.month, components.day, components.hour, components.minute) = (2025, 7, 4, 13, 5)
        let date = Calendar.current.date(from: components)!
        let file = FileFacts(fileName: "Foto.jpg", isDirectory: false, modified: date)
        var step = RenameStep(type: .date)
        step.dateSource = .modified
        step.customDateFormat = true
        step.dateFormat = "dd.MM.yy 'um' HH'h'"
        XCTAssertEqual(RenameEngine.newNames(for: [file], steps: [step]), ["04.07.25 um 13h_Foto.jpg"])
        // Schrägstriche aus dem Format dürfen nicht im Dateinamen landen.
        step.dateFormat = "d/M/yyyy"
        XCTAssertEqual(RenameEngine.newNames(for: [file], steps: [step]), ["4-7-2025_Foto.jpg"])
        // Leeres Format: nichts einfügen, auch kein Trennzeichen.
        step.dateFormat = ""
        XCTAssertEqual(RenameEngine.newNames(for: [file], steps: [step]), ["Foto.jpg"])
    }

    func testPattern() {
        var components = DateComponents()
        (components.year, components.month, components.day) = (2025, 7, 4)
        let date = Calendar.current.date(from: components)!
        let files = ["IMG_1.jpg", "IMG_2.jpg"].map {
            FileFacts(fileName: $0, isDirectory: false, folder: "/Bilder/Urlaub", modified: date)
        }
        var step = RenameStep(type: .pattern)
        // Vorgabe: der Name bleibt.
        XCTAssertEqual(RenameEngine.newNames(for: files, steps: [step]), ["IMG_1.jpg", "IMG_2.jpg"])
        step.dateSource = .modified
        step.digits = 2
        step.start = 5
        step.pattern = "{ordner} {datum} {nummer} ({name})"
        XCTAssertEqual(RenameEngine.newNames(for: files, steps: [step]),
                       ["Urlaub 2025-07-04 05 (IMG_1).jpg", "Urlaub 2025-07-04 06 (IMG_2).jpg"])
        // Englische Platzhalter und Großschreibung gelten genauso; mehrfach verwenden ist erlaubt.
        step.pattern = "{Folder}-{NUMBER}-{number}-{date}"
        XCTAssertEqual(RenameEngine.newNames(for: files, steps: [step]).first, "Urlaub-05-05-2025-07-04.jpg")
        // Unbekanntes in Klammern bleibt stehen, damit die Vorschau den Tippfehler zeigt.
        step.pattern = "{nmae}_{nummer}"
        XCTAssertEqual(RenameEngine.newNames(for: files, steps: [step]).first, "{nmae}_05.jpg")
        // Ohne Datum bleibt die Stelle leer.
        step.pattern = "{name}{datum}"
        XCTAssertEqual(RenameEngine.newNames(for: facts(["x.jpg"]), steps: [step]), ["x.jpg"])
        // Die Einstellungen zu Nummer und Datum werden nur gebraucht, wenn der Platzhalter vorkommt.
        XCTAssertFalse(step.usesNumber)
        XCTAssertTrue(step.usesDate)
        step.dateSource = .captured
        XCTAssertTrue(step.needsCaptureDate)
        step.pattern = "{name}"
        XCTAssertFalse(step.needsCaptureDate)
    }

    func testPatternNumbersPerFolder() {
        let files = facts(["a.jpg", "b.jpg"], folder: "/x") + facts(["c.jpg"], folder: "/y")
        var step = RenameStep(type: .pattern)
        step.pattern = "{ordner}{nummer}"
        step.digits = 1
        step.perFolder = true
        XCTAssertEqual(RenameEngine.newNames(for: files, steps: [step]), ["x1.jpg", "x2.jpg", "y1.jpg"])
    }

    /// Vorlagen aus älteren Fassungen kennen die neuen Felder nicht und müssen trotzdem lesbar bleiben.
    func testDecodesStepsFromOlderVersions() throws {
        let old = #"[{"id":"7C2E3C5E-0000-4000-8000-000000000001","type":"replace","enabled":true,"find":"a","replacement":"b"}]"#
        let steps = try JSONDecoder().decode([RenameStep].self, from: Data(old.utf8))
        XCTAssertEqual(steps.first?.find, "a")
        XCTAssertEqual(steps.first?.pattern, "{name}")
        XCTAssertEqual(steps.first?.customDateFormat, false)
        XCTAssertEqual(RenameEngine.newNames(for: facts(["a.txt"]), steps: steps), ["b.txt"])
        // Hin und zurück bleibt ein Schritt derselbe.
        var step = RenameStep(type: .pattern)
        step.pattern = "{datum}_{name}"
        step.customDateFormat = true
        XCTAssertEqual(try JSONDecoder().decode(RenameStep.self, from: JSONEncoder().encode(step)), step)
    }

    /// Gesicherte Vorlagen mit einem Schritt, den diese Fassung nicht kennt (aus einer neueren Fassung): Nur dieser
    /// Eintrag fällt weg, die übrigen bleiben lesbar, und `skipped` sagt, dass die Rohdaten zu sichern sind.
    func testLossyDecodingKeepsReadableEntries() throws {
        let known = try String(decoding: JSONEncoder().encode(RenameStep(type: .clean)), as: UTF8.self)
        let unknown = #"{"type":"zukunft","enabled":true}"#
        let data = Data("[\(known),\(unknown),\(known)]".utf8)
        XCTAssertThrowsError(try JSONDecoder().decode([RenameStep].self, from: data))
        let result = try XCTUnwrap(LossyDecoder.decode(RenameStep.self, from: data))
        XCTAssertEqual(result.items.count, 2)
        XCTAssertEqual(result.skipped, 1)
        XCTAssertNil(LossyDecoder.decode(RenameStep.self, from: Data("kaputt".utf8)))
    }

    func testCase() {
        XCTAssertEqual(run(["Mein FOTO.JPG"], { $0.caseStyle = .lower }, type: .changeCase), ["mein foto.JPG"])
        XCTAssertEqual(run(["Mein FOTO.JPG"], { $0.caseStyle = .upper }, type: .changeCase), ["MEIN FOTO.JPG"])
        XCTAssertEqual(run(["mein FOTO.JPG"], { $0.caseStyle = .title }, type: .changeCase), ["Mein Foto.JPG"])
        XCTAssertEqual(run(["01 mein FOTO.JPG"], { $0.caseStyle = .sentence }, type: .changeCase), ["01 Mein foto.JPG"])
    }

    func testClean() {
        XCTAssertEqual(run(["  Mein   Foto .jpg"], { _ in }, type: .clean), ["Mein Foto.jpg"])
        XCTAssertEqual(run(["Mein Foto.jpg"], { $0.spaces = .underscore }, type: .clean), ["Mein_Foto.jpg"])
        XCTAssertEqual(run(["Größe Überblick café.txt"], { $0.transliterate = true }, type: .clean),
                       ["Groesse Ueberblick cafe.txt"])
        XCTAssertEqual(run(["Bericht #3 [neu]!.txt"], { $0.removeSpecial = true }, type: .clean), ["Bericht 3 neu.txt"])
        // Zerlegt gespeicherte Umlaute (a + Trema) werden wie zusammengesetzte behandelt.
        XCTAssertEqual(run(["Ba\u{308}r.txt"], { $0.transliterate = true }, type: .clean), ["Baer.txt"])
    }

    func testExtension() {
        XCTAssertEqual(run(["a.JPG"], { $0.extensionMode = .lower }, type: .fileExtension), ["a.jpg"])
        XCTAssertEqual(run(["a.jpg"], { $0.extensionMode = .upper }, type: .fileExtension), ["a.JPG"])
        XCTAssertEqual(run(["a.jpeg", "ohne"], { $0.extensionMode = .replace; $0.newExtension = ".jpg" },
                           type: .fileExtension), ["a.jpg", "ohne"])
        XCTAssertEqual(run(["a.jpeg"], { $0.extensionMode = .remove }, type: .fileExtension), ["a"])
    }

    func testChainAndDisabledSteps() {
        var replace = RenameStep(type: .replace)
        replace.find = "IMG_"
        var number = RenameStep(type: .number)
        number.place = .prefix
        number.digits = 2
        var upper = RenameStep(type: .changeCase)
        upper.caseStyle = .upper
        upper.enabled = false
        XCTAssertEqual(RenameEngine.newNames(for: facts(["IMG_a.jpg", "IMG_b.jpg"]), steps: [replace, number, upper]),
                       ["01_a.jpg", "02_b.jpg"])
    }

    func testProblems() {
        let old = ["a.txt", "b.txt", "c.txt", "d.txt", "e.txt"]
        let new = ["x.txt", "X.txt", "", "d/e.txt", "e.txt"]
        let problems = RenameEngine.problems(oldNames: old, newNames: new, folders: Array(repeating: "/a", count: 5))
        XCTAssertEqual(problems, [.duplicate, .duplicate, .empty, .invalidCharacters, nil])
        // Gleicher Name in verschiedenen Ordnern ist in Ordnung.
        XCTAssertEqual(RenameEngine.problems(oldNames: ["a", "b"], newNames: ["x", "x"], folders: ["/1", "/2"]),
                       [nil, nil])
        // Ein unveränderter Eintrag belegt seinen Namen.
        XCTAssertEqual(RenameEngine.problems(oldNames: ["a", "b"], newNames: ["a", "a"], folders: ["/1", "/1"]),
                       [.duplicate, .duplicate])
        XCTAssertEqual(RenameEngine.problems(oldNames: ["a"], newNames: [String(repeating: "ä", count: 200)],
                                             folders: ["/1"]), [.tooLong])
    }
}
