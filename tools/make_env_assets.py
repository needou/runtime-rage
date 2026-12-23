# Generate battlefield environment meshes in Blender and export GLB for Godot.
# blender --background --python tools/make_env_assets.py

import math
import os
import random

import bpy
from mathutils import Euler, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
OUT_DIR = os.path.join(ROOT, "models", "env")
BLEND_DIR = os.path.join(ROOT, "blend")


def reset_scene() -> None:
	bpy.ops.wm.read_factory_settings(use_empty=True)
	scene = bpy.context.scene
	scene.unit_settings.system = "METRIC"
	scene.unit_settings.scale_length = 1.0


def link(obj) -> None:
	bpy.context.scene.collection.objects.link(obj)
	bpy.context.view_layer.objects.active = obj
	obj.select_set(True)


def shade_smooth(obj) -> None:
	mesh = obj.data
	for poly in mesh.polygons:
		poly.use_smooth = True


def new_mesh_obj(name: str, mesh) -> bpy.types.Object:
	obj = bpy.data.objects.new(name, mesh)
	link(obj)
	return obj


def apply_mods(obj) -> None:
	bpy.context.view_layer.objects.active = obj
	obj.select_set(True)
	for mod in list(obj.modifiers):
		bpy.ops.object.modifier_apply(modifier=mod.name)


def join_selected(name: str):
	bpy.ops.object.join()
	obj = bpy.context.view_layer.objects.active
	obj.name = name
	# Bake object transform into vertices so Godot MultiMesh can use the mesh at identity.
	bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
	return obj


def select_only(objs) -> None:
	bpy.ops.object.select_all(action="DESELECT")
	for obj in objs:
		obj.select_set(True)
	if objs:
		bpy.context.view_layer.objects.active = objs[0]


def export_glb(path: str) -> None:
	os.makedirs(os.path.dirname(path), exist_ok=True)
	bpy.ops.export_scene.gltf(
		filepath=path,
		export_format="GLB",
		export_apply=True,
		export_texcoords=True,
		export_normals=True,
		export_materials="NONE",
		export_cameras=False,
		export_lights=False,
	)


def save_blend(path: str) -> None:
	os.makedirs(os.path.dirname(path), exist_ok=True)
	bpy.ops.wm.save_as_mainfile(filepath=path)


def add_cylinder(name, radius, depth, location, rotation=(0, 0, 0), verts=12):
	bpy.ops.mesh.primitive_cylinder_add(
		vertices=verts,
		radius=radius,
		depth=depth,
		location=location,
		rotation=rotation,
	)
	obj = bpy.context.view_layer.objects.active
	obj.name = name
	shade_smooth(obj)
	return obj


def add_cone(name, r1, r2, depth, location, rotation=(0, 0, 0), verts=10):
	bpy.ops.mesh.primitive_cone_add(
		vertices=verts,
		radius1=r1,
		radius2=r2,
		depth=depth,
		location=location,
		rotation=rotation,
	)
	obj = bpy.context.view_layer.objects.active
	obj.name = name
	shade_smooth(obj)
	return obj


def add_card(name, size, location, rotation, atlas_index=0):
	bpy.ops.mesh.primitive_plane_add(size=1.0, location=location, rotation=rotation)
	obj = bpy.context.view_layer.objects.active
	obj.name = name
	obj.scale = (size[0], size[1], 1.0)
	bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
	# leaves/pine textures are 2x2 atlases; each card uses one cluster.
	u0 = 0.0 if (atlas_index % 2) == 0 else 0.5
	v0 = 0.5 if atlas_index < 2 else 0.0
	uvs = [(u0, v0), (u0 + 0.5, v0), (u0 + 0.5, v0 + 0.5), (u0, v0 + 0.5)]
	mesh = obj.data
	uv_layer = mesh.uv_layers.active.data
	for i, uv in enumerate(uvs):
		uv_layer[i].uv = uv
	return obj


def make_brick() -> None:
	reset_scene()
	bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 0))
	obj = bpy.context.view_layer.objects.active
	obj.name = "BrickQuadrant"
	obj.scale = (0.94, 0.94, 0.78)
	bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
	bev = obj.modifiers.new("Bevel", "BEVEL")
	bev.width = 0.035
	bev.segments = 3
	bev.limit_method = "ANGLE"
	apply_mods(obj)
	shade_smooth(obj)
	bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
	# Keep origin at center, matching previous BoxMesh placement.
	export_glb(os.path.join(OUT_DIR, "brick_quadrant.glb"))
	save_blend(os.path.join(BLEND_DIR, "brick_quadrant.blend"))


def make_steel() -> None:
	reset_scene()
	bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 0))
	obj = bpy.context.view_layer.objects.active
	obj.name = "SteelBlock"
	obj.scale = (1.9, 1.9, 1.5)
	bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
	bev = obj.modifiers.new("Bevel", "BEVEL")
	bev.width = 0.045
	bev.segments = 2
	apply_mods(obj)

	# Recessed panel lines via inset side plates.
	plates = [obj]
	offsets = [
		((0.0, 0.96, 0.0), (1.55, 0.04, 1.15)),
		((0.0, -0.96, 0.0), (1.55, 0.04, 1.15)),
		((0.96, 0.0, 0.0), (0.04, 1.55, 1.15)),
		((-0.96, 0.0, 0.0), (0.04, 1.55, 1.15)),
	]
	for i, (loc, scl) in enumerate(offsets):
		bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
		p = bpy.context.view_layer.objects.active
		p.name = "Plate%d" % i
		p.scale = scl
		bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
		plates.append(p)
	select_only(plates)
	join_selected("SteelBlock")
	shade_smooth(bpy.context.view_layer.objects.active)
	export_glb(os.path.join(OUT_DIR, "steel_block.glb"))
	save_blend(os.path.join(BLEND_DIR, "steel_block.blend"))


def make_broadleaf() -> None:
	rng = random.Random(21)
	reset_scene()
	parts = []
	trunk = add_cone("Trunk", 0.20, 0.09, 1.42, (0, 0, 0.71), verts=14)
	parts.append(trunk)
	root = add_cylinder("Root", 0.28, 0.18, (0, 0, 0.09), verts=12)
	parts.append(root)
	for i in range(5):
		ang = math.radians(i * 72.0 + 12.0)
		tilt = math.radians(48.0)
		loc = (math.cos(ang) * 0.18, math.sin(ang) * 0.18, 1.12)
		branch = add_cylinder(
			"Branch%d" % i,
			0.035,
			0.78,
			loc,
			rotation=(tilt, 0.0, ang),
			verts=8,
		)
		parts.append(branch)
	select_only(parts)
	join_selected("BroadleafTrunk")
	export_glb(os.path.join(OUT_DIR, "tree_broadleaf_trunk.glb"))

	reset_scene()
	cards = []
	specs = [
		((0.00, 0.00, 1.92), (1.75, 1.55), (math.radians(78), 0, 0)),
		((0.00, 0.00, 1.92), (1.75, 1.55), (math.radians(78), 0, math.radians(90))),
		((0.16, 0.10, 1.70), (1.35, 1.22), (math.radians(62), math.radians(12), math.radians(35))),
		((-0.14, -0.08, 1.76), (1.32, 1.18), (math.radians(100), math.radians(-10), math.radians(125))),
		((0.04, 0.02, 2.28), (1.18, 1.05), (math.radians(70), 0, math.radians(50))),
		((-0.06, 0.10, 2.16), (1.12, 1.00), (math.radians(88), 0, math.radians(145))),
		((0.22, -0.16, 1.56), (1.05, 0.95), (math.radians(55), math.radians(18), math.radians(10))),
		((-0.20, 0.14, 1.60), (1.02, 0.92), (math.radians(110), math.radians(-16), math.radians(80))),
		((0.10, 0.18, 1.84), (1.20, 1.08), (math.radians(74), 0, math.radians(200))),
		((-0.12, -0.18, 2.02), (1.16, 1.04), (math.radians(96), 0, math.radians(250))),
		((0.08, -0.20, 1.88), (1.28, 1.12), (math.radians(68), math.radians(8), math.radians(300))),
		((-0.18, 0.06, 2.10), (1.22, 1.08), (math.radians(104), math.radians(-6), math.radians(330))),
		((0.20, 0.04, 1.64), (1.10, 0.98), (math.radians(50), math.radians(14), math.radians(18))),
		((-0.06, -0.08, 2.36), (1.00, 0.90), (math.radians(80), 0, math.radians(70))),
	]
	for i, (loc, size, rot) in enumerate(specs):
		# jitter a little so crowns are less identical after MultiMesh rotation
		jl = (loc[0] + rng.uniform(-0.03, 0.03), loc[1] + rng.uniform(-0.03, 0.03), loc[2])
		cards.append(add_card("Leaf%d" % i, size, jl, rot, atlas_index=i % 4))
	select_only(cards)
	join_selected("BroadleafFoliage")
	export_glb(os.path.join(OUT_DIR, "tree_broadleaf_foliage.glb"))
	save_blend(os.path.join(BLEND_DIR, "tree_broadleaf.blend"))


def make_conifer() -> None:
	reset_scene()
	parts = []
	parts.append(add_cone("Trunk", 0.16, 0.05, 1.90, (0, 0, 0.95), verts=12))
	parts.append(add_cylinder("Root", 0.20, 0.14, (0, 0, 0.07), verts=10))
	select_only(parts)
	join_selected("ConiferTrunk")
	export_glb(os.path.join(OUT_DIR, "tree_conifer_trunk.glb"))

	reset_scene()
	cards = []
	layers = [
		(1.08, 1.55, 1.18),
		(1.48, 1.30, 1.02),
		(1.86, 1.02, 0.90),
		(2.22, 0.74, 0.74),
		(2.52, 0.44, 0.54),
	]
	idx = 0
	for y, w, h in layers:
		for k in range(4):
			yaw = math.radians(k * 45.0)
			cards.append(
				add_card(
					"Needle%d" % idx,
					(w, h),
					(0.0, 0.0, y),
					(math.radians(82), 0.0, yaw),
					atlas_index=idx % 4,
				)
			)
			idx += 1
	select_only(cards)
	join_selected("ConiferFoliage")
	export_glb(os.path.join(OUT_DIR, "tree_conifer_foliage.glb"))
	save_blend(os.path.join(BLEND_DIR, "tree_conifer.blend"))


def main() -> None:
	os.makedirs(OUT_DIR, exist_ok=True)
	os.makedirs(BLEND_DIR, exist_ok=True)
	make_brick()
	make_steel()
	make_broadleaf()
	make_conifer()
	print("Exported environment GLBs to", OUT_DIR)


if __name__ == "__main__":
	main()
