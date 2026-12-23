class_name BootOverlay
extends CanvasLayer
## 启动加载层：同一张启动图上显示真实进度。

const BAR_W := 412.0
const BAR_H := 16.0

var _label: Label
var _fill: ColorRect
var _pct: float = 0.0


func _ready() -> void:
	layer = 100
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture = load("res://textures/splash_boot.png")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)

	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 28)
	GameFonts.apply_display(_label)
	_label.add_theme_color_override("font_color", Color(0.86, 0.96, 1.0))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	_label.add_theme_constant_override("outline_size", 6)
	_label.anchor_left = 0.5
	_label.anchor_right = 0.5
	_label.anchor_top = 1.0
	_label.anchor_bottom = 1.0
	_label.offset_left = -220
	_label.offset_right = 220
	_label.offset_top = -148
	_label.offset_bottom = -108
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_label)

	var slot := Panel.new()
	slot.anchor_left = 0.5
	slot.anchor_right = 0.5
	slot.anchor_top = 1.0
	slot.anchor_bottom = 1.0
	slot.offset_left = -BAR_W * 0.5
	slot.offset_right = BAR_W * 0.5
	slot.offset_top = -96
	slot.offset_bottom = -96 + BAR_H
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.08, 0.10, 0.72)
	style.border_color = Color(0.55, 0.82, 0.90, 0.85)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	slot.add_theme_stylebox_override("panel", style)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(slot)

	_fill = ColorRect.new()
	_fill.color = Color(0.28, 0.86, 0.95, 0.95)
	_fill.position = Vector2(2, 2)
	_fill.size = Vector2(0, BAR_H - 4)
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(_fill)

	set_progress(0.0)


func set_progress(ratio: float, stage: String = "LOADING") -> void:
	_pct = clampf(ratio, 0.0, 1.0)
	if _label:
		_label.text = "%s  %d%%" % [stage, int(round(_pct * 100.0))]
	if _fill:
		_fill.size.x = (BAR_W - 4.0) * _pct


func finish() -> void:
	set_progress(1.0)
	await get_tree().process_frame
	queue_free()
