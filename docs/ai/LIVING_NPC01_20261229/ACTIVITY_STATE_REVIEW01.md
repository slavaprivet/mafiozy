# Present activity grounding — real GUI evidence, semantic limits retained

## External Windows baseline

external_activity01 completed300.009838s observation/331.1121s child, stderr0,
four setup/source checks PASS. Automatic scripted questions were skipped via
the new opt-in manual flag in the existing far-field observer. Same real scene,
actors and active enemies; no health/AI changes. Agent used the computer-use
skill's Sky API to select the unique returned game window, inspect focus, type
Russian and press Return. This is external Windows automation, not human user
acceptance or ten-dialogue acceptance.

One genuine reply completed:9490ms/first token7967ms, cache0. The actor correctly
said it stood, but added an invented task with branches and malformed wording.
A second question was typed; actual player injury interrupted before another
completed response. Only one pair exists in recorded history. Do not claim six
held-out questions were completed or that the pending second request was proven
cancelled: no second request_started event was recorded. Screens in the tool
trace showed HP89 and restored gameplay, matching recorded unavailable reason.

## State supplied by the actual game

The current_state candidate retains the existing actor facts and, only while a
living NPC's conversation window is open, adds current occupation as talking to
the visitor and movement derived from the actor's actual velocity. No movement,
job, health or economic behavior changed. The real actor already pauses normal
work/navigation while its chat window is open. Closed/default fixture snapshots
do not claim a conversation is occurring. This is state grounding, not an action
executor or fabricated response.

The observer now exposes its original question list through an overridable
method; default questions unchanged. A new held-out child supplies ten activity,
speaker, money, identity and hiring questions. Each response records the actual
state at submit and physical actor displacement, in addition to genuine text.

activity_state01:300.257058s observation/331.8789s child, ten genuine replies,
45 fixture checks PASS, stderr0, selected source stable. Actor displacement0m
during every completed reply. All ten snapshots said talking/standing. Responses
correctly said talking, standing, not already following, visitor named Яромир,
unknown coins, not paid from a promise, not hired/no order. Name remained Miroslav.
Player survived this particular observation; this does not establish safety.

These are different questions/stochastic outputs from the single external
baseline, not a matched causal model-intelligence benchmark. Awkward 'Рука на
току стоит' appeared twice; broader prior property/money/craft failures remain.
Overall semantic acceptance is still absent. The useful new authoritative state
is retained as a candidate; no generated text was replaced or post-edited.

Full-response median2086.5ms/first-token915ms in this particular ten-turn sample.
Its first cold response took9480/8114ms, cache0; do not describe the first cold
answer as subsecond. Other questions/output lengths differ from older runs.
After the user paused/resumed, all14 selected source hashes were rechecked at
23:13 local: zero mismatches. The tested current-state grounding can be retained
as a local functional checkpoint, with broader semantic limitations unchanged.
