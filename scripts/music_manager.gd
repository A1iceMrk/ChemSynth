extends Node
#---
#Ссылки на аудио
@onready var bgm_player: AudioStreamPlayer = $BgmPlayer
@onready var sfx_player: AudioStreamPlayer = $SfxPlayer
#---
#Автозапуск фоновой музыки и воспроизведение звуковых эффектов
func _ready() -> void:
	# Автозапуск фоновой музыки, если она уже назначена в инспекторе
	if bgm_player.stream != null and not bgm_player.playing:
		bgm_player.play()

func play_sfx(stream: AudioStream, volume_db: float = 0.0) -> void:
	if stream == null:
		return
	sfx_player.stream = stream
	sfx_player.volume_db = volume_db
	sfx_player.play()
#---
#Громкость фоновой музыки
func set_volume_db(value_db: float) -> void:
	bgm_player.volume_db = value_db
#---
