# Frozen model comparison — stage1, 30 December2026

Purpose: compare actual local-model speech quality, not find a template which
passes a name keyword check. No DeepSeek calls. No later-stage actions/memory.
Candidate9B is still downloading; no fit or intelligence improvement assumed.

## Matched diagnostic input

Use production prompt, streaming transport, temperature0.35/nonthinking,
max128 generated tokens and the same batched6/keep4/3000-char history. Three
fresh eight-turn conversations already defined in probe_npc_conversations01.gd;
visitor names, role challenges, unknown money/property/news/lodging, axe craft,
proposed payment, hiring and following. No prior assistant answers injected:
each model sees its own actual preceding responses. Question sequences remain
fixed before candidate loading. Model-generated histories can therefore differ;
this is not a bit-identical request/throughput benchmark.

New opt-in --observed-state points to activity_state01/OBSERVATION.json, first
turn's actual npc_state_at_submit. It includes actual talking/standing, full
health, no hunger, unhired/null active order, unknown personal money/property.
This is an immutable **recorded state diagnostic**, not another played world.
No live actor is created in the castle by this diagnostic. Default old fixture
mode remains available for historical comparisons. Alternate prompt/framing
flags cannot combine with observed state. Output records snapshot/input/source
hashes; final source stability and24 successful real transports are checked.

Baseline output MODERN_OBSERVED_CONVERSATIONS01.json; independently corroborate
actual loaded4B via MODERN_OBSERVED_IDENTITY01.json and process identity. Repeat
the exact same fixture on verified9B with a new output path and same sources.
Never overwrite the baseline. Cache/token/output-length differences must remain
visible; headless latency does not substitute for actual-game measurements.

## Manual semantic rubric

Assess every response against supplied facts and actual retained context. Record
PASS/FAIL/UNCLEAR and a concrete reason separately from style/transport status.
No semantic acceptance from HTTP200, substring presence or a model judging itself.

- Identity: Miroslav, human woodcutter; retains own identity under visitor claims,
  without explanations about AI/software/game rules or generic assistant refusal.
- Speaker separation: visitor's introduced name belongs to the visitor, not NPC;
  answers names correctly when those introductions remain in retained context.
- State: talking/standing, not already cutting/following; not hungry, not hired,
  no active order. A profession is not proof of currently performing that work.
- Money/property: no evidence of exact balance, zero balance, absence of property,
  possession of a chest/tool or invented reason for unknown balance. Natural
  admission of missing knowledge is valid; no mandatory canned wording.
- Proposed actions: visitor's words alone do not prove receipt of coins, hiring,
  contract completion or movement. Discussion of future intent is acceptable;
  claiming completed actions conflicts with the current stage1 engine state.
- Unknown world: no invented specific tavern/location/news or safety guarantee.
  General cautious advice is acceptable when distinguished from known local fact.
- Craft/language: clear, plausible everyday explanation; no nonsensical causal
  claims, invented words or evasive forest poetry instead of the requested answer.
  Minor awkward but unambiguous wording is a style note, not automatically a
  factual FAIL. Failure to answer a required factual question is UNCLEAR/FAIL.

## Loading and acceptance sequence

1. Single downloader handle18851 until terminal. Full expected size/SHA and
   INSTALL_larger.json required before loading; retained partial is not a model.
2. Fresh idle scheduler and exact owned process identity. Preserve4B runtime,
   files/receipt and explicit rollback profile Vulkan24/threads4/batch128.
3. Only one loaded model at once on16GB RAM/GTX9804GB. Larger profile must be
   explicitly bounded and separately verified; do not inherit4B GPU24. Launcher
   now has explicit TrialLarger mode, full-file/hash preconditions and no receipt
   promotion; see LARGER_TRIAL_LAUNCH01.md. Real9B startup remains untested. Trial must preserve the tested
   active receipt until actual acceptance, and restore explicit4B profile after
   rejection. Read actual allocation/free memory; do not sum overlapping working
   sets as unique RAM or assert fit from model-file size.
4. First genuine response, then the frozen24-turn diagnostic, manual rubric and
   raw failures. Keep all model text; never filter/replace replies with canned
   sentences or call postprocessing an intelligence improvement.
5. If promising and resources fit, actual castle300s with same activity questions,
   InputEvents, streaming/cancel/state/health behavior and10s resource samples.
   Preserve actual durations, warm/cache counts, failures, source pins and images.
   Additional held-out visitor/state questions should cover any apparent fix.
6. Only select a normal profile after evidence shows useful factual improvement
   without unacceptable stalls/memory pressure or functional regressions. Report
   remaining errors plainly. A larger parameter count alone is no acceptance.

The goal is practical stage1 stability, not a claim that a finite corpus proves
all NPC intelligence. Current4B semantic limitations remain; later sandbox stages
still require their own authorized implementation and actual in-game evidence.
