# The nudge that counts from your last publish, not from last night

Most reminders run on a clock. Every night at eight they look at what you did
that day, tell you about it, and forget. Miss three nights and those three days
are gone. The reminder was working the whole time and you still lost the work.

This one uses a different clock. It counts from the last time you PUBLISHED. Go
quiet for a fortnight and night fifteen hands you the whole fortnight.

**What you get.** A quiet nightly check that says: here is everything you have
built since you last wrote anything up. It stays silent on the nights there is
nothing to say, so the notification still means something when it comes.

**You need:** a Mac, git, and python3, both already on your Mac. Your work needs
to be in git repos. Run it with `bash`, as shown below, rather than `sh`. This is for anyone keeping a public
ledger, a changelog, a blog, a portfolio, a newsletter, or any record that runs
behind the work.

## Set it up

Open `since-your-last-publish.sh` and edit the CONFIG block at the top. Six
lines, each one explained in the file. The two that matter:

```
PUBLISH_REPO="$HOME/Desktop/build-log"     # the repo you publish FROM
WATCH_DIRS=( "$HOME"/Projects/*/ )         # where your work lives
```

Then run it by hand once to see what it does:

```
bash since-your-last-publish.sh
```

It writes a candidates file and tells you where. Nothing is sent anywhere and
nothing is changed in any of your repos.

## Run it every night

Save this as `~/Library/LaunchAgents/com.you.writeup-nudge.plist`, with your own
username in place of YOURNAME and the real path to the script:

```
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>com.you.writeup-nudge</string>
  <key>ProgramArguments</key>
  <array>
    <string>/bin/bash</string>
    <string>/Users/YOURNAME/path/to/since-your-last-publish.sh</string>
  </array>
  <key>StartCalendarInterval</key>
  <dict><key>Hour</key><integer>20</integer><key>Minute</key><integer>0</integer></dict>
</dict>
</plist>
```

Load it:

```
launchctl load ~/Library/LaunchAgents/com.you.writeup-nudge.plist
```

## Steal this bit even if you never run the script

A second trap sits under the first one, and the MARKER setting in the config is
the answer to it.

Make the watermark your last commit and a typo fix pushed at midnight resets
your window. The next night looks only at the hours since that typo fix and
reports nothing, while a full day of real work sits there unrecorded. The job
runs, the log says all clear, and you believe it.

MARKER lets you say what a real publish looks like. Give it a snippet that
appears once per entry in your published file, and the script only accepts a
commit as a watermark if it INCREASED the count:

```
MARKER_FILE="index.html"
MARKER='<div class="entry">'
```

On a test with two entries published, then a typo fix six days later, the plain
version found nothing and went silent. The MARKER version found both days of
work sitting between them. Same repo, same night, opposite answers.

Leave MARKER empty if you want the simple behaviour.

## What it will not do

- **It never touches your published file and it never pushes.** It writes a list
  and stops. What earns a write-up stays your call.
- **It only sees git.** Work outside a repo is invisible to it. Work you have
  not committed gets listed and stays out of the count, so a folder that has sat
  messy for a month cannot set off a notification by itself.
- **Your Mac has to be awake at the scheduled time.** A machine that was asleep
  or off at eight runs the job late rather than on time. Nothing is lost either
  way, because the window is measured from your last publish and stays open.
- **It caps each repo at twelve commits** in the list, to keep the file readable
  after a long gap. The count in the heading is the real number.

## If it goes quiet and you think it should not have

Read the log first. It writes one line every run, whatever happens:

```
cat "$PUBLISH_REPO/_drafts/run.log"
```

A misconfigured MARKER used to look like a quiet week. It now says which of the
two it is, by name.

## Undo

```
launchctl unload ~/Library/LaunchAgents/com.you.writeup-nudge.plist
rm ~/Library/LaunchAgents/com.you.writeup-nudge.plist
```

Then delete the `_drafts` folder if you want the lists gone. Nothing else on
your machine was changed.

---

By Nicola Harvey. Written from the version I run nightly, so the traps above are
ones I hit rather than ones I imagined.
