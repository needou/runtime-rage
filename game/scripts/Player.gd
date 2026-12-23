class_name Player
extends Tank
## 玩家坦克：鼠标右键移动、左键攻击、QWER 释放技能。

var cooldowns: Array = [0.0, 0.0, 0.0, 0.0]
var _respawn_timer: float = -1.0
var _respawn_point: Vector3 = Vector3.ZERO


func _ready() -> void:
	super._ready()
	# 玩家标记环
	var marker := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.78
	torus.outer_radius = 0.88
	marker.mesh = torus
	marker.rotation.x = PI / 2.0
	marker.position.y = 0.06
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.4, 1.0, 0.5)
	m.emission = Color(0.2, 0.8, 0.3)
	m.emission_energy = 1.0
	marker.material_override = m
	add_child(marker)


func _process(delta: float) -> void:
	for i in range(4):
		if cooldowns[i] > 0.0:
			cooldowns[i] = maxf(0.0, cooldowns[i] - delta)
	if _respawn_timer > 0.0:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_respawn()


func _unhandled_input(event: InputEvent) -> void:
	if not alive or Global.game == null or Global.game.state != 1:
		return
	if event is InputEventMouseButton and event.pressed:
		var point := _screen_to_ground(event.position)
		if event.button_index == MOUSE_BUTTON_RIGHT:
			set_move_target(point)
			if Global.game:
				Global.game.show_move_marker(point)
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
	return origin + dir * t


func _handle_left_click(screen_pos: Vector2, ground_point: Vector3) -> void:
	var best: Node = null
	var best_dist := 2.4
	var cam := get_viewport().get_camera_3d()
	for t in Global.game.tank_list:
		if not is_instance_valid(t) or not t.alive or t.team == team:
			continue
		if Global.game and not Global.game.is_world_visible(t.global_position):
			continue
		if cam:
			var sp := cam.unproject_position(t.global_position + Vector3(0, 0.8, 0))
			var d := sp.distance_to(screen_pos)
			if d < best_dist:
				best_dist = d
				best = t
	if best == null:
		var base: Base = Global.game.get_base(Global.enemy_team(team))
		if base != null and is_instance_valid(base) and base.alive and cam and Global.game.is_world_visible(base.global_position):
			var sp := cam.unproject_position(base.global_position + Vector3(0, 1.0, 0))
			if sp.distance_to(screen_pos) < 80.0:
				best = base
	if best != null:
		set_attack_target(best)
		if Global.game:
			Global.game.show_attack_marker(best)
	else:
		var flat := ground_point - global_position
		flat.y = 0.0
		if flat.length() > 0.1:
			attack_target = null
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


func schedule_respawn(point: Vector3) -> void:
	_respawn_point = point
	_respawn_timer = 5.0


func _respawn() -> void:
	if Global.game:
		Global.game.respawn_player(_respawn_point)
