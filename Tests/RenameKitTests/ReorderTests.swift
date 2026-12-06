import XCTest
@testable import RenameKit

final class ReorderTests: XCTestCase {
    func testMoveBlock() {
        var list = ["a", "b", "c", "d", "e"]
        list.moveElements(toOffset: 0) { $0 == "c" || $0 == "e" }
        XCTAssertEqual(list, ["c", "e", "a", "b", "d"])
        list = ["a", "b", "c", "d", "e"]
        list.moveElements(toOffset: 4) { $0 == "a" || $0 == "b" }
        XCTAssertEqual(list, ["c", "d", "a", "b", "e"])
        list.moveElements(toOffset: 99) { $0 == "c" }
        XCTAssertEqual(list, ["d", "a", "b", "e", "c"])
        // Auf sich selbst fallen gelassen: nichts ändert sich.
        list = ["a", "b", "c"]
        list.moveElements(toOffset: 1) { $0 == "b" }
        XCTAssertEqual(list, ["a", "b", "c"])
        list.moveElements(toOffset: 2) { $0 == "b" }
        XCTAssertEqual(list, ["a", "b", "c"])
        list.moveElements(toOffset: 1) { _ in false }
        XCTAssertEqual(list, ["a", "b", "c"])
    }

    func testMoveOntoElement() {
        var list = ["a", "b", "c", "d"]
        list.moveElement(at: 0, ontoElementAt: 2)
        XCTAssertEqual(list, ["b", "c", "a", "d"])
        list.moveElement(at: 3, ontoElementAt: 0)
        XCTAssertEqual(list, ["d", "b", "c", "a"])
        list.moveElement(at: 1, ontoElementAt: 1)
        list.moveElement(at: 9, ontoElementAt: 0)
        XCTAssertEqual(list, ["d", "b", "c", "a"])
    }
}

final class OneTimeNoticeTests: XCTestCase {
    func testPendingUntilSeenThenNeverAgain() {
        let name = "ren-dodo-test-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let notice = OneTimeNotice(key: "backupHintSeen", defaults: defaults)
        XCTAssertTrue(notice.isPending)
        XCTAssertTrue(OneTimeNotice(key: "backupHintSeen", defaults: defaults).isPending, "Ansehen allein verbraucht ihn nicht")
        notice.markSeen()
        XCTAssertFalse(notice.isPending)
        XCTAssertFalse(OneTimeNotice(key: "backupHintSeen", defaults: defaults).isPending, "bleibt gespeichert")
    }
}
