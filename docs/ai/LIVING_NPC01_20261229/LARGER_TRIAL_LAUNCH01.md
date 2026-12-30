# Explicit9B trial launcher — guards verified, real9B load still pending

31December2026. start_npc_model01.ps1 now supports larger only with an explicit
-TrialLarger flag, explicit CPU/Vulkan backend and explicit GPU count for Vulkan.
Initial cap12, context4096, one slot, CPU4/batch6 default and batch64/ubatch64.
Do not inherit4B's GPU24. Header/source rationale: GPU_HEADER_REVIEW01.md.

Before any listener lookup/stop/start, a trial requires INSTALL_larger.json with
variant larger, complete correctly named5627044256-byte model and one model pin
matching cd76ec205963b3b33350093e6904d9de16c4e666fd104e1f632d25c7f15f2a13.
The existing hash loop then checks actual files against those pins, plus pinned
CPU/Vulkan runtime. A partial GGUF or missing/incorrect receipt cannot be loaded.
Larger receipt selected as normal current profile is also rejected.

Both ready-reuse and new-start paths skip promotion for TrialLarger:
INSTALL_RECEIPT.json remains the tested4B selection. SERVER.json records actual
trial ownership/configuration before readiness, with trial_larger=true; it is
not proof that9B is ready or accepted. Trial reuse also checks batch64/ubatch64,
context4096/one slot. Never retry startup solely because a readiness wait expired:
inspect the specific process/listener/health first and preserve exact ownership.

## Actual checks completed

- larger_trial_guards01/REPORT.json:11 rejection cases PASS, zero unexpected
  listener/start/stop operations. Isolated synthetic receipt roots, including
  a tiny file named as GGUF; no simulated inference or valid9B startup. Guards
  tested: missing flag/variant/backend/GPU count, unproved GPU24, invalid CPU
  offload, missing receipts, wrong receipt variant, partial file, larger-as-normal.
- launcher_trial_recovery01/REPORT.json:9 real expendable HTTP/native-process
  control cases PASS, same source hash as above. Listener/health routing is
  redirected to fixture-only ephemeral ports; Restart intercepted before actual
  replacement startup. Scope/limits described in LAUNCHER_RECOVERY01.md.
- LARGER_TRIAL_REAL_PRESERVE01.json: actual normal4B readiness/reuse passed,
  PID15536/creation and active receipt/SERVER.json hashes unchanged, health ok,
  actual /props points to Qwen3.5-4B. No real-model stop or9B activation.

No game/prompt/sampler changes. Guard success does NOT establish9B memory fit,
startup compatibility, quality, latency or actual rollback after9B loading. Those
are next actual trials after the single downloader completes and full hash passes.

## Next authorized trial, only after complete verified installation

Fresh scheduler idle/process inventory and exact current owned4B identity first.
Only one model loaded at once; no concurrent graphical/model jobs. Then:

```powershell
& 'D:/MafioziCombat31/living_npc01_20261229/tools/godot/start_npc_model01.ps1' -ModelVariant larger -TrialLarger -Backend vulkan -GpuLayers 12 -Threads 4 -Restart
```

Verify actual PID/start/path, /health, /props loaded model, command flags, GPU/RAM
and preserved active4B receipt. Do not start the castle if actual memory leaves
insufficient headroom. Run frozen observed-state corpus first; only if promising
and resources fit run the300s actual graphical test per MODEL_COMPARISON01.md.
Use scheduler directly for9B GUI trials: normal open_npc_chat01 still chooses
the tested current4B receipt and will refuse a different running model.

Explicit rollback profile after inspecting the exact owned trial process:

```powershell
& 'D:/MafioziCombat31/living_npc01_20261229/tools/godot/start_npc_model01.ps1' -ModelVariant modern -Backend vulkan -GpuLayers 24 -Threads 4 -Restart
```

This must be verified when actually used. Do not claim the command has restored
4B after9B until the actual trial/rollback has occurred. No promotion of9B as the
normal profile until real resource/semantic/game evidence justifies that change.
Current9B file is still incomplete; no DeepSeek calls or later-stage work.
