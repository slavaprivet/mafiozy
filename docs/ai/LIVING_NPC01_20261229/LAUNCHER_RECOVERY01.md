# Local-model launcher recovery — 30 December2026,23:58 local

Fixed a stage1 recovery defect without stopping the working4B model. Previously
the launcher called /health before deciding whether explicit -StopOnly/-Restart
could stop the exact recorded owned process. HTTP503 or an unresponsive health
endpoint prevented that recovery path. Native ownership must not depend on HTTP
readiness. Baseline source and failure remain in launcher_recovery_old01/START_OLD.ps1
and launcher_recovery_old02/unhealthy_stop/REPORT.json (passed=false, exit1,
real503 response, health_calls1/stop_calls0).

Now the launcher first requires one unambiguous listener and the recorded exact
PID, executable, creation time and model command line. Normal matching reuse
still requires health ok. Explicit stop/restart of that owned process does not
require a health response. Foreign/stale/ambiguous ownership is rejected before
any stop. Existing pinned-file verification and startup behavior remain.

## Evidence and limits

test_npc_launcher_recovery01.ps1 uses real expendable Python HTTP processes on
ephemeral127.0.0.1 ports. It redirects the launcher's listener lookup and /health
URI to those fixture ports. Native CIM/Get-Process identity and Stop-Process are
real; an extra stop guard permits ONLY the exact fixture Python PID/start time.
Fixture has no chat/completion endpoint and never emulates neural-network text.
This is process-control integration evidence, not inference/gameplay evidence.

launcher_recovery_fixed02/REPORT.json:9 cases PASS, shell exit0:
- healthy normal reuse: one actual health request, no stop;
- unhealthy normal reuse:503 exposed, no automatic stop/restart;
- unhealthy explicit StopOnly: real fixture stopped, zero health requests;
- unhealthy Restart: reaches authorized stop branch without health dependency;
  stop intercepted BEFORE actual replacement startup, so not an end-to-end
  llama-server restart acceptance;
- bad recorded PID/start time/model, foreign executable and multiple listeners:
  all rejected with zero stops.

Final harness reports failures with nonzero exit even in single-case mode.
Earlier fixed01 eight-case receipts are historical; fixed02 adds unhealthy normal
reuse and explicit harness/source hashes. All nine final reports match current
launcher/harness hashes. Fresh native inventory23:58: zero fixture processes
remain; only disposable owned fixture children were cleaned up.

LAUNCHER_REAL_REUSE01.json independently verifies normal startup against the
actual4B service: same PID15536/creation/executable and unchanged active receipt/
SERVER.json hashes, health ok, actual /props Qwen3.5-4B model path. No real-model
StopOnly/Restart invoked, no promotion or second model. Game source unchanged;
earlier actual GUI lifecycle/latency evidence still applies to that same code.

Current launcher SHA25692e833f13a3044cca41ce4011d958353a67c87a1be368e49a3b30d80ded1b4f1;
final harness SHA256a4f4109cd00e764b12c8fb1cebb08a54861bfcc98bad801e35755dd7eeff636f.
Full neural-model failure/reload under real memory pressure remains a separate
future trial; do not call the intercepted restart a successful real-model reload.
No DeepSeek calls or later-stage work.9B still downloading, not selected/verified.
