cask "pomonotch" do
  version "1.0.0"
  sha256 "ac4be958e34e3df4d8c5ba15c114924d8b6ff601b165752619dbca324650b71d"

  url "https://github.com/mehmetfatihinal/PomoNotch/releases/download/v#{version}/PomoNotch-v#{version}.dmg"
  name "PomoNotch"
  desc "Native macOS 26 (Tahoe) Liquid Glass Pomodoro timer with live AgentNotch integration"
  homepage "https://github.com/mehmetfatihinal/PomoNotch"

  depends_on macos: ">= :tahoe"

  app "PomoNotch.app"

  zap trash: [
    "~/Library/Application Support/PomoNotch",
    "~/Library/Preferences/com.fatihsmac.PomoNotch.plist",
    "~/.cache/agentnotch/pomodoro-state.json",
    "~/.cache/agentnotch/pomodoro-command.json",
  ]
end
