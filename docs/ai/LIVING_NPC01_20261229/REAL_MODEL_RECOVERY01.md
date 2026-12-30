# Actual model interruption and recovery — raw failure and completed replay

Real castle, native Godot InputEvents, real streaming4B inference. Controller
waits for actual partial text while the request is pending, rechecks native
exact owned model PID/path/creation/model/profile, stops ONLY that process and
uses the normal pinned launcher to restore modern4B Vulkan24/CPU4/batch128.
No protocol/model emulator, injected health or paused enemies. This is automated
graphical/process testing, not external human/manual acceptance.

First real_model_recovery_ui01:300.080874s observation/336.151802s child,14 checks,
one FAIL (actual_model_restarted_ready), stderr0. Old PID15536 really stopped;
actual server restarted healthy at PID4636, but the launcher's new-start success
path did not explicitly exit0. Its caller tested LASTEXITCODE and reported wrapper
failure, so no successful-ready marker was produced. Independent actual-state
proof ACTUALLY_RESTORED01.json confirms healthy4B and unchanged active receipt.
This remains a FAILED test with zero completed post-recovery replies, not passed
by relabeling it. Failed launcher source/controller and raw receipts retained.

Fix: explicit exit0 on successful new-start path, consistent with existing reuse/
StopOnly exits. This also fixes callers such as open_npc_chat01 that check the
wrapper result after a cold start. No game/transport/prompt/sampler changes.

Replay real_model_recovery_ui02:300.159131s observation/331.603016s child,
**17 checks PASS**, stderr0,14 selected game/fixture source pins stable. Actual
partial stream interrupted by stopping PID4636; incomplete text not committed,
original input preserved, error visible, entry/send usable. Draft typed during
outage survived. Actual healthy new PID11388 verified at22:01:16.4243887Z,
normal active receipt unchanged, same shared in-game service. Real answer after
recovery and native Escape/E reopen succeeded; successful history retained.
Stop-to-confirmed-ready18.952835s, including file/runtime verification and startup.
No claim that arbitrary model recovery always completes in that time.

The one completed post-recovery answer took10466ms/first8599ms, cached0,
470 prompt/29 generated tokens. It correctly named Miroslav/woodcutter but added
the nonsensical unsupported claim about sitting on a tree. Original model text
remains in OBSERVATION.json and recovered.png: functional delivery is NOT semantic
acceptance. Broader4B factual/language limitations remain.

Resources: first33 samples min free RAM3712800KiB/GPU peak3485MiB; replay37 samples
min3544292KiB/peak3462MiB. First sampler started after initial stop; replay sampler
covers setup/restart/full observation. Real9B download/hash ran concurrently;
not a clean FPS benchmark. World combat continued after dialogue checks; no safe
clearing/survival guarantee. Actual screenshots of error and recovered UI viewed.

All GUI/controller/monitor jobs are terminal/collected. Current actual4B record
is PID11388, created22:01:12.1888476Z; revalidate before future actions. Old15536
and4636 are dead and must never be treated as live.9B download37969 separately
completed exit0 with full pinned SHA/license receipt while this replay ran;
INSTALL_LARGER_COMPLETE01.json and HEADER_9B_FULL01.json retain proof. Full header
matches earlier partial header.9B has not been loaded or accepted yet.
