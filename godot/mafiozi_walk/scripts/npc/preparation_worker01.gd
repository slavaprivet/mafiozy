extends RefCounted
## One network-only worker. Never accesses scene nodes or mutates game state.
var _cancel_lock := Mutex.new()
var _cancelled := false

func cancel() -> void:
	_cancel_lock.lock()
	_cancelled = true
	_cancel_lock.unlock()

func _is_cancelled() -> bool:
	_cancel_lock.lock()
	var result := _cancelled
	_cancel_lock.unlock()
	return result

func run(payload: String, timeout_ms: int, port: int) -> Dictionary:
	var began := Time.get_ticks_msec()
	var client := HTTPClient.new()
	client.blocking_mode_enabled = false
	client.read_chunk_size = 4096
	var error := client.connect_to_host("127.0.0.1", port)
	if error != OK: return _done(client, began, 0, PackedByteArray(), "Локальная модель недоступна.")
	var sent := false
	var headers_seen := false
	var code := 0
	var expected := -1
	var body := PackedByteArray()
	while Time.get_ticks_msec() - began < timeout_ms:
		if _is_cancelled(): return _done(client, began, code, body, "Запрос отменён.")
		if headers_seen and client.get_status() in [HTTPClient.STATUS_CONNECTED, HTTPClient.STATUS_DISCONNECTED]:
			var failure := ""
			if expected >= 0 and expected != body.size(): failure = "Ответ локальной модели прервался."
			return _done(client, began, code, body, failure)
		if client.poll() != OK:
			return _done(client, began, code, body, "Соединение с локальной моделью прервалось.")
		if client.get_status() == HTTPClient.STATUS_CONNECTED and not sent:
			error = client.request(HTTPClient.METHOD_POST, "/v1/chat/completions",
				PackedStringArray(["Content-Type: application/json"]), payload)
			if error != OK: return _done(client, began, code, body, "Не удалось подготовить локальную модель.")
			sent = true
		if not headers_seen and client.has_response():
			headers_seen = true
			code = client.get_response_code()
			expected = client.get_response_body_length()
			if code != 200: return _done(client, began, code, body, "Локальная модель вернула ошибку HTTP %d. Повтори позже." % code)
			if expected > 65536: return _done(client, began, code, body, "Ответ модели превысил допустимый размер.")
		if client.get_status() == HTTPClient.STATUS_BODY:
			for i in 2:
				if client.get_status() != HTTPClient.STATUS_BODY: break
				var chunk := client.read_response_body_chunk()
				if chunk.is_empty(): break
				if body.size() + chunk.size() > 65536:
					return _done(client, began, code, body, "Ответ модели превысил допустимый размер.")
				body.append_array(chunk)
		elif client.get_status() == HTTPClient.STATUS_DISCONNECTED and not headers_seen:
			return _done(client, began, code, body, "Локальная модель недоступна.")
		OS.delay_msec(1) # Worker only; never the game's main thread.
	return _done(client, began, code, body, "Модель не ответила вовремя. Можно повторить запрос.")

func _done(client: HTTPClient, began: int, code: int, body: PackedByteArray, failure: String) -> Dictionary:
	client.close()
	return {"http_code": code, "body": body, "failure": failure,
		"network_elapsed_ms": Time.get_ticks_msec() - began}
