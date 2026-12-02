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

把 DerivedData 放到缓存目录，产物路径就不在「文稿」里了。

`scripts/build-pkg.sh` 已经这么做：

```bash
DERIVED="$HOME/Library/Caches/EasyLaunchPad/DerivedData"
```

手动跑 `xcodebuild` 时也指定同一个位置：

```bash
xcodebuild -project EasyLaunchPad.xcodeproj -scheme EasyLaunchPad \
  -derivedDataPath "$HOME/Library/Caches/EasyLaunchPad/DerivedData" build
```

测试同理：

```bash
xcodebuild -project EasyLaunchPad.xcodeproj -scheme EasyLaunchPad \
  -derivedDataPath "$HOME/Library/Caches/EasyLaunchPad/DerivedData" test
```

## 已经弹过怎么办

授权一次即可。若想清掉这条记录重来：

```bash
tccutil reset SystemPolicyDocumentsFolder com.easylaunchpad.app
```

## 不要做的两件事

**不要为了消除弹窗给应用加文件访问权限。** 应用不需要读「文稿」，加权限只会扩大攻击面，且解决不了每次重建都重新询问的问题。

**不要改用自签名证书去稳定 cdhash。** 自签名在别人机器上不受信任，Gatekeeper 一样拒绝，还会引入证书过期后应用打不开的新故障。详见 [`gatekeeper.md`](gatekeeper.md)。
