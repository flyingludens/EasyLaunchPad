# 开发与构建环境说明

## 为什么构建产物不放在仓库内

仓库通常位于 `~/Documents/` 下。macOS 把「文稿」视为受保护目录，应用从那里运行时系统会弹出授权框：

> "EasyLaunchPad.app" 想访问"文稿"文件夹中的文件。

这个弹窗与应用的功能无关。应用只读取 `/Applications`、`/System/Applications`、`~/Applications` 和用户通过 `NSOpenPanel` 手动选择的应用，没有任何访问「文稿」的需求。触发它的是**应用自身所在的路径**。

更麻烦的是它每次都会重新弹。ad-hoc 签名的 designated requirement 只有 cdhash：

```console
$ codesign -d -r- /Applications/EasyLaunchPad.app
designated => cdhash H"8c19cbb76f2ae09aa749d54a872c93097920bc24" or cdhash H"0278838014aabb58f116104754e00367ecfedd3c"
```

没有 Team ID，也没有证书链。每次重新构建 cdhash 都会变，TCC 里那条授权记录就对不上新构建，于是重新询问。正式安装到 `/Applications` 的版本不受影响——那个路径不在受保护目录里，从不会触发这个请求。

## 怎么避开

不要给 `xcodebuild` 传 `-derivedDataPath` 指向仓库内，用 Xcode 自己的默认位置就行。默认位置不在「文稿」里，不会触发。

`scripts/build-pkg.sh` 就是这么做的，并且用 `xcodebuild -showBuildSettings` 解析出 `BUILT_PRODUCTS_DIR` 再定位产物，不写死任何路径：

```bash
PRODUCTS_DIR=$(xcodebuild -project EasyLaunchPad.xcodeproj -scheme EasyLaunchPad \
  -configuration Release -showBuildSettings 2>/dev/null \
  | awk -F' = ' '/ BUILT_PRODUCTS_DIR = /{print $2; exit}')
```

默认位置因机器配置而异。用 `defaults read com.apple.dt.Xcode IDECustomDerivedDataLocation` 可以查本机是否改过：

```console
$ defaults read com.apple.dt.Xcode IDECustomDerivedDataLocation
/tmp/XcodeDerivedData
```

没设过时是 `~/Library/Developer/Xcode/DerivedData`。两者都不在「文稿」内。

唯一的禁忌是让产物落到仓库目录下，例如 `-derivedDataPath build/`。

## 已经弹过怎么办

授权一次即可。若想清掉这条记录重来：

```bash
tccutil reset SystemPolicyDocumentsFolder com.easylaunchpad.app
```

## 不要做的两件事

**不要为了消除弹窗给应用加文件访问权限。** 应用不需要读「文稿」，加权限只会扩大攻击面，且解决不了每次重建都重新询问的问题。

**不要改用自签名证书去稳定 cdhash。** 自签名在别人机器上不受信任，Gatekeeper 一样拒绝，还会引入证书过期后应用打不开的新故障。详见 [`gatekeeper.md`](gatekeeper.md)。
