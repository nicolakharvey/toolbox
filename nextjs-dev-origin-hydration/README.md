# The dev page that returns 200 and is dead

A Next.js dev server answers on both localhost and 127.0.0.1, and on one of
them your app is a corpse that looks alive. Every route returns 200, the HTML
is complete, the styles paint. Nothing hydrates. Buttons do nothing, effects
never run, and automated checks pass because status codes and screenshots
cannot tell a rendered page from a living one.

The cause: newer Next dev builds treat the host you did not start it with as a
disallowed dev origin (`allowedDevOrigins`), and refuse the client
assets that bring the page to life. The one visible symptom is an HMR
websocket handshake failure in the console, which reads like harmless dev
noise.

The fixes, cheapest first:
1. Test against the same hostname the dev server considers its own, usually
   http://localhost:PORT.
2. Or add the other host in next.config: `allowedDevOrigins: ['127.0.0.1']`.

The transferable rule: a 200 plus a screenshot proves a page renders, never
that it works. Every browser check on a client-side app needs one interaction
assertion, a click that visibly changes state, or you are testing a painting.
