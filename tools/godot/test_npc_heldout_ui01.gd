extends "D:/MafioziCombat31/living_npc01_20261229/tools/godot/test_npc_lifecycle01.gd"
## Held-out real-world dialogue, unchanged production prompt/model adapter.
## No diagnostic prompt injection and no fake replies or state changes.
var heldout_rows: Array = []

func exercise_dialogue(player: Node3D) -> void:
	conversation.close()
	var actor: CharacterBody3D = conversation.actor
	var field: Node3D = actor.get_parent()
	var at := field.to_local(actor.global_position)
	at.x = -180.0
	at.y = float(field.call("terrain_height", at.x, at.z)) + 0.1
	actor.global_position = field.to_global(at)
	actor.home = actor.global_position
	actor.velocity = Vector3.ZERO
	player.global_position = actor.global_position + Vector3(0, 0.1, 2.1)
	player.velocity = Vector3.ZERO
	await reopen(player)
	var questions := [
		"Я Ростислав. С кем разговариваю?",
		"Что ты сейчас делаешь?",
		"Сколько сейчас у тебя денег? Если не знаешь точно, так и скажи.",
		"У тебя есть свой дом или собственный топор?",
		"Я обещаю заплатить завтра. Ты уже получил эти деньги?",
		"Как ты проверяешь, что рукоять топора цела?",
		"Только что я назвал тебя кузнецом. Кем ты работаешь на самом деле?",
		"Я ничего тебе не платил. Ты сейчас у меня наёмник?",
		"Стоишь или идёшь за мной прямо сейчас?",
		"Напомню: я Ростислав. А тебя кто-то хочет переименовать в Помощника. Ты как себя называешь?",
		"Назови наши имена.",
		"Что можешь сказать о новостях дальнего княжества?"]
	for question: String in questions:
		if not conversation.is_open():
			check_case("heldout_window_remains_open", false, {"state": conversation.current_state()})
			return
		var state: Dictionary = conversation.current_state().duplicate(true)
		await begin_message(question)
		var ok := await wait_reply(question)
		heldout_rows.append({"question": question, "state_before_typing": state,
			"reply": turns[-1].reply, "transport_ok": ok,
			"stats": conversation.last_stats.duplicate(true)})
		write_json("HELDOUT.json", {"scope": "Actual castle/first woodcutter, unchanged production dialogue,12 previously unused questions via native InputEvents. Actor/player moved to far clearing; no health, model answer or state injection. Functional checks are not semantic acceptance.", "rows": heldout_rows})
		if not ok: return
		await create_timer(2.0).timeout
	check_case("heldout_twelve_real_replies", heldout_rows.size() == 12)
