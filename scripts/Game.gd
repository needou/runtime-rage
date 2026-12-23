extends Node3D
## 主控制器：构建 2.5D 战场、双方基地，管理角色选择、敌人生成、特效与胜负。

var world: Node3D
var terrain_root: Node3D
var tank_root: Node3D
var bullet_root: Node3D
var fx_root: Node3D
var boundary_root: Node3D
var camera_rig: CameraRig
var hud: HUD
var minimap: Minimap
var ui_layer: CanvasLayer

var player: Player = null
var tank_list: Array = []
var terrain_nodes: Dictionary = {}
var bases: Dictionary = {}

var state: int = 0  # 0=角色选择, 1=战斗中, 2=结束
var score: int = 0
var player_role: int = TankConfig.Role.GUARDIAN
var spawn_timer: float = 0.0
var spawn_count: int = 0
var elapsed: float = 0.0

var brick_mat: StandardMaterial3D
var steel_mat: StandardMaterial3D
var ice_mat: StandardMaterial3D
var nature: NatureAssets
var _tree_groups: Dictionary = {}  # 树型 -> [Transform3D]，用于 MultiMesh 批处理

var move_marker: Node3D = null
var attack_marker: Node3D = null


func _ready() -> void:
	randomize()
	Global.game = self
	_build_materials()
	_build_world()
	_build_environment()
	_build_ground()
	_connect_signals()
	_build_battlefield()
	hud.show_character_select()


func _build_materials() -> void:
	nature = NatureAssets.new()
	brick_mat = nature.brick_mat
	steel_mat = nature.steel_mat
	ice_mat = nature.ice_mat
	_tree_groups.clear()


func _build_world() -> void:
	world = Node3D.new(); world.name = "World"; add_child(world)
	terrain_root = Node3D.new(); terrain_root.name = "Terrain"; world.add_child(terrain_root)
	tank_root = Node3D.new(); tank_root.name = "Tanks"; world.add_child(tank_root)
	bullet_root = Node3D.new(); bullet_root.name = "Bullets"; world.add_child(bullet_root)
	fx_root = Node3D.new(); fx_root.name = "FX"; world.add_child(fx_root)
	boundary_root = Node3D.new(); boundary_root.name = "BoundaryForest"; world.add_child(boundary_root)

	Global.terrain_root = terrain_root
	Global.tank_root = tank_root
	Global.bullet_root = bullet_root
	Global.fx_root = fx_root

	camera_rig = CameraRig.new()
	camera_rig.name = "CameraRig"
	add_child(camera_rig)

	ui_layer = CanvasLayer.new(); ui_layer.name = "UI"; add_child(ui_layer)
	hud = HUD.new(); hud.name = "HUD"; ui_layer.add_child(hud)
	minimap = Minimap.new(); minimap.name = "Minimap"
	minimap.position = Vector2(1280 - 210 - 18, 720 - 210 - 18)
	ui_layer.add_child(minimap)
	minimap.visible = false


func _build_environment() -> void:
	var env := WorldEnvironment.new()
	var res := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.27, 0.46, 0.70)
	sky_mat.sky_horizon_color = Color(0.66, 0.74, 0.78)
	sky_mat.ground_bottom_color = Color(0.16, 0.18, 0.14)
	sky_mat.ground_horizon_color = Color(0.52, 0.56, 0.48)
	sky_mat.sun_angle_max = 28.0
	sky.sky_material = sky_mat
	res.background_mode = Environment.BG_SKY
	res.sky = sky
	res.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	res.ambient_light_energy = 0.9
	res.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	res.ssao_enabled = true
	res.ssao_radius = 1.15
	res.ssao_intensity = 1.7
	res.fog_enabled = true
	res.fog_light_color = Color(0.66, 0.74, 0.78)
	res.fog_density = 0.0022
	env.environment = res
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.28
	fill.light_color = Color(0.55, 0.66, 0.82)
	fill.rotation_degrees = Vector3(-35, 140, 0)
	add_child(fill)


func _build_ground() -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(Global.MAP_COLS * Global.TILE_SIZE, Global.MAP_ROWS * Global.TILE_SIZE)
	ground.mesh = plane
	ground.material_override = nature.ground_mat
	ground.position.y = -0.02
	world.add_child(ground)


func _connect_signals() -> void:
	Global.base_destroyed.connect(_on_base_destroyed)
	Global.player_killed.connect(_on_player_killed)
	Global.game_over.connect(_on_game_over)


# ---------------------------------------------------------------- 战场构建
func _build_battlefield() -> void:
	Global.init_map()
	_tree_groups.clear()
	_build_level_map()
	_build_terrain_visuals()
	_build_boundary_forest()
	_finalize_trees()
	_spawn_bases()


func _build_level_map() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var n := Global.MAP_COLS
	var lo := 3
	var hi := n - 4
	var area_scale := float(n * n) / (26.0 * 26.0)

	# 基地标记（视觉由 Base 节点负责，这里只标记不可通行）
	Global.set_tile(Global.BLUE_BASE_TILE.x, Global.BLUE_BASE_TILE.y, Global.Tile.BASE)
	Global.set_tile(Global.RED_BASE_TILE.x, Global.RED_BASE_TILE.y, Global.Tile.BASE)

	# 砖块掩体：按面积放大，形成成片的矮墙掩体
	for i in range(int(26 * area_scale)):
		var c := rng.randi_range(lo, hi)
		var r := rng.randi_range(lo, hi)
		for dc in range(3):
			for dr in range(2):
				var cc := c + dc
				var rr := r + dr
				if Global.in_bounds(cc, rr) and Global.get_tile(cc, rr) == Global.Tile.EMPTY:
					if rng.randf() < 0.72:
						Global.set_tile(cc, rr, Global.Tile.BRICK)

	# 钢墙
	for i in range(int(10 * area_scale)):
		var c := rng.randi_range(lo, hi)
		var r := rng.randi_range(lo, hi)
		if Global.get_tile(c, r) == Global.Tile.EMPTY:
			Global.set_tile(c, r, Global.Tile.STEEL)

	# 水域：河道/湖泊
	for i in range(int(5 * area_scale)):
		var c := rng.randi_range(lo + 1, hi - 2)
		var r := rng.randi_range(lo + 1, hi - 2)
		for dc in range(2):
			for dr in range(2):
				if Global.in_bounds(c + dc, r + dr) and Global.get_tile(c + dc, r + dr) == Global.Tile.EMPTY:
					Global.set_tile(c + dc, r + dr, Global.Tile.WATER)

	# 树林：成片分布，接近 Dota1 的野区林地
	for i in range(int(30 * area_scale)):
		var c := rng.randi_range(1, n - 2)
		var r := rng.randi_range(1, n - 2)
		if Global.get_tile(c, r) == Global.Tile.EMPTY:
			Global.set_tile(c, r, Global.Tile.TREE)

	_clear_spawn_areas()


func _clear_spawn_areas() -> void:
	# 基地周围留出空地（含出兵与回城补给区）
	for base_tile in [Global.BLUE_BASE_TILE, Global.RED_BASE_TILE]:
		for c in range(base_tile.x - 4, base_tile.x + 5):
			for r in range(base_tile.y - 4, base_tile.y + 5):
				if Global.in_bounds(c, r) and Global.get_tile(c, r) != Global.Tile.BASE:
					Global.set_tile(c, r, Global.Tile.EMPTY)
	# 保证两基地之间的对角主通道大致通畅（Dota1 的大路感）
	var steps := Global.MAP_COLS * 4
	for i in range(steps):
		var t := float(i) / float(steps)
		var c := int(lerp(float(Global.BLUE_BASE_TILE.x), float(Global.RED_BASE_TILE.x), t))
		var r := int(lerp(float(Global.BLUE_BASE_TILE.y), float(Global.RED_BASE_TILE.y), t))
		for dc in range(-2, 3):
			for dr in range(-2, 3):
				var cc := c + dc
				var rr := r + dr
				if Global.in_bounds(cc, rr) and Global.get_tile(cc, rr) == Global.Tile.BRICK:
					if randf() < 0.7:
						Global.set_tile(cc, rr, Global.Tile.EMPTY)


func _build_terrain_visuals() -> void:
	for c in range(Global.MAP_COLS):
		for r in range(Global.MAP_ROWS):
			var t := Global.get_tile(c, r)
			if t == Global.Tile.EMPTY or t == Global.Tile.BASE:
				continue
			var node: Node3D
			match t:
				Global.Tile.BRICK: node = _make_brick(c, r)
				Global.Tile.STEEL: node = _make_steel(c, r)
				Global.Tile.WATER: node = _make_water(c, r)
				Global.Tile.ICE: node = _make_ice(c, r)
				Global.Tile.TREE:
					_collect_tree(Global.tile_to_world(c, r), false)
					continue
				_: continue
			terrain_nodes["%d,%d" % [c, r]] = node
			terrain_root.add_child(node)


func _make_brick(c: int, r: int) -> Node3D:
	var root := Node3D.new()
	root.position = Global.tile_to_world(c, r)
	for q in range(4):
		var mi := MeshInstance3D.new()
		mi.mesh = nature.brick_quadrant_mesh
		mi.position = Vector3(-0.5 if (q & 1) == 0 else 0.5, 0.39, -0.5 if (q & 2) == 0 else 0.5)
		mi.material_override = brick_mat
		root.add_child(mi)
	return root


func _make_steel(c: int, r: int) -> Node3D:
	var root := Node3D.new()
	root.position = Global.tile_to_world(c, r)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.9, 1.5, 1.9)
	mi.mesh = bm
	mi.position.y = 0.75
	mi.material_override = steel_mat
	root.add_child(mi)
	return root


func _make_water(c: int, r: int) -> Node3D:
	var root := Node3D.new()
	root.position = Global.tile_to_world(c, r)

	# 河床砂石层（透过半透明水面可见，带颗粒贴图）
	var bed := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.0, 0.05, 2.0)
	bed.mesh = bm
	bed.position.y = 0.025
	bed.material_override = nature.riverbed_mat
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bed)

	# 流动波纹水面（世界坐标 UV 无缝 + 双层法线波光）
	var surface := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(2.0, 0.06, 2.0)
	surface.mesh = wm
	surface.position.y = 0.085
	surface.material_override = nature.water_mat
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(surface)

	# 水陆交界处生成泥土河岸，让岸边过渡更自然
	var sides: Array = [
		[-1, 0, Vector3(-0.92, 0.07, 0.0), Vector3(0.18, 0.14, 2.0)],
		[1, 0, Vector3(0.92, 0.07, 0.0), Vector3(0.18, 0.14, 2.0)],
		[0, -1, Vector3(0.0, 0.07, -0.92), Vector3(2.0, 0.14, 0.18)],
		[0, 1, Vector3(0.0, 0.07, 0.92), Vector3(2.0, 0.14, 0.18)],
	]
	for s in sides:
		var nc: int = c + s[0]
		var nr: int = r + s[1]
		if Global.in_bounds(nc, nr) and Global.get_tile(nc, nr) == Global.Tile.WATER:
			continue
		var bank := MeshInstance3D.new()
		var bmesh := BoxMesh.new()
		bmesh.size = s[3]
		bank.mesh = bmesh
		bank.position = s[2]
		bank.material_override = nature.bank_mat
		bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bank)
	return root


func _make_ice(c: int, r: int) -> Node3D:
	var root := Node3D.new()
	root.position = Global.tile_to_world(c, r)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.0, 0.06, 2.0)
	mi.mesh = bm
	mi.position.y = 0.03
	mi.material_override = ice_mat
	root.add_child(mi)
	return root


func _collect_tree(pos: Vector3, boundary: bool) -> void:
	# 随机分配阔叶/针叶树型，随机旋转、微倾斜与缩放，让森林自然不重复
	var kind: int = 0 if randf() < 0.62 else 1
	if not _tree_groups.has(kind):
		_tree_groups[kind] = []
	var list: Array = _tree_groups[kind]
	var s: float = randf_range(0.82, 1.30) if boundary else randf_range(0.90, 1.10)
	var yaw: float = randf_range(0.0, TAU)
	var tilt_x: float = deg_to_rad(randf_range(-3.0, 3.0))
	var tilt_z: float = deg_to_rad(randf_range(-3.0, 3.0))
	var b := Basis().rotated(Vector3.UP, yaw).rotated(Vector3.RIGHT, tilt_x).rotated(Vector3.FORWARD, tilt_z)
	list.append(Transform3D(b, pos).scaled(Vector3(s, s, s)))


func _finalize_trees() -> void:
	# 用 MultiMesh 批量渲染：700+ 棵树仅 4 次绘制调用
	for kind in _tree_groups.keys():
		var list: Array = _tree_groups[kind]
		if list.is_empty():
			continue
		var trunk_mesh: ArrayMesh = nature.broadleaf_trunk if kind == 0 else nature.conifer_trunk
		var foliage_mesh: ArrayMesh = nature.broadleaf_foliage if kind == 0 else nature.conifer_foliage
		var trunk_mi := nature.build_multimesh_instance(list, trunk_mesh)
		var foliage_mi := nature.build_multimesh_instance(list, foliage_mesh)
		# 树林数量大且成片，关闭阴影投射可省去阴影 pass 中数十万图元，视觉几乎无差
		trunk_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		foliage_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(trunk_mi)
		world.add_child(foliage_mi)


func _build_boundary_forest() -> void:
	var outer := Global.MAP_COLS + 4
	for c in range(-3, outer):
		for r in range(-3, outer):
			var inside := c >= 0 and c < Global.MAP_COLS and r >= 0 and r < Global.MAP_ROWS
			if inside:
				continue
			var edge_dist := mini(mini(c + 3, outer - 1 - c), mini(r + 3, outer - 1 - r))
			if edge_dist > 1 and randf() > 0.62:
				continue
			if randf() < 0.12:
				continue
			_collect_tree(Global.tile_to_world(c, r), true)


func _spawn_bases() -> void:
	for team in [Global.Team.BLUE, Global.Team.RED]:
		var b := Base.new()
		var tile: Vector2i = Global.BLUE_BASE_TILE if team == Global.Team.BLUE else Global.RED_BASE_TILE
		tank_root.add_child(b)
		b.global_position = Global.tile_to_world(tile.x, tile.y)
		b.setup(team)
		bases[team] = b


# ---------------------------------------------------------------- 游戏流程
func start_battle(role: int) -> void:
	player_role = role
	state = 1
	score = 0
	elapsed = 0.0
	spawn_count = 0
	spawn_timer = 2.0
	hud.hide_character_select()
	minimap.visible = true
	_spawn_player(Global.BLUE_BASE_TILE + Vector2i(2, -2))
	hud.show_message("战斗开始！", 2.0)


func _spawn_player(tile: Vector2i) -> void:
	player = Player.new()
	tank_root.add_child(player)
	player.setup(Global.Team.BLUE, player_role, true)
	player.global_position = Global.tile_to_world(tile.x, tile.y)
	tank_list.append(player)
	camera_rig.set_target(player)
	hud.set_role(player_role)


func respawn_player(pos: Vector3) -> void:
	if state != 1:
		return
	var tile := Global.world_to_tile(pos)
	_spawn_player(tile)


func _alive_enemy_count() -> int:
	var n := 0
	for t in tank_list:
		if is_instance_valid(t) and t.alive and not t.is_player:
			n += 1
	return n


func _spawn_enemy() -> void:
	if state != 1:
		return
	# 场上敌人无上限时，后期每辆都要追击寻路，帧时间会被拖垮
	if _alive_enemy_count() >= 8:
		return
	var roles := [TankConfig.Role.GUARDIAN, TankConfig.Role.RANGER, TankConfig.Role.CANNON, TankConfig.Role.SUPPORT]
	var role: int = roles[randi() % roles.size()]
	var e := Enemy.new()
	tank_root.add_child(e)
	e.setup_enemy(role)
	var tile := Global.RED_BASE_TILE + Vector2i(randi_range(-2, 1), randi_range(1, 3))
	tile.x = clampi(tile.x, 1, Global.MAP_COLS - 2)
	tile.y = clampi(tile.y, 1, Global.MAP_ROWS - 2)
	e.global_position = Global.tile_to_world(tile.x, tile.y)
	tank_list.append(e)
	spawn_count += 1


func remove_tank(t: Node) -> void:
	tank_list.erase(t)


func get_base(team: int) -> Base:
	if bases.has(team):
		var b = bases[team]
		if is_instance_valid(b) and b.alive:
			return b
	return null


func is_in_base_range(t: Tank, team: int) -> bool:
	var b: Base = get_base(team)
	if b == null:
		return false
	return t.global_position.distance_to(b.global_position) < 5.5


func update_brick_visual(c: int, r: int) -> void:
	var key := "%d,%d" % [c, r]
	if not terrain_nodes.has(key):
		return
	var node: Node = terrain_nodes[key]
	if not is_instance_valid(node):
		return
	var mask: int = Global.brick_mask[c][r]
	for q in range(4):
		var child := node.get_child(q) as MeshInstance3D
		if child:
			child.visible = (mask & (1 << q)) != 0
	if minimap:
		minimap.mark_terrain_dirty()


# ---------------------------------------------------------------- 特效
func spawn_explosion(pos: Vector3, radius: float = 2.2) -> void:
	var fx := Node3D.new()
	fx.position = pos
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.55, 0.12, 1.0)
	mat.emission = Color(1.0, 0.4, 0.05)
	mat.emission_energy = 3.0
	mat.transparency = StandardMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	fx.add_child(mi)
	fx_root.add_child(fx)
	var tw := create_tween()
	tw.tween_property(mi, "scale", Vector3(radius, radius, radius), 0.4)
	tw.parallel().tween_property(mat, "albedo_color", Color(1.0, 0.25, 0.05, 0.0), 0.4)
	tw.tween_callback(fx.queue_free)
	camera_rig.add_shake(0.3)


func spawn_spark(pos: Vector3) -> void:
	var fx := Node3D.new()
	fx.position = pos
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.2
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.95, 0.6, 1.0)
	mat.emission = Color(1.0, 0.9, 0.4)
	mat.emission_energy = 2.5
	mat.transparency = StandardMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	fx.add_child(mi)
	fx_root.add_child(fx)
	var tw := create_tween()
	tw.tween_property(mi, "scale", Vector3(2.0, 2.0, 2.0), 0.22)
	tw.parallel().tween_property(mat, "albedo_color", Color(1, 0.6, 0.2, 0.0), 0.22)
	tw.tween_callback(fx.queue_free)


func spawn_ring(pos: Vector3, radius: float, color: Color) -> void:
	var fx := Node3D.new()
	fx.position = pos
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius * 0.9
	torus.outer_radius = radius
	mi.mesh = torus
	mi.rotation.x = PI / 2.0
	mi.position.y = 0.12
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission = color
	mat.emission_energy = 1.2
	mat.transparency = StandardMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	fx.add_child(mi)
	fx_root.add_child(fx)
	var tw := create_tween()
	tw.tween_property(fx, "scale", Vector3(1.15, 1.0, 1.15), 0.45)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.45)
	tw.tween_callback(fx.queue_free)


func spawn_damage_text(pos: Vector3, value: int, team: int) -> void:
	if hud:
		hud.add_damage_text(pos, value, team, camera_rig)


func show_move_marker(point: Vector3) -> void:
	if move_marker and is_instance_valid(move_marker):
		move_marker.queue_free()
	move_marker = Node3D.new()
	move_marker.position = point + Vector3(0, 0.08, 0)
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.35
	torus.outer_radius = 0.5
	mi.mesh = torus
	mi.rotation.x = PI / 2.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.4, 1.0, 0.5)
	mat.emission = Color(0.2, 0.9, 0.4)
	mat.emission_energy = 1.0
	mi.material_override = mat
	move_marker.add_child(mi)
	fx_root.add_child(move_marker)
	var tw := create_tween()
	tw.tween_interval(0.9)
	tw.tween_callback(func() -> void:
		if is_instance_valid(move_marker):
			move_marker.queue_free()
	)


func show_attack_marker(target: Node) -> void:
	if attack_marker and is_instance_valid(attack_marker):
		attack_marker.queue_free()
	if target == null or not is_instance_valid(target):
		return
	attack_marker = Node3D.new()
	fx_root.add_child(attack_marker)
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.6
	torus.outer_radius = 0.72
	mi.mesh = torus
	mi.rotation.x = PI / 2.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.3, 0.25)
	mat.emission = Color(1.0, 0.2, 0.15)
	mat.emission_energy = 1.0
	mi.material_override = mat
	attack_marker.add_child(mi)
	var tw := create_tween()
	tw.tween_interval(0.6)
	tw.tween_callback(func() -> void:
		if is_instance_valid(attack_marker):
			attack_marker.queue_free()
	)
	var tracker := ProcessNode.new()
	tracker.setup(func(_d: float) -> void:
		if is_instance_valid(target) and is_instance_valid(attack_marker):
			attack_marker.global_position = target.global_position + Vector3(0, 0.1, 0)
	)
	attack_marker.add_child(tracker)


func delay_call(delay: float, callback: Callable) -> void:
	var t := get_tree().create_timer(delay)
	t.timeout.connect(callback)


# ---------------------------------------------------------------- 事件
func _on_player_killed() -> void:
	if player:
		var p := player
		player = null
		p.schedule_respawn(Global.tile_to_world(Global.BLUE_BASE_TILE.x + 2, Global.BLUE_BASE_TILE.y - 2))
	hud.show_message("坦克被摧毁，5秒后复活", 2.5)


func _on_base_destroyed(team: int) -> void:
	if state != 1:
		return
	var winner := Global.enemy_team(team)
	Global.game_over.emit(winner)


func _on_game_over(winner: int) -> void:
	state = 2
	var text := "胜利！敌方基地已摧毁" if winner == Global.Team.BLUE else "失败！我方基地被摧毁"
	hud.show_message(text, 6.0)
	hud.show_result(winner == Global.Team.BLUE)


func _process(delta: float) -> void:
	if nature:
		nature.tick(delta)
	if state != 1:
		return
	elapsed += delta
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		spawn_timer = maxf(2.0, 5.0 - elapsed * 0.015)
		_spawn_enemy()
	if player and is_instance_valid(player):
		hud.set_combat_info(player)
