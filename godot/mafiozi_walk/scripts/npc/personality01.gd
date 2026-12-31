extends RefCounted
## One profile per authored resident in this local world/session. Not a save system.
const META := "npc_personality01"
const WORLD_META := "npc_personality_world01"
const LEGACY_DESCRIPTION := "Спокойный, любознательный, осторожный. Ценит честность и свободу, любит лес."
const TRAITS := {
	"calm": {"title": "Спокойный", "description": "Держится ровно, говорит без лишней резкости.\nЦенит честность и свободу.", "instruction": "Спокойный, отвечает доброжелательно и без суеты."},
	"curious": {"title": "Любознательный", "description": "Интересуется людьми и новыми мыслями.\nЛюбит узнавать о мире и лесе.", "instruction": "Любознательный, интересуется собеседником."},
	"cautious": {"title": "Осторожный", "description": "Присматривается к незнакомцам.\nНе спешит доверять и соглашаться.", "instruction": "Осторожный, не спешит доверять незнакомцам."},
	"gentle": {"title": "Мягкий", "description": "Предпочитает вежливый, тёплый тон.\nДаже отказывая, старается не задеть.", "instruction": "Мягкий: говорит вежливо и тепло, даже при отказе."},
	"blunt": {"title": "Грубый", "description": "Резок в словах, не любит церемоний.\nНа оскорбления вспыхивает быстрее.", "instruction": "Грубый: говорит резко, просто, без морализаторства и философии; может огрызнуться, особенно при хамстве."},
	"terse": {"title": "Немногословный", "description": "Отвечает скупо и по существу.\nОбычно обходится одной короткой фразой.", "instruction": "Немногословный: отвечает скупо, обычно одной короткой фразой."},
	"talkative": {"title": "Разговорчивый", "description": "Охотно поддерживает беседу.\nОбъясняет мысль и может задать вопрос.", "instruction": "Разговорчивый: охотно поддерживает беседу, может пояснить мысль и задать встречный вопрос."},
	"amenable": {"title": "Сговорчивый", "description": "Охотнее обсуждает предложения и уступки.\nИщет компромисс, но не согласен на всё.", "instruction": "Сговорчивый: охотно обсуждает предложения и ищет компромисс, но не соглашается на всё подряд."},
	"stubborn": {"title": "Упрямый", "description": "Держится своего мнения, не любит нажим.\nДля уступки ему нужны веские доводы.", "instruction": "Упрямый: держится своего мнения, сопротивляется нажиму; веские доводы всё же могут его убедить."}
}

static func legacy() -> Dictionary:
	return {"id": "miroslav_01", "name": "Мирослав", "legacy": true,
		"traits": ["calm", "curious", "cautious"], "description": LEGACY_DESCRIPTION}

static func generate(identity: String, display_name: String, world_seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = (str(world_seed) + "|" + identity).sha256_text().substr(0, 15).hex_to_int()
	var ids: Array = [["gentle", "blunt"][rng.randi_range(0, 1)],
		["terse", "talkative"][rng.randi_range(0, 1)],
		["amenable", "stubborn"][rng.randi_range(0, 1)]]
	var lines := PackedStringArray()
	for id: String in ids: lines.append(str(TRAITS[id].instruction))
	return {"id": identity, "name": display_name, "legacy": false,
		"traits": ids, "description": " ".join(lines)}

static func ensure(actor: Node) -> Dictionary:
	if actor.has_meta(META): return (actor.get_meta(META) as Dictionary).duplicate(true)
	var role := str(actor.get("role"))
	# Preserve the accepted first resident and its cold preparation defaults.
	if role == "woodcutter" and str(actor.name) in ["", "Villager_woodcutter"]:
		actor.set_meta(META, legacy())
		return legacy()
	var identity := "resident01:" + str(actor.name if not str(actor.name).is_empty() else role)
	var display_name := "Гордей" if role == "miner" else ("Ратмир" if role == "warrior" else "Савва")
	var world: Node = actor.get_tree().root if actor.is_inside_tree() else null
	var registry: Dictionary = {"seed": 0, "profiles": {}}
	if world != null:
		if not world.has_meta(WORLD_META):
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			world.set_meta(WORLD_META, {"seed": rng.randi(), "profiles": {}})
		registry = world.get_meta(WORLD_META)
	if not registry.profiles.has(identity):
		registry.profiles[identity] = generate(identity, display_name, int(registry.seed))
	var profile: Dictionary = registry.profiles[identity].duplicate(true)
	actor.set_meta(META, profile)
	return profile.duplicate(true)

static func response_format(profile: Dictionary) -> String:
	if bool(profile.get("legacy", false)):
		return "Отвечай кратко: 1–2 коротких предложения простым русским языком. "
	if "terse" in profile.traits:
		return "Говори простым русским языком, обычно одной короткой фразой по существу. "
	return "Говори простым русским языком, обычно 2–3 короткими предложениями; поддерживай беседу без длинных монологов. "
