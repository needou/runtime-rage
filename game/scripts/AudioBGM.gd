class_name AudioBGM
extends Node
## 大厅/选坦克与战斗两套循环配乐。电子、偏紧张，不用史诗交响。

const SELECT_PATH := "res://audio/bgm_select.ogg"
const BATTLE_PATH := "res://audio/bgm_battle.ogg"
const FADE_SEC := 0.45

var _player: AudioStreamPlayer
var _kind: String = ""
var _fade: Tween


func _ready() -> void:
	_ensure_bus()
	_player = AudioStreamPlayer.new()
	_player.bus = "Music"
	_player.volume_db = 0.0
	add_child(_player)


func play_select() -> void:
	_play("select", SELECT_PATH)


func play_battle() -> void:
	_play("battle", BATTLE_PATH)


func _play(kind: String, path: String) -> void:
	if _kind == kind and _player and _player.playing:
		return
	if not ResourceLoader.exists(path):
		return
	var stream := load(path)
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	_kind = kind
	if _fade and _fade.is_valid():
		_fade.kill()
	if _player.playing:
		_fade = create_tween()
		_fade.tween_property(_player, "volume_db", -28.0, FADE_SEC)
		_fade.tween_callback(func() -> void:
			_player.stop()
			_player.stream = stream
			_player.volume_db = -18.0
			_player.play()
		)
		_fade.tween_property(_player, "volume_db", 0.0, FADE_SEC)
	else:
		_player.stream = stream
		_player.volume_db = 0.0
		_player.play()


func _ensure_bus() -> void:
	if AudioServer.get_bus_index("Music") != -1:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), -7.0)
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, "Music")
	AudioServer.set_bus_send(idx, "Master")
	AudioServer.set_bus_volume_db(idx, -7.0)
