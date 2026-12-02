# Changelog

本项目遵循 [语义化版本](https://semver.org/lang/zh-CN/)。

## [2.6.2] - 2026-12

### Summary / 摘要

背景不透明度改为线性映射，默认不透明；滑块全程有效。 / Background opacity is now linear, defaults to fully opaque, and the slider stays effective across its whole range.

### 变更 / Changed

- **语义由「透明度」改为「不透明度」**：滑块值 1 = 完全不透明，0 = 完全透明。默认 1，首次使用即不透明。旧值自动迁移（旧透明度取反、更旧的暗度直接沿用），用户升级后设置不丢 / The slider now controls opacity: 1 is fully opaque and is the default. Old values migrate automatically

### 修复 / Fixed

- **滑块不准，65% 就感觉全透明**：两处压缩叠加。模糊用 `min(1, (1-t) × 1.4)`，在透明度 28.6% 就饱和，之后拖动无变化；压暗遮罩最大只有 `0.55`，所以「不透明端」仍有 45% 桌面透出。改为两条曲线都线性映射到 `[0, 1]`，并集中到 `BackgroundAppearance` 供视图与设置页预览共用 / The slider felt inaccurate because two curves were compressed: blur saturated at 28.6% transparency, and the dim overlay capped at 0.55 so the opaque end still let the desktop show through

## [2.6.1] - 2026-12

### Summary / 摘要

发布格式统一为 PKG，支持覆盖安装。 / The release format is now PKG only, with in-place upgrades.

### 变更 / Changed

- **分发格式统一为 PKG**：DMG 与安装助手移除。`scripts/build-pkg.sh` 成为唯一打包入口，`scripts/build-dmg.sh`、`scripts/make_dmg_background.swift` 删除 / Distribution is PKG-only: the DMG and its installer helper are gone, `scripts/build-pkg.sh` is the single packaging entry point
- **curl 安装脚本改为下载 PKG 并用 `installer` 安装**，不再挂载 DMG / `scripts/install.sh` now downloads the PKG and runs `installer` instead of mounting a DMG
- **Homebrew cask 改为 `pkg` 安装**，指向 `.pkg` 资产 / The cask now installs the `.pkg` asset

### 新增 / Added

- **覆盖安装**：`scripts/pkg/preinstall` 在文件落地前退出运行中的实例并整个删除旧 bundle。Installer 按 BOM 覆盖文件，而 BOM 只描述新包内容，旧版本独有的文件会残留并导致签名失效（sealed resource missing），应用装完打不开——所以必须先删再装 / In-place upgrade support: `preinstall` quits the running instance and removes the old bundle before files land. Installer overwrites per BOM, which only describes the new package's contents, so stale files from the old version would break the signature
- **安装后签名校验**：`postinstall` 清隔离属性后立即 `codesign --verify`，装坏了当场报错 / `postinstall` verifies the signature right after clearing quarantine
- **打包自检**：`build-pkg.sh` 展开产出的 PKG 确认 preinstall 与 postinstall 都在。参数写错时 `pkgbuild` 会静默只带一个脚本，覆盖安装就失去保障 / `build-pkg.sh` expands the built package to confirm both scripts shipped

### 修复 / Fixed

- **小图标时底部图标名被截断**：控制器用「窗口高度 − 120」推算每页行数，而视图里搜索栏与上下间距实际占掉 242pt，多算出的那一行被 `.clipped()` 裁掉。1440×900 屏、小图标时排出 5 行需 676pt，可用仅 658pt，溢出 18pt 正好切掉 34pt 图标名的一半。改为按网格实际可用高度推算，占位尺寸抽成 `LaunchpadLayoutMetrics` 供控制器与视图共用 / Bottom row labels were clipped at the small icon size: rows came from window height minus a hard-coded 120 while the view actually reserves 242pt
- **搜索框无法输入中文**：输入法候选框被启动器盖住。窗口层级用的是 `.screenSaver`（1000），候选窗在 `.popUpMenu`（101）。改为 100——仍压过 Dock（20）与菜单栏（24），但低于候选窗 / The IME candidate window was hidden behind the launcher: window level was `.screenSaver` (1000) while candidates live at `.popUpMenu` (101); lowered to 100

### 文档 / Docs

- 作者署名由 NonchalantLudens 统一为 flyingludens（关于页、`NSHumanReadableCopyright`、双语 README）/ Author name unified to flyingludens

## [2.6.0] - 2026-12

### Summary / 摘要

Icons now respond only where they are actually drawn, right-click opens a real context menu, and the "damaged app" first-launch problem is solved without a Developer ID. / 图标只在真正画出来的地方响应点击，右键弹出可用菜单，「应用已损坏」的首次启动问题在没有开发者账号的前提下解决。

### 新增 / Added

- **图标右键菜单**：打开 / 在访达中显示 / 固定到程序坞（已在程序坞时显示「从程序坞移除」）/ 从 EasyLaunchPad 隐藏 / 移到废纸篓。程序坞状态每次右键时实时读取，用户手动改过程序坞也准确 / Right-click context menu on every icon: Open, Show in Finder, Pin to Dock (or Remove from Dock when already pinned), Hide, Move to Trash
- **DMG 内置安装助手**（`安装助手.command`）：绕过浏览器下载带来的隔离属性，一步完成安装 / An installer command ships inside the DMG and strips the quarantine attribute in one step

### 修复 / Fixed

- **小图标时底部图标名被截断**：控制器用「窗口高度 − 120」推算每页行数，而视图里搜索栏与上下间距实际占掉 242pt，多算出的那一行被 `.clipped()` 裁掉。1440×900 屏、小图标时排出 5 行需 676pt，可用仅 658pt，溢出 18pt 正好切掉 34pt 图标名的一半。改为按网格实际可用高度推算，并把占位尺寸抽成 `LaunchpadLayoutMetrics` 供控制器与视图共用 / Bottom row labels were clipped at the small icon size: rows were derived from window height minus a hard-coded 120 while the view actually reserves 242pt, so the extra row was clipped away

- **搜索框无法输入中文**：输入法候选框被启动器盖住。窗口层级用的是 `.screenSaver`（1000），而候选窗在 `.popUpMenu`（101），候选词整个被压在下面。改为 100——仍压过 Dock（20）与菜单栏（24）保证全屏覆盖，但低于候选窗 / The IME candidate window was hidden behind the launcher: the window used `.screenSaver` (1000) while candidates live at `.popUpMenu` (101). Lowered to 100, still above the Dock (20) and menu bar (24)

- **图标点击区域比图标本身大**：图块留白（图标两侧各 16–32pt、图标上方与名称下方）也会响应点击，点相邻图块的缝隙可能误开应用。命中区改为「图标 + 名称」的并集，只外扩 2pt；实测命中面积从占图块 100% 降到 66–82% / Clickable area no longer covers the whole tile: the icon-plus-label union is used instead, so padding and the gaps between tiles no longer launch apps (hit area drops from 100% of the tile to 66–82%)
- **首次启动提示「已损坏」或「无法验证」**：ad-hoc 签名 + 隔离属性必然被 Gatekeeper 拒绝。应用在每次成功启动后自行清除该属性，自动更新替换新包后同样清除；DMG 附带安装助手、curl 脚本与 Homebrew cask 三条路径都会清掉 / First launch no longer reports "damaged": the app strips the quarantine attribute after each successful launch and after replacing its bundle during an auto-update; the DMG installer, curl script and Homebrew cask all clear it too
- **自动更新回滚会删掉用户的应用**：回滚时先删备份再尝试移回，备份已不存在，旧包无法恢复。改为先清理目标再移回备份 / Auto-update rollback no longer deletes the installed app: it clears the target before restoring the backup instead of deleting the backup first
- **自动更新替换后的新包带着隔离属性**：从挂载的 DMG 复制会继承该属性，下次启动即被拦。替换完成后立即清除 / The bundle installed by an auto-update no longer inherits the quarantine attribute from the mounted DMG
- **自动更新的应用路径被拼进 `sh -c`**：路径含引号或 `$()` 时会被当成命令执行。改为位置参数传递 / The relaunch path is passed as a positional argument instead of being interpolated into `sh -c`
- **勾选过「登录时自动启动」后手动启动不再弹出启动器**：之前用用户偏好判断启动来源。改为读取真实登录时间，登录后 120 秒内算登录项启动 / Manually launching no longer skips the launcher after "Open at login" was ever enabled: the launch origin is now derived from the actual console login time (within 120 s counts as a login item)
- **热键 ⌘A 被回退成 F4**：`kVK_ANSI_A == 0` 是合法键码，旧逻辑用 `> 0` 判断是否已配置。改为判断键是否存在 / ⌘A is no longer rewritten to F4: key code 0 is valid, so presence of the key is checked instead of its value
- **首次启动图标尺寸是「小」而不是「中」**：`small` 的 rawValue 是 0，与「键缺失时返回 0」撞车 / The default icon size is now Medium on first launch instead of Small
- **目录刷新期间再次刷新会并发扫描**：两次扫描完成顺序不定，旧结果可能覆盖新状态（刚隐藏的应用重新出现）/ Directory refreshes no longer run concurrently, so a stale scan can no longer resurrect a just-hidden app
- **应用升级/改名后界面不更新**：相等性只比 id，内容变化被判为未变化 / App upgrades and renames now refresh the grid: equality compares name and URL, not just the id
- **搜索态下目录变化会冲掉搜索结果** / A directory change during search no longer resets the filtered grid
- **窗口淡出动画期间再次呼出会被旧回调隐藏**：留下「isVisible 为真但窗口不可见」的坏状态 / Re-showing during the fade-out no longer leaves the controller thinking the window is visible while it is not
- **在其他窗口按 Option 会让启动器一打开就抖动** / Pressing Option in another window no longer puts the launcher into delete mode
- **版本号解析**：`V1.2.3`、`1.2.3-beta.1`、`1.2.x` 的处理错误会导致漏更新或误报新版 / Version parsing now handles an uppercase `V` prefix and drops prerelease/build metadata, and rejects non-numeric segments instead of silently defaulting them to 0
- **更新资产缺 `digest` 时报「未找到 DMG」**：错误信息误导，且这类版本永远无法更新 / A release asset without a `digest` now reports a specific error instead of the misleading "no DMG asset"
- **更新状态机可重入**：下载/安装期间点「检查更新」会冲掉进度；重复点「下载并安装」会并发替换同一个包 / The update state machine is no longer re-entrant: checking during download/install and duplicate install requests are both rejected
- **快捷键录制期间热键被重新注册** / The global hotkey stays unregistered while the recorder is active
- **快捷键录制器重复点击泄漏事件监听** / Clicking the recorder twice no longer leaks an event monitor that swallows keystrokes
- **非法快捷键提示不消失** / The invalid-hotkey hint now clears itself
- **⌘, ⌘. ⌘/ 等标点键显示成 `Key 43`** / Punctuation and keypad keys now display readable names
- **只按 ⇧ 的字母键可被注册**：会全局占用 ⇧A，导致所有应用无法输入大写 A / Shift-only letter combinations are rejected; registering ⇧A would block typing uppercase A system-wide

### 文档 / Docs

- 新增 `docs/gatekeeper.md`：Gatekeeper 分发问题的完整排查记录，含隔离属性传播的实测数据（DMG 内干净、复制出挂载卷即被污染）、`spctl` 判定与实际启动结果的对照、amfid 的 `-423` 报错原文、App Translocation 的影响，以及自签名证书被否掉的原因。附可复现的验证命令。
- `devplaybook/SPEC/ADR.md` 补三条决策记录：ADR-001 用安装时清除隔离属性解决无开发者账号的分发拦截；ADR-002 用登录时间而非用户偏好判断启动来源；ADR-003 命中区域收紧到图标与名称本体。

### 变更 / Changed

- 打 DMG 时固定 ad-hoc 签名并校验签名完整性，签名不完整直接失败，避免发出「装好必定报已损坏」的包 / The DMG script now pins ad-hoc signing and verifies signature integrity, failing the build rather than shipping a bundle that will always report "damaged"
- 目录监控增加幂等保护与停止入口，文件描述符不再泄漏 / Directory monitoring is idempotent and can be stopped; descriptors no longer leak


## [2.5.3] - 2026-09

### Summary / 摘要

Menu bar panel toggle is now event-precise; icon press feedback restored to the classic Launchpad look; background blur now truly scales with the transparency slider (100% = crisp desktop). / 菜单栏面板开关改为事件级精确切换；图标按压反馈还原经典 Launchpad 样式；背景模糊强度真正随透明度变化（100% = 桌面原样清晰透出）。

### 修复 / Fixed

- 菜单栏图标点击切换改用本地鼠标事件监视器精确判定落点（按钮的按下/抬起可能各触发一次 action，导致第二次点击"关了又弹"） / Menu bar toggle now uses a precise local mouse-event monitor instead of the button action (whose down/up timing could double-fire)
- 按压反馈不再整块变灰：图标本体按下缩小变暗、抬起恢复（经典 Launchpad 样式），移除闪光覆盖层 / Press feedback no longer greys out the whole tile: the icon itself shrinks and dims while pressed (classic Launchpad style)

### 变更 / Changed

- 背景模糊强度与透明度真正对应：改用 NSVisualEffectView（behindWindow），100% 透明时零模糊、桌面原样清晰透出；压暗遮罩同步减淡 / Background blur now truly maps to the transparency slider via NSVisualEffectView: 100% transparency shows the crisp desktop with no blur; the dim overlay fades proportionally

## [2.5.2] - 2026-09

### Summary / 摘要

The background slider is now transparency-based with a live style preview in Settings; the menu bar panel reliably toggles closed on a second click; clicking an icon shows a flash feedback before launching. / 背景滑条改为透明度语义并在设置页提供样式预览；菜单栏面板二次点击可靠关闭；点击图标先闪光反馈再启动。

### 新增 / Added

- 设置 → 显示：「背景暗度」更名为「**背景透明度**」（0% = 最暗，100% = 完全透明，默认 65%），并新增**样式预览**卡片，滑动实时预览压暗效果；自动迁移旧设置值 / The background slider is now "Background Transparency" with a live preview card; old values migrate automatically
- 点击图标后先**闪光反馈**再淡出启动，点击命中一目了然 / Clicking an icon flashes it before launching for clear hit feedback

### 修复 / Fixed

- 菜单栏图标**第二次点击可靠关闭面板**：以面板实际可见性为切换依据，并对按下/抬起的重复触发去抖 / A second click on the menu bar icon now reliably closes the panel: toggling is based on actual panel visibility with double-fire debounce

## [2.5.1] - 2026-09

### Summary / 摘要

Arrow keys now move the selected app icon across the grid (page-crossing included); a background dim slider is added to Settings. / 方向键改为在网格中移动选中的应用图标（可跨页）；设置页新增背景暗度滑条。

### 新增 / Added

- 设置 → 显示：新增「背景暗度」滑条（0–100%，默认 35%），实时生效并持久化 / Settings → Display: new background dim slider (0–100%, default 35%), live and persisted

### 变更 / Changed

- 方向键行为调整：左右上下键改为移动选中的图标（高亮框跟随，跨页自动翻页）；Enter 打开、Esc 退出不变；触控板/滚轮/分页圆点切页方式不变 / Arrow keys now move the selected icon (highlight follows, crossing pages auto-flips); Enter to open and Esc to close unchanged; trackpad/wheel/page-dot paging unchanged

## [2.5.0] - 2026-09

### Summary / 摘要

Displaced icons now slide with transition animation during drag; page dots are clickable to jump to a page; menu bar update status shows inline in the check-for-updates row and auto-reverts after informational results. / 拖动时被挤占的图标新增滑动过渡动画；底部分页圆点支持点击跳页；菜单栏更新状态改为行内展示且信息性结果自动复原。

### 新增 / Added

- 点击底部分页圆点直接跳转到对应分页 / Click a page dot to jump to that page
- 拖动图标时被挤占的图标以滑动过渡动画补位（被拖图标仍即时贴合指针） / Displaced icons slide into place during drag while the dragged icon stays glued to the pointer
- 菜单栏「检查更新」状态行内展示：检查中转圈、已是最新 / 失败短暂显示后自动复原；发现新版本时该行变为「下载并安装 vX」，下载进度百分比行内显示，不再占用独立行 / Menu bar update status is inline in the check row and auto-reverts after informational results; when an update is available the row becomes the install action

## [2.4.2] - 2026-09

### Summary / 摘要

Fixed the app quitting when the launcher hides, the repeated "access data from other apps" permission prompt, first-launch not showing the launcher, and rebuilt icon dragging with simpler and exact pointer tracking. / 修复启动器隐藏后 App 退出、每次启动弹「访问其他 App 数据」权限、首次启动不出全屏的问题；以更简单的实现重建图标拖拽。

### 修复 / Fixed

- 点击空白处隐藏启动器后 App 不再退出：声明「最后窗口关闭不终止」，恢复 Settings 场景 / The app no longer quits when the launcher hides: declares "don't terminate after last window closed" and restores the Settings scene
- 不再弹出「访问其他 App 的数据」权限：移除壁纸文件读取管线（系统动态壁纸资产属于受保护数据，每次启动读取都会触发 TCC 弹窗），背景改用系统毛玻璃材质（GPU 直接对桌面实时模糊，零文件访问） / Removes the repeated "access data from other apps" prompt: the wallpaper file pipeline is gone (system wallpaper assets are protected data); the background now uses the native material blur (GPU-composited, zero file access)
- 首次启动直接呼出全屏启动器（登录自启场景除外） / The launcher opens fullscreen on first manual launch (except login-item launches)

### 性能 / Performance

- 壁纸不再解码 + 高斯模糊（每次启动的 CIImage 管线删除），呼出更轻快 / No more per-launch wallpaper decode + Gaussian blur; snappier open
- 拖动跟随偏移改为图块局部状态：指针移动只重渲染被拖图块，不再整网格刷新；边缘翻页仅在进入/离开边缘区域时写入状态 / Drag follow offset is now tile-local state: pointer moves re-render only the dragged tile; page-flip state writes only on edge-zone enter/leave

### 变更 / Changed

- 图标拖拽实现大幅简化：删除悬浮层与跨坐标空间换算机制；拖动中的图标以固定抓取偏移瞬时跟随指针（换位无动画，指针与图标始终贴合） / Icon dragging greatly simplified: the floating overlay and cross-space conversion mechanism are gone; the dragged icon tracks the pointer instantly with a constant grab offset (instant reordering, pointer always aligned)

## [2.4.1] - 2026-09

### Summary / 摘要

Fixed the Settings window failing to open from the menu bar panel, and fixed the dragged icon drifting out from under the pointer during icon rearrangement. / 修复应用未激活时菜单面板中的「偏好设置」无法打开设置窗口的问题；修复拖动图标时图标与指针错位的问题。

### 修复 / Fixed

- 设置窗口改由 AppKit 直接持有（与启动器窗口同模式），`orderFrontRegardless` 兜底置前，不再依赖应用激活状态；已通过合成点击端到端验证 / Settings window is now owned by AppKit (same pattern as the launcher window) with `orderFrontRegardless` fallback; verified end-to-end via synthesized clicks
- 拖动图标不再与指针错位：拖动中的图标改为独立悬浮层即时跟随指针，抓取偏移全程保持（抓哪算哪，不再跳到指针下居中），网格换位动画与其解耦；拖动中的原位图块隐形留空 / Dragged icon no longer drifts from the pointer: it is rendered in a separate overlay that tracks the pointer instantly with a constant grab offset (no more snap-to-center), fully decoupled from the grid reordering animation; the original tile is hidden while dragging

## [2.4.0] - 2026-09

### Summary / 摘要

Icons can now be dragged to rearrange (with page-flip at screen edges, order persisted); fixed the launch overlay freezing on top of dialogs; reworked the menu bar panel interaction; About page simplified. / 图标支持拖拽排序（边缘翻页、顺序持久化）；修复启动遮罩卡住盖住弹窗的问题；重构菜单栏面板交互；简化关于页。

### 新增 / Added

- 图标拖拽排序：拖动图标换位，其余图标滑动补位；拖到屏幕左右边缘停留自动翻页，可跨页移动；顺序持久化，重启保留 / Drag to rearrange icons with slide-aside animation, page auto-flip at screen edges, cross-page moves, and persisted order
- 新增 GridGeometry 网格几何计算与应用排序逻辑，配套单元测试 / New GridGeometry hit-testing and app ordering logic with unit tests

### 修复 / Fixed

- 点击应用后不再卡住：先淡出窗口再异步启动应用，目标应用启动慢或弹出对话框时不再被全屏遮罩盖住 / Launching an app no longer freezes the overlay: the window fades out first and the app is opened asynchronously, so slow launches or dialogs are no longer covered
- 菜单栏面板重构：改用 NSStatusItem + 非激活面板，点击外部自动收起，条目点击后自动收起 / Menu bar panel reworked with NSStatusItem + non-activating panel; auto-dismisses on outside click and after item actions
- 「偏好设置」经常无响应已修复（先激活应用再打开设置窗口）/ Preferences now opens reliably (activates the app first)
- 「检查更新」在菜单面板内原地展示状态（检查/结果/下载进度/安装/失败重试），不再弹出独立窗口 / "Check for Updates" now shows its status inline in the panel instead of opening a separate window
- 菜单条目样式统一（悬停高亮一致）/ Menu item styles unified with consistent hover highlighting

### 变更 / Changed

- 关于页移除 GitHub 链接 / About page: removed the GitHub link

## [2.3.0] - 2026-08

### Summary / 摘要

Fixed the auto-update install step failing with "an item with the same name already exists" when a legacy backup folder exists in /Applications. / 修复 /Applications 存在历史备份目录时自更新安装报「同名条目已存在」的问题。

### 修复 / Fixed

- 自动更新安装：备份目录名唯一化（UUID 后缀），不再与历史遗留的固定名备份冲突；安装成功后尽力清理历史遗留备份 / Auto-update install: the backup folder name is now unique (UUID suffix), no longer colliding with legacy fixed-name backups; legacy backups are cleaned up best-effort after install

## [2.2.0] - 2026-08

### Summary / 摘要

Reworked update UX: the menu panel stays clean, "Check for Updates" opens a dedicated update window with full status flow; menu items now have hover highlighting. / 重做更新交互：菜单面板保持简洁，「检查更新…」打开独立更新窗口展示完整状态流转；菜单项新增悬停高亮。

### 新增 / Added

- 独立更新窗口：点击「检查更新…」弹出「软件更新」界面，完整展示检查中 / 已是最新 / 发现新版本（安装按钮）/ 下载进度条 / 安装中 / 失败重试 / Dedicated update window: "Check for Updates…" opens a Software Update panel showing checking, up-to-date, new version with install, download progress bar, installing, and retry
- 菜单栏面板项悬停高亮效果 / Hover highlighting for menu bar panel items

### 修复 / Fixed

- 版本状态不再内联在菜单面板中，避免覆盖「检查更新」入口 / Version status no longer inlined in the menu panel (it previously covered the check-for-updates entry)

## [2.1.0] - 2026-08

### Summary / 摘要

Update experience overhaul: inline update status in the menu bar panel, real download progress bar, and retry on failure. / 更新体验全面改进：菜单栏面板内联更新状态、下载真实进度条、失败重试。

### 新增 / Added

- 菜单栏面板内联展示更新状态：检查中 / 已是最新 / 发现新版本（一键安装）/ 下载进度条 / 安装中 / 失败原因与重试，不再点击后无反馈 / Menu bar panel now shows update status inline: checking, up-to-date, new version with one-click install, download progress bar, installing, and failure reason with retry
- 下载更新改为真实进度条：基于 URLSession 委托的实时字节进度（百分比 + 进度条），菜单面板与设置页同步显示 / Download now shows a real progress bar: live byte-level progress via URLSession delegate (percentage + bar), synced in both the menu panel and Settings

## [2.0.0] - 2026-08

### 变更

- 版本号修正：Info.plist 引用 `MARKETING_VERSION`（此前被写死为 1.0）
- 关于页：仓库链接文案更新（验证自动更新链路）

## [0.1.0] - 2026-08

首个公开版本。基于 macOS 15+ 还原经典 Launchpad 体验。

### 新增

- 全屏覆盖层窗口：即时呼出/关闭，无 Space 切换延迟
- 模糊壁纸背景（`NSWorkspace.desktopImageURL` + CIFilter 高斯模糊）+ 渐变暗层
- 应用扫描：`/Applications`、`/System/Applications`（可开关）、`~/Applications`，按 bundle ID 去重
- 多页网格 + 分页圆点 + 平滑切页动画（0.18s）
- 实时搜索：输入即过滤 + 匹配高亮
- 全局快捷键（默认 F4）：Carbon `RegisterEventHotKey`，设置页录制器 + 冲突检测
- 键盘导航：方向键 / 左右切页 / Home-End / 回车打开 / Esc 退出
- 触控板手势：滑动与滚轮切页（档位防抖）、捏合关闭
- 删除模式：Option 抖动 + 徽标 → 隐藏 / 移入废纸篓
- 隐藏应用管理（菜单栏子菜单 + 设置页），持久化于 UserDefaults
- 手动添加应用（NSOpenPanel）
- 设置页：热键录制、手势开关、自启动（SMAppService）、4 级图标大小、图标入场动画开关、系统应用开关、关于页
- 点击空白区域退出
- 多显示器支持：按鼠标所在屏幕呼出

### 性能

- 目录扫描后台化 + 刷新合并（同事件循环去重）
- 图标异步加载 + 启动预热（NSCache 有界缓存）
- 壁纸模糊一次性缓存
- 窗口级 alpha 淡入淡出（单一 GPU 合成）
- 图标入场动画（逐行弹性上弹）可开关

### 打包与发布

- `scripts/build-dmg.sh`：Release 构建 + 签名 + 定制安装页 DMG
- 应用图标（app.svg 全套尺寸）
- MIT 许可

[0.1.0]: https://github.com/flyingludens/EasyLaunchPad/releases/tag/v0.1.0
