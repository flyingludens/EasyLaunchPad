import AppKit
import Foundation

/// 异步加载并缓存应用图标（保留多分辨率表示，由系统按显示尺寸选择最佳 rep）。
actor IconStore {
    static let shared = IconStore()

    struct IconLoadResult {
        let image: NSImage
        /// 应用仍在拷贝 / 签名未就绪时，`NSWorkspace` 只给带禁用标记的通用应用图标。
        /// 这类图标不能进缓存，否则安装完成后图块永远停在占位图上。
        let isPlaceholder: Bool
    }

    private let cache = NSCache<NSString, NSImage>()

    /// 同一路径的在途请求。视图里每个图块各自 `.task` 取图标，同一应用
    /// 在翻页/重建页面时会被重复请求；不合并就会重复走 `NSWorkspace`。
    private var inFlight: [NSString: Task<IconLoadResult, Never>] = [:]

    /// 缓存条数下限。实际上限由 `prewarm` 按应用数抬高：
    /// 固定值在应用数超过它时会让 NSCache 频繁淘汰，
    /// 翻回上一页的图标又要重新解码。
    private static let minimumCacheCount = 200

    init() {
        cache.countLimit = Self.minimumCacheCount
    }

    func icon(for url: URL?) async -> NSImage {
        await loadIcon(for: url).image
    }

    /// 取图标并标记是否为临时占位图。临时占位图不写入缓存，调用方可稍后重试。
    func loadIcon(for url: URL?) async -> IconLoadResult {
        guard let url else {
            return IconLoadResult(image: Self.placeholderIcon, isPlaceholder: false)
        }
        let key = url.path as NSString
        if let cached = cache.object(forKey: key) {
            return IconLoadResult(image: cached, isPlaceholder: false)
        }
        if let running = inFlight[key] { return await running.value }

        let task = Task<IconLoadResult, Never>.detached(priority: .userInitiated) {
            let image = NSWorkspace.shared.icon(forFile: url.path)
            return IconLoadResult(image: image, isPlaceholder: Self.isGenericPlaceholder(image))
        }
        inFlight[key] = task
        let result = await task.value
        inFlight[key] = nil
        if !result.isPlaceholder {
            cache.setObject(result.image, forKey: key)
        }
        return result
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

    /// `NSWorkspace` 按「失效应用」合成的通用图标底色：白色圆角方 + 浅蓝网格。
    /// 失效 bundle 在此基础上叠加禁用标记；真实应用图标与之差异远大于阈值。
    private static let genericApplicationIcon = NSWorkspace.shared.icon(for: .applicationBundle)
    private static let placeholderRasterSide = 32
    private static let placeholderDifferenceThreshold = 0.5

    /// 判断图标是否为失效/未完成应用的占位图（含禁用标记的通用应用图标）。
    nonisolated static func isGenericPlaceholder(_ image: NSImage) -> Bool {
        guard let candidate = rasterizedPixels(image),
              let generic = rasterizedPixels(genericApplicationIcon),
              candidate.count == generic.count,
              !candidate.isEmpty
        else { return false }
        var differing = 0
        let pixelCount = candidate.count / 4
        for index in 0..<pixelCount {
            let offset = index * 4
            let delta = abs(Int(candidate[offset]) - Int(generic[offset]))
                + abs(Int(candidate[offset + 1]) - Int(generic[offset + 1]))
                + abs(Int(candidate[offset + 2]) - Int(generic[offset + 2]))
            if delta > 24 { differing += 1 }
        }
        return Double(differing) / Double(pixelCount) < placeholderDifferenceThreshold
    }

    /// 把图标按固定小尺寸光栅化成 RGBA 字节；只在内存里做占位比较，不落盘。
    private nonisolated static func rasterizedPixels(_ image: NSImage) -> [UInt8]? {
        let side = placeholderRasterSide
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: side,
            pixelsHigh: side,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: side * 4,
            bitsPerPixel: 32
        ), let context = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = context
        context.imageInterpolation = .high
        image.draw(
            in: NSRect(x: 0, y: 0, width: side, height: side),
            from: .zero,
            operation: .copy,
            fraction: 1
        )
        context.flushGraphics()
        guard let base = rep.bitmapData else { return nil }
        let rowBytes = rep.bytesPerRow
        var pixels: [UInt8] = []
        pixels.reserveCapacity(side * side * 4)
        for y in 0..<side {
            let row = base.advanced(by: y * rowBytes)
            pixels.append(contentsOf: UnsafeBufferPointer(start: row, count: side * 4))
        }
        return pixels
    }

    /// 清空缓存。基准测试要测「冷启动解码」时必须先丢掉已缓存图标，
    /// 否则量到的是缓存命中路径，说明不了预热成本。
    func clearForBenchmark() {
        cache.removeAllObjects()
    }
}
