extends Node
#---
#адрес локального сервера
const API_BASE := "http://127.0.0.1:8765"
#---
#Запросы к БД
func _send_json_request(path: String, method: HTTPClient.Method, payload = null) -> Dictionary:
	var req := HTTPRequest.new()
	add_child(req)

	var headers := PackedStringArray(["Content-Type: application/json; charset=utf-8"])
	var body_str := ""
	if payload != null:
		body_str = JSON.stringify(payload)

	var err := req.request(API_BASE + path, headers, method, body_str)
	if err != OK:
		push_error("Ошибка запуска HTTP-запроса к %s: код %d" % [path, err])
		req.queue_free()
		return {"ok": false, "data": null}

	var response = await req.request_completed #асинхрон - ждем ответ от БД
	req.queue_free()

	var result_code: int = response[0]
	var status_code: int = response[1]
	var raw_body: PackedByteArray = response[3]

	if result_code != HTTPRequest.RESULT_SUCCESS or status_code < 200 or status_code >= 300:
		push_error("Сервер БД вернул ошибку на %s (result=%d, status=%d)" % [path, result_code, status_code])
		return {"ok": false, "data": null}

	var text := raw_body.get_string_from_utf8()
	var parsed = JSON.parse_string(text)
	return {"ok": true, "data": parsed}
#---
#Сохранение прогресса
func save_progress(unlocked_ids: Array[String]) -> void:
	#асинхрон - ждем все ли хорошо
	var res := await _send_json_request("/progress", HTTPClient.METHOD_POST, unlocked_ids)
	if res["ok"]:
		print("Прогресс сохранён в БД: ", unlocked_ids)
#---
#Загрузка прогресса
func load_progress() -> Array[String]:
	var result: Array[String] = []
	#асинхрон - ждем все ли хорошо
	var res := await _send_json_request("/progress", HTTPClient.METHOD_GET)
	if not res["ok"]:
		return result

	if typeof(res["data"]) == TYPE_ARRAY:
		for item in res["data"]:
			result.append(str(item))

	print("Прогресс загружен из БД: ", result)
	return result
#---
'''
# Очистка прогресса в БД (отправляем пустой список) - не нужно
func reset_progress() -> void:
	var res := await _send_json_request("/progress", HTTPClient.METHOD_POST, [])
	if res["ok"]:
		print("Сохранение в БД очищено.")
'''
