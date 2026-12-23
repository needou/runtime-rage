class_name Powerup
extends Node3D
## 掉落道具：旋转漂浮的发光图标，玩家触碰后触发效果。

enum Kind { STAR, GRENADE, SHOVEL, TANK, TIMER, HELMET }

var kind: int = Kind.STAR
var life: float = 14.0
var _t := 0.0


func setup(k: int) -> void:
	kind = k
	_build_visual()


func _build_visual() -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.62, 0.62, 0.12)
	mi.mesh = box
	var mat := StandardMaterial3D.new()
	var c := _color()
	mat.albedo_color = c
	mat.emission = c
	mat.emission_energy = 1.4
	mi.material_override = mat
	add_child(mi)

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.42
	torus.outer_radius = 0.5
	ring.mesh = torus
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(1, 1, 1, 0.8)
	rm.emission = c
	rm.emission_energy = 0.8
	ring.material_override = rm
	add_child(ring)


func _color() -> Color:
	match kind:
		Kind.STAR: return Color(1.0, 0.85, 0.2)
		Kind.GRENADE: return Color(1.0, 0.3, 0.2)
		Kind.SHOVEL: return Color(0.5, 0.75, 1.0)
		Kind.TANK: return Color(0.3, 1.0, 0.4)
		Kind.TIMER: return Color(0.9, 0.5, 1.0)
		Kind.HELMET: return Color(0.4, 0.9, 1.0)
	return Color(1, 1, 1)


func _process(delta: float) -> void:
	_t += delta
	life -= delta
	rotate_y(delta * 2.0)
	position.y = 0.85 + sin(_t * 4.0) * 0.18
	if life <= 0.0:
		queue_free()
		return

	if Global.game and Global.game.player and is_instance_valid(Global.game.player):
		var p: Node3D = Global.game.player
		if (p.global_position - global_position).length() < 1.1:
			Global.powerup_collected.emit(kind)
			if Global.game:
				Global.game.spawn_spark(global_position)
			queue_free()
