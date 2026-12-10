extends Node
#---
#Настройки запуска, сервер
const PYTHON_EXE := "C:/Users/Alice/AppData/Local/Python/pythoncore-3.15-64/python.exe"
const API_HOST := "127.0.0.1"
const API_PORT := 8765

var _server_pid: int = -1
#---
#Старт сервера
func _ready() -> void:
	# Не даём игре закрыться мгновенно без отработки выхода
	get_tree().set_auto_accept_quit(false)

	if await _is_server_alive():
		print("Сервер db_api уже запущен, новый процесс не нужен.")
		return

	var script_path := ProjectSettings.globalize_path("res://tools/db_api.py")
	if not FileAccess.file_exists(PYTHON_EXE):
		push_error("Не найден python.exe: " + PYTHON_EXE)
		return
	if not FileAccess.file_exists(script_path):
		push_error("Не найден db_api.py: " + script_path)
		return

	_server_pid = OS.create_process(PYTHON_EXE, PackedStringArray([script_path]), false)
	if _server_pid <= 0:
		push_error("Не удалось запустить db_api.py")
		_server_pid = -1
		return

	print("Запущен db_api.py, PID: ", _server_pid)
	await _wait_until_ready()
#---
#Проверка жизнеспособности сервера
func _is_server_alive() -> bool:
	var req := HTTPRequest.new()
	req.timeout = 0.5
	add_child(req)

	var err := req.request("http://%s:%d/progress" % [API_HOST, API_PORT])
	if err != OK:
		req.queue_free()
		return false

	var response = await req.request_completed
	req.queue_free()

	var result_code: int = response[0]
	var status_code: int = response[1]
	return result_code == HTTPRequest.RESULT_SUCCESS and status_code >= 200 and status_code < 500
#---
#Ожидание Python-сервера
func _wait_until_ready(max_attempts: int = 20) -> void:
	for _i in range(max_attempts):
		if await _is_server_alive():
			return
		await get_tree().create_timer(0.15).timeout
	push_warning("Сервер db_api пока не ответил, но процесс запущен.")
#---
#Остановка процесса и закрытие сервера
func _stop_server() -> void:
	if _server_pid > 0:
		print("Останавливаем db_api.py, PID: ", _server_pid)
		OS.kill(_server_pid)
		_server_pid = -1


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_stop_server()
		get_tree().quit()
#---
