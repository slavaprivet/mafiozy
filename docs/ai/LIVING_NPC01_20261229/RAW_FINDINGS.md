# In-progress observations and raw failures

- Baseline import 01 hit the 180-second watchdog mid-import. Not accepted.
- Import complete 02, with a 600-second cap and explicit --quit, completed in
  76.84 seconds after its queue wait, stderr 0. No user process was stopped.
- Parse-only child exited before scheduler registration; scheduler rejected
  ownership registration. Empty stderr is not a successful scheduler receipt.
- Initial genuine-service smoke, before installing a model, returned an explicit
  unavailable-model failure after 30.006 seconds, with 4,635 process frames.
  This is evidence for an error path, not genuine inference.
- Live 01 rejected missing imported urban assets following incomplete import.
  No NPC interaction acceptance; raw failure retained.
- Live 02 opens actual castle.tscn and the real woodcutter dialogue via native E
  InputEvents. Captured viewport screenshot inspected. External Windows helper
  initialization failed repeatedly (node_repl and cua_repl: failed to write
  kernel assets, path not found); no external/manual acceptance claimed.
- Fault 01 had a test-script type-inference parse error, corrected in test only.
- Fault 02 exposed a real HTTPRequest problem: use_threads=true with 1-second
  timeout took 8.007 seconds against an 8-second delayed server. Only 140 engine
  frames progressed over that case. The next cancellation case received an
  immediate timeout rather than cancellation. Overall FAIL, not 8/9 acceptance.
  Also JSON.parse_string logged errors for deliberately malformed responses.
  Next correction: asynchronous non-threaded HTTPRequest on numeric loopback,
  and JSON.new().parse() for quiet, explicit malformed-response handling.
- DeepSeek consultation through the prescribed protected client failed. No
  response received, no credentials inspected or copied. Do not claim review.

User reinforced that the final product is a complete in-game sandbox where
local AI affects actual characters/events through engine-validated mechanics.
The current stage remains dialogue; do not confuse text promises with actions.
