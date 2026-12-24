class_name HUD
extends Control
## 角色选择（含 4 种坦克 3D 实时预览）、战斗 HUD、伤害飘字与结果界面。

const ROLE_MODELS := [
	"res://models/tank_heavy.glb",
	"res://models/tank_light.glb",
	"res://models/tank_twin.glb",
	"res://models/tank_wheeled.glb",
]

const VIEW_W := 1280.0
const VIEW_H := 720.0

# 机甲 HUD：深色金属板 + 青绿指示灯
const C_BG := Color(0.025, 0.040, 0.055, 0.94)
const C_PANEL := Color(0.055, 0.078, 0.095, 0.97)
const C_PANEL_DARK := Color(0.030, 0.045, 0.058, 0.97)
const C_GOLD := Color(0.97, 0.80, 0.40)
const C_GOLD_DIM := Color(0.62, 0.50, 0.26)
const C_CYAN := Color(0.38, 0.86, 0.94)
const C_CYAN_DIM := Color(0.22, 0.48, 0.56)
const C_TEXT := Color(0.92, 0.94, 0.92)
const C_MUTED := Color(0.62, 0.70, 0.72)
const C_GREEN := Color(0.42, 0.92, 0.50)
const C_RED := Color(1.0, 0.48, 0.42)
const C_HP := Color(0.92, 0.28, 0.24)
const C_ENERGY := Color(0.28, 0.72, 0.92)
const UI_DIR := "res://ui/"
const GEAR_ICONS := ["ic_item_armor.png", "ic_item_ap.png", "ic_item_engine.png", "ic_item_scope.png"]
const GEAR_COSTS := [150, 180, 160, 170]
const BAR_HP_REGION := Rect2(28, 45, 545, 97)
const BAR_EN_REGION := Rect2(28, 45, 544, 97)
const SHOP_CARD_REGION := Rect2(137, 104, 384, 448)
const ITEM_REGION := Rect2(60, 60, 400, 400)
const ITEM_SCOPE_REGION := Rect2(60, 20, 400, 400)
const _HudGlyph := preload("res://scripts/HudGlyph.gd")
const _SelectDecor := preload("res://scripts/SelectDecor.gd")
const CLASS_EN := ["DEFENSE CLASS", "SPEED CLASS", "FIREPOWER CLASS", "SUPPORT CLASS"]
const CAMO_NAMES := ["沙漠", "丛林", "夜战", "雪原"]
const CAMO_COLORS := [
	Color(0.78, 0.68, 0.48),
	Color(0.42, 0.52, 0.28),
	Color(0.30, 0.36, 0.40),
	Color(0.82, 0.86, 0.88),
]
const DEFAULT_CAMO := [1, 1, 0, 2]

var select_panel: Control = null
var select_role: int = 0
var select_camo: int = 1
var result_panel: Control = null
var message_label: Label = null
var _message_timer: float = 0.0

var role_name_label: Label = null
var role_tag_label: Label = null
var hp_fill: Control = null
var hp_text: Label = null
var energy_fill: Control = null
var energy_text: Label = null
var hp_bar_tex: TextureRect = null
var en_bar_tex: TextureRect = null
var self_hp_tex: TextureRect = null
var skill_boxes: Array = []
var skill_cd_labels: Array = []
var skill_name_labels: Array = []
var skill_cost_labels: Array = []
var skill_cd_masks: Array = []
var skill_mask_labels: Array = []

var current_player: Player = null
var gold_label: Label = null
var shop_panel: Control = null
var _damage_texts: Array = []
var _preview_pivots: Array = []
var _model_cache: Dictionary = {}
var portrait_panel: Panel = null
var portrait_preview: Control = null
var portrait_style_label: Label = null
var portrait_pivot: Node3D = null
var skill_grid: Control = null
var skill_icons: Array = []
var status_panel: Panel = null
var shop_hint: Label = null
var combat_root: Control = null
var bottom_bar: Panel = null
var hp_bar_w: float = 300.0
var hp_slot: Panel = null
var en_slot: Panel = null
var dmg_label: Label = null
var armor_label: Label = null
var speed_label: Label = null
var range_label: Label = null
var dmg_val: Label = null
var armor_val: Label = null
var speed_val: Label = null
var range_val: Label = null
var inv_panel: Panel = null
var inv_slots: Array = []
var inv_labels: Array = []
var minimap_rect: Rect2 = Rect2(8, 494, 210, 210)
var current_role: int = 0
var top_bar: Panel = null
var top_gold_label: Label = null
var top_ally_label: Label = null
var self_panel: Panel = null
var self_preview: Control = null
var self_name_label: Label = null
var self_tag_label: Label = null
var self_hp_fill: Control = null
var self_hp_bg: TextureRect = null
var self_hp_text: Label = null
var self_badge: Panel = null
var role_badge: Panel = null
var map_header: Label = null
var map_tab_label: Label = null
var vehicle_header: Label = null
var status_header: Label = null
var skill_header: Label = null
var shop_header: Label = null
var shop_key_label: Label = null
var portrait_level: Label = null
var shop_price_labels: Array = []
var shop_icon_rects: Array = []
var stat_icons: Array = []
var hp_bar_bg: TextureRect = null
var en_bar_bg: TextureRect = null
var top_menu_btns: Array = []
var gold_icon: Control = null
var ally_icon: Control = null
var overlay_panel: Panel = null
var overlay_kind: String = ""
var intel_log: Array = []
var self_pivot: Node3D = null
var self_dead_mask: ColorRect = null
var self_respawn_label: Label = null
var top_bar_line: ColorRect = null
var player_dead_ui: bool = false
var last_max_hp: float = 100.0
var last_max_energy: float = 100.0
var _overlay_acc: float = 0.0
const GEAR_IDS := ["armor", "damage", "speed", "range"]
const GEAR_NAMES := ["装甲板", "穿甲弹", "引擎", "瞄准镜"]
const _SkillIcon := preload("res://scripts/SkillIcon.gd")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_hud()
	get_viewport().size_changed.connect(_on_viewport_resized)


func _panel(bg: Color, border: Color = Color(0, 0, 0, 0), bw: int = 0, radius: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	return s


func _label(text: String, pos: Vector2, size_pt: int, color: Color,
		width: float = 400.0, height: float = 30.0,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = Vector2(width, height)
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size_pt)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 3)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	GameFonts.apply_ui(l)
	return l


func _title(text: String, pos: Vector2, size_pt: int, color: Color,
		width: float = 400.0, height: float = 30.0,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := _label(text, pos, size_pt, color, width, height, align)
	GameFonts.apply_display(l)
	return l


func _button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(7)
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 4
	s.shadow_offset = Vector2(0, 2)
	return s


func _ui_tex(file_name: String) -> Texture2D:
	var path := UI_DIR + file_name
	if ResourceLoader.exists(path):
		return load(path)
	return null


func _atlas(file_name: String, region: Rect2) -> Texture2D:
	var src := _ui_tex(file_name)
	if src == null:
		return null
	var atlas := AtlasTexture.new()
	atlas.atlas = src
	atlas.region = region
	return atlas


func _bar_atlas(file_name: String) -> Texture2D:
	var region := BAR_HP_REGION if file_name.begins_with("bar_hp") else BAR_EN_REGION
	return _atlas(file_name, region)


func _item_atlas(file_name: String) -> Texture2D:
	var region := ITEM_SCOPE_REGION if file_name.contains("scope") else ITEM_REGION
	return _atlas(file_name, region)


func _make_bar_tex(file_name: String, dim: bool = false) -> TextureRect:
	var tex := TextureRect.new()
	tex.texture = _bar_atlas(file_name)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_SCALE
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if dim:
		tex.modulate = Color(0.28, 0.28, 0.30, 0.95)
	return tex


func _make_seg_bar(file_name: String) -> Control:
	var clip := Control.new()
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := _make_bar_tex(file_name)
	clip.add_child(tex)
	clip.set_meta("tex", tex)
	return clip


func _set_seg_bar(clip: Control, ratio: float, full_w: float, h: float) -> void:
	if clip == null:
		return
	var r := clampf(ratio, 0.0, 1.0)
	clip.size = Vector2(maxf(2.0, full_w * r), h)
	var tex: TextureRect = clip.get_meta("tex")
	if tex:
		tex.position = Vector2.ZERO
		tex.size = Vector2(full_w, h)


func _glyph(kind: String, pos: Vector2, s: float, tint: Color = Color(0.72, 0.84, 0.86)) -> Control:
	var g: Control = _HudGlyph.new()
	g.position = pos
	g.size = Vector2(s, s)
	g.set_glyph(kind, tint)
	return g


func _layout_top_menu_btn(btn: Button, u: float) -> void:
	var icon := btn.get_node_or_null("Icon") as Control
	var name_l := btn.get_node_or_null("Name") as Label
	var key_bg := btn.get_node_or_null("KeyBg") as Panel
	if icon:
		icon.position = Vector2(6.0 * u, 7.0 * u)
		icon.size = Vector2(16.0 * u, 16.0 * u)
	if name_l:
		name_l.position = Vector2(26.0 * u, 5.0 * u)
		name_l.size = Vector2(36.0 * u, 20.0 * u)
		name_l.add_theme_font_size_override("font_size", int(13.0 * u))
	if key_bg:
		key_bg.position = Vector2(64.0 * u, 7.0 * u)
		key_bg.size = Vector2(30.0 * u, 16.0 * u)
		var key_l := key_bg.get_node_or_null("Key") as Label
		if key_l:
			key_l.size = key_bg.size
			key_l.add_theme_font_size_override("font_size", int(10.0 * u))


func _menu_plate(active: bool, hover: bool = false) -> StyleBoxFlat:
	if active:
		return _panel(Color(0.07, 0.16, 0.18, 0.98) if not hover else Color(0.09, 0.20, 0.22, 0.98), Color(0.32, 0.78, 0.84), 1, 4)
	if hover:
		return _panel(Color(0.07, 0.10, 0.12, 0.96), Color(0.24, 0.36, 0.40), 1, 4)
	return _panel(Color(0.055, 0.082, 0.098, 0.96), Color(0.16, 0.26, 0.30), 1, 4)


func _refresh_top_menu_styles() -> void:
	var active_kind := overlay_kind if overlay_kind != "" else "map"
	for btn in top_menu_btns:
		if btn == null or not is_instance_valid(btn):
			continue
		var kind := str(btn.get_meta("kind", ""))
		var active := kind == active_kind
		btn.add_theme_stylebox_override("normal", _menu_plate(active))
		btn.add_theme_stylebox_override("hover", _menu_plate(active, true))
		btn.add_theme_stylebox_override("pressed", _menu_plate(true, true))
		btn.add_theme_stylebox_override("focus", _menu_plate(active))
		var icon := btn.get_node_or_null("Icon") as Control
		if icon and icon.has_method("set_glyph"):
			icon.set_glyph(kind if kind != "intel" else "intel", C_CYAN if active else Color(0.70, 0.80, 0.82))
		var name_l := btn.get_node_or_null("Name") as Label
		if name_l:
			name_l.add_theme_color_override("font_color", C_TEXT if active else Color(0.78, 0.86, 0.88))
		var key_bg := btn.get_node_or_null("KeyBg") as Panel
		if key_bg:
			key_bg.add_theme_stylebox_override("panel", _panel(
				Color(0.08, 0.22, 0.24, 0.95) if active else Color(0.08, 0.11, 0.13, 0.95),
				C_CYAN if active else Color(0.22, 0.30, 0.32), 1, 3))
			var key_l := key_bg.get_node_or_null("Key") as Label
			if key_l:
				key_l.add_theme_color_override("font_color", C_CYAN if active else C_MUTED)


func _raise_self_dead_overlay() -> void:
	if self_panel == null:
		return
	if self_dead_mask and is_instance_valid(self_dead_mask):
		self_panel.move_child(self_dead_mask, self_panel.get_child_count() - 1)
	if self_respawn_label and is_instance_valid(self_respawn_label):
		self_panel.move_child(self_respawn_label, self_panel.get_child_count() - 1)


func _badge(text: String) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", _panel(Color(0.06, 0.16, 0.18, 0.95), C_CYAN, 1, 3))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lab := _label(text, Vector2.ZERO, 11, C_CYAN, 56, 16, HORIZONTAL_ALIGNMENT_CENTER)
	lab.name = "Tag"
	p.add_child(lab)
	return p


func _bar_slot(parent: Control, pos: Vector2, size: Vector2) -> Panel:
	var bg := Panel.new()
	bg.position = pos
	bg.size = size
	bg.add_theme_stylebox_override("panel", _panel(Color(0.02, 0.03, 0.04, 0.9), Color(0.18, 0.24, 0.26), 1, 2))
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bg)
	return bg


func _section_label(text: String) -> Label:
	return _label(text, Vector2(8, 4), 12, C_MUTED, 160, 18)


# ---------------------------------------------------------------- 战斗 HUD 骨架
func _mecha_panel(bg: Color = C_PANEL) -> StyleBoxFlat:
	var s := _panel(bg, Color(0.16, 0.28, 0.32, 0.9), 1, 3)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 4
	s.shadow_offset = Vector2(0, 1)
	return s


func _build_hud() -> void:
	combat_root = Control.new()
	combat_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	combat_root.visible = false
	add_child(combat_root)

	bottom_bar = Panel.new()
	bottom_bar.add_theme_stylebox_override("panel", _panel(Color(0.018, 0.028, 0.034, 0.98), Color(0.10, 0.16, 0.18), 1, 0))
	bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	combat_root.add_child(bottom_bar)

	map_header = _section_label("战术地图")
	combat_root.add_child(map_header)
	map_tab_label = _label("TAB", Vector2(0, 4), 11, C_CYAN, 36, 18, HORIZONTAL_ALIGNMENT_RIGHT)
	combat_root.add_child(map_tab_label)
	vehicle_header = _section_label("载具")
	combat_root.add_child(vehicle_header)
	status_header = _section_label("状态")
	combat_root.add_child(status_header)
	skill_header = _section_label("技能")
	combat_root.add_child(skill_header)
	shop_header = _section_label("装备商店")
	combat_root.add_child(shop_header)
	shop_key_label = _label("B", Vector2(0, 4), 11, C_CYAN, 20, 18, HORIZONTAL_ALIGNMENT_RIGHT)
	combat_root.add_child(shop_key_label)

	portrait_panel = Panel.new()
	portrait_panel.add_theme_stylebox_override("panel", _panel(Color(0.03, 0.045, 0.055, 0.98), Color(0.14, 0.24, 0.28), 1, 2))
	portrait_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	combat_root.add_child(portrait_panel)
	portrait_level = _label("Lv 1", Vector2(8, 0), 11, C_MUTED, 40, 16)
	portrait_panel.add_child(portrait_level)

	role_name_label = _label("", Vector2(8, 8), 18, C_TEXT, 140, 24)
	role_badge = _badge("速度型")
	role_tag_label = role_badge.get_node("Tag") as Label
	portrait_style_label = role_tag_label

	status_panel = Panel.new()
	status_panel.add_theme_stylebox_override("panel", _panel(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0))
	status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	combat_root.add_child(status_panel)
	status_panel.add_child(role_name_label)
	status_panel.add_child(role_badge)

	hp_text = _label("生命", Vector2(8, 40), 12, C_MUTED, 40, 16)
	status_panel.add_child(hp_text)
	var hp_val := _label("", Vector2(0, 40), 12, C_TEXT, 80, 16, HORIZONTAL_ALIGNMENT_RIGHT)
	hp_val.name = "HpVal"
	status_panel.add_child(hp_val)
	hp_slot = Panel.new()
	hp_slot.add_theme_stylebox_override("panel", _panel(Color(0.02, 0.03, 0.035, 0.95), Color(0.12, 0.16, 0.18), 1, 1))
	hp_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_panel.add_child(hp_slot)
	hp_bar_bg = _make_bar_tex("bar_hp.png", true)
	hp_slot.add_child(hp_bar_bg)
	hp_fill = _make_seg_bar("bar_hp.png")
	hp_slot.add_child(hp_fill)
	hp_bar_tex = hp_fill.get_meta("tex")

	energy_text = _label("能量", Vector2(8, 62), 12, C_MUTED, 40, 16)
	status_panel.add_child(energy_text)
	var en_val := _label("", Vector2(0, 62), 12, C_TEXT, 80, 16, HORIZONTAL_ALIGNMENT_RIGHT)
	en_val.name = "EnVal"
	status_panel.add_child(en_val)
	en_slot = Panel.new()
	en_slot.add_theme_stylebox_override("panel", _panel(Color(0.02, 0.03, 0.035, 0.95), Color(0.12, 0.16, 0.18), 1, 1))
	en_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_panel.add_child(en_slot)
	en_bar_bg = _make_bar_tex("bar_energy.png", true)
	en_slot.add_child(en_bar_bg)
	energy_fill = _make_seg_bar("bar_energy.png")
	en_slot.add_child(energy_fill)
	en_bar_tex = energy_fill.get_meta("tex")

	stat_icons = [
		_glyph("atk", Vector2(8, 92), 14, C_MUTED),
		_glyph("armor", Vector2(128, 92), 14, C_MUTED),
		_glyph("speed", Vector2(8, 114), 14, C_MUTED),
		_glyph("range", Vector2(128, 114), 14, C_MUTED),
	]
	for g in stat_icons:
		status_panel.add_child(g)
	dmg_label = _label("攻击", Vector2(26, 90), 13, C_MUTED, 60, 18)
	armor_label = _label("护甲", Vector2(146, 90), 13, C_MUTED, 60, 18)
	speed_label = _label("移速", Vector2(26, 112), 13, C_MUTED, 60, 18)
	range_label = _label("射程", Vector2(146, 112), 13, C_MUTED, 60, 18)
	dmg_val = _label("--", Vector2(80, 90), 13, C_TEXT, 50, 18, HORIZONTAL_ALIGNMENT_RIGHT)
	armor_val = _label("--", Vector2(180, 90), 13, C_TEXT, 50, 18, HORIZONTAL_ALIGNMENT_RIGHT)
	speed_val = _label("--", Vector2(80, 112), 13, C_TEXT, 50, 18, HORIZONTAL_ALIGNMENT_RIGHT)
	range_val = _label("--", Vector2(180, 112), 13, C_TEXT, 50, 18, HORIZONTAL_ALIGNMENT_RIGHT)
	status_panel.add_child(dmg_label)
	status_panel.add_child(armor_label)
	status_panel.add_child(speed_label)
	status_panel.add_child(range_label)
	status_panel.add_child(dmg_val)
	status_panel.add_child(armor_val)
	status_panel.add_child(speed_val)
	status_panel.add_child(range_val)

	skill_grid = Control.new()
	skill_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	combat_root.add_child(skill_grid)
	for i in range(4):
		var icon: Control = _SkillIcon.new()
		icon.set_skill(["Q", "W", "E", "R"][i], "", 0, C_CYAN)
		skill_grid.add_child(icon)
		skill_icons.append(icon)

	inv_panel = Panel.new()
	inv_panel.add_theme_stylebox_override("panel", _panel(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0))
	inv_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	combat_root.add_child(inv_panel)
	gold_label = _label("", Vector2(8, 6), 15, C_GOLD, 200, 22)
	gold_label.visible = false
	inv_panel.add_child(gold_label)
	shop_hint = _label("B", Vector2(8, 26), 12, C_MUTED, 200, 18)
	shop_hint.visible = false
	inv_panel.add_child(shop_hint)
	for i in range(4):
		var slot := Panel.new()
		slot.add_theme_stylebox_override("panel", _panel(Color(0.04, 0.055, 0.065, 0.96), Color(0.16, 0.24, 0.28), 1, 3))
		slot.mouse_filter = Control.MOUSE_FILTER_STOP
		inv_panel.add_child(slot)
		var card := TextureRect.new()
		card.name = "Card"
		card.texture = _atlas("panel_shop_card.png", SHOP_CARD_REGION)
		card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		card.stretch_mode = TextureRect.STRETCH_SCALE
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(card)
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.texture = _item_atlas(GEAR_ICONS[i])
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(icon)
		shop_icon_rects.append(icon)
		var lab := _label(GEAR_NAMES[i], Vector2(4, 8), 12, C_TEXT, 70, 18, HORIZONTAL_ALIGNMENT_CENTER)
		slot.add_child(lab)
		var coin := _glyph("coin", Vector2(8, 28), 12)
		coin.name = "Coin"
		slot.add_child(coin)
		var price := _label("%d" % GEAR_COSTS[i], Vector2(4, 28), 12, C_GOLD, 70, 16, HORIZONTAL_ALIGNMENT_CENTER)
		slot.add_child(price)
		shop_price_labels.append(price)
		var item_id: String = GEAR_IDS[i]
		slot.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				if Global.game:
					Global.game.buy_item(item_id)
		)
		inv_slots.append(slot)
		inv_labels.append(lab)

	_build_top_hud()

	message_label = _title("", Vector2(0, 280), 44, C_GOLD, VIEW_W, 80, HORIZONTAL_ALIGNMENT_CENTER)
	message_label.visible = false
	add_child(message_label)
	_layout_combat_hud()


func _build_top_hud() -> void:
	top_bar = Panel.new()
	top_bar.add_theme_stylebox_override("panel", _panel(Color(0.043, 0.063, 0.078, 1.0), Color(0.10, 0.20, 0.22), 0, 0))
	top_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	combat_root.add_child(top_bar)
	top_bar_line = ColorRect.new()
	top_bar_line.color = Color(0.16, 0.42, 0.46, 0.90)
	top_bar_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(top_bar_line)

	var menus := [
		["地图", "F9", "map", "map"],
		["菜单", "F10", "menu", "menu"],
		["友军", "F11", "allies", "allies"],
		["战报", "F12", "intel", "intel"],
	]
	top_menu_btns.clear()
	for i in range(menus.size()):
		var kind: String = menus[i][2]
		var btn := Button.new()
		btn.text = ""
		btn.position = Vector2(10 + i * 108, 5)
		btn.size = Vector2(100, 28)
		btn.focus_mode = Control.FOCUS_NONE
		btn.flat = false
		btn.mouse_filter = Control.MOUSE_FILTER_STOP
		btn.set_meta("kind", kind)
		var icon := _glyph(str(menus[i][3]), Vector2(4, 6), 16, C_CYAN if i == 0 else Color(0.70, 0.80, 0.82))
		icon.name = "Icon"
		btn.add_child(icon)
		var name_l := _label(str(menus[i][0]), Vector2(24, 4), 13, C_TEXT if i == 0 else Color(0.78, 0.86, 0.88), 36, 20)
		name_l.name = "Name"
		btn.add_child(name_l)
		var key_bg := Panel.new()
		key_bg.name = "KeyBg"
		key_bg.position = Vector2(62, 6)
		key_bg.size = Vector2(32, 16)
		key_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key_bg.add_theme_stylebox_override("panel", _panel(Color(0.08, 0.22, 0.24, 0.95) if i == 0 else Color(0.08, 0.11, 0.13, 0.95), C_CYAN if i == 0 else Color(0.22, 0.30, 0.32), 1, 3))
		btn.add_child(key_bg)
		var key_l := _label(str(menus[i][1]), Vector2.ZERO, 10, C_CYAN if i == 0 else C_MUTED, 32, 16, HORIZONTAL_ALIGNMENT_CENTER)
		key_l.name = "Key"
		key_bg.add_child(key_l)
		Global.bind_ui_click(btn)
		btn.pressed.connect(func() -> void:
			_toggle_overlay(kind)
		)
		top_bar.add_child(btn)
		top_menu_btns.append(btn)
	_refresh_top_menu_styles()

	gold_icon = _glyph("gold", Vector2(0, 8), 16)
	top_bar.add_child(gold_icon)
	top_gold_label = _label("200", Vector2(0, 6), 15, C_GOLD, 56, 24, HORIZONTAL_ALIGNMENT_LEFT)
	top_bar.add_child(top_gold_label)
	ally_icon = _glyph("ally", Vector2(0, 8), 16, Color(0.78, 0.86, 0.88))
	top_bar.add_child(ally_icon)
	top_ally_label = _label("1", Vector2(0, 6), 15, C_TEXT, 28, 24, HORIZONTAL_ALIGNMENT_LEFT)
	top_bar.add_child(top_ally_label)

	self_panel = Panel.new()
	self_panel.add_theme_stylebox_override("panel", _panel(Color(0.025, 0.038, 0.046, 0.96), Color(0.16, 0.28, 0.32), 1, 3))
	self_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	combat_root.add_child(self_panel)
	self_name_label = _label("", Vector2(62, 8), 14, C_TEXT, 70, 20)
	self_panel.add_child(self_name_label)
	self_badge = _badge("速度型")
	self_badge.position = Vector2(112, 8)
	self_badge.size = Vector2(52, 18)
	self_panel.add_child(self_badge)
	self_tag_label = self_badge.get_node("Tag") as Label
	self_hp_bg = _make_bar_tex("bar_hp.png", true)
	self_hp_bg.position = Vector2(62, 34)
	self_hp_bg.size = Vector2(72, 10)
	self_panel.add_child(self_hp_bg)
	self_hp_fill = _make_seg_bar("bar_hp.png")
	self_hp_fill.position = Vector2(62, 34)
	self_hp_fill.size = Vector2(72, 10)
	self_panel.add_child(self_hp_fill)
	self_hp_tex = self_hp_fill.get_meta("tex")
	self_hp_text = _label("", Vector2(136, 32), 11, C_TEXT, 52, 16, HORIZONTAL_ALIGNMENT_RIGHT)
	self_panel.add_child(self_hp_text)
	self_dead_mask = ColorRect.new()
	self_dead_mask.color = Color(0.05, 0.05, 0.06, 0.62)
	self_dead_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	self_dead_mask.visible = false
	self_panel.add_child(self_dead_mask)
	self_respawn_label = _label("", Vector2.ZERO, 18, Color(0.92, 0.94, 0.92), 50, 24, HORIZONTAL_ALIGNMENT_CENTER)
	self_respawn_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	self_respawn_label.visible = false
	self_panel.add_child(self_respawn_label)


func _on_viewport_resized() -> void:
	_layout_combat_hud()
	if select_panel and is_instance_valid(select_panel) and select_panel.visible:
		_rebuild_select()


func _input(event: InputEvent) -> void:
	if select_panel == null or not is_instance_valid(select_panel) or not select_panel.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_A, KEY_LEFT:
				_choose_select_role((select_role + 3) % 4)
				get_viewport().set_input_as_handled()
			KEY_D, KEY_RIGHT:
				_choose_select_role((select_role + 1) % 4)
				get_viewport().set_input_as_handled()
			KEY_ENTER, KEY_KP_ENTER:
				_deploy_selected()
				get_viewport().set_input_as_handled()
			KEY_ESCAPE:
				_back_from_select()
				get_viewport().set_input_as_handled()


func get_minimap_rect() -> Rect2:
	return minimap_rect


func get_top_bar_height() -> float:
	if top_bar and is_instance_valid(top_bar):
		return top_bar.size.y
	return 0.0


func get_bottom_bar_top() -> float:
	if bottom_bar and is_instance_valid(bottom_bar):
		return bottom_bar.position.y
	return get_viewport().get_visible_rect().size.y


func pointer_blocks_camera_pan(mp: Vector2) -> bool:
	if inv_panel and is_instance_valid(inv_panel) and inv_panel.visible:
		if Rect2(inv_panel.global_position, inv_panel.size).has_point(mp):
			return true
	if shop_panel and is_instance_valid(shop_panel):
		if Rect2(shop_panel.global_position, shop_panel.size).has_point(mp):
			return true
	if overlay_panel and is_instance_valid(overlay_panel):
		if Rect2(overlay_panel.global_position, overlay_panel.size).has_point(mp):
			return true
	return false


func _layout_combat_hud() -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.x < 2.0 or vp.y < 2.0:
		vp = Vector2(VIEW_W, VIEW_H)
	if message_label:
		message_label.position = Vector2(0, vp.y * 0.34)
		message_label.size = Vector2(vp.x, 80)
	if combat_root == null:
		return
	combat_root.position = Vector2.ZERO
	combat_root.size = vp
	var u := vp.y / 640.0
	var top_h := 40.0 * u
	var bar_h := 138.0 * u
	var y0 := vp.y - bar_h
	bottom_bar.position = Vector2(0, y0)
	bottom_bar.size = Vector2(vp.x, bar_h)

	var pad := 12.0 * u
	var header_y := y0 + 6.0 * u
	var content_y := y0 + 26.0 * u
	var map_s := vp.y - pad - content_y
	minimap_rect = Rect2(pad, content_y, map_s, map_s)
	if map_header:
		map_header.position = Vector2(pad, header_y)
		map_header.size = Vector2(80.0 * u, 18.0 * u)
	if map_tab_label:
		map_tab_label.position = Vector2(pad + map_s - 36.0 * u, header_y)
		map_tab_label.size = Vector2(36.0 * u, 18.0 * u)

	var portrait_s := map_s
	portrait_panel.position = Vector2(pad + map_s + 12.0 * u, content_y)
	portrait_panel.size = Vector2(portrait_s, portrait_s)
	if vehicle_header:
		vehicle_header.position = Vector2(portrait_panel.position.x, header_y)
		vehicle_header.size = Vector2(80.0 * u, 18.0 * u)
	if portrait_level:
		portrait_level.position = Vector2(6.0 * u, portrait_s - 18.0 * u)
		portrait_level.size = Vector2(48.0 * u, 16.0 * u)

	var inv_w := clampf(vp.x * 0.292, 240.0, vp.x * 0.34)
	var gap := 8.0 * u
	var skill_s := (map_s - gap) * 0.5
	var grid := skill_s * 2.0 + gap
	var inv_x := vp.x - pad - inv_w
	var skill_x := inv_x - 12.0 * u - grid
	inv_panel.position = Vector2(inv_x, content_y)
	inv_panel.size = Vector2(inv_w, map_s)
	if shop_header:
		shop_header.position = Vector2(inv_x, header_y)
		shop_header.size = Vector2(90.0 * u, 18.0 * u)
	if shop_key_label:
		shop_key_label.position = Vector2(inv_x + inv_w - 20.0 * u, header_y)
		shop_key_label.size = Vector2(20.0 * u, 18.0 * u)
	skill_grid.position = Vector2(skill_x, content_y)
	skill_grid.size = Vector2(grid, map_s)
	if skill_header:
		skill_header.position = Vector2(skill_x, header_y)
		skill_header.size = Vector2(60.0 * u, 18.0 * u)
	for i in range(skill_icons.size()):
		skill_icons[i].position = Vector2((i % 2) * (skill_s + gap), int(i / 2) * (skill_s + gap))
		skill_icons[i].size = Vector2(skill_s, skill_s)

	var stats_x := portrait_panel.position.x + portrait_s + 12.0 * u
	var stats_w := maxf(220.0, skill_x - 12.0 * u - stats_x)
	status_panel.position = Vector2(stats_x, content_y)
	status_panel.size = Vector2(stats_w, map_s)
	if status_header:
		status_header.position = Vector2(stats_x, header_y)
		status_header.size = Vector2(60.0 * u, 18.0 * u)

	var sh := map_s
	role_name_label.position = Vector2(4.0 * u, sh * 0.02)
	role_name_label.size = Vector2(88.0 * u, 24.0 * u)
	if role_badge:
		role_badge.position = Vector2(92.0 * u, sh * 0.04)
		role_badge.size = Vector2(56.0 * u, 18.0 * u)
		if role_tag_label:
			role_tag_label.size = role_badge.size
	var bar_hgt := maxf(12.0, sh * 0.12)
	var hp_y := sh * 0.28
	var en_y := sh * 0.46
	hp_bar_w = maxf(80.0, stats_w - 118.0 * u)
	hp_text.position = Vector2(4.0 * u, hp_y)
	energy_text.position = Vector2(4.0 * u, en_y)
	if hp_slot:
		hp_slot.position = Vector2(42.0 * u, hp_y)
		hp_slot.size = Vector2(hp_bar_w, bar_hgt)
		if hp_bar_bg:
			hp_bar_bg.position = Vector2(1, 1)
			hp_bar_bg.size = Vector2(hp_bar_w - 2.0, bar_hgt - 2.0)
		hp_fill.position = Vector2(1, 1)
	if en_slot:
		en_slot.position = Vector2(42.0 * u, en_y)
		en_slot.size = Vector2(hp_bar_w, bar_hgt)
		if en_bar_bg:
			en_bar_bg.position = Vector2(1, 1)
			en_bar_bg.size = Vector2(hp_bar_w - 2.0, bar_hgt - 2.0)
		energy_fill.position = Vector2(1, 1)
	var hp_val := status_panel.get_node_or_null("HpVal") as Label
	var en_val := status_panel.get_node_or_null("EnVal") as Label
	if hp_val:
		hp_val.position = Vector2(stats_w - 74.0 * u, hp_y)
		hp_val.size = Vector2(70.0 * u, 16.0 * u)
	if en_val:
		en_val.position = Vector2(stats_w - 74.0 * u, en_y)
		en_val.size = Vector2(70.0 * u, 16.0 * u)
	var stat_y1 := sh * 0.68
	var stat_y2 := sh * 0.84
	var gutter := 18.0 * u
	var half := stats_w * 0.5
	var left_end := half - gutter
	var right_x := half + gutter
	if stat_icons.size() >= 4:
		stat_icons[0].position = Vector2(4.0 * u, stat_y1)
		stat_icons[1].position = Vector2(right_x, stat_y1)
		stat_icons[2].position = Vector2(4.0 * u, stat_y2)
		stat_icons[3].position = Vector2(right_x, stat_y2)
	dmg_label.position = Vector2(22.0 * u, stat_y1 - 2.0 * u)
	armor_label.position = Vector2(right_x + 18.0 * u, stat_y1 - 2.0 * u)
	speed_label.position = Vector2(22.0 * u, stat_y2 - 2.0 * u)
	range_label.position = Vector2(right_x + 18.0 * u, stat_y2 - 2.0 * u)
	dmg_label.size = Vector2(half * 0.45, 18.0 * u)
	armor_label.size = Vector2(half * 0.45, 18.0 * u)
	speed_label.size = Vector2(half * 0.45, 18.0 * u)
	range_label.size = Vector2(half * 0.45, 18.0 * u)
	if dmg_val:
		dmg_val.position = Vector2(left_end - 48.0 * u, stat_y1 - 2.0 * u)
		armor_val.position = Vector2(stats_w - 50.0 * u, stat_y1 - 2.0 * u)
		speed_val.position = Vector2(left_end - 48.0 * u, stat_y2 - 2.0 * u)
		range_val.position = Vector2(stats_w - 50.0 * u, stat_y2 - 2.0 * u)
		dmg_val.size = Vector2(46.0 * u, 18.0 * u)
		armor_val.size = Vector2(46.0 * u, 18.0 * u)
		speed_val.size = Vector2(46.0 * u, 18.0 * u)
		range_val.size = Vector2(46.0 * u, 18.0 * u)

	var slot_gap := 8.0 * u
	var slot_w := (inv_w - slot_gap) * 0.5
	var slot_h := (map_s - slot_gap) * 0.5
	for i in range(inv_slots.size()):
		inv_slots[i].position = Vector2((i % 2) * (slot_w + slot_gap), int(i / 2) * (slot_h + slot_gap))
		inv_slots[i].size = Vector2(slot_w, slot_h)
		var card := inv_slots[i].get_node_or_null("Card") as TextureRect
		if card:
			card.position = Vector2.ZERO
			card.size = inv_slots[i].size
		if i < shop_icon_rects.size():
			var icon_s := minf(slot_w * 0.70, slot_h * 0.56)
			shop_icon_rects[i].position = Vector2((slot_w - icon_s) * 0.5, 3.0 * u)
			shop_icon_rects[i].size = Vector2(icon_s, icon_s)
		inv_labels[i].position = Vector2(4.0, slot_h - 36.0 * u)
		inv_labels[i].size = Vector2(slot_w - 8.0, 16.0 * u)
		var coin := inv_slots[i].get_node_or_null("Coin") as Control
		if coin:
			coin.position = Vector2(slot_w * 0.5 - 22.0 * u, slot_h - 18.0 * u)
			coin.size = Vector2(12.0 * u, 12.0 * u)
		if i < shop_price_labels.size():
			shop_price_labels[i].position = Vector2(slot_w * 0.5 - 8.0 * u, slot_h - 20.0 * u)
			shop_price_labels[i].size = Vector2(40.0 * u, 16.0 * u)
			shop_price_labels[i].horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	if portrait_preview and is_instance_valid(portrait_preview):
		portrait_preview.position = Vector2(3, 3)
		portrait_preview.size = Vector2(portrait_s - 6.0, portrait_s - 6.0)

	if shop_panel and is_instance_valid(shop_panel):
		shop_panel.position = Vector2(inv_x, y0 - shop_panel.size.y - 8.0)
	if top_bar:
		top_bar.position = Vector2(0, 0)
		top_bar.size = Vector2(vp.x, top_h)
		if top_bar_line:
			top_bar_line.position = Vector2(0, top_h - 2.0)
			top_bar_line.size = Vector2(vp.x, 2.0)
		var menu_w := 108.0 * u
		for i in range(top_menu_btns.size()):
			top_menu_btns[i].position = Vector2(10.0 * u + i * menu_w, 5.0 * u)
			top_menu_btns[i].size = Vector2(100.0 * u, 30.0 * u)
			_layout_top_menu_btn(top_menu_btns[i], u)
		if gold_icon:
			gold_icon.position = Vector2(vp.x - 118.0 * u, 12.0 * u)
			gold_icon.size = Vector2(16.0 * u, 16.0 * u)
		if top_gold_label:
			top_gold_label.position = Vector2(vp.x - 98.0 * u, 8.0 * u)
			top_gold_label.size = Vector2(48.0 * u, 24.0 * u)
		if ally_icon:
			ally_icon.position = Vector2(vp.x - 46.0 * u, 12.0 * u)
			ally_icon.size = Vector2(16.0 * u, 16.0 * u)
		if top_ally_label:
			top_ally_label.position = Vector2(vp.x - 28.0 * u, 8.0 * u)
			top_ally_label.size = Vector2(24.0 * u, 24.0 * u)
	if self_panel:
		self_panel.position = Vector2(14.0 * u, top_h + 10.0 * u)
		self_panel.size = Vector2(176.0 * u, 62.0 * u)
		var pv := 50.0 * u
		if self_preview and is_instance_valid(self_preview):
			self_preview.position = Vector2(6.0 * u, 6.0 * u)
			self_preview.size = Vector2(pv, pv)
		if self_name_label:
			self_name_label.position = Vector2(60.0 * u, 8.0 * u)
			self_name_label.size = Vector2(62.0 * u, 18.0 * u)
		if self_badge:
			self_badge.position = Vector2(118.0 * u, 8.0 * u)
			self_badge.size = Vector2(52.0 * u, 18.0 * u)
			if self_tag_label:
				self_tag_label.size = self_badge.size
		if self_hp_bg:
			self_hp_bg.position = Vector2(60.0 * u, 36.0 * u)
			self_hp_bg.size = Vector2(68.0 * u, 10.0 * u)
		if self_hp_fill:
			self_hp_fill.position = Vector2(60.0 * u, 36.0 * u)
		if self_hp_text:
			self_hp_text.position = Vector2(128.0 * u, 33.0 * u)
			self_hp_text.size = Vector2(44.0 * u, 16.0 * u)
		if self_dead_mask and self_preview and is_instance_valid(self_preview):
			self_dead_mask.position = self_preview.position
			self_dead_mask.size = self_preview.size
		if self_respawn_label and self_preview and is_instance_valid(self_preview):
			self_respawn_label.position = self_preview.position + Vector2(0, self_preview.size.y * 0.5 - 12.0 * u)
			self_respawn_label.size = Vector2(self_preview.size.x, 24.0 * u)
			self_respawn_label.add_theme_font_size_override("font_size", int(18.0 * u))
	if overlay_panel and is_instance_valid(overlay_panel):
		overlay_panel.position = Vector2(14.0 * u, top_h + 80.0 * u)
	if Global.game and Global.game.has_method("_place_minimap"):
		Global.game._place_minimap()


# ---------------------------------------------------------------- 3D 坦克预览
func _get_model(path: String) -> PackedScene:
	if not _model_cache.has(path):
		_model_cache[path] = load(path)
	return _model_cache[path]


func _make_tank_preview(role: int, cfg: Dictionary, size: Vector2, hud_style: bool = false) -> SubViewportContainer:
	var container := SubViewportContainer.new()
	container.stretch = true
	container.size = size
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var vp := SubViewport.new()
	vp.size = size
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = false
	container.add_child(vp)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.045, 0.055, 0.062, 1.0) if hud_style else Color(0.055, 0.085, 0.115, 1.0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.70, 0.76, 0.82)
	e.ambient_light_energy = 1.0
	env.environment = e
	vp.add_child(env)

	var cam := Camera3D.new()
	cam.fov = 36.0
	vp.add_child(cam)
	if hud_style:
		cam.look_at_from_position(Vector3(1.85, 1.45, 2.05), Vector3(0, 0.42, 0))
	else:
		cam.look_at_from_position(Vector3(2.7, 2.0, 3.0), Vector3(0, 0.55, 0))

	var key := DirectionalLight3D.new()
	key.light_energy = 1.7
	key.light_color = Color(1.0, 0.96, 0.88)
	key.rotation_degrees = Vector3(-48, -35, 0)
	vp.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.6
	fill.light_color = Color(0.55, 0.72, 1.0)
	fill.rotation_degrees = Vector3(-20, 145, 0)
	vp.add_child(fill)

	# 展台：金属圆盘 + 职业色发光环。战斗 HUD 预览按截图改成暗底，不放绿环。
	if not hud_style:
		var stage := Node3D.new()
		vp.add_child(stage)
		var disc := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 1.28
		cyl.bottom_radius = 1.38
		cyl.height = 0.12
		cyl.radial_segments = 32
		disc.mesh = cyl
		disc.position.y = -0.06
		var disc_mat := StandardMaterial3D.new()
		disc_mat.albedo_color = Color(0.10, 0.13, 0.16)
		disc_mat.metallic = 0.7
		disc_mat.roughness = 0.35
		disc.material_override = disc_mat
		stage.add_child(disc)

		var ring := MeshInstance3D.new()
		var ring_cyl := CylinderMesh.new()
		ring_cyl.top_radius = 1.42
		ring_cyl.bottom_radius = 1.42
		ring_cyl.height = 0.05
		ring_cyl.radial_segments = 32
		ring.mesh = ring_cyl
		ring.position.y = -0.015
		var ring_mat := StandardMaterial3D.new()
		ring_mat.albedo_color = cfg.color
		ring_mat.emission_enabled = true
		ring_mat.emission = cfg.color
		ring_mat.emission_energy = 0.8
		ring.material_override = ring_mat
		stage.add_child(ring)

	# 旋转的坦克模型
	var pivot := Node3D.new()
	vp.add_child(pivot)
	var ps: PackedScene = _get_model(ROLE_MODELS[clampi(role, 0, ROLE_MODELS.size() - 1)])
	if ps:
		var inst: Node3D = ps.instantiate()
		pivot.add_child(inst)
		inst.scale = Vector3(1.38, 1.38, 1.38) if hud_style else Vector3(1.12, 1.12, 1.12)
		_tint_model(inst, cfg.color.lerp(Color(1, 1, 1), 0.45))
	_preview_pivots.append(pivot)
	return container


func _tint_model(root: Node3D, tint: Color) -> void:
	for node in _all_descendants(root):
		if not (node is MeshInstance3D):
			continue
		var mi := node as MeshInstance3D
		var mat: StandardMaterial3D = mi.get_active_material(0) as StandardMaterial3D
		if mat == null:
			continue
		if mat.albedo_texture != null and mat.albedo_color.r > 0.9:
			var dup := mat.duplicate() as StandardMaterial3D
			dup.albedo_color = tint
			mi.material_override = dup


func _all_descendants(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		out.append(c)
		out.append_array(_all_descendants(c))
	return out


# ---------------------------------------------------------------- 角色选择
func show_character_select() -> void:
	select_role = clampi(select_role, 0, 3)
	select_camo = DEFAULT_CAMO[select_role]
	_rebuild_select()


func _rebuild_select() -> void:
	if select_panel and is_instance_valid(select_panel):
		select_panel.queue_free()
	_preview_pivots.clear()
	var vp := get_viewport().get_visible_rect().size
	if vp.x < 2.0:
		vp = size if size.x > 2.0 else Vector2(VIEW_W, VIEW_H)
	select_panel = Control.new()
	select_panel.position = Vector2.ZERO
	select_panel.size = vp
	select_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(select_panel)

	var cfg := TankConfig.get_config(select_role)
	var accent: Color = cfg.color
	var right_w := clampf(vp.x * 0.34, 380.0, 560.0)
	var left_w := vp.x - right_w
	var tab_h := clampf(vp.y * 0.11, 68.0, 92.0)

	var decor: Control = _SelectDecor.new()
	decor.position = Vector2.ZERO
	decor.size = Vector2(left_w, vp.y)
	decor.set_decor("%02d" % (select_role + 1), accent)
	select_panel.add_child(decor)

	var slash := ColorRect.new()
	slash.color = Color(0.92, 0.48, 0.18)
	slash.position = Vector2(28, 28)
	slash.size = Vector2(8, 28)
	slash.rotation = 0.35
	slash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	select_panel.add_child(slash)
	select_panel.add_child(_title("STEEL RIFT", Vector2(44, 22), 28, Color(0.95, 0.96, 0.94), 260, 34))
	select_panel.add_child(_label("STEEL  /  ARMOR", Vector2(46, 54), 11, Color(0.55, 0.62, 0.64), 180, 16))

	var preview_size := Vector2(left_w - 48.0, vp.y - tab_h - 96.0)
	var preview := _make_hangar_preview(select_role, cfg, preview_size, CAMO_COLORS[select_camo])
	preview.position = Vector2(24, 78)
	select_panel.add_child(preview)

	_build_select_tabs(left_w, vp.y, tab_h, accent)
	_build_select_side(left_w, right_w, vp, cfg, accent)


func _build_select_tabs(left_w: float, vp_h: float, tab_h: float, accent: Color) -> void:
	var gap := 10.0
	var pad := 18.0
	var tab_w := (left_w - pad * 2.0 - gap * 3.0) / 4.0
	var y := vp_h - tab_h - 12.0
	for i in range(4):
		var cfg := TankConfig.get_config(i)
		var selected := i == select_role
		var tab := Panel.new()
		tab.position = Vector2(pad + i * (tab_w + gap), y)
		tab.size = Vector2(tab_w, tab_h)
		tab.mouse_filter = Control.MOUSE_FILTER_STOP
		var bg := Color(0.05, 0.08, 0.10, 0.96) if not selected else Color(accent.r * 0.22, accent.g * 0.28, accent.b * 0.34, 0.98)
		var border := accent if selected else Color(0.18, 0.26, 0.30)
		tab.add_theme_stylebox_override("panel", _panel(bg, border, 2 if selected else 1, 2))
		var idx := i
		tab.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				_choose_select_role(idx)
		)
		select_panel.add_child(tab)
		tab.add_child(_label("%02d" % (i + 1), Vector2(10, 8), 12, accent if selected else C_MUTED, 40, 16))
		tab.add_child(_title(cfg.name, Vector2(10, 26), 18, C_TEXT if selected else Color(0.78, 0.84, 0.86), tab_w - 20, 24))
		tab.add_child(_label(cfg.title, Vector2(10, tab_h - 24), 12, accent if selected else C_MUTED, tab_w - 20, 16))


func _build_select_side(left_w: float, right_w: float, vp: Vector2, cfg: Dictionary, accent: Color) -> void:
	var side := Panel.new()
	side.position = Vector2(left_w, 0)
	side.size = Vector2(right_w, vp.y)
	side.add_theme_stylebox_override("panel", _panel(Color(0.03, 0.045, 0.055, 0.98), Color(0, 0, 0, 0), 0, 0))
	side.mouse_filter = Control.MOUSE_FILTER_STOP
	select_panel.add_child(side)

	var edge := ColorRect.new()
	edge.color = accent
	edge.position = Vector2(0, 0)
	edge.size = Vector2(3, vp.y)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(edge)

	var pad := 28.0
	var h := vp.y
	side.add_child(_label(CLASS_EN[select_role], Vector2(pad, h * 0.035), 12, C_MUTED, 200, 18))
	side.add_child(_title("%02d" % (select_role + 1), Vector2(right_w - 150, h * 0.028), 28, C_TEXT, 50, 34))
	side.add_child(_label("/ 04", Vector2(right_w - 98, h * 0.040), 12, C_MUTED, 40, 18))

	var prev := Button.new()
	prev.text = "‹"
	prev.position = Vector2(right_w - 72, h * 0.032)
	prev.size = Vector2(28, 28)
	prev.focus_mode = Control.FOCUS_NONE
	prev.flat = true
	prev.add_theme_color_override("font_color", C_TEXT)
	Global.bind_ui_click(prev)
	prev.pressed.connect(func() -> void:
		_choose_select_role((select_role + 3) % 4)
	)
	side.add_child(prev)
	var nxt := Button.new()
	nxt.text = "›"
	nxt.position = Vector2(right_w - 42, h * 0.032)
	nxt.size = Vector2(28, 28)
	nxt.focus_mode = Control.FOCUS_NONE
	nxt.flat = true
	nxt.add_theme_color_override("font_color", C_TEXT)
	Global.bind_ui_click(nxt)
	nxt.pressed.connect(func() -> void:
		_choose_select_role((select_role + 1) % 4)
	)
	side.add_child(nxt)

	side.add_child(_title(cfg.name, Vector2(pad, h * 0.072), 42, C_TEXT, right_w - pad * 2.0, 52))
	var badge := Panel.new()
	badge.position = Vector2(pad, h * 0.145)
	badge.size = Vector2(72, 24)
	badge.add_theme_stylebox_override("panel", _panel(Color(accent.r, accent.g, accent.b, 0.22), accent, 1, 3))
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(badge)
	badge.add_child(_label(cfg.title, Vector2.ZERO, 13, accent, 72, 24, HORIZONTAL_ALIGNMENT_CENTER))

	var desc := _label(cfg.desc, Vector2(pad, h * 0.188), 13, C_MUTED, right_w - pad * 2.0, 40)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(desc)

	var stats_y := h * 0.255
	side.add_child(_label("性能参数  /  STATUS", Vector2(pad, stats_y), 12, C_MUTED, 200, 18))
	var stats := [
		["生命", str(int(cfg.max_hp)), float(cfg.max_hp) / 520.0, C_HP],
		["护甲", str(int(cfg.armor)), float(cfg.armor) / 9.0, Color(0.35, 0.68, 0.95)],
		["移速", "%.1f" % cfg.speed, float(cfg.speed) / 7.6, Color(0.38, 0.86, 0.62)],
		["伤害", str(int(cfg.damage)), float(cfg.damage) / 44.0, Color(0.98, 0.58, 0.28)],
	]
	for i in range(stats.size()):
		var row: Array = stats[i]
		var y := stats_y + 28.0 + i * 30.0
		side.add_child(_label(str(row[0]), Vector2(pad, y), 13, C_MUTED, 40, 18))
		_add_seg_meter(side, Vector2(pad + 46, y + 5), right_w - pad * 2.0 - 110.0, 10.0, float(row[2]), row[3])
		side.add_child(_label(str(row[1]), Vector2(right_w - pad - 52, y), 14, row[3], 52, 18, HORIZONTAL_ALIGNMENT_RIGHT))

	var trait_y := stats_y + 158.0
	side.add_child(_label(cfg.pros, Vector2(pad, trait_y), 12, C_TEXT, (right_w - pad * 2.0) * 0.48, 18))
	side.add_child(_label(cfg.cons, Vector2(pad + (right_w - pad * 2.0) * 0.50, trait_y), 12, C_MUTED, (right_w - pad * 2.0) * 0.50, 18, HORIZONTAL_ALIGNMENT_RIGHT))

	var load_y := h * 0.50
	side.add_child(_label("武器挂载  /  LOADOUT", Vector2(pad, load_y), 12, C_MUTED, 220, 18))
	var skills: Array = cfg.skills
	var icon_s := minf(78.0, (right_w - pad * 2.0 - 24.0) / 4.0)
	for i in range(mini(4, skills.size())):
		var s: Dictionary = skills[i]
		var icon: Control = _SkillIcon.new()
		icon.set_skill(str(s.get("key", "Q")), str(s.get("name", "")), int(s.get("type", 0)), accent)
		icon.position = Vector2(pad + i * (icon_s + 8.0), load_y + 26)
		icon.size = Vector2(icon_s, icon_s)
		side.add_child(icon)
		side.add_child(_label(str(s.get("name", "")), Vector2(pad + i * (icon_s + 8.0), load_y + 26 + icon_s + 4), 11, C_TEXT, icon_s, 16, HORIZONTAL_ALIGNMENT_CENTER))
		side.add_child(_label("%.0f / %.0fs" % [float(s.get("cost", 0)), float(s.get("cooldown", 0))],
			Vector2(pad + i * (icon_s + 8.0), load_y + 26 + icon_s + 20), 10, C_MUTED, icon_s, 14, HORIZONTAL_ALIGNMENT_CENTER))

	var camo_y := h * 0.70
	side.add_child(_label("涂装  /  CAMOUFLAGE", Vector2(pad, camo_y), 12, C_MUTED, 220, 18))
	var camo_w := (right_w - pad * 2.0 - 18.0) / 4.0
	for i in range(4):
		var chip := Panel.new()
		chip.position = Vector2(pad + i * (camo_w + 6.0), camo_y + 24)
		chip.size = Vector2(camo_w, 36)
		chip.mouse_filter = Control.MOUSE_FILTER_STOP
		var on := i == select_camo
		chip.add_theme_stylebox_override("panel", _panel(Color(0.05, 0.07, 0.08, 0.96), accent if on else Color(0.18, 0.24, 0.26), 2 if on else 1, 2))
		var sw := ColorRect.new()
		sw.color = CAMO_COLORS[i]
		sw.position = Vector2(8, 10)
		sw.size = Vector2(16, 16)
		sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(sw)
		chip.add_child(_label(CAMO_NAMES[i], Vector2(28, 8), 12, C_TEXT, camo_w - 34, 20))
		var camo_idx := i
		chip.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				select_camo = camo_idx
				_rebuild_select()
		)
		side.add_child(chip)

	var deploy := Button.new()
	deploy.text = "部署出战    ENTER"
	deploy.position = Vector2(pad, vp.y - 86)
	deploy.size = Vector2(right_w - pad * 2.0 - 52.0, 52)
	deploy.add_theme_stylebox_override("normal", _button_style(accent.darkened(0.15), accent))
	deploy.add_theme_stylebox_override("hover", _button_style(accent, Color(1, 1, 1)))
	deploy.add_theme_stylebox_override("pressed", _button_style(accent.darkened(0.3), accent))
	deploy.add_theme_color_override("font_color", Color(0.06, 0.08, 0.10))
	deploy.add_theme_color_override("font_hover_color", Color(0.04, 0.06, 0.08))
	deploy.add_theme_font_size_override("font_size", 20)
	GameFonts.apply_display(deploy)
	Global.bind_ui_click(deploy, "confirm")
	deploy.pressed.connect(_deploy_selected)
	side.add_child(deploy)

	var go := Button.new()
	go.text = "▶"
	go.position = Vector2(right_w - pad - 44, vp.y - 86)
	go.size = Vector2(44, 52)
	go.add_theme_stylebox_override("normal", _button_style(Color(0.08, 0.10, 0.12), accent))
	go.add_theme_stylebox_override("hover", _button_style(Color(0.12, 0.16, 0.18), accent))
	go.add_theme_color_override("font_color", accent)
	Global.bind_ui_click(go, "confirm")
	go.pressed.connect(_deploy_selected)
	side.add_child(go)
	side.add_child(_label("按 A / D 切换坦克    ← → 同效    ESC 返回", Vector2(pad, vp.y - 28), 11, C_MUTED, right_w - pad * 2.0, 16, HORIZONTAL_ALIGNMENT_RIGHT))


func _add_seg_meter(parent: Control, pos: Vector2, w: float, h: float, ratio: float, color: Color) -> void:
	var n := 10
	var gap := 3.0
	var sw := (w - gap * float(n - 1)) / float(n)
	var filled := clampf(ratio, 0.0, 1.0) * float(n)
	for i in range(n):
		var cell := ColorRect.new()
		cell.position = pos + Vector2(float(i) * (sw + gap), 0)
		cell.size = Vector2(sw, h)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var part := clampf(filled - float(i), 0.0, 1.0)
		if part <= 0.0:
			cell.color = Color(0.10, 0.13, 0.15, 0.95)
		elif part >= 1.0:
			cell.color = color
		else:
			cell.color = color.darkened(0.25)
		parent.add_child(cell)


func _choose_select_role(role: int) -> void:
	select_role = clampi(role, 0, 3)
	select_camo = DEFAULT_CAMO[select_role]
	_rebuild_select()


func _deploy_selected() -> void:
	if Global.game == null:
		return
	Global.game.player_paint = CAMO_COLORS[clampi(select_camo, 0, CAMO_COLORS.size() - 1)]
	Global.game.start_battle(select_role)


func _back_from_select() -> void:
	hide_character_select()
	if Global.game and Global.game.lobby:
		Global.game.lobby.visible = true


func _make_hangar_preview(role: int, cfg: Dictionary, size: Vector2, paint: Color) -> SubViewportContainer:
	var container := SubViewportContainer.new()
	container.stretch = true
	container.size = size
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var vp := SubViewport.new()
	vp.size = size
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = true
	container.add_child(vp)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.018, 0.024, 0.028, 0.0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.68, 0.72)
	e.ambient_light_energy = 0.9
	env.environment = e
	vp.add_child(env)

	var cam := Camera3D.new()
	cam.fov = 32.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(3.6, 2.1, 3.5), Vector3(0, 0.42, 0))

	var key := DirectionalLight3D.new()
	key.light_energy = 1.8
	key.light_color = Color(1.0, 0.96, 0.90)
	key.rotation_degrees = Vector3(-46, -38, 0)
	vp.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.55
	fill.light_color = Color(0.55, 0.70, 0.95)
	fill.rotation_degrees = Vector3(-18, 150, 0)
	vp.add_child(fill)

	var pivot := Node3D.new()
	vp.add_child(pivot)
	var ps: PackedScene = _get_model(ROLE_MODELS[clampi(role, 0, ROLE_MODELS.size() - 1)])
	if ps:
		var inst: Node3D = ps.instantiate()
		pivot.add_child(inst)
		inst.scale = Vector3(1.62, 1.62, 1.62)
		_tint_model(inst, paint)
	pivot.rotation.y = 0.42
	_preview_pivots.append(pivot)
	return container


func _sep(y: float, w: float) -> ColorRect:
	var s := ColorRect.new()
	s.color = Color(0.35, 0.42, 0.46, 0.35)
	s.position = Vector2(14, y)
	s.size = Vector2(w - 28, 1)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s


func hide_character_select() -> void:
	if select_panel and is_instance_valid(select_panel):
		select_panel.queue_free()
		select_panel = null
	_preview_pivots.clear()


func show_result(win: bool) -> void:
	if result_panel and is_instance_valid(result_panel):
		result_panel.queue_free()
	var vp := size if size.x > 2.0 else Vector2(VIEW_W, VIEW_H)
	result_panel = Control.new()
	result_panel.position = Vector2.ZERO
	result_panel.size = vp
	result_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(result_panel)
	var bg := ColorRect.new()
	bg.color = Color(0.015, 0.030, 0.045, 0.82)
	bg.position = Vector2.ZERO
	bg.size = vp
	result_panel.add_child(bg)

	var frame := Panel.new()
	frame.position = Vector2((vp.x - 460) / 2.0, (vp.y - 280) / 2.0)
	frame.size = Vector2(460, 280)
	frame.add_theme_stylebox_override("panel", _panel(C_PANEL, C_GOLD if win else C_RED, 2, 12))
	result_panel.add_child(frame)

	frame.add_child(_title("胜  利" if win else "失  败", Vector2(0, 34), 56,
		C_GOLD if win else C_RED, 460, 80, HORIZONTAL_ALIGNMENT_CENTER))
	frame.add_child(_label("敌方基地已被摧毁" if win else "我方基地失守", Vector2(0, 120), 16,
		C_MUTED, 460, 30, HORIZONTAL_ALIGNMENT_CENTER))

	var btn := Button.new()
	btn.text = "返回角色选择"
	btn.position = Vector2(130, 184)
	btn.size = Vector2(200, 46)
	btn.add_theme_stylebox_override("normal", _button_style(Color(0.36, 0.28, 0.12), C_GOLD))
	btn.add_theme_stylebox_override("hover", _button_style(Color(0.52, 0.40, 0.16), C_GOLD))
	btn.add_theme_font_size_override("font_size", 16)
	btn.add_theme_color_override("font_color", Color(1, 1, 1))
	GameFonts.apply_ui(btn)
	Global.bind_ui_click(btn, "back")
	btn.pressed.connect(func() -> void:
		if result_panel and is_instance_valid(result_panel):
			result_panel.queue_free()
			result_panel = null
		get_tree().reload_current_scene()
	)
	frame.add_child(btn)


# ---------------------------------------------------------------- 战斗 HUD 更新
func set_role(role: int) -> void:
	current_role = role
	var cfg := TankConfig.get_config(role)
	role_name_label.text = cfg.name
	role_name_label.add_theme_color_override("font_color", C_TEXT)
	role_tag_label.text = cfg.title
	if combat_root:
		combat_root.visible = true
	if portrait_preview and is_instance_valid(portrait_preview):
		portrait_preview.queue_free()
		portrait_preview = null
		portrait_pivot = null
	var pv := portrait_panel.size - Vector2(6, 6)
	if pv.x < 32.0:
		pv = Vector2(160, 160)
	portrait_preview = _make_tank_preview(role, cfg, pv, true)
	portrait_preview.position = Vector2(3, 3)
	portrait_panel.add_child(portrait_preview)
	if portrait_level:
		portrait_panel.move_child(portrait_level, portrait_panel.get_child_count() - 1)
	if not _preview_pivots.is_empty():
		portrait_pivot = _preview_pivots.pop_back()
	if self_name_label:
		self_name_label.text = cfg.name
		self_name_label.add_theme_color_override("font_color", C_TEXT)
		self_tag_label.text = cfg.title
	if self_preview and is_instance_valid(self_preview):
		self_preview.queue_free()
		self_preview = null
		self_pivot = null
	var self_s := Vector2(50, 50)
	if self_panel and self_panel.size.y > 20.0:
		self_s = Vector2(self_panel.size.y - 12.0, self_panel.size.y - 12.0)
	self_preview = _make_tank_preview(role, cfg, self_s, true)
	self_preview.position = Vector2(6, 6)
	self_panel.add_child(self_preview)
	_raise_self_dead_overlay()
	if not player_dead_ui:
		clear_player_dead()
	if not _preview_pivots.is_empty():
		self_pivot = _preview_pivots.pop_back()
	var skills: Array = cfg.skills
	for i in range(4):
		if i >= skill_icons.size():
			break
		var s: Dictionary = skills[i] if i < skills.size() else {}
		skill_icons[i].set_skill(str(s.get("key", ["Q", "W", "E", "R"][i])), str(s.get("name", "")),
			int(s.get("type", 0)), cfg.color)


func set_gold(amount: int) -> void:
	if gold_label:
		gold_label.text = "金钱  %d" % amount
	if top_gold_label:
		top_gold_label.text = str(amount)


func set_inventory(owned: Dictionary) -> void:
	for i in range(inv_labels.size()):
		var n := int(owned.get(GEAR_IDS[i], 0))
		inv_labels[i].text = GEAR_NAMES[i] if n <= 0 else "%s x%d" % [GEAR_NAMES[i], n]
		inv_labels[i].add_theme_color_override("font_color", C_TEXT if n <= 0 else C_CYAN)
		if i < shop_price_labels.size():
			shop_price_labels[i].text = str(GEAR_COSTS[i])


func toggle_shop() -> void:
	if shop_panel and is_instance_valid(shop_panel):
		shop_panel.queue_free()
		shop_panel = null
		return
	shop_panel = Panel.new()
	shop_panel.size = Vector2(280, 268)
	_layout_combat_hud()
	if shop_panel.position == Vector2.ZERO:
		shop_panel.position = Vector2(8, 240)
	shop_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	shop_panel.add_theme_stylebox_override("panel", _panel(C_PANEL, C_GOLD_DIM, 1, 8))
	add_child(shop_panel)
	shop_panel.add_child(_title("装备商店", Vector2(12, 8), 18, C_GOLD, 250, 28))
	var ids := ["armor", "damage", "speed", "range", "heal"]
	for i in range(ids.size()):
		var item_id: String = ids[i]
		var item: Dictionary = Global.game.SHOP[item_id]
		var btn := Button.new()
		btn.text = "%s  %d    %s" % [str(item.name), int(item.cost), str(item.desc)]
		btn.position = Vector2(12, 42 + i * 42)
		btn.size = Vector2(256, 36)
		GameFonts.apply_ui(btn)
		Global.bind_ui_click(btn, "confirm")
		btn.pressed.connect(func() -> void:
			if Global.game:
				Global.game.buy_item(item_id)
		)
		shop_panel.add_child(btn)


func set_player_dead(seconds_left: float) -> void:
	player_dead_ui = true
	current_player = null
	if combat_root:
		combat_root.visible = true
	if self_preview and is_instance_valid(self_preview):
		self_preview.modulate = Color(0.38, 0.38, 0.40, 1.0)
	if portrait_preview and is_instance_valid(portrait_preview):
		portrait_preview.modulate = Color(0.38, 0.38, 0.40, 1.0)
	if self_dead_mask:
		self_dead_mask.visible = true
	if self_respawn_label:
		self_respawn_label.visible = true
		self_respawn_label.text = str(maxi(1, int(ceili(seconds_left)))) if seconds_left > 0.0 else "0"
	if self_hp_text:
		self_hp_text.text = "0/%d" % int(last_max_hp)
	if self_hp_fill and self_hp_bg:
		_set_seg_bar(self_hp_fill, 0.0, self_hp_bg.size.x, self_hp_bg.size.y)
	var hp_val := status_panel.get_node_or_null("HpVal") as Label if status_panel else null
	if hp_val:
		hp_val.text = "0/%d" % int(last_max_hp)
	if hp_fill:
		var hp_inner_w := (hp_slot.size.x - 2.0) if hp_slot else maxf(2.0, hp_bar_w - 2.0)
		var hp_inner_h := (hp_slot.size.y - 2.0) if hp_slot else 14.0
		_set_seg_bar(hp_fill, 0.0, hp_inner_w, hp_inner_h)
	_raise_self_dead_overlay()


func clear_player_dead() -> void:
	player_dead_ui = false
	if self_preview and is_instance_valid(self_preview):
		self_preview.modulate = Color.WHITE
	if portrait_preview and is_instance_valid(portrait_preview):
		portrait_preview.modulate = Color.WHITE
	if self_dead_mask:
		self_dead_mask.visible = false
	if self_respawn_label:
		self_respawn_label.visible = false
		self_respawn_label.text = ""


func set_combat_info(p: Player) -> void:
	current_player = p
	if player_dead_ui:
		clear_player_dead()
	if combat_root:
		combat_root.visible = true
	last_max_hp = p.max_hp
	last_max_energy = p.max_energy
	hp_text.text = "生命"
	energy_text.text = "能量"
	var hp_val := status_panel.get_node_or_null("HpVal") as Label
	var en_val := status_panel.get_node_or_null("EnVal") as Label
	if hp_val:
		hp_val.text = "%d/%d" % [int(p.hp), int(p.max_hp)]
	if en_val:
		en_val.text = "%d/%d" % [int(p.energy), int(p.max_energy)]
	if self_hp_text:
		self_hp_text.text = "%d/%d" % [int(p.hp), int(p.max_hp)]
		var self_w := self_hp_bg.size.x if self_hp_bg else 68.0
		var self_h := self_hp_bg.size.y if self_hp_bg else 10.0
		_set_seg_bar(self_hp_fill, p.hp / maxf(1.0, p.max_hp), self_w, self_h)
	_refresh_ally_count()
	var hp_inner_w := (hp_slot.size.x - 2.0) if hp_slot else maxf(2.0, hp_bar_w - 2.0)
	var hp_inner_h := (hp_slot.size.y - 2.0) if hp_slot else 14.0
	var en_inner_w := (en_slot.size.x - 2.0) if en_slot else hp_inner_w
	var en_inner_h := (en_slot.size.y - 2.0) if en_slot else hp_inner_h
	_set_seg_bar(hp_fill, p.hp / maxf(1.0, p.max_hp), hp_inner_w, hp_inner_h)
	_set_seg_bar(energy_fill, p.energy / maxf(1.0, p.max_energy), en_inner_w, en_inner_h)
	if dmg_val:
		dmg_val.text = str(int(round(p.base_damage * p.damage_mult)))
		armor_val.text = str(int(round(p.armor)))
		speed_val.text = "%.1f" % (p.base_speed * p.move_speed_mult)
		range_val.text = "%.1f" % p.base_range

	var skills: Array = p.config.get("skills", [])
	for i in range(mini(4, skill_icons.size())):
		var cd: float = p.cooldowns[i]
		var cost := float(skills[i].cost) if i < skills.size() else 0.0
		var cd_max := float(skills[i].cooldown) if i < skills.size() else 1.0
		skill_icons[i].set_state(cd, cd_max, p.energy >= cost)
	queue_redraw()


func toggle_map_info() -> void:
	_toggle_overlay("map")


func toggle_menu() -> void:
	_toggle_overlay("menu")


func toggle_allies() -> void:
	_toggle_overlay("allies")


func toggle_intel() -> void:
	_toggle_overlay("intel")


func _toggle_overlay(kind: String) -> void:
	if overlay_kind == kind:
		_close_overlay()
		return
	overlay_kind = kind
	if overlay_panel == null or not is_instance_valid(overlay_panel):
		overlay_panel = Panel.new()
		overlay_panel.mouse_filter = Control.MOUSE_FILTER_STOP
		overlay_panel.add_theme_stylebox_override("panel", _mecha_panel())
		add_child(overlay_panel)
	_fill_overlay(kind)
	_refresh_top_menu_styles()
	_layout_combat_hud()


func _close_overlay() -> void:
	overlay_kind = ""
	if overlay_panel and is_instance_valid(overlay_panel):
		overlay_panel.queue_free()
		overlay_panel = null
	_refresh_top_menu_styles()


func _refresh_ally_count() -> void:
	if top_ally_label == null or Global.game == null:
		return
	var n := 0
	for t in Global.game.tank_list:
		if is_instance_valid(t) and t.alive and t.team == Global.game.local_team and not t.is_creep:
			n += 1
	top_ally_label.text = str(n)


func _fill_overlay(kind: String) -> void:
	if overlay_panel == null or not is_instance_valid(overlay_panel):
		return
	for c in overlay_panel.get_children():
		overlay_panel.remove_child(c)
		c.free()
	overlay_panel.size = Vector2(320, 280)
	match kind:
		"map":
			overlay_panel.add_child(_label("战场情报", Vector2(12, 8), 18, C_CYAN, 290, 26))
			var elapsed := 0.0
			if Global.game:
				elapsed = float(Global.game.elapsed)
			var mm := int(elapsed) / 60
			var ss := int(elapsed) % 60
			overlay_panel.add_child(_label("作战时间  %02d:%02d" % [mm, ss], Vector2(12, 42), 14, C_TEXT, 290, 22))
			var own: Base = Global.game.get_base(Global.game.local_team) if Global.game else null
			var foe: Base = Global.game.get_base(Global.enemy_team(Global.game.local_team)) if Global.game else null
			var own_hp := "%d / %d" % [int(own.hp), int(own.max_hp)] if own else "--"
			var foe_hp := "%d / %d" % [int(foe.hp), int(foe.max_hp)] if foe else "--"
			overlay_panel.add_child(_label("我方基地  " + own_hp, Vector2(12, 70), 14, C_GREEN, 290, 22))
			overlay_panel.add_child(_label("敌方基地  " + foe_hp, Vector2(12, 96), 14, C_RED, 290, 22))
			overlay_panel.add_child(_label("点小地图可跳转视角", Vector2(12, 132), 13, C_MUTED, 290, 22))
			overlay_panel.add_child(_label("空格：镜头回到自己坦克", Vector2(12, 156), 13, C_MUTED, 290, 22))
		"menu":
			overlay_panel.size = Vector2(280, 180)
			overlay_panel.add_child(_title("作战菜单", Vector2(12, 8), 18, C_CYAN, 250, 26))
			var resume := Button.new()
			resume.text = "继续战斗"
			resume.position = Vector2(16, 50)
			resume.size = Vector2(248, 40)
			GameFonts.apply_ui(resume)
			Global.bind_ui_click(resume)
			resume.pressed.connect(_close_overlay)
			overlay_panel.add_child(resume)
			var leave := Button.new()
			leave.text = "返回大厅"
			leave.position = Vector2(16, 102)
			leave.size = Vector2(248, 40)
			GameFonts.apply_ui(leave)
			Global.bind_ui_click(leave, "back")
			leave.pressed.connect(func() -> void:
				get_tree().reload_current_scene()
			)
			overlay_panel.add_child(leave)
		"allies":
			overlay_panel.size = Vector2(320, 300)
			overlay_panel.add_child(_label("友军单位", Vector2(12, 8), 18, C_CYAN, 290, 26))
			var y := 42.0
			if Global.game:
				for t in Global.game.tank_list:
					if not is_instance_valid(t) or t.team != Global.game.local_team or t.is_creep:
						continue
					var cfg := TankConfig.get_config(t.role)
					var state := "存活" if t.alive else "被毁"
					var line := "%s  %s  %d/%d  %s" % [cfg.name, cfg.title, int(t.hp), int(t.max_hp), state]
					overlay_panel.add_child(_label(line, Vector2(12, y), 13, C_TEXT if t.alive else C_MUTED, 296, 20))
					y += 22.0
					if y > 270.0:
						break
		"intel":
			overlay_panel.size = Vector2(340, 280)
			overlay_panel.add_child(_label("战场战报", Vector2(12, 8), 18, C_CYAN, 310, 26))
			var y2 := 42.0
			if intel_log.is_empty():
				overlay_panel.add_child(_label("暂无战报", Vector2(12, y2), 13, C_MUTED, 310, 20))
			else:
				for i in range(intel_log.size() - 1, -1, -1):
					overlay_panel.add_child(_label(str(intel_log[i]), Vector2(12, y2), 13, C_TEXT, 316, 20))
					y2 += 20.0
					if y2 > 250.0:
						break


func show_message(text: String, duration: float = 2.0) -> void:
	message_label.text = text
	message_label.visible = true
	_message_timer = duration
	intel_log.append(text)
	if intel_log.size() > 12:
		intel_log.pop_front()
	if overlay_kind == "intel":
		_fill_overlay("intel")


func add_damage_text(pos: Vector3, value: int, team: int, camera: Camera3D) -> void:
	var l := _label(str(value), Vector2.ZERO, 22, C_GOLD if team == Global.Team.BLUE else C_RED, 90, 30, HORIZONTAL_ALIGNMENT_CENTER)
	add_child(l)
	_damage_texts.append({"label": l, "pos": pos, "life": 1.0, "camera": camera})


func _process(delta: float) -> void:
	if _message_timer > 0.0:
		_message_timer -= delta
		if _message_timer <= 0.0:
			message_label.visible = false
	if combat_root:
		var in_battle: bool = Global.game != null and Global.game.state == 1
		combat_root.visible = in_battle
		if not in_battle and overlay_kind != "":
			_close_overlay()
		elif overlay_kind == "map" or overlay_kind == "allies":
			_overlay_acc += delta
			if _overlay_acc >= 0.25:
				_overlay_acc = 0.0
				_fill_overlay(overlay_kind)
	if portrait_pivot and is_instance_valid(portrait_pivot):
		portrait_pivot.rotation.y += delta * 0.55
	if self_pivot and is_instance_valid(self_pivot):
		self_pivot.rotation.y += delta * 0.55
	if select_panel == null or not is_instance_valid(select_panel) or not select_panel.visible:
		for p in _preview_pivots:
			if is_instance_valid(p):
				p.rotation.y += delta * 0.55
	var to_remove: Array = []
	for d in _damage_texts:
		d.life -= delta
		if d.life <= 0.0:
			to_remove.append(d)
			continue
		var cam: Camera3D = d.camera
		if cam:
			var sp := cam.unproject_position(d.pos + Vector3(0, (1.0 - d.life) * 1.2, 0))
			d.label.position = sp - Vector2(45, 15)
			d.label.modulate.a = clampf(d.life * 1.5, 0.0, 1.0)
	for d in to_remove:
		d.label.queue_free()
		_damage_texts.erase(d)
	queue_redraw()


func _draw() -> void:
	if Global.game == null or Global.game.state == 0:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var vp_size: Vector2 = get_viewport().size
	for tank in Global.game.tank_list:
		if not is_instance_valid(tank) or not tank.alive:
			continue
		if tank.team != Global.game.local_team and not Global.game.is_world_visible(tank.global_position):
			continue
		var sp := cam.unproject_position(tank.global_position + Vector3(0, 2.0, 0))
		if sp.x < -50 or sp.x > vp_size.x + 50 or sp.y < -50 or sp.y > vp_size.y + 50:
			continue
		_draw_bars(sp, tank.hp / maxf(1.0, tank.max_hp), tank.energy / maxf(1.0, tank.max_energy),
			tank.team == Global.Team.BLUE, tank.shield > 0.0, tank.is_player)
	for team in [Global.Team.BLUE, Global.Team.RED]:
		var b: Base = Global.game.get_base(team)
		if b == null or not is_instance_valid(b):
			continue
		if team != Global.game.local_team and not Global.game.is_world_visible(b.global_position):
			continue
		var sp := cam.unproject_position(b.global_position + Vector3(0, 3.4, 0))
		_draw_bars(sp, b.hp / b.max_hp, 0.0, team == Global.Team.BLUE, false, true, true)


func _draw_bars(sp: Vector2, hp_ratio: float, en_ratio: float, blue: bool, shielded: bool, is_player: bool, is_base: bool = false) -> void:
	var w := 78.0 if is_base else 56.0
	var h := 6.0
	var x := sp.x - w / 2.0
	var y := sp.y
	draw_rect(Rect2(x - 1, y - 1, w + 2, h + 2), Color(0, 0, 0, 0.82))
	var hp_color := Color(0.92, 0.28, 0.24) if not blue else Color(0.86, 0.26, 0.22)
	if shielded:
		hp_color = Color(0.5, 0.95, 1.0)
	var segs := 8
	var gap := 1.0
	var seg_w := (w - gap * float(segs - 1)) / float(segs)
	var filled := clampf(hp_ratio, 0.0, 1.0) * float(segs)
	for i in range(segs):
		var sx := x + float(i) * (seg_w + gap)
		draw_rect(Rect2(sx, y, seg_w, h), Color(0.12, 0.10, 0.10, 0.9))
		var part := clampf(filled - float(i), 0.0, 1.0)
		if part > 0.0:
			draw_rect(Rect2(sx, y, seg_w * part, h), hp_color)
	if is_player or is_base:
		draw_rect(Rect2(x - 2, y - 2, w + 4, h + 4), Color(1, 1, 1, 0.28), false)
