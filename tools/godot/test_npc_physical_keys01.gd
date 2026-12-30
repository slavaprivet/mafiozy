extends "res://scripts/tests/observe_npc_chat01.gd"
## Actual castle input routing with keycode, physical keycode and Unicode together.
## No model responses are involved; positive control proves game input still works.

func _initialize() -> void:
	super._initialize()
	dialogue_run = true

func verify(label: String, ok: bool, detail: Dictionary = {}) -> void:
	checks.append({"case": label, "passed": ok, "detail": detail})
	print("PHYSICAL_KEYS01 ", JSON.stringify(checks[-1]))

func physical_key(code: int, character: int = 0, to_chat := true) -> void:
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = code
	key.physical_keycode = code
	key.unicode = character
	if to_chat: conversation._window.push_input(key)
	else: Input.parse_input_event(key)
	await process_frame
	key = key.duplicate() as InputEventKey
	key.pressed = false
	if to_chat: conversation._window.push_input(key)
	else: Input.parse_input_event(key)
	await process_frame

func exercise_dialogue(player: Node3D) -> void:
	conversation.close()
	await process_frame
	var weapons: Node = scene.get("preview_weapons")
	var sword: Node = scene.get("preview_sword_prototype")
	var equipped: Dictionary = weapons.equip("sword")
	verify("equipped_real_sword", equipped.get("ok", false), equipped)
	if not equipped.get("ok", false): return
	conversation.open()
	await create_timer(0.3).timeout
	conversation._entry.grab_focus()
	var before := player.global_position
	var selection := str(weapons.snapshot().equipped)
	var storage: Node = weapons.get("castle_storage_owner")
	var inventory_before: Dictionary = storage.snapshot()
	var ground_before: bool = bool(sword.get("_sword_grounded"))
	var sequence := [[KEY_Q, 113], [KEY_G, 103], [KEY_1, 49], [KEY_7, 55],
		[KEY_W, 119], [KEY_A, 97], [KEY_S, 115], [KEY_D, 100], [KEY_E, 101],
		[KEY_B, 98], [KEY_X, 120], [KEY_SPACE, 32]]
	for pair: Array in sequence: await physical_key(int(pair[0]), int(pair[1]))
	await create_timer(0.25).timeout
	verify("physical_keys_entered_text", conversation._entry.text == "qg17wasdebx ",
		{"actual": conversation._entry.text})
	verify("physical_Q_did_not_open_arsenal", not bool(weapons.snapshot().menu_open))
	verify("physical_hotkeys_preserve_equipment", str(weapons.snapshot().equipped) == selection)
	verify("physical_G_did_not_drop_sword", bool(sword.get("_sword_grounded")) == ground_before and not ground_before)
	verify("physical_G_preserves_owned_sword", storage.snapshot().carried == inventory_before.carried \
		and storage.snapshot().fallen == inventory_before.fallen)
	verify("physical_X_did_not_change_grip", not bool(sword.get("_half_sword")))
	verify("physical_WASD_space_preserve_position", player.global_position.distance_to(before) < 0.1,
		{"distance": player.global_position.distance_to(before)})
	verify("physical_E_did_not_close_dialogue", conversation.is_open())
	verify("typing_keeps_capture_released", not bool(player.get("_free_mouse_look")))
	conversation.close()
	await process_frame
	verify("close_restores_capture", bool(player.get("_free_mouse_look")))
	await physical_key(KEY_Q, 113, false)
	verify("positive_control_Q_opens_arsenal", bool(weapons.snapshot().menu_open))
	weapons.set_menu(false)
	player.set_mouse_captured(true)
	await physical_key(KEY_G, 103, false)
	await create_timer(0.25).timeout
	# Rack-owned swords use the armory's real rigid body, not the standalone
	# prototype's _sword_grounded flag. Verify the actual item owner and body.
	var dropped: Dictionary = storage.snapshot()
	var body: Variant = storage.get("_fallen_bodies").get("sword")
	verify("positive_control_G_drops_sword", not dropped.carried.has("sword") \
		and dropped.fallen.has("sword") and str(dropped.hand_weapon).is_empty() \
		and is_instance_valid(body) and body is RigidBody3D,
		{"storage": dropped, "world_body_valid": is_instance_valid(body), "prototype_ground_flag": sword.get("_sword_grounded")})
