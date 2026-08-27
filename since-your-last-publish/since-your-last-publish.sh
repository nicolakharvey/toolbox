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

# How many commits to list per repo. The heading always shows the real count.
LIST_CAP=12

# Set to yes for a Mac notification when there is something to report.
NOTIFY="yes"

# ------------------------------------------------------------ END CONFIG ----

DAY=$(date +%Y-%m-%d)

if [ ! -d "$PUBLISH_REPO/.git" ]; then
  echo "PUBLISH_REPO is not a git repo: $PUBLISH_REPO" >&2
  echo "Edit the CONFIG block at the top of this script." >&2
  exit 1
fi

mkdir -p "$OUT_DIR" || exit 1

# OUT_DIR usually sits inside the repo you publish from, so an untracked folder of
# your own draft notes would show up in `git status` and could be committed to a
# public site by a stray `git add -A`. This keeps it out of git entirely.
[ -f "$OUT_DIR/.gitignore" ] || printf '*\n' > "$OUT_DIR/.gitignore"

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

# Committed work, per repo. The list is capped so the file stays readable after a
# long gap. The COUNT is taken before the cap, so the heading is the real number.
FOUND=0
REPOS=0
for d in "${WATCH_DIRS[@]}"; do
  [ -d "$d/.git" ] || continue
  REPOS=$((REPOS + 1))
  all=$(git -C "$d" log --since="$SINCE" --pretty=format:"  %ad  %s" --date=short 2>/dev/null)
  [ -z "$all" ] && continue
  n=$(printf '%s\n' "$all" | wc -l | tr -d ' ')
  FOUND=$((FOUND + n))
  [ "$n" -eq 1 ] && word="commit" || word="commits"
  shown=$(printf '%s\n' "$all" | head -"$LIST_CAP")
  { echo "## $(basename "$d") ($n $word)"
    printf '%s\n' "$shown"
    [ "$n" -gt "$LIST_CAP" ] && echo "  ...and $((n - LIST_CAP)) more, not listed"
    echo
  } >> "$TMP"
done

# A watch list that matches no repo at all looks the same as a quiet week, and
# would stay quiet forever. Say so.
if [ "$REPOS" -eq 0 ]; then
  msg="none of your WATCH_DIRS is a git repo. Check the CONFIG block: the glob only looks one level down, so \$HOME/Projects/*/ misses \$HOME/Projects/clients/thing."
  echo "[$DAY] $msg" >> "$LOG"
  echo "$msg" >&2
  exit 0
fi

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
  echo "Nothing new since your last publish ($SINCE). No file written, no notification."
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
echo "$FOUND $total_word since your last publish. Written to:"
echo "  $FILE"

if [ "$NOTIFY" = "yes" ] && command -v osascript >/dev/null 2>&1; then
  [ "$FOUND" -eq 1 ] && verb="has" || verb="have"
  osascript -e "display notification \"$FOUND $total_word $verb no write-up yet since your last publish.\" with title \"Time to write it up\" sound name \"Submarine\"" >/dev/null 2>&1
fi
