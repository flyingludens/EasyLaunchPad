# Gatekeeper 分发问题排查记录

> 记录时间：2026-12-02
> 触发问题：用户在自己电脑上打开 EasyLaunchPad 时提示「已损坏」，需要在系统设置里允许才能打开。
> 约束条件：无 Apple 开发者账号；不使用本机钥匙链自签证书（应用对外发布）。

---

## 一、结论

提示「已损坏」或「Apple 无法验证…是否包含恶意软件」，与代码无关，**只取决于包上有没有 `com.apple.quarantine` 扩展属性**。

- 应用用 ad-hoc 签名（`CODE_SIGN_IDENTITY: "-"`），没有 Developer ID 证书
- macOS 的 Gatekeeper 对「带隔离属性 + 非 Developer ID 签名」的应用一律拒绝
- 浏览器下载的 DMG、以及从 DMG 里拖出来的 `.app` 都会带这个属性
- 所以「双击 DMG → 拖进应用程序」这条路在无开发者账号时**必然被拦**，点「打开」也无效

解法：让安装路径负责清除该属性。已落地三处——应用启动自愈、自动更新自愈、三条分发链路（DMG 安装助手 / curl 脚本 / Homebrew cask）。

---

## 二、实测证据

以下均为 macOS 26 本机实测，非推测。

### 2.1 隔离属性的来源与传播

| 环节 | `xattr` 结果 |
|---|---|
| 浏览器下载的 DMG | `com.apple.quarantine: 0081;00000000;Safari;` |
| 挂载后的 DMG 内 `.app`（只读卷） | 只有 `com.apple.provenance`（干净） |
| 用 `ditto` 从挂载点复制出来 | `com.apple.provenance` + `com.apple.quarantine` |
| 用 `cp -R` 从挂载点复制出来 | `com.apple.provenance` + `com.apple.quarantine` |
| `curl` 直接下载的文件 | 只有 `com.apple.provenance`（不带隔离） |

关键点：**隔离属性在复制出挂载卷的那一刻才挂到 `.app` 上**。挂载点内的包本身是干净的，所以「从 DMG 拖出来」这个动作就是污染源。`curl` 不经过 LaunchServices，因此不带隔离属性——这是 curl 安装脚本能绕开问题的原因。

### 2.2 隔离属性与启动结果

| 场景 | `spctl -a -t exec` | 实际启动 | 系统提示 |
|---|---|---|---|
| ad-hoc + 有隔离 | `rejected` | **被拦** | 「未打开"X.app", Apple无法验证"X.app"是否包含可能危害Mac安全或泄漏隐私的恶意软件。」 |
| ad-hoc + 无隔离 | `rejected` | **正常启动**（pid 388） | 无 |
| `Apple Development` 签名 + 有隔离 | `rejected` | **被拦** | 同上 |

结论：**`spctl` 的判定不是门槛**。同一个 ad-hoc 包，`spctl` 永远返回 `rejected`，但清掉隔离属性后能正常启动。决定成败的只有隔离属性在不在。

### 2.3 amfid 日志（被拦时的真实原因）

```
amfid: .../EasyLaunchPad not valid:
  Error Domain=AppleMobileFileIntegrityError Code=-423
  "The file is adhoc signed or signed by an unknown certificate chain"
```

### 2.4 App Translocation

从挂载的 DMG 直接双击运行，包会被搬到随机只读路径：

```
/private/var/folders/.../T/AppTranslocation/<UUID>/d/EasyLaunchPad.app
```

这会让「清除隔离属性」失效——清的是原路径，实际运行的是副本。所以必须先把 `.app` 复制到 `/Applications` 再启动，不能从 DMG 里直接运行。

### 2.5 被否掉的方案

**自签名证书**：实测 `Apple Development` 签名的包在 Gatekeeper 下同样被拦（`spctl` 返回 `rejected`，弹窗文案与 ad-hoc 完全一致）。自签名证书在别人机器上不受信任，解决不了问题，还会引入「证书过期后应用打不开」的新故障。已排除。

**PKG 加 ad-hoc 签名**：`pkgbuild --sign -` 直接报错：

```
pkgbuild: error: Could not find appropriate signing identity for "-"
```

未签名的 PKG 被 `spctl -a -t install` 判为 `rejected`，原因 `source=no usable signature`。所以 PKG 只适合本机或内网部署，不适合发给普通用户。

---

## 三、落地的处理

### 3.1 应用启动自愈

`Sources/Services/QuarantineService.swift` — 每次成功启动后清除自身包的隔离属性。

```swift
QuarantineService.strip(from: Bundle.main.bundleURL)
```

在 `AppDelegate.applicationDidFinishLaunching` 里调用。能启动说明 Gatekeeper 已放行一次，此时清掉属性，后续启动不再被拦。

### 3.2 自动更新自愈

`Sources/Services/UpdateInstaller.swift` — 替换 bundle 后立即清除。

这条最关键：自动更新从挂载的 DMG 复制新包，会继承隔离属性。不清的话，用户更新完下次启动就被拦——表现和「应用损坏」一模一样，但用户刚更新过，极难联想到原因。

### 3.3 三条分发链路

| 方式 | 清隔离的实现 |
|---|---|
| DMG 安装助手（`安装助手.command`） | 安装到 `/Applications` 后 `xattr -dr` |
| curl 脚本（`scripts/install.sh`） | 下载走 `curl`（本身不带隔离），装完再 `xattr -dr` 兜底 |
| Homebrew cask | `quarantine false` 声明 |
| PKG（`scripts/pkg/postinstall`） | 安装后脚本清除 |

### 3.4 打包环节的防线

`scripts/build-dmg.sh` 在打包后校验签名完整性，不完整直接失败。避免把「装好必定报已损坏」的包发出去。

---

## 四、验证方法（可复现）

```bash
# 1. 模拟浏览器下载：给 DMG 打上隔离属性
xattr -w com.apple.quarantine "0081;00000000;Safari;" EasyLaunchPad-2.6.0.dmg

# 2. 挂载并确认卷内 app 是干净的
hdiutil attach -nobrowse EasyLaunchPad-2.6.0.dmg
xattr /Volumes/EasyLaunchPad/EasyLaunchPad.app    # 应只有 com.apple.provenance

# 3. 跑安装助手
bash "/Volumes/EasyLaunchPad/安装助手.command"

# 4. 确认装好的包已无隔离属性
xattr -l /Applications/EasyLaunchPad.app           # 应只有 com.apple.provenance

# 5. 确认签名完整、能启动
codesign --verify --strict /Applications/EasyLaunchPad.app
open /Applications/EasyLaunchPad.app
```

排查被拦原因时看这两处：

```bash
spctl -a -t exec -vv /Applications/EasyLaunchPad.app
log show --last 2m --predicate 'process == "amfid"' | grep EasyLaunchPad
```

---

## 五、遗留与注意事项

- **主线程哈希**：`UpdateInstaller` 的 SHA-256 校验仍在主线程一次性读整个 DMG，大文件时会卡界面。待改为流式哈希 + 后台执行。
- **PKG 无法签名**：`pkgbuild` 不接受 ad-hoc，PKG 双击安装会被系统先拦一道。对外分发以 DMG + 安装助手为主。
- **用户已装旧版**：让他们执行一次
  `xattr -dr com.apple.quarantine /Applications/EasyLaunchPad.app`
  即可，无需重装。
- **未来若购买开发者账号**：改用 Developer ID + 公证（notarization）后，隔离属性不再构成障碍，上述自愈逻辑可以保留（无害）但不再是必需。
