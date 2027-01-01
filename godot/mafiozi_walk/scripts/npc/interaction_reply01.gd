extends RefCounted
## Only this bounded envelope may propose game effects; speech remains free text.
const MAX_SPEECH := 900
const MAX_ENVELOPE := 4000
const ACTIONS := ["none", "follow", "stop"]
const TONES := ["friendly", "neutral", "hostile", "threat"]

static func rules() -> String:
	return ("Ответь JSON-объектом с action, tone, reply. Сначала определи действие по ПОСЛЕДНЕЙ просьбе, затем напиши свободную реплику по характеру. "
		+ "tone оценивает ПОСЛЕДНЮЮ фразу игрока к тебе: friendly — доброжелательство; hostile — явное оскорбление тебя; "
		+ "threat — прямая угроза тебе; иначе neutral. Цитаты, самоирония, примеры и вопросы о словах — neutral. При сомнении neutral. "
		+ "action: stop — собеседник сейчас просит прекратить идти за ним или остаться здесь; даже если ворчишь, прекрати добровольное следование. "
		+ "follow — только НОВАЯ прямая просьба идти с ним и твоё согласие; иначе none. Старое согласие и рассказ из истории не являются новой просьбой. "
		+ "Для цитат, отказов и возможных будущих планов action=none. Реплика должна соответствовать выбранному действию. Движение начнётся после закрытия беседы. "
		+ "Следование добровольное: слова не создают найм, оплату или передачу вещей. Личное можно не раскрывать.")

static func options() -> Dictionary:
	return {"reply_tokens": 160, "response_format": {"type": "json_schema", "json_schema": {
		"name": "npc_interaction", "strict": true, "schema": {"type": "object",
		# Show speech while the envelope streams; effects still require parse_complete.
		"properties": {"reply": {"type": "string", "minLength": 1, "maxLength": MAX_SPEECH},
			"tone": {"type": "string", "enum": TONES}, "action": {"type": "string", "enum": ACTIONS}},
		"required": ["reply", "tone", "action"], "additionalProperties": false}}}}

static func parse_complete(raw: String) -> Dictionary:
	if raw.length() > MAX_ENVELOPE: return {"ok": false, "error": "envelope_size"}
	var json := JSON.new()
	if json.parse(raw) != OK or not json.data is Dictionary: return {"ok": false, "error": "json"}
	var data: Dictionary = json.data
	var scan := _scan(raw, false)
	if not scan.valid or scan.keys.size() != 3 or data.size() != 3:
		return {"ok": false, "error": "keys"}
	for key: String in ["reply", "tone", "action"]:
		if scan.keys.count(key) != 1 or not data.get(key) is String:
			return {"ok": false, "error": "keys_or_types"}
	var speech := str(data.reply).strip_edges()
	if speech.is_empty() or speech.length() > MAX_SPEECH or not data.action in ACTIONS or not data.tone in TONES:
		return {"ok": false, "error": "values"}
	return {"ok": true, "reply": speech, "tone": str(data.tone), "action": str(data.action)}

static func visible_reply(raw: String) -> String:
	if raw.length() > MAX_ENVELOPE: return ""
	return str(_scan(raw, true).reply).left(MAX_SPEECH)

static func _scan(raw: String, stop_at_reply: bool) -> Dictionary:
	var depth := 0
	var expect_key := false
	var key := ""
	var keys: Array = []
	var reply := ""
	var i := 0
	while i < raw.length():
		var c := raw.substr(i, 1)
		if c == '"':
			var token := _string(raw, i)
			if not token.valid: return {"valid": false, "keys": keys, "reply": reply}
			if depth == 1:
				if expect_key:
					if not token.closed: break
					key = str(token.text)
					keys.append(key)
					expect_key = false
				elif key == "reply":
					reply = str(token.text)
					if stop_at_reply: return {"valid": true, "keys": keys, "reply": reply}
			if not token.closed: break
			i = int(token.end)
			continue
		if c in ["{", "["]:
			depth += 1
			if depth == 1: expect_key = true
		elif c in ["}", "]"]:
			depth -= 1
		elif depth == 1 and c == ",":
			expect_key = true
			i += 1
			continue
		i += 1
	return {"valid": true, "keys": keys, "reply": reply}

static func _string(raw: String, start: int) -> Dictionary:
	var text := ""
	var i := start + 1
	var escapes := {'"': '"', "\\": "\\", "/": "/", "b": "\b", "f": "\f", "n": "\n", "r": "\r", "t": "\t"}
	while i < raw.length():
		var code := raw.unicode_at(i)
		if code == 34: return {"valid": true, "closed": true, "text": text, "end": i + 1}
		if code < 32: return {"valid": false, "closed": false, "text": text, "end": i}
		if code != 92:
			text += raw.substr(i, 1)
			i += 1
			continue
		if i + 1 >= raw.length(): break
		var escape := raw.substr(i + 1, 1)
		if escapes.has(escape):
			text += str(escapes[escape])
			i += 2
			continue
		if escape != "u": return {"valid": false, "closed": false, "text": text, "end": i}
		if i + 6 > raw.length(): break
		var hex := raw.substr(i + 2, 4)
		if not _hex4(hex): return {"valid": false, "closed": false, "text": text, "end": i}
		var value := hex.hex_to_int()
		if value >= 0xD800 and value <= 0xDBFF:
			if i + 12 > raw.length(): break
			var low_hex := raw.substr(i + 8, 4)
			if raw.substr(i + 6, 2) != "\\u" or not _hex4(low_hex):
				return {"valid": false, "closed": false, "text": text, "end": i}
			var low := low_hex.hex_to_int()
			if low < 0xDC00 or low > 0xDFFF: return {"valid": false, "closed": false, "text": text, "end": i}
			text += String.chr(0x10000 + (value - 0xD800) * 1024 + low - 0xDC00)
			i += 12
		elif value >= 0xDC00 and value <= 0xDFFF:
			return {"valid": false, "closed": false, "text": text, "end": i}
		else:
			text += String.chr(value)
			i += 6
	return {"valid": true, "closed": false, "text": text, "end": i}

static func _hex4(text: String) -> bool:
	if text.length() != 4: return false
	for i: int in 4:
		if not text.substr(i, 1).to_lower() in "0123456789abcdef": return false
	return true
