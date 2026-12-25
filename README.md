# xcode-newest-claude

Use the newest Claude in Xcode's own chat, without waiting for Xcode to update its agent.

Xcode comes with its own copy of Claude Code, which can be weeks behind. New models need a new version, so they don't show up in Xcode until that copy is updated. This script tells Xcode to run the Claude Code already installed on your Mac, and keeps it up to date.

You keep Xcode's chat, your login, your project memory and your settings. There's no API key to add and no extra app to run.

> **Early test version.** It has been tried on one Mac, with Xcode 27.3. It relies on an Xcode preference that Apple doesn't document, so an Xcode update could stop it working. This is an unofficial project, not made or endorsed by Apple or Anthropic.

## What you need

- A Mac with Xcode 27 and its Claude agent already set up and signed in
- [Claude Code](https://code.claude.com/docs/en/setup), installed with Anthropic's own installer, so that it's at `~/.local/bin/claude`

## Install

```bash
git clone https://github.com/amitrathiesh/xcode-newest-claude.git
cd xcode-newest-claude
./xcode-newest-claude.sh install
```

Quit and reopen Xcode, then start a **new** chat. Older chats may stay on the old version.

To see which Claude Xcode will run:

```bash
./xcode-newest-claude.sh status
```

## What it does

- **Sets one Xcode preference** that points Xcode's Claude agent at `~/.local/bin/claude`.
- **Checks for updates when you open Xcode**, at most once a day, by running `claude update`.
- **Tells you when to restart Xcode** after an update. It never quits Xcode for you.
- **Checks that Claude Code is signed by Anthropic** after each update. If it isn't, Xcode goes back to its built-in Claude.

It doesn't change Xcode's own copy of Claude, and it doesn't read your login, code or chats.

New versions of a model family you already use, such as Opus, should arrive on their own. To use a different family, choose it in Xcode.

## Uninstall

```bash
./xcode-newest-claude.sh uninstall
```

Quit and reopen Xcode. It goes back to its built-in Claude. Claude Code, your chats and your memory stay as they are.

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

Then quit and reopen Xcode.

</details>

## If something goes wrong

- **Xcode still uses the old version:** quit Xcode completely (Cmd+Q), reopen it and start a new chat. Then run `status`.
- **Claude stops working in Xcode:** uninstall, then reopen Xcode.
- **It isn't updating:** look at `~/Library/Application Support/xcode-newest-claude/log.txt`. It only checks when Xcode opens, so if you leave Xcode open for days, reopen it.

Please [open an issue](https://github.com/amitrathiesh/xcode-newest-claude/issues) with your macOS and Xcode versions and what `status` prints. The paths it prints include your Mac username, so remove that first if you'd rather not share it.

## Licence

[MIT](LICENSE). Claude is a trademark of Anthropic. Xcode is a trademark of Apple.
