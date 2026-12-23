class_name Minimap
extends Control
## 机甲底栏左下角小地图：俯视展示整张地图、双方坦克与基地。
## 静态地形缓存为一张像素贴图，仅在砖块变化时重建，避免每帧 4096 次 draw_rect。

const PANEL_SIZE := 210.0
const PAD := 6.0
var panel_size: float = PANEL_SIZE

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
	set_panel_size(PANEL_SIZE)
	_terrain_img = Image.create(Global.MAP_COLS, Global.MAP_ROWS, false, Image.FORMAT_RGBA8)
	_terrain_tex = ImageTexture.create_from_image(_terrain_img)
	_display_img = Image.create(Global.MAP_COLS, Global.MAP_ROWS, false, Image.FORMAT_RGBA8)
	_display_tex = ImageTexture.create_from_image(_display_img)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func set_panel_size(s: float) -> void:
	panel_size = maxf(120.0, s)
	size = Vector2(panel_size, panel_size)
	cell = (panel_size - PAD * 2) / float(Global.MAP_COLS)
	queue_redraw()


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
	draw_rect(Rect2(0, 0, w, w), Color(0.028, 0.042, 0.050, 0.98))
	draw_rect(Rect2(0.5, 0.5, w - 1, w - 1), Color(0.18, 0.32, 0.36, 0.95), false, 1.0)
	draw_rect(Rect2(PAD - 1, PAD - 1, s + 2, s + 2), Color(0.04, 0.07, 0.08, 1.0))
	# 一次绘制静态地形贴图，替代原先每帧 4096 个矩形
	draw_texture_rect(_display_tex if _display_tex else _terrain_tex, Rect2(PAD, PAD, s, s), false)
	var grid_col := Color(0.22, 0.38, 0.40, 0.28)
	for i in range(0, Global.MAP_COLS + 1, 8):
		var gx := PAD + float(i) * cell
		draw_line(Vector2(gx, PAD), Vector2(gx, PAD + s), grid_col, 1.0)
		var gy := PAD + float(i) * cell
		draw_line(Vector2(PAD, gy), Vector2(PAD + s, gy), grid_col, 1.0)
	var radar_c := Vector2(PAD + 16.0, PAD + s - 16.0)
	draw_circle(radar_c, 13.0, Color(0.05, 0.10, 0.12, 0.72))
	draw_arc(radar_c, 12.0, 0.0, TAU, 24, Color(0.28, 0.72, 0.76, 0.7), 1.2)
	draw_arc(radar_c, 7.0, 0.0, TAU, 20, Color(0.22, 0.52, 0.56, 0.55), 1.0)
	draw_circle(radar_c, 1.6, Color(0.40, 0.92, 0.90, 0.9))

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
		var col: Color = Color(0.35, 0.92, 0.88) if tank.team == Global.game.local_team else Color(0.95, 0.38, 0.28)
		var size := maxf(cell + 2.0, 6.0) if tank.is_player else maxf(cell, 4.0)
		var px := PAD + t.x * cell + cell * 0.5
		var py := PAD + t.y * cell + cell * 0.5
		if tank.is_player:
			draw_colored_polygon(PackedVector2Array([
				Vector2(px, py - size * 0.7),
				Vector2(px + size * 0.55, py + size * 0.5),
				Vector2(px - size * 0.55, py + size * 0.5),
			]), col)
		else:
			draw_colored_polygon(PackedVector2Array([
				Vector2(px, py - size * 0.65),
				Vector2(px + size * 0.5, py + size * 0.45),
				Vector2(px - size * 0.5, py + size * 0.45),
			]), col)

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

	var corner := Color(0.42, 0.78, 0.82, 0.85)
	for cx in [1.0, w - 9.0]:
		for cy in [1.0, w - 9.0]:
			draw_rect(Rect2(cx, cy, 8, 1.5), corner)
			draw_rect(Rect2(cx, cy, 1.5, 8), corner)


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
				return Color(0.18, 0.16, 0.14)
			return Color(0.72, 0.44, 0.28)
		Global.Tile.STEEL:
			return Color(0.62, 0.66, 0.70)
		Global.Tile.WATER:
			return Color(0.18, 0.46, 0.72)
		Global.Tile.TREE:
			return Color(0.20, 0.48, 0.26)
		Global.Tile.ICE:
			return Color(0.66, 0.84, 0.90)
		Global.Tile.BASE:
			return Color(0.52, 0.52, 0.54)
	return Color(0.18, 0.28, 0.20)
