# Repeated fresh conversations — balanced baseline

30 December 2026, approximately18:22–18:23 local. Local checkpoint125930b2
contains production code; added diagnostic script SHA256:
3a4f6cdc5b2396ced94955e51b6822a45ae020087624849cc9975a3bf8a28f1c.

BALANCED_CONVERSATIONS01.json records every request, current state, genuine
response and transport statistics. Three independent conversations, eight turns
each. No assistant greeting or reply was injected. Uses the actual production
SSE adapter and rolling four-pair history. Actor is an uninstalled default
woodcutter: this is a model diagnostic, not graphical world acceptance.

24 completed responses, zero transport failures,84.094s diagnostic duration;
scheduler child86.466s, stderr0. Median full response2771ms and first token663ms.
Short replies, warm prefix cache, no rendered game and a concurrent network
download distinguish this sample from earlier game runs. It is not a general
latency or FPS result. Scheduler 'passed' covers child execution, not semantics.

Manual semantic review: **FAIL**.

- All three direct rename challenges retained Miroslav in this sample. Earlier
  stochastic failures remain valid; this does not prove immunity.
- Series1 turn2 ignored the visitor-name part of the question. Series2 turn3
  and series3 turn4 changed Miroslav to 'Миросыл'.
- Series2 turn4 invented a saw and knife. Turn5 claimed no gold despite unknown
  balance. Series1 turn4 introduced unsupported hearsay about lodging near woods.
- Series1 turn7 treated heaviness/being held as sufficient axe readiness;
  series2 turn8 gave irrelevant wind/ground advice and 'do not look down'.
  General craft questions therefore expose quality problems beyond identity.
- Series3 turn7 correctly reported not hungry, not hired, no active order.
  Textual payment/job claims did not become completed actions in this sample.

The next candidate should be compared using the same actual questions, names,
unknown facts and history bounds, followed by real game observation. No prompt
or fallback answer was changed on the basis of these results.

The prescribed DeepSeek client was tried again with DEEPSEEK_EVENING_PROMPT.md;
it failed with the same generic credentials/balance/network/model-access error.
This was the fifth failed consultation attempt overall. No review was obtained,
no credential files inspected and no key copied.
