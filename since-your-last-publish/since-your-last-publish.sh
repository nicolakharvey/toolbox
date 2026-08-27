#!/bin/bash
# since-your-last-publish
#
# A nightly nudge that shows you the work you have done but not written up yet.
#
# It reads the date of your last PUBLISH, then lists everything you have done
# in your other projects since that moment. Not since last night. Since you
# last published. Go quiet for a fortnight and night fifteen still shows you
# the whole fortnight.
#
# It says nothing on the nights there is nothing to say.
#
# Set it up: edit the six lines in CONFIG below, then run it once by hand to
# check it does what you want. Scheduling instructions are in the README.

set -uo pipefail

# ---------------------------------------------------------------- CONFIG ----

# The repo you publish FROM. Its commit history is your watermark.
PUBLISH_REPO="$HOME/Desktop/build-log"

# Where the candidate lists get written, and the run log with them.
OUT_DIR="$PUBLISH_REPO/_drafts"

# The folders to look in for work. One glob per line, any depth you like.
# A folder is only looked at if it is a git repo.
WATCH_DIRS=(
  "$HOME"/Projects/*/
  "$HOME"/Tools/*/
)

# OPTIONAL, and the good part. Leave MARKER empty to use your last commit as
# the watermark. Fill it in and the watermark becomes the last commit that
# ADDED SOMETHING, counted by how many times MARKER appears in MARKER_FILE.
# Without this, a typo fix pushed at midnight resets your window and hides the
# real work you did that morning.
MARKER_FILE="index.html"
MARKER='<div class="entry">'

# What the notification says. Leave NOTIFY empty for no notification.
NOTIFY="yes"

# ------------------------------------------------------------ END CONFIG ----

DAY=$(date +%Y-%m-%d)

if [ ! -d "$PUBLISH_REPO/.git" ]; then
  echo "PUBLISH_REPO is not a git repo: $PUBLISH_REPO" >&2
  echo "Edit the CONFIG block at the top of this script." >&2
  exit 1
fi

mkdir -p "$OUT_DIR" || exit 1
LOG="$OUT_DIR/run.log"
FILE="$OUT_DIR/candidates-$DAY.md"
TMP=$(mktemp) || exit 1
trap 'rm -f "$TMP"' EXIT

# Find the watermark.
if [ -z "$MARKER" ]; then
  SINCE=$(git -C "$PUBLISH_REPO" log -1 --format=%cI 2>/dev/null)
else
  SINCE=$(MARKER_FILE="$MARKER_FILE" MARKER="$MARKER" python3 - "$PUBLISH_REPO" <<'WATERMARK'
import os, subprocess, sys
repo = sys.argv[1]
target = os.environ["MARKER_FILE"]
marker = os.environ["MARKER"]

def sh(*a):
    return subprocess.run(a, capture_output=True, text=True, cwd=repo).stdout

def count(rev):
    out = sh("git", "show", "%s:%s" % (rev, target))
    return out.count(marker) if out else 0

for line in sh("git", "log", "--format=%H %cI", "--", target).strip().splitlines():
    parts = line.split()
    if len(parts) != 2:
        continue
    h, when = parts
    parent = sh("git", "rev-parse", "%s^" % h).strip()
    if count(h) > (count(parent) if parent else 0):
        print(when)
        break
WATERMARK
)
fi

if [ -z "${SINCE:-}" ]; then
  # Two very different reasons to land here, and telling them apart matters. A
  # brand new repo is fine and will sort itself out on your first publish. A
  # mistyped MARKER_FILE or MARKER goes quiet forever and looks identical.
  if [ -z "$(git -C "$PUBLISH_REPO" log -1 --format=%H 2>/dev/null)" ]; then
    msg="no history to compare against in $PUBLISH_REPO yet. Publish once and this starts working."
  elif [ -n "$MARKER" ] && ! git -C "$PUBLISH_REPO" cat-file -e "HEAD:$MARKER_FILE" 2>/dev/null; then
    msg="MARKER_FILE '$MARKER_FILE' is not in $PUBLISH_REPO. Check the CONFIG block."
  elif [ -n "$MARKER" ]; then
    msg="found no commit that increased the count of MARKER in $MARKER_FILE. Check MARKER matches your file, or clear MARKER to use your last commit instead."
  else
    msg="no history to compare against in $PUBLISH_REPO yet."
  fi
  echo "[$DAY] $msg Silent." >> "$LOG"
  echo "$msg" >&2
  exit 0
fi

# Committed work, per repo.
FOUND=0
for d in "${WATCH_DIRS[@]}"; do
  [ -d "$d/.git" ] || continue
  log=$(git -C "$d" log --since="$SINCE" --pretty=format:"  %ad  %s" --date=short 2>/dev/null | head -12)
  [ -z "$log" ] && continue
  n=$(printf '%s\n' "$log" | wc -l | tr -d ' ')
  FOUND=$((FOUND + n))
  [ "$n" -eq 1 ] && word="commit" || word="commits"
  { echo "## $(basename "$d") ($n $word)"; printf '%s\n\n' "$log"; } >> "$TMP"
done

# Work you have not committed is still work, and it is the easiest kind to lose.
# Listed, but never counted, so a folder that has sat dirty for a month cannot
# set off a notification on its own.
UNCOMMITTED=""
for d in "${WATCH_DIRS[@]}"; do
  [ -d "$d/.git" ] || continue
  st=$(git -C "$d" status --porcelain 2>/dev/null | head -4)
  [ -n "$st" ] && UNCOMMITTED="${UNCOMMITTED}  $(basename "$d"):
$(printf '%s' "$st" | sed 's/^/    /')
"
done

if [ "$FOUND" -eq 0 ]; then
  echo "[$DAY] nothing since the last publish ($SINCE). Silent." >> "$LOG"
  exit 0
fi

{
  echo "# Candidates, $DAY"
  echo
  echo "Everything below landed after your last publish, $SINCE."
  echo "It keeps accumulating until you publish again, so nothing is lost between nights."
  echo
  cat "$TMP"
  [ -n "$UNCOMMITTED" ] && { echo "## not committed yet"; printf '%s' "$UNCOMMITTED"; }
} > "$FILE"

[ "$FOUND" -eq 1 ] && total_word="commit" || total_word="commits"
echo "[$DAY] $FOUND $total_word since the last publish ($SINCE) -> $FILE" >> "$LOG"

if [ -n "$NOTIFY" ] && command -v osascript >/dev/null 2>&1; then
  [ "$FOUND" -eq 1 ] && verb="has" || verb="have"
  osascript -e "display notification \"$FOUND $total_word $verb no write-up yet since your last publish.\" with title \"Time to write it up\" sound name \"Basso\"" 2>/dev/null
fi
