#!/bin/bash
# schedule-it: run since-your-last-publish every night, without hand-editing XML.
#
# It works out its own location, writes the launchd job with the right paths,
# checks the file is valid, loads it, and proves it loaded. Run it again any time
# to change the hour; it replaces the old job rather than stacking a second one.
#
#   bash schedule-it.sh          schedule for 20:00
#   bash schedule-it.sh 7        schedule for 07:00
#   bash schedule-it.sh --off    remove the schedule
#   bash schedule-it.sh --test   run the job right now, through launchd

set -uo pipefail

LABEL="com.toolbox.writeup-nudge"
AGENTS="$HOME/Library/LaunchAgents"
PLIST="$AGENTS/$LABEL.plist"
HERE=$(cd "$(dirname "$0")" && pwd)
SCRIPT="$HERE/since-your-last-publish.sh"
LOGDIR="$HOME/Library/Logs"
OUTLOG="$LOGDIR/$LABEL.log"

case "${1:-}" in
  --off)
    launchctl unload "$PLIST" 2>/dev/null
    rm -f "$PLIST"
    echo "Schedule removed. The script itself is untouched."
    exit 0
    ;;
  --test)
    if [ ! -f "$PLIST" ]; then
      echo "Not scheduled yet. Run: bash schedule-it.sh" >&2
      exit 1
    fi
    : > "$OUTLOG"
    launchctl start "$LABEL"
    # launchctl start returns before the job has produced anything. Wait, then
    # print what it said.
    i=0
    while [ "$i" -lt 15 ]; do
      [ -s "$OUTLOG" ] && break
      sleep 1
      i=$((i + 1))
    done
    echo
    if [ -s "$OUTLOG" ]; then
      echo "It ran. This is what it said:"
      echo
      sed 's/^/  /' "$OUTLOG"
    else
      echo "It started but said nothing within 15 seconds. Look here:"
      echo "  cat \"$OUTLOG\""
    fi
    echo
    echo "launchd will not start the same job twice inside ten seconds, so wait ten"
    echo "before running --test again."
    exit 0
    ;;
esac

HOUR_IN="${1:-20}"
case "$HOUR_IN" in
  ''|*[!0-9]*) echo "Hour must be a number from 0 to 23. You gave: $HOUR_IN" >&2; exit 1 ;;
esac
# Strip leading zeros. Without this, 08 and 09 are read as octal and blow up.
HOUR=$((10#$HOUR_IN))
if [ "$HOUR" -gt 23 ]; then
  echo "Hour must be a number from 0 to 23. You gave: $HOUR_IN" >&2
  exit 1
fi

if [ ! -f "$SCRIPT" ]; then
  echo "Cannot find since-your-last-publish.sh next to this script." >&2
  echo "Keep the two files in the same folder." >&2
  exit 1
fi

mkdir -p "$AGENTS" "$LOGDIR" || exit 1

# Any of & < > in a folder name would otherwise produce malformed XML.
xmlsafe() { printf '%s' "$1" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g'; }
SCRIPT_X=$(xmlsafe "$SCRIPT")
OUTLOG_X=$(xmlsafe "$OUTLOG")

# Replace any existing job rather than stacking a second one.
launchctl unload "$PLIST" 2>/dev/null

cat > "$PLIST" <<PLISTEOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key>
  <array>
    <string>/bin/bash</string>
    <string>$SCRIPT_X</string>
  </array>
  <key>StartCalendarInterval</key>
  <dict>
    <key>Hour</key><integer>$HOUR</integer>
    <key>Minute</key><integer>0</integer>
  </dict>
  <key>StandardOutPath</key><string>$OUTLOG_X</string>
  <key>StandardErrorPath</key><string>$OUTLOG_X</string>
</dict>
</plist>
PLISTEOF

if ! plutil -lint "$PLIST" >/dev/null 2>&1; then
  echo "The job file came out malformed, so it has been removed rather than loaded." >&2
  echo "Most likely something in this path needs escaping: $SCRIPT" >&2
  rm -f "$PLIST"
  exit 1
fi

if ! launchctl load "$PLIST" 2>/dev/null; then
  echo "launchd refused the job. The file is here if you want to look:" >&2
  echo "  $PLIST" >&2
  exit 1
fi

if launchctl list | grep -q "$LABEL"; then
  printf 'Scheduled for %02d:00 every day.\n' "$HOUR"
  echo
  echo "  Run it now to check:   bash schedule-it.sh --test"
  echo "  See what it did:       cat \"$OUTLOG\""
  echo "  Turn it off:           bash schedule-it.sh --off"
else
  echo "The job was written but is not showing as loaded. Look here:" >&2
  echo "  $PLIST" >&2
  exit 1
fi
