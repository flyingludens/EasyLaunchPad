cask "easylaunchpad" do
  version "2.7.3"
  sha256 "69f96e42710419160025085080fba3ad2dc4425c8db319e938f300bbc54acc93"

  url "https://github.com/flyingludens/EasyLaunchPad/releases/download/v#{version}/EasyLaunchPad-#{version}.pkg"
  name "EasyLaunchPad"
  desc "Full-screen app launcher recreating the classic Launchpad experience"
  homepage "https://github.com/flyingludens/EasyLaunchPad"

  pkg "EasyLaunchPad-#{version}.pkg"

  # PKG 的 postinstall 会清除隔离属性，cask 层面再声明一次，
  # 避免 Homebrew 在解包阶段重新打上。
  quarantine false
end
