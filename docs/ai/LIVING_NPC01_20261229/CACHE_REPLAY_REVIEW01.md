# Recorded-context cache comparison — no corruption demonstrated

Source case: activity_state01 turn7, including its actual state snapshot and
recorded preceding assistant replies. The unchanged prompt source was verified
against that run's hash. This is buffered diagnostic replay, not a new played
conversation. Controlled seeds differ from the original random UI request.

cache_replay01 failed before inference: a generic Array from a conditional was
assigned to Array[bool]. The coroutine stopped and the headless process remained
alive. After inspecting stderr, the exact registered child was verified by PID,
creation time, executable/project/script and stopped. Raw failed source, stderr
and scheduler FAIL remain; elapsed436.1668s. No model result from that run.
The diagnostic's declaration was corrected to Array; game code was unchanged.

CACHE_REPLAY02 completed93.691s diagnostic/95.5951s child, stderr0,18 transport/
token-count/cache-control checks PASS. Each of three seeds41/97/208 used a full
noncached primer, then the same recorded target with cache disabled/enabled.
All target inputs tokenized to the original652 tokens. Reuse447 versus0 tokens
was observed. Within each seed, final response strings were identical in both
modes. Off times8128/8218/8301ms; on4195/4285/4360ms. Odd hand/axe wording also
appeared without reuse. This test supplies no evidence that prompt caching caused
the observed language error. It does not rule out every cache bug or replace a
fresh-process reference; no such reference was performed. Caching stays enabled.

The pinned server documentation notes numerical differences between evaluation
paths can affect generation, so textual differences alone would not prove a bug.
[Pinned server documentation](https://github.com/ggml-org/llama.cpp/blob/b13368/tools/server/README.md).
A closed, unconfirmed report describes another model/hardware configuration;
its applicability to this Windows4B/Vulkan setup is unproven.
[Upstream issue21681](https://github.com/ggml-org/llama.cpp/issues/21681).
