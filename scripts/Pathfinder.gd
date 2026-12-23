class_name Pathfinder
extends RefCounted
## 基于地图格子的寻路，供点击移动与追击使用。
## 使用引擎内置 AStarGrid2D（C++），避免 GDScript 手写 A* 在 64×64 地图上每次几十毫秒。

static var _grid: AStarGrid2D = null
static var _dirty: bool = true


static func mark_dirty() -> void:
	_dirty = true


static func refresh_cell(col: int, row: int) -> void:
	if _grid == null or _dirty:
		return
	if Global.in_bounds(col, row):
		_grid.set_point_solid(Vector2i(col, row), Global.blocks_tank(col, row))


static func _ensure_grid() -> void:
	if _grid != null and not _dirty:
		return
	_grid = AStarGrid2D.new()
	_grid.region = Rect2i(0, 0, Global.MAP_COLS, Global.MAP_ROWS)
	_grid.cell_size = Vector2.ONE
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	for c in range(Global.MAP_COLS):
		for r in range(Global.MAP_ROWS):
			if Global.blocks_tank(c, r):
				_grid.set_point_solid(Vector2i(c, r), true)
	_dirty = false


static func find_path(from: Vector2i, to: Vector2i) -> Array:
	return _find_path_impl(from, to)


static func _find_path_impl(from: Vector2i, to: Vector2i) -> Array:
	if not Global.in_bounds(to.x, to.y) or Global.blocks_tank(to.x, to.y):
		to = _nearest_walkable(to)
	if from == to:
		return []
	if not Global.in_bounds(from.x, from.y):
		return []

	_ensure_grid()

	# 坦克可能短暂叠在障碍格上，寻路时临时放开起点
	var from_was_solid := _grid.is_point_solid(from)
	if from_was_solid:
		_grid.set_point_solid(from, false)

	var ids: Array[Vector2i] = _grid.get_id_path(from, to)

	if from_was_solid:
		_grid.set_point_solid(from, Global.blocks_tank(from.x, from.y))

	var path: Array = []
	for id in ids:
		path.append(id)
	return path


static func _nearest_walkable(t: Vector2i) -> Vector2i:
	for radius in range(1, 6):
		for dx in range(-radius, radius + 1):
			for dy in range(-radius, radius + 1):
				var c := t.x + dx
				var r := t.y + dy
				if Global.in_bounds(c, r) and not Global.blocks_tank(c, r):
					return Vector2i(c, r)
	return t
