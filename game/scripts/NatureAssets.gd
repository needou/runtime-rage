class_name NatureAssets
extends RefCounted
## 战场写实资产：PBR 地面/砖/钢/冰/树皮，叶片卡片树冠，以及流动水面。
## 树仍拆成 trunk / foliage，供 MultiMesh 批量渲染。

const TEX_DIR := "res://textures/"

var bark_mat: StandardMaterial3D
var leaves_mat: StandardMaterial3D
var pine_mat: StandardMaterial3D
var riverbed_mat: StandardMaterial3D
var bank_mat: StandardMaterial3D
var water_mat: ShaderMaterial
var ground_mat: ShaderMaterial
var brick_mat: StandardMaterial3D
var steel_mat: StandardMaterial3D
var ice_mat: StandardMaterial3D
var brick_quadrant_mesh: Mesh
var steel_mesh: Mesh

var broadleaf_trunk: Mesh
var broadleaf_foliage: Mesh
var conifer_trunk: Mesh
var conifer_foliage: Mesh

var _water_time: float = 0.0

const GROUND_SHADER := """
shader_type spatial;
uniform sampler2D grass_albedo : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D grass_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D grass_rough : repeat_enable, filter_linear_mipmap;
uniform sampler2D dirt_albedo : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D dirt_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D dirt_rough : repeat_enable, filter_linear_mipmap;
uniform vec3 blue_base = vec3(-57.0, 0.0, 57.0);
uniform vec3 red_base = vec3(57.0, 0.0, -57.0);
uniform float blue_peak = 2.55;
uniform float red_peak = 2.85;
varying vec3 world_pos;
varying vec3 slope_n;

float hill_h(vec2 p, vec2 c, float peak) {
	float d = distance(p, c);
	if (d <= 6.8) {
		return peak;
	}
	if (d >= 12.6) {
		return 0.0;
	}
	float t = (d - 6.8) / 5.8;
	t = t * t * (3.0 - 2.0 * t);
	return peak * (1.0 - t);
}

float highland(vec2 p) {
	return max(hill_h(p, blue_base.xz, blue_peak), hill_h(p, red_base.xz, red_peak));
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = highland(world_pos.xz);
	VERTEX.y += h;
	world_pos.y += h;
	float e = 0.45;
	float h_l = highland(world_pos.xz + vec2(-e, 0.0));
	float h_r = highland(world_pos.xz + vec2(e, 0.0));
	float h_d = highland(world_pos.xz + vec2(0.0, -e));
	float h_u = highland(world_pos.xz + vec2(0.0, e));
	slope_n = normalize(vec3(h_l - h_r, 2.0 * e, h_d - h_u));
}

void fragment() {
	vec2 uv = world_pos.xz * 0.28;
	// 两基地对角大路：世界坐标满足 x+z ≈ 0
	float path = 1.0 - smoothstep(5.5, 12.0, abs(world_pos.x + world_pos.z));
	float blotch = texture(dirt_rough, world_pos.xz * 0.07).r;
	path = clamp(path + (blotch - 0.5) * 0.18, 0.0, 1.0);
	vec3 grass_c = texture(grass_albedo, uv).rgb;
	vec3 dirt_c = texture(dirt_albedo, uv * 1.15).rgb;
	ALBEDO = mix(grass_c, dirt_c, path);
	float hill = highland(world_pos.xz);
	float hill_mask = smoothstep(0.02, 0.42, hill);
	float slope = 1.0 - clamp(slope_n.y, 0.0, 1.0);
	ALBEDO = mix(ALBEDO, dirt_c * vec3(0.90, 0.84, 0.72), hill_mask * 0.72);
	ALBEDO = mix(ALBEDO, dirt_c * vec3(0.78, 0.70, 0.55), clamp(slope * 2.4, 0.0, 1.0) * 0.55);
	NORMAL = normalize((VIEW_MATRIX * vec4(slope_n, 0.0)).xyz);
	NORMAL_MAP = mix(texture(grass_normal, uv).rgb, texture(dirt_normal, uv * 1.15).rgb, path);
	NORMAL_MAP_DEPTH = 0.55;
	ROUGHNESS = mix(texture(grass_rough, uv).r, texture(dirt_rough, uv * 1.15).r, path);
	METALLIC = 0.0;
	SPECULAR = 0.25;
}
"""

const WATER_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform sampler2D albedo_tex : source_color, repeat_enable;
uniform sampler2D normal_tex : repeat_enable;
uniform float time = 0.0;
uniform vec3 deep_color : source_color = vec3(0.02, 0.12, 0.22);
uniform vec3 shallow_color : source_color = vec3(0.10, 0.32, 0.42);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz * 0.22;
	vec2 uv1 = p + vec2(time * 0.030, time * 0.018);
	vec2 uv2 = p * 1.37 + vec2(-time * 0.022, time * 0.025);
	vec3 c1 = texture(albedo_tex, uv1).rgb;
	vec3 c2 = texture(albedo_tex, uv2).rgb;
	vec3 base = mix(c1, c2, 0.45);
	float w = sin(p.x * 5.0 + time * 1.2) * sin(p.y * 4.2 - time * 0.9) * 0.5 + 0.5;
	base = mix(base, shallow_color, w * 0.18);
	base = mix(deep_color, base, 0.72);
	vec3 n1 = texture(normal_tex, uv1).rgb * 2.0 - 1.0;
	vec3 n2 = texture(normal_tex, uv2).rgb * 2.0 - 1.0;
	vec3 n = normalize(vec3((n1.xy + n2.xy) * 0.55, 1.0));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = base * 1.15;
	ROUGHNESS = 0.08;
	METALLIC = 0.02;
	SPECULAR = 0.7;
	ALPHA = 0.78;
}
"""


func _init() -> void:
	_build_materials()
	_build_tree_meshes()


func _tex(name: String) -> Texture2D:
	return load(TEX_DIR + name)


func _pbr(albedo: String, normal: String, rough: String, metallic: float, uv_scale: float, metal_tex: String = "") -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex(albedo)
	m.normal_enabled = true
	m.normal_texture = _tex(normal)
	m.roughness_texture = _tex(rough)
	m.metallic = metallic
	if metal_tex != "":
		m.metallic_texture = _tex(metal_tex)
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m


func _foliage_mat(tex_name: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex(tex_name)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.38
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.82
	m.metallic = 0.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m


func _build_materials() -> void:
	bark_mat = _pbr("bark_albedo.jpg", "bark_normal.jpg", "bark_rough.jpg", 0.0, 1.0)
	bark_mat.uv1_scale = Vector3(1.0, 2.4, 1.0)

	leaves_mat = _foliage_mat("leaves_card.png")
	pine_mat = _foliage_mat("pine_card.png")

	brick_mat = _pbr("brick_albedo.jpg", "brick_normal.jpg", "brick_rough.jpg", 0.0, 0.55)
	steel_mat = _pbr("steel_albedo.jpg", "steel_normal.jpg", "steel_rough.jpg", 1.0, 1.2, "steel_metal.jpg")
	steel_mat.albedo_color = Color(0.62, 0.66, 0.70)
	steel_mat.roughness = 0.85
	ice_mat = _pbr("ice_albedo.jpg", "ice_normal.jpg", "ice_rough.jpg", 0.0, 1.0)
	ice_mat.roughness = 0.12

	riverbed_mat = _pbr("dirt_albedo.jpg", "dirt_normal.jpg", "dirt_rough.jpg", 0.0, 1.6)
	riverbed_mat.albedo_color = Color(0.72, 0.70, 0.62)
	bank_mat = _pbr("dirt_albedo.jpg", "dirt_normal.jpg", "dirt_rough.jpg", 0.0, 1.4)
	bank_mat.albedo_color = Color(0.78, 0.70, 0.52)

	brick_quadrant_mesh = _load_glb_mesh("res://models/env/brick_quadrant.glb")
	steel_mesh = _load_glb_mesh("res://models/env/steel_block.glb")
	if brick_quadrant_mesh == null:
		var fallback := BoxMesh.new()
		fallback.size = Vector3(0.94, 0.78, 0.94)
		brick_quadrant_mesh = fallback
	if steel_mesh == null:
		var steel_fallback := BoxMesh.new()
		steel_fallback.size = Vector3(1.9, 1.5, 1.9)
		steel_mesh = steel_fallback

	var gshader := Shader.new()
	gshader.code = GROUND_SHADER
	ground_mat = ShaderMaterial.new()
	ground_mat.shader = gshader
	ground_mat.set_shader_parameter("grass_albedo", _tex("grass_albedo.jpg"))
	ground_mat.set_shader_parameter("grass_normal", _tex("grass_normal.jpg"))
	ground_mat.set_shader_parameter("grass_rough", _tex("grass_rough.jpg"))
	ground_mat.set_shader_parameter("dirt_albedo", _tex("dirt_albedo.jpg"))
	ground_mat.set_shader_parameter("dirt_normal", _tex("dirt_normal.jpg"))
	ground_mat.set_shader_parameter("dirt_rough", _tex("dirt_rough.jpg"))
	sync_highland()

	var shader := Shader.new()
	shader.code = WATER_SHADER
	water_mat = ShaderMaterial.new()
	water_mat.shader = shader
	water_mat.set_shader_parameter("albedo_tex", _tex("water.png"))
	water_mat.set_shader_parameter("normal_tex", _tex("water_normal.png"))


func sync_highland() -> void:
	if ground_mat == null:
		return
	ground_mat.set_shader_parameter("blue_base", Global.base_flat_pos(Global.Team.BLUE))
	ground_mat.set_shader_parameter("red_base", Global.base_flat_pos(Global.Team.RED))
	ground_mat.set_shader_parameter("blue_peak", float(Global.highland_height[0]))
	ground_mat.set_shader_parameter("red_peak", float(Global.highland_height[1]))


func tick(delta: float) -> void:
	_water_time += delta
	if water_mat:
		water_mat.set_shader_parameter("time", _water_time)


func _xform(pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> Transform3D:
	var b := Basis()
	b = b.rotated(Vector3.RIGHT, deg_to_rad(rot_deg.x))
	b = b.rotated(Vector3.UP, deg_to_rad(rot_deg.y))
	b = b.rotated(Vector3.FORWARD, deg_to_rad(rot_deg.z))
	return Transform3D(b, pos).scaled(scl)


func _cyl(top_r: float, bot_r: float, h: float, seg: int = 10, rings: int = 2) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bot_r
	m.height = h
	m.radial_segments = seg
	m.rings = rings
	return m


func _add_card(st: SurfaceTool, center: Vector3, size: Vector2, yaw_deg: float, pitch_deg: float) -> void:
	var xf := _xform(center, Vector3(pitch_deg, yaw_deg, 0.0))
	var hw := size.x * 0.5
	var hh := size.y * 0.5
	var pts := [
		xf * Vector3(-hw, -hh, 0.0),
		xf * Vector3(hw, -hh, 0.0),
		xf * Vector3(hw, hh, 0.0),
		xf * Vector3(-hw, hh, 0.0),
	]
	var nrm: Vector3 = (xf.basis * Vector3(0, 0, 1)).normalized()
	var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	var order := [0, 1, 2, 0, 2, 3]
	for idx in order:
		st.set_normal(nrm)
		st.set_uv(uvs[idx])
		st.add_vertex(pts[idx])


func _load_glb_mesh(path: String) -> Mesh:
	if not ResourceLoader.exists(path):
		return null
	var packed: PackedScene = load(path)
	if packed == null:
		return null
	var root: Node = packed.instantiate()
	var mesh := _find_baked_mesh(root, Transform3D.IDENTITY)
	root.free()
	return mesh


func _find_baked_mesh(n: Node, parent_xf: Transform3D) -> Mesh:
	var xf := parent_xf
	if n is Node3D:
		xf = parent_xf * (n as Node3D).transform
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh:
			return _bake_mesh_xf(mi.mesh, xf)
	for c in n.get_children():
		var found := _find_baked_mesh(c, xf)
		if found:
			return found
	return null


func _bake_mesh_xf(src: Mesh, xf: Transform3D) -> Mesh:
	if xf.is_equal_approx(Transform3D.IDENTITY):
		return src
	var st := SurfaceTool.new()
	var out := ArrayMesh.new()
	for s in range(src.get_surface_count()):
		st.clear()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.append_from(src, s, xf)
		st.commit(out)
	return out


func _build_tree_meshes() -> void:
	broadleaf_trunk = _load_glb_mesh("res://models/env/tree_broadleaf_trunk.glb")
	broadleaf_foliage = _load_glb_mesh("res://models/env/tree_broadleaf_foliage.glb")
	conifer_trunk = _load_glb_mesh("res://models/env/tree_conifer_trunk.glb")
	conifer_foliage = _load_glb_mesh("res://models/env/tree_conifer_foliage.glb")
	if broadleaf_trunk == null or broadleaf_foliage == null:
		_build_broadleaf()
	else:
		broadleaf_trunk.surface_set_material(0, bark_mat)
		broadleaf_foliage.surface_set_material(0, leaves_mat)
	if conifer_trunk == null or conifer_foliage == null:
		_build_conifer()
	else:
		conifer_trunk.surface_set_material(0, bark_mat)
		conifer_foliage.surface_set_material(0, pine_mat)


func _build_broadleaf() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(_cyl(0.09, 0.20, 1.38, 10, 4), 0, _xform(Vector3(0, 0.69, 0)))
	st.append_from(_cyl(0.18, 0.28, 0.22, 10, 1), 0, _xform(Vector3(0, 0.11, 0)))
	for i in range(4):
		var ang := i * 90.0 + 18.0
		st.append_from(_cyl(0.025, 0.06, 0.82, 7, 2), 0, _xform(Vector3(0.0, 1.08, 0.0), Vector3(0, ang, 48.0)))
	broadleaf_trunk = st.commit()
	broadleaf_trunk.surface_set_material(0, bark_mat)

	var sf := SurfaceTool.new()
	sf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cards: Array = [
		[Vector3(0.00, 1.95, 0.00), Vector2(1.70, 1.55), 0.0, 8.0],
		[Vector3(0.00, 1.95, 0.00), Vector2(1.70, 1.55), 90.0, 8.0],
		[Vector3(0.18, 1.72, 0.10), Vector2(1.35, 1.25), 35.0, -12.0],
		[Vector3(-0.16, 1.78, -0.08), Vector2(1.30, 1.20), 125.0, 16.0],
		[Vector3(0.05, 2.28, 0.04), Vector2(1.15, 1.05), 55.0, 4.0],
		[Vector3(-0.08, 2.18, 0.12), Vector2(1.10, 1.00), 145.0, -8.0],
		[Vector3(0.22, 1.58, -0.18), Vector2(1.05, 0.95), 10.0, 22.0],
		[Vector3(-0.20, 1.62, 0.16), Vector2(1.00, 0.92), 80.0, -18.0],
	]
	for c in cards:
		_add_card(sf, c[0], c[1], c[2], c[3])
	broadleaf_foliage = sf.commit()
	broadleaf_foliage.surface_set_material(0, leaves_mat)


func _build_conifer() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(_cyl(0.05, 0.16, 1.85, 10, 3), 0, _xform(Vector3(0, 0.92, 0)))
	st.append_from(_cyl(0.14, 0.22, 0.18, 10, 1), 0, _xform(Vector3(0, 0.09, 0)))
	conifer_trunk = st.commit()
	conifer_trunk.surface_set_material(0, bark_mat)

	var sf := SurfaceTool.new()
	sf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var layers: Array = [
		[1.05, 1.55, 1.15],
		[1.48, 1.28, 1.00],
		[1.88, 1.00, 0.88],
		[2.24, 0.72, 0.72],
		[2.52, 0.42, 0.52],
	]
	for layer in layers:
		var y: float = layer[0]
		var w: float = layer[1]
		var h: float = layer[2]
		for k in range(3):
			_add_card(sf, Vector3(0.0, y, 0.0), Vector2(w, h), k * 60.0, 6.0)
	conifer_foliage = sf.commit()
	conifer_foliage.surface_set_material(0, pine_mat)


func build_multimesh_instance(transforms: Array, mesh: Mesh) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	return mi
