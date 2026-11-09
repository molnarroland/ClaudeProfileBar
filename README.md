# Claude Profile Bar

A macOS menu bar app that switches Claude Desktop and Claude Code between a Personal and a Work account, and shows both accounts' usage limits side by side.

## Build

```sh
./build.sh        # Release build → ./ClaudeProfileBar.app
```

Or open `ClaudeProfileBar.xcodeproj` in Xcode.

## Project layout

```
ClaudeProfileBar/
  App/
    ClaudeProfileBarApp.swift   entry point; wires the live models into the views
  Models/
    Profile.swift               the two profiles: names, icons, colours, folder paths
    Usage.swift                 usage readings decoded from the API
  Services/
    ProfileSwitcher.swift       active profile, switching, first-run setup, backup
    ClaudeDesktop.swift         quit / relaunch Claude Desktop, swap its data folder
    ClaudeCode.swift            CLAUDE_CONFIG_DIR pointer, ~/.zshrc hook, sign-in
    CredentialStore.swift       reads a profile's Claude Code token (read-only)
    UsageMonitor.swift          polls the usage endpoint every 5 minutes
    Alerts.swift                modal dialogs
  Views/
    PanelView.swift             the drop-down panel
    ProfileButton.swift         Personal / Work pill buttons
    DivergingUsageBar.swift     one bar per limit: Personal ← centre → Work
    ProfileNotesRow.swift       per-side notes and "Sign in…" buttons
    MenuBarLabel.swift          icon + session % in the menu bar
  Previews/
    PreviewData.swift           sample readings used by the previews
```

## Previews

Every view file ends with `#Preview` blocks. Open one in Xcode and show the canvas (⌥⌘↩) to see it without running the app. The views take plain values instead of the live models, so previews never touch the keychain, the network, or Claude Desktop.

`PanelView.swift` has a preview per state: both signed in, Work active with an Opus limit, switching, Work needing sign-in, loading, and a failed switch.
