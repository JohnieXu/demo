import XCTest
@testable import JsBridgeIOSDemo

/// StatusLog（对齐 Android `StatusLogTest`）与 UrlDisplay（对齐 `UrlDisplayTest`）单测。
final class SupportTests: XCTestCase {
    private func fixedClock(_ hour: Int, _ minute: Int, _ second: Int) -> () -> Date {
        var components = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        components.hour = hour
        components.minute = minute
        components.second = second
        let date = Calendar.current.date(from: components)!
        return { date }
    }

    // MARK: - StatusLog

    func testAppendAddsTimestampAndCountsUnread() {
        let log = StatusLog(capacity: 200, clock: fixedClock(9, 5, 7), logcat: { _ in })
        log.append("就绪")
        log.append("定位档位：mock")
        XCTAssertEqual(log.snapshot(), ["[09:05:07] 就绪", "[09:05:07] 定位档位：mock"])
        XCTAssertEqual(log.size, 2)
        XCTAssertEqual(log.unreadCount, 2)
    }

    func testCapacityEvictsOldestLines() {
        let log = StatusLog(capacity: 3, clock: fixedClock(0, 0, 0), logcat: { _ in })
        for index in 1...5 { log.append("line \(index)") }
        XCTAssertEqual(log.snapshot(), ["[00:00:00] line 3", "[00:00:00] line 4", "[00:00:00] line 5"])
    }

    func testClearResetsBufferAndUnread() {
        let log = StatusLog(clock: fixedClock(0, 0, 0), logcat: { _ in })
        log.append("x")
        log.clear()
        XCTAssertEqual(log.unreadCount, 0)
        XCTAssertTrue(log.snapshot().isEmpty())
    }

    func testMarkReadResetsUnreadButKeepsBuffer() {
        let log = StatusLog(clock: fixedClock(0, 0, 0), logcat: { _ in })
        log.append("x")
        log.append("y")
        log.markRead()
        XCTAssertEqual(log.unreadCount, 0)
        XCTAssertEqual(log.size, 2)
        log.append("z")
        XCTAssertEqual(log.unreadCount, 1)
    }

    func testAppendEmptyIsIgnored() {
        var seen: [String] = []
        let log = StatusLog(clock: fixedClock(0, 0, 0), logcat: { seen.append($0) })
        log.append("")
        XCTAssertEqual(log.size, 0)
        XCTAssertEqual(log.unreadCount, 0)
        XCTAssertTrue(seen.isEmpty)
    }

    func testDefaultCapacityIs200() {
        let log = StatusLog(clock: fixedClock(0, 0, 0), logcat: { _ in })
        for index in 0..<250 { log.append("line \(index)") }
        XCTAssertEqual(StatusLog.defaultCapacity, 200)
        XCTAssertEqual(log.size, StatusLog.defaultCapacity)
        XCTAssertEqual(log.snapshot().first, "[00:00:00] line 50")
        XCTAssertEqual(log.snapshot().last, "[00:00:00] line 249")
    }

    // MARK: - UrlDisplay

    func testShortStripsSchemeAndTrailingSlash() {
        XCTAssertEqual(UrlDisplay.short("https://ts-h5.ourtour.com/h5-wellness/"), "ts-h5.ourtour.com/h5-wellness")
        XCTAssertEqual(UrlDisplay.short("http://101.132.149.149:8080/x"), "101.132.149.149:8080/x")
        XCTAssertEqual(UrlDisplay.short("demo.local/pay-transit.html"), "demo.local/pay-transit.html")
    }

    func testShortMapsBundledPagesToAssets() {
        XCTAssertEqual(UrlDisplay.short("file:///android_asset/test.html"), "assets/test.html")
        XCTAssertEqual(
            UrlDisplay.short("file:///private/var/containers/Bundle/Application/1234/JsBridgeIOSDemo.app/pay-transit.html"),
            "assets/pay-transit.html"
        )
    }

    func testShortHandlesEmptyInput() {
        XCTAssertEqual(UrlDisplay.short(nil), "")
        XCTAssertEqual(UrlDisplay.short("   "), "")
    }
}
