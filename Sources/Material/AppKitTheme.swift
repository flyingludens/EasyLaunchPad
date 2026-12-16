import AppKit

/// 项目的桌面定制层：只放 MD 基准没有对应角色的语义色与平台桥接。
/// 几何、字号、形状继续读 `Md.*` / `Fd.*`，这里不重复官方数值。
enum AppKitTheme {
    enum Semantic {
        /// 成功 / 正向语义（fang-material-style color-extras positive #2ea043；
        /// MD 40 个标准角色里没有 success）。
        static let positive = NSColor(
            srgbRed: 0x2e / 255.0,
            green: 0xa0 / 255.0,
            blue: 0x43 / 255.0,
            alpha: 1
        )

        /// 危险色暗档（color-extras dangerDim #a61f1f；删除等次级强调用，
        /// 比 MD error 的亮红更沉，在纯黑底上不刺眼）。
        static let dangerDim = NSColor(
            srgbRed: 0xa6 / 255.0,
            green: 0x1f / 255.0,
            blue: 0x1f / 255.0,
            alpha: 1
        )
    }
}
