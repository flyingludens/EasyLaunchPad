cask "easylaunchpad" do
  version "2.7.8"
  sha256 "8eb0a03279ab80586f0f9d009dfbc7da84ac6bbeb9859168b2a38b39eb522fea"

  url "https://github.com/flyingludens/EasyLaunchPad/releases/download/v#{version}/EasyLaunchPad-#{version}.pkg"
  name "EasyLaunchPad"
  desc "Full-screen app launcher recreating the classic Launchpad experience"
  homepage "https://github.com/flyingludens/EasyLaunchPad"

  pkg "EasyLaunchPad-#{version}.pkg"

  # PKG 的 postinstall 会清除隔离属性，cask 层面再声明一次，
  # 避免 Homebrew 在解包阶段重新打上。
  quarantine false
end
