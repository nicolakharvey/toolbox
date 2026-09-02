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

# Where the candidate lists get written, and the run log with them. Deliberately
# NOT _drafts: that name is reserved by Jekyll and other site builders, and this
# folder gets a .gitignore, which would hide your real drafts from git.
OUT_DIR="$PUBLISH_REPO/_writeup-nudge"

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

# A reader who DELETES a config line rather than emptying it would otherwise get a
# raw "unbound variable" from bash. Fill in what is missing and carry on.
PUBLISH_REPO="${PUBLISH_REPO:-}"
OUT_DIR="${OUT_DIR:-$PUBLISH_REPO/_writeup-nudge}"
MARKER_FILE="${MARKER_FILE:-}"
MARKER="${MARKER:-}"
LIST_CAP="${LIST_CAP:-12}"
NOTIFY="${NOTIFY:-}"
# bash 3.2 (every stock Mac) treats an empty array as UNSET under set -u, so
# "${WATCH_DIRS[@]}" alone raises "unbound variable" when a reader deletes the
# config line. This idiom expands to nothing when unset and is safe on 3.2.
WATCH_SAFE() { eval 'printf "%s\n" ${WATCH_DIRS[@]+"${WATCH_DIRS[@]}"}'; }

# `command -v` is not enough: a Mac without the Command Line Tools carries a stub
# git that exists and fails, and that failure used to surface as "PUBLISH_REPO is
# not a git repo", sending the reader to check the one thing that was fine.
if ! git --version >/dev/null 2>&1; then
  echo "git is on this machine but will not run. On a Mac that usually means the" >&2
  echo "Command Line Tools are missing. Run 'git --version' in a terminal and" >&2
  echo "accept the installer it offers, then try again." >&2
  exit 1
fi

if ! git -C "$PUBLISH_REPO" rev-parse --git-dir >/dev/null 2>&1; then
  echo "PUBLISH_REPO is not a git repo: $PUBLISH_REPO" >&2
  echo "Edit the CONFIG block at the top of this script." >&2
  exit 1
fi

PUB_KEY=$(cd "$PUBLISH_REPO" && cd "$(git rev-parse --git-common-dir)" 2>/dev/null && pwd -P)

# A .gitignore holding `*` goes in only when the folder holds nothing but this
# script's own files. Never write one into a folder that holds someone's work:
# that is how the previous version would have hidden a Jekyll site's drafts.
OUT_DIR_IS_OURS=yes
if [ -d "$OUT_DIR" ]; then
  for f in "$OUT_DIR"/* "$OUT_DIR"/.[!.]*; do
    [ -e "$f" ] || continue
    case "${f##*/}" in
      run.log|candidates-*.md|.gitignore) ;;
      *) OUT_DIR_IS_OURS=no ;;
    esac
  done
fi
mkdir -p "$OUT_DIR" || exit 1

# OUT_DIR usually sits inside the repo you publish from, so an untracked folder of
# your own notes would show in `git status` and could reach a public site through a
# stray `git add -A`. Keep it out of git, but only when the folder is ours.
if [ "$OUT_DIR_IS_OURS" = "yes" ] && [ ! -e "$OUT_DIR/.gitignore" ]; then
  printf '*\n' > "$OUT_DIR/.gitignore"
fi

LOG="$OUT_DIR/run.log"
FILE="$OUT_DIR/candidates-$DAY.md"
TMP=$(mktemp) || exit 1
trap 'rm -f "$TMP"' EXIT

# Find the watermark.
if [ -n "$MARKER" ] && ! command -v python3 >/dev/null 2>&1; then
  msg="MARKER is set but python3 is not available, so the watermark cannot be worked out. Install the Command Line Tools, or clear MARKER to use your last commit instead."
  echo "[$DAY] $msg" >> "$LOG"
  echo "$msg" >&2
  exit 1
fi

if [ -z "$MARKER" ]; then
  SINCE=$(git -C "$PUBLISH_REPO" log -1 --format=%cI 2>/dev/null)
else
  PYERR=$(mktemp) || exit 1
  trap 'rm -f "$TMP" "$PYERR"' EXIT
  SINCE=$(MARKER_FILE="$MARKER_FILE" MARKER="$MARKER" python3 - "$PUBLISH_REPO" 2>"$PYERR" <<'WATERMARK'
import os, subprocess, sys
repo = sys.argv[1]
target = os.environ["MARKER_FILE"]
marker = os.environ["MARKER"]

# Walk the file's history newest first and find the first commit that ADDED
# entries, judged by that commit's own diff rather than by the state of the file
# either side of it. Reading the file at each revision breaks across a rename,
# because the old name holds the content and the new name did not exist yet.
# errors="replace": one stray non-UTF-8 byte anywhere in this file's history would
# otherwise raise, and the caller would report it as a MARKER problem forever.
# --diff-merges=first-parent: without it `-p` prints NO diff for a merge commit, so
# an entry added while resolving a pull conflict was invisible and the window
# opened at whatever came before it.
out = subprocess.run(
    ["git", "log", "--follow", "-p", "--unified=0", "--diff-merges=first-parent",
     "--format=%x00%H %cI", "--", target],
    capture_output=True, cwd=repo,
).stdout.decode("utf-8", errors="replace")

when = None
net = 0
in_hunk = False
for line in out.splitlines():
    if line.startswith("\x00"):
        if when and net > 0:
            print(when)
            break
        parts = line[1:].split()
        when = parts[1] if len(parts) == 2 else None
        net = 0
        in_hunk = False
    elif line.startswith("@@"):
        # Only count between hunk headers. Skipping every line that starts with
        # +++ or --- also swallowed real content beginning "++" or "--".
        in_hunk = True
    elif line.startswith("diff --git") or line.startswith("index "):
        in_hunk = False
    elif in_hunk and line.startswith("+"):
        net += line.count(marker)
    elif in_hunk and line.startswith("-"):
        net -= line.count(marker)
else:
    if when and net > 0:
        print(when)
WATERMARK
)
  PYRC=$?
  if [ "$PYRC" -ne 0 ]; then
    msg="python3 failed while working out the watermark (exit $PYRC). This is not a MARKER problem. What it said: $(tr '\n' ' ' < "$PYERR" | cut -c1-200)"
    echo "[$DAY] $msg" >> "$LOG"
    echo "$msg" >&2
    exit 1
  fi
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
SEEN=""
while IFS= read -r d; do
  [ -n "$d" ] || continue
  # --show-toplevel, not --git-dir: --git-dir succeeds anywhere INSIDE a repo, so a
  # plain folder sitting inside one was reported as a project of its own.
  top=$(git -C "$d" rev-parse --show-toplevel 2>/dev/null) || continue
  [ "$(cd "$d" && pwd -P)" = "$(cd "$top" && pwd -P)" ] || continue

  # A git worktree shares its parent's object database, so --all in both would
  # list the same commits twice and double the count. Identify each repo by the
  # store it reads, and take only the first folder that points at a given one.
  key=$(cd "$d" && cd "$(git rev-parse --git-common-dir)" 2>/dev/null && pwd -P)

  # Prefer the MAIN worktree's folder over a linked one, so the heading carries the
  # project name rather than whichever scratch worktree the glob reached first.
  main_top=$(dirname "$key")
  if [ -d "$main_top" ] && [ "$(cd "$d" && pwd -P)" != "$main_top" ]; then
    case "$SEEN" in
      *"|$key|"*) ;;
      *) [ -d "$main_top/.git" ] && d="$main_top" ;;
    esac
  fi
  case "$SEEN" in
    *"|$key|"*) continue ;;
  esac
  SEEN="$SEEN|$key|"

  # Skip the publish repo itself. --since is inclusive, so its own publish commit
  # comes back listed as work you have not written up.
  [ "$key" = "$PUB_KEY" ] && continue

  REPOS=$((REPOS + 1))
  # --branches, not --all. Work committed on a branch you are not standing on is
  # otherwise invisible, but --all also walks refs/stash (two commits per stash,
  # both dated now) and refs/remotes (other people's commits, pulled in by any
  # fetch). --branches is your own local branches and nothing else.
  # --since filters on committer date, so %cd is the date that matches the window.
  all=$(git -C "$d" log --branches --since="$SINCE" --pretty=format:"  %cd  %s" --date=short 2>/dev/null)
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
done <<WATCHLIST
$(WATCH_SAFE)
WATCHLIST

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
SEEN_U=""
while IFS= read -r d; do
  [ -n "$d" ] || continue
  topu=$(git -C "$d" rev-parse --show-toplevel 2>/dev/null) || continue
  [ "$(cd "$d" && pwd -P)" = "$(cd "$topu" && pwd -P)" ] || continue
  # A worktree has its own working files, so unlike the commit sweep above it is
  # worth reporting separately. Only skip an exact repeat of the same folder.
  keyu=$(cd "$d" && pwd -P)
  case "$SEEN_U" in
    *"|$keyu|"*) continue ;;
  esac
  SEEN_U="$SEEN_U|$keyu|"
  st=$(git -C "$d" status --porcelain 2>/dev/null | head -4)
  [ -n "$st" ] && UNCOMMITTED="${UNCOMMITTED}  $(basename "$d"):
$(printf '%s' "$st" | sed 's/^/    /')
"
done <<WATCHLIST
$(WATCH_SAFE)
WATCHLIST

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
