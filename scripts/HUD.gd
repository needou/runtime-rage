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

# 统一配色（Dota1 暗金属 + 鎏金）
const C_BG := Color(0.025, 0.040, 0.055, 0.94)
const C_PANEL := Color(0.070, 0.095, 0.115, 0.96)
const C_PANEL_DARK := Color(0.040, 0.058, 0.075, 0.96)
const C_GOLD := Color(0.97, 0.80, 0.40)
const C_GOLD_DIM := Color(0.62, 0.50, 0.26)
const C_TEXT := Color(0.92, 0.94, 0.92)
const C_MUTED := Color(0.62, 0.70, 0.72)
const C_GREEN := Color(0.42, 0.92, 0.50)
const C_RED := Color(1.0, 0.48, 0.42)
const C_HP := Color(0.36, 0.86, 0.46)
const C_ENERGY := Color(0.32, 0.64, 1.0)

var select_panel: Control = null
var result_panel: Control = null
var message_label: Label = null
var _message_timer: float = 0.0

var role_name_label: Label = null
var role_tag_label: Label = null
var hp_fill: ColorRect = null
var hp_text: Label = null
var energy_fill: ColorRect = null
var energy_text: Label = null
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


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(VIEW_W, VIEW_H)
	_build_hud()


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


func _bar_slot(parent: Control, pos: Vector2, size: Vector2) -> Panel:
	var bg := Panel.new()
	bg.position = pos
	bg.size = size
	bg.add_theme_stylebox_override("panel", _panel(Color(0.02, 0.03, 0.04, 0.9), Color(0.35, 0.42, 0.45), 1, 4))
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bg)
	return bg


# ---------------------------------------------------------------- 战斗 HUD 骨架
func _build_hud() -> void:
	# 顶部信息条
	var bar := ColorRect.new()
	bar.color = C_BG
	bar.position = Vector2.ZERO
	bar.size = Vector2(VIEW_W, 54)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	var accent := ColorRect.new()
	accent.color = C_GOLD_DIM
	accent.position = Vector2(0, 52)
	accent.size = Vector2(VIEW_W, 2)
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(accent)

	add_child(_label("STEEL RIFT", Vector2(22, 10), 24, C_GOLD, 170, 34))
	add_child(_label("·  90 TANK MOBA", Vector2(186, 16), 16, C_MUTED, 220, 28))
	add_child(_label("右键移动   ·   左键攻击   ·   QWER 技能   ·   回基地补给",
		Vector2(300, 14), 14, C_MUTED, 960, 28, HORIZONTAL_ALIGNMENT_RIGHT))

	# 左上状态面板
	var status_panel := Panel.new()
	status_panel.position = Vector2(18, 68)
	status_panel.size = Vector2(300, 116)
	status_panel.add_theme_stylebox_override("panel", _panel(C_PANEL, C_GOLD_DIM, 1, 8))
	status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(status_panel)

	var stripe := ColorRect.new()
	stripe.color = C_GOLD
	stripe.position = Vector2.ZERO
	stripe.size = Vector2(4, 116)
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_panel.add_child(stripe)

	role_name_label = _label("", Vector2(16, 10), 19, C_GOLD, 200, 30)
	status_panel.add_child(role_name_label)

	var tag := Panel.new()
	tag.position = Vector2(222, 13)
	tag.size = Vector2(66, 24)
	tag.add_theme_stylebox_override("panel", _panel(Color(0.16, 0.22, 0.26, 0.9), C_GOLD_DIM, 1, 5))
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_panel.add_child(tag)
	role_tag_label = _label("", Vector2(0, 2), 12, C_TEXT, 66, 20, HORIZONTAL_ALIGNMENT_CENTER)
	tag.add_child(role_tag_label)

	hp_text = _label("", Vector2(16, 46), 13, C_TEXT, 270, 20)
	status_panel.add_child(hp_text)
	var hp_bg := _bar_slot(status_panel, Vector2(16, 68), Vector2(268, 12))
	hp_fill = ColorRect.new()
	hp_fill.color = C_HP
	hp_fill.position = Vector2(1, 1)
	hp_fill.size = Vector2(266, 10)
	hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bg.add_child(hp_fill)

	energy_text = _label("", Vector2(16, 84), 13, C_TEXT, 270, 20)
	status_panel.add_child(energy_text)
	var en_bg := _bar_slot(status_panel, Vector2(16, 98), Vector2(268, 10))
	energy_fill = ColorRect.new()
	energy_fill.color = C_ENERGY
	energy_fill.position = Vector2(1, 1)
	energy_fill.size = Vector2(266, 8)
	energy_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	en_bg.add_child(energy_fill)

	gold_label = _label("金钱  200", Vector2(18, 190), 16, C_GOLD, 220, 26)
	add_child(gold_label)
	add_child(_label("B 打开装备商店", Vector2(18, 214), 13, C_MUTED, 220, 22))

	# 底部技能栏（居中贴底）
	var skill_bar := Panel.new()
	skill_bar.position = Vector2((VIEW_W - 652) / 2.0, VIEW_H - 116)
	skill_bar.size = Vector2(652, 84)
	skill_bar.add_theme_stylebox_override("panel", _panel(C_BG, C_GOLD_DIM, 1, 10))
	skill_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(skill_bar)

	var top_line := ColorRect.new()
	top_line.color = C_GOLD_DIM
	top_line.position = Vector2(10, 0)
	top_line.size = Vector2(632, 2)
	top_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skill_bar.add_child(top_line)

	for i in range(4):
		var box := Panel.new()
		box.position = Vector2(20 + i * 154, 12)
		box.size = Vector2(142, 70)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_theme_stylebox_override("panel", _panel(C_PANEL_DARK, Color(0.28, 0.38, 0.40), 1, 7))
		skill_bar.add_child(box)

		var key_bg := Panel.new()
		key_bg.position = Vector2(8, 7)
		key_bg.size = Vector2(26, 24)
		key_bg.add_theme_stylebox_override("panel", _panel(Color(0.34, 0.26, 0.10, 0.95), C_GOLD, 1, 5))
		key_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(key_bg)
		key_bg.add_child(_label(["Q", "W", "E", "R"][i], Vector2.ZERO, 15, C_GOLD, 26, 24, HORIZONTAL_ALIGNMENT_CENTER))

		var name_l := _label("", Vector2(40, 8), 15, C_TEXT, 96, 24)
		box.add_child(name_l)
		var cd_l := _label("", Vector2(10, 40), 12, C_GREEN, 124, 22)
		box.add_child(cd_l)
		var cost_l := _label("", Vector2(10, 40), 12, C_ENERGY, 124, 22, HORIZONTAL_ALIGNMENT_RIGHT)
		box.add_child(cost_l)

		var mask := ColorRect.new()
		mask.color = Color(0.0, 0.0, 0.0, 0.72)
		mask.position = Vector2(1, 1)
		mask.size = Vector2(140, 68)
		mask.visible = false
		mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(mask)
		var mask_l := _label("", Vector2(0, 18), 20, C_GOLD, 142, 34, HORIZONTAL_ALIGNMENT_CENTER)
		mask.add_child(mask_l)

		skill_boxes.append(box)
		skill_cd_labels.append(cd_l)
		skill_name_labels.append(name_l)
		skill_cost_labels.append(cost_l)
		skill_cd_masks.append(mask)
		skill_mask_labels.append(mask_l)

	message_label = _label("", Vector2(0, 280), 44, C_GOLD, VIEW_W, 80, HORIZONTAL_ALIGNMENT_CENTER)
	message_label.visible = false
	add_child(message_label)


# ---------------------------------------------------------------- 3D 坦克预览
func _get_model(path: String) -> PackedScene:
	if not _model_cache.has(path):
		_model_cache[path] = load(path)
	return _model_cache[path]


func _make_tank_preview(role: int, cfg: Dictionary, size: Vector2) -> SubViewportContainer:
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
	e.background_color = Color(0.055, 0.085, 0.115, 1.0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.70, 0.76, 0.82)
	e.ambient_light_energy = 1.0
	env.environment = e
	vp.add_child(env)

	var cam := Camera3D.new()
	cam.fov = 36.0
	vp.add_child(cam)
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

	# 展台：金属圆盘 + 职业色发光环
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
		inst.scale = Vector3(1.12, 1.12, 1.12)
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
	if select_panel and is_instance_valid(select_panel):
		select_panel.queue_free()
	_preview_pivots.clear()
	select_panel = Control.new()
	select_panel.position = Vector2.ZERO
	select_panel.size = Vector2(VIEW_W, VIEW_H)
	select_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(select_panel)

	var bg := ColorRect.new()
	bg.color = Color(0.015, 0.030, 0.045, 0.92)
	bg.position = Vector2.ZERO
	bg.size = Vector2(VIEW_W, VIEW_H)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	select_panel.add_child(bg)

	var top_line := ColorRect.new()
	top_line.color = C_GOLD_DIM
	top_line.position = Vector2.ZERO
	top_line.size = Vector2(VIEW_W, 2)
	top_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	select_panel.add_child(top_line)

	select_panel.add_child(_label("选择你的坦克", Vector2(0, 30), 44, C_GOLD, VIEW_W, 62, HORIZONTAL_ALIGNMENT_CENTER))
	select_panel.add_child(_label("四种战车 · 各有优劣 —— 挑选属于你的战斗方式",
		Vector2(0, 94), 17, C_MUTED, VIEW_W, 32, HORIZONTAL_ALIGNMENT_CENTER))

	var divider := ColorRect.new()
	divider.color = Color(0.55, 0.45, 0.24, 0.5)
	divider.position = Vector2(440, 132)
	divider.size = Vector2(400, 1)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	select_panel.add_child(divider)

	var card_w := 286.0
	var card_h := 536.0
	var gap := 18.0
	var start_x := (VIEW_W - (card_w * 4 + gap * 3)) / 2.0
	for i in range(4):
		var card := _make_role_card(i, card_w, card_h)
		card.position = Vector2(start_x + i * (card_w + gap), 148)
		select_panel.add_child(card)


func _make_role_card(role: int, w: float, h: float) -> Panel:
	var cfg := TankConfig.get_config(role)
	var card := Panel.new()
	card.size = Vector2(w, h)
	var style := _panel(C_PANEL, cfg.color.darkened(0.25), 2, 10)
	style.shadow_color = Color(0, 0, 0, 0.55)
	style.shadow_size = 8
	style.shadow_offset = Vector2(0, 4)
	card.add_theme_stylebox_override("panel", style)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# 顶栏色带
	var band := ColorRect.new()
	band.color = cfg.color
	band.position = Vector2(2, 2)
	band.size = Vector2(w - 4, 4)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(band)

	# 3D 模型预览
	var pv_size := Vector2(w - 24, 158)
	var pv := _make_tank_preview(role, cfg, pv_size)
	pv.position = Vector2(12, 12)
	card.add_child(pv)
	var pv_border := Panel.new()
	pv_border.position = Vector2(12, 12)
	pv_border.size = pv_size
	pv_border.add_theme_stylebox_override("panel", _panel(Color(0, 0, 0, 0), cfg.color.darkened(0.35), 1, 7))
	pv_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(pv_border)

	# 职业名 + 定位徽章
	card.add_child(_label(cfg.name, Vector2(14, 178), 24, cfg.color, 170, 34))
	var tag := Panel.new()
	tag.position = Vector2(w - 84, 182)
	tag.size = Vector2(70, 24)
	tag.add_theme_stylebox_override("panel", _panel(cfg.color * 0.22, cfg.color, 1, 6))
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(tag)
	tag.add_child(_label(cfg.title, Vector2.ZERO, 13, Color(1, 1, 1), 70, 24, HORIZONTAL_ALIGNMENT_CENTER))

	# 描述
	var desc_l := _label(cfg.desc, Vector2(14, 214), 12, C_MUTED, w - 28, 34)
	desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_l.add_theme_constant_override("line_spacing", 2)
	card.add_child(desc_l)

	var sep1 := _sep(254, w)
	card.add_child(sep1)

	# 属性可视化条
	var stat_rows := [
		["生命", str(int(cfg.max_hp)), int(cfg.max_hp) / 520.0, C_HP],
		["护甲", str(int(cfg.armor)), cfg.armor / 9.0, Color(0.70, 0.78, 0.86)],
		["移速", "%.1f" % cfg.speed, cfg.speed / 7.6, Color(0.45, 0.88, 0.72)],
		["伤害", str(int(cfg.damage)), cfg.damage / 44.0, Color(0.98, 0.62, 0.35)],
	]
	for j in range(stat_rows.size()):
		var r: Array = stat_rows[j]
		var y := 260 + j * 20
		card.add_child(_label(str(r[0]), Vector2(14, y), 12, C_MUTED, 38, 18))
		var slot := _bar_slot(card, Vector2(54, y + 4), Vector2(150, 9))
		var f := ColorRect.new()
		f.color = r[3]
		f.position = Vector2(1, 1)
		f.size = Vector2(148 * clampf(float(r[2]), 0.08, 1.0), 7)
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(f)
		card.add_child(_label(str(r[1]), Vector2(210, y), 12, C_TEXT, 60, 18, HORIZONTAL_ALIGNMENT_RIGHT))

	card.add_child(_sep(344, w))
	var pros := _label("+" + cfg.pros, Vector2(14, 350), 11, C_GREEN, w - 28, 18)
	pros.add_theme_constant_override("outline_size", 1)
	card.add_child(pros)
	var cons := _label("-" + cfg.cons, Vector2(14, 368), 11, C_RED, w - 28, 18)
	cons.add_theme_constant_override("outline_size", 1)
	card.add_child(cons)

	card.add_child(_sep(390, w))
	card.add_child(_label("技能", Vector2(14, 394), 11, C_GOLD, 40, 18))
	var skills: Array = cfg.skills
	for j in range(skills.size()):
		var s: Dictionary = skills[j]
		var y := 414 + j * 16
		var kb := Panel.new()
		kb.position = Vector2(14, y + 1)
		kb.size = Vector2(18, 14)
		kb.add_theme_stylebox_override("panel", _panel(Color(0.30, 0.23, 0.10, 0.95), C_GOLD_DIM, 1, 3))
		kb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(kb)
		kb.add_child(_label(str(s.key), Vector2(0, -2), 10, C_GOLD, 18, 16, HORIZONTAL_ALIGNMENT_CENTER))
		card.add_child(_label(str(s.name), Vector2(38, y), 12, C_TEXT, 96, 18))
		card.add_child(_label("%d蓝 / %.0f秒" % [int(s.cost), s.cooldown],
			Vector2(134, y), 10, C_MUTED, w - 148, 18, HORIZONTAL_ALIGNMENT_RIGHT))

	var btn := Button.new()
	btn.text = "选择  " + cfg.name
	btn.position = Vector2(14, h - 50)
	btn.size = Vector2(w - 28, 40)
	btn.add_theme_stylebox_override("normal", _button_style(cfg.color * 0.55, cfg.color))
	btn.add_theme_stylebox_override("hover", _button_style(cfg.color * 0.78, C_GOLD))
	btn.add_theme_stylebox_override("pressed", _button_style(cfg.color * 0.40, cfg.color))
	btn.add_theme_color_override("font_color", Color(1, 1, 1))
	btn.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	btn.add_theme_font_size_override("font_size", 16)
	var role_idx := role
	btn.pressed.connect(func() -> void:
		if Global.game:
			Global.game.start_battle(role_idx)
	)
	card.add_child(btn)
	return card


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
	result_panel = Control.new()
	result_panel.position = Vector2.ZERO
	result_panel.size = Vector2(VIEW_W, VIEW_H)
	result_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(result_panel)
	var bg := ColorRect.new()
	bg.color = Color(0.015, 0.030, 0.045, 0.82)
	bg.position = Vector2.ZERO
	bg.size = Vector2(VIEW_W, VIEW_H)
	result_panel.add_child(bg)

	var frame := Panel.new()
	frame.position = Vector2((VIEW_W - 460) / 2.0, (VIEW_H - 280) / 2.0)
	frame.size = Vector2(460, 280)
	frame.add_theme_stylebox_override("panel", _panel(C_PANEL, C_GOLD if win else C_RED, 2, 12))
	result_panel.add_child(frame)

	frame.add_child(_label("胜  利" if win else "失  败", Vector2(0, 34), 56,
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
	btn.pressed.connect(func() -> void:
		if result_panel and is_instance_valid(result_panel):
			result_panel.queue_free()
			result_panel = null
		get_tree().reload_current_scene()
	)
	frame.add_child(btn)


# ---------------------------------------------------------------- 战斗 HUD 更新
func set_role(role: int) -> void:
	var cfg := TankConfig.get_config(role)
	role_name_label.text = cfg.name
	role_name_label.add_theme_color_override("font_color", cfg.color)
	role_tag_label.text = cfg.title
	var skills: Array = cfg.skills
	for i in range(4):
		skill_name_labels[i].text = skills[i].name if i < skills.size() else ""
		skill_cost_labels[i].text = "%d 蓝" % int(skills[i].cost) if i < skills.size() else ""


func set_gold(amount: int) -> void:
	if gold_label:
		gold_label.text = "金钱  %d" % amount


func toggle_shop() -> void:
	if shop_panel and is_instance_valid(shop_panel):
		shop_panel.queue_free()
		shop_panel = null
		return
	shop_panel = Panel.new()
	shop_panel.position = Vector2(18, 244)
	shop_panel.size = Vector2(280, 268)
	shop_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	shop_panel.add_theme_stylebox_override("panel", _panel(C_PANEL, C_GOLD_DIM, 1, 8))
	add_child(shop_panel)
	shop_panel.add_child(_label("装备商店", Vector2(12, 8), 18, C_GOLD, 250, 28))
	var ids := ["armor", "damage", "speed", "range", "heal"]
	for i in range(ids.size()):
		var item_id: String = ids[i]
		var item: Dictionary = Global.game.SHOP[item_id]
		var btn := Button.new()
		btn.text = "%s  %d    %s" % [str(item.name), int(item.cost), str(item.desc)]
		btn.position = Vector2(12, 42 + i * 42)
		btn.size = Vector2(256, 36)
		btn.pressed.connect(func() -> void:
			if Global.game:
				Global.game.buy_item(item_id)
		)
		shop_panel.add_child(btn)


func set_combat_info(p: Player) -> void:
	current_player = p
	hp_text.text = "生命   %d / %d" % [int(p.hp), int(p.max_hp)]
	energy_text.text = "能量   %d / %d" % [int(p.energy), int(p.max_energy)]
	hp_fill.size.x = 266 * clampf(p.hp / maxf(1.0, p.max_hp), 0.0, 1.0)
	energy_fill.size.x = 266 * clampf(p.energy / maxf(1.0, p.max_energy), 0.0, 1.0)

	var skills: Array = p.config.get("skills", [])
	for i in range(4):
		var cd: float = p.cooldowns[i]
		var cost := int(skills[i].cost) if i < skills.size() else 0
		if cd > 0.0:
			skill_cd_labels[i].text = "冷却中"
			skill_cd_labels[i].add_theme_color_override("font_color", C_RED)
			skill_cd_masks[i].visible = true
			skill_mask_labels[i].text = "%.1f" % cd
		else:
			var enough: bool = p.energy >= cost
			skill_cd_labels[i].text = "就绪" if enough else "能量不足"
			skill_cd_labels[i].add_theme_color_override("font_color", C_GREEN if enough else C_MUTED)
			skill_cd_masks[i].visible = false
	queue_redraw()


func show_message(text: String, duration: float = 2.0) -> void:
	message_label.text = text
	message_label.visible = true
	_message_timer = duration


func add_damage_text(pos: Vector3, value: int, team: int, camera: Camera3D) -> void:
	var l := _label(str(value), Vector2.ZERO, 22, C_GOLD if team == Global.Team.BLUE else C_RED, 90, 30, HORIZONTAL_ALIGNMENT_CENTER)
	add_child(l)
	_damage_texts.append({"label": l, "pos": pos, "life": 1.0, "camera": camera})


func _process(delta: float) -> void:
	if _message_timer > 0.0:
		_message_timer -= delta
		if _message_timer <= 0.0:
			message_label.visible = false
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
	var w := 78.0 if is_base else 54.0
	var h := 7.0
	var x := sp.x - w / 2.0
	var y := sp.y
	draw_rect(Rect2(x - 1, y - 1, w + 2, h + 2), Color(0, 0, 0, 0.8))
	var hp_color := Color(0.3, 0.8, 1.0) if blue else Color(1.0, 0.35, 0.3)
	if shielded:
		hp_color = Color(0.5, 0.95, 1.0)
	draw_rect(Rect2(x, y, w * clampf(hp_ratio, 0.0, 1.0), h), hp_color)
	draw_rect(Rect2(x, y, w, h), Color(1, 1, 1, 0.25), false)
	if not is_base:
		draw_rect(Rect2(x - 1, y + h + 1, w + 2, 4), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(x, y + h + 1, w * clampf(en_ratio, 0.0, 1.0), 3), Color(0.5, 0.6, 1.0))
	if is_player or is_base:
		draw_rect(Rect2(x - 2, y - 2, w + 4, h + 4), Color(1, 1, 1, 0.5), false)
