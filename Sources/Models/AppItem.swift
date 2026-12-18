import Foundation

struct AppItem: Identifiable, Equatable {
    let id: String
    let name: String
    let url: URL?
    /// 应用 bundle 的创建时间，作为「按添加顺序」的初始依据。
    let addedAt: Date?

    init(id: String, name: String, url: URL?, addedAt: Date? = nil) {
        self.id = id
        self.name = name
        self.url = url
        self.addedAt = addedAt
    }

    /// 全部字段参与比较。
    /// 只比 id 时，应用升级/改名/移动路径后 id 不变，
    /// `AppCatalog` 的「内容未变化则不发布」判定会认为没变，
    /// 界面就继续显示旧名称、继续用失效的旧 url（点图标无反应），直到重启。
    static func == (lhs: AppItem, rhs: AppItem) -> Bool {
        lhs.id == rhs.id && lhs.name == rhs.name && lhs.url == rhs.url && lhs.addedAt == rhs.addedAt
    }
}
