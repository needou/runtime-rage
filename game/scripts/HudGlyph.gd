class_name HudGlyph
extends Control
## 战斗 HUD 用的小图标，按截图顶栏和底栏分区绘制。

var kind: String = "map"
var tint: Color = Color(0.72, 0.84, 0.86)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func set_glyph(p_kind: String, p_tint: Color = Color(0.72, 0.84, 0.86)) -> void:
	kind = p_kind
	tint = p_tint
	queue_redraw()


func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := size * 0.5
	var k := s / 16.0
	match kind:
		"map":
			draw_rect(Rect2(c.x - 6 * k, c.y - 5 * k, 12 * k, 10 * k), tint, false, 1.4)
			draw_line(Vector2(c.x - 2 * k, c.y - 5 * k), Vector2(c.x - 2 * k, c.y + 5 * k), tint, 1.2)
			draw_line(Vector2(c.x + 2 * k, c.y - 5 * k), Vector2(c.x + 2 * k, c.y + 5 * k), tint, 1.2)
			draw_circle(Vector2(c.x + 3.2 * k, c.y + 1.4 * k), 1.5 * k, tint)
		"menu":
			for i in range(3):
				var y := c.y - 4.2 * k + float(i) * 4.2 * k
				draw_line(Vector2(c.x - 6 * k, y), Vector2(c.x + 6 * k, y), tint, 1.6)
		"allies":
			draw_circle(Vector2(c.x - 2.4 * k, c.y - 2.6 * k), 2.3 * k, tint)
			draw_circle(Vector2(c.x + 3.0 * k, c.y - 1.8 * k), 1.8 * k, Color(tint.r, tint.g, tint.b, 0.75))
			draw_arc(Vector2(c.x - 2.4 * k, c.y + 5.2 * k), 4.4 * k, PI, TAU, 12, tint, 1.5)
		"intel":
			draw_rect(Rect2(c.x - 5 * k, c.y - 6 * k, 10 * k, 12 * k), tint, false, 1.4)
			draw_line(Vector2(c.x - 2.6 * k, c.y - 2.4 * k), Vector2(c.x + 2.6 * k, c.y - 2.4 * k), tint, 1.2)
			draw_line(Vector2(c.x - 2.6 * k, c.y + 0.4 * k), Vector2(c.x + 2.6 * k, c.y + 0.4 * k), tint, 1.2)
			draw_line(Vector2(c.x - 2.6 * k, c.y + 3.2 * k), Vector2(c.x + 1.2 * k, c.y + 3.2 * k), tint, 1.2)
		"gold":
			draw_circle(c, 6.2 * k, Color(0.92, 0.74, 0.28))
			draw_circle(c, 4.2 * k, Color(0.78, 0.56, 0.16), false, 1.4)
			draw_line(Vector2(c.x, c.y - 2.4 * k), Vector2(c.x, c.y + 2.4 * k), Color(0.55, 0.36, 0.08), 1.4)
		"ally":
			draw_circle(Vector2(c.x, c.y - 2.4 * k), 2.6 * k, tint)
			draw_arc(Vector2(c.x, c.y + 5.4 * k), 4.6 * k, PI, TAU, 12, tint, 1.6)
		"atk":
			draw_line(Vector2(c.x - 5 * k, c.y + 4 * k), Vector2(c.x + 5 * k, c.y - 4 * k), tint, 1.6)
			draw_line(Vector2(c.x + 1.5 * k, c.y - 4.4 * k), Vector2(c.x + 5.2 * k, c.y - 4.0 * k), tint, 1.6)
			draw_line(Vector2(c.x + 5.2 * k, c.y - 4.0 * k), Vector2(c.x + 4.6 * k, c.y - 0.6 * k), tint, 1.6)
		"armor":
			var pts := PackedVector2Array([
				Vector2(c.x, c.y - 6 * k),
				Vector2(c.x + 5.4 * k, c.y - 3.2 * k),
				Vector2(c.x + 4.4 * k, c.y + 3.4 * k),
				Vector2(c.x, c.y + 6.2 * k),
				Vector2(c.x - 4.4 * k, c.y + 3.4 * k),
				Vector2(c.x - 5.4 * k, c.y - 3.2 * k),
			])
			draw_polyline(pts + PackedVector2Array([pts[0]]), tint, 1.4)
		"speed":
			draw_line(Vector2(c.x - 5 * k, c.y - 3 * k), Vector2(c.x + 1 * k, c.y - 3 * k), tint, 1.5)
			draw_line(Vector2(c.x - 5 * k, c.y), Vector2(c.x + 3 * k, c.y), tint, 1.5)
			draw_line(Vector2(c.x - 5 * k, c.y + 3 * k), Vector2(c.x + 1 * k, c.y + 3 * k), tint, 1.5)
			draw_line(Vector2(c.x + 2 * k, c.y - 4 * k), Vector2(c.x + 6 * k, c.y), tint, 1.5)
			draw_line(Vector2(c.x + 6 * k, c.y), Vector2(c.x + 2 * k, c.y + 4 * k), tint, 1.5)
		"range":
			draw_arc(c, 5.4 * k, 0.0, TAU, 20, tint, 1.4)
			draw_line(Vector2(c.x - 7 * k, c.y), Vector2(c.x + 7 * k, c.y), tint, 1.2)
			draw_line(Vector2(c.x, c.y - 7 * k), Vector2(c.x, c.y + 7 * k), tint, 1.2)
		"coin":
			draw_circle(c, 5.0 * k, Color(0.92, 0.74, 0.28))
			draw_arc(c, 3.2 * k, 0.0, TAU, 14, Color(0.62, 0.42, 0.10), 1.2)
		_:
			draw_circle(c, 3.0 * k, tint)
