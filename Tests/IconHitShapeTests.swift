import CoreGraphics
import XCTest
@testable import EasyLaunchPad

/// 图块命中区域的回归测试。
///
/// 对应缺陷：图块（tileWidth × tileHeight）比「图标 + 名称」的并集大，
/// 之前用 Rectangle 覆盖整个图块，点在图块留白处也会打开应用。
final class IconHitShapeTests: XCTestCase {

    private func tileRect(for level: IconSizeLevel) -> CGRect {
        CGRect(x: 0, y: 0, width: level.tileWidth, height: level.tileHeight)
    }

    func testIconCenterIsHittable() {
        for level in IconSizeLevel.allCases {
            let geometry = IconHitGeometry(size: level)
            let rect = tileRect(for: level)
            let iconRect = geometry.iconRect(in: rect)
            XCTAssertTrue(
                geometry.hitTest(CGPoint(x: iconRect.midX, y: iconRect.midY), in: rect),
                "\(level.title) 尺寸下图标中心必须可点"
            )
        }
    }

    func testNameAreaIsHittable() {
        for level in IconSizeLevel.allCases {
            let geometry = IconHitGeometry(size: level)
            let rect = tileRect(for: level)
            let nameRect = geometry.nameRect(in: rect)
            XCTAssertTrue(
                geometry.hitTest(CGPoint(x: nameRect.midX, y: nameRect.midY), in: rect),
                "\(level.title) 尺寸下名称区域必须可点，否则无法通过名称启动应用"
            )
        }
    }

    /// 核心断言：图标左右两侧的留白不属于命中区。
    /// 这部分宽度是 (tileWidth - iconPoint) / 2，正是「点空白处误开应用」的来源。
    func testSidePaddingIsNotHittable() {
        for level in IconSizeLevel.allCases {
            let geometry = IconHitGeometry(size: level)
            let rect = tileRect(for: level)
            let iconRect = geometry.iconRect(in: rect)
            let y = iconRect.midY
            let leftPadding = CGPoint(
                x: iconRect.minX - geometry.tolerance - 8,
                y: y
            )
            XCTAssertFalse(
                geometry.hitTest(leftPadding, in: rect),
                "\(level.title) 尺寸下图标左侧留白不应可点"
            )
            let rightPadding = CGPoint(
                x: iconRect.maxX + geometry.tolerance + 8,
                y: y
            )
            XCTAssertFalse(
                geometry.hitTest(rightPadding, in: rect),
                "\(level.title) 尺寸下图标右侧留白不应可点"
            )
        }
    }

    /// 图块内真正属于留白的区域必须点不到。
    ///
    /// 不能笼统断言「四角不可点」：`small` 尺寸下 nameWidth(100) 几乎等于
    /// tileWidth(104)，名称带本来就覆盖底部两角。这里按几何动态取留白点，
    /// 只在留白确实存在时才断言。
    func testPaddingRegionIsNotHittable() {
        for level in IconSizeLevel.allCases {
            let geometry = IconHitGeometry(size: level)
            let rect = tileRect(for: level)
            let iconRect = geometry.iconRect(in: rect)
            let nameRect = geometry.nameRect(in: rect)

            // 图标行的左右留白：图块边缘与图标边缘之间的中点
            let iconRowY = iconRect.midY
            let leftGap = iconRect.minX - rect.minX
            if leftGap > geometry.tolerance * 2 {
                let point = CGPoint(x: rect.minX + leftGap / 2, y: iconRowY)
                XCTAssertFalse(
                    geometry.hitTest(point, in: rect),
                    "\(level.title) 尺寸下图标左侧留白 \(point) 不应可点"
                )
            }
            let rightGap = rect.maxX - iconRect.maxX
            if rightGap > geometry.tolerance * 2 {
                let point = CGPoint(x: rect.maxX - rightGap / 2, y: iconRowY)
                XCTAssertFalse(
                    geometry.hitTest(point, in: rect),
                    "\(level.title) 尺寸下图标右侧留白 \(point) 不应可点"
                )
            }

            // 图标上方的顶部留白
            let topGap = iconRect.minY - rect.minY
            if topGap > geometry.tolerance * 2 {
                let point = CGPoint(x: rect.midX, y: rect.minY + topGap / 2)
                XCTAssertFalse(
                    geometry.hitTest(point, in: rect),
                    "\(level.title) 尺寸下图标上方留白 \(point) 不应可点"
                )
            }

            // 名称下方的底部留白
            let bottomGap = rect.maxY - nameRect.maxY
            if bottomGap > geometry.tolerance * 2 {
                let point = CGPoint(x: rect.midX, y: rect.maxY - bottomGap / 2)
                XCTAssertFalse(
                    geometry.hitTest(point, in: rect),
                    "\(level.title) 尺寸下名称下方留白 \(point) 不应可点"
                )
            }
        }
    }

    /// 命中区必须严格小于图块：否则说明留白又被算回去了。
    func testHitAreaIsSmallerThanTile() {
        for level in IconSizeLevel.allCases {
            let geometry = IconHitGeometry(size: level)
            let rect = tileRect(for: level)
            let tileArea = rect.width * rect.height
            // 用 1pt 网格采样估算命中面积占比
            var hits = 0
            var total = 0
            var y = rect.minY
            while y < rect.maxY {
                var x = rect.minX
                while x < rect.maxX {
                    total += 1
                    if geometry.hitTest(CGPoint(x: x, y: y), in: rect) { hits += 1 }
                    x += 1
                }
                y += 1
            }
            let ratio = Double(hits) / Double(total)
            XCTAssertLessThan(
                ratio, 0.92,
                "\(level.title) 尺寸下命中区占图块 \(String(format: "%.1f%%", ratio * 100))，留白未被排除"
            )
            XCTAssertGreaterThan(
                ratio, 0.25,
                "\(level.title) 尺寸下命中区只占 \(String(format: "%.1f%%", ratio * 100))，收得过紧"
            )
            _ = tileArea
        }
    }

    /// 图标与名称之间的间距属于命中区（视觉上是一体的，留空隙反而奇怪）。
    func testGapBetweenIconAndNameIsHittable() {
        for level in IconSizeLevel.allCases {
            let geometry = IconHitGeometry(size: level)
            let rect = tileRect(for: level)
            let iconRect = geometry.iconRect(in: rect)
            let point = CGPoint(x: rect.midX, y: iconRect.maxY + level.nameSpacing / 2)
            XCTAssertTrue(
                geometry.hitTest(point, in: rect),
                "\(level.title) 尺寸下图标与名称之间应可点，避免点击手感出现断层"
            )
        }
    }

    /// 命中区必须完整覆盖图标本体，不能因为收紧而让图标边缘点不到。
    func testEntireIconIsHittable() {
        for level in IconSizeLevel.allCases {
            let geometry = IconHitGeometry(size: level)
            let rect = tileRect(for: level)
            let iconRect = geometry.iconRect(in: rect).insetBy(dx: 1, dy: 1)
            for point in [
                CGPoint(x: iconRect.minX, y: iconRect.minY),
                CGPoint(x: iconRect.maxX, y: iconRect.minY),
                CGPoint(x: iconRect.minX, y: iconRect.maxY),
                CGPoint(x: iconRect.maxX, y: iconRect.maxY),
            ] {
                XCTAssertTrue(
                    geometry.hitTest(point, in: rect),
                    "\(level.title) 尺寸下图标本体四角必须可点，命中区不能收得过紧"
                )
            }
        }
    }

    /// 相邻图块之间的缝隙（间距中线）必须点不到任何一侧，否则点缝隙会误开应用。
    func testGapBetweenTilesIsNotHittable() {
        for level in IconSizeLevel.allCases {
            let geometry = IconHitGeometry(size: level)
            let leftRect = tileRect(for: level)
            // 右侧相邻图块：整体平移一个 (tileWidth + spacing)
            let offset = level.tileWidth + level.spacing
            let rightRect = leftRect.offsetBy(dx: offset, dy: 0)
            let gapX = leftRect.maxX + level.spacing / 2
            let iconRect = geometry.iconRect(in: leftRect)
            let point = CGPoint(x: gapX, y: iconRect.midY)
            XCTAssertFalse(
                geometry.hitTest(point, in: leftRect),
                "\(level.title) 尺寸下左侧图块不应命中缝隙"
            )
            XCTAssertFalse(
                geometry.hitTest(point, in: rightRect),
                "\(level.title) 尺寸下右侧图块不应命中缝隙"
            )
        }
    }

    /// 外扩容差应当很小：过大等于把留白又还回去了。
    func testHitToleranceStaysSmall() {
        for level in IconSizeLevel.allCases {
            XCTAssertLessThanOrEqual(level.hitTolerance, 4,
                                     "\(level.title) 的外扩容差不能太大，否则等于取消本次收紧")
            XCTAssertGreaterThanOrEqual(level.hitTolerance, 0)
        }
    }
}
