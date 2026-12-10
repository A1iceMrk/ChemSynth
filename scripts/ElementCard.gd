extends PanelContainer
#---
#Сигналы и текстовые поля
#При нажатии - ответ от родительского файла 
signal card_clicked(element_id: String)
signal card_info_requested(element_id: String)

#Сыллка на наименование
@onready var title_label: Label = $VBoxContainer/TitleLabel
@onready var formula_label: Label = $VBoxContainer/FormulaLabel
#---
#Состояние карточки
var element_id: String = ""
var is_selected: bool = false:
	set(value):
		is_selected = value
		_update_visual_state()
#---
#Настраиванем карточку (инициализация)
func setup(p_element_id: String, el_name: String, formula: String = "", desc: String = "") -> void:
	element_id = p_element_id
	title_label.text = el_name
	formula_label.text = formula
	formula_label.visible = formula != ""
	tooltip_text = desc
	_update_visual_state()
#---
#Обработка нажатия на кнопки мыши и подсветка
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			card_clicked.emit(element_id)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			card_info_requested.emit(element_id)
			accept_event()
			
func set_selected(selected: bool) -> void:
	if selected:
		modulate = Color(1.0, 0.85, 0.42, 1.0)
	else:
		modulate = Color(1.0, 1.0, 1.0, 1.0)

#Обновление карточки с цветом
func _update_visual_state() -> void:
	modulate = Color(1.25, 1.25, 0.85, 1.0) if is_selected else Color(1.0, 1.0, 1.0, 1.0)
#---
