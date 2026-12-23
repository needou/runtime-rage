class_name VisionFog
extends Node3D
## 战争迷雾：己方坦克提供视野，离开后短暂保留，再重新被雾盖住。

const LINGER := 10.0
const FADE := 1.4
const TANK_RADIUS := 11.0
const BASE_RADIUS := 8.5
const MAP_SPAN := float(Global.MAP_COLS) * Global.TILE_SIZE

var vis_tex: ImageTexture
var fog_tex: ImageTexture

var _img: Image
var _fog_img: Image
var _last_seen: PackedFloat32Array = PackedFloat32Array()
var _now: float = 0.0
var _overlay: MeshInstance3D
var _mat: ShaderMaterial
var _active := false

const FOG_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D vis_tex : filter_linear, repeat_disable;
uniform float map_span = 128.0;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = (world_pos.xz + vec2(map_span * 0.5)) / map_span;
	float vis = 0.0;
	if (uv.x >= 0.0 && uv.x <= 1.0 && uv.y >= 0.0 && uv.y <= 1.0) {
		vis = texture(vis_tex, uv).r;
	} else {
		// 地图外是封边树林和远雾，不叠战争迷雾，避免边界被涂黑
		vis = 1.0;
	}
	float fog = 1.0 - vis;
	ALBEDO = vec3(0.035, 0.048, 0.055);
	ALPHA = fog * 0.90;
}
"""


func _ready() -> void:
	_last_seen.resize(Global.MAP_COLS * Global.MAP_ROWS)
	_last_seen.fill(-999.0)
	_img = Image.create(Global.MAP_COLS, Global.MAP_ROWS, false, Image.FORMAT_RGBA8)
	_fog_img = Image.create(Global.MAP_COLS, Global.MAP_ROWS, false, Image.FORMAT_RGBA8)
	vis_tex = ImageTexture.create_from_image(_img)
	fog_tex = ImageTexture.create_from_image(_fog_img)
	_build_overlay()
	set_active(false)


func _build_overlay() -> void:
	_overlay = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(220.0, 220.0)
	_overlay.mesh = plane
	_overlay.position = Vector3(0.0, 5.6, 0.0)
	_overlay.extra_cull_margin = 64.0
	_overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shader := Shader.new()
	shader.code = FOG_SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = shader
	_mat.set_shader_parameter("vis_tex", vis_tex)
	_mat.set_shader_parameter("map_span", MAP_SPAN)
	_overlay.material_override = _mat
	add_child(_overlay)


func set_active(on: bool) -> void:
	_active = on
	visible = on
	if _overlay:
		_overlay.visible = on
	if on:
		reset()


func reset() -> void:
	_now = 0.0
	_last_seen.fill(-999.0)
	_rebuild_texture()


func tick(delta: float, game: Node) -> void:
	if not _active or game == null:
		return
	_now += delta
	_reveal_from_game(game)
	_rebuild_texture()


func is_visible_world(pos: Vector3) -> bool:
	if not _active:
		return true
	var t := Global.world_to_tile(pos)
	return tile_visibility(t.x, t.y) > 0.18


func tile_visibility(col: int, row: int) -> float:
	if not Global.in_bounds(col, row):
		return 0.0
	var age := _now - _last_seen[_idx(col, row)]
	if age <= LINGER:
		return 1.0
	if age >= LINGER + FADE:
		return 0.0
	return 1.0 - (age - LINGER) / FADE


func _idx(col: int, row: int) -> int:
	return row * Global.MAP_COLS + col


func _reveal_from_game(game: Node) -> void:
	for tank in game.tank_list:
		if not is_instance_valid(tank) or not tank.alive:
			continue
		if tank.team != game.local_team:
			continue
		_reveal_world(tank.global_position, TANK_RADIUS)
	var base: Base = game.get_base(game.local_team)
	if base != null and is_instance_valid(base) and base.alive:
		_reveal_world(base.global_position, BASE_RADIUS)


func _reveal_world(pos: Vector3, radius_tiles: float) -> void:
	var center := Global.world_to_tile(pos)
	var r := int(ceil(radius_tiles))
	var r2 := radius_tiles * radius_tiles
	for c in range(center.x - r, center.x + r + 1):
		for row in range(center.y - r, center.y + r + 1):
			if not Global.in_bounds(c, row):
				continue
			var dx := float(c - center.x)
			var dy := float(row - center.y)
			if dx * dx + dy * dy <= r2:
				_last_seen[_idx(c, row)] = _now


func _rebuild_texture() -> void:
	for row in range(Global.MAP_ROWS):
		for col in range(Global.MAP_COLS):
			var vis := tile_visibility(col, row)
			_img.set_pixel(col, row, Color(vis, vis, vis))
			var fog_a := int(round((1.0 - vis) * 210.0))
			_fog_img.set_pixel(col, row, Color8(8, 12, 14, fog_a))
	vis_tex.update(_img)
	fog_tex.update(_fog_img)
