cask "easylaunchpad" do
  version "2.6.1"
  sha256 "292c829c48ed41ec073f3b680914aef676825b59fe569bf6072f953555dc8bd0"

  url "https://github.com/flyingludens/EasyLaunchPad/releases/download/v#{version}/EasyLaunchPad-#{version}.pkg"
  name "EasyLaunchPad"
  desc "Full-screen app launcher recreating the classic Launchpad experience"
  homepage "https://github.com/flyingludens/EasyLaunchPad"

  pkg "EasyLaunchPad-#{version}.pkg"

  # PKG 的 postinstall 会清除隔离属性，cask 层面再声明一次，
  # 避免 Homebrew 在解包阶段重新打上。
  quarantine false
end
