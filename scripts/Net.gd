extends Node
## 联网客户端：手机号登录、房间大厅、战斗状态同步。

signal login_done(ok: bool, message: String)
signal rooms_updated(rooms: Array)
signal room_updated(room: Dictionary)
signal game_started(payload: Dictionary)
signal game_resumed(payload: Dictionary)
signal host_changed(host_id: String)
signal snapshot_received(tanks: Array)
signal event_received(payload: Dictionary)
signal net_error(message: String)
signal connection_changed(ok: bool)

const DEFAULT_HTTP := "http://127.0.0.1:8080"

var http_base: String = DEFAULT_HTTP
var token: String = ""
var user_id: String = ""
var phone: String = ""
var connected: bool = false

var _http: HTTPRequest
var _ws: WebSocketPeer
var _pending: String = ""
var _ws_wanted := false
var _reconnect_cd: float = 0.0
var _want_online := false


func _ready() -> void:
	_http = HTTPRequest.new()
	add_child(_http)
	_http.request_completed.connect(_on_http_done)
	_ws = WebSocketPeer.new()


func _process(delta: float) -> void:
	if _ws_wanted:
		_ws.poll()
		var state := _ws.get_ready_state()
		if state == WebSocketPeer.STATE_OPEN:
			if not connected:
				connected = true
				connection_changed.emit(true)
			while _ws.get_available_packet_count() > 0:
				var text := _ws.get_packet().get_string_from_utf8()
				_handle_packet(text)
		elif state == WebSocketPeer.STATE_CLOSED:
			if connected:
				connected = false
				connection_changed.emit(false)
			_ws_wanted = false
	elif _want_online and token != "":
		_reconnect_cd -= delta
		if _reconnect_cd <= 0.0:
			_reconnect_cd = 1.5
			connect_ws()


func request_sms(p_phone: String) -> void:
	_pending = "sms"
	phone = p_phone.strip_edges()
	var body := JSON.stringify({"phone": phone})
	var err := _http.request(http_base + "/api/sms", ["Content-Type: application/json"], HTTPClient.METHOD_POST, body)
	if err != OK:
		login_done.emit(false, "连不上服务器，请先启动后台")


func login(p_phone: String, code: String) -> void:
	_pending = "login"
	phone = p_phone.strip_edges()
	var body := JSON.stringify({"phone": phone, "code": code.strip_edges()})
	var err := _http.request(http_base + "/api/login", ["Content-Type: application/json"], HTTPClient.METHOD_POST, body)
	if err != OK:
		login_done.emit(false, "连不上服务器，请先启动后台")


func connect_ws() -> void:
	var url := http_base.replace("http://", "ws://").replace("https://", "wss://") + "/ws?token=" + token
	_ws = WebSocketPeer.new()
	var err := _ws.connect_to_url(url)
	_ws_wanted = err == OK
	_want_online = true
	if err != OK:
		net_error.emit("无法连接对战服务器")


func send(payload: Dictionary) -> void:
	if _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	_ws.send_text(JSON.stringify(payload))


func list_rooms() -> void:
	send({"type": "list_rooms"})


func create_room() -> void:
	send({"type": "create_room"})


func join_room(room_id: String) -> void:
	send({"type": "join_room", "room_id": room_id})


func leave_room() -> void:
	send({"type": "leave_room"})


func set_role(role: int) -> void:
	send({"type": "set_role", "role": role})


func set_team(team: int) -> void:
	send({"type": "set_team", "team": team})


func start_match() -> void:
	send({"type": "start_match"})


func set_ai(team: int, slot: int, ai: bool, role: int = 0) -> void:
	send({"type": "set_ai", "team": team, "slot": slot, "ai": ai, "role": role})


func send_sync(tanks: Array) -> void:
	send({"type": "sync", "tanks": tanks})


func send_event(payload: Dictionary) -> void:
	payload["type"] = "event"
	send(payload)


func _on_http_done(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if code != 200:
		login_done.emit(false, "服务器无响应，请先启动后台")
		return
	var data = JSON.parse_string(body.get_string_from_utf8())
	if typeof(data) != TYPE_DICTIONARY:
		login_done.emit(false, "服务器返回异常")
		return
	if _pending == "sms":
		if data.get("ok", false):
			login_done.emit(true, str(data.get("hint", "验证码随便填")))
		else:
			login_done.emit(false, str(data.get("error", "发送失败")))
		return
	if _pending == "login":
		if data.get("ok", false):
			token = str(data.get("token", ""))
			user_id = str(data.get("user_id", ""))
			phone = str(data.get("phone", phone))
			connect_ws()
			login_done.emit(true, "登录成功")
		else:
			login_done.emit(false, str(data.get("error", "登录失败")))


func _handle_packet(text: String) -> void:
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		return
	var typ := str(data.get("type", ""))
	match typ:
		"hello":
			list_rooms()
		"rooms":
			rooms_updated.emit(data.get("rooms", []))
		"joined", "room":
			room_updated.emit(data.get("room", {}))
		"left":
			room_updated.emit({})
			list_rooms()
		"game_start":
			game_started.emit(data)
		"game_resume":
			game_resumed.emit(data)
		"host_changed":
			host_changed.emit(str(data.get("host_id", "")))
		"snapshot":
			snapshot_received.emit(data.get("tanks", []))
		"event":
			event_received.emit(data)
		"error":
			net_error.emit(str(data.get("error", "出错了")))
