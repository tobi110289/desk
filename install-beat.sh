#!/bin/sh
# macOS, for a laptop whose desk lives on a host (config.json deskHost): a launchd job runs the sync once a minute,
# so the desk host has the laptop's loop state and feeds while no desk pane is open. The pane runs the same tick;
# the stamp in the desk folder (.sync-tick) keeps the two from a double run.
#   sh install-beat.sh          install and start the job
#   sh install-beat.sh remove   stop and remove it
set -e
R="$(cd "$(dirname "$0")" && pwd)"
NAME=desk.sync.beat
PLIST="$HOME/Library/LaunchAgents/$NAME.plist"
DESK="$(python3 "$R/scripts/deskconfig.py" DESK)"
# bootout returns before launchd has let go of the job; a bootstrap in that moment is lost without an error
if launchctl bootout "gui/$(id -u)/$NAME" 2>/dev/null; then
  while launchctl print "gui/$(id -u)/$NAME" >/dev/null 2>&1; do sleep 1; done
fi
if [ "$1" = remove ]; then rm -f "$PLIST"; echo "removed $NAME"; exit 0; fi
mkdir -p "$(dirname "$PLIST")"
cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>$NAME</string>
  <key>ProgramArguments</key><array>
    <string>$(command -v python3)</string><string>$DESK/desk-sync.py</string><string>tick</string>
  </array>
  <key>EnvironmentVariables</key><dict><key>PATH</key><string>$PATH</string></dict>
  <key>StartInterval</key><integer>60</integer>
  <key>RunAtLoad</key><true/>
  <key>ProcessType</key><string>Background</string>
  <key>StandardOutPath</key><string>$DESK/.sync-beat.log</string>
  <key>StandardErrorPath</key><string>$DESK/.sync-beat.log</string>
</dict></plist>
EOF
launchctl bootstrap "gui/$(id -u)" "$PLIST"
launchctl print "gui/$(id -u)/$NAME" >/dev/null || { echo "launchd did not take $NAME" >&2; exit 1; }
echo "started $NAME: a sync each minute, log in $DESK/.sync-beat.log"
