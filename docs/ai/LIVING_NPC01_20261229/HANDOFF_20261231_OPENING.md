# Передача: движение при подготовке чата, 31 декабря2026

Source `D:\MafioziCombat31\living_npc01_20261229`, branch `codex/living-npc-chat01-20261229`, checkpoint `9145acc9fad50686a163fdf9710622edac59ec6a`.
Полная цель ACTIVE. Этап1 НЕ завершён: качество смысла не принято.
DeepSeek выключен по последнему прямому поручению, новых агентов нет.

Прочитать CONTINUE.json и OPENING_CONTEXT_20261231_RU.md.
Найденная причина11.9с подтверждена заново: открытие E отправляло подготовку
со старой скоростью «движется», native ввод завершался уже при «стоит на месте».
Точные системные строки различались только этой фразой. Новый baseline дал
11411мс first/12881мс full/cached0. Единственный игровой вызов изменён:
open() готовит _opening_preparation_messages(), прогнозируя штатную остановку.
Реальный submit/current_state/movement/history не менялись.

Две отдельно перезапущенные normal4B дали521/476мс first,2091/2260мс full,
cached447. Реальные payload целиком равны baseline; до ввода настоящий актор
по-прежнему двигался. Два исправленных прогона300.170796/120.014657с,
48PASS и7 настоящих ответов в каждом,stderr0. Контроль120.151146с/48PASS/7replies.
15 selected sources stable perrun,30 fixed hashes rechecked postcommit;
only conversation01 differs.26 frozen context invariants PASS.
CANCEL_MATCHED_REVIEW02/03.json подтверждают сравнение, не общий semantic PASS.

Это native graphical InputEvents, не внешняя ручная приёмка. Разговоры выполнялись
в начале, затем обычная симуляция; не заявлять пять минут непрерывного диалога.
Реальные изменения состояния вправе менять контекст. Не обещать все ответы за2с.
Серверные журналы сохранены CANCEL_SERVER01/02.log, provenance в SERVER_REVIEW.
Ресурсные32samples PID+creation: minfree3250252KiB,GPU3422/4096;не fullFPS.

Все Godot/fixture/resource jobs terminal/collected. Единственный активный наш
supervisor35054 ждёт modelPID1116 (normal4B GPU24/b128/ctx4096/threads4).
Свежий inventory обязателен перед действием; не перезапускать при тайм-ауте
наблюдения. Scheduler для всех новых Godot. Desktop/production не менялись.

Следующая работа — смысловая достоверность этапа1. Прочитать актуальные ошибки
heldout и baseline: известное состояние найма/занятия и неизвестные личные деньги,
имущество. Не начинать действия/память/экономику, не имитировать ответы, не
повторять без новой гипотезы уже отвергнутые9B/thinking/state-tail эксперименты.
Глобальный prompt пока прежний, его изменение потребует честной оценки смысла,
сохранения состояния/истории и проверки latency. Общая цель10этапов сохранена.

Примечание QA: generic lifecycle turns.stats хранит ссылку и может потерять первый
замер при clear(). Новый CANCEL_CONTEXT копирует stats, IMMEDIATE_FIRST хранит
отдельную копию. Этой итерацией generic fixture не менялся; брать измерения
из неизменяемых копий и rawevents, не пустого stats первого turns.
