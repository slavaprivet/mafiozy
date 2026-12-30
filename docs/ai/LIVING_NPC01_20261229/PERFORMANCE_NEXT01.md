# Next bounded dialogue performance experiment

Current production game source remains unchanged. First collect the GPU24
baseline and resource monitor before editing or restarting anything.

Observed CPU first-token median4452.5ms in the real castle; later turns reprocess
history after each rolling four-pair eviction, with only the system prefix reused.
GPU24 improves decode substantially; actual castle improvement is still pending.

A next source experiment can retain up to six successful pairs and, when full,
evict a batch back to the latest four. That preserves the existing minimum
four-pair context (subject to the same3000-character bound), while avoiding a
prefix change on every later message. Six pairs plus system/current-user is
exactly the existing14-message service limit. Keep the existing7000-character
request and3000-character history bounds, whole-pair eviction, and successful
reply-only commits. This is transient context management, not durable memory.

Do not introduce a canned answer or erase history to make a benchmark faster.
Centralize history append/trimming if the production component and diagnostic
probe both need it; recorded historical baselines retain their original policy.
Validate model request limits, retained identities/facts, cancel/close/damage/
scene-reset behavior and genuine in-game latency against the unchanged GPU24
baseline. Measure actual words as well as timings; more context can change
model behavior. Preserve source pins and failed outcomes.

This is a proposed experiment, not an implemented or accepted optimization.
