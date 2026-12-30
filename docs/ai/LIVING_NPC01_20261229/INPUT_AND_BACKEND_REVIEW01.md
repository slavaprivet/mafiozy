# Input routing and local runtime review, 30 December 2026

Stage1 is still semantically unaccepted. No world actions, durable memory or
later sandbox stage was introduced.

## Physical keyboard routing

Actual castle fixture equips the existing real sword via its native armory API,
then injects keycode + physical_keycode + Unicode together into the actual chat
Window. Q/G/1/7/W/A/S/D/E/B/X/Space enter text. No arsenal, equipment/ownership,
grip or player-position change occurs, and E leaves the conversation open.
After closing, the same native Q opens the arsenal and G releases the armory's
actual sword into a RigidBody3D with ownership removed. These are native Godot
events, not external Windows manual input or an inference quality test.

`physical_keys01` retained FAIL: the first positive-control assertion incorrectly
looked at the standalone prototype's _sword_grounded flag. The actual rack-owned
item uses castle_armory_storage's carried/fallen ledger and physical body.
Changed only the diagnostic to measure that owner/body, not the weapon code.
`physical_keys02`: all15 checks PASS, 30.28s observation /61.30s engine lifetime,
stderr0. Real sword/weapon algorithms remain unchanged.

## CPU profile comparison

CPU_THREADS4_01 and CPU_THREADS6_01 each contain12 genuine responses with exact
matching requests/seeds. Batch threads6 and model/context are unchanged. Median
decode throughput9.69→10.65 tokens/s (+9.95%); full-response medians3.8745→3.623s.
Only5 of12 output strings matched exactly, so fixed seeds did not remove all
numerical variability. Cache warmness also differs. These are headless inference
diagnostics, not game FPS or semantic acceptance.

`cpu6_live01`: 300.18s observation, nine completed replies. Request10 cancelled
at100.769s engine time when actual player health decreased. No engine errors,
stderr0; fixture overall FAIL due to missing tenth success. Preserve it as such.
The legacy ten_genuine_turns counter checked only attempted-array size; updated
that assertion for future runs to also require all responses successful. Old raw
receipts are not rewritten.

## Vulkan trial

Observed GTX980 driver560.94, 4096MiB VRAM; a sample during the CPU game used
about1203MiB. Staged official llama.cpp b13368 Windows Vulkan archive30696248
bytes, SHA25677549767d85ad0fa04d8c5823394baad7b24ee032e2f444b065c65d51e125a07.
Dedicated D:/KnightLocalAI/llama-b13368-vulkan, all53 extracted files hashed.
Device enumeration detected Vulkan0 NVIDIA GeForce GTX980. No drivers or OS
settings were changed.

Launcher now selects a pinned backend, validates the extracted Vulkan files,
records actual created-process ownership before startup waiting, and validates
the ready listener PID. Existing CPU reuse passed without replacing PID10532.
An explicit owned-only restart selected Vulkan12 layers /CPU4 threads, PID22072
on30December12:37:43 local. Revalidate current SERVER.json and live inventory;
this historical PID is not authority for later stopping. CPU launcher checkpoint
is retained next to this report. Vulkan→CPU rollback subsequently passed, returning
to the pinned Qwen model on CPU4 (historical PID14912, loaded path corroborated
via /props). Then the verified Russian candidate started on the same CPU4/batch6
profile (historical PID22484) and its /props path matched the pinned candidate.
No simultaneous model processes were started.

VULKAN12_PROBE01:12 genuine headless responses, no transport/engine errors.
Median decode12.21 tokens/s (+25.95% against CPU4), but full-response median3.854s
is essentially unchanged from CPU4 due to prefill and varying response length.
No broad speed-up claim. Game+model VRAM sample2479MiB, free physical RAM sample
about3.9GiB. `vulkan12_live01` subsequently completed300.36s, no engine errors,
stderr0, selected source pins stable. Nine replies completed; actual world damage
closed chat before turn10, so overall fixture remains FAIL and the ten-success
assertion correctly fails. This is not broad FPS acceptance. Default runtime was
returned to CPU for the controlled Russian-model semantic comparison; GPU12 is
an optional tested experiment, not an accepted general speed upgrade.
BACKEND_COMPARISON01.json retains exact metrics.

The QVikhr candidate download session7110 completed: full2497281088 bytes and
pinned SHA256 verified; INSTALL_russian.json written. It is now the sole running
trial model, CPU4/batch6/context4096. Matched genuine semantic diagnostics are
running as russian_probe01_run. Do not equate installation/health with quality.

A fourth prescribed-client DeepSeek consultation was attempted for this backend
review and failed with its generic access/network/balance error. No response or
external review was obtained; no credentials were inspected.

The near clearing is not reliably safe: actual world damage interrupts dialogue.
A separate observe_npc_farfield01.gd fixture uses the same scene/actors farther
away, without changing health or disabling AI, for longer model conversations.
This changes spatial conditions and must not be used as a matched FPS comparison.

New observation receipts capture selected source hashes before/after plus a
runtime record. Runtime record alone is not proof: corroborate with the actual
process command, health listener, installed hashes and loaded-model properties.
