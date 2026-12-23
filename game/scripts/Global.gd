extends Node
## 全局常量、地图数据与信号总线。作为 Autoload 单例使用（名称 Global）。

enum Tile { EMPTY, BRICK, STEEL, WATER, TREE, ICE, BASE }
enum Dir { UP, DOWN, LEFT, RIGHT }
enum Team { BLUE, RED }

const TEAM_COLORS := [Color(0.25, 0.6, 1.0), Color(1.0, 0.32, 0.25)]
const TEAM_NAMES := ["蓝队", "红队"]

const TILE_SIZE := 2.0
const MAP_COLS := 64
const MAP_ROWS := 64
const HALF_COLS := 31.5
const HALF_ROWS := 31.5

# 基地在地图上的格子坐标（左下 / 右上，对角布局）
const BLUE_BASE_TILE := Vector2i(3, 60)
const RED_BASE_TILE := Vector2i(60, 3)

# 基地高地：每侧独立概率出现。平台半径内平坦，向外平滑落到地面。格子玩法不变，只抬视觉高度。
const HIGHLAND_PLATEAU := 6.8
const HIGHLAND_SLOPE := 12.6
const HIGHLAND_CHANCE := 0.62
var highland_height: Array = [0.0, 0.0]

signal base_destroyed(team)
signal tank_killed(tank)
signal player_killed
signal game_over(winner)
signal message(text, duration)

var map: Array = []
var brick_mask: Array = []

var game: Node = null
var terrain_root: Node3D = null
var tank_root: Node3D = null
var bullet_root: Node3D = null
var fx_root: Node3D = null

const UI_CLICKS := [
	"res://audio/ui_click_001.ogg",
	"res://audio/ui_click_002.ogg",
	"res://audio/ui_click_003.ogg",
]
const UI_CONFIRM := "res://audio/ui_confirm.ogg"
const UI_BACK := "res://audio/ui_back.ogg"

var _ui_players: Array[AudioStreamPlayer] = []
var _ui_cursor: int = 0
var _ui_clicks: Array = []
var _ui_confirm: AudioStream
var _ui_back: AudioStream

const _GameFonts := preload("res://scripts/GameFonts.gd")

func _ready() -> void:
	_GameFonts.install()
	_setup_ui_audio()
	_pin_primary_fullscreen()
	init_map()


func play_ui(kind: String = "click") -> void:
	if _ui_players.is_empty():
		return
	var stream: AudioStream = null
	match kind:
		"confirm":
			stream = _ui_confirm
		"back":
			stream = _ui_back
		_:
			if not _ui_clicks.is_empty():
				stream = _ui_clicks[randi() % _ui_clicks.size()]
	if stream == null:
		return
	var player := _ui_players[_ui_cursor]
	_ui_cursor = (_ui_cursor + 1) % _ui_players.size()
	player.stop()
	player.stream = stream
	player.pitch_scale = randf_range(0.96, 1.05)
	player.volume_db = 1.0
	player.play()


func bind_ui_click(btn: BaseButton, kind: String = "click") -> void:
	if btn == null:
		return
	btn.pressed.connect(func() -> void:
		play_ui(kind)
	)


func _setup_ui_audio() -> void:
	_ensure_sfx_bus()
	for path in UI_CLICKS:
		if ResourceLoader.exists(path):
			_ui_clicks.append(load(path))
	if ResourceLoader.exists(UI_CONFIRM):
		_ui_confirm = load(UI_CONFIRM)
	if ResourceLoader.exists(UI_BACK):
		_ui_back = load(UI_BACK)
	for i in range(4):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_ui_players.append(p)


func _ensure_sfx_bus() -> void:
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


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_confine_mouse(true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_confine_mouse(false)


func _pin_primary_fullscreen() -> void:
	# 多显示器时只铺满主屏，避免窗口跑到副屏或跨屏。
	DisplayServer.window_set_current_screen(DisplayServer.SCREEN_PRIMARY)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	_confine_mouse(true)


func _confine_mouse(on: bool) -> void:
	# 全屏铺主屏时，系统仍可能让鼠标滑到副屏；锁在本窗口内才能边缘滚屏。
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED if on else Input.MOUSE_MODE_VISIBLE


func roll_highlands(highland_seed: int = -1) -> void:
	var rng := RandomNumberGenerator.new()
	if highland_seed >= 0:
		rng.seed = highland_seed
	else:
		rng.randomize()
	for i in range(2):
		if rng.randf() < HIGHLAND_CHANCE:
			highland_height[i] = rng.randf_range(2.55, 3.35)
		else:
			highland_height[i] = 0.0


func base_flat_pos(team: int) -> Vector3:
	var tile: Vector2i = BLUE_BASE_TILE if team == Team.BLUE else RED_BASE_TILE
	return Vector3((tile.x - HALF_COLS) * TILE_SIZE, 0.0, (tile.y - HALF_ROWS) * TILE_SIZE)


func _hill_height(pos: Vector3, center: Vector3, peak: float) -> float:
	var d := Vector2(pos.x - center.x, pos.z - center.z).length()
	if d <= HIGHLAND_PLATEAU:
		return peak
	if d >= HIGHLAND_SLOPE:
		return 0.0
	var t := (d - HIGHLAND_PLATEAU) / (HIGHLAND_SLOPE - HIGHLAND_PLATEAU)
	t = t * t * (3.0 - 2.0 * t)
	return peak * (1.0 - t)


func terrain_height(pos: Vector3) -> float:
	var hb := _hill_height(pos, base_flat_pos(Team.BLUE), float(highland_height[0]))
	var hr := _hill_height(pos, base_flat_pos(Team.RED), float(highland_height[1]))
	return maxf(hb, hr)


func with_terrain_height(pos: Vector3) -> Vector3:
	pos.y = terrain_height(pos)
	return pos


func init_map(highland_seed: int = -1) -> void:
	roll_highlands(highland_seed)
	Pathfinder.mark_dirty()
	map.clear()
	brick_mask.clear()
	for c in range(MAP_COLS):
		map.append([])
		brick_mask.append([])
		for r in range(MAP_ROWS):
			map[c].append(Tile.EMPTY)
			brick_mask[c].append(0)


func tile_to_world(col: int, row: int) -> Vector3:
	var pos := Vector3((col - HALF_COLS) * TILE_SIZE, 0.0, (row - HALF_ROWS) * TILE_SIZE)
	pos.y = terrain_height(pos)
	return pos


func world_to_tile(pos: Vector3) -> Vector2i:
	var col := int(round(pos.x / TILE_SIZE + HALF_COLS))
	var row := int(round(pos.z / TILE_SIZE + HALF_ROWS))
	return Vector2i(col, row)


func in_bounds(col: int, row: int) -> bool:
	return col >= 0 and col < MAP_COLS and row >= 0 and row < MAP_ROWS


func get_tile(col: int, row: int) -> int:
	if not in_bounds(col, row):
		return Tile.STEEL
	return map[col][row]


func set_tile(col: int, row: int, t: int) -> void:
	if in_bounds(col, row):
		map[col][row] = t
		if t == Tile.BRICK:
			brick_mask[col][row] = 15
		else:
			brick_mask[col][row] = 0
		Pathfinder.refresh_cell(col, row)


func dir_vec(d: int) -> Vector3:
	match d:
		Dir.UP: return Vector3(0, 0, -1)
		Dir.DOWN: return Vector3(0, 0, 1)
		Dir.LEFT: return Vector3(-1, 0, 0)
		Dir.RIGHT: return Vector3(1, 0, 0)
	return Vector3(0, 0, -1)


func blocks_tank(col: int, row: int) -> bool:
	if not in_bounds(col, row):
		return true
	var t: int = map[col][row]
	if t == Tile.BRICK:
		return brick_mask[col][row] != 0
	return t == Tile.STEEL or t == Tile.WATER or t == Tile.BASE


func blocks_bullet(col: int, row: int) -> bool:
	if not in_bounds(col, row):
		return true
	var t: int = map[col][row]
	if t == Tile.BRICK:
		return brick_mask[col][row] != 0
	return t == Tile.STEEL


func enemy_team(team: int) -> int:
	return Team.RED if team == Team.BLUE else Team.BLUE
