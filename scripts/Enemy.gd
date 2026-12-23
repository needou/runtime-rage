class_name Enemy
extends Tank
## 敌方坦克 AI：从红方基地出发，进攻玩家或蓝方基地。

var _retarget_timer: float = 0.0


func setup_enemy(p_role: int) -> void:
	setup_ai(Global.Team.RED, p_role)


func setup_ai(p_team: int, p_role: int) -> void:
	setup(p_team, p_role, false)
	_retarget_timer = 0.0


func _physics_process(delta: float) -> void:
	if not alive:
		return
	_retarget_timer -= delta
	if _retarget_timer <= 0.0:
		_retarget_timer = randf_range(1.6, 3.0)
		_pick_target()
	super._physics_process(delta)


func _pick_target() -> void:
	if Global.game == null:
		return
	if taunted and attack_target != null and is_instance_valid(attack_target):
		return
	var best: Node = null
	var best_dist := 16.0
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
		set_attack_target(base)
