# Changelog

本文件记录本项目的所有重要变更。
All notable changes to this project are documented in this file.

格式遵循 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)，版本号遵循 [语义化版本](https://semver.org/lang/zh-CN/)。
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### 变更 / Changed

- 界面样式迁移到 fang-material-style（md-fang 标准）：新增 `Sources/Material/` 令牌层（MD 颜色 / 字阶 / 形状 / 阴影 + FD 桌面密度），启动器搜索栏、页码圆点、图标标签与阴影、菜单栏面板、设置窗口全部改用令牌与 MD 自创组件（分区卡片、设置行、按钮、开关、分段控件），固定深色外观；业务代码不再写裸色值 / 字号 / 圆角。
  The UI now follows fang-material-style (md-fang standard): a token layer under `Sources/Material/` supplies MD colors, typescale, shapes and elevation plus FD desktop density, and the launcher chrome, menu bar panel and settings window all consume tokens through SwiftUI ports of the library's own components. The app stays in dark appearance and business code no longer hardcodes colors, font sizes or corner radii.

### 修复 / Fixed

- 「按添加顺序」看起来仍按名称排列。原因：首次记录添加顺序时沿用了按名称排序的扫描结果，导致「按添加顺序」和「按名称」内容相同。现在用应用 bundle 的创建时间初始化添加顺序，并通过版本号对已有用户重建一次；之后新装应用仍追加在末尾。
  "By added order" still looked alphabetical. The first added-order list was seeded from the name-sorted scan result, so it matched name ordering. It is now initialized from each app bundle's creation date, with a one-time versioned rebuild for existing users; later installs still append to the end.
- 新安装的应用可能一直显示带禁用标记的通用图标。原因：应用还在拷贝或签名未完成时目录刷新就收录了它，`NSWorkspace` 此时只返回临时占位图，图标缓存把它永久保存了。现在图标层识别这种占位图且不写缓存，图块按退避自动重试，等 bundle 就绪后换成真实图标。
  Newly installed apps could stay stuck on the generic application icon with a prohibited badge. While an app was still being copied or signed, a directory refresh listed it and `NSWorkspace` returned only a temporary placeholder, which the icon cache kept forever. The icon store now detects that placeholder, skips caching it, and the tile retries with backoff until the real icon is available.

## [2.7.9] - 2026-12-15

### 新增 / Added

- 设置新增「排列顺序依据」：默认按添加顺序（应用首次被收录的先后，新应用排在末尾），也可按名称排列；拖动图标调整位置后自动切到「自定义」，旧版已拖过顺序的用户升级后保持自定义。
  Settings now has an "Order by" option. The default is the order apps were first added (new apps go last), name ordering is also available, and dragging an icon switches automatically to Custom; users who already dragged icons before this update keep their custom order.

## [2.7.8] - 2026-12-13

### 新增 / Added

- 记住上次停留的页面：再次呼出、重启应用都回到那一页，不再每次都从第一页开始。
  - 页码存在偏好里（`lastPageIndex`）；坏值（负数、被 `defaults write` 写成字符串）回落第一页。
  - 应用数变少时收敛到最后一页，不会停在已不存在的空页上。
  - 搜索时页码会被结果数挤小，那不是用户的选择，所以只在没有搜索时记录。
  The launcher remembers the last page you were on, across summons and across launches. The page index is persisted, clamped to the pages that still exist, and only recorded while the search field is empty (searching shrinks the page count artificially and would otherwise overwrite the real position).

## [2.7.7] - 2026-12-07

### 修复 / Fixed

- 松手落位时图标先横向偏一格再滑上去。原因：落位要先把位移从「相对旧槽位」换算成「相对落点」，再让父视图换数组；这两件事当时被拆在两个事务里，且清零动画放到下一运行回合才装。动画从**上一帧的渲染值**（相对旧槽位的位移）起步，而布局已经移到落点，两者相差一个槽位宽度，画面上就是先横跳再落位。
  现在换算与换数组在同一个「禁动画」事务里完成，紧接着把位移弹回 0；Spring 的起点就是换算后的落点位移，视觉位置连续。跨页时拿不到落点槽位中心，直接归零瞬移，也不跳。
  The icon shifted sideways before settling on drop. Landing requires converting the offset from "relative to the old slot" to "relative to the target slot", then swapping the array; those were split across transactions and the settle animation was installed a runloop later. The animation started from the previously rendered value (relative to the old slot) while the layout had already moved, so it began one slot width away. Now the conversion and the array swap happen in the same animations-disabled transaction, then the offset springs to zero, so the visual position stays continuous. Cross-page drops have no target center and snap instead, which never jumps.

## [2.7.6] - 2026-12-07

### 修复 / Fixed

- 换位瞬间被拖图标「先回原位再回来」，且看不到「把邻居挤开」的过程。上一版的做法是拖动期间真改数组、再用同曲线动画抵消位移——布局一变，被拖图块的中心就跟着动，抵消本质是跟 SwiftUI 的布局动画赛跑；同一帧里还写了两笔位移状态，于是出现先回原位再弹回。
  改用社区验证的标准做法（Apple 的 `reorderable()`/`reorderContainer` 是 macOS 26 起的 API，本项目部署目标 15.0 用不了）：
  - 拖动期间**不改数组**，只维护起点 `from` 与落点 `to`；被拖图块的布局因此固定，位移就是纯粹的指针位移，没有任何槽位换算，不可能漂。
  - 其余图块按 `from…to` 区间各自让一格（`GridGeometry.shift`，跨行时让一整行），位移带弹性动画——这就是「把邻居挤开」的观感。
  - 松手时在**禁用动画的事务**里换数组并清零所有位移，画面原地不动；随后被拖图块用一个弹簧滑进槽位。
  Dragging showed a flicker (the icon jumped home and back) and no push-out of the neighbours. The previous approach really reordered the array while dragging and cancelled the movement with a matching-curve animation — the dragged tile's center moved with the layout, so it was racing SwiftUI's layout animation, and two offset writes in one frame produced the jump. Now the standard pattern is used: the array is untouched during the drag (only `from`/`to` change, so the dragged tile's layout is fixed and its offset is pure pointer translation), the items between `from` and `to` each shift one slot with a spring (the push-out effect), and on drop the array is swapped and offsets zeroed inside a transaction with animations disabled, so nothing moves on screen; the dragged icon then springs into its slot. Apple's `reorderable()`/`reorderContainer` modifiers start at macOS 26, above this project's 15.0 deployment target.

## [2.7.5] - 2026-12-07

### 变更 / Changed

- 换位不再过于灵敏。判定从「指针落在哪一格」改为「被拖图标中心相对当前槽位中心的位移」，并且必须越过半格再加 12pt 余量才换；往回拖要走同样距离才退回。指针贴着图标边缘抓取时，以前图标刚动、指针先过界就换位，现在要图标本体明显压到目标格上。
  Slot switching is no longer hair-triggered. The decision now uses the dragged icon's center relative to its current slot center, and requires crossing half a cell plus a 12pt margin; returning needs the same distance. Grabbing near the icon's edge used to switch slots as soon as the pointer crossed, before the icon did.
- 拖动有动效了：抓起的图标轻微放大并带投影（0.12s）；其余图标用 0.18s 缓动滑动让位；被拖图标用同一曲线反向收缩自身位移，因此滑动过程中仍钉在指针上。
  Dragging now has motion: the lifted icon scales slightly with a shadow (0.12s), the other icons slide with a 0.18s ease, and the dragged icon cancels its own offset with the same curve so it stays pinned to the pointer while everything moves.

## [2.7.4] - 2026-12-07

### 变更 / Changed

- 恢复拖动时的换位预览：被拖图标跨过别的槽位时，其余图标立即让位（不再等松手才生效），被拖图标仍严格贴着指针。
  实现上两件事同时成立：
  - 跟随偏移改为在 `body` 里按「指针 − 当前槽位中心」**同帧**现算（`DragFollowGeometry`），不再走 `onChange` 写状态。写状态要等下一帧，换位那一帧就会露出一帧错位。
  - 重排本身是瞬时的，不套 `withAnimation`。布局一旦带 0.18s 动画，被拖图块的中心在动画期间既不是旧槽位也不是新槽位，跟随偏移算不准，图标就会从指针下面漂走——2.7.2 的错位就是这么来的。
  代价是让位没有滑动过渡，是即时的。松手时被拖图标用 0.15s 滑进槽位。
  Swap preview while dragging is back: crossing a slot makes the other icons yield immediately instead of waiting for the drop, while the dragged icon stays pinned to the pointer. Two things make that hold: the follow offset is now computed inside `body` from "pointer − current slot center" in the same frame (via `DragFollowGeometry`) instead of being written through `onChange` (a state write lands one frame late and shows as a one-frame jump on every swap), and the reorder itself is instantaneous rather than wrapped in `withAnimation` (with a layout animation the dragged tile's center is neither at the old nor the new slot for 0.18s, so the compensation is wrong and the icon drifts — this is what broke 2.7.2). The trade-off: the other icons snap instead of sliding. On release the dragged icon slides into its slot in 0.15s.

## [2.7.3] - 2026-12-07

### 修复 / Fixed

- 2.7.2 的拖动浮层过度设计，引入两个新问题：图标与指针明显错位、拖动明显卡顿。整套回退，改用更小的做法：
  - 位移回到图块自身（`pointerDelta`，相对抓取点计算）。浮层方案把指针位置放在根视图状态里，指针每动一次整棵网格（81 个图块）都要重算——这就是卡顿来源；现在是每帧只重算被拖的那一个图块。
  - 拖动期间不再实时改顺序。数组一变网格就重排，被拖图块必须跟着走，于是出现「两个图标互换」；松手时一次落位，途中其他图标不动。
  - 删除 `DragOverlayGeometry` 与其单测，整块净减 132 行。
  Dragging regressed in 2.7.2: the dragged icon drifted from the pointer and the grid stuttered. The overlay approach is reverted: the pointer delta lives inside the dragged tile again (so only that one view re-evaluates per move, instead of the whole 81-tile grid), and the order no longer changes during the drag — the array reorder moved the dragged tile by layout, which is what produced the "two icons swapping" feel and the drift. Order is applied once on release. `DragOverlayGeometry` and its tests are deleted; the change is a net -132 lines.

## [2.7.2] - 2026-12-07

### 修复 / Fixed

- 拖动图标换位时，被拖动的图标自己也参与了换位动画，观感像「两个图标互换位置」，拖动过程缺乏稳定感。
  根因是图块始终留在网格布局里：它的中心由列表顺序决定，换位时跟着一起动，`withAnimation` 的动画它同样吃得到（`.transaction` 只能清掉视图内部的动画，清不掉布局经手的那一段）。
  现在拖动中的图块**脱离布局**：本体隐藏但继续持有拖拽手势，另有一个浮层按「指针位置 + 抓取瞬间偏移」直接摆放，换位多少次都不会重新读槽位；补位动画只作用于其余图块。浮层几何抽到 `DragOverlayGeometry` 并有单测；拖拽被切页或隐藏打断时浮层一并收起，不会留下隐身图块。
  Dragging an icon also animated the dragged icon itself, so it read as "two icons swapping places" and felt unstable. The tile stayed in the grid flow, so its center came from the list order and moved with every reorder; `.transaction` could not cancel that part of the animation because the layout step belongs to the parent. The dragged tile now leaves the flow: the original stays hidden but keeps the drag gesture, while an overlay is placed purely from "pointer position + grab offset" and never re-reads a slot; only the other tiles animate into their new places. Overlay geometry lives in `DragOverlayGeometry` with unit tests, and an interrupted drag (page flip or hide) tears the overlay down instead of leaving an invisible tile behind.

## [2.7.1] - 2026-12-07

### 修复 / Fixed

- 检查更新报「网络请求失败」。根因是 GitHub 未认证 API 限流 60 次/小时且**按出口 IP 计数**：走系统代理时这个额度由同一个代理出口上的所有用户共享，被用光后请求拿 `403 rate limit exceeded`，重试也不会立刻好转。本机实测经代理请求 API 长期 403，而 Release 的普通下载端点正常。
  之前只有笼统的 HTTP 失败文案，看不出是限流。现在：
  - **优先读发布清单** `releases/latest/download/latest.json`（普通下载端点，不占 API 配额），内容为 `{tag, package, sha256}`，由 `scripts/release-manifest.sh` 生成并随 Release 上传；
  - API 作为第二级来源，带 `If-None-Match`，304 按 GitHub 规则不计入限流；
  - 成功获取过 Release 后写入缓存（tag、下载地址、SHA-256，24 小时内有效），两级都失败时用它兜底；
  - 403/429 明确报「限流」并给出可重试时间，不再混在「网络请求失败」里。
  Checking for updates failed with "network request failed". The GitHub unauthenticated API limit is 60/hour **per egress IP**; behind a system proxy that quota is shared by everyone on the same proxy egress, so the request gets `403 rate limit exceeded` and retrying does not immediately help. The old code showed a generic HTTP failure, which hid the cause. The updater now reads a release manifest at `releases/latest/download/latest.json` first (a plain download endpoint, not the rate-limited API), falls back to the API with `If-None-Match` (a 304 does not count against the limit), and keeps a 24h cache of the last good release (tag, URL, SHA-256) as the final fallback. 403/429 is reported as rate limiting with a retry time instead of a generic network error. The manifest is produced by `scripts/release-manifest.sh` and uploaded with every release.

### 说明 / Notes

- 本版仍附带过渡 DMG：2.6.x 里的旧更新器只认 DMG。
  This release still ships the transitional DMG because 2.6.x builds only understand DMG.

## [2.7.0] - 2026-12-07

### 变更 / Changed

- 呼出不再重建整棵视图树。窗口与 contentView 常驻，每次呼出只做一次状态复位（清搜索、复位选中、重放入场动画）。81 个应用下实测呼出路径 96 → 51 ms（同一进程内交替测量取中位数）。
  Summoning no longer rebuilds the whole view tree. The window and its content view stay alive; each summon only resets transient state. Measured summon path dropped from 96 ms to 51 ms with 81 apps (interleaved A/B, median).
- 图标预热按 CPU 核数分批并发，同一路径的在途请求合并。冷启动预热 71 → 16 ms。
  Icon prewarming now runs in CPU-count batches and merges in-flight requests per path. Cold prewarm dropped from 71 ms to 16 ms.
- 状态复位改为先比对再写。一次多余的 `@State` 写入会让 81 个图块的 body 全部重算，实测这一项就把复用路径从 85 ms 压到 51 ms。
  State resets compare before writing. One redundant `@State` write re-evaluates all 81 tile bodies; removing them alone took the reuse path from 85 ms to 51 ms.

### 修复 / Fixed

- 应用内更新读不到更新包。Release 自 2.6.1 起只发 PKG，而更新器仍在找 DMG，检查更新必然以「未找到 DMG 资产」失败。现在下载并校验 PKG，用 `pkgutil --expand-full` 取出应用后原地替换，不需要 root，也不弹管理员授权。
  In-app update could not find a package. Releases since 2.6.1 ship PKG only while the updater still looked for a DMG, so every check failed with "no DMG asset". It now downloads and verifies the PKG and extracts the app with `pkgutil --expand-full`, replacing it in place without root or an admin prompt.

### 说明 / Notes

- 本版 Release 额外附带一个过渡用 DMG：已安装的 2.6.x 里带的仍是旧更新器，只认 DMG。2.7.0 起只发 PKG，DMG 不再出现在后续版本。
  This release also ships a transitional DMG: installed 2.6.x builds still carry the old DMG-only updater. From 2.7.0 on, only PKG is published.

### 测试 / Tests

- 新增 `Tests/PerfBenchTests.swift`（可复跑的性能对照）与 `Tests/UpdateCheckerParsingTests.swift`（Release 资产形状覆盖：缺 digest、只有 DMG、非 SHA-256）。
  Added `Tests/PerfBenchTests.swift` (re-runnable perf comparison) and `Tests/UpdateCheckerParsingTests.swift` (release asset shapes: missing digest, DMG-only, non-SHA-256).

## [2.6.2] - 2026-12-03

### 变更 / Changed

- 背景滑块改为控制**不透明度**而非透明度。`1` 完全不透明且为默认值，`0` 完全透明。旧值自动迁移（旧透明度取反，更旧的暗度值沿用）。
  The background slider now controls **opacity** instead of transparency. `1` is fully opaque and is the default; `0` is fully transparent. Existing values migrate automatically (old transparency is inverted, older dim values carry over).

### 修复 / Fixed

- 背景滑块手感不准，65% 就已像全透明。两条曲线都被压缩：模糊用 `min(1, (1-t) × 1.4)`，在透明度 28.6% 就饱和，滑块后半段失效；压暗遮罩上限 `0.55`，所以不透明端仍有 45% 桌面透出。两条曲线现都线性映射到 `[0, 1]`，统一在 `BackgroundAppearance` 中定义，视图与设置页预览共用。
  The background slider felt inaccurate: 65% already looked fully transparent. Two curves were compressed. Blur used `min(1, (1-t) × 1.4)`, saturating at 28.6% transparency so the rest of the slider did nothing. The dim overlay capped at `0.55`, so the opaque end still let 45% of the desktop through. Both curves are now linear across `[0, 1]`, defined once in `BackgroundAppearance` and shared by the view and the settings preview.

## [2.6.1] - 2026-12-03

### 新增 / Added

- 支持覆盖安装。`scripts/pkg/preinstall` 在文件落地前退出运行中的实例并删除旧 bundle。Installer 按 BOM 覆盖，而 BOM 只描述新包内容，旧版本独有的文件会残留并破坏签名（`sealed resource missing`），导致应用无法启动。
  In-place upgrade support. `scripts/pkg/preinstall` quits the running instance and removes the old bundle before files land. Installer overwrites per BOM, and the BOM only describes the new package's contents, so stale files from an older version would break the signature (`sealed resource missing`) and leave the app unable to launch.
- `postinstall` 在清除隔离属性后立即用 `codesign --verify` 校验签名。
  `postinstall` verifies the signature with `codesign --verify` right after clearing quarantine.
- `build-pkg.sh` 展开产出的包，确认两个脚本都进了包。参数写错时 `pkgbuild` 会静默只带一个脚本。
  `build-pkg.sh` expands the built package to confirm both scripts shipped. A wrong argument makes `pkgbuild` silently include only one script.

### 变更 / Changed

- **破坏性（分发方式）**：PKG 成为唯一发布格式。DMG 与安装助手移除，`scripts/build-dmg.sh` 与 `scripts/make_dmg_background.swift` 删除。
  **Breaking (distribution):** PKG is now the only release format. The DMG and its installer helper are gone; `scripts/build-dmg.sh` and `scripts/make_dmg_background.swift` are removed.
- `scripts/install.sh` 改为下载 PKG 并调用 `installer`，不再挂载 DMG。
  `scripts/install.sh` downloads the PKG and runs `installer` instead of mounting a DMG.
- Homebrew cask 改为安装 `.pkg` 资产。
  Homebrew cask installs the `.pkg` asset.

### 修复 / Fixed

- 小图标时底部应用名被截断。行数按「窗口高度减 120」推算，而视图实际为搜索栏与上下间距预留 242pt。1440×900 屏小图标时排出 5 行需 676pt，可用仅 658pt，18pt 溢出把 34pt 的名称切掉一半。
  Bottom row app names were clipped at the small icon size. Row count came from window height minus a hard-coded 120, while the view actually reserves 242pt for the search bar and vertical spacing. On a 1440×900 screen with small icons this produced 5 rows needing 676pt against 658pt available; the 18pt overflow cut a 34pt label in half.
- 搜索框无法输入中文。输入法候选窗被启动器盖住：窗口层级是 `.screenSaver`（1000），而候选窗在 `.popUpMenu`（101）。改为 100，仍高于 Dock（20）与菜单栏（24）。
  Search field could not accept Chinese input. The IME candidate window was hidden behind the launcher: the window level was `.screenSaver` (1000) while candidates live at `.popUpMenu` (101). Lowered to 100, still above the Dock (20) and menu bar (24).
- 作者署名在关于页、`NSHumanReadableCopyright` 与两份 README 中统一为 `flyingludens`。
  Author name unified to `flyingludens` in the About page, `NSHumanReadableCopyright`, and both READMEs.

## [2.6.0] - 2026-12-02

### 新增 / Added

- 图标右键菜单：打开、在访达中显示、固定到程序坞（已固定时显示「从程序坞移除」）、隐藏、移到废纸篓。程序坞状态每次打开菜单时实时读取，手动改动也准确。
  Right-click context menu on every icon: Open, Show in Finder, Pin to Dock (or Remove from Dock when already pinned), Hide, Move to Trash. Dock state is read on each open, so manual Dock changes are reflected.
- `DockService` 读写程序坞的 `persistent-apps` 列表。
  `DockService` reads and writes the Dock's `persistent-apps` list.

### 修复 / Fixed

- 可点击区域不再覆盖整个图块。图块 140×150 而图标 96×96，两侧各 22pt 留白与图块之间的缝隙都会响应点击。命中判定改为图标与名称的并集加 2pt 容差，实测命中面积从占图块 100% 降到 66–82%。
  Clickable area no longer covers the whole tile. The tile is 140×150 while the icon is 96×96, so 22pt of padding on each side and the gaps between tiles all responded to clicks. Hit testing now uses the union of the icon and label plus a 2pt tolerance; measured hit area dropped from 100% of the tile to 66–82%.
- 首次启动不再提示「已损坏」或「无法验证」。ad-hoc 签名加隔离属性正是 Gatekeeper 拒绝的组合，决定成败的是该属性而非代码。应用现在每次成功启动后、以及自动更新替换 bundle 后都会清除它。DMG 安装助手、curl 脚本与 Homebrew cask 也都会清除。
  First launch no longer reports "damaged" or "cannot verify". Ad-hoc signing plus the quarantine attribute is what Gatekeeper rejects; the attribute alone decides the outcome, not the code. The app now strips it after each successful launch and after replacing its bundle during an auto-update. The DMG installer, curl script, and Homebrew cask all clear it as well.
- 自动更新回滚会删掉已安装的应用。回滚先删除备份再尝试移回，旧 bundle 因此丢失。现在改为先清理目标再恢复备份。
  Auto-update rollback deleted the installed app. The rollback removed the backup before trying to move it back, so the old bundle was gone. It now clears the target before restoring.
- 自动更新把应用路径插值进 `sh -c`，路径含引号或 `$()` 时可执行任意命令。改为按位置参数传递。
  Auto-update interpolated the app path into `sh -c`, allowing command execution when the path contained quotes or `$()`. Passed as a positional argument now.
- 只要曾开启过「登录时自动启动」，之后手动启动就不再弹出启动器。启动来源改为按控制台登录时间判断，120 秒内算登录项启动。
  Manually launching skipped the launcher after "Open at login" had ever been enabled. Launch origin is now derived from the console login time; within 120s counts as a login item.
- `⌘A` 作为快捷键会被回退成 F4。`kVK_ANSI_A` 的值是 0，旧逻辑用 `> 0` 判断是否已配置快捷键。
  `⌘A` as hotkey reverted to F4. `kVK_ANSI_A` is 0, and the old check used `> 0` to decide whether a hotkey was configured.
- 首次启动图标尺寸是「小」而非「中」。`small` 的原始值是 0，与 `UserDefaults` 缺键默认值冲突。
  First-launch icon size was Small instead of Medium. `small` has raw value 0, colliding with the `UserDefaults` missing-key default.
- 并发目录扫描会让刚隐藏的应用重新出现；应用升级与改名后网格不刷新；搜索期间目录变化会重置筛选结果。
  Concurrent directory scans could resurrect a just-hidden app; app upgrades and renames did not refresh the grid; a directory change during search reset the filtered results.
- 淡出动画期间再次呼出，会让控制器误以为窗口可见而实际不可见。
  Re-showing during the fade-out left the controller believing the window was visible while it was not.
- 在其他窗口按 Option 会让启动器一打开就进入删除模式。
  Pressing Option in another window put the launcher into delete mode on open.
- 更新状态机可重入：下载期间再次检查、重复安装请求，都会冲掉进度。
  Update state machine was re-entrant: checking during download, and duplicate install requests, both clobbered progress.
- 版本号解析对 `V1.2.3`、`1.2.3-beta.1`、`1.2.x` 处理有误，导致漏更新或误报新版本。
  Version parsing mishandled `V1.2.3`, `1.2.3-beta.1`, and `1.2.x`, causing missed or spurious updates.
- 快捷键录制器重复点击会泄漏事件监视器，非法按键提示不会消失。
  Hotkey recorder leaked an event monitor on repeated clicks, and the invalid-key hint never cleared.
- `⌘,` `⌘.` `⌘/` 显示为 `Key 43`。
  `⌘,` `⌘.` `⌘/` displayed as `Key 43`.
- 只按 Shift 的字母组合可被注册，会全局阻止输入大写字母。
  Shift-only letter combinations could be registered, which would block typing uppercase letters system-wide.

### 变更 / Changed

- DMG 脚本固定 ad-hoc 签名并校验签名完整性，校验失败即终止打包，避免发出「装好必定报已损坏」的包。
  The DMG script pins ad-hoc signing and verifies signature integrity, failing the build rather than shipping a bundle that always reports "damaged".

## [2.5.3] - 2026-09-15

### 修复 / Fixed

- 菜单栏切换改用精确的本地鼠标事件监视器，替代按钮 action（按下与抬起各可能触发一次，导致二次点击「关了又弹」）。
  Menu bar toggle now uses a precise local mouse-event monitor instead of the button action, whose down/up timing could double-fire.
- 按压反馈不再整块变灰：图标本体按下时缩小变暗。
  Press feedback no longer greys out the whole tile: the icon itself shrinks and dims while pressed.

### 变更 / Changed

- 背景模糊通过 `NSVisualEffectView`（`behindWindow`）与滑块对应：全透明时桌面清晰无模糊，压暗遮罩同步淡出。
  Background blur now maps to the slider via `NSVisualEffectView` (`behindWindow`): full transparency shows the crisp desktop with no blur, and the dim overlay fades proportionally.

## [2.5.2] - 2026-09-15

### 新增 / Added

- 背景滑块更名为「背景透明度」（0% 最暗，100% 全透明，默认 65%），并新增实时预览卡片。旧值自动迁移。
  Background slider renamed to "Background Transparency" (0% darkest, 100% fully transparent, default 65%) with a live preview card. Old values migrate automatically.
- 点击图标后先闪光再启动。
  Clicking an icon flashes it before launching.

### 修复 / Fixed

- 再次点击菜单栏图标能可靠关闭面板：以面板实际可见性为切换依据，并对重复触发去抖。
  A second click on the menu bar icon reliably closes the panel: toggling is based on actual panel visibility with double-fire debounce.

## [2.5.1] - 2026-09-15

### 新增 / Added

- 设置页新增背景暗度滑块（0–100%，默认 35%），实时生效并持久化。
  Background dim slider in Settings (0–100%, default 35%), applied live and persisted.

### 变更 / Changed

- 方向键改为移动选中的图标（高亮跟随，跨页自动翻页）。回车打开、Esc 关闭不变。触控板、滚轮与分页圆点切页方式不变。
  Arrow keys now move the selected icon (highlight follows, crossing pages auto-flips). Return opens, Esc closes. Trackpad, wheel, and page-dot paging are unchanged.

## [2.5.0] - 2026-09-15

### 新增 / Added

- 点击分页圆点跳转到对应页面。
  Click a page dot to jump to that page.
- 拖动时被挤占的图标滑动补位，被拖图标始终贴合指针。
  Displaced icons slide into place during drag while the dragged icon stays glued to the pointer.
- 菜单栏更新状态在检查行内展示，信息性结果自动复原。有新版本时该行变为安装入口并显示行内下载进度。
  Menu bar update status is inline in the check row and auto-reverts after informational results. When an update is available the row becomes the install action with inline download progress.

## [2.4.2] - 2026-09-15

### 修复 / Fixed

- 启动器隐藏后应用不再退出。
  The app no longer quits when the launcher hides.
- 不再重复弹出「访问其他 App 的数据」权限提示：壁纸文件读取管线已移除（系统壁纸资产属于受保护数据），背景改用原生材质模糊，GPU 合成且零文件访问。
  Removed the repeated "access data from other apps" prompt: the wallpaper file pipeline is gone (system wallpaper assets are protected data); the background uses the native material blur instead, which composites on the GPU with zero file access.
- 首次手动启动会全屏呼出，登录项启动除外。
  The launcher opens fullscreen on first manual launch, except for login-item launches.

### 变更 / Changed

- 图标拖拽简化：移除悬浮层与跨坐标空间换算，被拖图标以固定抓取偏移即时跟随指针。
  Icon dragging simplified: the floating overlay and cross-space conversion are gone; the dragged icon tracks the pointer instantly with a constant grab offset.

### 性能 / Performance

- 不再每次启动解码壁纸并做高斯模糊。
  No more per-launch wallpaper decode and Gaussian blur.
- 拖动跟随偏移改为图块局部状态，指针移动只重渲染被拖图块。
  Drag follow offset is now tile-local state, so pointer moves re-render only the dragged tile.

## [2.4.1] - 2026-09-15

### 修复 / Fixed

- 设置窗口可从菜单栏面板可靠打开；窗口由 AppKit 持有并带 `orderFrontRegardless` 兜底，不再依赖应用激活状态。
  The Settings window opens reliably from the menu bar panel; it is owned by AppKit with an `orderFrontRegardless` fallback and no longer depends on app activation state.
- 被拖图标不再与指针错位：改在独立悬浮层渲染，以固定抓取偏移跟随指针，与网格换位动画解耦。
  The dragged icon no longer drifts from the pointer: it renders in a separate overlay that tracks the pointer with a constant grab offset, decoupled from the grid reordering animation.

## [2.4.0] - 2026-09-15

### 新增 / Added

- 拖动图标排序，带滑动补位动画、屏幕边缘自动翻页、跨页移动，顺序持久化。
  Drag to rearrange icons with slide-aside animation, page auto-flip at screen edges, cross-page moves, and persisted order.
- `GridGeometry` 命中测试与应用排序逻辑，含单元测试。
  `GridGeometry` hit-testing and app ordering logic, with unit tests.

### 修复 / Fixed

- 启动应用不再卡住遮罩：窗口先淡出再异步打开应用，启动慢或弹对话框时不会被盖住。
  Launching an app no longer freezes the overlay: the window fades out first and the app opens asynchronously, so slow launches and dialogs are not covered.
- 菜单栏面板改用 `NSStatusItem` 与非激活面板，点击外部或执行条目后自动收起。
  Menu bar panel reworked with `NSStatusItem` and a non-activating panel; it auto-dismisses on outside click and after item actions.
- 偏好设置可可靠打开（先激活应用）。
  Preferences opens reliably (activates the app first).
- 「检查更新」在面板内展示状态，不再弹出独立窗口。
  "Check for Updates" shows its status inline in the panel instead of opening a separate window.
- 菜单条目样式统一，悬停高亮一致。
  Menu item styles unified with consistent hover highlighting.

### 变更 / Changed

- 关于页移除 GitHub 链接。
  About page: removed the GitHub link.

## [2.3.0] - 2026-08

### 修复 / Fixed

- 当 `/Applications` 存在历史备份目录时，自动更新不再报「同名条目已存在」。备份名唯一化（UUID 后缀），安装后尽力清理历史备份。
  Auto-update install no longer fails with "an item with the same name already exists" when a legacy backup folder exists in `/Applications`. Backup names are unique (UUID suffix), and legacy backups are cleaned up best-effort after install.

## [2.2.0] - 2026-08

### 新增 / Added

- 独立更新窗口，展示检查中、已是最新、发现新版本并可安装、下载进度、安装中与重试。
  Dedicated update window showing checking, up-to-date, new version with install, download progress, installing, and retry.
- 菜单栏面板条目悬停高亮。
  Hover highlighting for menu bar panel items.

### 修复 / Fixed

- 版本状态不再内联在菜单面板中，此前它会覆盖「检查更新」入口。
  Version status is no longer inlined in the menu panel, where it covered the check-for-updates entry.

## [2.1.0] - 2026-08

### 新增 / Added

- 菜单栏面板内联展示更新状态：检查中、已是最新、发现新版本可一键安装、下载进度、安装中、失败原因与重试。
  Menu bar panel shows update status inline: checking, up-to-date, new version with one-click install, download progress, installing, and failure reason with retry.
- 下载进度为真实字节进度，通过 `URLSession` 委托获取，菜单面板与设置页同步。
  Download progress is real: live byte-level progress via `URLSession` delegate, synced between the menu panel and Settings.

## [2.0.0] - 2026-08

### 变更 / Changed

- **破坏性（构建）**：`Info.plist` 改为引用 `MARKETING_VERSION`，此前写死为 `1.0`。
  **Breaking (build):** `Info.plist` now references `MARKETING_VERSION` instead of a hard-coded `1.0`.
- 关于页更新仓库链接文案。
  About page: updated the repository link text.

## [0.1.0] - 2026-08

首个公开版本，基于 macOS 15+ 还原经典 Launchpad 体验。
First public release. A macOS 15+ recreation of the classic Launchpad experience.

### 新增 / Added

- 全屏覆盖层窗口，即时呼出与关闭，无 Space 切换延迟。
  Full-screen overlay window: instant open and close, no Space-switching delay.
- 模糊壁纸背景（`CIFilter` 高斯模糊）加渐变暗层。
  Blurred wallpaper background (Gaussian blur via `CIFilter`) with a gradient dim layer.
- 扫描 `/Applications`、`/System/Applications`（可开关）与 `~/Applications`，按 bundle ID 去重。
  App scanning across `/Applications`, `/System/Applications` (toggleable), and `~/Applications`, deduplicated by bundle ID.
- 多页网格、分页圆点与 0.18s 切页过渡。
  Multi-page grid with page dots and a 0.18s page transition.
- 实时搜索与命中高亮。
  Live search with match highlighting.
- 全局快捷键（默认 F4），通过 Carbon `RegisterEventHotKey` 实现，设置页提供录制器与冲突检测。
  Global hotkey, F4 by default, via Carbon `RegisterEventHotKey`, with a recorder and conflict detection in Settings.
- 键盘导航：方向键、左右切页、Home/End、回车打开、Esc 退出。
  Keyboard navigation: arrow keys, left/right page switching, Home/End, Return to open, Esc to dismiss.
- 触控板手势：滑动与滚轮切页（防抖）、捏合关闭。
  Trackpad gestures: swipe and scroll page switching (debounced), pinch to close.
- 删除模式：按住 Option 图标抖动并显示徽标，可隐藏或移到废纸篓。
  Delete mode: Option makes icons jiggle with badges, leading to Hide or Move to Trash.
- 隐藏应用管理，位于菜单栏子菜单与设置页，持久化于 `UserDefaults`。
  Hidden app management in the menu bar submenu and Settings, persisted in `UserDefaults`.
- 通过 `NSOpenPanel` 手动添加应用。
  Manual app addition via `NSOpenPanel`.
- 设置页：快捷键录制、手势开关、通过 `SMAppService` 登录时启动、4 级图标大小、入场动画开关、系统应用开关、关于页。
  Settings: hotkey recording, gesture toggles, launch at login via `SMAppService`, 4 icon sizes, entry animation toggle, system app toggle, About page.
- 点击空白区域关闭。
  Click empty space to dismiss.
- 多显示器支持，在鼠标所在屏幕呼出。
  Multi-display support: opens on the screen under the mouse cursor.

### 性能 / Performance

- 目录扫描在主线程之外执行，并合并刷新。
  Directory scanning runs off the main thread with refresh coalescing.
- 图标异步加载，使用有界 `NSCache` 并在启动时预热。
  Icons load asynchronously with a bounded `NSCache` and prewarming on launch.
- 壁纸模糊只计算一次并缓存。
  Wallpaper blur cached once.
- 窗口级 alpha 淡入淡出，单次 GPU 合成。
  Window-level alpha fade, a single GPU composite.
- 图标入场动画（逐行弹入）可关闭。
  Icon entry animation (row-by-row spring) can be disabled.

### 打包 / Packaging

- `scripts/build-dmg.sh`：Release 构建、签名与定制安装页 DMG。
  `scripts/build-dmg.sh`: Release build, signing, and a customized install-page DMG.
- 完整应用图标集。
  Full app icon set.
- MIT 许可证。
  MIT license.

[2.6.2]: https://github.com/flyingludens/EasyLaunchPad/compare/v2.6.1...v2.6.2
[2.6.1]: https://github.com/flyingludens/EasyLaunchPad/compare/v2.6.0...v2.6.1
[2.6.0]: https://github.com/flyingludens/EasyLaunchPad/compare/v2.5.3...v2.6.0
[2.5.3]: https://github.com/flyingludens/EasyLaunchPad/compare/v2.5.2...v2.5.3
[2.5.2]: https://github.com/flyingludens/EasyLaunchPad/compare/v2.5.1...v2.5.2
[2.5.1]: https://github.com/flyingludens/EasyLaunchPad/compare/v2.5.0...v2.5.1
[2.5.0]: https://github.com/flyingludens/EasyLaunchPad/compare/v2.4.2...v2.5.0
[2.4.2]: https://github.com/flyingludens/EasyLaunchPad/compare/v2.4.1...v2.4.2
[2.4.1]: https://github.com/flyingludens/EasyLaunchPad/compare/v2.4.0...v2.4.1
[2.4.0]: https://github.com/flyingludens/EasyLaunchPad/compare/v2.3.0...v2.4.0
[2.3.0]: https://github.com/flyingludens/EasyLaunchPad/compare/v2.2.0...v2.3.0
[2.2.0]: https://github.com/flyingludens/EasyLaunchPad/compare/v2.1.0...v2.2.0
[2.1.0]: https://github.com/flyingludens/EasyLaunchPad/compare/v2.0.0...v2.1.0
[2.0.0]: https://github.com/flyingludens/EasyLaunchPad/compare/v0.1.0...v2.0.0
[0.1.0]: https://github.com/flyingludens/EasyLaunchPad/releases/tag/v0.1.0
