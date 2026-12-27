class_name ParkIpe
extends Node2D
## O ipê da Praça: a árvore é uma malha que dobra com o vento e os 30 cachos balançam pendurados (`park_tree.gdshader`).
## A origem é o pé do tronco. Medidas em unidades do desenho (500 de lado, duas por unidade de sala).

const SIDE := 500.0
const FOOT := Vector2(0.52, 0.80)
const GRID := Vector2i(14, 16)
## [x, y, qual cacho, largura]
const CLUSTERS := [
	[0.17, 0.20, 2, 66], [0.31, 0.115, 1, 58], [0.47, 0.045, 2, 70], [0.63, 0.075, 1, 58], [0.75, 0.12, 2, 66],
	[0.88, 0.235, 1, 56], [0.93, 0.36, 2, 60], [0.80, 0.335, 1, 56], [0.645, 0.245, 2, 70], [0.475, 0.20, 1, 60],
	[0.345, 0.26, 2, 66], [0.215, 0.335, 1, 54], [0.075, 0.30, 2, 58], [0.50, 0.335, 2, 62], [0.70, 0.40, 1, 58],
	[0.585, 0.46, 4, 44], [0.095, 0.475, 4, 46], [0.205, 0.485, 4, 44], [0.33, 0.425, 4, 42], [0.735, 0.505, 4, 46],
	[0.875, 0.555, 4, 46], [0.955, 0.47, 4, 42], [0.05, 0.40, 3, 44], [0.27, 0.52, 3, 38], [0.80, 0.585, 3, 40],
	[0.40, 0.12, 3, 46], [0.56, 0.13, 3, 46], [0.86, 0.455, 3, 46], [0.14, 0.395, 3, 44], [0.60, 0.365, 3, 44],
]

var _tree: ShaderMaterial
var _hanging: ShaderMaterial
var _shake := 0.0


func setup(life: ParkLife) -> void:
	_tree = life.wind_material("park_tree")
	_hanging = life.wind_material("park_tree")
	_hanging.set_shader_parameter(&"clusters", true)
	_add(_tree_mesh(), load(ParkLife.ART + "ipe.png"), _tree)
	_add(_cluster_mesh(life), life.atlas, _hanging)


func _add(mesh: Mesh, texture: Texture2D, material: ShaderMaterial) -> void:
	var node := MeshInstance2D.new()
	node.mesh = mesh
	node.texture = texture
	node.material = material
	add_child(node)


func advance(delta: float) -> void:
	if _shake <= 0.0:
		return
	_shake = _shake * exp(-2.4 * delta) if _shake > 0.01 else 0.0
	_tree.set_shader_parameter(&"shake", _shake)
	_hanging.set_shader_parameter(&"shake", _shake)


func shake() -> void:
	_shake = 1.0


## Um lugar qualquer da copa, de onde uma pétala se solta (x para a direita, y para cima, em unidades do desenho).
func any_cluster() -> Vector2:
	var one: Array = CLUSTERS.pick_random()
	return Vector2((float(one[0]) - FOOT.x) * SIDE, (FOOT.y - float(one[1])) * SIDE)


func touched(point: Vector2) -> bool:
	var at := (point - position) * Vector2(2.0, -2.0) / SIDE
	return Vector2(at.x / 0.5, (at.y - 0.44) / 0.36).length() < 1.0 or absf(at.x) < 0.13 and at.y > -0.06 and at.y < 0.3


func _tree_mesh() -> ArrayMesh:
	var spots := PackedVector2Array()
	var uvs := PackedVector2Array()
	var order := PackedInt32Array()
	for row: int in GRID.y + 1:
		for column: int in GRID.x + 1:
			var uv := Vector2(column, row) / Vector2(GRID)
			uvs.append(uv)
			spots.append((uv - FOOT) * SIDE * 0.5)
			if row < GRID.y and column < GRID.x:
				var corner := row * (GRID.x + 1) + column
				order.append_array([corner, corner + 1, corner + GRID.x + 1, corner + 1, corner + GRID.x + 2, corner + GRID.x + 1])
	return ParkLife.make_mesh(spots, uvs, order, PackedColorArray(), PackedFloat32Array(), Rect2(-150, -230, 300, 300))


func _cluster_mesh(life: ParkLife) -> ArrayMesh:
	var spots := PackedVector2Array()
	var uvs := PackedVector2Array()
	var order := PackedInt32Array()
	var hooks := PackedFloat32Array()
	for index: int in CLUSTERS.size():
		var one: Array = CLUSTERS[index]
		var hook := Vector2((float(one[0]) - FOOT.x) * SIDE, (FOOT.y - float(one[1])) * SIDE)
		var region := life.region("cacho%d" % one[2])
		var size := Vector2(one[3], one[3] * region.size.y / region.size.x)
		var flip: bool = index % 3 == 1
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			spots.append(Vector2(hook.x + (corner.x - 0.5) * size.x, -hook.y + corner.y * size.y) * 0.5)
			uvs.append((region.position + Vector2(1.0 - corner.x if flip else corner.x, corner.y) * region.size) / life.atlas_size)
			hooks.append_array([hook.x, hook.y, index * 1.7, 0.0])
		order.append_array([index * 4, index * 4 + 1, index * 4 + 2, index * 4, index * 4 + 2, index * 4 + 3])
	return ParkLife.make_mesh(spots, uvs, order, PackedColorArray(), hooks, Rect2(-150, -230, 300, 300))
