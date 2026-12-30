# Candidate comparison conditions, not acceptance

Pinned Qwen3.5-4B Q4_K_M is still a staged download. Do not select it based on
model-card benchmarks or a health response. Full SHA and receipt, actual process
identity, loaded-model path, genuine responses and in-game resources are gates.

Production prompt and sampler remain unchanged. First use the same production
SSE adapter for three fresh eight-turn conversations with a unique result path:
probe_npc_conversations01.gd --conversations-out=<new absolute JSON>.
Baseline BALANCED_CONVERSATIONS01.json contains all24 real prior replies.
Review names/pronouns, hard identity challenges, unknown money/property/lodging,
payment/action claims, actual current state and ordinary woodcraft questions.
Do not infer semantic acceptance from HTTP success or substring matches.

Then compare current and explicit modern_card settings using
probe_npc_sampling01.gd --modern-card-sampler --sampling-out=<new absolute JSON>.
The recommended nonthinking general profile is temperature.7/top_p.8/top_k20/
min_p0/presence1.5/repetition1. The existing server default repetition penalty
must be checked before interpreting this as an exact card comparison.
Explicitly request repeat_penalty1 in the diagnostic for exactness.
The model card warns that larger presence penalties can mix languages or reduce
quality; repeating an NPC name is legitimate, so this setting is an experiment.
[Primary pinned model card](https://huggingface.co/Qwen/Qwen3.5-4B/blob/851bf6e806efd8d0a36b00ddf55e13ccb7b8cd0a/README.md).

Use enable_thinking:false via chat_template_kwargs; do not rely on /nothink.
Keep output128 and context4096 for the initial comparison to preserve conditions.
The card's very large output recommendations target other tasks; changing the
NPC output limit would confound this bounded short-dialogue comparison.

After semantic improvement, repeat actual castle GUI300s or longer through the
scheduler, native text input, themes/portrait, streaming/scroll, cancel/close/
damage paths, selected source stability and independent memory sampling. Game
AI remains active. Distinguish frame timings from accepted whole-game FPS.
Preserve failures and revert to a verified prior profile if the candidate is
worse, without claiming the prior profile has become semantically accepted.
