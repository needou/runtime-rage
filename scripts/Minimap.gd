class_name Minimap
extends Control
## Dota1 风格右下角小地图：俯视展示整张地图、双方坦克与基地。
## 静态地形缓存为一张像素贴图，仅在砖块变化时重建，避免每帧 4096 次 draw_rect。

const PANEL_SIZE := 210.0
const PAD := 12.0

var cell: float = 7.2
var _blink := 0.0
var _terrain_img: Image
var _terrain_tex: ImageTexture
var _terrain_dirty := true
var _display_img: Image
var _display_tex: ImageTexture


func _ready() -> void:
	# 需要接收点击以跳转视角，因此设为 STOP（仅小地图矩形范围）
	mouse_filter = Control.MOUSE_FILTER_STOP
	cell = (PANEL_SIZE - PAD * 2) / float(Global.MAP_COLS)
	size = Vector2(PANEL_SIZE, PANEL_SIZE)
	_terrain_img = Image.create(Global.MAP_COLS, Global.MAP_ROWS, false, Image.FORMAT_RGBA8)
	_terrain_tex = ImageTexture.create_from_image(_terrain_img)
	_display_img = Image.create(Global.MAP_COLS, Global.MAP_ROWS, false, Image.FORMAT_RGBA8)
	_display_tex = ImageTexture.create_from_image(_display_img)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func mark_terrain_dirty() -> void:
	_terrain_dirty = true


func _rebuild_terrain() -> void:
	for c in range(Global.MAP_COLS):
		for r in range(Global.MAP_ROWS):
			_terrain_img.set_pixel(c, r, _tile_color(c, r, Global.get_tile(c, r)))
	_terrain_tex.update(_terrain_img)
	_terrain_dirty = false


func _gui_input(event: InputEvent) -> void:
	if Global.game == null or Global.game.state != 1:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var col := int((event.position.x - PAD) / cell)
		var row := int((event.position.y - PAD) / cell)
		if col < 0 or col >= Global.MAP_COLS or row < 0 or row >= Global.MAP_ROWS:
			return
		var pos := Global.tile_to_world(col, row)
		if Global.game.camera_rig:
			Global.game.camera_rig.focus_on(pos)
		accept_event()


func _process(delta: float) -> void:
	_blink += delta
	if _terrain_dirty:
		_rebuild_terrain()
	_rebuild_display()
	queue_redraw()


func _draw() -> void:
	if Global.game == null or Global.game.state == 0:
		return
	var s := cell * Global.MAP_COLS
	var w := s + PAD * 2
	draw_rect(Rect2(0, 0, w, w), Color(0.03, 0.05, 0.06, 0.92))
	draw_rect(Rect2(2, 2, w - 4, w - 4), Color(0.18, 0.24, 0.19, 0.9))
	draw_rect(Rect2(PAD - 1, PAD - 1, s + 2, s + 2), Color(0.05, 0.08, 0.06, 1.0))
	# 一次绘制静态地形贴图，替代原先每帧 4096 个矩形
	draw_texture_rect(_display_tex if _display_tex else _terrain_tex, Rect2(PAD, PAD, s, s), false)

	# 基地
	for team in [Global.Team.BLUE, Global.Team.RED]:
		var b: Base = Global.game.get_base(team)
		if b == null or not is_instance_valid(b):
			continue
		if team != Global.game.local_team and not Global.game.is_world_visible(b.global_position):
			continue
		var bt := Global.world_to_tile(b.global_position)
		var col: Color = Global.TEAM_COLORS[team]
		var pulse := 0.7 + 0.3 * sin(_blink * 5.0)
		var bs := maxf(cell + 5.0, 8.0)
		draw_rect(Rect2(PAD + bt.x * cell + cell * 0.5 - bs * 0.5, PAD + bt.y * cell + cell * 0.5 - bs * 0.5, bs, bs), Color(col.r, col.g, col.b, pulse))

	# 坦克
	for tank in Global.game.tank_list:
		if not is_instance_valid(tank) or not tank.alive:
			continue
		if tank.team != Global.game.local_team and not Global.game.is_world_visible(tank.global_position):
			continue
		var t := Global.world_to_tile(tank.global_position)
		var col: Color = Global.TEAM_COLORS[tank.team]
		var size := maxf(cell + 2.0, 5.0) if tank.is_player else maxf(cell, 3.5)
		draw_rect(Rect2(PAD + t.x * cell + cell * 0.5 - size * 0.5, PAD + t.y * cell + cell * 0.5 - size * 0.5, size, size), col)
		if tank.is_player:
			draw_rect(Rect2(PAD + t.x * cell + cell * 0.5 - size * 0.5 - 1.5, PAD + t.y * cell + cell * 0.5 - size * 0.5 - 1.5, size + 3.0, size + 3.0), Color(1, 1, 1, 0.9), false)

	# 子弹
	if Global.bullet_root:
		for b in Global.bullet_root.get_children():
			if not is_instance_valid(b):
				continue
			if b.team != Global.game.local_team and not Global.game.is_world_visible(b.global_position):
				continue
			var t := Global.world_to_tile(b.global_position)
			var col := Color(1.0, 0.9, 0.4) if b.team == Global.Team.BLUE else Color(1.0, 0.4, 0.3)
			draw_rect(Rect2(PAD + t.x * cell + 2, PAD + t.y * cell + 2, 3, 3), col)

	var corner := Color(0.55, 0.65, 0.5, 0.9)
	for cx in [0.0, w - 10.0]:
		for cy in [0.0, w - 10.0]:
			draw_rect(Rect2(cx, cy, 10, 2), corner)
			draw_rect(Rect2(cx, cy, 2, 10), corner)


func _rebuild_display() -> void:
	if _display_img == null or _terrain_img == null:
		return
	var use_fog: bool = Global.game != null and Global.game.state == 1 and Global.game.vision != null
	var fog_col := Color(0.03, 0.045, 0.05)
	for r in range(Global.MAP_ROWS):
		for c in range(Global.MAP_COLS):
			var col := _terrain_img.get_pixel(c, r)
			if use_fog:
				var vis: float = Global.game.vision.tile_visibility(c, r)
				col = col.lerp(fog_col, (1.0 - vis) * 0.78)
			_display_img.set_pixel(c, r, col)
	_display_tex.update(_display_img)


func _tile_color(c: int, r: int, t: int) -> Color:
	match t:
		Global.Tile.BRICK:
			if Global.brick_mask[c][r] == 0:
				return Color(0.16, 0.14, 0.12)
			return Color(0.62, 0.38, 0.24)
		Global.Tile.STEEL:
			return Color(0.58, 0.62, 0.66)
		Global.Tile.WATER:
			return Color(0.16, 0.40, 0.68)
		Global.Tile.TREE:
			return Color(0.16, 0.42, 0.22)
		Global.Tile.ICE:
			return Color(0.62, 0.82, 0.88)
		Global.Tile.BASE:
			return Color(0.48, 0.48, 0.5)
	return Color(0.20, 0.32, 0.18)
