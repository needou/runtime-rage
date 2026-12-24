class_name CameraRig
extends Camera3D
## 2.5D 斜角摄像机：Dota1 风格自由视角。
## 鼠标移到屏幕边缘会平移视角；点击小地图跳转；空格回到玩家；滚轮缩放。

var target: Node3D = null
# Dota1 风格近景斜视角：一屏只覆盖地图约 1/3 宽，靠滚屏与小地图导航
var offset := Vector3(0, 22, 16)
var follow_speed := 4.0
var pan_speed := 46.0
var edge_size := 46.0
# 注视点锁在地图内，视野边缘落到密林和雾上，看不到地图外的空地
var bound_x: float = Global.HALF_COLS * Global.TILE_SIZE - 2.0
var bound_z: float = Global.HALF_ROWS * Global.TILE_SIZE - 2.0
var shake := 0.0
var zoom := 1.0

# 相机当前注视的地面点（自由视角核心）
var focus := Vector3.ZERO
# 是否处于“跟随玩家”模式：一旦玩家边缘滚屏/点小地图就切到自由模式
var follow_player := true


func _ready() -> void:
	fov = 46.0
	near = 0.1
	far = 160.0
	global_position = offset
	look_at(Vector3(0, 0, -1.5), Vector3.UP)


func set_target(t: Node3D) -> void:
	target = t
	follow_player = true
	if target:
		focus = target.global_position
		focus.y = Global.terrain_height(focus)
		global_position = focus + offset * zoom


## 小地图点击跳转：把注视点直接移到指定地面位置（自由模式）
func focus_on(pos: Vector3) -> void:
	follow_player = false
	focus.x = clampf(pos.x, -bound_x, bound_x)
	focus.z = clampf(pos.z, -bound_z, bound_z)
	focus.y = Global.terrain_height(focus)


## 回到玩家并立刻切到坦克视野
func focus_player() -> void:
	follow_player = true
	if target and is_instance_valid(target):
		focus = target.global_position
		focus.x = clampf(focus.x, -bound_x, bound_x)
		focus.z = clampf(focus.z, -bound_z, bound_z)
		focus.y = Global.terrain_height(focus)
		global_position = focus + offset * zoom
		look_at(focus + Vector3(0, 0.35, -1.5), Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if Global.game == null or Global.game.state != 1:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = clampf(zoom - 0.08, 0.55, 1.22)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = clampf(zoom + 0.08, 0.55, 1.22)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			focus_player()


func _process(delta: float) -> void:
	var pan := Vector3.ZERO

	# 边缘滚屏：鼠标靠近屏幕边缘时平移视角。
	# 底栏会挡住战场下沿，向下看时以操作栏上沿作为滚屏边，不必再钻到屏幕最底。
	if Global.game != null and Global.game.state == 1:
		var mp := get_viewport().get_mouse_position()
		var vs: Vector2 = get_viewport().get_visible_rect().size
		if vs.x < 2.0 or vs.y < 2.0:
			vs = Vector2(get_viewport().size)
		if not _over_minimap(mp):
			var e := edge_size
			var speed := pan_speed * zoom
			var top_edge := e
			var bottom_edge := vs.y - e
			var hud: HUD = Global.game.hud
			if hud:
				top_edge = maxf(e, hud.get_top_bar_height())
				bottom_edge = minf(vs.y - e, hud.get_bottom_bar_top() - e)
			if mp.x < e:
				pan.x -= speed
			elif mp.x > vs.x - e:
				pan.x += speed
			var block_pan: bool = hud != null and hud.pointer_blocks_camera_pan(mp)
			if mp.y < top_edge:
				pan.z -= speed
			elif mp.y > vs.y - e or (mp.y > bottom_edge and not block_pan):
				pan.z += speed

	if pan.length() > 0.0:
		focus += pan * delta
		follow_player = false
	elif follow_player and target and is_instance_valid(target):
		# 跟随玩家时平滑靠近
		focus = focus.lerp(target.global_position, 1.0 - exp(-3.0 * delta))

	focus.x = clampf(focus.x, -bound_x, bound_x)
	focus.z = clampf(focus.z, -bound_z, bound_z)
	focus.y = Global.terrain_height(focus)

	var desired := focus + offset * zoom
	global_position = global_position.lerp(desired, 1.0 - exp(-follow_speed * delta))

	if shake > 0.0:
		shake = maxf(0.0, shake - delta * 2.5)
		global_position += Vector3(randf_range(-1, 1), randf_range(-0.5, 0.5), randf_range(-1, 1)) * shake

	look_at(focus + Vector3(0, 0.35, -1.5), Vector3.UP)


func _over_minimap(mp: Vector2) -> bool:
	if Global.game == null or Global.game.minimap == null:
		return false
	var mm: Control = Global.game.minimap
	if not mm.visible:
		return false
	return Rect2(mm.position, mm.size).has_point(mp)


func add_shake(amount: float) -> void:
	shake = maxf(shake, amount)
