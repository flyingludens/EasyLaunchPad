# AGENTS.md

## 项目

EasyLaunchPad：macOS 15+ 还原经典 Launchpad 的全屏应用启动器（Swift + SwiftUI，XcodeGen 生成项目）。

## GitHub

- 账户与提交身份等登录信息统一保存在 `~/.config/opencode/credentials.md`（权限 600，禁止提交仓库），需要时读取
- 仓库：https://github.com/flyingludens/EasyLaunchPad（origin，公开，MIT 协议）
- 推送：直接 `git push`（仓库级 gh 凭据助手已配置，无需交互）

## 常用命令

```bash
# 构建
xcodegen generate
xcodebuild -project EasyLaunchPad.xcodeproj -scheme EasyLaunchPad build
# 测试
xcodebuild -project EasyLaunchPad.xcodeproj -scheme EasyLaunchPad test
# 打包 PKG（唯一发布格式，含 preinstall/postinstall）
./scripts/build-pkg.sh
```

## 发布流程（发新版时）

1. `project.yml` 更新 `MARKETING_VERSION`
2. `./scripts/build-pkg.sh` 打包，记录 SHA-256
3. `./scripts/release-manifest.sh` 生成 `build/latest.json`——应用内更新的取数入口，**必须随 Release 上传**
4. `gh release create vX.Y.Z` 上传 PKG 与 `latest.json`，notes 附校验和（2.7.x 过渡期另附 DMG，给 2.6.x 的旧更新器）
5. 更新 `Casks/e/easylaunchpad.rb` 的 `version` 与 `sha256`（Homebrew tap 指向本仓库）
6. 更新 `CHANGELOG.md`
7. `git push`（含 tag）
8. 更新下载站：改 `site/index.html` 的版本号与下载链接，然后 `./scripts/deploy-site.sh`
   （直传部署，项目未连 Git；`site/downloads/` 只保留当前版本，旧包由脚本删除）

## 分发方式

- Homebrew：`brew tap flyingludens/EasyLaunchPad <本仓库URL> && brew install --cask easylaunchpad`
- curl：`curl -fsSL <本仓库>/raw/main/scripts/install.sh | bash`
- PKG：GitHub Release 资产（唯一分发格式，支持覆盖安装）

<!-- Dev Playbook: 工作流挂接（幂等，勿删） -->
## Dev Playbook 工作流

开发工作流见 `AGENTS.devplaybook.md`（开工前必须 Read）。
- 小修改: 改 → 检 → 提交；完整任务: 先规划（SPEC）后执行
- 提交前对照 `~/.dsh/AGENTS.md` + 提交格式规范（hook 强制）
- 禁止占位符实现（TODO/stub/mock 数据）；密钥值禁止写入代码/项目文件
