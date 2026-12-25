![xcode-newest-claude — The newest Claude, in Xcode's own chat](xcode-newest-claude-banner.png)

# xcode-newest-claude

Two things for Claude in Xcode's own chat:

- **The newest Claude**, without waiting for Xcode to update its agent
- **`/testflight`**, one command to commit your work and upload your app to TestFlight

Xcode comes with its own copy of Claude Code, which can be weeks behind. New models need a new version, so they don't show up in Xcode until that copy is updated. This script tells Xcode to run the Claude Code already installed on your Mac, and keeps it up to date.

You keep Xcode's chat, your login, your project memory and your settings. There's no API key to add and no extra app to run.

> **Early test version.** It has been tried on one Mac, with Xcode 27.3. It relies on an Xcode preference that Apple doesn't document, so an Xcode update could stop it working. This is an unofficial project, not made or endorsed by Apple or Anthropic.

## What you need

- A Mac with Xcode 27 and its Claude agent already set up and signed in
- [Claude Code](https://code.claude.com/docs/en/setup), installed with Anthropic's own installer, so that it's at `~/.local/bin/claude`
- For `/testflight`: an Apple Developer Program account signed in to Xcode, and your app already created in App Store Connect

## Install

```bash
git clone https://github.com/amitrathiesh/xcode-newest-claude.git
cd xcode-newest-claude
./xcode-newest-claude.sh install
```

Then:

1. Quit Xcode completely (Cmd+Q) and reopen it.
2. **Start a new chat.** The latest model doesn't show up until you do. Restarting Xcode isn't enough, and older chats may stay on the old version.

To see which Claude Xcode will run:

```bash
./xcode-newest-claude.sh status
```

## Upload to TestFlight

Type one of these in a Claude chat in Xcode, or in `claude` in Terminal:

| Command | What it does |
|---|---|
| `/testflight` | Commits your work and uploads the current branch |
| `/testflight merge` | Also merges into your main branch and pushes it |
| `/testflight test` | Builds and signs the app, but commits and uploads nothing |

Try `/testflight test` first. The upload step is new and has had little testing.

It runs on Claude Sonnet without re-reading your whole chat, so it uses fewer tokens, and a script does the building and uploading. Xcode handles signing and picks the build number. It never submits for review or adds testers, though Apple may send new builds to your internal testers automatically.

- **One platform at a time.** It uploads the iOS version if there is one, otherwise the Mac version. To choose, add the platform: `/testflight macos`.
- **Your own script comes first.** If your project has `scripts/testflight.sh`, `/testflight` runs that instead. Use one if your app needs special signing.
- **Your own command is kept.** If you already have a `/testflight` skill in Xcode or Terminal, the installer leaves it alone.

## How the newest Claude part works

- **Sets one Xcode preference** that points Xcode's Claude agent at `~/.local/bin/claude`.
- **Checks for updates once a day while Xcode is open**, by running `claude update`. Updates install by themselves, with nothing to click.
- **Offers to restart Xcode** after an update, because Xcode needs it to use the new version. Choose **Restart Xcode**, or **Later** to be reminded the next day. It never restarts Xcode unless you click. Restarting stops any chat or build that's running, and you need to start a new chat afterwards.
- **Checks that Claude Code is signed by Anthropic** after each update. If it isn't, Xcode goes back to its built-in Claude.

It doesn't change Xcode's own copy of Claude, and it doesn't read your login, code or chats.

New versions of a model family you already use, such as Opus, should arrive on their own. To use a different family, choose it in Xcode.

## Update this project

Claude itself updates on its own, but this script and `/testflight` don't. To get a new version of them, run this in the folder you downloaded:

```bash
git pull && ./xcode-newest-claude.sh install
```

It updates `/testflight` in Xcode and Terminal together.

## Uninstall

```bash
./xcode-newest-claude.sh uninstall
```

Quit and reopen Xcode. It goes back to its built-in Claude, and `/testflight` is removed. Claude Code, your chats and your memory stay as they are.

Already deleted the download? The installed copy can remove itself:

```bash
~/Library/Application\ Support/xcode-newest-claude/xcode-newest-claude.sh uninstall
```

<details>
<summary>Remove it by hand</summary>

```bash
launchctl bootout gui/$(id -u)/io.github.amitrathiesh.xcode-newest-claude
rm ~/Library/LaunchAgents/io.github.amitrathiesh.xcode-newest-claude.plist
rm -r ~/Library/Application\ Support/xcode-newest-claude
defaults delete com.apple.dt.Xcode IDEChatAgentExecutablePathOverride-claude
```

To remove `/testflight` too, delete the `testflight` folders in `~/Library/Developer/Xcode/CodingAssistant/ClaudeAgentConfig/skills` and `~/.claude/skills`, unless you made them yourself.

Then quit and reopen Xcode.

</details>

## If something goes wrong

- **The latest model isn't showing:** start a new chat. If it still isn't there, quit Xcode completely (Cmd+Q), reopen it, start another new chat, then run `status`.
- **Claude stops working in Xcode:** uninstall, then reopen Xcode.
- **`/testflight` fails:** it shows the errors and where the full log is, in `~/Library/Logs/testflight`.
- **It isn't updating:** look at `~/Library/Application Support/xcode-newest-claude/log.txt`. It only checks while Xcode is open. If an update fails, it tries again within about an hour.

Please [open an issue](https://github.com/amitrathiesh/xcode-newest-claude/issues) with your macOS and Xcode versions and what `status` prints. The paths it prints include your Mac username, so remove that first if you'd rather not share it.

## Licence

[MIT](LICENSE). Claude is a trademark of Anthropic. Xcode is a trademark of Apple.
