cask "easylaunchpad" do
  version "2.7.9"
  sha256 "47c066b5739edf866b99d7c38b590f2d7a8cecfbf5956a04b3cbe0743012d392"

  url "https://github.com/flyingludens/EasyLaunchPad/releases/download/v#{version}/EasyLaunchPad-#{version}.pkg"
  name "EasyLaunchPad"
  desc "Full-screen app launcher recreating the classic Launchpad experience"
  homepage "https://github.com/flyingludens/EasyLaunchPad"

  pkg "EasyLaunchPad-#{version}.pkg"

  # PKG 的 postinstall 会清除隔离属性，cask 层面再声明一次，
  # 避免 Homebrew 在解包阶段重新打上。
  quarantine false
end
