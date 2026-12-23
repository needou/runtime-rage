class_name Base
extends Node3D
## 队伍基地：装甲碉堡、能量核心、围栏与四座防御炮塔。被摧毁后从场景中消失。

var team: int = Global.Team.BLUE
var max_hp: float = 1200.0
var hp: float = 1200.0
var alive: bool = true
var radius: float = 1.7

var _turrets: Array = []
var _fire_timer: Array = []
var _core_mat: StandardMaterial3D = null
var _core: MeshInstance3D = null
var _ring: MeshInstance3D = null
var _ring2: MeshInstance3D = null
var _radar: Node3D = null


func setup(p_team: int) -> void:
	team = p_team
	_build_visual()


func _mat(color: Color, metal: float = 0.55, rough: float = 0.42, emit: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy = emit
	return m


func _mesh(mesh: Mesh, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	(parent if parent else self).add_child(mi)
	return mi


func _box(size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, parent: Node = null) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(mesh, pos, mat, rot, parent)


func _cyl(r_top: float, r_bot: float, height: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, parent: Node = null) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bot
	mesh.height = height
	mesh.radial_segments = 16
	return _mesh(mesh, pos, mat, rot, parent)


func _build_visual() -> void:
	var team_color: Color = Global.TEAM_COLORS[team]
	var steel := _mat(Color(0.34, 0.37, 0.41), 0.78, 0.34)
	var dark := _mat(Color(0.13, 0.15, 0.17), 0.68, 0.48)
	var plate := _mat(Color(0.22, 0.24, 0.27), 0.74, 0.36)
	var concrete := _mat(Color(0.38, 0.36, 0.32), 0.08, 0.86)
	var accent := _mat(team_color, 0.32, 0.28, 1.15)
	var lamp := _mat(team_color.lightened(0.25), 0.18, 0.22, 2.6)
	var glass := _mat(team_color.lightened(0.1), 0.15, 0.12, 1.8)

	# 混凝土基座 + 装甲盘
	_cyl(3.15, 3.35, 0.18, Vector3(0, 0.08, 0), concrete)
	_cyl(2.55, 2.75, 0.22, Vector3(0, 0.26, 0), dark)
	_cyl(2.18, 2.32, 0.16, Vector3(0, 0.44, 0), steel)
	_cyl(1.62, 1.78, 0.12, Vector3(0, 0.56, 0), plate)
	var trim := TorusMesh.new()
	trim.inner_radius = 2.42
	trim.outer_radius = 2.58
	_mesh(trim, Vector3(0, 0.38, 0), accent, Vector3(PI / 2.0, 0, 0))

	# 四角斜撑装甲
	for i in range(4):
		var ang := float(i) * TAU / 4.0 + PI / 4.0
		_box(Vector3(0.72, 0.18, 0.28), Vector3(cos(ang) * 1.85, 0.52, sin(ang) * 1.85), plate, Vector3(0, -ang, 0))

	_build_fence(steel, dark, accent, lamp, concrete)
	_build_bunker(steel, dark, plate, accent, glass, lamp, team_color)

	# 四座防御炮塔，卡在围栏内侧
	var offsets := [Vector3(-2.55, 0, -2.55), Vector3(2.55, 0, -2.55), Vector3(-2.55, 0, 2.55), Vector3(2.55, 0, 2.55)]
	for off in offsets:
		_turrets.append(_make_turret(off, team_color, steel, dark, plate))
		_fire_timer.append(randf_range(0.0, 1.0))


func _build_bunker(steel: Material, dark: Material, plate: Material, accent: Material, glass: Material, lamp: Material, team_color: Color) -> void:
	_cyl(1.08, 1.28, 1.22, Vector3(0, 1.22, 0), steel)
	_cyl(0.92, 1.08, 0.28, Vector3(0, 1.92, 0), dark)
	for i in range(8):
		var ang := float(i) * TAU / 8.0
		_box(Vector3(0.16, 1.12, 0.34), Vector3(cos(ang) * 1.14, 1.22, sin(ang) * 1.14), dark, Vector3(0, -ang, 0))
		_box(Vector3(0.22, 0.18, 0.08), Vector3(cos(ang) * 1.22, 1.48, sin(ang) * 1.22), glass, Vector3(0, -ang, 0))

	# 观察缝与队徽条
	_box(Vector3(1.55, 0.08, 0.08), Vector3(0, 1.62, 1.18), accent)
	_box(Vector3(0.08, 0.08, 1.55), Vector3(1.18, 1.62, 0), accent)

	_core_mat = StandardMaterial3D.new()
	_core_mat.albedo_color = team_color
	_core_mat.emission_enabled = true
	_core_mat.emission = team_color
	_core_mat.emission_energy = 2.4
	_core_mat.metallic = 0.18
	_core_mat.roughness = 0.14
	var crystal := CylinderMesh.new()
	crystal.top_radius = 0.06
	crystal.bottom_radius = 0.42
	crystal.height = 1.55
	crystal.radial_segments = 8
	_core = _mesh(crystal, Vector3(0, 2.78, 0), _core_mat)
	var cap := SphereMesh.new()
	cap.radius = 0.18
	cap.height = 0.36
	_mesh(cap, Vector3(0, 3.58, 0), _core_mat)
	# 能量笼
	for i in range(4):
		var ang := float(i) * TAU / 4.0
		_cyl(0.035, 0.04, 1.42, Vector3(cos(ang) * 0.46, 2.72, sin(ang) * 0.46), steel)

	var torus := TorusMesh.new()
	torus.inner_radius = 0.72
	torus.outer_radius = 0.86
	_ring = _mesh(torus, Vector3(0, 2.28, 0), accent, Vector3(PI / 2.0, 0, 0))
	var torus2 := TorusMesh.new()
	torus2.inner_radius = 1.02
	torus2.outer_radius = 1.12
	_ring2 = _mesh(torus2, Vector3(0, 1.78, 0), _mat(team_color * 0.75, 0.4, 0.28, 0.95), Vector3(PI / 2.0, 0, 0))

	# 通讯桅杆、雷达碟、警示灯
	_cyl(0.045, 0.06, 1.15, Vector3(0.55, 2.42, -0.48), steel)
	_radar = Node3D.new()
	_radar.position = Vector3(0.55, 3.02, -0.48)
	add_child(_radar)
	var dish := CylinderMesh.new()
	dish.top_radius = 0.28
	dish.bottom_radius = 0.06
	dish.height = 0.08
	_mesh(dish, Vector3.ZERO, plate, Vector3(0.7, 0, 0), _radar)
	_mesh(_sphere(0.08), Vector3(0.55, 3.08, -0.48), lamp)
	_box(Vector3(0.18, 0.12, 0.22), Vector3(-0.62, 2.08, 0.42), dark)
	_mesh(_sphere(0.06), Vector3(-0.62, 2.18, 0.42), lamp)


func _sphere(radius: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	return s


func _build_fence(steel: Material, dark: Material, accent: Material, lamp: Material, concrete: Material) -> void:
	var to_center := -global_position
	to_center.y = 0.0
	if to_center.length() < 0.1:
		to_center = Vector3(1, 0, -1) if team == Global.Team.BLUE else Vector3(-1, 0, 1)
	var gate_yaw := atan2(to_center.x, to_center.z)
	var radius := 4.65
	var posts := 20
	for i in range(posts):
		var ang := float(i) * TAU / float(posts)
		var delta := wrapf(ang - gate_yaw, -PI, PI)
		if absf(delta) < 0.40:
			continue
		var p := Vector3(sin(ang) * radius, 0.0, cos(ang) * radius)
		_cyl(0.07, 0.10, 1.28, p + Vector3(0, 0.74, 0), steel)
		_box(Vector3(0.22, 0.10, 0.22), p + Vector3(0, 0.12, 0), concrete)
		if i % 2 == 0:
			_mesh(_sphere(0.065), p + Vector3(0, 1.44, 0), lamp)
		var next_i := (i + 1) % posts
		var ang2 := float(next_i) * TAU / float(posts)
		var delta2 := wrapf(ang2 - gate_yaw, -PI, PI)
		if absf(delta2) < 0.40:
			continue
		var p2 := Vector3(sin(ang2) * radius, 0.0, cos(ang2) * radius)
		var mid := (p + p2) * 0.5
		var rail_len := p.distance_to(p2)
		var yaw := atan2(p2.x - p.x, p2.z - p.z)
		_box(Vector3(0.07, 0.07, rail_len), mid + Vector3(0, 0.42, 0), steel, Vector3(0, yaw, 0))
		_box(Vector3(0.06, 0.06, rail_len), mid + Vector3(0, 0.88, 0), accent, Vector3(0, yaw, 0))
		_box(Vector3(0.05, 0.05, rail_len), mid + Vector3(0, 1.22, 0), dark, Vector3(0, yaw, 0))
		# 竖向栏杆
		for k in range(1, 3):
			var t := float(k) / 3.0
			var bp := p.lerp(p2, t)
			_cyl(0.025, 0.028, 0.82, bp + Vector3(0, 0.82, 0), steel)

	# 入口门柱、横梁、两侧沙袋
	for side in [-0.46, 0.46]:
		var ang: float = gate_yaw + float(side)
		var p := Vector3(sin(ang) * radius, 0.0, cos(ang) * radius)
		_box(Vector3(0.28, 1.72, 0.28), p + Vector3(0, 0.92, 0), accent)
		_mesh(_sphere(0.09), p + Vector3(0, 1.86, 0), lamp)
		var bag := p + Vector3(sin(ang + 1.2 * signf(side)) * 0.55, 0.0, cos(ang + 1.2 * signf(side)) * 0.55)
		_box(Vector3(0.55, 0.28, 0.32), bag + Vector3(0, 0.22, 0), concrete, Vector3(0, ang, 0))
	var gate_mid := Vector3(sin(gate_yaw) * radius, 1.62, cos(gate_yaw) * radius)
	_box(Vector3(1.55, 0.10, 0.12), gate_mid, accent, Vector3(0, gate_yaw, 0))
	# 入口坡道
	var ramp_pos := Vector3(sin(gate_yaw) * (radius - 0.85), 0.08, cos(gate_yaw) * (radius - 0.85))
	_box(Vector3(1.45, 0.10, 1.35), ramp_pos, concrete, Vector3(0, gate_yaw, 0))


func _make_turret(pos: Vector3, color: Color, steel: Material, dark: Material, plate: Material) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	add_child(root)

	_cyl(0.78, 0.90, 0.16, Vector3(0, 0.22, 0), dark, Vector3.ZERO, root)
	_cyl(0.58, 0.70, 0.22, Vector3(0, 0.40, 0), plate, Vector3.ZERO, root)
	_cyl(0.40, 0.50, 0.78, Vector3(0, 0.86, 0), steel, Vector3.ZERO, root)
	var band := TorusMesh.new()
	band.inner_radius = 0.42
	band.outer_radius = 0.52
	_mesh(band, Vector3(0, 1.08, 0), _mat(color, 0.4, 0.28, 1.0), Vector3(PI / 2.0, 0, 0), root)
	_box(Vector3(0.22, 0.28, 0.34), Vector3(-0.42, 0.78, 0.0), dark, Vector3.ZERO, root)

	var head := Node3D.new()
	head.name = "Head"
	head.position.y = 1.28
	root.add_child(head)

	_box(Vector3(0.82, 0.40, 0.88), Vector3.ZERO, steel, Vector3.ZERO, head)
	_box(Vector3(0.62, 0.16, 0.70), Vector3(0, 0.26, -0.04), plate, Vector3.ZERO, head)
	var dome := SphereMesh.new()
	dome.radius = 0.20
	dome.height = 0.26
	var dm_mat := _mat(color, 0.22, 0.2, 1.15)
	_mesh(dome, Vector3(0, 0.24, -0.10), dm_mat, Vector3.ZERO, head)

	for sx in [-0.14, 0.14]:
		_cyl(0.042, 0.055, 1.12, Vector3(sx, 0.02, 0.72), dark, Vector3(PI / 2.0, 0, 0), head)
		_cyl(0.055, 0.055, 0.10, Vector3(sx, 0.02, 1.28), dm_mat, Vector3(PI / 2.0, 0, 0), head)

	_box(Vector3(0.16, 0.10, 0.18), Vector3(0.32, 0.16, 0.08), dm_mat, Vector3.ZERO, head)
	_box(Vector3(0.28, 0.18, 0.22), Vector3(-0.34, -0.02, -0.28), dark, Vector3.ZERO, head)
	return root


func _physics_process(delta: float) -> void:
	if not alive:
		return
	if _core:
		_core.rotation.y += delta * 0.55
	if _ring:
		_ring.rotation.y -= delta * 0.8
	if _ring2:
		_ring2.rotation.y += delta * 0.45
	if _radar:
		_radar.rotation.y += delta * 0.9
	for i in range(_turrets.size()):
		_fire_timer[i] -= delta
		var turret: Node3D = _turrets[i]
		var target := _find_target(turret.global_position)
		if target == null:
			continue
		var head := turret.get_node("Head") as Node3D
		if head:
			var d := target.global_position - turret.global_position
			head.rotation.y = atan2(d.x, d.z)
		if _fire_timer[i] <= 0.0:
			_fire_timer[i] = 0.75
			var start := turret.global_position + Vector3(0, 1.28, 0)
			var aim := target.global_position + Vector3(0, 0.6, 0)
			var dir := (aim - start).normalized()
			var b := Bullet.new()
			Global.bullet_root.add_child(b)
			b.setup(start, dir, team, 14.0, 20.0, 0, false, null)


func _find_target(pos: Vector3) -> Node3D:
	var best: Node3D = null
	var best_dist := 9.0
	for tank in Global.game.tank_list:
		if not is_instance_valid(tank) or not tank.alive or tank.team == team:
			continue
		var d := pos.distance_to(tank.global_position)
		if d < best_dist:
			best_dist = d
			best = tank
	return best


func take_damage(amount: float, from_team: int) -> void:
	if not alive or from_team == team:
		return
	hp -= maxf(1.0, amount)
	if Global.game:
		Global.game.spawn_damage_text(global_position + Vector3(0, 3.4, 0), int(amount), from_team)
	if hp <= 0.0:
		destroy()


func destroy() -> void:
	if not alive:
		return
	alive = false
	if Global.game:
		Global.game.spawn_explosion(global_position + Vector3(0, 1.6, 0), 3.0)
	Global.base_destroyed.emit(team)
	queue_free()
