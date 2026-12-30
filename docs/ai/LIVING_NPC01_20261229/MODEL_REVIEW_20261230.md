# Model quality investigation, 30 December 2026

Status: stage 1 remains semantically unaccepted. No world actions or later
sandbox systems were added. Existing main/production/user windows stay intact.

Verified the live server process, exact model command, installation hashes and
GGUF metadata: Qwen3 4B Instruct 2507, architecture qwen3, 36 layers, EOS151645,
Q4_K_M. The rendered chat template has the expected system/user/assistant roles.
No alternate model substitution was found. The tokenizer warning about an
unusual control-looking token is retained in runtime logs; it alone does not
prove corruption or explain the observed semantic errors.

`sampling01_run`: 24 actual CPU-model responses, 91.71 seconds, no HTTP/engine
errors. Same questions, recorded first actual exchange, seeds41/97. Compared
production temperature0.35 and runtime defaults with model-card temperature0.7,
top_p0.8, top_k20, min_p0. Both profiles still corrupted the NPC name on the
two-name question and produced unsupported lodging/hearsay or money assertions.
Identity challenge retained Miroslav in these samples. This is a limited genuine
inference diagnostic, not graphical acceptance or a general quality benchmark.
Raw `SAMPLING01.json` retains all responses, not just favourable examples.

`sampling_compact01_run`: 12 actual responses, 57.50 seconds, no transport/engine
errors. A shorter Russian prompt still corrupted the name and invented lodging
details. The compact prompt was NOT integrated. This is not a controlled isolated
prompt benchmark: the corrected inactive-order context was also used.

Found one actual context bug: the legacy actor stores order="work" even before
hire, for use on later hire. The component previously presented that as a current
instruction. `current_state()` now reports null while unhired, and retains the
actual order when hired. This changes neither hire rules nor AI behaviour.

A same-size Russian-specialized QVikhr candidate is downloading via the pinned
installer with --stage-only. Active receipt and running Qwen model are preserved.
Candidate revision: ab5a2e9090cd1643ea48f3eb86d7b8fde8df8db6;
2497281088 bytes; SHA2569d131e93d5c4841346a6965610daebb698218a1cec83c36f6b1d4829c25d6425.
Base finetune revision: b2a4232a1f3e5833ee0c48450374201f4a07eab7.
Download completion, full checksum, one-model-at-a-time switch and actual matched
dialogues must all precede any quality claim. The model card includes reasoning
output; inspect its template and disable that mode explicitly for the latency
comparison, then verify actual replies. Do not show model analysis as NPC dialogue.
The pinned tokenizer template was inspected: enable_thinking=false is supported.
The diagnostic now sends that argument and reasoning_effort=none, supported by
the pinned llama.cpp b13368 server API. These fields were added after the Qwen
sampling runs above; their actual requests used the previous script version.
The same explicit mode was subsequently added to the game adapter after that
graphical regression finished. NO_THINK_TEMPLATE01.json confirms that the current
Qwen2507 rendered prompt is unchanged. The damage/reopen scene test obtained
two genuine Russian replies through the adapter with the explicit arguments.

The runtime launcher now supports explicit -ModelVariant with a fixed set of
known receipts. It promotes an active receipt only after the selected model
reports healthy. PowerShell syntax checked; actual candidate switch not yet tested.

Sources consulted:
- https://huggingface.co/Qwen/Qwen3-4B-Instruct-2507#best-practices
- https://huggingface.co/Vikhrmodels/QVikhr-3-4B-Instruction
- https://huggingface.co/Vikhrmodels/QVikhr-3-4B-Instruction-GGUF
- https://github.com/ggml-org/llama.cpp/blob/b13368/tools/server/README.md

Author-published benchmark scores are not acceptance evidence for this game.

## Subsequent actual-scene verification

`live_scroll_state01`: 300.09 seconds observation, ten genuine conversations,
stderr0 and no engine errors. Inactive order=null and preserving the reader's
scroll position during a genuine model response both passed. Semantic failures
remain in raw turns: invented northern lodging, speaker reversal on the visitor's
name and poor forestry claims. A green transport/UI receipt does not override them.

External Windows screenshot during that run showed an injured hero still locked
in the modal conversation. The component now compares actual NPC/player HP with
their values at opening. Any subsequent health loss interrupts the conversation,
cancels a pending request, restores prior capture and notifies the player. Current
injury does not prevent reopening; ongoing health loss can interrupt again. Combat,
health and world simulation rules were not changed.

`damage_chat01`: 90.18 seconds observation / 121.71 seconds engine lifetime;
all checks passed, stderr0, player alive. Controlled native nonlethal damage
changed NPC100→95 and player100→95, closed pending chat, released the shared
service, restored capture, excluded interrupted replies, allowed reopening at
current HP and obtained two genuine model replies. These are native health API
calls in the actual castle, not proof of a physical weapon-hit pipeline. Later
uncontrolled world health loss also caused the expected interruption at98.494s
engine time. Actual full-scene UI remains responsive in these sampled conditions;
overall FPS and broad semantic acceptance are still open.
