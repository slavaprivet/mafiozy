# Batched transient history candidate — validation in progress

30 December2026. Baseline game source is checkpoint e06afb9b, four successful
pairs, rolling one-pair eviction. Model/backend unchanged: verified Qwen3.5-4B,
Vulkan24/CPU4/context4096/b128/ub128, same live process throughout comparison.

Changed conversation01.gd only: a shared remember_turn helper appends successful
user/assistant pairs, allows up to six pairs, then evicts back to the latest
four. The existing3000-character history limit still evicts whole pairs when
necessary. The service14-message/7000-character limits and output128 tokens are
unchanged. Cancellation/failed/stale replies still bypass history commits.
Diagnostic probe now calls the same helper instead of duplicating trimming.
This is transient context; no durable memory, action executor or canned replies.

Genuine three-conversation diagnostic, same24 questions:

- MODERN_VULKAN24_HISTORY_OLD01:55.815s diagnostic/57.810s child, stderr0;
  median full1758.5ms/first723ms. Requests2/4/6/8/10/10/10/10 per conversation.
- MODERN_VULKAN24_HISTORY_BATCH01:49.694s diagnostic/51.665s child, stderr0;
  median full1744.5ms/first704.5ms. Requests2/4/6/8/10/12/14/10. No failures.
- Example late first-token times for the first series: old2191/2167/3154ms;
  candidate727/690/3153ms. Overall medians hide this because most early turns
  already reuse their prefix. Different generated words limit causal speed claims.
- Recorded actual request maximum14 messages,2170 characters; history maximum
  in this short sample643 characters. Roles alternate correctly, and the request
  following batch eviction retains exactly the four latest genuine pairs for
  each of the three conversations. This does not test the worst-case char cap.

Semantic quality remains unaccepted: candidate invented an axe/backpack on the
property question and zero money after a salary offer. The old baseline also
invented lack of documents/self-hiring and missed known hire status. Property
was asked before either eviction policy diverged; do not blame or credit the
buffer policy for a stochastic early-answer difference. Names remained distinct.

Actual GUI300s candidate run history_batch_world01 is active in session37219;
read-only380s resource monitor26663. No other inference/source edits during it.
After collecting both, repeat the genuine native lifecycle regression for
cancel/close/death/scene reset. Do not select this source change as verified from
the headless diagnostic alone. Baseline receipts and failures are preserved.

## Completed actual GUI candidate run

history_batch_world01:300.317382s observation,330.9278s child, ten genuine
replies,45 fixture checks PASS, stderr0, selected source stable. Native graphical
automation, not external manual/user acceptance. NPC/player later died in active
combat after all replies; no safe-world acceptance. New source has not changed
combat. Names/unknown-money replies stayed consistent in these ten messages;
broader property/craft failures remain in the headless evidence.

Full-response median2502ms/first-token904ms, versus same GPU24 old-buffer GUI
3716/2439ms. First requests both reused425 tokens: old1875/503ms with24 generated
tokens, new1712/518ms with21 generated. Later new first tokens916/1585/3878/868/
892ms versus old3905/3863/3936/3876/3877. Cached-token counts match the intended
prefix reuse, with one refill after batch eviction. Different generated text and
request lengths limit strict causal comparisons; no general latency/FPS guarantee.

Completed38 resource samples: GPU peak3429MiB/4096, minimum free RAM3199460KiB,
GPU query failures0. Observed bounded workload only. GUI37219 and monitor26663
ended and were collected. Required genuine lifecycle regression is now active
as session71155, history_batch_lifecycle01_run,300s, same model/backend/source.
No source edits/concurrent inference until collected. Source selection/commit
still waits for that result. No protocol transport code changed.

## Completed functional gates

history_batch_lifecycle01:300.20963s observation,331.3726s child, five completed
genuine replies,35 checks PASS, stderr0, selected source stable. Native UI tests
covered busy/repeated Enter, draft preservation, cancel/close without history
commit, actual NPC death through its existing damage API, late-reply exclusion,
scene reset and one shared model service afterward. This is controlled native
automation, not an external physical strike/manual user acceptance. Session71155
ended and was collected.

HISTORY_BATCH_LONG01: six actual760-character user messages, six genuine replies,
26 boundary checks PASS,48.997s diagnostic/51.1578s child, stderr0. History content
after turns829/1651/2455/2455/2434/2451 characters and2/4/6/6/6/6 messages. The
character-budget eviction branch was exercised, with all requests accepted.
Headless default-actor diagnostic, not played-GUI or semantic acceptance.
Long replies reveal continuing model errors: attributed the visitor's walking
story to itself and said it did not know Ilya's name while using that same name.
Session33433 ended and was collected.

The buffer change meets its tested functional/performance bounds and can be
kept as a local checkpoint. This does not accept stage1 intelligence or the full
sandbox. No response was substituted or post-edited. Model output remains raw.

A separate English instruction/fact-layout diagnostic MODERN_ENGLISH01 ran24
genuine responses,59.6091s child, stderr0, then was rejected: speaker confusion,
invented lack of gold/coins, irrelevant additions and poor craft advice persist.
It is a combined template experiment, not evidence that instruction language
alone caused a change. It was never installed as the played NPC prompt.
