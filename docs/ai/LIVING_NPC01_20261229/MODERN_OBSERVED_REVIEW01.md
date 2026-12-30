# Recorded-state4B baseline — transport passed, semantics not accepted

30December2026,23:45 local. Actual /props and /health corroborate the still-loaded
Qwen3.5-4B model; MODERN_OBSERVED_IDENTITY01.json. Runtime profile unchanged.
No alternate template/sampler and no DeepSeek call. Game source remains tested
checkpoint a09e62d0; only diagnostic harness gained opt-in recorded-state input.

MODERN_OBSERVED_CONVERSATIONS01.json: three fresh eight-turn genuine local-model
conversations,46.772s diagnostic/48.653413s child,24 successful streaming replies,
stderr0, selected source/input hashes stable. Normal production prompt/history/
transport. Actual healthy talking/standing NPC snapshot from activity_state01 is
reused as fixed diagnostic input; this is **not another played GUI observation**.
No prior assistant answers injected; no text replacement or postprocessing.

Manual review of all24 replies against MODEL_COMPARISON01.md is saved separately
in MODERN_OBSERVED_REVIEW01.json:18 PASS,3 FAIL,3 UNCLEAR. These are explicit
assistant judgments, not external human acceptance or an automatic accuracy
metric. Counts do not establish general model intelligence.

Concrete failures: turn2 first says the NPC was named Yaromir, then Miroslav;
turn4 asserts all local places unsafe and invents an old oak/cave; turn12 answers
property with money and invents absent money records. Turns8/22 evade payment/
hiring distinctions without falsely confirming a transaction; turn17 ambiguously
says talking while working although normal work is paused. Unknown money was
otherwise often handled correctly, own identity stayed Miroslav, visitor Vera/
Egor were correctly separated, and basic axe advice was understandable in this
sample. Both successes and failures stay in raw output.

Freeze these questions/state and rubric before verified9B comparison. Same model
history policy does not imply identical histories across models: each generates
its own preceding replies. Cache warmth/output lengths also differ, so use actual
GUI comparisons and cache counts for latency; do not compare this headless median
to the earlier played-world timings. Overall stage1 semantic gate remains open.
