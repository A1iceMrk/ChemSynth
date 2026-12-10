extends Control
#---
#Подгружаем сцены/файлы для дальнейшего использования (preload - подгружаем сразу (будет использоваться постоянно))
const API_BASE := "http://127.0.0.1:8765"
const ELEMENT_CARD_SCENE := preload("res://scenes/ElementCard.tscn")

@onready var container: Node = $MainLayout/LeftArea/StarterElementsContainer

@onready var encyclopedia_panel: Control = $MainLayout/EncyclopediaPanel
@onready var enc_title_label: Label = $MainLayout/EncyclopediaPanel/MarginContainer/VBoxContainer/TitleLabel
@onready var enc_formula_label: Label = $MainLayout/EncyclopediaPanel/MarginContainer/VBoxContainer/FormulaLabel
@onready var enc_desc_label: Label = $MainLayout/EncyclopediaPanel/MarginContainer/VBoxContainer/DescLabel
@onready var enc_close_button: Button = $MainLayout/EncyclopediaPanel/MarginContainer/VBoxContainer/CloseButton 
@onready var enc_known_list: Container = $MainLayout/EncyclopediaPanel/MarginContainer/VBoxContainer/ScrollContainer/KnownListContainer
#---
#Экспортируем звуки
@export var synth_sounds: Array[AudioStream] = []
@export var ui_click_sfx: AudioStream

#Создаем необходимые библиотеки и массивы
var elements: Dictionary = {}
var recipes: Array = []
var selected_ids: Array[String] = []
var cards_by_id: Dictionary = {}
var unlocked_ids: Array[String] = []
#---
#Функция запускаемая при старте (вход)
func _ready() -> void:
	randomize()
	set_process_input(true) #обработка ввода
	#Прячем энциклопедию
	encyclopedia_panel.hide()
	enc_close_button.pressed.connect(_close_encyclopedia)
	
	var loaded := await load_elements_data() #асинхрон - ждем ответа от функции (игра не останавливается)
	if not loaded:
		return
	await render_starter_elements() #асинхрон - ждем когда загрузится
#---
#Сервер + БД
func _http_get_json(path: String):
	var req := HTTPRequest.new()
	add_child(req)

	var err := req.request(API_BASE + path)
	if err != OK:
		push_error("Не удалось отправить запрос на %s (код %d)" % [path, err])
		req.queue_free()
		return null

	var response = await req.request_completed #асинхрон - ждем ответа от сервера
	req.queue_free()

	var result_code: int = response[0]
	var status_code: int = response[1]
	var raw_body: PackedByteArray = response[3]

	if result_code != HTTPRequest.RESULT_SUCCESS or status_code != 200:
		push_error("Ошибка ответа от %s (result=%d, status=%d)" % [path, result_code, status_code])
		return null

	return JSON.parse_string(raw_body.get_string_from_utf8())
	
#Функция проверки загрузки БД
func load_elements_data() -> bool:
	#Поиск файла
	var raw_elements = await _http_get_json("/elements") #асинхрон
	if typeof(raw_elements) != TYPE_ARRAY:
		push_error("Некорректный ответ /elements от сервера БД")
		return false
	
	var raw_recipes = await _http_get_json("/recipes") #асинхрон
	if typeof(raw_recipes) != TYPE_ARRAY:
		push_error("Некорректный ответ /recipes от сервера БД")
		return false

	elements.clear()
	for item in raw_elements:
		if typeof(item) == TYPE_DICTIONARY and item.has("id"):
			var el_id := str(item["id"])
			elements[el_id] = item

	recipes = raw_recipes
	return true
#---
#Отрисовка карточек
func render_starter_elements() -> void:
	#Смотрим есть ли уже старые карточки (для появления новых сложных элементов)
	for child in container.get_children():
		child.queue_free()
	cards_by_id.clear()
	selected_ids.clear()
	unlocked_ids.clear()
	
	#Загружаем ранее открытые элементы (асинхрон - ждем данные)
	var saved_ids: Array[String] = await SaveData.load_progress()
	
	#Перебор элементов
	for element_id in elements.keys():
		var info: Dictionary = elements[element_id]
		var is_starter: bool = bool(info.get("starter", false))
		
		if is_starter and element_id not in unlocked_ids:
			unlocked_ids.append(element_id)
			_add_element_card(element_id)
			
	for saved_id in saved_ids:
		if elements.has(saved_id) and saved_id not in unlocked_ids:
			unlocked_ids.append(saved_id)
			_add_element_card(saved_id)
#---
#Обработчики нажатия и синтеза 
func _on_card_clicked(element_id: String) -> void:
	if not cards_by_id.has(element_id):
		return
	
	var card = cards_by_id[element_id]
	MusicManager.play_sfx(ui_click_sfx)
	
	#Второй раз нажали на элемент - сняли с него выбор
	if element_id in selected_ids:
		selected_ids.erase(element_id)
		card.is_selected = false
		print("Снят выбор с элемента: ", element_id)
		return
	
	#Обработка нажатия на один/два элемента и получение результата их синтеза	
	selected_ids.append(element_id)
	card.is_selected = true
	print("Выбран элемент: ", element_id, " | Выбрано сейчас: ", selected_ids)
	
	if selected_ids.size() == 2:
		var result_id := find_recipe_result(selected_ids[0], selected_ids[1])
		if result_id != "":
			print("Успешный синтез! ", selected_ids[0], " + ", selected_ids[1], " -> ", result_id)
			play_random_synth_sound()
			if result_id not in unlocked_ids:
				unlocked_ids.append(result_id)
				await SaveData.save_progress(unlocked_ids) #асинхрон - ждем подзагрузки нового элемента
			_add_element_card(result_id)
		else:
			print("Рецепт не найден для пары: ", selected_ids[0], " + ", selected_ids[1])
		_clear_selection()

#Нахождение элементов в рецептах
func find_recipe_result(first_id: String, second_id: String) -> String:
	for recipe in recipes:
		if typeof(recipe) != TYPE_DICTIONARY:
			continue
		var a := str(recipe.get("first_id", recipe.get("first", "")))
		var b := str(recipe.get("second_id", recipe.get("second", "")))
		var output := str(recipe.get("result_id", recipe.get("result", "")))
		if a != "" and b != "" and output != "":
			if (a == first_id and b == second_id) or (a == second_id and b == first_id):
				return output
	return ""
#---
#Создание новой карты и сброс выделения при неудачном рецепте
func _add_element_card(element_id: String) -> void:
	if cards_by_id.has(element_id):
		return
	if not elements.has(element_id):
		push_warning("Элемент не найден в базе: " + element_id)
		return

	var info: Dictionary = elements[element_id]
	var card := ELEMENT_CARD_SCENE.instantiate()
	var el_name: String = str(info.get("name", element_id))
	var formula: String = str(info.get("formula", ""))
	var desc: String = str(info.get("description", info.get("desc", "")))

	container.add_child(card)
	card.setup(element_id, el_name, formula, desc)
	card.card_clicked.connect(_on_card_clicked)
	card.card_info_requested.connect(_on_card_info_requested)
	cards_by_id[element_id] = card
	
	if encyclopedia_panel.visible:
		_refresh_encyclopedia_list(element_id)
	
#Убираем выделение
func _clear_selection() -> void:
	for id in selected_ids:
		if cards_by_id.has(id):
			cards_by_id[id].is_selected = false
	selected_ids.clear()
#---
#Энциклопедия
func _on_card_info_requested(element_id: String) -> void:
	if not elements.has(element_id):
		return

	if encyclopedia_panel.visible and enc_title_label.text == str(elements[element_id].get("name", element_id)):
		_close_encyclopedia()
		return

	_refresh_encyclopedia_list(element_id)
	_show_element_details(element_id)
	encyclopedia_panel.show()

#Список известных элементов
func _refresh_encyclopedia_list(selected_element_id: String = "") -> void:
	for child in enc_known_list.get_children():
		child.queue_free()

	for id in unlocked_ids:
		if not elements.has(id):
			continue
		var info: Dictionary = elements[id]
		var el_name: String = str(info.get("name", id))
		var formula: String = str(info.get("formula", ""))

		var btn := Button.new()
		btn.text = "%s (%s)" % [el_name, formula] if formula != "" else el_name
		btn.pressed.connect(_show_element_details.bind(id))
		enc_known_list.add_child(btn)

	if selected_element_id == "" and not unlocked_ids.is_empty():
		_show_element_details(unlocked_ids[0])
		
#Детали элементов списка в энциклопедии
func _show_element_details(element_id: String) -> void:
	if not elements.has(element_id):
		return
	var info: Dictionary = elements[element_id]
	enc_title_label.text = str(info.get("name", element_id))
	enc_formula_label.text = str(info.get("formula", ""))
	enc_desc_label.text = str(info.get("description", info.get("desc", "Описание пока отсутствует.")))
	
#Закрытие энциклопедии
func _close_encyclopedia() -> void:
	MusicManager.play_sfx(ui_click_sfx)
	encyclopedia_panel.hide()
#---
#Звук синтеза и глобальный ввод
func play_random_synth_sound() -> void:
	# Если в Инспекторе не закинули ни одного звука — ничего не делаем
	if synth_sounds.is_empty():
		return

	var idx := randi() % synth_sounds.size()
	var selected_sound: AudioStream = synth_sounds[idx]

	# Запускаем выбранный звук («буль буль» или «пш пш»)
	MusicManager.play_sfx(selected_sound)

#Менюшка
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if encyclopedia_panel.visible:
			encyclopedia_panel.visible = false
		else:
			get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
#--
