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
var vision: Node3D
const _VisionFog := preload("res://scripts/VisionFog.gd")
var _tree_groups: Dictionary = {}  # 树型 -> [Transform3D]，用于 MultiMesh 批处理
var _tree_instances: Array = []

var move_marker: Node3D = null
var attack_marker: Node3D = null


var boot_overlay: BootOverlay
var boot_ready: bool = false
var lobby: Control
const _LobbyUI := preload("res://scripts/LobbyUI.gd")
var online_mode: bool = false
var local_team: int = Global.Team.BLUE
var is_host: bool = false
var _sync_timer: float = 0.0
var _units_by_id: Dictionary = {}
var gold: int = 200
var player_paint: Color = Color(0.55, 0.62, 0.48)
var creep_timer: float = 8.0
var creep_seq: int = 0
const _Creep := preload("res://scripts/Creep.gd")
const _CombatFX := preload("res://scripts/CombatFX.gd")
const _AudioFX := preload("res://scripts/AudioFX.gd")
const _AudioBGM := preload("res://scripts/AudioBGM.gd")
var combat_fx: Node = null
var audio_fx: Node = null
var audio_bgm: Node = null
const SHOP := {
	"armor": {"name": "装甲板", "cost": 150, "desc": "生命上限 +80"},
	"damage": {"name": "穿甲弹", "cost": 180, "desc": "攻击 +8"},
	"speed": {"name": "引擎", "cost": 160, "desc": "移速提升"},
	"range": {"name": "瞄准镜", "cost": 170, "desc": "射程 +1.5"},
	"heal": {"name": "维修包", "cost": 80, "desc": "立即回复 150 生命"},
}
var owned_gear: Dictionary = {"armor": 0, "damage": 0, "speed": 0, "range": 0}
const RESPAWN_TIME := 5.0
var respawn_left: float = -1.0
var respawn_point: Vector3 = Vector3.ZERO


func _ready() -> void:
	Global._pin_primary_fullscreen()
	randomize()
	Global.game = self
	boot_overlay = BootOverlay.new()
	boot_overlay.name = "BootOverlay"
	add_child(boot_overlay)
	await get_tree().process_frame
	await _boot_async()


func _boot_async() -> void:
	_set_boot(0.02, "LOADING")
	await _preload_boot_resources()
	_set_boot(0.42, "LOADING")
	_build_materials()
	await get_tree().process_frame
	_set_boot(0.50, "LOADING")
	_build_world()
	_build_environment()
	_build_ground()
	_connect_signals()
	if hud:
		hud.visible = false
	await get_tree().process_frame
	_set_boot(0.56, "LOADING")
	Global.init_map()
	if nature:
		nature.sync_highland()
	_tree_groups.clear()
	_build_level_map()
	await get_tree().process_frame
	await _build_terrain_visuals_async()
	_set_boot(0.86, "LOADING")
	_build_boundary_forest()
	await get_tree().process_frame
	_finalize_trees()
	_spawn_bases()
	_set_boot(0.94, "LOADING")
	await get_tree().process_frame
	if hud:
		hud.visible = true
	lobby = _LobbyUI.new()
	lobby.name = "LobbyUI"
	ui_layer.add_child(lobby)
	Net.snapshot_received.connect(_on_snapshot)
	Net.event_received.connect(_on_net_event)
	Net.game_resumed.connect(resume_online_battle)
	Net.host_changed.connect(_on_host_changed)
	Net.connection_changed.connect(_on_connection_changed)
	_set_boot(1.0, "LOADING")
	await get_tree().process_frame
	if boot_overlay and is_instance_valid(boot_overlay):
		await boot_overlay.finish()
		boot_overlay = null
	boot_ready = true
	if audio_bgm:
		audio_bgm.play_select()


func _set_boot(ratio: float, stage: String) -> void:
	if boot_overlay and is_instance_valid(boot_overlay):
		boot_overlay.set_progress(ratio, stage)


func _boot_resource_paths() -> Array[String]:
	var paths: Array[String] = [
		"res://textures/splash_boot.png",
		"res://models/env/brick_quadrant.glb",
		"res://models/env/steel_block.glb",
		"res://models/env/tree_broadleaf_trunk.glb",
		"res://models/env/tree_broadleaf_foliage.glb",
		"res://models/env/tree_conifer_trunk.glb",
		"res://models/env/tree_conifer_foliage.glb",
		"res://models/tank_heavy.glb",
		"res://models/tank_light.glb",
		"res://models/tank_twin.glb",
		"res://models/tank_wheeled.glb",
	]
	var tex_names := [
		"grass_albedo.jpg", "grass_normal.jpg", "grass_rough.jpg",
		"dirt_albedo.jpg", "dirt_normal.jpg", "dirt_rough.jpg",
		"brick_albedo.jpg", "brick_normal.jpg", "brick_rough.jpg",
		"steel_albedo.jpg", "steel_normal.jpg", "steel_rough.jpg", "steel_metal.jpg",
		"ice_albedo.jpg", "ice_normal.jpg", "ice_rough.jpg",
		"bark_albedo.jpg", "bark_normal.jpg", "bark_rough.jpg",
		"leaves_card.png", "pine_card.png",
		"water.png", "water_normal.png", "riverbed.png",
	]
	for n in tex_names:
		paths.append("res://textures/" + n)
	return paths


func _preload_boot_resources() -> void:
	var paths := _boot_resource_paths()
	var pending: Array[String] = []
	for p in paths:
		if ResourceLoader.exists(p):
			ResourceLoader.load_threaded_request(p)
			pending.append(p)
	if pending.is_empty():
		return
	while true:
		var done := 0
		var acc := 0.0
		for p in pending:
			var prog: Array = []
			var st := ResourceLoader.load_threaded_get_status(p, prog)
			if st == ResourceLoader.THREAD_LOAD_LOADED:
				done += 1
				acc += 1.0
			elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				done += 1
				acc += 1.0
			elif prog.size() > 0:
				acc += float(prog[0])
		_set_boot(0.02 + 0.38 * (acc / float(pending.size())), "LOADING")
		if done >= pending.size():
			break
		await get_tree().process_frame
	for p in pending:
		if ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_LOADED:
			ResourceLoader.load_threaded_get(p)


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
	vision = _VisionFog.new(); vision.name = "VisionFog"; world.add_child(vision)
	combat_fx = _CombatFX.new(); combat_fx.name = "CombatFX"; add_child(combat_fx)
	combat_fx.setup(fx_root)
	audio_fx = _AudioFX.new(); audio_fx.name = "AudioFX"; add_child(audio_fx)
	audio_bgm = _AudioBGM.new(); audio_bgm.name = "AudioBGM"; add_child(audio_bgm)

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
	ui_layer.add_child(minimap)
	_place_minimap()
	minimap.visible = false
	get_viewport().size_changed.connect(_place_minimap)


func _place_minimap() -> void:
	if minimap == null:
		return
	var rect := Rect2(8, 494, 210, 210)
	if hud and hud.has_method("get_minimap_rect"):
		rect = hud.get_minimap_rect()
	minimap.set_anchors_preset(Control.PRESET_TOP_LEFT)
	minimap.offset_left = 0.0
	minimap.offset_top = 0.0
	minimap.offset_right = 0.0
	minimap.offset_bottom = 0.0
	if minimap.has_method("set_panel_size"):
		minimap.set_panel_size(rect.size.x)
	else:
		minimap.size = rect.size
	minimap.position = rect.position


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
	res.fog_mode = Environment.FOG_MODE_DEPTH
	res.fog_light_color = Color(0.58, 0.66, 0.70)
	res.fog_depth_begin = 26.0
	res.fog_depth_end = 58.0
	res.fog_depth_curve = 0.85
	res.fog_aerial_perspective = 0.62
	res.fog_sky_affect = 0.8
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
	# 地面铺出地图外，给封边树林落脚；更远处用雾色地面接上，避免露出虚空
	var skirt := MeshInstance3D.new()
	var skirt_plane := PlaneMesh.new()
	skirt_plane.size = Vector2(320.0, 320.0)
	skirt.mesh = skirt_plane
	var skirt_mat := StandardMaterial3D.new()
	skirt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skirt_mat.albedo_color = Color(0.50, 0.58, 0.60)
	skirt.material_override = skirt_mat
	skirt.position.y = -0.08
	skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(skirt)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	var span := float(Global.MAP_COLS + 22) * Global.TILE_SIZE
	plane.size = Vector2(span, span)
	plane.subdivide_width = 160
	plane.subdivide_depth = 160
	ground.mesh = plane
	ground.material_override = nature.ground_mat
	ground.position.y = -0.02
	ground.extra_cull_margin = 6.0
	world.add_child(ground)


func _connect_signals() -> void:
	Global.base_destroyed.connect(_on_base_destroyed)
	Global.player_killed.connect(_on_player_killed)
	Global.game_over.connect(_on_game_over)


# ---------------------------------------------------------------- 战场构建
func _clear_battlefield() -> void:
	terrain_nodes.clear()
	if terrain_root:
		for child in terrain_root.get_children():
			child.free()
	if boundary_root:
		for child in boundary_root.get_children():
			child.free()
	for inst in _tree_instances:
		if is_instance_valid(inst):
			inst.free()
	_tree_instances.clear()
	_tree_groups.clear()
	for team in bases.keys():
		var b = bases[team]
		if is_instance_valid(b):
			b.free()
	bases.clear()


func _build_battlefield(highland_seed: int = -1) -> void:
	_clear_battlefield()
	Global.init_map(highland_seed)
	if nature:
		nature.sync_highland()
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
		for c in range(base_tile.x - 6, base_tile.x + 7):
			for r in range(base_tile.y - 6, base_tile.y + 7):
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
		_build_terrain_column(c)


func _build_terrain_visuals_async() -> void:
	for c in range(Global.MAP_COLS):
		_build_terrain_column(c)
		if c % 4 == 3:
			_set_boot(0.56 + 0.28 * float(c + 1) / float(Global.MAP_COLS), "LOADING")
			await get_tree().process_frame


func _build_terrain_column(c: int) -> void:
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
	mi.mesh = nature.steel_mesh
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
	var s: float = randf_range(1.05, 1.48) if boundary else randf_range(0.90, 1.10)
	var yaw: float = randf_range(0.0, TAU)
	var tilt_x: float = deg_to_rad(randf_range(-3.0, 3.0))
	var tilt_z: float = deg_to_rad(randf_range(-3.0, 3.0))
	var b := Basis().rotated(Vector3.UP, yaw).rotated(Vector3.RIGHT, tilt_x).rotated(Vector3.FORWARD, tilt_z)
	pos.y = Global.terrain_height(pos)
	list.append(Transform3D(b, pos).scaled(Vector3(s, s, s)))


func _finalize_trees() -> void:
	# 用 MultiMesh 批量渲染：700+ 棵树仅 4 次绘制调用
	for kind in _tree_groups.keys():
		var list: Array = _tree_groups[kind]
		if list.is_empty():
			continue
		var trunk_mesh: Mesh = nature.broadleaf_trunk if kind == 0 else nature.conifer_trunk
		var foliage_mesh: Mesh = nature.broadleaf_foliage if kind == 0 else nature.conifer_foliage
		var trunk_mi := nature.build_multimesh_instance(list, trunk_mesh)
		var foliage_mi := nature.build_multimesh_instance(list, foliage_mesh)
		# 树林数量大且成片，关闭阴影投射可省去阴影 pass 中数十万图元，视觉几乎无差
		trunk_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		foliage_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(trunk_mi)
		world.add_child(foliage_mi)
		_tree_instances.append(trunk_mi)
		_tree_instances.append(foliage_mi)


func _build_boundary_forest() -> void:
	# 地图外圈铺满树，内侧更密，外侧交给环境雾收掉
	const RING := 10
	for c in range(-RING, Global.MAP_COLS + RING):
		for r in range(-RING, Global.MAP_ROWS + RING):
			var inside := c >= 0 and c < Global.MAP_COLS and r >= 0 and r < Global.MAP_ROWS
			if inside:
				continue
			var out_c := 0
			if c < 0:
				out_c = -c
			elif c >= Global.MAP_COLS:
				out_c = c - Global.MAP_COLS + 1
			var out_r := 0
			if r < 0:
				out_r = -r
			elif r >= Global.MAP_ROWS:
				out_r = r - Global.MAP_ROWS + 1
			var dist_out := maxi(out_c, out_r)
			var base := Global.tile_to_world(c, r)
			var n := 2
			if dist_out <= 6:
				n = 3
			if dist_out <= 3:
				n = 4
			for i in range(n):
				_collect_tree(base + Vector3(randf_range(-0.9, 0.9), 0.0, randf_range(-0.9, 0.9)), true)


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
	if not boot_ready:
		return
	online_mode = false
	local_team = Global.Team.BLUE
	is_host = true
	player_role = role
	state = 1
	score = 0
	elapsed = 0.0
	spawn_count = 0
	spawn_timer = 2.0
	gold = 200
	owned_gear = {"armor": 0, "damage": 0, "speed": 0, "range": 0}
	creep_timer = 6.0
	creep_seq = 0
	respawn_left = -1.0
	hud.hide_character_select()
	if lobby:
		lobby.visible = false
	minimap.visible = true
	_place_minimap()
	if vision:
		vision.set_active(true)
	_build_battlefield(-1)
	_spawn_player(Global.BLUE_BASE_TILE + Vector2i(2, -2), Global.Team.BLUE, player_role, Net.user_id)
	if hud:
		hud.set_gold(gold)
		hud.set_inventory(owned_gear)
	hud.show_message("战斗开始！", 2.0)
	if audio_bgm:
		audio_bgm.play_battle()


func start_online_battle(payload: Dictionary) -> void:
	if not boot_ready:
		return
	online_mode = true
	local_team = int(payload.get("team", 0))
	is_host = str(payload.get("host_id", "")) == str(payload.get("you", Net.user_id))
	state = 1
	score = 0
	elapsed = 0.0
	spawn_count = 0
	spawn_timer = 9999.0
	gold = 200
	owned_gear = {"armor": 0, "damage": 0, "speed": 0, "range": 0}
	creep_timer = 6.0
	creep_seq = 0
	respawn_left = -1.0
	hud.hide_character_select()
	if lobby:
		lobby.visible = false
	minimap.visible = true
	_place_minimap()
	if vision:
		vision.set_active(true)
	_build_battlefield(int(payload.get("seed", 777)))
	_units_by_id.clear()
	var units: Array = payload.get("units", [])
	var you := str(payload.get("you", Net.user_id))
	for u in units:
		if typeof(u) != TYPE_DICTIONARY:
			continue
		_spawn_online_unit(u, you)
	if player:
		camera_rig.set_target(player)
		hud.set_role(player_role)
	if hud:
		hud.set_gold(gold)
		hud.set_inventory(owned_gear)
	hud.show_message("联网战斗开始！", 2.0)
	if audio_bgm:
		audio_bgm.play_battle()
	if vision:
		vision.tick(0.0, self)
		_apply_fog_visibility()


func _spawn_online_unit(u: Dictionary, you: String) -> void:
	var uid := str(u.get("id", ""))
	var team := int(u.get("team", 0))
	var slot := int(u.get("slot", 0))
	var role := int(u.get("role", 0))
	var ai := bool(u.get("ai", false))
	var tile := _slot_tile(team, slot)
	if uid == you:
		player_role = role
		_spawn_player(tile, team, role, uid)
		return
	if ai and is_host:
		var e := Enemy.new()
		tank_root.add_child(e)
		e.setup_ai(team, role)
		e.net_id = uid
		e.global_position = Global.tile_to_world(tile.x, tile.y)
		tank_list.append(e)
		_units_by_id[uid] = e
		return
	var puppet := Tank.new()
	tank_root.add_child(puppet)
	puppet.setup(team, role, false)
	puppet.net_id = uid
	puppet.puppet = true
	puppet.global_position = Global.tile_to_world(tile.x, tile.y)
	tank_list.append(puppet)
	_units_by_id[uid] = puppet


func _slot_tile(team: int, slot: int) -> Vector2i:
	var blue := [Vector2i(5, 58), Vector2i(3, 58), Vector2i(7, 58), Vector2i(5, 56), Vector2i(1, 58)]
	var red := [Vector2i(58, 5), Vector2i(60, 5), Vector2i(56, 5), Vector2i(58, 7), Vector2i(62, 5)]
	var arr: Array = blue if team == Global.Team.BLUE else red
	return arr[clampi(slot, 0, arr.size() - 1)]


func _spawn_player(tile: Vector2i, team: int = Global.Team.BLUE, role: int = -1, uid: String = "") -> void:
	if role < 0:
		role = player_role
	player = Player.new()
	tank_root.add_child(player)
	player.setup(team, role, true)
	if player.has_method("set_paint"):
		player.set_paint(player_paint)
	player.net_id = uid if uid != "" else "local-player"
	player.global_position = Global.tile_to_world(tile.x, tile.y)
	tank_list.append(player)
	_units_by_id[player.net_id] = player
	camera_rig.set_target(player)
	hud.set_role(role)
	if vision:
		vision.tick(0.0, self)
		_apply_fog_visibility()


func respawn_player(pos: Vector3) -> void:
	if state != 1:
		return
	var tile := Global.world_to_tile(pos)
	_spawn_player(tile, local_team, player_role, Net.user_id if online_mode else "local-player")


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
	if online_mode and t != null and owns_tank(t):
		Net.send_sync([{"id": t.net_id, "alive": false, "hp": 0.0, "x": t.global_position.x, "z": t.global_position.z}])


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
	if combat_fx:
		combat_fx.explosion(pos, radius)
	play_sfx("explode" if radius >= 2.8 else "death", pos)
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
	if combat_fx:
		combat_fx.hit(pos, Color(1.0, 0.9, 0.45))
	play_sfx("steel", pos)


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
	if combat_fx:
		combat_fx.skill_burst(pos, color, radius)


func play_sfx(key: String, pos: Vector3, volume_db: float = 0.0) -> void:
	if audio_fx:
		audio_fx.play_at(key, pos, volume_db)


func spawn_muzzle(pos: Vector3, dir: Vector3, team: int, heavy: bool = false) -> void:
	var color := Color(1.0, 0.9, 0.4) if team == Global.Team.BLUE else Color(1.0, 0.45, 0.28)
	if combat_fx:
		combat_fx.muzzle(pos, dir, color)
	play_sfx("fire_heavy" if heavy else "fire", pos, 1.0 if heavy else 0.0)


func spawn_hit(pos: Vector3, heavy: bool = false, ice: bool = false) -> void:
	var color := Color(0.55, 0.85, 1.0) if ice else Color(1.0, 0.72, 0.28)
	if combat_fx:
		combat_fx.hit(pos, color, heavy)
	play_sfx("ice" if ice else ("hit_heavy" if heavy else "hit"), pos)


func spawn_brick_hit(pos: Vector3) -> void:
	if combat_fx:
		combat_fx.debris(pos, Color(0.62, 0.4, 0.24))
	play_sfx("brick", pos, 0.0)


func spawn_skill_fx(kind: String, pos: Vector3, color: Color) -> void:
	if combat_fx:
		combat_fx.skill_burst(pos, color, 2.2)
	play_sfx(kind, pos)


func is_world_visible(pos: Vector3) -> bool:
	if vision == null or state != 1:
		return true
	return vision.is_visible_world(pos)


func _apply_fog_visibility() -> void:
	if vision == null or state != 1:
		return
	for tank in tank_list:
		if not is_instance_valid(tank):
			continue
		if tank.team == local_team:
			tank.visible = true
		else:
			tank.visible = vision.is_visible_world(tank.global_position)
	var enemy_base: Base = get_base(Global.enemy_team(local_team))
	if enemy_base != null and is_instance_valid(enemy_base):
		enemy_base.visible = vision.is_visible_world(enemy_base.global_position)
	var ally_base: Base = get_base(local_team)
	if ally_base != null and is_instance_valid(ally_base):
		ally_base.visible = true
	if bullet_root:
		for b in bullet_root.get_children():
			if not is_instance_valid(b):
				continue
			if b.team == local_team:
				b.visible = true
			else:
				b.visible = vision.is_visible_world(b.global_position)


func spawn_damage_text(pos: Vector3, value: int, team: int) -> void:
	if team != local_team and not is_world_visible(pos):
		return
	if hud:
		hud.add_damage_text(pos, value, team, camera_rig)


func show_move_marker(point: Vector3) -> void:
	if move_marker and is_instance_valid(move_marker):
		move_marker.queue_free()
	move_marker = Node3D.new()
	move_marker.position = Global.with_terrain_height(point) + Vector3(0, 0.08, 0)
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
	show_select_marker(target, true)


func show_select_marker(target: Node, hostile: bool = true) -> void:
	if attack_marker and is_instance_valid(attack_marker):
		attack_marker.queue_free()
		attack_marker = null
	if target == null or not is_instance_valid(target):
		return
	attack_marker = Node3D.new()
	fx_root.add_child(attack_marker)
	var col := Color(1.0, 0.32, 0.22) if hostile else Color(0.35, 0.95, 0.55)
	var emit := Color(1.0, 0.18, 0.12) if hostile else Color(0.2, 0.9, 0.4)
	var is_base := target is Base
	var inner := 2.85 if is_base else 1.18
	var outer := 3.18 if is_base else 1.42
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = inner
	torus.outer_radius = outer
	mi.mesh = torus
	mi.rotation.x = PI / 2.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission = emit
	mat.emission_energy = 3.2
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	attack_marker.add_child(mi)
	var ring2 := MeshInstance3D.new()
	var torus2 := TorusMesh.new()
	torus2.inner_radius = outer + 0.12
	torus2.outer_radius = outer + 0.22
	ring2.mesh = torus2
	ring2.rotation.x = PI / 2.0
	ring2.position.y = 0.04
	var mat2 := StandardMaterial3D.new()
	mat2.albedo_color = col
	mat2.emission = emit
	mat2.emission_energy = 1.1
	ring2.material_override = mat2
	attack_marker.add_child(ring2)
	var bracket_r := outer + 0.38
	for i in range(4):
		var ang := float(i) * TAU / 4.0 + PI / 4.0
		var bracket := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.42 if is_base else 0.28, 0.08, 0.12)
		bracket.mesh = box
		bracket.position = Vector3(cos(ang) * bracket_r, 0.08, sin(ang) * bracket_r)
		bracket.rotation.y = -ang
		bracket.material_override = mat
		attack_marker.add_child(bracket)
	var beam := MeshInstance3D.new()
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.055
	beam_mesh.bottom_radius = 0.11
	beam_mesh.height = 3.2 if is_base else 1.9
	beam.mesh = beam_mesh
	beam.position.y = beam_mesh.height * 0.5 + 0.2
	var beam_mat := StandardMaterial3D.new()
	beam_mat.albedo_color = Color(col.r, col.g, col.b, 0.35)
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.emission = emit
	beam_mat.emission_energy = 2.0
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam.material_override = beam_mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	attack_marker.add_child(beam)
	var tracker := ProcessNode.new()
	tracker.setup(func(d: float) -> void:
		if not is_instance_valid(target) or not is_instance_valid(attack_marker):
			if is_instance_valid(attack_marker):
				attack_marker.queue_free()
			attack_marker = null
			return
		if target.get("alive") == false:
			attack_marker.queue_free()
			attack_marker = null
			return
		attack_marker.global_position = target.global_position + Vector3(0, 0.12, 0)
		attack_marker.rotate_y(d * 1.8)
	)
	attack_marker.add_child(tracker)


func delay_call(delay: float, callback: Callable) -> void:
	var t := get_tree().create_timer(delay)
	t.timeout.connect(callback)


# ---------------------------------------------------------------- 事件
func _on_player_killed() -> void:
	player = null
	var base_tile: Vector2i = Global.BLUE_BASE_TILE if local_team == Global.Team.BLUE else Global.RED_BASE_TILE
	respawn_point = Global.tile_to_world(base_tile.x + (2 if local_team == Global.Team.BLUE else -2), base_tile.y + (-2 if local_team == Global.Team.BLUE else 2))
	respawn_left = RESPAWN_TIME
	if hud:
		hud.set_player_dead(respawn_left)
		hud.show_message("坦克被摧毁，%d秒后复活" % int(RESPAWN_TIME), 2.5)


func _on_base_destroyed(team: int) -> void:
	if state != 1:
		return
	var winner := Global.enemy_team(team)
	Global.game_over.emit(winner)


func _on_game_over(winner: int) -> void:
	state = 2
	respawn_left = -1.0
	var text := "胜利！敌方基地已摧毁" if winner == local_team else "失败！我方基地被摧毁"
	hud.show_message(text, 6.0)
	hud.show_result(winner == local_team)
	if online_mode:
		Net.send({"type": "match_over"})


func _process(delta: float) -> void:
	if nature:
		nature.tick(delta)
	if state != 1:
		return
	elapsed += delta
	if vision:
		vision.tick(delta, self)
		_apply_fog_visibility()
	if online_mode:
		_sync_timer -= delta
		if _sync_timer <= 0.0:
			_sync_timer = 0.07
			_send_owned_sync()
	creep_timer -= delta
	if creep_timer <= 0.0:
		creep_timer = 16.0
		_spawn_creep_wave()
	if respawn_left >= 0.0:
		respawn_left = maxf(0.0, respawn_left - delta)
		if hud:
			hud.set_player_dead(respawn_left)
			hud.set_gold(gold)
		if respawn_left <= 0.0:
			respawn_left = -1.0
			if state == 1:
				respawn_player(respawn_point)
			if hud:
				hud.clear_player_dead()
	elif player and is_instance_valid(player):
		hud.set_combat_info(player)
		hud.set_gold(gold)


func _unhandled_input(event: InputEvent) -> void:
	if state != 1:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_B:
				if hud:
					hud.toggle_shop()
			KEY_SPACE:
				if camera_rig:
					camera_rig.focus_player()
				get_viewport().set_input_as_handled()
			KEY_F9:
				if hud:
					hud.toggle_map_info()
			KEY_F10:
				if hud:
					hud.toggle_menu()
			KEY_F11:
				if hud:
					hud.toggle_allies()
			KEY_F12:
				if hud:
					hud.toggle_intel()


func reward_player_hit(target: Node, damage: float) -> void:
	var rate := 1.15
	if target != null and target.get("is_creep"):
		rate = 0.45
	_add_gold(int(round(damage * rate)))


func reward_player_base_hit(damage: float) -> void:
	_add_gold(int(round(damage * 0.25)))


func reward_player_kill(target: Node) -> void:
	if target != null and target.get("is_creep"):
		_add_gold(28)
	else:
		_add_gold(140)


func _add_gold(amount: int) -> void:
	if amount <= 0:
		return
	gold += amount
	if hud:
		hud.set_gold(gold)


func buy_item(item_id: String) -> void:
	if player == null or not is_instance_valid(player) or not player.alive:
		if hud:
			hud.show_message("坦克存活时才能购买", 1.2)
		return
	if not SHOP.has(item_id):
		return
	var item: Dictionary = SHOP[item_id]
	var cost := int(item.cost)
	if gold < cost:
		if hud:
			hud.show_message("金钱不足", 1.2)
		return
	gold -= cost
	match item_id:
		"armor":
			player.max_hp += 80.0
			player.hp += 80.0
		"damage":
			player.base_damage += 8.0
		"speed":
			player.base_speed += 0.8
		"range":
			player.base_range += 1.5
		"heal":
			player.heal(150.0)
	if owned_gear.has(item_id):
		owned_gear[item_id] = int(owned_gear[item_id]) + 1
	if hud:
		hud.set_gold(gold)
		hud.set_inventory(owned_gear)
		hud.show_message("已购买 " + str(item.name), 1.2)


func _spawn_creep_wave() -> void:
	if online_mode and not is_host:
		return
	for team in [Global.Team.BLUE, Global.Team.RED]:
		if _alive_creep_count(team) >= 12:
			continue
		for i in range(3):
			_spawn_creep(team, false)


func _alive_creep_count(team: int) -> int:
	var n := 0
	for t in tank_list:
		if is_instance_valid(t) and t.alive and t.get("is_creep") and t.team == team:
			n += 1
	return n


func _spawn_creep(team: int, from_net: bool, forced_id: String = "") -> void:
	creep_seq += 1
	var creep = _Creep.new()
	tank_root.add_child(creep)
	creep.setup_creep(team)
	var uid := forced_id if forced_id != "" else "creep-%d-%d" % [team, creep_seq]
	creep.net_id = uid
	var base_tile: Vector2i = Global.BLUE_BASE_TILE if team == Global.Team.BLUE else Global.RED_BASE_TILE
	var offset := Vector2i(2, -2) if team == Global.Team.BLUE else Vector2i(-2, 2)
	creep.global_position = Global.tile_to_world(base_tile.x + offset.x, base_tile.y + offset.y) + Vector3(randf_range(-1.2, 1.2), 0.0, randf_range(-1.2, 1.2))
	if from_net or (online_mode and not is_host):
		creep.puppet = true
	tank_list.append(creep)
	_units_by_id[uid] = creep
	if online_mode and is_host and not from_net:
		Net.send_event({"kind": "creep", "id": uid, "team": team, "x": creep.global_position.x, "z": creep.global_position.z})


func _spawn_creep_from_net(payload: Dictionary) -> void:
	var uid := str(payload.get("id", ""))
	if uid == "" or _units_by_id.has(uid):
		return
	_spawn_creep(int(payload.get("team", 0)), true, uid)
	var node = _units_by_id.get(uid, null)
	if node:
		var snap_pos := Vector3(float(payload.get("x", 0.0)), 0.0, float(payload.get("z", 0.0)))
		node.global_position = Global.with_terrain_height(snap_pos)
		node.net_target = node.global_position


func resume_online_battle(payload: Dictionary) -> void:
	if lobby:
		lobby.visible = false
	if state != 1:
		start_online_battle(payload)
	else:
		is_host = str(payload.get("host_id", "")) == Net.user_id
		local_team = int(payload.get("team", local_team))
	_on_snapshot(payload.get("tanks", []))
	if audio_bgm:
		audio_bgm.play_battle()
	if hud:
		hud.show_message("已重新连接战场", 2.0)


func _on_host_changed(host_id: String) -> void:
	if not online_mode or state != 1:
		return
	var became := host_id == Net.user_id
	is_host = became
	for t in tank_list:
		if not is_instance_valid(t) or t == player:
			continue
		if t is Enemy or t.get("is_creep"):
			t.puppet = not became
	if became and hud:
		hud.show_message("你已成为主机，接管 AI 与兵线", 2.0)


func _on_connection_changed(ok: bool) -> void:
	if hud == null:
		return
	if ok:
		hud.show_message("已重新连接服务器", 1.5)
	elif online_mode or Net.token != "":
		hud.show_message("连接断开，正在重连...", 2.0)


func owns_tank(t: Node) -> bool:
	if t == null or not is_instance_valid(t):
		return false
	if not online_mode:
		return true
	if t == player:
		return true
	return is_host and (t is Enemy or t.get("is_creep"))


func notify_local_fire(tank: Node, pos: Vector3, dir: Vector3, damage: float, speed: float, pierce: int, freeze: bool) -> void:
	if not online_mode or not owns_tank(tank):
		return
	Net.send_event({
		"kind": "fire",
		"id": tank.net_id,
		"x": pos.x, "y": pos.y, "z": pos.z,
		"dx": dir.x, "dy": dir.y, "dz": dir.z,
		"team": tank.team,
		"damage": damage,
		"speed": speed,
		"pierce": pierce,
		"freeze": freeze,
	})


func notify_brick(c: int, r: int) -> void:
	if not online_mode:
		return
	Net.send_event({"kind": "brick", "c": c, "r": r, "mask": Global.brick_mask[c][r]})


func notify_base_hp(team: int, hp: float) -> void:
	if not online_mode:
		return
	Net.send_event({"kind": "base", "team": team, "hp": hp})


func _send_owned_sync() -> void:
	var tanks: Array = []
	for t in tank_list:
		if not is_instance_valid(t) or not owns_tank(t):
			continue
		tanks.append({
			"id": t.net_id,
			"x": t.global_position.x,
			"z": t.global_position.z,
			"yaw": t.rotation.y,
			"hp": t.hp,
			"alive": t.alive,
			"team": t.team,
			"role": t.role,
		})
	if player == null:
		tanks.append({"id": Net.user_id, "alive": false, "hp": 0.0})
	Net.send_sync(tanks)


func _on_snapshot(tanks: Array) -> void:
	if not online_mode or state != 1:
		return
	for item in tanks:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var uid := str(item.get("id", ""))
		if uid == "" or (player and uid == player.net_id):
			continue
		if owns_tank(_units_by_id.get(uid, null)):
			continue
		var node = _units_by_id.get(uid, null)
		if (node == null or not is_instance_valid(node)) and uid.begins_with("creep-"):
			_spawn_creep(int(item.get("team", 0)), true, uid)
			node = _units_by_id.get(uid, null)
		if node == null or not is_instance_valid(node):
			continue
		if not bool(item.get("alive", true)):
			if node.alive:
				node.die()
			continue
		node.puppet = true
		node.hp = float(item.get("hp", node.hp))
		node.net_target = Vector3(float(item.get("x", node.global_position.x)), 0.0, float(item.get("z", node.global_position.z)))


func _on_net_event(payload: Dictionary) -> void:
	if not online_mode or state != 1:
		return
	var kind := str(payload.get("kind", ""))
	if kind == "fire":
		var b := Bullet.new()
		bullet_root.add_child(b)
		var pos := Vector3(float(payload.get("x", 0.0)), float(payload.get("y", 0.62)), float(payload.get("z", 0.0)))
		var dir := Vector3(float(payload.get("dx", 0.0)), float(payload.get("dy", 0.0)), float(payload.get("dz", 1.0)))
		b.setup(pos, dir, int(payload.get("team", 0)), float(payload.get("damage", 10.0)), float(payload.get("speed", 18.0)), int(payload.get("pierce", 0)), bool(payload.get("freeze", false)), null)
		b.deals_damage = false
		spawn_muzzle(pos, dir, int(payload.get("team", 0)), float(payload.get("damage", 10.0)) >= 36.0)
	elif kind == "brick":
		var c := int(payload.get("c", 0))
		var r := int(payload.get("r", 0))
		if Global.in_bounds(c, r):
			Global.brick_mask[c][r] = int(payload.get("mask", 0))
			Pathfinder.refresh_cell(c, r)
			update_brick_visual(c, r)
	elif kind == "base":
		var team := int(payload.get("team", 0))
		var base: Base = get_base(team)
		if base:
			base.hp = float(payload.get("hp", base.hp))
			if base.hp <= 0.0 and base.alive:
				base.destroy()
	elif kind == "hit":
		var uid := str(payload.get("target", ""))
		var node = _units_by_id.get(uid, null)
		if node != null and is_instance_valid(node) and owns_tank(node) and node.alive:
			node.take_damage(float(payload.get("damage", 0.0)), int(payload.get("from_team", 1)))
	elif kind == "creep":
		_spawn_creep_from_net(payload)
