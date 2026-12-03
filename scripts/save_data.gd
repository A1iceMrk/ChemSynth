extends Node

# Файл сохранения хранится в безопасной пользовательской папке приложения
const SAVE_PATH := "user://save_data.json"


func save_progress(unlocked_ids: Array[String]) -> void:
	# Собираем данные в словарь, чтобы в JSON был понятный ключ
	var data := {
		"unlocked_ids": unlocked_ids
	}

	# Переводим словарь в читаемый JSON с отступами
	var json_text := JSON.stringify(data, "\t")
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Не удалось открыть файл сохранения для записи: " + SAVE_PATH)
		return

	file.store_string(json_text)
	file.close()
	print("Прогресс сохранён: ", unlocked_ids)


func load_progress() -> Array[String]:
	var result: Array[String] = []

	# Если игрок запускает игру впервые, файла ещё нет
	if not FileAccess.file_exists(SAVE_PATH):
		return result

	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_error("Не удалось открыть файл сохранения для чтения: " + SAVE_PATH)
		return result

	var raw_text := file.get_as_text()
	file.close()

	var parsed = JSON.parse_string(raw_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("Файл сохранения повреждён, начинаем с чистого листа.")
		return result

	var saved_list = parsed.get("unlocked_ids", [])
	if typeof(saved_list) == TYPE_ARRAY:
		for item in saved_list:
			result.append(str(item))

	print("Прогресс загружен: ", result)
	return result

#На будущее
func reset_progress() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
		print("Сохранение удалено.")
