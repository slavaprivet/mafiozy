extends Node
## A few counters per resident/player, using the existing shared game clock.
const DayClock = preload("res://scripts/quick_controls/day_night_clock.gd")
const OWNER_NAME := "NpcSocialState01"
var clock: RefCounted
var elapsed_hours := 0.0
var _calendar := 0.0
var _clock_sampled := false
var _records: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var events: Array = []

static func ensure(tree: SceneTree) -> Node:
	var existing := tree.root.get_node_or_null(OWNER_NAME)
	if existing != null: return existing
	var owner := load("res://scripts/npc/social_state01.gd").new() as Node
	owner.name = OWNER_NAME
	tree.root.add_child(owner)
	return owner

func _ready() -> void:
	_rng.randomize()
	_bind_clock()
	observe_clock()

func _bind_clock() -> void:
	var saved: Variant = get_tree().root.get_meta("mafiozi_visual_clock") if get_tree().root.has_meta("mafiozi_visual_clock") else null
	if saved is RefCounted and saved.get_script() == DayClock:
		clock = saved
	elif clock == null:
		clock = DayClock.new()
		get_tree().root.set_meta("mafiozi_visual_clock", clock)
	else:
		get_tree().root.set_meta("mafiozi_visual_clock", clock)

func _process(delta: float) -> void:
	_bind_clock()
	# City quick-controls already advances this same clock. Castle has no owner.
	if get_tree().get_nodes_in_group("mafiozi_quick_controls").is_empty(): clock.advance(delta)
	observe_clock()

func observe_clock() -> void:
	if clock == null or not is_finite(float(clock.hour)): return
	var current := float(clock.day_index) * 24.0 + float(clock.hour)
	if _clock_sampled: elapsed_hours += maxf(0.0, current - _calendar)
	_calendar = current
	_clock_sampled = true

func _entry(resident: String, player_id: String) -> Dictionary:
	var key := resident + "|" + player_id
	if not _records.has(key):
		_records[key] = {"rapport": 0, "anger": 0, "refuse_until": 0.0,
			"last_decay": elapsed_hours, "last_turn": ""}
	var entry: Dictionary = _records[key]
	if float(entry.refuse_until) > 0.0 and elapsed_hours >= float(entry.refuse_until):
		entry.refuse_until = 0.0
		entry.anger = 0
		entry.last_decay = elapsed_hours
	elif float(entry.refuse_until) <= 0.0:
		var steps := floori(maxf(0.0, elapsed_hours - float(entry.last_decay)))
		if steps > 0:
			entry.anger = maxi(0, int(entry.anger) - steps)
			entry.last_decay = elapsed_hours
	return entry

func state(resident: String, player_id: String = "local_host") -> Dictionary:
	observe_clock()
	var e := _entry(resident, player_id)
	var remaining := maxf(0.0, float(e.refuse_until) - elapsed_hours)
	var mood := "neutral"
	var label := "Нейтрально"
	if remaining > 0.0: mood = "furious"; label = "Злится"
	elif int(e.anger) > 0: mood = "annoyed"; label = "Раздражён"
	elif int(e.rapport) >= 2: mood = "friend"; label = "Дружелюбен"
	elif int(e.rapport) <= -2: mood = "wary"; label = "Недолюбливает"
	elif int(e.rapport) > 0: mood = "warm"; label = "Расположен"
	return {"rapport": int(e.rapport), "anger": int(e.anger), "mood": mood, "label": label,
		"refusing": remaining > 0.0, "remaining_hours": remaining}

func refusal(resident: String, player_id: String = "local_host") -> String:
	var s := state(resident, player_id)
	if not bool(s.refusing): return ""
	return "Этот персонаж не хочет общаться с вами некоторое время. Ещё около %.1f игровых ч." % (ceilf(float(s.remaining_hours) * 10.0) / 10.0)

func apply_turn(resident: String, player_id: String, traits: Array, tone: String, token: String) -> Dictionary:
	observe_clock()
	var e := _entry(resident, player_id)
	if token.is_empty() or str(e.last_turn) == token: return {"ok": false, "error": "duplicate_turn"}
	if not tone in ["friendly", "neutral", "hostile", "threat"]: return {"ok": false, "error": "tone"}
	if bool(state(resident, player_id).refusing): return {"ok": false, "error": "refusing"}
	e.last_turn = token
	if tone == "friendly":
		e.rapport = mini(3, int(e.rapport) + 1)
		e.anger = maxi(0, int(e.anger) - 1)
	elif tone in ["hostile", "threat"]:
		e.rapport = maxi(-3, int(e.rapport) - 1)
		e.anger = mini(3, int(e.anger) + (3 if tone == "threat" else (2 if "blunt" in traits else 1)))
	e.last_decay = elapsed_hours
	var quarrel := int(e.anger) >= 3
	var hours := 0
	if quarrel:
		hours = _rng.randi_range(2, 10)
		e.refuse_until = elapsed_hours + hours
	var result := {"ok": true, "quarrel": quarrel, "refusal_hours": hours, "state": state(resident, player_id)}
	events.append({"resident": resident, "player": player_id, "token": token, "tone": tone,
		"elapsed_hours": elapsed_hours, "result": result.duplicate(true)})
	if events.size() > 64: events.pop_front()
	return result
