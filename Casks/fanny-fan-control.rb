cask "fanny-fan-control" do
  version "2.3.8"
  # Version and checksum are updated by the release workflow.
  sha256 "9b2d9e0bf36b5e6ad2d821c416407e433536007c20994fc1b0d309f31b9c3f43"

  url "https://github.com/hwajin-me/Fanny-MacOs-FanControl/releases/download/v#{version}/Fan.Control.dmg"
  name "Fan Control"
  desc "Fan monitoring and control with curves and profiles"
  homepage "https://github.com/hwajin-me/Fanny-MacOs-FanControl"

  livecheck do
    url :url
    strategy :github_latest
  end

  auto_updates true
  depends_on macos: :ventura

  app "Fan Control.app"

  uninstall quit: "com.pair.FanControl"

  zap delete: "/Library/PrivilegedHelperTools/com.pair.FanControl.smc-helper.*",
      trash:  [
        "~/Library/Preferences/com.pair.FanControl.plist",
        "~/Library/Saved Application State/com.pair.FanControl.savedState",
      ]
end
