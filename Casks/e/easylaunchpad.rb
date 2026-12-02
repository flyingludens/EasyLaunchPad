cask "easylaunchpad" do
  version "2.6.0"
  sha256 "bac27292a38aa6a4039161d2d7a6ccbd1cd485fce9d0cf2c18f66bfcb74a4a6a"

  url "https://github.com/flyingludens/EasyLaunchPad/releases/download/v#{version}/EasyLaunchPad-#{version}.dmg"
  name "EasyLaunchPad"
  desc "Full-screen app launcher recreating the classic Launchpad experience"
  homepage "https://github.com/flyingludens/EasyLaunchPad"

  app "EasyLaunchPad.app"

  quarantine false
end
