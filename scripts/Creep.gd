class_name Creep
extends Tank
## 双方定时派出的小型兵线坦克，沿主路推进并攻击沿途敌人和对方堡垒。

var _retarget_timer: float = 0.0


func setup_creep(p_team: int) -> void:
	setup(p_team, TankConfig.Role.RANGER, false)
	is_creep = true
	max_hp = 90.0
	hp = max_hp
	armor = 1.0
	base_speed = 3.4
	base_damage = 8.0
	base_range = 5.2
	base_attack_interval = 0.9
	projectile_speed = 16.0
	_retarget_timer = 0.0
	scale = Vector3(0.78, 0.78, 0.78)


func _physics_process(delta: float) -> void:
	if not alive or puppet:
		super._physics_process(delta)
		return
	_retarget_timer -= delta
	if _retarget_timer <= 0.0:
		_retarget_timer = 0.7
		_pick_target()
	super._physics_process(delta)


func _pick_target() -> void:
	if Global.game == null:
		return
	var best: Node = null
	var best_dist := 8.5
	for t in Global.game.tank_list:
		if not is_instance_valid(t) or not t.alive or t.team == team:
			continue
		var d := global_position.distance_to(t.global_position)
		if d < best_dist:
			best_dist = d
			best = t
	if best != null:
		set_attack_target(best)
		return
	var base: Base = Global.game.get_base(Global.enemy_team(team))
	if base != null and is_instance_valid(base) and base.alive:
		var bd := global_position.distance_to(base.global_position)
		if bd <= base_range + 0.6:
			set_attack_target(base)
		else:
			attack_target = null
			set_move_target(base.global_position)
