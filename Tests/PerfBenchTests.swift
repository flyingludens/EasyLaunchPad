import AppKit
import Combine
import SwiftUI
import XCTest
@testable import EasyLaunchPad

/// 性能基准：测量启动/呼出路径上的真实开销，打印数字，不做断言。
///
/// 用途是改优化前后各跑一次的对照，不是覆盖率。断言阈值留给功能测试——
/// 不同机器的墙钟数字只会变成假红灯。
///
/// 跑法：
/// ```
/// xcodebuild -project EasyLaunchPad.xcodeproj -scheme EasyLaunchPad \
///   -configuration Release ENABLE_TESTABILITY=YES test \
///   -only-testing:EasyLaunchPadTests/PerfBenchTests
/// ```
final class PerfBenchTests: XCTestCase {
    private let runs = 5

    private func median(_ samples: [Double]) -> Double {
        let sorted = samples.sorted()
        return sorted[sorted.count / 2]
    }

    @discardableResult
    private func time(_ label: String, runs: Int? = nil, _ body: () throws -> Void) rethrows -> Double {
        let count = runs ?? self.runs
        var samples: [Double] = []
        for _ in 0..<count {
            let start = CFAbsoluteTimeGetCurrent()
            try body()
            samples.append(CFAbsoluteTimeGetCurrent() - start)
        }
        let m = median(samples)
        print(String(format: "BENCH\t%@\tmedian=%.2fms\tmin=%.2fms\tmax=%.2fms\tn=%d",
                     label, m * 1000, (samples.min() ?? m) * 1000, (samples.max() ?? m) * 1000, count))
        return m
    }

    @discardableResult
    private func timeAsync(_ label: String, runs: Int? = nil, _ body: () async -> Void) async -> Double {
        let count = runs ?? self.runs
        var samples: [Double] = []
        for _ in 0..<count {
            let start = CFAbsoluteTimeGetCurrent()
            await body()
            samples.append(CFAbsoluteTimeGetCurrent() - start)
        }
        let m = median(samples)
        print(String(format: "BENCH\t%@\tmedian=%.2fms\tmin=%.2fms\tmax=%.2fms\tn=%d",
                     label, m * 1000, (samples.min() ?? m) * 1000, (samples.max() ?? m) * 1000, count))
        return m
    }

    // MARK: - 目录扫描

    @MainActor
    func testCatalogScan() async {
        let catalog = AppCatalog()
        await catalog.performRefresh()
        print("BENCH\tapps.count\t\(catalog.apps.count)")
        await timeAsync("catalog.performRefresh (full scan + sort)") {
            await catalog.performRefresh()
        }
    }

    // MARK: - Dock

    func testDockParse() {
        time("DockService.pinnedPaths", runs: 50) {
            _ = DockService.pinnedPaths()
        }
    }

    // MARK: - 图标

    // MARK: - 呼出路径（视图构建）

    /// 交替测量：同一进程内 A/B 交替 sampling，抵消机器负载漂移。
    /// 跨进程比较在本机上不可信——同一份代码两次跑能差 2 倍。
    ///
    /// A = 旧行为：每次呼出新建 contentView 并首分布局；
    /// B = 新行为：contentView 常驻，呼出只推进 showSequence 让视图复位。
    /// 两边都包含「推进 showSequence → SwiftUI 更新 → 布局」这一段，
    /// 差值就是省掉的视图树构造与首分布局。
    @MainActor
    func testABSummonPath() async {
        let catalog = AppCatalog()
        await catalog.performRefresh()
        let controller = EasyLaunchPadController()
        let settings = EasyLaunchPadSettings()
        controller.attachCatalog(catalog)
        controller.attachSettings(settings)
        let screen = NSScreen.main ?? NSScreen.screens[0]
        let size = screen.frame.size

        // 两条路径各用一个窗口：A 每个来回都换 contentView，B 的 contentView
        // 全程不摘下来。共用一个窗口会让 B 连带测量「重新挂载」的成本，
        // 而生产里窗口和视图都是常驻的。
        func makeWindow() -> NSWindow {
            NSWindow(
                contentRect: NSRect(origin: .zero, size: size),
                styleMask: [.borderless], backing: .buffered, defer: false
            )
        }
        let windowA = makeWindow()
        let windowB = makeWindow()

        func makeHosting() -> NSHostingView<AnyView> {
            NSHostingView(rootView: AnyView(
                EasyLaunchPadView()
                    .environmentObject(controller)
                    .environmentObject(catalog)
                    .environmentObject(settings)
            ))
        }

        func measureFresh() -> Double {
            let start = CFAbsoluteTimeGetCurrent()
            windowA.contentView = nil
            let hosting = makeHosting()
            controller.advanceShowSequence()
            windowA.contentView = hosting
            hosting.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.002))
            hosting.layoutSubtreeIfNeeded()
            return CFAbsoluteTimeGetCurrent() - start
        }

        let persistent = makeHosting()
        controller.advanceShowSequence()
        windowB.contentView = persistent
        persistent.layoutSubtreeIfNeeded()

        func measureReuse() -> Double {
            let start = CFAbsoluteTimeGetCurrent()
            controller.advanceShowSequence()
            persistent.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.002))
            persistent.layoutSubtreeIfNeeded()
            return CFAbsoluteTimeGetCurrent() - start
        }

        _ = measureFresh()   // 预热：AppKit/SwiftUI 首次调用含一次性初始化
        _ = measureReuse()

        var fresh: [Double] = []
        var reuse: [Double] = []
        for _ in 0..<6 {
            fresh.append(measureFresh())
            reuse.append(measureReuse())
        }
        let freshMedian = median(fresh)
        let reuseMedian = median(reuse)
        print(String(format: "BENCH\tsummon A fresh-view\tmedian=%.2fms\tmin=%.2fms\tmax=%.2fms",
                     freshMedian * 1000, (fresh.min() ?? 0) * 1000, (fresh.max() ?? 0) * 1000))
        print(String(format: "BENCH\tsummon B reuse-view\tmedian=%.2fms\tmin=%.2fms\tmax=%.2fms",
                     reuseMedian * 1000, (reuse.min() ?? 0) * 1000, (reuse.max() ?? 0) * 1000))
        print(String(format: "BENCH\tsummon ratio A/B\t%.2fx", freshMedian / max(reuseMedian, 1e-9)))

        // 窗口留到进程退出：显式关窗会在测试中途拆除 SwiftUI 视图树，
        // 挂起的动画/任务会再求值一次 body，而环境对象已随用例释放，
        // 直接 fatalError。留在静态数组里就不会在测试期间被释放。
        Self.retainedWindows.append(contentsOf: [windowA, windowB])
    }

    /// 基准测试创建的窗口。仅用于避免测试中途拆除视图树（见上）。
    private static var retainedWindows: [NSWindow] = []

    /// 图标预热：串行 vs 分批并发，交替测量。
    @MainActor
    func testABPrewarm() async {
        let catalog = AppCatalog()
        await catalog.performRefresh()
        let urls = catalog.apps.compactMap(\.url)
        guard !urls.isEmpty else { return }

        func measureSerial() async -> Double {
            await IconStore.shared.clearForBenchmark()
            let start = CFAbsoluteTimeGetCurrent()
            for url in urls { _ = await IconStore.shared.icon(for: url) }
            return CFAbsoluteTimeGetCurrent() - start
        }

        func measureParallel() async -> Double {
            await IconStore.shared.clearForBenchmark()
            let start = CFAbsoluteTimeGetCurrent()
            await IconStore.shared.prewarm(urls: urls)
            return CFAbsoluteTimeGetCurrent() - start
        }

        _ = await measureSerial()
        _ = await measureParallel()

        var serial: [Double] = []
        var parallel: [Double] = []
        for _ in 0..<4 {
            serial.append(await measureSerial())
            parallel.append(await measureParallel())
        }
        print(String(format: "BENCH\tA prewarm serial(n=%d)\tmedian=%.2fms\tmin=%.2fms\tmax=%.2fms",
                     urls.count, median(serial) * 1000, (serial.min() ?? 0) * 1000, (serial.max() ?? 0) * 1000))
        print(String(format: "BENCH\tB prewarm parallel(n=%d)\tmedian=%.2fms\tmin=%.2fms\tmax=%.2fms",
                     urls.count, median(parallel) * 1000, (parallel.min() ?? 0) * 1000, (parallel.max() ?? 0) * 1000))
        print(String(format: "BENCH\tratio A/B\t%.2fx", median(serial) / max(median(parallel), 1e-9)))
    }

    // MARK: - 纯计算

    @MainActor
    func testPageBuild() {
        let layout = GridLayout(columns: 10, rows: 6)
        let apps = (0..<400).map { AppItem(id: "id-\($0)", name: "应用 \($0)", url: nil) }
        time("layout.pages(400)", runs: 200) {
            _ = layout.pages(apps)
        }
        let order = apps.map(\.id).reversed() as [String]
        time("catalog.applyingOrder(400)", runs: 200) {
            _ = AppCatalog.applyingOrder(apps, orderIDs: order)
        }
        time("search filter(400)", runs: 200) {
            _ = apps.filter { $0.name.localizedCaseInsensitiveContains("应用 1") }
        }
    }

    @MainActor
    func testSummonPathCost() {
        let apps = (0..<300).map {
            AppItem(id: "id-\($0)", name: "应用 \($0)", url: URL(fileURLWithPath: "/Applications/A\($0).app"))
        }
        let layout = GridLayout(columns: 10, rows: 6)
        time("summon: dock match + pages(300)", runs: 30) {
            let pinned = DockService.pinnedPaths()
            _ = Set(apps.compactMap { app -> String? in
                guard let url = app.url, pinned.contains(DockService.normalized(url)) else { return nil }
                return app.id
            })
            _ = layout.pages(apps)
        }
    }

    func testIconHitGeometry() {
        let size = IconSizeLevel.medium
        let rect = CGRect(x: 0, y: 0, width: size.tileWidth, height: size.tileHeight)
        time("hitShape.path x1000", runs: 5) {
            for _ in 0..<1000 {
                _ = IconHitShape(size: size, nameHeight: size.nameHeight).path(in: rect)
            }
        }
    }
}
