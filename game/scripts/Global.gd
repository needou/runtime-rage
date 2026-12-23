extends Node
## 全局常量、地图数据与信号总线。作为 Autoload 单例使用（名称 Global）。

enum Tile { EMPTY, BRICK, STEEL, WATER, TREE, ICE, BASE }
enum Dir { UP, DOWN, LEFT, RIGHT }
enum Team { BLUE, RED }

const TEAM_COLORS := [Color(0.25, 0.6, 1.0), Color(1.0, 0.32, 0.25)]
const TEAM_NAMES := ["蓝队", "红队"]

const TILE_SIZE := 2.0
const MAP_COLS := 64
const MAP_ROWS := 64
const HALF_COLS := 31.5
const HALF_ROWS := 31.5

# 基地在地图上的格子坐标（左下 / 右上，对角布局）
const BLUE_BASE_TILE := Vector2i(3, 60)
const RED_BASE_TILE := Vector2i(60, 3)

signal base_destroyed(team)
signal tank_killed(tank)
signal player_killed
signal game_over(winner)
signal message(text, duration)

var map: Array = []
var brick_mask: Array = []

var game: Node = null
var terrain_root: Node3D = null
var tank_root: Node3D = null
var bullet_root: Node3D = null
var fx_root: Node3D = null


func _ready() -> void:
	init_map()


func init_map() -> void:
	Pathfinder.mark_dirty()
	map.clear()
	brick_mask.clear()
	for c in range(MAP_COLS):
		map.append([])
		brick_mask.append([])
		for r in range(MAP_ROWS):
			map[c].append(Tile.EMPTY)
			brick_mask[c].append(0)


func tile_to_world(col: int, row: int) -> Vector3:
	return Vector3((col - HALF_COLS) * TILE_SIZE, 0.0, (row - HALF_ROWS) * TILE_SIZE)


func world_to_tile(pos: Vector3) -> Vector2i:
	var col := int(round(pos.x / TILE_SIZE + HALF_COLS))
	var row := int(round(pos.z / TILE_SIZE + HALF_ROWS))
	return Vector2i(col, row)


func in_bounds(col: int, row: int) -> bool:
	return col >= 0 and col < MAP_COLS and row >= 0 and row < MAP_ROWS


func get_tile(col: int, row: int) -> int:
	if not in_bounds(col, row):
		return Tile.STEEL
	return map[col][row]


func set_tile(col: int, row: int, t: int) -> void:
	if in_bounds(col, row):
		map[col][row] = t
		if t == Tile.BRICK:
			brick_mask[col][row] = 15
		else:
			brick_mask[col][row] = 0
		Pathfinder.refresh_cell(col, row)


func dir_vec(d: int) -> Vector3:
	match d:
		Dir.UP: return Vector3(0, 0, -1)
		Dir.DOWN: return Vector3(0, 0, 1)
		Dir.LEFT: return Vector3(-1, 0, 0)
		Dir.RIGHT: return Vector3(1, 0, 0)
	return Vector3(0, 0, -1)


func blocks_tank(col: int, row: int) -> bool:
	if not in_bounds(col, row):
		return true
	var t: int = map[col][row]
	if t == Tile.BRICK:
		return brick_mask[col][row] != 0
	return t == Tile.STEEL or t == Tile.WATER or t == Tile.BASE


func blocks_bullet(col: int, row: int) -> bool:
	if not in_bounds(col, row):
		return true
	var t: int = map[col][row]
	if t == Tile.BRICK:
		return brick_mask[col][row] != 0
	return t == Tile.STEEL


func enemy_team(team: int) -> int:
	return Team.RED if team == Team.BLUE else Team.BLUE
