#!/bin/bash
# Build + install the Jester mascot: app (also in Applications), CLI, LaunchAgent (starts now and at every login),
# then a short demo. Touches Claude Code settings only if you say yes or pass --hooks (via `jester hooks install`).
# usage: ./install.sh [--hooks|--no-hooks] [--no-demo]
set -euo pipefail
cd "$(dirname "$0")"
HOOKS=ask; DEMO=1
for a in "$@"; do
  case "$a" in
    --hooks) HOOKS=yes ;; --no-hooks) HOOKS=no ;; --no-demo) DEMO=0 ;;
    *) echo "usage: ./install.sh [--hooks|--no-hooks] [--no-demo]"; exit 1 ;;
  esac
done
DEST="$HOME/.local/share/jester"
APP="$DEST/Jester.app"
BIN="$HOME/.local/bin"
LABEL="io.github.tupesanket1999.jester"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
mkdir -p "$BIN" "$HOME/.cache/jester"
chmod 700 "$HOME/.cache/jester"
[ -L "$APP" ] && rm "$APP"   # last install moved the bundle to Applications; build a fresh one here
./build.sh "$DEST"

# The real bundle goes in Applications so Spotlight, Launchpad and Finder can open him (they skip symlinks and
# hidden folders like ~/.local); $APP becomes a link to it, so the LaunchAgent and the CLI keep one path.
APPS=/Applications; [ -w "$APPS" ] || { APPS="$HOME/Applications"; mkdir -p "$APPS"; }
TARGET="$APPS/Jester.app"
if [ -L "$TARGET" ] || [ "$(defaults read "$TARGET/Contents/Info" CFBundleIdentifier 2>/dev/null)" = "$LABEL" ] || [ ! -e "$TARGET" ]; then
  rm -rf "$TARGET"; mv "$APP" "$TARGET"; ln -s "$TARGET" "$APP"; echo "• installed $TARGET"
else
  echo "• $TARGET exists and is not Jester, left alone (app stays in $APP)"
fi

ln -sf "$DEST/bin/jester-hook" "$BIN/jester-hook"
ln -sf "$PWD/jester" "$BIN/jester"
chmod +x jester

cat > "$PLIST" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key><array><string>$APP/Contents/MacOS/Jester</string></array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><dict><key>SuccessfulExit</key><false/></dict>
  <key>ProcessType</key><string>Interactive</string>
  <key>StandardErrorPath</key><string>$HOME/.cache/jester/mascot.err</string>
</dict></plist>
PL
echo "• restarting agent"
launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
rm -f "$HOME/.cache/jester/disabled"
launchctl bootstrap "gui/$(id -u)" "$PLIST"
for _ in 1 2 3 4 5 6 7 8 9 10; do pgrep -qf "$APP/Contents/MacOS/Jester" && break; sleep 0.5; done
pgrep -qf "$APP/Contents/MacOS/Jester" || echo "! Jester did not start, see ~/.cache/jester/mascot.err"
echo "✓ installed: $(readlink "$APP" || echo "$APP"), $BIN/jester-hook, $BIN/jester (starts at login: System Settings → General → Login Items)"
if [ "$HOOKS" = ask ] && [ -t 0 ]; then
  read -r -p "Add Jester's hooks to your Claude Code settings now? [Y/n] " yn
  case "${yn:-y}" in [Yy]*) HOOKS=yes ;; *) HOOKS=no ;; esac
fi
case "$HOOKS" in
  yes) "$BIN/jester" hooks install ;;
  no) echo "Later: jester hooks install" ;;
  *) echo "Next: jester hooks install   (adds the Claude Code hooks; see README.md, section Hooks)" ;;
esac
if [ "$DEMO" = 1 ]; then
  echo "• demo: watch Jester walk through every state (skip with --no-demo)"; sleep 2; "$BIN/jester" demo
else
  echo "Try it: jester demo"
fi
