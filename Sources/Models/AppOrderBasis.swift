import Foundation

/// 图标网格的排列顺序依据（设置页可切换）。
enum AppOrderBasis: String, CaseIterable, Identifiable {
    /// 按应用首次被加入目录的先后排列，新应用追加在末尾。
    case added
    /// 按显示名称排列。
    case name
    /// 用户拖动后的自定义顺序。
    case custom

    var id: String { rawValue }

    static let fallback: AppOrderBasis = .added

    var title: String {
        switch self {
        case .added: return "按添加顺序"
        case .name: return "按名称"
        case .custom: return "自定义"
        }
    }
}
