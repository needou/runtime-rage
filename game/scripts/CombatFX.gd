class_name CombatFX
extends Node
## 打击与技能粒子：集中爆发，短寿命，避免拖垮帧率。

var fx_root: Node3D


func setup(root: Node3D) -> void:
	fx_root = root


func muzzle(pos: Vector3, dir: Vector3, color: Color) -> void:
	_flash(pos, color, 0.28, 0.12)
	_burst(pos, dir, color, 10, 7.0, 0.18, 18.0, 0.07)


func hit(pos: Vector3, color: Color, heavy: bool = false) -> void:
	_flash(pos, color, 0.42 if heavy else 0.28, 0.14)
	_burst(pos, Vector3.UP, color, 18 if heavy else 12, 5.5 if heavy else 3.8, 0.28, 70.0, 0.08)


func explosion(pos: Vector3, radius: float, color: Color = Color(1.0, 0.55, 0.15)) -> void:
	_flash(pos, color, clampf(radius * 0.22, 0.4, 1.1), 0.2)
	_burst(pos, Vector3.UP, color, 26, 4.0 + radius, 0.42, 180.0, 0.11)
	_burst(pos, Vector3.UP, Color(0.35, 0.32, 0.28), 12, 2.4 + radius * 0.4, 0.55, 180.0, 0.09)


func skill_burst(pos: Vector3, color: Color, radius: float = 2.0) -> void:
	_flash(pos + Vector3(0, 0.4, 0), color, 0.5, 0.22)
	_burst(pos + Vector3(0, 0.3, 0), Vector3.UP, color, 20, 2.6 + radius * 0.35, 0.4, 180.0, 0.09)


func debris(pos: Vector3, color: Color) -> void:
	_burst(pos, Vector3.UP, color, 10, 3.2, 0.32, 80.0, 0.07)


func _flash(pos: Vector3, color: Color, size: float, life: float) -> void:
	if fx_root == null:
		return
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.18
	mesh.height = 0.36
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, 0.9)
	mat.emission = color
	mat.emission_energy = 4.0
	mat.transparency = StandardMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	mi.position = pos
	fx_root.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * (size / 0.18), life)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, life)
	tw.tween_callback(mi.queue_free)


func _burst(pos: Vector3, dir: Vector3, color: Color, amount: int, speed: float, life: float, spread: float, scale: float) -> void:
	if fx_root == null:
		return
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = amount
	p.lifetime = life
	p.direction = dir.normalized() if dir.length() > 0.01 else Vector3.UP
	p.spread = spread
	p.initial_velocity_min = speed * 0.45
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -6.0, 0)
	p.scale_amount_min = scale * 0.6
	p.scale_amount_max = scale
	p.color = color
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	p.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission = color
	mat.emission_energy = 2.8
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	p.mesh.surface_set_material(0, mat)
	fx_root.add_child(p)
	p.global_position = pos
	p.emitting = true
	var timer := get_tree().create_timer(life + 0.15)
	timer.timeout.connect(p.queue_free)
