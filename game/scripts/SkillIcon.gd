class_name SkillIcon
extends Control
## 技能格子：切片图标 + 圆角框，冷却时压暗并显示进度条。

const ICON_PATHS := {
	"Q": "res://ui/ic_skill_q.png",
	"W": "res://ui/ic_skill_w.png",
	"E": "res://ui/ic_skill_e.png",
	"R": "res://ui/ic_skill_r.png",
}
const ICON_REGION := Rect2(60, 60, 400, 400)

var skill_key: String = "Q"
var skill_name: String = ""
var skill_type: int = 0
var accent: Color = Color(0.38, 0.86, 0.94)
var cooldown: float = 0.0
var cooldown_max: float = 1.0
var energy_ok: bool = true
var ready_skill: bool = true
var _icon: Texture2D = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(66, 66)
	size = Vector2(66, 66)
	_load_icon()
	set_process(true)


func _load_icon() -> void:
	var path: String = str(ICON_PATHS.get(skill_key, ICON_PATHS["Q"]))
	if not ResourceLoader.exists(path):
		_icon = null
		return
	var src: Texture2D = load(path)
	if src == null:
		_icon = null
		return
	var atlas := AtlasTexture.new()
	atlas.atlas = src
	atlas.region = ICON_REGION
	_icon = atlas


func set_skill(key: String, name: String, type: int, color: Color) -> void:
	skill_key = key
	skill_name = name
	skill_type = type
	accent = color
	_load_icon()
	queue_redraw()


func set_state(cd: float, cd_max: float, enough_energy: bool) -> void:
	cooldown = cd
	cooldown_max = maxf(0.01, cd_max)
	energy_ok = enough_energy
	ready_skill = cd <= 0.0 and enough_energy
	queue_redraw()


func _process(_delta: float) -> void:
	if cooldown > 0.0:
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var radius := minf(size.x, size.y) * 0.14
	_draw_round_rect(r, Color(0.035, 0.055, 0.068, 0.98), radius)
	var border := Color(0.32, 0.86, 0.92, 0.95) if ready_skill else Color(0.16, 0.28, 0.32, 0.92)
	_draw_round_rect_outline(r.grow(-0.8), border, radius, 1.6)
	_draw_round_rect_outline(r.grow(-3.2), Color(0.10, 0.18, 0.20, 0.55), maxf(2.0, radius - 2.0), 1.0)

	if _icon:
		var inset := size * 0.10
		draw_texture_rect(_icon, Rect2(inset, size - inset * 2.0), false)
	else:
		draw_circle(size * 0.5, minf(size.x, size.y) * 0.22, accent)

	if cooldown > 0.0:
		var ratio := clampf(cooldown / cooldown_max, 0.0, 1.0)
		_draw_round_rect(r, Color(0, 0, 0, 0.52), radius)
		var bar := Rect2(7, size.y - 8, size.x - 14, 3.5)
		draw_rect(bar, Color(0.08, 0.10, 0.12, 0.95))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * (1.0 - ratio), bar.size.y)), Color(0.95, 0.55, 0.18))
		var font := get_theme_default_font()
		var txt := "%.0f" % ceil(cooldown)
		var fs := int(clampf(size.y * 0.28, 12.0, 18.0))
		var ts := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		draw_string(font, size * 0.5 + Vector2(-ts.x * 0.5, ts.y * 0.35), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.95, 0.96, 0.94))
	elif not energy_ok:
		_draw_round_rect(r, Color(0.04, 0.07, 0.14, 0.40), radius)

	var font2 := get_theme_default_font()
	var key_size := int(clampf(size.y * 0.18, 10.0, 13.0))
	draw_string(font2, Vector2(6, 13), skill_key, HORIZONTAL_ALIGNMENT_LEFT, -1, key_size, Color(0.70, 0.88, 0.92))
	var ks := font2.get_string_size(skill_key, HORIZONTAL_ALIGNMENT_LEFT, -1, key_size)
	draw_string(font2, Vector2(size.x - ks.x - 6, size.y - 6), skill_key, HORIZONTAL_ALIGNMENT_LEFT, -1, key_size, Color(0.58, 0.74, 0.78))


func _draw_round_rect(rect: Rect2, color: Color, radius: float) -> void:
	var r := clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5)
	draw_rect(Rect2(rect.position + Vector2(r, 0), Vector2(rect.size.x - r * 2.0, rect.size.y)), color)
	draw_rect(Rect2(rect.position + Vector2(0, r), Vector2(rect.size.x, rect.size.y - r * 2.0)), color)
	draw_circle(rect.position + Vector2(r, r), r, color)
	draw_circle(Vector2(rect.end.x - r, rect.position.y + r), r, color)
	draw_circle(Vector2(rect.position.x + r, rect.end.y - r), r, color)
	draw_circle(rect.end - Vector2(r, r), r, color)


func _draw_round_rect_outline(rect: Rect2, color: Color, radius: float, width: float) -> void:
	var r := clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5)
	draw_line(rect.position + Vector2(r, 0), Vector2(rect.end.x - r, rect.position.y), color, width)
	draw_line(Vector2(rect.position.x, rect.position.y + r), Vector2(rect.position.x, rect.end.y - r), color, width)
	draw_line(Vector2(rect.end.x, rect.position.y + r), Vector2(rect.end.x, rect.end.y - r), color, width)
	draw_line(Vector2(rect.position.x + r, rect.end.y), Vector2(rect.end.x - r, rect.end.y), color, width)
	draw_arc(rect.position + Vector2(r, r), r, PI, PI * 1.5, 10, color, width)
	draw_arc(Vector2(rect.end.x - r, rect.position.y + r), r, PI * 1.5, TAU, 10, color, width)
	draw_arc(Vector2(rect.position.x + r, rect.end.y - r), r, PI * 0.5, PI, 10, color, width)
	draw_arc(rect.end - Vector2(r, r), r, 0.0, PI * 0.5, 10, color, width)
