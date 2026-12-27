class_name ParkPetals
extends Node2D
## Pétalas do ipê e folhinhas da trilha: soltam da copa, voam com o vento, pousam no chão e levantam de novo quando
## passa uma rajada ou o Tiro. O chão é um desenho só e o ar é outro (`park_petal.gdshader`). Este nó é a camada do chão.

const NAMES := ["petala1", "petala2", "petala3", "petala4", "petala5", "petala6", "flor1", "flor2", "flor4", "folha1", "folha2", "folha3"]
const FLOWERS := 6
const LEAVES := 9
const ON_FLOOR := 260
const IN_AIR := 44
const SEEDED := 230
const FLAT := 0.6

## Uma pétala voando, em pontos da planta (x e z no chão, y para cima).
class Flying:
	var kind := 0
	var spot := Vector3.ZERO
	var speed := Vector3.ZERO
	var beat := 0.0
	var age := 0.0
	var turn := 0.0

var air := MultiMeshInstance2D.new()
var _life: ParkLife
var _floor: MultiMesh
var _above: MultiMesh
var _flying: Array[Flying] = []
var _lying: PackedVector2Array = []  # x e z de cada pétala do chão; INF = lugar vago
var _kinds: PackedInt32Array = []
var _turn := 0
var _until_drop := 0.3
var _until_leaf := 1.0


func setup(life: ParkLife) -> void:
	_life = life
	var paint := ShaderMaterial.new()
	paint.shader = load("res://assets/shaders/park_petal.gdshader")
	var regions := PackedVector4Array()
	for id: String in NAMES:
		var region := life.region(id)
		regions.append(Vector4(region.position.x / life.atlas_size.x, region.position.y / life.atlas_size.y,
			region.size.x / life.atlas_size.x, region.size.y / life.atlas_size.y))
	paint.set_shader_parameter(&"regions", regions)
	_floor = _crowd(ON_FLOOR + IN_AIR)
	_above = _crowd(IN_AIR)
	var ground := MultiMeshInstance2D.new()
	for pair: Array in [[ground, _floor], [air, _above]]:
		var node: MultiMeshInstance2D = pair[0]
		node.multimesh = pair[1]
		node.texture = life.atlas
		node.material = paint
	add_child(ground)
	_lying.resize(ON_FLOOR)
	_lying.fill(Vector2.INF)
	_kinds.resize(ON_FLOOR)
	for index: int in SEEDED:
		var turn := randf() * TAU
		var far := pow(randf(), 0.75) * (250.0 if index % 5 else 430.0)
		var away := 90.0 if index % 5 else 170.0
		_land(_any_petal(), Vector2(ParkLife.TREE.x + away + cos(turn) * far * 1.05, ParkLife.TREE.y + 20.0 + sin(turn) * far))


func _crowd(count: int) -> MultiMesh:
	var crowd := MultiMesh.new()
	crowd.mesh = ParkLife.unit_quad()
	crowd.use_colors = true
	crowd.use_custom_data = true
	crowd.instance_count = count
	for index: int in count:
		crowd.set_instance_transform_2d(index, Transform2D(Vector2.ZERO, Vector2.ZERO, Vector2.ZERO))
	return crowd


func _any_petal() -> int:
	var luck := randf()
	if luck < 0.78:
		return randi() % FLOWERS
	return FLOWERS + randi() % (LEAVES - FLOWERS) if luck < 0.95 else LEAVES + randi() % (NAMES.size() - LEAVES)


func _size(kind: int, petal: float, flower: float) -> Vector2:
	var region := _life.region(NAMES[kind])
	var width := (flower if kind >= FLOWERS else petal) * 0.5
	return Vector2(width, width * region.size.y / region.size.x)


## Onde uma pétala não fica: dentro da fonte ou fora do chão desenhado.
static func _is_floor(at: Vector2) -> bool:
	return at.length() > 128.0 and at.x > -1470.0 and at.x < 820.0 and at.y > -1200.0 and at.y < 820.0


func _land(kind: int, at: Vector2) -> void:
	if not _is_floor(at):
		return
	var slot := _turn
	_turn = (_turn + 1) % ON_FLOOR
	_lying[slot] = at
	_kinds[slot] = kind
	var size := _size(kind, 14.0, 19.0)
	var turn := randf() * TAU
	_floor.set_instance_transform_2d(slot, Transform2D(Vector2(cos(turn), sin(turn) * FLAT) * size.x,
		Vector2(-sin(turn), cos(turn) * FLAT) * size.y, ParkLife.to_room(Vector3(at.x, 0, at.y))))
	var light := randf_range(0.86, 0.98)
	_floor.set_instance_color(slot, Color(light, light, light))
	_floor.set_instance_custom_data(slot, Color(kind, 0, 0, 0))


func _lift(slot: int, push: Vector3) -> void:
	if _flying.size() >= IN_AIR:
		return
	_fly(_kinds[slot], Vector3(_lying[slot].x, 2.0, _lying[slot].y), push)
	_lying[slot] = Vector2.INF
	_floor.set_instance_transform_2d(slot, Transform2D(Vector2.ZERO, Vector2.ZERO, Vector2.ZERO))


func _fly(kind: int, from: Vector3, speed: Vector3) -> void:
	if _flying.size() >= IN_AIR:
		return
	var one := Flying.new()
	one.kind = kind
	one.spot = from
	one.speed = speed
	one.beat = randf_range(1.6, 3.4)
	one.age = randf() * 6.0
	one.turn = randf() * TAU
	_flying.append(one)


## Solta uma pétala da copa.
func drop(count: int = 1) -> void:
	for _index: int in count:
		var from := _life.ipe.any_cluster() + Vector2(randf_range(-30, 30), randf_range(-60, -10))
		var deep := randf_range(-110, 110) * 0.7071
		_fly(_any_petal(), Vector3(ParkLife.TREE.x + from.x * 0.7071 + deep, from.y / 0.8165, ParkLife.TREE.y - from.x * 0.7071 + deep),
			Vector3(randf_range(-14, 14), randf_range(-20, 0), randf_range(-14, 14)))


## Alguém passou por cima ou o dedo bateu no chão: as pétalas dali saltam.
func scatter(at: Vector2, radius: float, force: float, chance: float) -> void:
	for slot: int in ON_FLOOR:
		var from := _lying[slot] - at
		if from.length_squared() > radius * radius or randf() > chance:
			continue
		var away := from.normalized() * force * randf_range(0.5, 1.0)
		_lift(slot, Vector3(away.x, randf_range(0.5, 1.1) * force, away.y))


## Folhas douradas entre as copas da trilha.
func _drop_leaf() -> void:
	var x := randf_range(-860, -300)
	var y := randf_range(560, 760)
	var from := ParkLife.to_floor(Vector2((x + 1200.0) * 0.5, (2950.0 - y) * 0.5))
	_fly(LEAVES + randi() % 2, Vector3(from.x, randf_range(190, 330), from.y),
		Vector3(randf_range(10, 40), randf_range(-12, 6), randf_range(-20, 20)))


func advance(delta: float, near_tree: bool, near_trail: bool) -> void:
	var wind := _life.wind
	var quiet := Motion.reduced
	if near_tree and not quiet:
		_until_drop -= delta * (0.7 + wind.gust(-500.0) * 8.0)
		if _until_drop <= 0.0:
			_until_drop = 0.32
			drop()
		var gust := wind.gust(-360.0)
		if gust > 0.42:
			for _try: int in ceili(ON_FLOOR * delta * gust * 0.5):
				var slot := randi() % ON_FLOOR
				if _lying[slot] != Vector2.INF:
					var along := 60.0 * gust * 0.7071
					_lift(slot, Vector3(along, randf_range(30, 90) * gust, -along))
	if near_trail and not quiet:
		_until_leaf -= delta
		if _until_leaf <= 0.0:
			_until_leaf = randf_range(0.5, 1.5)
			_drop_leaf()
	var index := 0
	while index < _flying.size():
		if _step(_flying[index], delta):
			index += 1
		else:
			_flying[index] = _flying.back()
			_flying.pop_back()
	for place: int in IN_AIR:
		if place < _flying.size():
			_show(place, _flying[place])
		elif _above.get_instance_color(place).a > 0.0:
			_above.set_instance_transform_2d(place, Transform2D(Vector2.ZERO, Vector2.ZERO, Vector2.ZERO))
			_above.set_instance_color(place, Color(0, 0, 0, 0))
			_floor.set_instance_transform_2d(ON_FLOOR + place, Transform2D(Vector2.ZERO, Vector2.ZERO, Vector2.ZERO))


func _step(one: Flying, delta: float) -> bool:
	one.age += delta
	var push := _life.wind.at((one.spot.x - one.spot.z) * 0.7071)
	var loose := 1.0 - exp(-delta * 1.7)
	var high := minf(1.0, one.spot.y / 60.0 + 0.25)
	var along := 0.7071 * push * 95.0 * high
	one.speed.x += (along + cos(one.age * one.beat) * 26.0 - one.speed.x) * loose
	one.speed.z += (-along + sin(one.age * one.beat * 0.8) * 26.0 - one.speed.z) * loose
	one.speed.y += (-46.0 - cos(one.age * one.beat * 1.3) * 20.0 + push * 12.0 - one.speed.y) * loose
	one.spot += one.speed * delta
	one.turn += delta * one.beat * 0.7
	if _life.fountain.catch_petal(one.kind, one.spot):
		return false
	if one.spot.y <= 0.0:
		_land(one.kind, Vector2(one.spot.x, one.spot.z))
		return false
	return true


func _show(place: int, one: Flying) -> void:
	var size := _size(one.kind, 15.0, 20.0)
	size.x *= 0.35 + 0.65 * absf(cos(one.age * one.beat * 1.1))
	var x_axis := Vector2(cos(one.turn), sin(one.turn)) * size.x
	var y_axis := Vector2(-sin(one.turn), cos(one.turn)) * size.y
	_above.set_instance_transform_2d(place, Transform2D(x_axis, y_axis, ParkLife.to_room(one.spot)))
	_above.set_instance_color(place, Color.WHITE)
	_above.set_instance_custom_data(place, Color(one.kind, 0, 0, 0))
	var under := Vector3(one.spot.x + one.spot.y * 1.305, 0, one.spot.z + one.spot.y * 0.286)
	var fade := clampf(0.30 * (1.0 - one.spot.y / 130.0), 0.0, 0.3)
	_floor.set_instance_transform_2d(ON_FLOOR + place, Transform2D(x_axis * Vector2(1, FLAT), y_axis * Vector2(1, FLAT), ParkLife.to_room(under)))
	_floor.set_instance_color(ON_FLOOR + place, Color(0.12, 0.04, 0.12, fade))
	_floor.set_instance_custom_data(ON_FLOOR + place, Color(one.kind, 0, 0, 0))
