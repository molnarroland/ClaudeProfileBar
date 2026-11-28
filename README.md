<p align="center">
  <img src="docs/icon.png" width="128" height="128" alt="Claude Profile Bar icon">
</p>

<h1 align="center">Claude Profile Bar</h1>

<p align="center">
  A macOS menu bar app that switches Claude Desktop and Claude Code between your Claude accounts,<br>
  and shows each account's usage limits at a glance.
</p>

<p align="center">
  <a href="https://molnarroland.github.io/ClaudeProfileBar/">Website</a> ·
  <a href="#install">Install</a> ·
  <a href="#how-it-works">How it works</a> ·
  <a href="#uninstall">Uninstall</a>
</p>

---

Claude Desktop has no account switcher, and Claude Code keeps one sign-in per config folder. If you have a personal and a work account (or several of each), switching means signing out and in again. Claude Profile Bar gives each account its own profile and switches between them with one click.

> **Unofficial.** This is an independent project. It is not made, endorsed or supported by Anthropic.

## Features

- **One-click switching** between any number of Claude accounts, grouped as **Personal** and **Work**.
- **Claude Desktop and Claude Code**, together or separately. The picker at the bottom of the panel (Both, Desktop, Code) sets which app a click switches, so each app can use a different account.
- **Usage limits side by side.** One bar per limit (5-hour session, weekly, weekly Opus), with your Personal account filling left from the centre and Work filling right. Each bar shows when its window resets, and a percentage turns red at 90%.
- **Menu bar readout.** The active profile's icon and current session usage. When the apps use different profiles, both are shown.
- **Plan badges** (Pro, Max, Team) in the account chooser and Options, read from each account's Claude Code sign-in.
- **Several accounts per side.** With two or more Personal or Work accounts, the arrows next to a side's name choose which account's usage that side shows. Usage is polled for every profile, so the chooser always has numbers.
- **Profiles you manage.** Add, rename, re-icon and remove profiles in the Options window (the cog). Removing a profile never deletes its data.
- **Sign in from the panel.** When a profile's Claude Code sign-in is missing or expired, a "Sign in…" button opens Terminal running `claude /login` for that profile.
- **Open at Login**, from Options.

## Requirements

- macOS 26 or later
- [Claude Desktop](https://claude.ai/download) and/or [Claude Code](https://docs.claude.com/en/docs/claude-code/overview)
- zsh (the macOS default shell) for terminal switching
- Xcode 26 to build

## Install

There is no prebuilt download yet; build it from source.

```sh
git clone https://github.com/molnarroland/ClaudeProfileBar.git
cd ClaudeProfileBar
./build.sh        # Release build → ./ClaudeProfileBar.app
```

Move `ClaudeProfileBar.app` to `/Applications` and open it.

**Code signing.** The project is set up with the author's Apple development team. To build with your own, open `ClaudeProfileBar.xcodeproj` in Xcode and pick your team under *Signing & Capabilities*, or pass it on the command line:

```sh
xcodebuild -project ClaudeProfileBar.xcodeproj -scheme ClaudeProfileBar -configuration Release \
  -derivedDataPath .build DEVELOPMENT_TEAM=YOURTEAMID build
```

## First run

On first launch the app:

1. Asks which profile the account you're signed in to right now belongs to.
2. Quits Claude Desktop if it's running.
3. **Backs up** `~/Library/Application Support/Claude`, `~/.claude` and `~/.claude.json` to `~/Claude-Backup-<timestamp>`.
4. Copies your existing Claude Code setup into that profile's folder (e.g. `~/.claude-personal`).
5. Adds a small `claude` function to `~/.zshrc` (see [How it works](#how-it-works)).
6. Relaunches Claude Desktop.

Then open a new terminal and run `claude`. If it asks you to sign in, run `/login` once.

To add your other account, click its profile in the panel. Claude Desktop restarts at its sign-in screen; sign in there. For Claude Code, use the panel's "Sign in…" button, or run `claude` and `/login`. From then on, each profile remembers its own sign-in.

## Usage

| | |
|---|---|
| **Switch** | Click a profile's name in the panel. |
| **Switch one app only** | Pick Desktop or Code at the bottom of the panel, then click a profile. A profile's tick becomes the icon of the app using it. |
| **Show another account's usage** | Click the arrows next to a side's name. This only changes what's shown; it doesn't switch. |
| **Refresh usage** | Click ↻. Usage also refreshes every 5 minutes. |
| **Manage profiles** | Click the cog to open Options. |

Switching Claude Desktop quits and relaunches it, so the app asks first if Claude is open. Terminals that are already open follow a Claude Code switch on their next `claude` command.

## How it works

Each profile is a pair of folders: a Claude Desktop data folder and a Claude Code config folder. Folder names are fixed when the profile is created, so renaming a profile never loses its sign-ins.

**Claude Desktop** stores everything in `~/Library/Application Support/Claude`. The app keeps the active profile's data there and parks the others next to it under their own names (`Claude-Work`, `Claude-SideProject`, …). Switching quits Claude politely (it never force-quits), moves the current folder aside, moves the target's folder into place and relaunches Claude. If the move fails, it's rolled back, and an existing parked folder is never overwritten. A switch changes Desktop before Code, so if Desktop can't be switched, nothing changes, and Claude is reopened.

Each data folder holds a small `.claude-profile-bar-id` file naming its profile. At launch and before each switch the app uses it to repair a swap that was interrupted. If it can't tell which of two folders to keep, it says so and leaves both alone.

**Claude Code** reads its settings, history and sign-in from `CLAUDE_CONFIG_DIR`. The app writes the active profile's folder to `~/.config/claude-profile/active` and installs this function in `~/.zshrc`:

```sh
# >>> claude-profile-bar >>>
claude() {
  local dir
  dir="$(cat ~/.config/claude-profile/active 2>/dev/null)"
  CLAUDE_CONFIG_DIR="${dir:-$HOME/.claude}" command claude "$@"
}
# <<< claude-profile-bar <<<
```

It also sets `CLAUDE_CONFIG_DIR` with `launchctl setenv`, so editors launched afterwards (VS Code, JetBrains) pick up the active profile too.

When the app reopens Claude Desktop, it gives it the Desktop profile's folder instead, so Desktop's Code tab stays on the same profile as its account.

**Usage** comes from the same endpoint Claude Code's `/usage` screen uses. For each profile, the app reads that profile's Claude Code token from the macOS keychain (through `/usr/bin/security`, which avoids repeated password prompts) and asks `api.anthropic.com` for the current limits.

## Privacy

- Your sign-in tokens are only **read**, never refreshed or written. Refreshing them would sign Claude Code out.
- The only network requests go to `api.anthropic.com`, to fetch usage. There is no analytics or telemetry.
- Profile settings are stored in the app's UserDefaults. Nothing leaves your Mac.

## Limitations

- The usage endpoint isn't a published API and may change without notice. If it does, the bars show "Usage unavailable" until the app is updated. Switching is unaffected.
- Usage needs a Claude Code sign-in for that profile. A profile that only uses Claude Desktop won't show usage.
- Terminal switching relies on the `claude` function in `~/.zshrc`. Other shells need an equivalent function.
- If Desktop and Code use different profiles and you open Claude Desktop yourself (after quitting it, or after a switch made while it was closed), its Code tab uses the Code profile's folder. It's right whenever the app reopens Desktop for you.
- Claude Desktop is found by its bundle identifier, `com.anthropic.claudefordesktop`.

## Uninstall

1. Quit the app and delete it from `/Applications`.
2. Remove the block between `# >>> claude-profile-bar >>>` and `# <<< claude-profile-bar <<<` from `~/.zshrc`.
3. Remove the pointer file and environment variable:
   ```sh
   rm -rf ~/.config/claude-profile
   launchctl unsetenv CLAUDE_CONFIG_DIR
   ```
4. Your accounts' data stays where it is: the active Claude Desktop data in `~/Library/Application Support/Claude`, parked profiles next to it (`Claude-<Name>`), and Claude Code profiles in `~/.claude-<name>`. Keep the ones you need and delete the rest. The first-run backup is in `~/Claude-Backup-<timestamp>`.

## Development

Open `ClaudeProfileBar.xcodeproj` in Xcode. Every view file ends with `#Preview` blocks; show the canvas (⌥⌘↩) to see a view without running the app. Views take plain values instead of the live models, so previews never touch the keychain, the network or Claude Desktop. `PanelView.swift` has a preview for each state.

Run the tests with ⌘U, or from the command line:

```sh
xcodebuild -project ClaudeProfileBar.xcodeproj -scheme ClaudeProfileBar \
  -destination "platform=macOS" -derivedDataPath .build test
```

The test target compiles the app's sources itself instead of running inside the app, and works only on temporary folders and its own UserDefaults, so running it never switches or changes your profiles.

To regenerate the app icon: `swift make-icon.swift`.

```
ClaudeProfileBar/
  App/
    ClaudeProfileBarApp.swift   entry point; menu bar panel + Options window, wired to the live models
  Models/
    ClaudeApp.swift             Claude Desktop / Claude Code, switch scope, per-app active profile
    Profile.swift               a profile (name, type, icon, folder names) and the Personal/Work types
    Usage.swift                 usage readings decoded from the API, plus the plan badge
  Services/
    ProfileStore.swift          saved profile list, active profile, which account each side shows
    ProfileSwitcher.swift       switching, first-run setup, backup
    ClaudeDesktop.swift         quit / relaunch Claude Desktop, swap its data folder
    ClaudeCode.swift            CLAUDE_CONFIG_DIR pointer, ~/.zshrc hook, sign-in
    CredentialStore.swift       reads a profile's Claude Code token (read-only)
    UsageMonitor.swift          polls the usage endpoint every 5 minutes
    Alerts.swift                modal dialogs
  Views/
    PanelView.swift             the drop-down panel
    ProfileButton.swift         pill button that makes a profile active
    AccountChooser.swift        popover picking which account a side shows
    DivergingUsageBar.swift     one bar per limit: Personal ← centre → Work
    ProfileNotesRow.swift       per-side notes and "Sign in…" buttons
    MenuBarLabel.swift          icon + session % in the menu bar
    OptionsView.swift           the Options window: profiles by type, Open at Login
    ProfileEditor.swift         add / edit sheet: name, type, icon
    PlanBadge.swift             plan badge and active tick
  Previews/
    PreviewData.swift           sample profiles and readings used by the previews
ClaudeProfileBarTests/          folder swap and recovery, profile list and naming, usage decoding
docs/                           GitHub Pages site
```

## Website

The project site lives in [`docs/`](docs/) and is plain HTML with no build step. To publish it, go to the repository's *Settings → Pages*, set *Source* to "Deploy from a branch", and pick `main` / `/docs`.

## License

[MIT](LICENSE)

---

Claude is a trademark of Anthropic, PBC. This project is not affiliated with Anthropic.
