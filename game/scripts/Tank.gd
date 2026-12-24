class_name Tank
extends CharacterBody3D
## 坦克基类：属性（血/能量/护甲）、战斗、寻路移动、状态效果、受伤与死亡。

var team: int = Global.Team.BLUE
var role: int = TankConfig.Role.GUARDIAN
var config: Dictionary = {}
var is_player: bool = false
var net_id: String = ""
var puppet: bool = false
var net_target: Vector3 = Vector3.ZERO
var is_creep: bool = false
var last_hit_by_player: bool = false

var max_hp: float = 100.0
var hp: float = 100.0
var max_energy: float = 100.0
var energy: float = 100.0
var armor: float = 0.0
var base_speed: float = 5.0
var base_damage: float = 20.0
var base_range: float = 7.0
var base_attack_interval: float = 0.8
var projectile_speed: float = 18.0

var shield: float = 0.0
var alive: bool = true
var direction: int = Global.Dir.UP

# 状态效果
var attack_speed_mult: float = 1.0
var move_speed_mult: float = 1.0
var damage_reduction: float = 0.0
var damage_mult: float = 1.0
var invulnerable: bool = false
var frozen: bool = false
var taunted: bool = false
var overload: bool = false
var _timers: Dictionary = {}

# 战斗目标
var move_target: Vector3 = Vector3.ZERO
var has_move_target: bool = false
var attack_target: Node = null
var path: Array = []
var path_index: int = 0
var attack_cooldown: float = 0.0
var _chase_repath_cd: float = 0.0
var _stuck_repath_cd: float = 0.0

var body_mat: StandardMaterial3D = null
var turret: Node3D = null
var barrel: Node3D = null
var anim_player: AnimationPlayer = null

# 四种职业对应的 glb 模型（按定位匹配：重型=防御、轻型=速度、双管=火力、轮式=辅助）
const ROLE_MODELS := [
	"res://models/tank_heavy.glb",
	"res://models/tank_light.glb",
	"res://models/tank_twin.glb",
	"res://models/tank_wheeled.glb",
]
static var _model_cache: Dictionary = {}


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0


func setup(p_team: int, p_role: int, p_is_player: bool) -> void:
	team = p_team
	role = p_role
	is_player = p_is_player
	config = TankConfig.get_config(role)
	max_hp = config.max_hp
	hp = max_hp
	max_energy = config.max_energy
	energy = max_energy
	armor = config.armor
	base_speed = config.speed
	base_damage = config.damage
	base_range = config.range
	base_attack_interval = config.attack_interval
	projectile_speed = config.projectile_speed
	_build_visual()


func _build_visual() -> void:
	var idx: int = clampi(role, 0, ROLE_MODELS.size() - 1)
	var path: String = ROLE_MODELS[idx]
	if not _model_cache.has(path):
		_model_cache[path] = load(path)
	var ps: PackedScene = _model_cache[path]
	if ps == null:
		return
	var inst: Node3D = ps.instantiate()
	add_child(inst)

	# 找到 Turret 节点接管瞄准旋转；Barrel 与 AnimationPlayer 用于开火后坐力
	turret = inst.find_child("Turret", true, false)
	barrel = inst.find_child("Barrel", true, false)
	anim_player = inst.find_child("AnimationPlayer", true, false)

	# 给车身漆面按队伍染色（复制材质，避免影响共享资源与其他实例）
	var paint_color: Color = config.get("color", Color(0.5, 0.6, 0.7))
	if team == Global.Team.RED:
		paint_color = Color(0.85, 0.22, 0.18)
	else:
		paint_color = paint_color.lerp(Color(1.0, 1.0, 1.0), 0.45)
	var tinted := _tint_paint(inst, paint_color)
	body_mat = tinted

	# 模型约 1.5 宽 × 1.3 高，正好适配 2.0 的格子，无需额外缩放
	inst.scale = Vector3(1.05, 1.05, 1.05)


func set_paint(tint: Color) -> void:
	for child in get_children():
		if child is Node3D and child != _halo_safe():
			body_mat = _tint_paint(child, tint)


func _halo_safe() -> Node:
	return get_node_or_null("SelfHalo")


func _tint_paint(root: Node3D, tint: Color) -> StandardMaterial3D:
	var result: StandardMaterial3D = null
	for node in _all_descendants(root):
		if not (node is MeshInstance3D):
			continue
		var mi := node as MeshInstance3D
		var mat: StandardMaterial3D = mi.get_active_material(0) as StandardMaterial3D
		if mat == null:
			continue
		# Body_Paint 材质（带贴图且 albedo 为白）为车身涂装，复制后染色
		if mat.albedo_texture != null and mat.albedo_color.r > 0.9:
			var dup := mat.duplicate() as StandardMaterial3D
			dup.albedo_color = tint
			mi.material_override = dup
			result = dup
	return result


func _all_descendants(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		out.append(c)
		out.append_array(_all_descendants(c))
	return out


func _play_fire_anim() -> void:
	if anim_player and anim_player.has_animation("Fire"):
		anim_player.stop()
		anim_player.play("Fire")


func _physics_process(delta: float) -> void:
	if not alive:
		return
	if puppet:
		if net_target != Vector3.ZERO:
			global_position = global_position.lerp(Vector3(net_target.x, global_position.y, net_target.z), 1.0 - exp(-12.0 * delta))
		_snap_to_terrain()
		return
	_update_timers(delta)
	_regen(delta)

	if attack_target != null and not is_instance_valid(attack_target):
		attack_target = null

	_chase_repath_cd = maxf(0.0, _chase_repath_cd - delta)
	_stuck_repath_cd = maxf(0.0, _stuck_repath_cd - delta)

	# 追击：攻击目标超出射程则朝其移动。目标在动，但不能每物理帧全图重算路径。
	if attack_target != null and _target_distance(attack_target) > base_range:
		var tp := _target_position(attack_target)
		var drifted := tp.distance_to(move_target) > 2.5
		if not has_move_target or drifted or _chase_repath_cd <= 0.0:
			set_move_target(tp)
			_chase_repath_cd = 0.4

	_follow_path(delta)
	_snap_to_terrain()

	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	if attack_target != null and _target_distance(attack_target) <= base_range:
		_aim_barrel_at(_target_position(attack_target))
		if attack_cooldown <= 0.0:
			_fire_at(attack_target, base_damage * damage_mult, projectile_speed, 0, false)
			attack_cooldown = base_attack_interval / attack_speed_mult


# ---------------------------------------------------------------- 移动
func set_move_target(point: Vector3) -> void:
	point.y = 0.0
	var here := Vector2(global_position.x, global_position.z)
	var dest := Vector2(point.x, point.z)
	# 已经站在目标点附近时，重复点击不应再起步，否则会原地蹭动。
	if dest.distance_to(here) <= 0.25:
		stop_moving()
		move_target = point
		return
	var from := Global.world_to_tile(global_position)
	var to := Global.world_to_tile(point)
	if from == to:
		path = [to]
		path_index = 0
		move_target = point
		has_move_target = true
		return
	path = Pathfinder.find_path(from, to)
	path_index = 0
	# A* 路径包含当前格。人已经在这格上时，先走回格子中心会起步回拉；连点同一位置就会来回抖。
	if path.size() > 1 and path[0] == from:
		path_index = 1
	if path.size() > 0:
		path[path.size() - 1] = to
	move_target = point
	has_move_target = path.size() > 0 and path_index < path.size()


func stop_moving() -> void:
	has_move_target = false
	path.clear()
	path_index = 0


func _follow_path(delta: float) -> void:
	if frozen or not has_move_target or path_index >= path.size():
		has_move_target = false
		return
	var tile: Vector2i = path[path_index]
	var target := Global.tile_to_world(tile.x, tile.y)
	if path_index == path.size() - 1:
		target = move_target
	var flat := target - global_position
	flat.y = 0.0
	var dist := flat.length()
	if dist < 0.25:
		path_index += 1
		return
	var step := base_speed * move_speed_mult * delta
	# 用 move_toward 保证每帧必定推进，避免归一化乘子过小导致原地不动
	var flat_target := global_position + flat
	flat_target.y = global_position.y
	var next := global_position.move_toward(flat_target, minf(step, dist))
	if _can_occupy(next):
		global_position = next
		_face_towards(next + flat)
		direction = _dir_from_delta(flat)
	else:
		# 被挡时尝试只沿 X 或只沿 Z 滑动，避免卡死在格子角
		var slide_x := global_position.move_toward(Vector3(flat_target.x, global_position.y, global_position.z), minf(step, dist))
		var slide_z := global_position.move_toward(Vector3(global_position.x, global_position.y, flat_target.z), minf(step, dist))
		if _can_occupy(slide_x):
			global_position = slide_x
			direction = _dir_from_delta(Vector3(flat.x, 0, 0))
		elif _can_occupy(slide_z):
			global_position = slide_z
			direction = _dir_from_delta(Vector3(0, 0, flat.z))
		elif _stuck_repath_cd <= 0.0:
			set_move_target(move_target)
			_stuck_repath_cd = 0.45


func _snap_to_terrain() -> void:
	global_position.y = Global.terrain_height(global_position)


func _dir_from_delta(d: Vector3) -> int:
	if absf(d.x) > absf(d.z):
		return Global.Dir.RIGHT if d.x > 0 else Global.Dir.LEFT
	return Global.Dir.DOWN if d.z > 0 else Global.Dir.UP


func _can_occupy(pos: Vector3) -> bool:
	var half := 0.72
	for dx in [-half, half]:
		for dz in [-half, half]:
			var t := Global.world_to_tile(pos + Vector3(dx, 0, dz))
			if Global.blocks_tank(t.x, t.y):
				return false
	return true


func _face_towards(point: Vector3) -> void:
	_aim_turret(point, global_position)


func _aim_turret(point: Vector3, origin: Vector3) -> void:
	var d := point - origin
	d.y = 0.0
	if d.length() < 0.01:
		return
	if turret:
		turret.rotation.y = atan2(d.x, d.z)


func _muzzle_position() -> Vector3:
	if barrel is MeshInstance3D and is_instance_valid(barrel):
		var mi := barrel as MeshInstance3D
		var aabb := mi.get_aabb()
		var local := Vector3(
			aabb.position.x + aabb.size.x * 0.5,
			aabb.position.y + aabb.size.y * 0.5,
			aabb.position.z + aabb.size.z
		)
		return mi.to_global(local)
	if barrel != null and is_instance_valid(barrel):
		return barrel.global_position
	return global_position + Vector3(0.0, 0.62, 0.0)


func _aim_barrel_at(point: Vector3) -> void:
	_aim_turret(point, global_position)
	_aim_turret(point, _muzzle_position())


func _barrel_forward() -> Vector3:
	if barrel != null and is_instance_valid(barrel):
		var forward := barrel.global_transform.basis.z
		forward.y = 0.0
		if forward.length() > 0.01:
			return forward.normalized()
	return Vector3(0.0, 0.0, 1.0)


# ---------------------------------------------------------------- 战斗
func _target_position(t: Node) -> Vector3:
	if t is Node3D:
		return t.global_position
	return global_position


func _target_distance(t: Node) -> float:
	return global_position.distance_to(_target_position(t))


func set_attack_target(t: Node) -> void:
	attack_target = t
	if t == null:
		return
	stop_moving()


func _fire_at(target: Node, damage: float, p_speed: float, pierce: int, freeze: bool) -> void:
	if target == null or not is_instance_valid(target):
		return
	var tp := _target_position(target)
	_aim_barrel_at(tp)
	var start := _muzzle_position()
	var aim := tp + Vector3(0.0, 0.45, 0.0)
	var dir := aim - start
	if dir.length() < 0.01:
		dir = _barrel_forward()
	else:
		dir = dir.normalized()
	_spawn_shot(start, dir, damage, p_speed, pierce, freeze)


func fire_direction(dir: Vector3, damage: float, p_speed: float, pierce: int, freeze: bool) -> void:
	var flat := dir
	flat.y = 0.0
	if flat.length() < 0.01:
		flat = _barrel_forward()
	else:
		flat = flat.normalized()
	_aim_barrel_at(global_position + flat * 12.0)
	var start := _muzzle_position()
	_spawn_shot(start, flat, damage, p_speed, pierce, freeze)


func _spawn_shot(start: Vector3, dir: Vector3, damage: float, p_speed: float, pierce: int, freeze: bool) -> void:
	var shot_dir := dir.normalized()
	var b := Bullet.new()
	Global.bullet_root.add_child(b)
	b.setup(start, shot_dir, team, damage, p_speed, pierce, freeze, self)
	_play_fire_anim()
	if Global.game:
		Global.game.spawn_muzzle(start, shot_dir, team, damage >= 36.0 or freeze)
		Global.game.notify_local_fire(self, start, shot_dir, damage, p_speed, pierce, freeze)


func take_damage(amount: float, from_team: int) -> void:
	if not alive or invulnerable or from_team == team:
		return
	var reduced := maxf(1.0, amount - armor)
	reduced *= (1.0 - damage_reduction)
	if shield > 0.0:
		var absorbed := minf(shield, reduced)
		shield -= absorbed
		reduced -= absorbed
	hp -= reduced
	if Global.game:
		Global.game.spawn_damage_text(global_position + Vector3(0, 1.6, 0), int(reduced), from_team)
	if hp <= 0.0:
		die()


func heal(amount: float) -> void:
	if not alive:
		return
	hp = minf(max_hp, hp + amount)


func add_energy(amount: float) -> void:
	energy = minf(max_energy, energy + amount)


func die() -> void:
	if not alive:
		return
	alive = false
	if Global.game:
		Global.game.spawn_explosion(global_position + Vector3(0, 0.5, 0))
		if last_hit_by_player:
			Global.game.reward_player_kill(self)
		Global.game.remove_tank(self)
	Global.tank_killed.emit(self)
	if is_player:
		Global.player_killed.emit()
	queue_free()


# ---------------------------------------------------------------- 状态与回复
func apply_buff(key: String, duration: float) -> void:
	_timers[key] = duration


func has_buff(key: String) -> bool:
	return _timers.has(key)


func _update_timers(delta: float) -> void:
	var expired: Array = []
	for k in _timers.keys():
		_timers[k] -= delta
		if _timers[k] <= 0.0:
			expired.append(k)
	for k in expired:
		_timers.erase(k)
		_on_buff_end(k)

	attack_speed_mult = 3.0 if has_buff("rapid_fire") else 1.0
	move_speed_mult = 1.6 if has_buff("evade") else 1.0
	damage_reduction = 0.7 if has_buff("bulwark") else 0.0
	damage_mult = 1.5 if has_buff("overload") else 1.0
	invulnerable = has_buff("evade")
	frozen = has_buff("frozen")
	taunted = has_buff("taunted")
	overload = has_buff("overload")


func _on_buff_end(k: String) -> void:
	if k == "shield":
		shield = 0.0


func _regen(delta: float) -> void:
	if frozen:
		return
	var regen_rate: float = config.get("energy_regen", 5.0)
	if overload:
		regen_rate *= 2.0
	energy = minf(max_energy, energy + regen_rate * delta)
	# 回到己方基地范围内快速补给
	if Global.game and Global.game.is_in_base_range(self, team):
		hp = minf(max_hp, hp + 55.0 * delta)
		energy = minf(max_energy, energy + 45.0 * delta)
