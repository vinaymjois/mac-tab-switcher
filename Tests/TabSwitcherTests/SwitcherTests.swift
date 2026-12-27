import AppKit
import XCTest
@testable import TabSwitcher

@MainActor
final class SwitcherTests: XCTestCase {

    func testForwardAdvancesAndWrapsToFirst() {
        XCTAssertEqual(SwitcherModel.nextIndex(from: 0, count: 3, forward: true), 1)
        XCTAssertEqual(SwitcherModel.nextIndex(from: 2, count: 3, forward: true), 0)
    }

    func testBackwardWrapsToLast() {
        XCTAssertEqual(SwitcherModel.nextIndex(from: 0, count: 3, forward: false), 2)
        XCTAssertEqual(SwitcherModel.nextIndex(from: 2, count: 3, forward: false), 1)
    }

    func testSingleItemStaysOnItself() {
        XCTAssertEqual(SwitcherModel.nextIndex(from: 0, count: 1, forward: true), 0)
        XCTAssertEqual(SwitcherModel.nextIndex(from: 0, count: 1, forward: false), 0)
    }

    func testEmptyListReturnsZero() {
        XCTAssertEqual(SwitcherModel.nextIndex(from: 0, count: 0, forward: true), 0)
    }

    func testDisplayTitleFallsBackToAppNameForUntitledWindow() {
        let untitled = WindowItem(id: 1, pid: 1, appName: "Safari", title: "", icon: NSImage())
        let titled = WindowItem(id: 2, pid: 1, appName: "Safari", title: "Start Page", icon: NSImage())
        XCTAssertEqual(untitled.displayTitle, "Safari")
        XCTAssertEqual(titled.displayTitle, "Start Page")
    }

    func testCaptureSizeFitsLargeWindowsKeepingAspectRatio() {
        let size = Thumbnailer.captureSize(
            for: CGSize(width: 1600, height: 1000),
            fitting: CGSize(width: 200, height: 110),
            scale: 2
        )
        XCTAssertEqual(size.width, 352, accuracy: 1)
        XCTAssertEqual(size.height, 220, accuracy: 1)
    }

    func testCaptureSizeNeverUpscalesSmallWindows() {
        let size = Thumbnailer.captureSize(
            for: CGSize(width: 100, height: 80),
            fitting: CGSize(width: 200, height: 110),
            scale: 1
        )
        XCTAssertEqual(size, CGSize(width: 100, height: 80))
    }

    func testSearchMatchesAppNameOrTitleCaseInsensitively() {
        let model = SwitcherModel()
        model.items = [
            WindowItem(id: 1, pid: 1, appName: "Safari", title: "Apple Developer", icon: NSImage()),
            WindowItem(id: 2, pid: 2, appName: "Notes", title: "Shopping list", icon: NSImage()),
            WindowItem(id: 3, pid: 3, appName: "Mail", title: "", icon: NSImage()),
        ]

        model.query = "SHOP"
        XCTAssertEqual(model.visibleItems.map(\.id), [2])

        model.query = "mail"
        XCTAssertEqual(model.visibleItems.map(\.id), [3])

        model.query = "zzz"
        XCTAssertTrue(model.visibleItems.isEmpty)

        model.query = ""
        XCTAssertEqual(model.visibleItems.count, 3)
    }

    func testNumberKeysMapToCardsOnlyWhenPresent() {
        XCTAssertEqual(SwitcherModel.index(forNumberKey: "1", count: 3), 0)
        XCTAssertEqual(SwitcherModel.index(forNumberKey: "3", count: 3), 2)
        XCTAssertNil(SwitcherModel.index(forNumberKey: "4", count: 3))
        XCTAssertNil(SwitcherModel.index(forNumberKey: "0", count: 3))
    }

    func testMatchHighlightSplitsAroundFirstCaseInsensitiveMatch() {
        let parts = MatchHighlight.split("Shopping List", matching: "LIST")
        XCTAssertEqual(parts?.before, "Shopping ")
        XCTAssertEqual(parts?.match, "List")
        XCTAssertEqual(parts?.after, "")
        XCTAssertNil(MatchHighlight.split("Notes", matching: "mail"))
        XCTAssertNil(MatchHighlight.split("Notes", matching: ""))
    }
}
