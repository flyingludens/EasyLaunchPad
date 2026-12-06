cask "easylaunchpad" do
  version "2.7.6"
  sha256 "ca19614489dbf8c9ff625ca3294a69b03f1bf84733e40e28a4b2a20f04ce9f8b"

  url "https://github.com/flyingludens/EasyLaunchPad/releases/download/v#{version}/EasyLaunchPad-#{version}.pkg"
  name "EasyLaunchPad"
  desc "Full-screen app launcher recreating the classic Launchpad experience"
  homepage "https://github.com/flyingludens/EasyLaunchPad"

  pkg "EasyLaunchPad-#{version}.pkg"

  # PKG 的 postinstall 会清除隔离属性，cask 层面再声明一次，
  # 避免 Homebrew 在解包阶段重新打上。
  quarantine false
end
