# Gatekeeper 分发问题排查记录

> 记录时间：2026-12-02
> 触发问题：用户在自己电脑上打开 EasyLaunchPad 时提示「已损坏」，需要在系统设置里允许才能打开。
> 约束条件：无 Apple 开发者账号；不使用本机钥匙链自签证书（应用对外发布）。

---

## 一、结论

提示「已损坏」或「Apple 无法验证…是否包含恶意软件」，与代码无关，**只取决于包上有没有 `com.apple.quarantine` 扩展属性**。

- 应用用 ad-hoc 签名（`CODE_SIGN_IDENTITY: "-"`），没有 Developer ID 证书
- macOS 的 Gatekeeper 对「带隔离属性 + 非 Developer ID 签名」的应用一律拒绝
- 浏览器下载的 PKG 会带这个属性，装出来的 `.app` 会继承它
- 所以任何「双击下载来的安装包」的路径在无开发者账号时都**需要显式清除**，点「打开」也无效

解法：让安装路径负责清除该属性。已落地三处——应用启动自愈、自动更新自愈、分发链路（PKG 的 postinstall / curl 脚本 / Homebrew cask）。

---

## 二、实测证据

以下均为 macOS 26 本机实测，非推测。

### 2.1 隔离属性的来源与传播

| 环节 | `xattr` 结果 |
|---|---|
| 浏览器下载的 PKG | `com.apple.quarantine: 0081;00000000;Safari;` |
| 用 `installer` 装出来的 `.app` | 继承隔离属性，需 postinstall 清除 |
| `curl` 直接下载的文件 | 只有 `com.apple.provenance`（不带隔离） |

关键点：隔离属性来自下载动作本身，会随安装过程传递到落地文件上。`curl` 不经过 LaunchServices，因此不带隔离属性——这是 curl 安装脚本能绕开问题的原因。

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

从可移动卷（历史版本的 DMG）直接双击运行，包会被搬到随机只读路径：

```
/private/var/folders/.../T/AppTranslocation/<UUID>/d/EasyLaunchPad.app
```

这会让「清除隔离属性」失效——清的是原路径，实际运行的是副本。当前 PKG-only 分发不受影响：PKG 装到 `/Applications`，不存在从只读卷运行的情况。这条保留作为历史记录。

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

这条最关键：自动更新从下载的安装包复制新 bundle，会继承隔离属性。不清的话，用户更新完下次启动就被拦——表现和「应用损坏」一模一样，但用户刚更新过，极难联想到原因。

### 3.3 分发链路

| 方式 | 清隔离的实现 |
|---|---|
| PKG（唯一发布格式） | `scripts/pkg/postinstall` 安装后 `xattr -dr`，并校验签名 |
| curl 脚本（`scripts/install.sh`） | 下载 PKG 后交给 `installer`，由 postinstall 清除 |
| Homebrew cask | 装 `pkg` 资产，同时声明 `quarantine false` |
| PKG（`scripts/pkg/postinstall`） | 安装后脚本清除 |

### 3.4 打包环节的防线

`scripts/build-pkg.sh` 在打包后校验签名完整性，不完整直接失败。避免把「装好必定报已损坏」的包发出去。

---

## 四、验证方法（可复现）

```bash
# 1. 模拟浏览器下载：给 PKG 打上隔离属性
xattr -w com.apple.quarantine "0081;00000000;Safari;" EasyLaunchPad-2.6.1.pkg

# 2. 安装（会执行 preinstall 与 postinstall）
sudo installer -pkg EasyLaunchPad-2.6.1.pkg -target /

# 3. 确认装好的包已无隔离属性
xattr -l /Applications/EasyLaunchPad.app           # 应只有 com.apple.provenance

# 4. 确认签名完整、能启动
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

- **主线程哈希**：`UpdateInstaller` 的 SHA-256 校验仍在主线程一次性读整个安装包，大文件时会卡界面。待改为流式哈希 + 后台执行。
- **PKG 无法签名**：`pkgbuild` 不接受 ad-hoc，PKG 双击安装会被系统先拦一道。装完后 postinstall 会清隔离属性并校验签名，因此装好即可用。
- **用户已装旧版**：直接双击新版 PKG 覆盖安装即可，preinstall 会清掉旧包；
  若旧版本因隔离属性打不开，先执行一次
  `xattr -dr com.apple.quarantine /Applications/EasyLaunchPad.app`。
- **未来若购买开发者账号**：改用 Developer ID + 公证（notarization）后，隔离属性不再构成障碍，上述自愈逻辑可以保留（无害）但不再是必需。
