# Team access to an app that never leaves your machine

You built something useful on your own computer. Someone on your team needs to use it.
Every obvious option costs you something: a server means you now run a server, a shared
login hands one person everything, a copy means two versions by that afternoon, and screen
sharing makes you the bottleneck.

What you want is narrower. One person, signing in as themselves, reaching one part of one
thing, with you able to change your mind later.

## The shape

1. **A tunnel out of your machine.** An outbound connection to an edge network that then
   answers requests for you. Nothing is hosted and no port is opened to the internet.
2. **A subdomain on a domain you own.** One per tool or brand, so each has a real front door.
3. **A login per person at that door.** Their own email, never a shared account.
4. **Scoped to the part they need.** One area rather than the whole thing.
5. **Admin stays with you.** Add, narrow or remove someone at the door, with no rebuild.

## What it gives you

The app runs where you built it and the files never move. Everyone is on one running
version. Nothing drifts. Access stays a decision you keep making, because taking it back
is a change at the front rather than a rebuild. All anyone needs is a browser and a login.

## What it does not do

- **Your machine has to be awake.** If it sleeps, the app is down for everyone. This is the
  real cost of the pattern and the first thing to weigh.
- **It is one computer,** so a single point of failure with your name on it.
- **The door is not the room.** Access control decides who gets in. Past that, the scoping
  is the part doing the work.
- **It is not a backup.** That is a separate job and it still needs doing.
- **An afternoon to set up,** then minutes per person.

## Is it for you yet

Worth it when you have built something more than one person needs and you want to hand over
a part rather than the whole. If you are not sure you need it, you do not, and setting it up
early makes it no cheaper.

## Read the full page

`pattern.html`, the same content laid out for reading. Open it in any browser.

---

This is the pattern, not a recipe. It is deliberately vendor-neutral and carries no
configuration, so you can decide whether the shape fits before anyone spends a day on it.

By Nicola Harvey. Written from a setup I run, so the limits above are the ones I have found
rather than the ones a vendor lists.
