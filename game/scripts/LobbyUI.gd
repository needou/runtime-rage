class_name LobbyUI
extends Control
## 登录、房间列表与 5v5 房间准备界面。

const VIEW_W := 1280.0
const VIEW_H := 720.0
const C_BG := Color(0.025, 0.040, 0.055, 0.94)
const C_PANEL := Color(0.070, 0.095, 0.115, 0.96)
const C_GOLD := Color(0.97, 0.80, 0.40)
const C_TEXT := Color(0.92, 0.94, 0.92)
const C_MUTED := Color(0.62, 0.70, 0.72)
const ROLE_NAMES := ["守护者", "疾风者", "烈焰炮", "守护之光"]

var phone_edit: LineEdit
var code_edit: LineEdit
var status_label: Label
var login_panel: Control
var lobby_panel: Control
var room_panel: Control
var room_list: ItemList
var room_info: Label
var slot_box: VBoxContainer
var current_room: Dictionary = {}


var login_card: Panel
var lobby_card: Panel
var room_card: Panel


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_login()
	_build_lobby()
	_build_room()
	lobby_panel.visible = false
	room_panel.visible = false
	Net.login_done.connect(_on_login_done)
	Net.rooms_updated.connect(_on_rooms)
	Net.room_updated.connect(_on_room)
	Net.game_started.connect(_on_game_started)
	Net.game_resumed.connect(_on_game_resumed)
	Net.net_error.connect(_on_net_error)
	get_viewport().size_changed.connect(_relayout)
	_relayout()


func _build_login() -> void:
	login_panel = _full_panel()
	add_child(login_panel)
	var card := _card(Vector2(410, 150), Vector2(460, 470))
	login_card = card
	login_panel.add_child(card)
	card.add_child(_title("联网对战", Vector2(0, 24), 36, C_GOLD, 460, 48, HORIZONTAL_ALIGNMENT_CENTER))
	card.add_child(_label("输入手机号即可登录，验证码随便填", Vector2(0, 78), 16, C_MUTED, 460, 28, HORIZONTAL_ALIGNMENT_CENTER))
	card.add_child(_label("手机号", Vector2(50, 130), 16, C_TEXT, 120, 24))
	phone_edit = _edit(Vector2(50, 158), "例如 13800000001")
	card.add_child(phone_edit)
	card.add_child(_label("验证码", Vector2(50, 210), 16, C_TEXT, 120, 24))
	code_edit = _edit(Vector2(50, 238), "任意数字")
	card.add_child(code_edit)
	card.add_child(_btn("获取验证码", Vector2(50, 292), Vector2(170, 42), _on_sms))
	card.add_child(_btn("登录", Vector2(240, 292), Vector2(170, 42), _on_login, "confirm"))
	card.add_child(_btn("单机作战", Vector2(50, 346), Vector2(360, 36), _on_offline, "confirm"))
	status_label = _label("", Vector2(30, 430), 15, C_GOLD, 400, 40, HORIZONTAL_ALIGNMENT_CENTER)
	card.add_child(status_label)


func _build_lobby() -> void:
	lobby_panel = _full_panel()
	add_child(lobby_panel)
	var card := _card(Vector2(240, 70), Vector2(800, 580))
	lobby_card = card
	lobby_panel.add_child(card)
	card.add_child(_title("选择房间", Vector2(0, 18), 32, C_GOLD, 800, 44, HORIZONTAL_ALIGNMENT_CENTER))
	card.add_child(_label("每边最多 5 人，空位由房主决定是否放 AI", Vector2(0, 62), 16, C_MUTED, 800, 26, HORIZONTAL_ALIGNMENT_CENTER))
	room_list = ItemList.new()
	room_list.position = Vector2(40, 110)
	room_list.size = Vector2(720, 340)
	GameFonts.apply_ui(room_list)
	room_list.item_selected.connect(func(_idx: int) -> void:
		Global.play_ui("click")
	)
	card.add_child(room_list)
	card.add_child(_btn("刷新", Vector2(40, 470), Vector2(160, 44), func() -> void: Net.list_rooms()))
	card.add_child(_btn("创建房间", Vector2(220, 470), Vector2(180, 44), func() -> void: Net.create_room()))
	card.add_child(_btn("加入房间", Vector2(420, 470), Vector2(180, 44), _on_join, "confirm"))
	card.add_child(_btn("单机作战", Vector2(620, 470), Vector2(140, 44), _on_offline, "confirm"))


func _build_room() -> void:
	room_panel = _full_panel()
	add_child(room_panel)
	var card := _card(Vector2(180, 50), Vector2(920, 620))
	room_card = card
	room_panel.add_child(card)
	room_info = _label("", Vector2(30, 16), 18, C_TEXT, 860, 36, HORIZONTAL_ALIGNMENT_LEFT)
	card.add_child(room_info)
	slot_box = VBoxContainer.new()
	slot_box.position = Vector2(30, 58)
	slot_box.size = Vector2(860, 380)
	card.add_child(slot_box)
	card.add_child(_btn("加入蓝队", Vector2(30, 460), Vector2(150, 42), func() -> void: Net.set_team(0)))
	card.add_child(_btn("加入红队", Vector2(190, 460), Vector2(150, 42), func() -> void: Net.set_team(1)))
	for i in range(4):
		var role := i
		card.add_child(_btn(ROLE_NAMES[i], Vector2(30 + i * 160, 516), Vector2(150, 40), func() -> void: Net.set_role(role)))
	card.add_child(_btn("开始战斗", Vector2(680, 460), Vector2(200, 44), func() -> void: Net.start_match(), "confirm"))
	card.add_child(_btn("离开房间", Vector2(680, 516), Vector2(200, 40), func() -> void: Net.leave_room(), "back"))


func _on_sms() -> void:
	if phone_edit.text.strip_edges() == "":
		status_label.text = "请输入手机号"
		return
	status_label.text = "正在发送验证码..."
	Net.request_sms(phone_edit.text)


func _on_login() -> void:
	if phone_edit.text.strip_edges() == "" or code_edit.text.strip_edges() == "":
		status_label.text = "手机号和验证码都要填"
		return
	status_label.text = "正在登录..."
	Net.login(phone_edit.text, code_edit.text)


func _on_offline() -> void:
	visible = false
	if Global.game and Global.game.hud:
		Global.game.hud.show_character_select()


func _on_login_done(ok: bool, message: String) -> void:
	status_label.text = message
	if ok and Net.token != "":
		login_panel.visible = false
		lobby_panel.visible = true
		room_panel.visible = false


func _on_rooms(rooms: Array) -> void:
	room_list.clear()
	for r in rooms:
		if typeof(r) != TYPE_DICTIONARY:
			continue
		var line := "%s    %d/10    %s" % [str(r.get("name", "")), int(r.get("players", 0)), str(r.get("state", ""))]
		var idx := room_list.add_item(line)
		room_list.set_item_metadata(idx, str(r.get("id", "")))


func _on_join() -> void:
	var sel := room_list.get_selected_items()
	if sel.is_empty():
		return
	var room_id := str(room_list.get_item_metadata(sel[0]))
	Net.join_room(room_id)


func _on_room(room: Dictionary) -> void:
	current_room = room
	if room.is_empty():
		room_panel.visible = false
		lobby_panel.visible = true
		Net.list_rooms()
		return
	lobby_panel.visible = false
	room_panel.visible = true
	room_info.text = "%s    房主可给空位加 AI，不加就留空" % str(room.get("name", ""))
	_rebuild_slots(room)


func _on_game_started(payload: Dictionary) -> void:
	visible = false
	if Global.game:
		Global.game.start_online_battle(payload)


func _on_game_resumed(_payload: Dictionary) -> void:
	visible = false


func _on_net_error(message: String) -> void:
	if status_label:
		status_label.text = message
	if Global.game and Global.game.hud:
		Global.game.hud.show_message(message, 2.0)


func _rebuild_slots(room: Dictionary) -> void:
	if slot_box == null:
		return
	for c in slot_box.get_children():
		c.queue_free()
	var host := str(room.get("host_id", "")) == Net.user_id
	slot_box.add_child(_label("蓝队", Vector2.ZERO, 18, Color(0.4, 0.7, 1.0), 200, 26))
	_add_team_slots(room.get("blue", []), 0, host)
	slot_box.add_child(_label("红队", Vector2.ZERO, 18, Color(1.0, 0.45, 0.4), 200, 26))
	_add_team_slots(room.get("red", []), 1, host)


func _add_team_slots(units: Array, team: int, host: bool) -> void:
	for u in units:
		if typeof(u) != TYPE_DICTIONARY:
			continue
		var slot := int(u.get("slot", 0))
		var row := HBoxContainer.new()
		var text := "座位 %d    " % (slot + 1)
		if bool(u.get("empty", false)):
			text += "空位"
		elif bool(u.get("ai", false)):
			text += "AI  " + ROLE_NAMES[clampi(int(u.get("role", 0)), 0, 3)]
		else:
			var online := "在线" if bool(u.get("connected", true)) else "掉线"
			text += "%s    %s    %s" % [str(u.get("phone", "")), ROLE_NAMES[clampi(int(u.get("role", 0)), 0, 3)], online]
		row.add_child(_label(text, Vector2.ZERO, 16, C_TEXT, 520, 28))
		if host and (bool(u.get("empty", false)) or bool(u.get("ai", false))):
			var btn := Button.new()
			var make_ai := not bool(u.get("ai", false))
			btn.text = "设为 AI" if make_ai else "清空"
			btn.custom_minimum_size = Vector2(100, 28)
			GameFonts.apply_ui(btn)
			Global.bind_ui_click(btn)
			btn.pressed.connect(func() -> void:
				Net.set_ai(team, slot, make_ai, 0)
			)
			row.add_child(btn)
		slot_box.add_child(row)


func _relayout() -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.x < 2.0:
		vp = Vector2(VIEW_W, VIEW_H)
	for panel in [login_panel, lobby_panel, room_panel]:
		if panel == null:
			continue
		panel.position = Vector2.ZERO
		panel.size = vp
		for child in panel.get_children():
			if child is ColorRect:
				child.size = vp
	_center_card(login_card, vp)
	_center_card(lobby_card, vp)
	_center_card(room_card, vp)


func _center_card(card: Panel, vp: Vector2) -> void:
	if card == null:
		return
	card.position = Vector2((vp.x - card.size.x) * 0.5, (vp.y - card.size.y) * 0.5)


func _full_panel() -> Control:
	var p := Control.new()
	p.position = Vector2.ZERO
	p.size = Vector2(VIEW_W, VIEW_H)
	var bg := ColorRect.new()
	bg.color = C_BG
	bg.size = Vector2(VIEW_W, VIEW_H)
	p.add_child(bg)
	return p


func _card(pos: Vector2, size: Vector2) -> Panel:
	var card := Panel.new()
	card.position = pos
	card.size = size
	var s := StyleBoxFlat.new()
	s.bg_color = C_PANEL
	s.border_color = C_GOLD
	s.set_border_width_all(2)
	s.set_corner_radius_all(10)
	card.add_theme_stylebox_override("panel", s)
	return card


func _label(text: String, pos: Vector2, size_pt: int, color: Color, w: float, h: float, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = Vector2(w, h)
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size_pt)
	l.add_theme_color_override("font_color", color)
	GameFonts.apply_ui(l)
	return l


func _title(text: String, pos: Vector2, size_pt: int, color: Color, w: float, h: float, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := _label(text, pos, size_pt, color, w, h, align)
	GameFonts.apply_display(l)
	return l


func _edit(pos: Vector2, placeholder: String) -> LineEdit:
	var e := LineEdit.new()
	e.position = pos
	e.size = Vector2(360, 40)
	e.placeholder_text = placeholder
	GameFonts.apply_ui(e)
	return e


func _btn(text: String, pos: Vector2, size: Vector2, cb: Callable, sound: String = "click") -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = size
	Global.bind_ui_click(b, sound)
	b.pressed.connect(cb)
	GameFonts.apply_ui(b)
	return b
