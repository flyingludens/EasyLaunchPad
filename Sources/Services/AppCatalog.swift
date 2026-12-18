import AppKit
import Foundation

@MainActor
final class AppCatalog: ObservableObject {
    @Published private(set) var apps: [AppItem] = []
    @Published private(set) var hiddenRecords: [HiddenAppRecord] = []
    @Published private(set) var orderBasis: AppOrderBasis = .fallback

    private var manualURLs: [URL] = []
    private var trashedIDs: Set<String> = []
    /// 用户拖拽后的自定义 ID 顺序；未记录的应用按名称排序追加在末尾。
    private var orderIDs: [String] = []
    /// 应用首次被目录收录的 ID 顺序，新发现的应用追加在末尾。
    private var addedOrderIDs: [String] = []
    /// 添加顺序生成规则版本；低于当前版本时按 bundle 创建时间重建添加顺序。
    private var addedOrderRevision = 0
    private static let currentAddedOrderRevision = 1
    private let selfBundleID = Bundle.main.bundleIdentifier ?? ""
    private var refreshScheduled = false
    /// 在途扫描期间收到的刷新请求，扫描结束后补跑。
    private var refreshPending = false
    private var isMonitoring = false
    private var directoryMonitors: [DispatchSourceFileSystemObject] = []
    private var refreshTimer: Timer?

    /// 是否扫描 /System/Applications（系统应用，如计算器）。
    var includeSystemApps = true

    init() {
        hiddenRecords = EasyLaunchPadStore.loadHiddenApps()
        manualURLs = EasyLaunchPadStore.loadManualURLs()
        orderIDs = EasyLaunchPadStore.loadAppOrder()
        addedOrderIDs = EasyLaunchPadStore.loadAppAddedOrder()
        addedOrderRevision = EasyLaunchPadStore.loadAppAddedOrderRevision()
        orderBasis = EasyLaunchPadStore.loadAppOrderBasis()
    }

    /// 合并同一事件循环内的多次刷新，目录扫描在后台执行，
    /// 主线程只做过滤合并与发布，避免动画期间卡顿。
    ///
    /// `refreshScheduled` 必须覆盖整个在途周期：若在 Task 起始处就置回 false，
    /// 扫描期间再次触发 refresh 会并发跑第二次扫描；两次扫描各自在开始时
    /// 快照 hidden/trashed/manual，完成顺序不确定，旧快照后完成就会把
    /// 刚隐藏/刚删除的应用写回列表。`refreshPending` 记录期间的新请求，
    /// 在途扫描结束后再补跑一次，保证最终状态是最新的。
    func refresh() {
        guard !refreshScheduled else {
            refreshPending = true
            return
        }
        refreshScheduled = true
        Task { @MainActor in
            repeat {
                refreshPending = false
                await performRefresh()
            } while refreshPending
            refreshScheduled = false
        }
    }

    /// 监控应用目录变化（安装/卸载/移动应用时实时刷新列表）。
    func startMonitoring() {
        guard !isMonitoring else { return }
        isMonitoring = true
        let dirs = ["/Applications", "/System/Applications", NSHomeDirectory() + "/Applications"]
        for dir in dirs {
            let fd = open(dir, O_EVTONLY)
            guard fd >= 0 else { continue }
            let source = DispatchSource.makeFileSystemObjectSource(
                fileDescriptor: fd,
                eventMask: [.write, .delete, .rename, .attrib],
                queue: .main
            )
            source.setEventHandler { [weak self] in
                self?.scheduleRefresh()
            }
            source.setCancelHandler {
                close(fd)
            }
            source.resume()
            directoryMonitors.append(source)
        }
    }


    deinit {
        refreshTimer?.invalidate()
        directoryMonitors.forEach { $0.cancel() }
    }

    /// 目录事件防抖：安装/卸载过程中的多次事件合并为一次刷新。
    private func scheduleRefresh() {
        refreshTimer?.invalidate()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: false) { [weak self] _ in
            self?.refresh()
        }
    }

    /// 执行一次完整扫描并发布结果（`refresh()` 的在途合并循环调用它）。
    /// 非 private 是为了让基准测试能单独计时，不改变调用语义。
    @MainActor
    func performRefresh() async {
        let hiddenIDs = Set(hiddenRecords.map(\.id))
        let trashed = trashedIDs
        let manual = manualURLs
        let selfID = selfBundleID
        let includeSystem = includeSystemApps
        let newApps = await Task.detached(priority: .userInitiated) {
            Self.buildApps(
                hiddenIDs: hiddenIDs,
                trashed: trashed,
                manual: manual,
                selfID: selfID,
                includeSystemApps: includeSystem
            )
        }.value
        // 磁盘上已不存在的「已删除」标记不再需要，否则重装同名应用会被永久过滤
        pruneTrashedIDs(against: newApps)
        let appsByAddedDate = Self.orderedByAddedDate(newApps)
        if addedOrderRevision < Self.currentAddedOrderRevision {
            // 旧版首次记录时沿用了名称排序，导致「按添加顺序」与按名称完全相同；
            // 升级后用 bundle 创建时间重建，之后只追加新应用。
            addedOrderIDs = Self.mergedAddedOrder([], apps: appsByAddedDate)
            addedOrderRevision = Self.currentAddedOrderRevision
            EasyLaunchPadStore.saveAppAddedOrder(addedOrderIDs)
            EasyLaunchPadStore.saveAppAddedOrderRevision(addedOrderRevision)
        } else {
            let mergedAddedOrder = Self.mergedAddedOrder(addedOrderIDs, apps: appsByAddedDate)
            if mergedAddedOrder != addedOrderIDs {
                addedOrderIDs = mergedAddedOrder
                EasyLaunchPadStore.saveAppAddedOrder(mergedAddedOrder)
            }
        }
        let ordered = Self.orderedApps(
            newApps,
            basis: orderBasis,
            addedOrder: addedOrderIDs,
            customOrder: orderIDs
        )
        // 内容未变化时不发布，避免无谓动画
        if apps != ordered {
            apps = ordered
        }
    }

    private nonisolated static func buildApps(
        hiddenIDs: Set<String>,
        trashed: Set<String>,
        manual: [URL],
        selfID: String,
        includeSystemApps: Bool
    ) -> [AppItem] {
        var byID: [String: AppItem] = [:]
        for item in scanApplicationsFolders(includeSystemApps: includeSystemApps)
        where !hiddenIDs.contains(item.id) && !trashed.contains(item.id) {
            byID[item.id] = item
        }
        for url in manual {
            guard let bundle = Bundle(url: url) else { continue }
            let id = bundle.bundleIdentifier ?? url.deletingPathExtension().lastPathComponent
            guard !hiddenIDs.contains(id), !trashed.contains(id), byID[id] == nil else { continue }
            let name = displayName(for: bundle, fallback: url.deletingPathExtension().lastPathComponent)
            byID[id] = AppItem(id: id, name: name, url: url, addedAt: creationDate(of: url))
        }
        return byID.values
            .filter { $0.id != selfID }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    // MARK: - App management

    /// 拖拽排序落盘：保存自定义顺序并立即应用；手动调整位置后自动切到「自定义」。
    func applyOrder(_ ids: [String]) {
        orderIDs = ids
        EasyLaunchPadStore.saveAppOrder(ids)
        if orderBasis != .custom {
            orderBasis = .custom
            EasyLaunchPadStore.saveAppOrderBasis(.custom)
        }
        publishOrdered()
    }

    /// 切换排列顺序依据并立即重排。首次进入「自定义」时以当前画面顺序为起点，
    /// 避免还没拖动过就切档导致图标跳位。
    func setOrderBasis(_ basis: AppOrderBasis) {
        if basis == .custom && orderIDs.isEmpty && !apps.isEmpty {
            orderIDs = apps.map(\.id)
            EasyLaunchPadStore.saveAppOrder(orderIDs)
        }
        if orderBasis != basis {
            orderBasis = basis
            EasyLaunchPadStore.saveAppOrderBasis(basis)
        }
        publishOrdered()
    }

    private func publishOrdered() {
        let ordered = Self.orderedApps(
            apps,
            basis: orderBasis,
            addedOrder: addedOrderIDs,
            customOrder: orderIDs
        )
        if apps != ordered {
            apps = ordered
        }
    }

    /// 把新发现的应用按首次出现的顺序追加到添加顺序末尾，已有的位置不动。
    nonisolated static func mergedAddedOrder(_ existing: [String], apps: [AppItem]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        result.reserveCapacity(existing.count + apps.count)
        for id in existing where seen.insert(id).inserted {
            result.append(id)
        }
        for app in apps where seen.insert(app.id).inserted {
            result.append(app.id)
        }
        return result
    }

    /// 按 bundle 创建时间从早到晚排列；时间相同或缺失时按名称稳定排序。
    nonisolated static func orderedByAddedDate(_ apps: [AppItem]) -> [AppItem] {
        apps.sorted { lhs, rhs in
            switch (lhs.addedAt, rhs.addedAt) {
            case let (left?, right?):
                if left != right { return left < right }
            case (nil, _?):
                return false
            case (_?, nil):
                return true
            case (nil, nil):
                break
            }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    /// 按当前排列顺序依据产出列表。
    nonisolated static func orderedApps(
        _ apps: [AppItem],
        basis: AppOrderBasis,
        addedOrder: [String],
        customOrder: [String]
    ) -> [AppItem] {
        switch basis {
        case .added:
            return applyingOrder(apps, orderIDs: addedOrder)
        case .name:
            return apps.sorted {
                $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
        case .custom:
            return applyingOrder(apps, orderIDs: customOrder)
        }
    }

    /// 按保存的顺序排列应用；顺序中已失效的 ID 忽略，
    /// 未记录的应用（新安装）保持原相对顺序追加在末尾。
    nonisolated static func applyingOrder(_ apps: [AppItem], orderIDs: [String]) -> [AppItem] {
        guard !orderIDs.isEmpty, apps.count > 1 else { return apps }
        let byID = Dictionary(apps.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var seen = Set<String>()
        var result: [AppItem] = []
        result.reserveCapacity(apps.count)
        for id in orderIDs where !seen.contains(id) {
            if let app = byID[id] {
                result.append(app)
                seen.insert(id)
            }
        }
        for app in apps where !seen.contains(app.id) {
            result.append(app)
        }
        return result
    }

    func hide(_ app: AppItem) {
        guard !hiddenRecords.contains(where: { $0.id == app.id }) else { return }
        hiddenRecords.append(HiddenAppRecord(id: app.id, name: app.name, url: app.url))
        EasyLaunchPadStore.saveHiddenApps(hiddenRecords)
        refresh()
    }

    func unhide(_ id: String) {
        hiddenRecords.removeAll { $0.id == id }
        EasyLaunchPadStore.saveHiddenApps(hiddenRecords)
        refresh()
    }

    func addManual(_ url: URL) {
        guard !manualURLs.contains(url) else { return }
        manualURLs.append(url)
        EasyLaunchPadStore.saveManualURLs(manualURLs)
        refresh()
    }

    func removeManual(_ url: URL) {
        manualURLs.removeAll { $0 == url }
        EasyLaunchPadStore.saveManualURLs(manualURLs)
        refresh()
    }

    func markTrashed(_ app: AppItem) {
        trashedIDs.insert(app.id)
        refresh()
    }

    /// 清理已不存在于磁盘的「已删除」标记。
    /// `trashedIDs` 只增不减会让用户重装同一 bundle id 的应用后仍看不到它，
    /// 直到重启 App 才恢复。
    private func pruneTrashedIDs(against scanned: [AppItem]) {
        guard !trashedIDs.isEmpty else { return }
        trashedIDs.formIntersection(Set(scanned.map(\.id)))
    }

    // MARK: - Scanning (后台执行，非隔离)

    private nonisolated static func scanApplicationsFolders(includeSystemApps: Bool) -> [AppItem] {
        var dirs: [String] = ["/Applications"]
        if includeSystemApps {
            dirs.append("/System/Applications")
        }
        let home = NSHomeDirectory()
        dirs.append(home + "/Applications")
        var items: [AppItem] = []
        for dir in dirs {
            let url = URL(fileURLWithPath: dir, isDirectory: true)
            guard let contents = try? FileManager.default.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            ) else { continue }
            for appURL in contents where appURL.pathExtension == "app" {
                guard let bundle = Bundle(url: appURL) else { continue }
                let id = bundle.bundleIdentifier ?? appURL.deletingPathExtension().lastPathComponent
                let name = displayName(for: bundle, fallback: appURL.deletingPathExtension().lastPathComponent)
                items.append(AppItem(id: id, name: name, url: appURL, addedAt: creationDate(of: appURL)))
            }
        }
        return items
    }

    private nonisolated static func creationDate(of url: URL) -> Date? {
        (try? url.resourceValues(forKeys: [.creationDateKey]))?.creationDate
    }

    private nonisolated static func displayName(for bundle: Bundle, fallback: String) -> String {
        (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String)
            ?? fallback
    }
}
