# Local stage 1 checkpoint — not acceptance

This checkpoint preserves the opt-in single-NPC prototype on the isolated
`codex/living-npc-chat01-20261229` branch. It does not publish or change production.
The full roadmap is retained in USER_VISION_RU.txt; only stage 1 is implemented.

Implemented: genuine local-model SSE chat, bounded context and transport,
cancellation and damage interruption, dark/parchment themes, a portrait rendered
from the actual NPC visual subtree, and native input isolation. The existing
woodcutter, inventory, health and combat systems remain authoritative. Dialogue
does not execute promises, assign jobs or transfer property. Conversation history
is transient, not durable memory. The adapter has no canned model-answer fallback.

Functional evidence and limitations are detailed in ARCHITECTURE.md,
EXTERNAL_WINDOWS01.md, INPUT_AND_BACKEND_REVIEW01.md and MODEL_REVIEW_20261230.md.
Raw run directories remain on disk beside these documents, including failures.
The arrow-specific horse API correction is a separately reproduced legacy bug;
its focused graphical checks passed. Sword and player movement code is unchanged.

Stage 1 is **not semantically accepted**. Current and rejected candidate models
have invented facts or accepted role changes in genuine game conversations.
HTTP success, ten completed replies and passing UI checks do not establish NPC
intelligence. Overall game FPS and multiplayer chat are not accepted.

At this checkpoint the verified Qwen3 4B CPU profile remains active. Qwen3.5 4B
is still downloading as a staged candidate. A completed hash-verified download,
successful load and actual repeated dialogue are required before selecting it.
See HANDOFF_EVENING_20261230.md for continuation; all PIDs require fresh inventory.

Installer retry tests use a small local HTTP fixture, not a language model:
truncated transfer resumes exactly, invalid/ignored ranges preserve prior bytes,
and a bad hash is never promoted. This does not prove remote availability.
