class_name SelectDecor
extends Control
## 选坦克机库背景：网格、大号编号、角标和地面线。

var big_text: String = "01"
var accent: Color = Color(0.35, 0.62, 0.95)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func set_decor(num: String, color: Color) -> void:
	big_text = num
	accent = color
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.018, 0.024, 0.028, 1.0))
	var grid := Color(0.10, 0.16, 0.18, 0.28)
	var step := 36.0
	var x := 0.0
	while x <= w:
		draw_line(Vector2(x, 0), Vector2(x, h), grid, 1.0)
		x += step
	var y := 0.0
	while y <= h:
		draw_line(Vector2(0, y), Vector2(w, y), grid, 1.0)
		y += step

	var font := get_theme_default_font()
	if GameFonts.display_font:
		font = GameFonts.display_font
	var fs := int(clampf(h * 0.42, 140.0, 280.0))
	var col := Color(accent.r, accent.g, accent.b, 0.16)
	draw_string(font, Vector2(w * 0.06, h * 0.52), big_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

	var mark := Color(accent.r, accent.g, accent.b, 0.55)
	var m := 18.0
	var arm := 22.0
	draw_line(Vector2(m, m + 28), Vector2(m, m + 28 + arm), mark, 2.0)
	draw_line(Vector2(m, m + 28), Vector2(m + arm, m + 28), mark, 2.0)
	draw_line(Vector2(m, h - m - 78), Vector2(m, h - m - 78 - arm), mark, 2.0)
	draw_line(Vector2(m, h - m - 78), Vector2(m + arm, h - m - 78), mark, 2.0)

	var floor_y := h - 86.0
	draw_line(Vector2(w * 0.08, floor_y), Vector2(w * 0.92, floor_y), Color(accent.r, accent.g, accent.b, 0.35), 1.5)
