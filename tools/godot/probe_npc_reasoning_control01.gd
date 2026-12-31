extends "res://scripts/npc/local_model01.gd"
## Diagnostic only: a bounded thought phase, then the server's real control API.
## The separate reasoning field is not retained. Purported final replies remain
## verbatim and can contain spilled analysis; this profile failed that check.
## No supplied final replies. Exact tested source archived with its hash.
var _completion_id := ""
var _reason_started := -1
var _reason_chars := 0
var _control_issued := false
var _control_result: Dictionary = {}
var _control_http: HTTPRequest

func start(messages: Array) -> Dictionary:
	if busy(): return super.start(messages)
	if is_instance_valid(_control_http):
		_control_http.cancel_request()
		_control_http.queue_free()
	_completion_id = ""
	_reason_started = -1
	_reason_chars = 0
	_control_issued = false
	_control_result = {}
	var result := super.start(messages)
	if bool(result.get("ok", false)):
		var payload: Dictionary = JSON.parse_string(_payload)
		payload.chat_template_kwargs.enable_thinking = true
		payload.erase("reasoning_effort")
		payload.reasoning_control = true
		payload.max_tokens = 256
		_payload = JSON.stringify(payload)
	return result

func _consume_event(data: String) -> bool:
	if data.strip_edges() != "[DONE]":
		var decoded: Variant = _decode(data)
		if decoded is Dictionary:
			if decoded.get("id") is String: _completion_id = str(decoded.id)
			for choice: Variant in decoded.get("choices", []):
				if not choice is Dictionary or not choice.get("delta") is Dictionary: continue
				var thought: Variant = choice.delta.get("reasoning_content")
				if thought is String and not thought.is_empty():
					if _reason_started < 0: _reason_started = Time.get_ticks_msec()
					_reason_chars += thought.length()
	return super._consume_event(data)

func _process(delta: float) -> void:
	if _active != 0 and not _control_issued and not _completion_id.is_empty() \
		and _reason_started >= 0 and _reply.is_empty() and Time.get_ticks_msec() - _reason_started >= 2000:
		_control_issued = true
		var request_id := _active
		_control_http = HTTPRequest.new()
		_control_http.timeout = 5.0
		_control_http.body_size_limit = 8192
		add_child(_control_http)
		_control_http.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
			if _active != request_id: return
			var decoded: Variant = JSON.parse_string(body.get_string_from_utf8())
			_control_result = {"transport_result": result, "http_code": code,
				"success": decoded.get("success", false) if decoded is Dictionary else false})
		var error := _control_http.request("http://127.0.0.1:8086/v1/chat/completions/control",
			PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST,
			JSON.stringify({"id": _completion_id, "action": "reasoning_end"}))
		if error != OK: _control_result = {"request_error": error, "success": false}
	super._process(delta)

func _stats() -> Dictionary:
	var result := super._stats()
	result["reasoning_chars_not_retained"] = _reason_chars
	result["control_issued"] = _control_issued
	result["control_result"] = _control_result.duplicate(true)
	return result
