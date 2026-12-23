class_name Player
extends Tank
## 玩家坦克：右键选目标或移动，左键攻击，QWER 释放技能。

var cooldowns: Array = [0.0, 0.0, 0.0, 0.0]
var _halo: Node3D = null
var _halo_t: float = 0.0


func _ready() -> void:
	super._ready()
	_build_halo()


func _build_halo() -> void:
	_halo = Node3D.new()
	_halo.name = "SelfHalo"
	add_child(_halo)
	var outer := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.28
	torus.outer_radius = 1.58
	outer.mesh = torus
	# Godot 4 的 TorusMesh 本来就躺在 XZ 平面上，保持坦克自身地面，不要立起来。
	outer.position.y = 0.08
	var om := StandardMaterial3D.new()
	om.albedo_color = Color(0.35, 0.95, 1.0)
	om.emission = Color(0.2, 0.9, 1.0)
	om.emission_energy = 4.6
	om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outer.material_override = om
	_halo.add_child(outer)
	var inner := MeshInstance3D.new()
	var torus2 := TorusMesh.new()
	torus2.inner_radius = 0.92
	torus2.outer_radius = 1.10
	inner.mesh = torus2
	inner.position.y = 0.05
	var im := StandardMaterial3D.new()
	im.albedo_color = Color(0.95, 0.9, 0.35)
	im.emission = Color(0.95, 0.82, 0.25)
	im.emission_energy = 2.4
	im.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	inner.material_override = im
	_halo.add_child(inner)
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.52
	cyl.bottom_radius = 1.52
	cyl.height = 0.03
	disc.mesh = cyl
	disc.position.y = 0.03
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.25, 0.85, 1.0, 0.28)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.emission = Color(0.2, 0.75, 1.0)
	dm.emission_energy = 1.1
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material_override = dm
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo.add_child(disc)
	# 圆环本身对称，贴地旋转看不出动静，加三个贴地标记跟着转。
	for i in range(3):
		var tick := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.18, 0.05, 0.34)
		tick.mesh = box
		var ang := float(i) * TAU / 3.0
		tick.position = Vector3(cos(ang) * 1.46, 0.07, sin(ang) * 1.46)
		tick.rotation.y = -ang
		var tm := StandardMaterial3D.new()
		tm.albedo_color = Color(0.55, 1.0, 1.0)
		tm.emission = Color(0.35, 0.95, 1.0)
		tm.emission_energy = 3.8
		tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tick.material_override = tm
		tick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_halo.add_child(tick)


func _process(delta: float) -> void:
	for i in range(4):
		if cooldowns[i] > 0.0:
			cooldowns[i] = maxf(0.0, cooldowns[i] - delta)
	if _halo:
		_halo_t += delta
		_halo.rotate_y(delta * 1.4)
		var pulse := 1.0 + sin(_halo_t * 3.2) * 0.06
		_halo.scale = Vector3(pulse, 1.0, pulse)
		_halo.visible = alive


func _unhandled_input(event: InputEvent) -> void:
	if not alive or Global.game == null or Global.game.state != 1:
		return
	if event is InputEventMouseButton and event.pressed:
		var point := _screen_to_ground(event.position)
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_handle_right_click(event.position, point)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_handle_left_click(event.position, point)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_Q: try_cast_skill(0)
			KEY_W: try_cast_skill(1)
			KEY_E: try_cast_skill(2)
			KEY_R: try_cast_skill(3)


func _screen_to_ground(screen_pos: Vector2) -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return global_position
	var origin := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.0001:
		return global_position
	var t := -origin.y / dir.y
	if t < 0.0:
		return global_position
	var hit := origin + dir * t
	var h := Global.terrain_height(hit)
	if h > 0.02:
		t = (h - origin.y) / dir.y
		if t > 0.0:
			hit = origin + dir * t
	hit.y = Global.terrain_height(hit)
	return hit


func _pick_target(screen_pos: Vector2, enemies_only: bool) -> Node:
	var best: Node = null
	var best_dist := 36.0
	var cam := get_viewport().get_camera_3d()
	if cam == null or Global.game == null:
		return null
	for t in Global.game.tank_list:
		if not is_instance_valid(t) or not t.alive:
			continue
		if enemies_only and t.team == team:
			continue
		if Global.game and not Global.game.is_world_visible(t.global_position):
			continue
		var sp := cam.unproject_position(t.global_position + Vector3(0, 0.8, 0))
		var d := sp.distance_to(screen_pos)
		if d < best_dist:
			best_dist = d
			best = t
	for base_team in [Global.Team.BLUE, Global.Team.RED]:
		if enemies_only and base_team == team:
			continue
		var base: Base = Global.game.get_base(base_team)
		if base == null or not is_instance_valid(base) or not base.alive:
			continue
		if not Global.game.is_world_visible(base.global_position):
			continue
		var spb := cam.unproject_position(base.global_position + Vector3(0, 1.6, 0))
		var bd := spb.distance_to(screen_pos)
		if bd < 96.0 and (best == null or bd < best_dist):
			best = base
			best_dist = bd
	return best


func _handle_right_click(screen_pos: Vector2, ground_point: Vector3) -> void:
	var picked := _pick_target(screen_pos, false)
	if picked != null:
		var hostile := false
		if picked is Base:
			hostile = (picked as Base).team != team
		elif picked.get("team") != null:
			hostile = int(picked.get("team")) != team
		if Global.game:
			Global.game.show_select_marker(picked, hostile)
		if hostile:
			set_attack_target(picked)
		return
	attack_target = null
	if Global.game:
		Global.game.show_select_marker(null)
	set_move_target(ground_point)
	if Global.game:
		Global.game.show_move_marker(ground_point)


func _handle_left_click(screen_pos: Vector2, ground_point: Vector3) -> void:
	var best := _pick_target(screen_pos, true)
	if best != null:
		set_attack_target(best)
		if Global.game:
			Global.game.show_select_marker(best, true)
	else:
		var flat := ground_point - global_position
		flat.y = 0.0
		if flat.length() > 0.1:
			attack_target = null
			if Global.game:
				Global.game.show_select_marker(null)
			fire_direction(flat.normalized(), base_damage * damage_mult, projectile_speed, 0, false)
			attack_cooldown = base_attack_interval / attack_speed_mult


func try_cast_skill(index: int) -> void:
	if not alive or index < 0 or index >= 4:
		return
	if cooldowns[index] > 0.0:
		if Global.game:
			Global.game.hud.show_message("技能冷却中", 0.8)
		return
	var skills: Array = config.get("skills", [])
	if index >= skills.size():
		return
	var skill: Dictionary = skills[index]
	var cost: float = skill.get("cost", 0.0)
	if energy < cost:
		if Global.game:
			Global.game.hud.show_message("能量不足", 0.8)
		return

	energy -= cost
	var cd: float = skill.get("cooldown", 1.0)
	if overload:
		cd *= 0.5
	cooldowns[index] = cd

	var point := _screen_to_ground(get_viewport().get_mouse_position())
	var target: Node = attack_target
	var type: int = skill.get("type", TankConfig.SkillType.PROJECTILE)
	if type in [TankConfig.SkillType.SHIELD, TankConfig.SkillType.HEAL,
		TankConfig.SkillType.BUFF, TankConfig.SkillType.CHANNEL]:
		point = global_position
	Skill.cast(self, skill, point, target)
	if Global.game:
		Global.game.hud.show_message("释放 " + skill.get("name", "技能"), 0.9)
