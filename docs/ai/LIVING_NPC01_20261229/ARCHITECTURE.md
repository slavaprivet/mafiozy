# Living medieval world — first NPC, 29 December 2026

30December late update: first open now prepares the current system prefix using
the same bounded asynchronous connection and at most one generated token. Its
diagnostic greeting/result never enter visible chat or transient memory. A real
message cancels preparation before starting; preparation cannot displace normal
requests. Close/tree exit cancel both kinds; no extra worker/slot/queue. This
moves work into typing time and is not an instant cold-start guarantee. Exact
mixed early-send/reopen/live evidence and limitations: PREFILL_REVIEW01.md.
User explicitly requests stage1 only and disables DeepSeek until further notice.

Status: implementation in progress; no runtime acceptance yet.

Base: GitHub `slavaprivet/mafiozy` main `7e48bc9d6dbcc19c446ebee93c6a2f69317f57f0`.
Isolated sparse worktree: `D:/MafioziCombat31/living_npc01_20261229`.
The Desktop checkout, existing worktrees, production pointer and windows are preserved.
Ruflo/ToolSearch are absent from this session's tool inventory; use file records, as main AGENTS.md permits.

## First architecture pass: reuse

- `scripts/trade/villager60.gd` already owns a CharacterBody3D, health, work,
  wandering, hire state, interaction distance and an E interaction.
- `villager_visual60.gd` reuses hero.glb and preview_locomotion.gd. Reuse this
  character rather than building another body or animation controller.
- `squad_nav60.gd` uses native AStarGrid2D. Movement is not part of stage 1.
- Resource inventory, chest, merchant, territory and construction systems exist.
  Their presence is not proof of the planned autonomous economy.
- `scripts/net/net_session.gd` already owns ENet, roles, snapshots and events.
  Stage 1 will fail explicitly on network clients rather than independently
  generating incompatible NPC state. Two-player NPC chat is a later gate.
- No LLM client or free NPC dialogue implementation was found in the Godot
  scripts. The old villager conversation consists of fixed labels/buttons.

Minimum change: optional conversation component on ONE existing woodcutter,
enabled explicitly with `--npc-chat=1`. Keep all old behaviour without the flag.
A single shared HTTPClient service talks only to a loopback model server.
It uses asynchronous socket polling without a worker: fault 02 showed that
threaded cancellation/timeout can block waiting for a delayed response.
The component supplies a fixed identity/personality and actual current state;
the UI accepts arbitrary text and renders plain text (no model-produced markup).
One bounded in-flight request, asynchronous networking, cancel and timeout,
bounded input/history/response, no automatic retry storm, no per-frame inference.
The model has no game tools and no authority to alter state in this stage.
The UI must explain that this first stage is conversation only.

## Second architecture pass: challenge the minimum

Do not install an agent framework, database, vector store, planner, profession AI,
or a model per NPC. A small portable llama.cpp CPU server and a GGUF model are
sufficient. CPU inference initially leaves GTX 980 VRAM available for Godot.
The local API adapter uses the ordinary OpenAI chat response envelope, so model
weights/runtime can change without rewriting character logic.

Do not extend the fixed hire window with unrestricted text: its E-to-close
handler would consume typed E. Route this one character to a separate modal,
use Escape/close to dismiss, release movement/weapon controls on opening, and
restore only the previous mouse-capture state. The world keeps running.

Only completed successful pairs enter a bounded transient conversation history.
This context supports a conversation; durable episodic memory, agreements and
autonomous decisions remain stage 3. Never present these as already implemented.
Revalidate a living nearby NPC before accepting a request and before its result.
Closing/death/removal cancels requests and prevents stale result delivery.

Learn from the old city: static/unit assertions, HTTP 200 and miniature fixtures
do not establish live behaviour or FPS. Preserve a clear distinction between
automated graphical input, external UI observation and manual user acceptance.

## Required acceptance evidence

1. Import and parse through the shared scheduler using the pinned engine.
2. Genuine local model identified by source, revision, file hash and process.
3. In-game arbitrary Russian messages, repeat turns, consistent identity, actual
   state in context, responsive typing and scrolling, no E/WASD combat leakage.
4. Close/reopen, cancel, busy, unavailable server, timeout and malformed/oversize
   response paths. Any controlled test server is fault testing only, not an LLM.
5. Multi-minute live scene observation while repeated inference runs: frames,
   response latency, model/game working set, errors and stalls. Compare idle and
   inference in the same scene; report CPU inference contention honestly.
6. Launch instructions, actual test duration and outcomes, raw failures retained.

Hardware observed: Windows 10, Intel i9-10900F (10 cores/20 threads), 16 GiB RAM,
GTX 980 (4 GiB). No Ollama/LM Studio command or model-server listener discovered.
User explicitly authorized installing a local engine and small model.

## Morning implementation update, 30 December 2026

The transport now polls HTTPClient and decodes bounded SSE incrementally. Byte
buffers retain incomplete UTF-8 lines; at most two 4 KiB reads run per frame.
First-token latency and full response latency are measured separately. Protocol
fault fixtures are explicitly synthetic and never establish NPC intelligence.

The verified runtime is Qwen3-4B-Instruct-2507 Q4_K_M on llama.cpp CPU; hashes
and source revisions are in the external runtime installation receipt. One
shared slot and bounded context remain in place. Removing a redundant trailing
system message preserved cache prefixes between turns. Two 300-second actual
scene runs recorded median full-response times of 14.3135 and 4.4945 seconds;
prompt wording/cache warmth differed, so this is observational, not an isolated
benchmark. Neither run establishes semantic acceptance or overall game FPS.

Portraits duplicate only the interlocutor's actual visual subtree, sharing mesh
and material resources, without copied scripts or gameplay nodes. A one-shot
192-square viewport renders the head. Dark and parchment themes remain switchable.

Current acceptance blocker: unsupported places, possessions and hearsay, plus
occasional speaker confusion. GROUNDING01/02 retain genuine failing responses.
The second diagnostic's fresh greeting is a labelled synthetic input fixture,
not an actual played exchange. No generated reply is replaced by a canned one.
The tested alternative prompts are not integrated merely because some answers
improved. The stage and full sandbox remain unfinished.

## Evening runtime and transient-context candidate

Qwen3.5-4B Q4_K_M was fully hash verified and loaded on the pinned llama.cpp
runtime. CPU4 and Vulkan12/24 diagnostics were followed by actual300s castle
observations. Vulkan24 fits the sampled GTX980 workload and substantially
improves decode throughput; cache warmth/text length confound overall latency
comparisons. Modern names are more consistent in sampled conversations, but
unsupported property/money/craft claims remain. See MODERN_REVIEW01.md for raw
conditions and failures. No general FPS or semantic acceptance.

A source candidate now retains four to six successful transient pairs, evicting
in batches back to four, subject to the same3000-character cap. Six pairs plus
system/current-user fit the existing14-message service bound. The intent is to
reuse the prefix on more turns without shrinking the previous four-pair window.
It is not durable memory. Genuine24-turn headless evidence supports the bounded
request shape; actual GUI/lifecycle validation is still in progress. Consult
HISTORY_BATCH_REVIEW01.md and the latest handoff before treating it as verified.

The batched-context candidate subsequently completed300s actual GUI,300s native
lifecycle and genuine long-input boundary checks:45/35/26 checks respectively,
stderr0, selected game source stable. It is retained for these functional bounds;
broader NPC semantic acceptance is still absent. The English-template diagnostic
was also rejected and did not change the played NPC's Russian system prompt.
