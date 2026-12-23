class_name Base
extends Node3D
## 队伍基地：有血量，周围布置自动防御炮塔，被摧毁后从场景中消失。

var team: int = Global.Team.BLUE
var max_hp: float = 1200.0
var hp: float = 1200.0
var alive: bool = true
var radius: float = 1.7

var _turrets: Array = []
var _fire_timer: Array = []
var _core_mat: StandardMaterial3D = null
var _core: MeshInstance3D = null


func setup(p_team: int) -> void:
	team = p_team
	_build_visual()


func _build_visual() -> void:
	var team_color: Color = Global.TEAM_COLORS[team]
	# 基座
	var pedestal := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.15
	cm.bottom_radius = 1.45
	cm.height = 0.5
	pedestal.mesh = cm
	pedestal.position.y = 0.25
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.28, 0.3, 0.34)
	pm.metallic = 0.5
	pedestal.material_override = pm
	add_child(pedestal)

	# 核心水晶
	_core_mat = StandardMaterial3D.new()
	_core_mat.albedo_color = team_color
	_core_mat.emission = team_color
	_core_mat.emission_energy = 1.2
	_core_mat.metallic = 0.3
	_core = MeshInstance3D.new()
	var crystal := CylinderMesh.new()
	crystal.top_radius = 0.0
	crystal.bottom_radius = 0.72
	crystal.height = 2.2
	_core.mesh = crystal
	_core.position.y = 1.6
	_core.material_override = _core_mat
	add_child(_core)

	# 核心顶盖
	var cap := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.3
	cap.mesh = sph
	cap.position.y = 2.75
	cap.material_override = _core_mat
	add_child(cap)

	# 环绕护环
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.95
	torus.outer_radius = 1.05
	ring.mesh = torus
	ring.rotation.x = PI / 2.0
	ring.position.y = 1.1
	var rm := StandardMaterial3D.new()
	rm.albedo_color = team_color * 0.7
	rm.emission = team_color
	rm.emission_energy = 0.6
	ring.material_override = rm
	add_child(ring)

	# 防御炮塔（4 座）
	var offsets := [Vector3(-2.6, 0, -2.6), Vector3(2.6, 0, -2.6), Vector3(-2.6, 0, 2.6), Vector3(2.6, 0, 2.6)]
	for off in offsets:
		_turrets.append(_make_turret(off, team_color))
		_fire_timer.append(randf_range(0.0, 1.0))


func _make_turret(pos: Vector3, color: Color) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	var base_mesh := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.42
	bm.bottom_radius = 0.55
	bm.height = 0.7
	base_mesh.mesh = bm
	base_mesh.position.y = 0.35
	var bm_mat := StandardMaterial3D.new()
	bm_mat.albedo_color = Color(0.3, 0.32, 0.36)
	bm_mat.metallic = 0.5
	base_mesh.material_override = bm_mat
	root.add_child(base_mesh)

	var head := Node3D.new()
	head.name = "Head"
	head.position.y = 0.78
	root.add_child(head)
	var dome := MeshInstance3D.new()
	var dm := SphereMesh.new()
	dm.radius = 0.38
	dome.mesh = dm
	var dm_mat := StandardMaterial3D.new()
	dm_mat.albedo_color = color
	dm_mat.emission = color
	dm_mat.emission_energy = 0.5
	dome.material_override = dm_mat
	head.add_child(dome)
	var gun := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.14, 0.14, 0.8)
	gun.mesh = gm
	gun.position.z = 0.45
	gun.material_override = bm_mat
	head.add_child(gun)
	add_child(root)
	return root


func _physics_process(delta: float) -> void:
	if not alive:
		return
	if _core:
		_core.rotation.y += delta * 0.5
	# 炮塔自动攻击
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
			var start := turret.global_position + Vector3(0, 0.85, 0)
			var dir := (target.global_position - start).normalized()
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
		Global.game.spawn_damage_text(global_position + Vector3(0, 2.6, 0), int(amount), from_team)
	if hp <= 0.0:
		destroy()


func destroy() -> void:
	if not alive:
		return
	alive = false
	if Global.game:
		Global.game.spawn_explosion(global_position + Vector3(0, 1.2, 0), 3.0)
	Global.base_destroyed.emit(team)
	queue_free()
