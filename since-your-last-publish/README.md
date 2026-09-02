# since-your-last-publish

A nightly check that shows you the work you have done and not written up yet.

Most reminders run on a clock. Every night they look at that day, tell you about
it, and forget. Miss three nights and those three days are gone. This one counts
from the last time you published, so go quiet for a fortnight and night fifteen
hands you the whole fortnight.

For anyone keeping a record that runs behind the work: a changelog, a blog, a
portfolio, a build ledger, a newsletter.

**You need:** a Mac, plus `git` and `python3`. Both ship with the Command Line
Tools, and the first run pops the installer if you have never used them. Your
work needs to be in git repos.

## Set it up

Edit the CONFIG block at the top of `since-your-last-publish.sh`. Every line is
explained in the file. The two that matter:

```
PUBLISH_REPO="$HOME/Desktop/build-log"     # the repo you publish FROM
WATCH_DIRS=( "$HOME"/Projects/*/ )         # where your work lives
```

That glob looks one level down, so it finds `Projects/mysite` and misses
`Projects/clients/mysite`. Add a line for anything nested.

Run it once. It prints what it found and where it wrote it, or says there is
nothing new:

```
bash since-your-last-publish.sh
```

## Run it every night

```
bash schedule-it.sh              schedule it for 8pm
bash schedule-it.sh 7            or any hour you like
bash schedule-it.sh --test       fire it once, right now
bash schedule-it.sh --off        remove the schedule
```

It writes the launchd job, checks it, loads it, and tells you it loaded.
Whatever the job prints lands in `~/Library/Logs/com.toolbox.writeup-nudge.log`,
so `--test` gives you something to read rather than a guess.

## The MARKER setting

Make your watermark "my last commit" and a typo fix pushed at midnight resets the
window. The next night reports nothing while a full day of real work sits
unrecorded. The job runs, the log says all clear, and you believe it.

MARKER lets you say what a real publish looks like. Give it a snippet that
appears once per entry in your published file. A commit then counts as a
watermark only if it increased how many times that snippet appears:

```
MARKER_FILE="index.html"
MARKER='<div class="entry">'
```

Tested on a repo with an entry published on the 20th, work on the 22nd and the
25th, and a typo fix on the 26th. Without MARKER it found nothing. With MARKER it
found both working days. Leave MARKER empty for the simple behaviour.

## What it will not do

- **It never touches your published file and it never pushes.** It writes a list
  and stops.
- **It creates one folder,** `_writeup-nudge` inside your publish repo, and puts
  a `.gitignore` in there so your notes stay off your site. It only ever writes
  that `.gitignore` into a folder it created itself, never into one already
  there. The name avoids `_drafts` on purpose, because Jekyll and others reserve
  it and your real drafts must not be hidden from git.
- **It only sees git.** It reads your local branches, not only the one you are
  standing on. Stashes and anything fetched from someone else stay out of it.
  Uncommitted work shows up in the list without counting toward it, on the days
  there are new commits to report.
- **It lists twelve commits per repo,** then says how many more there were. The
  count in the heading is always the true one.
- **Your Mac has to be awake at the scheduled time.** launchd runs a job it
  missed to sleep once the machine wakes, and the window stays open either way.
- **The notification depends on your settings.** The list and the log are always
  written. Whether a banner appears is between you and Notification Centre.

## If it goes quiet and you think it should not have

Once it can find your publish repo, every run writes a line to its own log. Read
it, using your own `PUBLISH_REPO` path:

```
cat ~/Desktop/build-log/_writeup-nudge/run.log
```

A misconfigured MARKER, a MARKER_FILE that is not in the repo, a watch list
matching no repo, and a python3 that will not run each say so by name.

If that file does not exist at all, the script stopped before it could make one.
That happens when it cannot find `PUBLISH_REPO`. On a schedule, the error lands
here instead:

```
cat ~/Library/Logs/com.toolbox.writeup-nudge.log
```

## Undo

```
bash schedule-it.sh --off
```

Then delete the `_writeup-nudge` folder if you want the lists gone.

---

By Nicola Harvey. This is the shareable version of a job I run on my own machine
every night. The traps above are ones that version hit, and this one has been
through three rounds of review since, so the fixes are newer than the story.
