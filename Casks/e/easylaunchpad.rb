cask "easylaunchpad" do
  version "2.6.0"
  sha256 "d8b49b8b69329318a47b768f41b5c243b4f2739db96ebca84bfb71b21eb1eab5"

  url "https://github.com/flyingludens/EasyLaunchPad/releases/download/v#{version}/EasyLaunchPad-#{version}.dmg"
  name "EasyLaunchPad"
  desc "Full-screen app launcher recreating the classic Launchpad experience"
  homepage "https://github.com/flyingludens/EasyLaunchPad"

  app "EasyLaunchPad.app"

  quarantine false
end
