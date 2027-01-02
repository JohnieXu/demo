import XCTest
@testable import JsBridgeIOSDemo

/// pushWindow 导航栏五级优先级 + 组合冲突（对齐 Android `NavBarPolicyTest`，PRD 流程 7 / 需求分析 §7.1）。
final class NavBarPolicyTests: XCTestCase {
    private let base = "https://demo.local/pay-transit.html"

    // ---------- ① 总闸 ----------

    func testMasterOffHidesEvenWithTitleAndH5Title() {
        let spec = NavBarPolicy.resolve(masterOn: false, title: "收银台", url: "\(base)?h5Title=1")
        XCTAssertFalse(spec.show)
        XCTAssertNil(spec.title)
        XCTAssertFalse(spec.followPageTitle)
        XCTAssertEqual(spec.reason, "总闸关")
    }

    // ---------- ② hideBar=1 ----------

    func testHideBarHidesWithoutTitle() {
        let spec = NavBarPolicy.resolve(masterOn: true, title: nil, url: "\(base)?hideBar=1")
        XCTAssertFalse(spec.show)
        XCTAssertEqual(spec.reason, "hideBar=1")
    }

    func testHideBarOverridesTitle() {
        let spec = NavBarPolicy.resolve(masterOn: true, title: "X", url: "\(base)?hideBar=1")
        XCTAssertFalse(spec.show)
        XCTAssertNil(spec.title)
    }

    func testHideBarOverridesH5Title() {
        XCTAssertFalse(NavBarPolicy.resolve(masterOn: true, title: nil, url: "\(base)?hideBar=1&h5Title=1").show)
    }

    // ---------- ③ title ----------

    func testTitleShowsWithExplicitTitleAndNoFollow() {
        let spec = NavBarPolicy.resolve(masterOn: true, title: "收银台", url: base)
        XCTAssertTrue(spec.show)
        XCTAssertEqual(spec.title, "收银台")
        XCTAssertFalse(spec.followPageTitle)
        XCTAssertEqual(spec.reason, "title")
    }

    func testTitleBeatsH5Title() {
        let spec = NavBarPolicy.resolve(masterOn: true, title: "收银台", url: "\(base)?h5Title=1")
        XCTAssertTrue(spec.show)
        XCTAssertEqual(spec.title, "收银台")
        XCTAssertFalse(spec.followPageTitle)
    }

    func testBlankTitleIsTreatedAsEmpty() {
        let spec = NavBarPolicy.resolve(masterOn: true, title: "   ", url: base)
        XCTAssertFalse(spec.show)
        XCTAssertEqual(spec.reason, "无 title / 无 query")
    }

    // ---------- ④ h5Title=1 ----------

    func testH5TitleShowsAndFollowsPageTitle() {
        let spec = NavBarPolicy.resolve(masterOn: true, title: nil, url: "\(base)?h5Title=1")
        XCTAssertTrue(spec.show)
        XCTAssertNil(spec.title)
        XCTAssertTrue(spec.followPageTitle)
        XCTAssertEqual(spec.reason, "h5Title=1")
    }

    func testH5TitleWithBlankTitleStillFollows() {
        let spec = NavBarPolicy.resolve(masterOn: true, title: "", url: "\(base)?h5Title=1")
        XCTAssertTrue(spec.show)
        XCTAssertTrue(spec.followPageTitle)
    }

    // ---------- ⑤ 无参 ----------

    func testNoTitleNoQueryHides() {
        let spec = NavBarPolicy.resolve(masterOn: true, title: nil, url: base)
        XCTAssertFalse(spec.show)
        XCTAssertEqual(spec.reason, "无 title / 无 query")
    }

    // ---------- queryFlag 边界 ----------

    func testQueryFlagOnlyAcceptsExactlyOne() {
        XCTAssertFalse(NavBarPolicy.queryFlag("\(base)?hideBar=0", "hideBar"))
        XCTAssertFalse(NavBarPolicy.queryFlag("\(base)?hideBar=true", "hideBar"))
        XCTAssertFalse(NavBarPolicy.queryFlag("\(base)?hideBar=01", "hideBar"))
        XCTAssertTrue(NavBarPolicy.queryFlag("\(base)?a=1&hideBar=1&b=2", "hideBar"))
    }

    func testQueryFlagIgnoresFragmentAndDecodesValue() {
        XCTAssertFalse(NavBarPolicy.queryFlag("\(base)#h5Title=1", "h5Title"))
        XCTAssertTrue(NavBarPolicy.queryFlag("\(base)?h5Title=%31", "h5Title"))
        XCTAssertTrue(NavBarPolicy.queryFlag("\(base)?hideBar=1#section", "hideBar"))
    }

    func testQueryFlagMalformedUrlIsFalse() {
        XCTAssertFalse(NavBarPolicy.queryFlag("", "hideBar"))
        XCTAssertFalse(NavBarPolicy.queryFlag("not a url", "hideBar"))
        XCTAssertFalse(NavBarPolicy.queryFlag("\(base)?&&&", "hideBar"))
    }
}
