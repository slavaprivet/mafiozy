# Provisional9B resource profile — header inspected, model not loaded

31December2026. A read-only bounded GGUF header inspector now records metadata,
tensor offsets, block/shared serialized intervals and header SHA256. It reads no
tensor data and never starts inference.9B partial had3382626919 bytes at inspection,
full expected5627044256; header10967456 bytes. This is not full-file SHA validation,
installation or proof that the9B model fits/answers well. Active4B unchanged.

4B full header independently cross-checked against the actual loaded server's
/v1/models: embedding2560, vocabulary248320, training context262144 and serialized
tensor total3021123584 bytes all match. Its runtime context remains4096; the large
training-context number is NOT a proposed allocation. Evidence HEADER_4B01.json,
HEADER_RUNTIME_4B01.json, HEADER_9B_PARTIAL01.json and GPU_CANDIDATE_PLAN01.json.

Both headers declare qwen35/32 blocks.9B embedding4096/FFN12288 vs4B2560/9216.
9B stores separate output.weight834355200 bytes;4B has tied output derived from
token embedding. Serialized regions include alignment, not runtime buffer sizes.

## Runtime-version mapping matters

In this pinned version, positive ngl includes output plus the last ngl-1 repeating
blocks; the input embedding stays on CPU. This is confirmed by the allocation
mapping and parameter accessor in
[b13368 llama-model.cpp](https://raw.githubusercontent.com/ggml-org/llama.cpp/b13368/src/llama-model.cpp)
(lines1780–1879,2027–2034,2477–2479). The CLI passes the explicit integer through:
[b13368 arg.cpp](https://raw.githubusercontent.com/ggml-org/llama.cpp/b13368/common/arg.cpp)
(2688–2698). For tied output, Qwen35 duplicates the embedding as its head:
[b13368 qwen35.cpp](https://raw.githubusercontent.com/ggml-org/llama.cpp/b13368/src/models/qwen35.cpp)
(44–53). Therefore the raw last-N repeating-block sums alone are insufficient
for translating an ngl setting into weight placement. Backend fallback/precision
policies, actual duplication and allocator overhead still need observation.

Estimated selected **serialized weights**, MiB, including output/norm (not total
VRAM, not measured9B allocation):

| ngl argument | Repeating blocks plus output | 4B | 9B |
| --- | --- | --- | --- |
| 8 | 7+1 | 895.28 | 1690.18 |
| 12 | 11+1 | 1212.80 | 2191.36 |
| 16 | 15+1 | 1530.32 | 2680.16 |
| 24 | 23+1 | 2165.35 | 3672.20 |

Current4B ngl24 historically used2782MiB whole GPU without game and peak3473MiB
with the game, including unrelated GPU use. These are bounded observations, not
an allocator decomposition.9B ngl24 weights alone leave little of4GiB for buffers,
cache, driver and game.9B ngl12 estimated weights are close to current4B ngl24;
this supports a cautious first trial, not a memory-fit guarantee. Host RAM remains
unproven; mapped weights/caches/working sets are not disjoint physical RAM.

Proposed first trial AFTER full pinned SHA/receipt: ngl12, CPU4/batch6 threads,
context4096, batch64/microbatch64, one slot. Explicit guarded TrialLarger mode is
now implemented (LARGER_TRIAL_LAUNCH01.md); actual9B startup is still untested and
no active receipt promoted. If actual allocation is too high, reject/lower the
profile before a real-game trial; preserve explicit4B Vulkan24/b128 rollback.
No auxiliary vision/MTP model or runtime upgrade. Actual genuine conversations
and full castle resource measurements remain required by MODEL_COMPARISON01.md.
No DeepSeek calls or stage2 work; existing sampler/prompt/game code unchanged.
