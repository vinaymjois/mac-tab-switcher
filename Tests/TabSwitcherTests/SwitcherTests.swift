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
}
