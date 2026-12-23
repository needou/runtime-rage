class_name Bullet
extends Node3D
## 子弹：任意方向飞行，命中敌方坦克/基地造成伤害，命中地形破坏砖块。

var dir: Vector3 = Vector3.FORWARD
var team: int = Global.Team.BLUE
var damage: float = 10.0
var speed: float = 18.0
var pierce: int = 0
var freeze: bool = false
var owner_tank: Node = null
var alive: bool = true
var life: float = 3.0
var hit_ids: Dictionary = {}
var deals_damage: bool = true


func setup(pos: Vector3, direction: Vector3, p_team: int, dmg: float, spd: float, prc: int, frz: bool, owner: Node) -> void:
	global_position = pos
	dir = direction.normalized()
	team = p_team
	damage = dmg
	speed = spd
	pierce = prc
	freeze = frz
	owner_tank = owner
	_build_visual()


func _build_visual() -> void:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.18
	mesh.height = 0.36
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	var c := Color(1.0, 0.9, 0.4) if team == Global.Team.BLUE else Color(1.0, 0.4, 0.3)
	mat.albedo_color = c
	mat.emission = c
	mat.emission_energy = 2.6
	mi.material_override = mat
	add_child(mi)


func _physics_process(delta: float) -> void:
	if not alive:
		return
	global_position += dir * speed * delta
	life -= delta
	if life <= 0.0:
		_destroy()
		return

	var t := Global.world_to_tile(global_position)
	if not Global.in_bounds(t.x, t.y):
		_destroy()
		return

	var tile := Global.get_tile(t.x, t.y)
	if tile == Global.Tile.BRICK and Global.brick_mask[t.x][t.y] != 0:
		if deals_damage:
			_damage_brick(t.x, t.y)
		elif Global.game:
			Global.game.spawn_brick_hit(global_position)
		_destroy()
		return
	if tile == Global.Tile.STEEL:
		if Global.game:
			Global.game.spawn_spark(global_position)
		_destroy()
		return

	if Global.game:
		for tank in Global.game.tank_list:
			if not is_instance_valid(tank) or not tank.alive:
				continue
			if tank.team == team:
				continue
			if hit_ids.has(tank.get_instance_id()):
				continue
			if (tank.global_position - global_position).length() < 0.95:
				Global.game.spawn_hit(global_position, damage >= 36.0, freeze)
				if not deals_damage:
					_destroy()
					return
				if owner_tank != null and owner_tank.is_player:
					tank.last_hit_by_player = true
					Global.game.reward_player_hit(tank, damage)
				if tank.puppet and Global.game.online_mode:
					Net.send_event({"kind": "hit", "target": tank.net_id, "damage": damage, "from_team": team})
				else:
					tank.take_damage(damage, team)
					if freeze:
						tank.apply_buff("frozen", 3.0)
				if pierce > 0:
					pierce -= 1
					hit_ids[tank.get_instance_id()] = true
				else:
					_destroy()
					return

		var base: Base = Global.game.get_base(Global.enemy_team(team))
		if base != null and is_instance_valid(base) and base.alive:
			if (base.global_position - global_position).length() < 1.9:
				Global.game.spawn_hit(global_position, true)
				if deals_damage:
					base.take_damage(damage, team)
					if owner_tank != null and owner_tank.is_player:
						Global.game.reward_player_base_hit(damage)
					Global.game.notify_base_hp(base.team, base.hp)
				_destroy()
				return


func _damage_brick(c: int, r: int) -> void:
	var center := Global.tile_to_world(c, r)
	var dx := global_position.x - center.x
	var dz := global_position.z - center.z
	var q := 0
	if dx > 0.0:
		q |= 1
	if dz > 0.0:
		q |= 2
	Global.brick_mask[c][r] &= ~(1 << q)
	Pathfinder.refresh_cell(c, r)
	if Global.game:
		Global.game.update_brick_visual(c, r)
		Global.game.notify_brick(c, r)
		Global.game.spawn_brick_hit(global_position)


func _destroy() -> void:
	alive = false
	queue_free()
