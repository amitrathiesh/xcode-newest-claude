#!/bin/bash
# Makes Xcode's built-in Claude agent run the Claude Code installed on this Mac,
# and keeps that copy up to date. Also adds a /testflight command to Xcode's
# Claude chat. Unofficial: not from Apple or Anthropic.
#
#   ./xcode-newest-claude.sh install     turn it on
#   ./xcode-newest-claude.sh status      show what Xcode will run
#   ./xcode-newest-claude.sh uninstall   turn it off and remove it
#
# When Xcode opens, launchd runs `check`: it updates Claude Code at most once a
# day, and says so when Xcode needs a restart. It never quits Xcode itself.
#
# It relies on an Xcode preference Apple doesn't document, so an Xcode update
# could stop it working. Xcode's own copy of Claude is never touched.

set -uo pipefail

LABEL="io.github.amitrathiesh.xcode-newest-claude"
KEY="IDEChatAgentExecutablePathOverride-claude"
CLAUDE="$HOME/.local/bin/claude"
DIR="$HOME/Library/Application Support/xcode-newest-claude"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
XCODE_PREFS="$HOME/Library/Preferences/com.apple.dt.Xcode.plist"
AGENTS="$HOME/Library/Developer/Xcode/CodingAssistant/Agents"
XCODE_SKILL="$HOME/Library/Developer/Xcode/CodingAssistant/ClaudeAgentConfig/skills/testflight"
TERMINAL_SKILL="$HOME/.claude/skills/testflight"
ANTHROPIC_TEAM="Q6L2SF6YDW"

log()     { echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >>"$DIR/log.txt"; }
version() { "$CLAUDE" --version 2>/dev/null | awk 'NR==1 {print $1}'; }
setting() { defaults read com.apple.dt.Xcode "$KEY" 2>/dev/null; }

signed_by_anthropic() {
    codesign --verify -R="anchor apple generic and certificate leaf[subject.OU] = \"$ANTHROPIC_TEAM\"" "$CLAUDE" 2>/dev/null
}

# The version of Xcode's own copy, for the Xcode build that is selected.
builtin_version() {
    local build
    build="$(xcodebuild -version 2>/dev/null | awk '/^Build version/ {print $3}')"
    [ -n "$build" ] && basename "$(readlink "$AGENTS/XcodeVersions/$build/claude" 2>/dev/null)" 2>/dev/null
}

# A window rather than a notification: it needs no permission, and isn't missed.
tell_user() {
    log "told user: $1"
    osascript - "$1" >/dev/null 2>&1 <<'EOF'
on run argv
    display dialog (item 1 of argv) with title "Claude in Xcode" buttons {"OK"} default button 1 with icon note giving up after 1800
end run
EOF
}

check() {
    local pid launch current old new builtin
    pid="$(pgrep -nx Xcode)" || return 0
    launch="$pid $(ps -o lstart= -p "$pid")"
    [ "$launch" = "$(cat "$DIR/last-launch" 2>/dev/null)" ] && return 0  # this launch is done
    echo "$launch" >"$DIR/last-launch"

    current="$(setting)"
    if [ -z "$current" ]; then
        defaults write com.apple.dt.Xcode "$KEY" -string "$CLAUDE"
        log "setting was missing, put it back"
        tell_user "Xcode had stopped using your updated Claude, so the setting was turned back on. Quit and reopen Xcode when your chats are finished."
    elif [ "$current" != "$CLAUDE" ]; then
        log "setting points to $current, leaving it alone"
        return 0
    fi

    [ "$(date +%F)" = "$(cat "$DIR/last-update" 2>/dev/null)" ] && return 0  # once a day

    old="$(version)"
    if ! "$CLAUDE" update >>"$DIR/log.txt" 2>&1; then
        log "update failed, will try again next time Xcode opens"
        return 0
    fi
    date +%F >"$DIR/last-update"
    new="$(version)"

    if [ -z "$new" ] || ! signed_by_anthropic; then
        defaults delete com.apple.dt.Xcode "$KEY" 2>/dev/null
        rm -f "$PLIST"
        tell_user "The updated Claude didn't pass its checks, so Xcode was switched back to its built-in Claude. Quit and reopen Xcode."
        launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null  # last: this stops the script too
        return 1
    fi

    if [ "$new" != "$old" ]; then
        log "updated $old to $new"
        tell_user "Claude was updated from $old to $new. To use it, quit and reopen Xcode when your chats are finished, then start a new chat."
        return 0
    fi
    log "already up to date ($new)"

    builtin="$(builtin_version)"
    if [ -n "$builtin" ] && [ "$builtin" != "$new" ] &&
       [ "$(printf '%s\n%s\n' "$builtin" "$new" | sort -V | tail -1)" = "$builtin" ]; then
        tell_user "Xcode's built-in Claude ($builtin) is now newer than your own copy ($new). To use Xcode's, uninstall xcode-newest-claude."
    fi
}

skill_is_ours() { grep -qs "installed by xcode-newest-claude" "$1/SKILL.md"; }

skill_state() {
    if skill_is_ours "$1"; then echo on; elif [ -e "$1" ]; then echo "your own version"; else echo off; fi
}

# Xcode and Terminal read skills from different folders, so both get a copy.
install_testflight() {
    local from skill
    from="$(cd "$(dirname "$0")" && pwd)/testflight"
    [ -f "$from/SKILL.md" ] || return 0  # run from the installed copy: nothing to add
    for skill in "$XCODE_SKILL" "$TERMINAL_SKILL"; do
        if [ -e "$skill" ] && ! skill_is_ours "$skill"; then
            echo "Left your own /testflight as it is: $skill"
            continue
        fi
        mkdir -p "$skill" && cp "$from/SKILL.md" "$from/testflight.sh" "$skill/" && chmod 755 "$skill/testflight.sh"
    done
}

install() {
    if [ ! -x "$CLAUDE" ]; then
        echo "Claude Code isn't installed at $CLAUDE." >&2
        echo "Install it first: https://code.claude.com/docs/en/setup" >&2
        exit 1
    fi
    if ! signed_by_anthropic; then echo "$CLAUDE isn't signed by Anthropic, stopping." >&2; exit 1; fi
    if [ -n "$(setting)" ] && [ "$(setting)" != "$CLAUDE" ]; then
        echo "Xcode is already set to run $(setting). Remove that setting first." >&2; exit 1
    fi

    mkdir -p "$DIR" "$HOME/Library/LaunchAgents"
    [ "$0" -ef "$DIR/xcode-newest-claude.sh" ] || cp "$0" "$DIR/xcode-newest-claude.sh"
    chmod 755 "$DIR/xcode-newest-claude.sh"
    defaults write com.apple.dt.Xcode "$KEY" -string "$CLAUDE"

    # Xcode saves its preferences as it opens, so that file is the launch signal.
    rm -f "$PLIST"
    plutil -create xml1 "$PLIST"
    plutil -insert Label -string "$LABEL" "$PLIST"
    plutil -insert ProgramArguments -array "$PLIST"
    plutil -insert ProgramArguments.0 -string "$DIR/xcode-newest-claude.sh" "$PLIST"
    plutil -insert ProgramArguments.1 -string check "$PLIST"
    plutil -insert WatchPaths -array "$PLIST"
    plutil -insert WatchPaths.0 -string "$XCODE_PREFS" "$PLIST"
    plutil -insert ThrottleInterval -integer 30 "$PLIST"
    plutil -insert ProcessType -string Background "$PLIST"

    launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null
    launchctl bootstrap "gui/$(id -u)" "$PLIST" || { echo "Couldn't start the background job." >&2; exit 1; }
    install_testflight
    echo "On. Quit and reopen Xcode, then start a new chat."
    status
}

status() {
    local s; s="$(setting)"
    echo "Xcode runs:       ${s:-its built-in Claude}"
    echo "Your Claude:      $(version)"
    echo "Xcode's built-in: $(builtin_version)"
    echo "Background job:   $(launchctl print "gui/$(id -u)/$LABEL" >/dev/null 2>&1 && echo on || echo off)"
    echo "/testflight:      Xcode $(skill_state "$XCODE_SKILL"), Terminal $(skill_state "$TERMINAL_SKILL")"
    echo "Last update check: $(cat "$DIR/last-update" 2>/dev/null || echo never)"
}

uninstall() {
    launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null
    if [ "$(setting)" = "$CLAUDE" ]; then defaults delete com.apple.dt.Xcode "$KEY"; fi
    rm -f "$PLIST" "$DIR/xcode-newest-claude.sh" "$DIR/last-launch" "$DIR/last-update" "$DIR/log.txt"
    rmdir "$DIR" 2>/dev/null
    local skill
    for skill in "$XCODE_SKILL" "$TERMINAL_SKILL"; do
        skill_is_ours "$skill" || continue
        rm -f "$skill/SKILL.md" "$skill/testflight.sh"
        rmdir "$skill" 2>/dev/null
    done
    echo "Uninstalled. Quit and reopen Xcode to go back to its built-in Claude."
    echo "Claude Code itself, your chats and your memory were not touched."
}

case "${1:-}" in
    install|status|uninstall|check) "$1" ;;
    *) sed -n '2,14s/^# \{0,1\}//p' "$0"; exit 2 ;;
esac
