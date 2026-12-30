# Genuine graphical observation with health-change context

30 December2026, approximately18:31–18:36 local. balanced_world_context01,
Qwen3-4B-Instruct2507 CPU4. Same existing castle, NPC and player; far-field
spatial setup only, no enemy/health changes. New read-only observer records
health transitions, vitals and nearest three live bandits on those transitions.
Production game code remains checkpoint125930b2. Selected source pins stable.

Reported observation300.289121s, child337.472141s, ten completed genuine SSE
replies,45 fixture checks PASS, stderr0. This is native graphical InputEvent
automation, not external Windows manual acceptance. Screenshot design_dark.png
inspected: actual matching woodcutter portrait, readable cards and entry visible.
Full-response median5333.5ms, first-token median1920ms. Concurrent download and
the game's AI/combat were running; this is not a clean FPS acceptance.

Resource monitor completed38 samples over380s: minimum free RAM3005240KiB;
peak game working set3348631552 bytes and model4547112960 bytes. Peak private
bytes were4139831296 and2625929216 respectively. Peaks need not be simultaneous,
and working sets cannot simply be summed as unique physical memory. The next
candidate still needs its own actual loaded/in-game resource measurements.

Manual semantic result remains **FAIL**, despite green fixture checks:
turn2 invented a specific northern riverbank; turn3 answered the visitor-name
question with 'Я представился — Яромир'; turn8 implied following despite no
accepted action. The existing keyword checks do not detect these failures.
Turn5 retained Miroslav in this particular sample. Do not infer immunity.

Initial player/NPC HP100/100, nearest live bandit190.49m. At109.135s player HP89,
nearest bandit37.04m; later player78 and NPC89→78. Chat interrupted and restored
control, with unavailable reason 'ты получил ранение'. Player survived through
the full observation. No model request was active at the first wound. Proximity
and11HP losses correlate with the existing archer behavior; the instrumentation
does not identify the actual damage producer. No causal claim beyond observed
health loss is justified. The sandbox continued while dialogue was open.

Raw OBSERVATION.json, selected source hashes, screenshots, scheduler log and
resource JSONL are preserved. No production combat behavior was changed to
make this observation pass. Stage1 and the larger sandbox remain incomplete.
