# First-answer prefix preparation — bounded live functional and latency checks

User explicitly requests stage1 only and no DeepSeek calls. Focus here is first
response latency, not actions, a larger NPC population or new memory features.

First experiment PREFILL01: system-only preparation rejected by pinned runtime's
model Jinja template: HTTP500 'No user query found in messages'. Real normal
requests succeeded, but experiment correctly exited1. Failed source, original
JSON and scheduler receipt retained. This was not a production game failure.

Revised PREFILL02: same current-state/system and actual first user message from
activity_state01, genuine production SSE service, six targets, alternating
control/preparation order false/true/true/false/false/true. Before each target,
an unrelated noncached one-token query displaces the prior slot. Preparation is
same system plus a diagnostic greeting, max_tokens1; neither its greeting nor
generated token enters conversation history. No server restart. This is a
headless controlled request experiment, not an actual played conversation.

Duration47.021s diagnostic/49.0045s child, seven fixture checks PASS, stderr0.
Controls: first token5983/5983/5983ms, full7349/6916/7350ms, cached0.
Prepared: first467/467/484ms, full1734/1633/1400ms, cached447 tokens.
Preparation itself5949/5933/5949ms. It moves work earlier; it does not eliminate
that work or establish faster first response if the player sends immediately.
Generated outputs still have invented scenery and awkward Russian; no semantic
quality improvement is claimed from this latency experiment.

Candidate implementation: on first empty-history conversation open, same shared
nonblocking service prepares current system prefix with a one-token diagnostic
greeting. No reply card/history/last-response stats receive it. User can type/send
immediately; real start cancels preparation first. Preparation never displaces a
normal request; cancel/close/exit also cancel preparation. Successful preparation
is once per component lifetime; cancelled preparation can retry on reopen. The
UI says the model is preparing and that a message may be sent immediately.

No additional model slot, worker, persistent memory or unbounded queue. Normal
request128-token bound and existing transport limits unchanged. Native live GUI
preparation_ui01 completed300.18768s observation/331.82547s child,48 checks PASS,
stderr0,14 selected source pins stable. Six genuine replies. Close cancels;
duplicate preparation rejected; normal user request preempts client preparation;
no diagnostic greeting in history; existing busy/cancel/death/reload exercised.
Fresh component preparation completed603ms with447 tokens already cached; then
genuine greeting first533ms/full1486ms. This is native InputEvent GUI, not external
Windows/human acceptance. Generated language still falsely claimed cutting and
gave awkward craft advice. Semantic acceptance absent.30 resource samples,
minimum free RAM3466456KiB, GPU peak3473/4096MiB; not general FPS acceptance.

An initial concern required further verification: first immediate real reply after
several close/reopen/cancel operations took11607ms first/13069ms full, cached0.
Client priority does not prove that the server immediately abandoned old work.

prepare_priority01 completed56.689s diagnostic/58.68035s child, seven actual
production SSE requests, all transport checks PASS, stderr0. After unrelated
noncached slot displacement, controls first6000/5999ms. Preparation interrupted
after0.1/0.8/2/4s: first5916/5199/4250/2016ms; cached256/256/335/447. Completed
after8s: first484ms/cache447. No early-send regression in these isolated requests,
but no actual graphical world, repeated-close reference or server restart.

prepare_latency_ui01 compared actual first replies in the same living world:
same text, explicit independent transient-history reset, controlled cold slot,
preparation on/off, short/long typing wait and repeated opens. Unique source pins
and raw results were retained. Prepared-only-path latency is insufficient by
itself; the following mixed cases are the acceptance evidence.

All six live target trials completed. All supplied actor-state snapshots equal; all
actual target prompts466 tokens. Same native typed user text. First-token/full
latencies in milliseconds:

| Condition | Preparation off | Preparation on |
| --- | --- | --- |
| 1s pause then native typing | 8015/9385 | 6804/7982 |
| 8s pause then native typing | 8304/9500 | 501/1872 |
| two1s opens/closes, then0.2s pause and typing | 8037/9781 | 5753/7489 |

Prepared cached tokens256/447/335; controls0. Short/repeated-open cases preempted
preparation; no regression in these controlled examples. One sample per case,
fixed trial order, no restart/cold GPU control. Earlier11.6s first response remains
in the raw lifecycle result and is not explained away: arbitrary cold startup,
other world load or extreme reopen timing is not proven. The feature moves work
into visitor typing time; immediate-send improvements are smaller.

Final receipt:300.306066s observation/330.903984s child,22 checks PASS, stderr0,
14 selected source pins stable.30 resource samples, min free RAM3679144KiB,
GPU peak3473/4096MiB. During later continuing combat both NPC and player reached
0HP at172.1282s and chat remained closed; all six latency trials completed earlier
with identical healthy state. No safe clearing or paused-world claim.

Decision: retain this small asynchronous preparation feature as a locally
verified stage1 functional improvement. Existing real-message/draft/cancel/death/
reload behavior passed the separate300.18768s lifecycle observation. No general
FPS acceptance, universal latency guarantee, external human acceptance or claim
of corrected model reasoning/Russian. Overall stage1 semantic gate remains open.
