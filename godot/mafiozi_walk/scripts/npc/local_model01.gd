extends Node
## One asynchronous, bounded local-model connection shared by NPC components.
## This service never executes model output as code or game commands.

signal finished(request_id: int, reply: String, failure: String, stats: Dictionary)
signal partial(request_id: int, text: String, stats: Dictionary)

const ENDPOINT := "http://127.0.0.1:8086/v1/chat/completions"
const LOCAL_PORT := 8086
const PreparationWorker = preload("res://scripts/npc/preparation_worker01.gd")
const MAX_INPUT := 800
const MAX_CONTEXT_CHARS := 7000
const MAX_REPLY := 4000

var timeout_seconds := 60.0
var _client: HTTPClient
var _preparation_thread: Thread
var _preparation_worker: PreparationWorker
var _worker_id := 0
var _preparation_network_ms := -1
var _serial := 0
var _active := 0
var _preparing := false
var _started := 0
var _payload := ""
var _sent := false
var _headers_seen := false
var _stream := false
var _code := 0
var _bytes := 0
var _buffer := PackedByteArray()
var _event_lines := PackedStringArray()
var _reply := ""
var _model := "unknown"
var _usage: Dictionary = {}
var _truncated := false
var _first_token_ms := -1
var _last_partial_ms := 0
var _startup_preparation: Dictionary = {} # One bounded, single-claim prefix job.


func busy() -> bool:
	return _active != 0


func start(messages: Array, options: Dictionary = {}) -> Dictionary:
	# A real player message always takes priority over optional prefix preparation.
	var submitted := Time.get_ticks_msec()
	if _preparing: cancel(_active)
	_collect_preparation()
	var result := _start(messages, false, options)
	if result.get("ok", false): _started = submitted # Includes cancellation cleanup.
	return result


func prepare(messages: Array, options: Dictionary = {}) -> Dictionary:
	# At most one worker, including a briefly retiring cancelled preparation.
	_collect_preparation()
	if _preparation_thread != null: return {"ok": false, "error": "Предыдущая подготовка завершается."}
	return _start(messages, true, options)


func prepare_startup(messages: Array, options: Dictionary = {}) -> Dictionary:
	if not _startup_preparation.is_empty() and not _startup_preparation.claimed:
		return {"ok": false, "error": "Начальная подготовка уже запрошена."}
	var result := prepare(messages, options)
	if result.get("ok", false):
		_startup_preparation = {"fingerprint": _fingerprint(messages, options),
			"request_id": result.request_id, "started_ms": _started,
			"claimed": false, "finished": false, "failure": "", "stats": {}}
	return result


func claim_startup_preparation(messages: Array, options: Dictionary = {}) -> Dictionary:
	_collect_preparation()
	if _startup_preparation.is_empty() or _startup_preparation.claimed \
		or _startup_preparation.fingerprint != _fingerprint(messages, options): return {}
	_startup_preparation.claimed = true
	return _startup_preparation.duplicate(true)


func _fingerprint(messages: Array, options: Dictionary) -> String:
	if options.is_empty(): return JSON.stringify(messages).sha256_text()
	return JSON.stringify({"messages": messages, "options": options}).sha256_text()


func _start(messages: Array, preparation: bool, options: Dictionary = {}) -> Dictionary:
	if busy(): return {"ok": false, "error": "Модель занята. Повтори отправку чуть позже."}
	if messages.is_empty() or messages.size() > 14:
		return {"ok": false, "error": "Превышен размер контекста разговора."}
	var chars := 0
	for message: Variant in messages:
		if not message is Dictionary or not message.get("content") is String:
			return {"ok": false, "error": "Некорректный контекст разговора."}
		if str(message.get("role", "")) not in ["system", "user", "assistant"]:
			return {"ok": false, "error": "Некорректная роль сообщения."}
		chars += str(message.content).length()
	if chars > MAX_CONTEXT_CHARS:
		return {"ok": false, "error": "Превышен размер контекста разговора."}
	# Any later request may replace the server's prefix. Never adopt an old job.
	_startup_preparation.clear()
	_serial += 1
	_active = _serial
	_preparing = preparation
	_started = Time.get_ticks_msec()
	_sent = false
	_headers_seen = false
	_stream = false
	_code = 0
	_bytes = 0
	_buffer.clear()
	_event_lines.clear()
	_reply = ""
	_model = "unknown"
	_usage = {}
	_truncated = false
	_first_token_ms = -1
	_last_partial_ms = 0
	_preparation_network_ms = -1
	var payload := {"model": "npc-local", "messages": messages, "stream": not preparation,
		"temperature": 0.35,
		"chat_template_kwargs": {"enable_thinking": false}, "reasoning_effort": "none",
		"max_tokens": 1 if preparation else clampi(int(options.get("reply_tokens", 128)), 128, 192), "cache_prompt": true}
	if options.get("response_format") is Dictionary: payload["response_format"] = options.response_format.duplicate(true)
	if not preparation: payload["stream_options"] = {"include_usage": true}
	_payload = JSON.stringify(payload) if options.is_empty() else JSON.stringify(payload, "", false)
	if preparation:
		_client = null
		_preparation_worker = PreparationWorker.new()
		_preparation_thread = Thread.new()
		_worker_id = _active
		var prepared := _preparation_thread.start(_preparation_worker.run.bind(_payload, int(timeout_seconds * 1000.0), LOCAL_PORT))
		if prepared != OK:
			_preparation_thread = null
			_preparation_worker = null
			_worker_id = 0
			_active = 0
			_preparing = false
			return {"ok": false, "error": "Не удалось подготовить локальную модель (%d)." % prepared}
		return {"ok": true, "request_id": _active}
	_client = HTTPClient.new()
	_client.blocking_mode_enabled = false
	_client.read_chunk_size = 4096
	var error := _client.connect_to_host("127.0.0.1", LOCAL_PORT)
	if error != OK:
		_client.close()
		_active = 0
		_preparing = false
		return {"ok": false, "error": "Не удалось отправить запрос локальной модели (%d)." % error}
	return {"ok": true, "request_id": _active}


func cancel(request_id: int) -> void:
	if request_id == 0 or request_id != _active: return
	_finish("Запрос отменён.")


func _process(_delta: float) -> void:
	_collect_preparation()
	if _active == 0: return
	if Time.get_ticks_msec() - _started >= int(timeout_seconds * 1000.0):
		_finish("Модель не ответила вовремя. Можно повторить запрос.")
		return
	if _preparing: return
	if _headers_seen and _client.get_status() in [HTTPClient.STATUS_CONNECTED, HTTPClient.STATUS_DISCONNECTED]:
		_body_complete()
		return
	var error := _client.poll()
	if error != OK:
		_finish("Поток ответа прервался. Можно повторить сообщение." if _stream and _headers_seen \
			else "Локальная модель недоступна. Запусти start_npc_model01.ps1 и повтори отправку.")
		return
	if _client.get_status() == HTTPClient.STATUS_CONNECTED and not _sent:
		var sent := _client.request(HTTPClient.METHOD_POST, "/v1/chat/completions",
			PackedStringArray(["Content-Type: application/json"]), _payload)
		if sent != OK:
			_finish("Не удалось отправить запрос локальной модели.")
			return
		_sent = true
		return
	if not _headers_seen and _client.has_response():
		_headers_seen = true
		_code = _client.get_response_code()
		for header: String in _client.get_response_headers():
			if header.to_lower().begins_with("content-type:"):
				_stream = header.to_lower().contains("text/event-stream")
		if _code != 200:
			_finish("Локальная модель вернула ошибку HTTP %d. Повтори позже." % _code)
			return
		if _client.get_response_body_length() > (131072 if _stream else 65536):
			_finish("Ответ модели превысил допустимый размер.")
			return
	if _client.get_status() == HTTPClient.STATUS_BODY:
		# At most 8 KiB per engine frame; neither network waits nor unbounded reads.
		for i in 2:
			if _client.get_status() != HTTPClient.STATUS_BODY: break
			var chunk := _client.read_response_body_chunk()
			if chunk.is_empty(): break
			_bytes += chunk.size()
			if _bytes > (131072 if _stream else 65536):
				_finish("Ответ модели превысил допустимый размер.")
				return
			_buffer.append_array(chunk)
			if _stream and _consume_events(): return
	elif _client.get_status() == HTTPClient.STATUS_DISCONNECTED and not _headers_seen:
		_finish("Локальная модель недоступна. Запусти start_npc_model01.ps1 и повтори отправку.")


func _decode(text: String) -> Variant:
	var parser := JSON.new()
	return parser.data if parser.parse(text) == OK else null


func _consume_events() -> bool:
	while true:
		var newline := _buffer.find(10)
		if newline < 0: break
		# Decode only complete lines, so HTTP chunks cannot split UTF-8 characters.
		var line := _buffer.slice(0, newline).get_string_from_utf8().trim_suffix("\r")
		_buffer = _buffer.slice(newline + 1)
		if line.is_empty():
			if not _event_lines.is_empty():
				var data := "\n".join(_event_lines)
				_event_lines.clear()
				if _consume_event(data): return true
		elif line.begins_with("data:"):
			_event_lines.append(line.trim_prefix("data:").trim_prefix(" "))
	if _buffer.size() > 16384:
		_finish("Ответ модели превысил допустимый размер события.")
		return true
	return false


func _consume_event(data: String) -> bool:
	if data.strip_edges() == "[DONE]":
		_finish()
		return true
	var decoded: Variant = _decode(data)
	if not decoded is Dictionary or not decoded.get("choices") is Array:
		_finish("Локальная модель вернула некорректный поток ответа.")
		return true
	_model = str(decoded.get("model", _model))
	if decoded.get("usage") is Dictionary: _usage = decoded.usage
	for choice: Variant in decoded.choices:
		if not choice is Dictionary or not choice.get("delta") is Dictionary:
			_finish("Локальная модель вернула некорректный поток ответа.")
			return true
		if str(choice.get("finish_reason", "")) == "length": _truncated = true
		var content: Variant = choice.delta.get("content", "")
		if content == null: continue
		if not content is String:
			_finish("Локальная модель вернула некорректный поток ответа.")
			return true
		if str(content).is_empty(): continue
		_reply += str(content)
		if _reply.length() > MAX_REPLY:
			_finish("Ответ модели пуст или слишком длинный.")
			return true
		var now := Time.get_ticks_msec()
		if _first_token_ms < 0: _first_token_ms = now - _started
		if _last_partial_ms == 0 or now - _last_partial_ms >= 60:
			_last_partial_ms = now
			var id := _active
			partial.emit(id, _reply, _stats())
			if _active != id: return true
	return false


func _body_complete() -> void:
	if _stream:
		_finish("Поток ответа прервался. Можно повторить сообщение.")
		return
	var decoded: Variant = _decode(_buffer.get_string_from_utf8())
	if not decoded is Dictionary or not decoded.get("choices") is Array or decoded.choices.is_empty():
		_finish("Локальная модель вернула некорректный ответ.")
		return
	var choice: Variant = decoded.choices[0]
	if not choice is Dictionary or not choice.get("message") is Dictionary \
			or not choice.message.get("content") is String:
		_finish("Локальная модель вернула некорректный ответ.")
		return
	_reply = str(choice.message.content)
	_truncated = str(choice.get("finish_reason", "")) == "length"
	_model = str(decoded.get("model", "unknown"))
	if decoded.get("usage") is Dictionary: _usage = decoded.usage
	_finish()


func _stats() -> Dictionary:
	return {"elapsed_ms": Time.get_ticks_msec() - _started, "http_code": _code,
		"preparation": _preparing,
		"threaded_preparation": _preparing,
		"preparation_network_ms": _preparation_network_ms,
		"bytes": _bytes, "first_token_ms": _first_token_ms, "streaming": _stream,
		"truncated": _truncated, "model": _model, "usage": _usage}


func _finish(failure: String = "") -> void:
	if _active == 0: return
	var id := _active
	var reply := _reply.strip_edges()
	if failure.is_empty() and (reply.is_empty() or reply.length() > MAX_REPLY):
		failure = "Ответ модели пуст или слишком длинный."
	var stats := _stats()
	var was_preparing := _preparing
	_active = 0 # Clear/close before emitting: callbacks may start another request.
	_preparing = false
	var cleanup := Time.get_ticks_usec()
	if _client != null: _client.close()
	if was_preparing and _preparation_worker != null: _preparation_worker.cancel()
	stats["cleanup_ms"] = float(Time.get_ticks_usec() - cleanup) / 1000.0
	stats["elapsed_ms"] = Time.get_ticks_msec() - _started
	if int(_startup_preparation.get("request_id", 0)) == id:
		_startup_preparation["finished"] = true
		_startup_preparation["failure"] = failure
		_startup_preparation["stats"] = stats.duplicate(true)
	finished.emit(id, reply if failure.is_empty() else "", failure, stats)


func _collect_preparation() -> void:
	if _preparation_thread == null or _preparation_thread.is_alive(): return
	var result: Variant = _preparation_thread.wait_to_finish() # Already complete.
	var id := _worker_id
	_preparation_thread = null
	_preparation_worker = null
	_worker_id = 0
	if id != _active or not _preparing: return
	if not result is Dictionary:
		_finish("Не удалось подготовить локальную модель.")
		return
	_code = int(result.http_code)
	_buffer = result.body
	_bytes = _buffer.size()
	_preparation_network_ms = int(result.network_elapsed_ms)
	if not str(result.failure).is_empty(): _finish(str(result.failure))
	else: _body_complete()


func _exit_tree() -> void:
	if _preparation_worker != null: _preparation_worker.cancel()
	if _preparation_thread != null:
		_preparation_thread.wait_to_finish() # Nonblocking worker observes cancel flag.
		_preparation_thread = null
		_preparation_worker = null
	if _client != null: _client.close()
