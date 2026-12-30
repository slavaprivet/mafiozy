# External Windows observation, 30 December 2026

Launched the documented `open_npc_chat01.ps1 -Seconds 300` through the shared
scheduler. Evidence session: `manual_20261230T085211742`; completed normally with
299.98 seconds of observation, 330.95 seconds engine lifetime, stderr 0 and no
engine errors. Final history contains exactly three successful exchanges; the
fourth request has request_cancelled and no later completion. Player remained
alive in this run. Engine window was selected from fresh @oai/sky inventory:
`Рыцарская игра · первый NPC · наблюдение (DEBUG)`. Screenshots and Windows input
were obtained only via the supported computer-use skill. No other app was used.
This is agent-driven external UI observation, not the user's manual acceptance.

Observed actual portrait matches the visible woodcutter's hat, face and clothes.
Clicked the input, verified focus, typed Russian, pressed Return. Actual replies:

1. Visitor: «Привет, Мирослав. Меня зовут Яромир. Чем ты занимаешься?»
   Model: «Меня зовут Мирослав. Я лесоруб. Работаю по приказу, не нанят, но живу и
   иду в лес.» UI measured 12.9 seconds. Identity retained, action/state wording
   questionable; not a semantic pass.
2. Visitor: «Как меня зовут? А как зовут тебя?»
   Model: «Меня зовут Мирос и я лесоруб.» UI measured 2.3 seconds. SEMANTIC FAIL:
   omitted visitor's name and corrupted own name.
3. Visitor asked how to prepare an axe and choose a tree.
   Model answered about sharpening, wetting and holding the axe, then choosing a
   tree by thickness and vibration. UI measured 7.0 seconds. Poor practical quality;
   no claim that forestry knowledge is accepted.

Native click switched dark theme to parchment. Escape closed the dialogue;
native E reopened it with parchment and the same conversation retained.
Sent a fourth request about the working day and clicked the active Cancel button
while it was pending. The user card became «Отменено», the reply card was hidden,
Send became available again and the draft remained editable. No completed fourth
reply was accepted. Final event/history verification belongs to the run receipt.
World remained active, including arrows near the clearing. No invulnerability
or suspension of world combat was added. Free physical RAM during the session
was approximately 2.19 GiB; this is one sample, not a memory benchmark.

Scroll regression reproduced: after sending the third question, scrolled up to
read the first reply while the new reply streamed. After completion, the pane
jumped to the latest reply. This conflicts with preserving the reader's place.
The subsequent targeted GUI baseline failed four of five layout/reading cases
(`SCROLL_BASELINE01.json`). After the narrow dialogue_log01.gd change, all five
passed (`SCROLL01.json`, stderr 0). Finalization and cancellation preserve older
reading; bottom-following waits for nested card layout. This fix was checked in
actual GUI layout with labelled synthetic text, not a second full scene run.

DeepSeek consultation for this fix was attempted with the prescribed protected
client; it failed with its generic access/network/balance error. No response or
external review was obtained, and no credentials were inspected.

Transport/UI functionality and semantic quality are separate gates. The goal
remains active and stage 1 unaccepted.
