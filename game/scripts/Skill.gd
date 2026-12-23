class_name Skill
extends RefCounted
## 技能效果执行器。消耗与冷却由施法者负责，本类只产生效果。

static func cast(caster: Tank, skill: Dictionary, point: Vector3, target: Node) -> void:
	var type: int = skill.get("type", TankConfig.SkillType.PROJECTILE)
	var value: float = skill.get("value", 0.0)
	var duration: float = skill.get("duration", 0.0)
	var range: float = skill.get("range", 0.0)

	if Global.game:
		var sfx := "skill"
		match type:
			TankConfig.SkillType.SHIELD:
				sfx = "shield"
			TankConfig.SkillType.HEAL:
				sfx = "heal"
			TankConfig.SkillType.DASH:
				sfx = "dash"
			TankConfig.SkillType.AOE, TankConfig.SkillType.ULTIMATE:
				sfx = "skill"
		var col: Color = caster.config.get("color", Color(0.8, 0.85, 1.0))
		Global.game.spawn_skill_fx(sfx, caster.global_position, col)

	match type:
		TankConfig.SkillType.PROJECTILE:
			_cast_projectile(caster, skill, point, target)
		TankConfig.SkillType.AOE:
			_cast_aoe(caster, skill, point)
		TankConfig.SkillType.SHIELD:
			caster.shield += value
			caster.apply_buff("shield", duration)
			_spawn_ring(caster.global_position, caster.team, 2.0, Color(0.4, 0.8, 1.0))
		TankConfig.SkillType.HEAL:
			_cast_heal(caster, skill)
		TankConfig.SkillType.DASH:
			_cast_dash(caster, skill, point)
		TankConfig.SkillType.BUFF:
			_cast_buff(caster, skill)
		TankConfig.SkillType.CHANNEL:
			_cast_channel(caster, skill)
		TankConfig.SkillType.ULTIMATE:
			_cast_ultimate(caster, skill, point)


static func _cast_projectile(caster: Tank, skill: Dictionary, point: Vector3, target: Node) -> void:
	var value: float = skill.get("value", 0.0)
	var speed: float = 26.0
	var dir: Vector3
	if target != null and is_instance_valid(target) and target is Node3D:
		dir = (target.global_position - caster.global_position).normalized()
	else:
		var flat := point - caster.global_position
		flat.y = 0.0
		dir = flat.normalized() if flat.length() > 0.01 else Vector3.FORWARD
	caster.fire_direction(dir, value * caster.damage_mult, speed, skill.get("pierce", 0), skill.get("freeze", false))
	if skill.has("energy_return"):
		caster.add_energy(skill.energy_return)


static func _cast_aoe(caster: Tank, skill: Dictionary, point: Vector3) -> void:
	var value: float = skill.get("value", 0.0)
	var radius: float = skill.get("radius", 3.0)
	var count: int = skill.get("count", 1)
	if count <= 1:
		_explode(caster, point, radius, value)
	else:
		for i in range(count):
			var offset := Vector3(randf_range(-radius, radius), 0, randf_range(-radius, radius))
			var t := point + offset
			var delay := i * 0.09
			_call_later(delay, func(): _explode(caster, t, radius * 0.55, value))


static func _explode(caster: Tank, point: Vector3, radius: float, value: float) -> void:
	if Global.game:
		Global.game.spawn_explosion(point + Vector3(0, 0.3, 0), radius)
	for tank in Global.game.tank_list:
		if not is_instance_valid(tank) or not tank.alive or tank.team == caster.team:
			continue
		if tank.global_position.distance_to(point) <= radius:
			if Global.game:
				Global.game.spawn_hit(tank.global_position + Vector3(0, 0.6, 0), value >= 80.0)
			_hit_tank(caster, tank, value * caster.damage_mult)
	var base: Base = Global.game.get_base(Global.enemy_team(caster.team))
	if base != null and is_instance_valid(base) and base.alive:
		if base.global_position.distance_to(point) <= radius + 1.0:
			_hit_base(caster, base, value)


static func _cast_heal(caster: Tank, skill: Dictionary) -> void:
	var value: float = skill.get("value", 0.0)
	var duration: float = skill.get("duration", 0.0)
	var radius: float = skill.get("range", 6.0)
	caster.apply_buff("heal_aura", duration)
	# 立即回复一次，随后由持续节点每帧回复
	for tank in Global.game.tank_list:
		if not is_instance_valid(tank) or not tank.alive or tank.team != caster.team:
			continue
		if tank.global_position.distance_to(caster.global_position) <= radius:
			tank.heal(value * 2.0)
	_spawn_ring(caster.global_position, caster.team, radius, Color(0.4, 1.0, 0.5))
	_start_aura(caster, value, radius, duration)


static func _start_aura(caster: Tank, value: float, radius: float, duration: float) -> void:
	var node := ProcessNode.new()
	Global.fx_root.add_child(node)
	var elapsed := 0.0
	node.setup(func(delta: float) -> void:
		elapsed += delta
		if elapsed >= duration or not is_instance_valid(caster):
			node.queue_free()
			return
		for tank in Global.game.tank_list:
			if not is_instance_valid(tank) or not tank.alive or tank.team != caster.team:
				continue
			if tank.global_position.distance_to(caster.global_position) <= radius:
				tank.heal(value * delta)
	)


static func _cast_dash(caster: Tank, skill: Dictionary, point: Vector3) -> void:
	var max_dist: float = skill.get("range", 9.0)
	var flat := point - caster.global_position
	flat.y = 0.0
	var dist: float = minf(flat.length(), max_dist)
	if flat.length() > 0.01:
		flat = flat.normalized() * dist
	var dest := caster.global_position + flat
	# 沿路径检查，遇到障碍则停在障碍前
	var steps := int(dist / 0.4)
	for i in range(steps):
		var probe := caster.global_position + flat * (float(i) / float(maxi(steps, 1)))
		var t := Global.world_to_tile(probe)
		if Global.blocks_tank(t.x, t.y):
			break
		caster.global_position = probe
	caster.stop_moving()
	_spawn_ring(caster.global_position, caster.team, 1.6, Color(0.5, 1.0, 0.6))


static func _cast_buff(caster: Tank, skill: Dictionary) -> void:
	var duration: float = skill.get("duration", 0.0)
	if skill.get("taunt", false):
		caster.apply_buff("taunt_aura", duration)
		var radius: float = skill.get("range", 6.0)
		for tank in Global.game.tank_list:
			if not is_instance_valid(tank) or not tank.alive or tank.team == caster.team:
				continue
			if tank.global_position.distance_to(caster.global_position) <= radius:
				tank.apply_buff("taunted", duration)
				tank.set_attack_target(caster)
		_spawn_ring(caster.global_position, caster.team, radius, Color(1.0, 0.6, 0.2))
	elif skill.get("attack_speed", false):
		caster.apply_buff("rapid_fire", duration)
		_spawn_ring(caster.global_position, caster.team, 1.6, Color(1.0, 0.8, 0.3))
	elif skill.get("evade", false):
		caster.apply_buff("evade", duration)
		_spawn_ring(caster.global_position, caster.team, 1.6, Color(0.6, 0.9, 1.0))
	else:
		caster.apply_buff("bulwark", duration)


static func _cast_channel(caster: Tank, skill: Dictionary) -> void:
	var duration: float = skill.get("duration", 0.0)
	var radius: float = skill.get("range", 3.5)
	var value: float = skill.get("value", 0.0)
	var node := ProcessNode.new()
	Global.fx_root.add_child(node)
	var elapsed := 0.0
	var tick := 0.0
	node.setup(func(delta: float) -> void:
		elapsed += delta
		tick += delta
		if elapsed >= duration or not is_instance_valid(caster):
			node.queue_free()
			return
		node.global_position = caster.global_position
		if tick >= 0.4:
			tick = 0.0
			_spawn_ring(caster.global_position, caster.team, radius, Color(0.4, 1.0, 0.5))
			for tank in Global.game.tank_list:
				if not is_instance_valid(tank) or not tank.alive or tank.team == caster.team:
					continue
				if tank.global_position.distance_to(caster.global_position) <= radius:
					if Global.game:
						Global.game.spawn_hit(tank.global_position + Vector3(0, 0.6, 0))
					_hit_tank(caster, tank, value)
	)


static func _cast_ultimate(caster: Tank, skill: Dictionary, point: Vector3) -> void:
	match caster.role:
		TankConfig.Role.GUARDIAN:
			caster.apply_buff("bulwark", skill.get("duration", 8.0))
			caster.heal(caster.max_hp * 0.35)
			_spawn_ring(caster.global_position, caster.team, 3.0, Color(0.5, 0.8, 1.0))
		TankConfig.Role.RANGER:
			_cast_channel(caster, {
				"duration": skill.get("duration", 4.0),
				"range": 3.5,
				"value": 30.0,
			})
		TankConfig.Role.CANNON:
			_explode(caster, point, skill.get("radius", 6.0), skill.get("value", 320.0))
		TankConfig.Role.SUPPORT:
			caster.apply_buff("overload", skill.get("duration", 8.0))
			caster.energy = caster.max_energy
			_spawn_ring(caster.global_position, caster.team, 2.5, Color(0.8, 0.5, 1.0))


static func _hit_tank(caster: Tank, tank: Tank, damage: float) -> void:
	if caster != null and caster.is_player and Global.game:
		tank.last_hit_by_player = true
		Global.game.reward_player_hit(tank, damage)
	if tank.puppet and Global.game and Global.game.online_mode:
		Net.send_event({"kind": "hit", "target": tank.net_id, "damage": damage, "from_team": caster.team})
	else:
		tank.take_damage(damage, caster.team)


static func _hit_base(caster: Tank, base: Base, damage: float) -> void:
	base.take_damage(damage, caster.team)
	if caster != null and caster.is_player and Global.game:
		Global.game.reward_player_base_hit(damage)
		Global.game.notify_base_hp(base.team, base.hp)


static func _spawn_ring(pos: Vector3, team: int, radius: float, color: Color) -> void:
	if Global.game:
		Global.game.spawn_ring(pos, radius, color)


static func _call_later(delay: float, callback: Callable) -> void:
	if Global.game:
		Global.game.delay_call(delay, callback)
