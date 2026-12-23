class_name AudioFX
extends Node
## 战斗音效：Kenney CC0 素材。用非定位播放，避免俯视镜头把声音拉得很小。

const POOL_SIZE := 18
const LIB := {
	"fire": ["res://audio/laserSmall_000.ogg", "res://audio/laserSmall_001.ogg", "res://audio/laserSmall_002.ogg"],
	"fire_heavy": ["res://audio/laserLarge_000.ogg", "res://audio/laserLarge_001.ogg"],
	"skill": ["res://audio/laserRetro_000.ogg", "res://audio/laserRetro_001.ogg"],
	"hit": ["res://audio/impactMetal_medium_000.ogg", "res://audio/impactMetal_medium_002.ogg"],
	"hit_heavy": ["res://audio/impactMetal_heavy_001.ogg", "res://audio/impactPunch_heavy_002.ogg"],
	"steel": ["res://audio/impactPlate_medium_000.ogg"],
	"brick": ["res://audio/impactWood_medium_001.ogg", "res://audio/impactMining_002.ogg"],
	"ice": ["res://audio/impactGlass_medium_001.ogg"],
	"explode": ["res://audio/lowFrequency_explosion_000.ogg", "res://audio/explosionCrunch_000.ogg"],
	"death": ["res://audio/explosionCrunch_002.ogg", "res://audio/lowFrequency_explosion_000.ogg"],
	"shield": ["res://audio/forceField_000.ogg"],
	"heal": ["res://audio/forceField_002.ogg"],
	"dash": ["res://audio/thrusterFire_000.ogg", "res://audio/thrusterFire_001.ogg"],
}

var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _cursor: int = 0


func _ready() -> void:
	_ensure_bus()
	for key in LIB.keys():
		var loaded: Array = []
		for path in LIB[key]:
			if ResourceLoader.exists(path):
				loaded.append(load(path))
		_streams[key] = loaded
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)


func play_at(key: String, _pos: Vector3, volume_db: float = 0.0) -> void:
	var list: Array = _streams.get(key, [])
	if list.is_empty():
		return
	var player := _pool[_cursor]
	_cursor = (_cursor + 1) % _pool.size()
	player.stop()
	player.stream = list[randi() % list.size()]
	player.pitch_scale = randf_range(0.94, 1.06)
	player.volume_db = volume_db + 3.0
	player.play()


func _ensure_bus() -> void:
	var master := AudioServer.get_bus_index("Master")
	if master != -1:
		AudioServer.set_bus_volume_db(master, 2.0)
	if AudioServer.get_bus_index("SFX") != -1:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), 4.0)
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, "SFX")
	AudioServer.set_bus_send(idx, "Master")
	AudioServer.set_bus_volume_db(idx, 4.0)
