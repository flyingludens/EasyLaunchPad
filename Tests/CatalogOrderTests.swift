import XCTest
@testable import EasyLaunchPad

final class CatalogOrderTests: XCTestCase {
    override func setUp() {
        super.setUp()
        for key in ["appOrder", "appAddedOrder", "appAddedOrderRevision", "appOrderBasis", "hiddenApps", "manualApps"] {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    override func tearDown() {
        for key in ["appOrder", "appAddedOrder", "appAddedOrderRevision", "appOrderBasis", "hiddenApps", "manualApps"] {
            UserDefaults.standard.removeObject(forKey: key)
        }
        super.tearDown()
    }

    private func app(_ id: String) -> AppItem {
        AppItem(id: id, name: id, url: nil)
    }

    func testApplyingOrderReordersKnownApps() {
        let apps = [app("a"), app("b"), app("c")]
        let result = AppCatalog.applyingOrder(apps, orderIDs: ["c", "a", "b"])
        XCTAssertEqual(result.map(\.id), ["c", "a", "b"])
    }

    func testApplyingOrderAppendsUnknownApps() {
        // 新安装的应用（顺序中不存在）保持原相对顺序追加在末尾
        let apps = [app("a"), app("b"), app("c")]
        let result = AppCatalog.applyingOrder(apps, orderIDs: ["b"])
        XCTAssertEqual(result.map(\.id), ["b", "a", "c"])
    }

    func testApplyingOrderIgnoresStaleIDs() {
        // 已卸载应用残留的顺序 ID 不产生空位
        let apps = [app("a"), app("b")]
        let result = AppCatalog.applyingOrder(apps, orderIDs: ["gone", "b", "a"])
        XCTAssertEqual(result.map(\.id), ["b", "a"])
    }

    func testApplyingOrderEmptyOrderKeepsOriginal() {
        let apps = [app("b"), app("a")]
        XCTAssertEqual(AppCatalog.applyingOrder(apps, orderIDs: []).map(\.id), ["b", "a"])
    }

    func testApplyingOrderSingleAppKeepsOriginal() {
        let apps = [app("a")]
        XCTAssertEqual(AppCatalog.applyingOrder(apps, orderIDs: ["a"]).map(\.id), ["a"])
    }

    // MARK: - 添加顺序

    func testMergedAddedOrderAppendsNewAppsInScanOrder() {
        let apps = [app("b"), app("a"), app("d"), app("c")]
        let merged = AppCatalog.mergedAddedOrder(["b", "a"], apps: apps)
        XCTAssertEqual(merged, ["b", "a", "d", "c"])
    }

    func testMergedAddedOrderKeepsExistingPosition() {
        let apps = [app("a"), app("b"), app("c")]
        let merged = AppCatalog.mergedAddedOrder(["c", "a"], apps: apps)
        XCTAssertEqual(merged, ["c", "a", "b"])
    }

    func testMergedAddedOrderDropsDuplicateExistingIDs() {
        let apps = [app("a"), app("b")]
        let merged = AppCatalog.mergedAddedOrder(["a", "a"], apps: apps)
        XCTAssertEqual(merged, ["a", "b"])
    }

    func testOrderedByAddedDateSortsOldestFirstThenName() {
        let base = Date(timeIntervalSince1970: 1_000)
        let apps = [
            AppItem(id: "c", name: "Charlie", url: nil, addedAt: base.addingTimeInterval(20)),
            AppItem(id: "b", name: "Bravo", url: nil, addedAt: base),
            AppItem(id: "a", name: "Alpha", url: nil, addedAt: base),
            AppItem(id: "d", name: "Delta", url: nil, addedAt: nil),
        ]
        XCTAssertEqual(AppCatalog.orderedByAddedDate(apps).map(\.id), ["a", "b", "c", "d"])
    }

    func testSeededAddedOrderUsesCreationDateNotAlphabeticalOrder() {
        let base = Date(timeIntervalSince1970: 2_000)
        let apps = [
            AppItem(id: "z", name: "Zulu", url: nil, addedAt: base),
            AppItem(id: "a", name: "Alpha", url: nil, addedAt: base.addingTimeInterval(60)),
        ]
        let seeded = AppCatalog.mergedAddedOrder(
            [],
            apps: AppCatalog.orderedByAddedDate(apps)
        )
        XCTAssertEqual(seeded, ["z", "a"], "按添加顺序应反映加入时间，而不是名称顺序")
    }

    // MARK: - 排列顺序依据

    func testOrderedAppsAddedBasisUsesAddedOrder() {
        let apps = [app("a"), app("b"), app("c")]
        let result = AppCatalog.orderedApps(
            apps, basis: .added, addedOrder: ["c", "a", "b"], customOrder: ["b", "c", "a"]
        )
        XCTAssertEqual(result.map(\.id), ["c", "a", "b"])
    }

    func testOrderedAppsNameBasisSortsByName() {
        let apps = [
            AppItem(id: "c", name: "Charlie", url: nil),
            AppItem(id: "a", name: "alpha", url: nil),
            AppItem(id: "b", name: "Bravo", url: nil),
        ]
        let result = AppCatalog.orderedApps(
            apps, basis: .name, addedOrder: ["c", "b", "a"], customOrder: ["b", "a", "c"]
        )
        XCTAssertEqual(result.map(\.id), ["a", "b", "c"])
    }

    func testOrderedAppsCustomBasisUsesCustomOrder() {
        let apps = [app("a"), app("b"), app("c")]
        let result = AppCatalog.orderedApps(
            apps, basis: .custom, addedOrder: ["a", "b", "c"], customOrder: ["b", "c", "a"]
        )
        XCTAssertEqual(result.map(\.id), ["b", "c", "a"])
    }

    func testOrderedAppsCustomBasisSeesNewAppsAppended() {
        let apps = [app("a"), app("b"), app("c")]
        let result = AppCatalog.orderedApps(
            apps, basis: .custom, addedOrder: ["a", "b", "c"], customOrder: ["b", "a"]
        )
        XCTAssertEqual(result.map(\.id), ["b", "a", "c"])
    }

    @MainActor
    func testDragOrderSwitchesBasisToCustomAndPersists() {
        let catalog = AppCatalog()
        XCTAssertEqual(catalog.orderBasis, .added)
        catalog.applyOrder(["b", "a"])
        XCTAssertEqual(catalog.orderBasis, .custom)
        XCTAssertEqual(EasyLaunchPadStore.loadAppOrder(), ["b", "a"])
        XCTAssertEqual(EasyLaunchPadStore.loadAppOrderBasis(), .custom)
    }
}
