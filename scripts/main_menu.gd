extends Control

@onready var play_button: Button = $CenterContainer/VBoxContainer/PlayButton
@onready var quit_button: Button = $CenterContainer/VBoxContainer/QuitButton

@export var button_click_sfx: AudioStream

func _ready() -> void:
	play_button.pressed.connect(_on_play_pressed)
	quit_button.pressed.connect(_on_quit_pressed)


func _on_play_pressed() -> void:
	# Проигрываем звук клика через глобальный MusicManager
	MusicManager.play_sfx(button_click_sfx)
	# Небольшая пауза, чтобы звук успел зазвучать перед сменой сцены
	await get_tree().create_timer(0.06).timeout
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _on_quit_pressed() -> void:
	MusicManager.play_sfx(button_click_sfx)
	await get_tree().create_timer(0.06).timeout
	get_tree().quit()
