# codex-retrust

Codex skips untrusted hooks silently. Trust is a hash of each hook definition
stored in `~/.codex/config.toml`, so any edit to `~/.codex/hooks.json` disables
your hooks with no error anywhere.

This script asks Codex itself for every hook's current hash (`codex app-server`
RPC, the same door the TUI uses) and writes trust back with `config/batchWrite`.

    codex-retrust           # re-trust everything currently defined
    codex-retrust --check   # report only; exit 1 if anything is untrusted

Run it after any edit to hooks.json, yours or an installer's.

<!-- vale off -->
Two gotchas learned building it: the stored hash is not a sha256 of the file
(read it from the `hooks/list` RPC, never compute it), and every
`config/batchWrite` edit needs `"mergeStrategy": "replace"` or the call is
rejected with -32600.
<!-- vale on -->
