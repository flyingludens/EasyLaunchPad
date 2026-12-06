import AppKit
import Foundation

/// 异步加载并缓存应用图标（保留多分辨率表示，由系统按显示尺寸选择最佳 rep）。
actor IconStore {
    static let shared = IconStore()

    private let cache = NSCache<NSString, NSImage>()

    /// 同一路径的在途请求。视图里每个图块各自 `.task` 取图标，同一应用
    /// 在翻页/重建页面时会被重复请求；不合并就会重复走 `NSWorkspace`。
    private var inFlight: [NSString: Task<NSImage, Never>] = [:]

    /// 缓存条数下限。实际上限由 `prewarm` 按应用数抬高：
    /// 固定值在应用数超过它时会让 NSCache 频繁淘汰，
    /// 翻回上一页的图标又要重新解码。
    private static let minimumCacheCount = 200

    init() {
        cache.countLimit = Self.minimumCacheCount
    }

    func icon(for url: URL?) async -> NSImage {
        guard let url else { return Self.placeholderIcon }
        let key = url.path as NSString
        if let cached = cache.object(forKey: key) { return cached }
        if let running = inFlight[key] { return await running.value }

        let task = Task<NSImage, Never>.detached(priority: .userInitiated) {
            NSWorkspace.shared.icon(forFile: url.path)
        }
        inFlight[key] = task
        let image = await task.value
        inFlight[key] = nil
        cache.setObject(image, forKey: key)
        return image
    }

    /// 后台预热所有应用图标，首次呼出即时显示。
    ///
    /// 同时把缓存上限抬到「应用数 ×2」：只留一倍余量是因为翻页时相邻页
    /// 的图标也要能留住，而超过两倍只会白占内存。
    ///
    /// 按 CPU 核数分批并发：单图标冷解码实测约 0.18 ms（81 个应用共约
    /// 13 ms），串行执行会让这段时间白白串起来；分批而不是一次性铺满，
    /// 避免几百个应用同时打满 LaunchServices 反而拖慢首次呼出。
    func prewarm(urls: [URL]) async {
        cache.countLimit = max(Self.minimumCacheCount, urls.count * 2)
        let batchSize = max(2, ProcessInfo.processInfo.activeProcessorCount)
        var index = 0
        while index < urls.count {
            let end = min(index + batchSize, urls.count)
            let batch = Array(urls[index..<end])
            await withTaskGroup(of: Void.self) { group in
                for url in batch {
                    group.addTask { _ = await self.icon(for: url) }
                }
            }
            index = end
        }
    }

    private static let placeholderIcon = NSWorkspace.shared.icon(for: .application)

    /// 清空缓存。基准测试要测「冷启动解码」时必须先丢掉已缓存图标，
    /// 否则量到的是缓存命中路径，说明不了预热成本。
    func clearForBenchmark() {
        cache.removeAllObjects()
    }
}
