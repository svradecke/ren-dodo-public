import XCTest
@testable import RenameKit

/// Umbenennen auf der Platte, in einem Wegwerf-Ordner.
final class RenamerTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("rendodo-\(UUID().uuidString)")
            .resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: root)
    }

    @discardableResult
    private func file(_ path: String, _ content: String? = nil) throws -> URL {
        let url = root.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try (content ?? path).write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func names(_ folder: String = "") throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent(folder).path).sorted()
    }

    private func content(_ path: String) throws -> String {
        try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    func testSimpleRenameAndUndo() throws {
        let a = try file("a.txt"), b = try file("b.txt")
        let records = try Renamer.perform([RenameOperation(source: a, newName: "1.txt"),
                                           RenameOperation(source: b, newName: "2.txt")])
        XCTAssertEqual(try names(), ["1.txt", "2.txt"])
        XCTAssertEqual(try content("1.txt"), "a.txt")
        try Renamer.undo(records)
        XCTAssertEqual(try names(), ["a.txt", "b.txt"])
    }

    func testSwapAndChain() throws {
        let a = try file("a.txt"), b = try file("b.txt"), c = try file("c.txt")
        let operations = [RenameOperation(source: a, newName: "b.txt"), RenameOperation(source: b, newName: "a.txt"),
                          RenameOperation(source: c, newName: "d.txt")]
        XCTAssertTrue(Renamer.occupied(operations).isEmpty)
        let records = try Renamer.perform(operations)
        XCTAssertEqual(try names(), ["a.txt", "b.txt", "d.txt"])
        XCTAssertEqual(try content("a.txt"), "b.txt")
        XCTAssertEqual(try content("b.txt"), "a.txt")
        try Renamer.undo(records)
        XCTAssertEqual(try names(), ["a.txt", "b.txt", "c.txt"])
        XCTAssertEqual(try content("a.txt"), "a.txt")
    }

    func testCaseOnlyChange() throws {
        let a = try file("foto.JPG")
        let operation = RenameOperation(source: a, newName: "Foto.jpg")
        XCTAssertTrue(Renamer.occupied([operation]).isEmpty)
        let records = try Renamer.perform([operation])
        XCTAssertEqual(try names(), ["Foto.jpg"])
        try Renamer.undo(records)
        XCTAssertEqual(try names(), ["foto.JPG"])
    }

    func testOccupiedByForeignFile() throws {
        let a = try file("a.txt")
        try file("vorhanden.txt")
        let operations = [RenameOperation(source: a, newName: "vorhanden.txt")]
        XCTAssertEqual(Renamer.occupied(operations), [0])
        // Wird trotzdem ausgeführt, bleibt alles beim Alten und nichts geht verloren.
        XCTAssertThrowsError(try Renamer.perform(operations))
        XCTAssertEqual(try names(), ["a.txt", "vorhanden.txt"])
        XCTAssertEqual(try content("a.txt"), "a.txt")
        XCTAssertEqual(try content("vorhanden.txt"), "vorhanden.txt")
    }

    func testFailureRollsBackEarlierRenames() throws {
        let a = try file("a.txt"), b = try file("b.txt")
        try file("belegt.txt")
        XCTAssertThrowsError(try Renamer.perform([RenameOperation(source: a, newName: "neu.txt"),
                                                  RenameOperation(source: b, newName: "belegt.txt")]))
        XCTAssertEqual(try names(), ["a.txt", "b.txt", "belegt.txt"])
    }

    func testFolderAndItsContents() throws {
        let inner = try file("Ordner/a.txt")
        let folder = root.appendingPathComponent("Ordner")
        let operations = [RenameOperation(source: folder, newName: "Neu"), RenameOperation(source: inner, newName: "b.txt")]
        let records = try Renamer.perform(operations)
        XCTAssertEqual(try names(), ["Neu"])
        XCTAssertEqual(try names("Neu"), ["b.txt"])
        XCTAssertEqual(Renamer.finalURL(of: inner, after: operations).path, root.appendingPathComponent("Neu/b.txt").path)
        XCTAssertEqual(Renamer.finalURL(of: folder, after: operations).path, root.appendingPathComponent("Neu").path)
        try Renamer.undo(records)
        XCTAssertEqual(try names("Ordner"), ["a.txt"])
    }

    // MARK: - Fehlerfälle (Datensicherheit, Bericht Docs/Reports/2026-12-Datensicherheit.md)

    /// Inhalt aller Dateien im Ordner (rekursiv), Name → Inhalt. Damit lässt sich prüfen, dass nichts verloren ging.
    private func snapshot() throws -> [String: String] {
        var result: [String: String] = [:]
        let enumerator = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.isDirectoryKey])!
        for case let url as URL in enumerator where (try url.resourceValues(forKeys: [.isDirectoryKey])).isDirectory == false {
            let path = url.resolvingSymlinksInPath().path
            XCTAssertTrue(path.hasPrefix(root.path + "/"), path)
            result[String(path.dropFirst(root.path.count))] = try String(contentsOf: url, encoding: .utf8)
        }
        return result
    }

    /// Ein Mover, der beim `failAt`-ten Aufruf (ab 0) mit „Datenträger voll“ scheitert – oder bei jedem Aufruf ab
    /// `failFrom`, um auch das Zurücknehmen scheitern zu lassen.
    private func failingMover(failAt: Int, failFrom: Int = .max) -> Renamer.Mover {
        var calls = 0
        return { from, to in
            defer { calls += 1 }
            if calls == failAt || calls >= failFrom { throw NSError(domain: NSPOSIXErrorDomain, code: Int(ENOSPC)) }
            try Renamer.exclusiveMove(from, to)
        }
    }

    /// Ein Stapel mit allem, was über Zwischennamen läuft: Tausch, Ringtausch, Kette, nur andere
    /// Groß-/Kleinschreibung, Ordner samt Inhalt.
    private func mixedBatch() throws -> [RenameOperation] {
        let a = try file("a.txt"), b = try file("b.txt")
        let x = try file("x.txt"), y = try file("y.txt"), z = try file("z.txt")
        let photo = try file("foto.JPG"), chain = try file("k1.txt")
        let inner = try file("Ordner/innen.txt")
        return [
            RenameOperation(source: a, newName: "b.txt"), RenameOperation(source: b, newName: "a.txt"),
            RenameOperation(source: x, newName: "y.txt"), RenameOperation(source: y, newName: "z.txt"),
            RenameOperation(source: z, newName: "x.txt"),
            RenameOperation(source: photo, newName: "Foto.jpg"),
            RenameOperation(source: chain, newName: "k2.txt"),
            RenameOperation(source: inner, newName: "neu.txt"),
            RenameOperation(source: root.appendingPathComponent("Ordner"), newName: "Neu"),
        ]
    }

    private func resetFolder(to state: [String: String]) throws {
        try FileManager.default.removeItem(at: root)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        for (path, text) in state { try file(String(path.dropFirst()), text) }
    }

    /// Abbruch (simuliert: Datenträger voll) an jeder einzelnen Stelle des Stapels: Danach liegt jede Datei wieder
    /// unter ihrem alten Namen, mit unverändertem Inhalt, und kein Zwischenname bleibt zurück.
    func testAbortAtEveryStepRestoresEverything() throws {
        let operations = try mixedBatch()
        let before = try snapshot()
        var moves = 0
        let records = try Renamer.perform(operations) { from, to in moves += 1; try Renamer.exclusiveMove(from, to) }
        XCTAssertGreaterThan(moves, operations.count)   // Tausch, Ring und Schreibweise laufen über Zwischennamen
        XCTAssertEqual(Set(try snapshot().values), Set(before.values))
        try Renamer.undo(records)
        XCTAssertEqual(try snapshot(), before)

        for failAt in 0..<moves {
            XCTAssertThrowsError(try Renamer.perform(operations, mover: failingMover(failAt: failAt))) { error in
                XCTAssertEqual((error as? RenameError)?.unrestored, [], "Abbruch bei Schritt \(failAt)")
            }
            XCTAssertEqual(try snapshot(), before, "Abbruch bei Schritt \(failAt)")
        }
    }

    /// Scheitert auch das Zurücknehmen, geht trotzdem nichts verloren: Jede Datei ist noch da, der Fehler nennt
    /// die, die nicht zurückkonnten, und Zwischennamen sind sichtbar und enthalten den alten Namen.
    func testFailingRollbackLosesNothingAndReportsWhere() throws {
        let operations = try mixedBatch()
        let before = try snapshot()
        for failAt in 1..<12 {
            try resetFolder(to: before)
            do {
                _ = try Renamer.perform(operations, mover: failingMover(failAt: failAt, failFrom: failAt))
                XCTFail("Fehler erwartet")
            } catch let error as RenameError {
                let now = try snapshot()
                XCTAssertEqual(now.values.sorted(), before.values.sorted(), "Abbruch bei Schritt \(failAt)")
                XCTAssertFalse(error.unrestored.isEmpty, "Abbruch bei Schritt \(failAt): \(error.localizedDescription)")
                guard !error.unrestored.isEmpty else { continue }
                for url in error.unrestored {
                    XCTAssertTrue(FileManager.default.fileExists(atPath: url.path), "\(failAt): \(url.path)")
                    XCTAssertFalse(url.lastPathComponent.hasPrefix("."), "Zwischenname muss sichtbar sein")
                }
                XCTAssertTrue(error.localizedDescription.contains(error.unrestored[0].path))
            }
        }
    }

    /// Zwei Einträge bekommen denselben Namen – auch nur in anderer Schreibweise. Der Renamer verweigert das selbst
    /// dann, wenn die Vorschau es durchließe.
    func testTwoFilesSameTargetName() throws {
        let a = try file("a.txt"), b = try file("b.txt")
        let before = try snapshot()
        XCTAssertThrowsError(try Renamer.perform([RenameOperation(source: a, newName: "gleich.txt"),
                                                  RenameOperation(source: b, newName: "gleich.txt")]))
        XCTAssertEqual(try snapshot(), before)
        XCTAssertThrowsError(try Renamer.perform([RenameOperation(source: a, newName: "Gleich.txt"),
                                                  RenameOperation(source: b, newName: "gleich.TXT")]))
        XCTAssertEqual(try snapshot(), before)
    }

    /// Fremde Datei, deren Name sich nur in der Schreibweise unterscheidet (APFS unterscheidet sie nicht).
    func testOccupiedByForeignFileDifferentCase() throws {
        let a = try file("a.txt")
        try file("Vorhanden.txt")
        let operations = [RenameOperation(source: a, newName: "vorhanden.TXT")]
        let before = try snapshot()
        XCTAssertEqual(Renamer.occupied(operations), [0])
        XCTAssertThrowsError(try Renamer.perform(operations))
        XCTAssertEqual(try snapshot(), before)
    }

    /// Taucht zwischen Prüfung und Umbenennen eine Datei mit dem Zielnamen auf, wird sie nicht überschrieben.
    func testExclusiveMoveNeverOverwrites() throws {
        let a = try file("a.txt"), b = try file("b.txt")
        XCTAssertThrowsError(try Renamer.exclusiveMove(a, b))
        XCTAssertEqual(try content("a.txt"), "a.txt")
        XCTAssertEqual(try content("b.txt"), "b.txt")
        // Nur andere Schreibweise derselben Datei ist erlaubt.
        try Renamer.exclusiveMove(a, root.appendingPathComponent("A.txt"))
        XCTAssertEqual(try names(), ["A.txt", "b.txt"])
    }

    /// Echter Rechtefehler mitten im Stapel (zweiter Ordner schreibgeschützt): Der erste Ordner wird zurückgenommen.
    func testPermissionErrorMidBatchRestoresEverything() throws {
        let a = try file("eins/a.txt"), b = try file("zwei/b.txt")
        let locked = root.appendingPathComponent("zwei")
        let before = try snapshot()
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: locked.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: locked.path) }
        XCTAssertThrowsError(try Renamer.perform([RenameOperation(source: a, newName: "a2.txt"),
                                                  RenameOperation(source: b, newName: "b2.txt")]))
        XCTAssertEqual(try snapshot(), before)
    }

    /// „Rückgängig“ scheitert, weil der alte Name inzwischen belegt ist: Nichts wird überschrieben, `remaining`
    /// enthält den offenen Rest, und nach dem Beheben setzt ein zweiter Versuch genau dort fort.
    func testUndoBlockedThenResumed() throws {
        let operations = try mixedBatch()
        let before = try snapshot()
        let records = try Renamer.perform(operations)
        let blocker = try file("k1.txt", "fremd")   // der alte Name von k2.txt ist jetzt belegt
        var remaining = records
        XCTAssertThrowsError(try Renamer.undo(records)) { error in
            remaining = (error as? UndoError)?.remaining ?? []
        }
        XCTAssertFalse(remaining.isEmpty)
        XCTAssertLessThan(remaining.count, records.count)   // was vor dem Hindernis lag, ist schon zurück
        XCTAssertEqual(try content("k1.txt"), "fremd")
        XCTAssertEqual(try content("k2.txt"), "k1.txt")
        try FileManager.default.removeItem(at: blocker)
        try Renamer.undo(remaining)
        XCTAssertEqual(try snapshot(), before)
    }

    /// Mitten im „Rückgängig“ scheitert ein Schritt: Es setzt danach dort fort, und am Ende ist alles wie vorher.
    func testUndoAbortAtEveryStepCanBeResumed() throws {
        let operations = try mixedBatch()
        let before = try snapshot()
        let count = try Renamer.perform(operations).count
        for failAt in 0..<count {
            try resetFolder(to: before)
            let records = try Renamer.perform(operations)
            var remaining: [RenameRecord] = []
            XCTAssertThrowsError(try Renamer.undo(records, mover: failingMover(failAt: failAt))) { error in
                remaining = (error as? UndoError)?.remaining ?? []
            }
            XCTAssertEqual(remaining.count, count - failAt)
            try Renamer.undo(remaining)
            XCTAssertEqual(try snapshot(), before, "Abbruch bei Schritt \(failAt)")
        }
    }

    func testUnchangedNamesAreSkipped() throws {
        let a = try file("a.txt")
        XCTAssertTrue(try Renamer.perform([RenameOperation(source: a, newName: "a.txt")]).isEmpty)
    }
}
