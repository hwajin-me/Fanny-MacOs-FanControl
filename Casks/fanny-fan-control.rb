cask "fanny-fan-control" do
  version "2.2.3"
  # Version and checksum are updated by the release workflow.
  sha256 "681df7314c5d2eec7aab65bc49fc9aac5ed3a27de688fbb0712a4c5a23bb4b20"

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
