class_name ParkFountain
extends Node2D
## A fonte da Praça: a pedra é um desenho parado; água, fios, gotas, pétalas boiando e passarinhos são feitos na hora.
## Contas em pontos do desenho original (1280 de lado); a origem do nó é o meio da fonte no chão.

const DRAWING := 1280.0
const MIDDLE := Vector2(640, 927)
const UNIT := Vector2(0.10205, 0.11635)  # ponto do desenho -> unidade de sala
const POOL := Vector4(640, 722, 466, 197.5)  # centro e raios da água do tanque
const POOL_RADIUS := 95.0
const CUP := Vector4(640, 325, 235, 97)
const RIM := Vector4(640, 716, 545, 254)  # borda onde os passarinhos pousam
const NOZZLE := Vector2(640, 92)
const FALLS := 13
const ARCS := 8
const STEPS := 14
const GRAVITY := 1150.0
const MOST_DROPS := 220
const BIRD_SCALE := 0.3118  # recorte do atlas -> unidade de sala
const BIRD_FEET := {
	"parada": Vector2(0.5802, 0.971), "passo1": Vector2(0.5732, 0.9701), "passo2": Vector2(0.6164, 0.9714),
	"bica": Vector2(0.3506, 0.9153), "salta": Vector2(0.5, 0.9797), "olha": Vector2(0.6, 0.9722),
	"dorme": Vector2(0.5429, 0.9565), "asa1": Vector2(0.5095, 0.872), "asa2": Vector2(0.5, 0.8404),
	"asa3": Vector2(0.519, 0.6579), "plana": Vector2(0.4048, 0.8571),
}
const WINGS: Array[String] = ["asa1", "asa2", "asa3", "asa2"]
const STEPPING: Array[String] = ["parada", "passo1", "parada", "passo2"]

class Drop:
	var spot := Vector2.ZERO
	var speed := Vector2.ZERO
	var floor_y := INF  # INF = ainda não se sabe se cai na taça ou no tanque
	var size := 1.0

class Spark:
	var spot := Vector2.ZERO
	var age := 0.0
	var life := 0.7
	var size := 16.0
	var ring := false

class Floating:
	var source := Rect2()
	var size := Vector2.ONE
	var spot := Vector2.ZERO  # -1 a 1 dentro da água
	var speed := Vector2.ZERO
	var age := 0.0
	var life := 30.0
	var turn := 0.0
	var beat := 0.0

class Bird:
	var mode := "rest"  # rest, fly, away, land
	var doing := "parada"
	var angle := 0.0
	var spot := Vector2.ZERO
	var speed := Vector2.ZERO
	var clock := 0.0
	var wait := 2.0
	var flight := 0.0
	var right := true
	var way := 1.0
	var pose := "parada"

var _life: ParkLife
var _time := 0.0
var _jet := 0.0
var _jet_target := 0.0
var _stone: ShaderMaterial
var _threads: ShaderMaterial
var _stirred_until := 0.0  # sem onda de toque, a água nem procura por elas
var _touches := PackedVector4Array([Vector4(0, 0, -9, 0), Vector4(0, 0, -9, 0), Vector4(0, 0, -9, 0), Vector4(0, 0, -9, 0)])
var _touch := 0
var _falls: Array[Vector3] = []  # onde cada fio bate (xy) e a fase (z)
var _splashes: Array[Vector2] = []
var _drops: Array[Drop] = []
var _sparks: Array[Spark] = []
var _floats: Array[Floating] = []
var _birds: Array[Bird] = []
var _until_drop := 0.0
var _until_spark := 0.0
var _water_layer: ParkLayer
var _drop_layer: ParkLayer
var _bird_layer: ParkLayer


func setup(life: ParkLife) -> void:
	_life = life
	var texture: Texture2D = load(ParkLife.ART + "fonte.png")
	var mask: Texture2D = load(ParkLife.MASKS + "fonte_mascara.png")
	_threads = life.wind_material("park_string")
	_stone = life.wind_material("park_fountain")
	_stone.set_shader_parameter(&"areas", mask)
	var top: ShaderMaterial = life.wind_material("park_fountain")
	top.set_shader_parameter(&"areas", mask)
	top.set_shader_parameter(&"top", true)
	_water_layer = ParkLayer.make(_draw_water, "Water")
	_drop_layer = ParkLayer.make(_draw_drops, "Drops")
	_bird_layer = ParkLayer.make(_draw_birds, "Birds")
	add_child(_picture(texture, _stone))
	add_child(_water_layer)
	add_child(_strands(true, true))
	add_child(_picture(texture, top))
	add_child(_strands(false, false))
	add_child(_strands(true, false))
	add_child(_drop_layer)
	add_child(_bird_layer)
	for index: int in 4:
		var bird := Bird.new()
		bird.angle = [2.35, 0.62, 1.72, 3.05][index]
		bird.doing = ["parada", "dorme", "bica", "olha"][index]
		bird.wait = randf_range(1.5, 5.0) + index
		bird.right = cos(bird.angle) > 0.0
		bird.clock = index * 1.9
		_birds.append(bird)
	for _index: int in 16:
		_float(randi() % 9, randf() * TAU, randf_range(0.45, 0.8), 3.0)


static func _at(spot: Vector2) -> Vector2:
	return (spot - MIDDLE) * UNIT


func _picture(texture: Texture2D, material_used: ShaderMaterial) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.position = _at(Vector2.ZERO)
	sprite.scale = UNIT * DRAWING / texture.get_size()
	sprite.material = material_used
	return sprite


## Fitas de água: os fios que caem da taça (de trás ou da frente) e os arcos do jato.
func _strands(falling: bool, behind: bool) -> MeshInstance2D:
	var starts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var order := PackedInt32Array()
	var colors := PackedColorArray()
	var ends := PackedFloat32Array()
	for index: int in FALLS if falling else ARCS:
		var angle := (index + (0.0 if falling else 0.5)) / (FALLS if falling else ARCS) * TAU
		var round_spot := Vector2(cos(angle), sin(angle))
		var phase := index * (2.39 if falling else 1.7)
		var from := NOZZLE
		var to := Vector2(640, 325) + round_spot * Vector2(235, 97) * 0.66
		var width := 2.9
		var lift := 15.0
		if falling:
			if (round_spot.y < -0.05) != behind:
				continue
			from = Vector2(640, 330) + round_spot * Vector2(306, 136)
			to = Vector2(640, 722) + round_spot * Vector2(466, 197.5) * 0.84
			width = 4.4 + (index * 7 % 5) * 0.55
			lift = -round_spot.y * 9.0
			_falls.append(Vector3(to.x, to.y, phase))
		else:
			_splashes.append(to)
		var first := starts.size()
		var a := _drawing_unit(from)
		var b := _drawing_unit(to)
		for step: int in STEPS + 1:
			for side: float in [0.0, 1.0]:
				starts.append(a)
				uvs.append(Vector2(float(step) / STEPS, side))
				colors.append(Color(1.0 if falling else 0.0, phase / 40.0, 0.0))
				ends.append_array([b.x, b.y, width, lift])
			if step < STEPS:
				var here := first + step * 2
				order.append_array([here, here + 1, here + 2, here + 1, here + 3, here + 2])
	var node := MeshInstance2D.new()
	node.mesh = ParkLife.make_mesh(starts, uvs, order, colors, ends, Rect2(-70, -130, 140, 160))
	node.material = _threads
	node.texture = _life.dot
	return node


## Ponto do desenho em unidades da planta, com y para cima (é o que o shader dos fios usa).
static func _drawing_unit(spot: Vector2) -> Vector2:
	return Vector2((spot.x - MIDDLE.x) * 0.2041, (MIDDLE.y - spot.y) * 0.2327)


# --- O dedo ---

## `point` já em unidades de sala, medido da origem da fonte. Devolve falso se não bateu nela.
func tap(point: Vector2) -> bool:
	var spot := point / UNIT + MIDDLE
	var inside := (spot - Vector2(POOL.x, POOL.y)) / Vector2(POOL.z, POOL.w)
	var side := absf(spot.x - 640.0)
	if spot.y > 60.0 and (spot.y < 480.0 and side < 330.0 or spot.y < 800.0 and side < 160.0):
		_spray()
	elif inside.length() < 1.0:
		_ripple(inside, 1.0)
		var at := Vector2(POOL.x, POOL.y) + inside * Vector2(POOL.z, POOL.w)
		for _index: int in 16:
			_drip(at + Vector2(randf_range(-10, 10), 0), Vector2(randf_range(-170, 170), randf_range(240, 620)), at.y + randf_range(-16, 26), randf_range(0.7, 1.3))
		for one: Floating in _floats:
			var away := one.spot - inside
			one.speed += away.normalized() * maxf(0.0, 0.75 - away.length()) * 0.9
		_scare(at, 330.0)
	elif spot.y > 430.0 and Vector2((spot.x - RIM.x) / 590.0, (spot.y - 760.0) / 400.0).length() < 1.0:
		_spray()
	else:
		return false
	Haptics.tap()
	return true


func _spray() -> void:
	_jet_target = 1.25
	_scare(MIDDLE, INF)
	for _index: int in 26:
		_drip(Vector2(640 + randf_range(-20, 20), 120), Vector2(randf_range(-190, 190), randf_range(520, 900)), INF, randf_range(0.9, 1.5))


func _ripple(inside: Vector2, force: float) -> void:
	_touches[_touch] = Vector4(inside.x * POOL_RADIUS, inside.y * POOL_RADIUS, _life.wind.time, force)
	_touch = (_touch + 1) % _touches.size()
	_stone.set_shader_parameter(&"touches", _touches)
	_stone.set_shader_parameter(&"stirred", true)
	_stirred_until = _life.wind.time + 3.0


## Pétala que chegou voando: se caiu na água, passa a boiar aqui.
func catch_petal(kind: int, spot: Vector3) -> bool:
	if spot.y > 58.0 or spot.y < 42.0:
		return false
	var ground := Vector2(spot.x - spot.z, spot.x + spot.z) * 0.7071 / POOL_RADIUS
	if ground.length() > 0.93:
		return false
	_float(kind, ground.angle(), ground.length(), 0.0)
	_ripple(ground, 0.28)
	return true


func _float(kind: int, angle: float, far: float, age: float) -> void:
	if _floats.size() > 30:
		_floats[0].life = minf(_floats[0].life, _floats[0].age + 1.0)
	var one := Floating.new()
	one.source = _life.region(ParkPetals.NAMES[kind])
	var width := 6.5 if kind >= ParkPetals.FLOWERS and kind < ParkPetals.LEAVES else 4.75
	one.size = Vector2(width, width * one.source.size.y / one.source.size.x)
	one.spot = Vector2.from_angle(angle) * far
	one.age = age
	one.life = randf_range(26, 44)
	one.turn = randf() * TAU
	one.beat = randf() * TAU
	_floats.append(one)


func _drip(spot: Vector2, speed: Vector2, floor_y: float, size: float) -> void:
	if _drops.size() >= MOST_DROPS:
		return
	var drop := Drop.new()
	drop.spot = spot
	drop.speed = speed
	drop.floor_y = floor_y
	drop.size = size
	_drops.append(drop)


# --- A cada quadro ---

func advance(delta: float, dog: Vector2, dog_moving: bool) -> void:
	_time += delta
	_jet += (_jet_target - _jet) * minf(1.0, delta * 3.4)
	_jet_target = maxf(0.0, _jet_target - delta * 0.34)
	_threads.set_shader_parameter(&"jet", _jet)
	_stone.set_shader_parameter(&"jet", _jet)
	if _stirred_until > 0.0 and _life.wind.time > _stirred_until:
		_stirred_until = 0.0
		_stone.set_shader_parameter(&"stirred", false)
	var wind := _life.wind.at(0.0)
	_move_floats(delta, wind)
	_move_drops(delta, wind)
	_move_sparks(delta)
	for bird: Bird in _birds:
		_move_bird(bird, delta, dog / UNIT + MIDDLE, dog_moving)
	_water_layer.queue_redraw()
	_drop_layer.queue_redraw()
	_bird_layer.queue_redraw()


func _move_floats(delta: float, wind: float) -> void:
	for index: int in range(_floats.size() - 1, -1, -1):
		var one := _floats[index]
		one.age += delta
		if one.age > one.life:
			_floats.remove_at(index)
			continue
		var far := maxf(one.spot.length(), 0.01)
		var out := one.spot / far
		var push := Vector2(wind * 0.05 - out.y * 0.012 + sin(one.age * 0.7 + one.beat) * 0.008, out.x * 0.012 + cos(one.age * 0.6 + one.beat) * 0.008)
		push -= out * maxf(0.0, far - 0.74) * 0.9
		push += out * maxf(0.0, 0.42 - far) * 1.2
		one.speed += (push - one.speed * 0.9) * delta
		one.spot += one.speed * delta
		one.turn += ((one.speed.x - one.speed.y) * 2.0 + 0.05 * sin(one.beat)) * delta


func _move_drops(delta: float, wind: float) -> void:
	_until_drop += delta * (34.0 + _jet * 150.0)
	while _until_drop > 1.0:
		_until_drop -= 1.0
		var luck := randf()
		if luck < 0.30 + _jet * 0.4:
			_drip(Vector2(640 + randf_range(-7, 7), 104), Vector2(randf_range(-60, 60) * (1.0 + _jet * 1.3), randf_range(230, 330) + _jet * randf_range(330, 560)), INF, randf_range(0.6, 1.0))
		elif luck < 0.72:
			var fall: Vector3 = _falls.pick_random()
			if fall.y > POOL.y or absf(fall.x - 640.0) > 300.0:
				_drip(Vector2(fall.x + wind * 28.0, fall.y), Vector2(randf_range(-75, 75), randf_range(110, 270)), fall.y + randf_range(-8, 16), randf_range(0.5, 0.85))
		else:
			var splash: Vector2 = _splashes.pick_random()
			_drip(splash, Vector2(randf_range(-45, 45), randf_range(80, 170)), splash.y + randf_range(-5, 8), randf_range(0.4, 0.65))
	for index: int in range(_drops.size() - 1, -1, -1):
		var drop := _drops[index]
		drop.speed += Vector2(wind * 130.0, -GRAVITY) * delta
		drop.spot += drop.speed * Vector2(1, -1) * delta
		if drop.speed.y >= 0.0:
			continue
		if drop.floor_y == INF:
			# a do jato cai na taça; se saiu dela, vai até o tanque
			drop.floor_y = 325 + randf_range(-40, 70) if absf(drop.spot.x - CUP.x) < CUP.z * 0.9 else 722 + randf_range(-90, 170)
		if drop.spot.y > drop.floor_y:
			_drops.remove_at(index)
			var inside := (Vector2(drop.spot.x, drop.floor_y) - Vector2(POOL.x, POOL.y)) / Vector2(POOL.z, POOL.w)
			if drop.size > 0.8 and drop.floor_y > 500.0 and inside.length_squared() < 0.9:
				_spark(Vector2(drop.spot.x, drop.floor_y), 0.7, 16.0, true)


func _spark(spot: Vector2, life: float, size: float, ring: bool) -> void:
	var one := Spark.new()
	one.spot = spot
	one.life = life
	one.size = size
	one.ring = ring
	_sparks.append(one)


func _move_sparks(delta: float) -> void:
	_until_spark += delta * 13.0
	while _until_spark > 1.0:
		_until_spark -= 1.0
		var in_pool := randf() < 0.78
		var area := POOL if in_pool else CUP
		var at := Vector2.from_angle(randf() * TAU) * sqrt(randf_range(0.15, 0.92))
		_spark(Vector2(area.x + area.z * at.x, area.y + area.w * at.y), randf_range(0.4, 0.9), randf_range(11, 25) * (1.0 if in_pool else 0.7), false)
	for index: int in range(_sparks.size() - 1, -1, -1):
		_sparks[index].age += delta / _sparks[index].life
		if _sparks[index].age >= 1.0:
			_sparks.remove_at(index)


# --- Passarinhos ---

static func _perch(angle: float) -> Vector2:
	return Vector2(RIM.x + RIM.z * cos(angle), RIM.y + RIM.w * sin(angle))


func _scare(at: Vector2, radius: float) -> void:
	for bird: Bird in _birds:
		if bird.mode == "rest":
			var spot := _perch(bird.angle)
			if ((spot - at) * Vector2(1.0, 1.6)).length() < radius:
				_fly(bird, spot, signf(spot.x - 640.0))


func _fly(bird: Bird, from: Vector2, side: float) -> void:
	bird.mode = "fly"
	bird.spot = from
	bird.speed = Vector2((side if side != 0.0 else 1.0) * randf_range(330, 620), randf_range(520, 700))
	bird.flight = -randf_range(0.0, 0.22)
	bird.right = side >= 0.0


func _move_bird(bird: Bird, delta: float, dog: Vector2, dog_moving: bool) -> void:
	bird.clock += delta
	match bird.mode:
		"rest":
			bird.spot = _perch(bird.angle)
			if dog_moving and ((dog - bird.spot - Vector2(0, 150)) * Vector2(1.0, 1.2)).length() < 300.0:
				_fly(bird, bird.spot, signf(bird.spot.x - dog.x))
				return
			_rest(bird, delta)
		"fly":
			bird.flight += delta
			bird.pose = "olha"
			if bird.flight >= 0.0:
				bird.spot += bird.speed * Vector2(1, -1) * delta
				bird.speed.y += 90.0 * delta
				bird.pose = "salta" if bird.flight < 0.1 else WINGS[int(bird.clock * 15.0) % 4]
			if bird.flight > 2.6:
				bird.mode = "away"
				bird.wait = randf_range(2.8, 6.5)
		"away":
			bird.wait -= delta
			if bird.wait <= 0.0:
				_come_back(bird, dog)
		"land":
			bird.flight += delta / 2.3
			var along := minf(1.0, bird.flight)
			var ease_in := 1.0 - pow(1.0 - along, 2.2)
			var perch := _perch(bird.angle)
			bird.spot = Vector2(perch.x + bird.way * 1500.0 * (1.0 - ease_in), perch.y - 1250.0 * pow(1.0 - ease_in, 1.25) + (26.0 * sin(along * PI) if along > 0.7 else 0.0))
			if along < 0.62:
				bird.pose = "plana" if sin(bird.clock * 2.2) > 0.1 else WINGS[int(bird.clock * 12.0) % 4]
			else:
				bird.pose = WINGS[int(bird.clock * 16.0) % 4]
			if along >= 1.0:
				bird.mode = "rest"
				bird.doing = "olha"
				bird.wait = randf_range(0.8, 1.8)
				bird.clock = 0.0


func _rest(bird: Bird, delta: float) -> void:
	bird.wait -= delta
	bird.pose = bird.doing
	if bird.doing == "anda":
		bird.angle += bird.way * delta * 0.16
		bird.right = -sin(bird.angle) * bird.way > 0.0
		bird.pose = STEPPING[int(bird.clock * 8.0) % 4]
		var blocked := bird.angle < 0.15 or bird.angle > 3.0
		for other: Bird in _birds:
			var gap := other.angle - bird.angle
			if other != bird and other.mode == "rest" and absf(gap) < 0.32 and gap * bird.way > 0.0:
				blocked = true
		if blocked:
			bird.way *= -1.0
			bird.angle = clampf(bird.angle, 0.15, 3.0)
			bird.wait = minf(bird.wait, 0.3)
	elif bird.doing == "bica":
		bird.pose = "bica" if sin(bird.clock * 3.1) > -0.1 else "parada"
		bird.right = cos(bird.angle) < 0.0
	if bird.wait > 0.0:
		return
	var luck := randf()
	bird.doing = "anda" if luck < 0.34 else "bica" if luck < 0.58 else "olha" if luck < 0.76 else "parada" if luck < 0.9 else "dorme"
	bird.wait = randf_range(6, 10) if bird.doing == "dorme" else randf_range(1.2, 3.0) if bird.doing == "anda" else randf_range(1.6, 4.0)
	bird.way = -1.0 if randf() < 0.5 else 1.0
	if bird.doing == "bica":
		bird.clock = 0.0


func _come_back(bird: Bird, dog: Vector2) -> void:
	bird.wait = 1.5
	if _jet > 0.5:
		return
	for _try: int in 12:
		var angle := randf_range(0.3, 2.95)
		var free := (dog - Vector2(0, 150)).distance_to(_perch(angle)) > 420.0
		for other: Bird in _birds:
			free = free and (other == bird or other.mode == "fly" or other.mode == "away" or absf(other.angle - angle) > 0.4)
		if free:
			bird.mode = "land"
			bird.angle = angle
			bird.way = -1.0 if randf() < 0.5 else 1.0
			bird.right = bird.way < 0.0
			bird.flight = 0.0
			return


# --- Desenho ---

func _draw_water(layer: ParkLayer) -> void:
	var wind := _life.wind.at(0.0)
	var ring := Rect2(Vector2.ZERO, _life.ring.get_size())
	var dot := Rect2(Vector2.ZERO, _life.dot.get_size())
	for fall: Vector3 in _falls:
		var x := fall.x + (sin(_time * 1.3 + fall.z) * 1.1 + wind * 6.5) / 0.2041
		for half: float in [0.0, 0.5]:
			var grow := fposmod(_time * 0.95 + fall.z + half, 1.0)
			layer.stamp(_life.ring, ring, _at(Vector2(x, fall.y)), Vector2.ONE * (7.0 + grow * 25.0) * 0.5, 0.0, 0.5, Color(1, 1, 1, (1.0 - grow) * 0.6))
	for index: int in _splashes.size():
		var grow := fposmod(_time * 1.25 + index * 0.37, 1.0)
		layer.stamp(_life.ring, ring, _at(_splashes[index]), Vector2.ONE * (4.0 + grow * 15.0) * 0.5, 0.0, 0.5, Color(1, 1, 1, (1.0 - grow) * 0.62))
	for one: Spark in _sparks:
		if one.ring:
			layer.stamp(_life.ring, ring, _at(one.spot), Vector2.ONE * (4.0 + one.age * one.size) * 0.5, 0.0, 0.5, Color(1, 1, 1, (1.0 - one.age) * 0.7))
	for fall: Vector3 in _falls:
		var x := fall.x + (sin(_time * 1.3 + fall.z) * 1.1 + wind * 6.5) / 0.2041
		for half: float in [0.0, 0.5]:
			var grow := fposmod(_time * 2.3 + fall.z * 1.7 + half, 1.0)
			layer.stamp(_life.dot, dot, _at(Vector2(x + sin(fall.z * 5.0 + half * 6.0) * 9.0, fall.y - 2.0)), Vector2.ONE * (9.0 + grow * 7.0) * 0.55, 0.0, 0.62, Color(1, 0.99, 0.95, (1.0 - grow) * 0.85))
	for one: Spark in _sparks:
		if not one.ring:
			var glow := sin(one.age * PI)
			var size := one.size * (0.5 + 0.5 * glow) * 0.5
			var color := Color(1, 0.98, 0.86, glow * 0.95)
			layer.stamp(_life.dot, dot, _at(one.spot), Vector2(size, size * 0.14), one.age * 0.5, 1.0, color)
			layer.stamp(_life.dot, dot, _at(one.spot), Vector2(size * 0.14, size), one.age * 0.5, 1.0, color)
	for dark: bool in [true, false]:
		for one: Floating in _floats:
			var fade := clampf(minf(one.age * 3.0 + 0.2, (one.life - one.age) * 0.8), 0.0, 1.0)
			var at := Vector2(POOL.x + one.spot.x * POOL.z, POOL.y + one.spot.y * POOL.w - sin(_time * 2.1 + one.beat) * 2.2)
			if dark:
				layer.stamp(_life.atlas, one.source, _at(at + Vector2(9, 13)), one.size, one.turn, 0.62, Color(0.1, 0.1, 0.12, fade * 0.28))
			else:
				layer.stamp(_life.atlas, one.source, _at(at), one.size, one.turn, 0.62, Color(1, 1, 1, fade))


func _draw_drops(layer: ParkLayer) -> void:
	var dot := Rect2(Vector2.ZERO, _life.dot.get_size())
	for drop: Drop in _drops:
		var lean := atan2(drop.speed.x, absf(drop.speed.y) + 60.0) * (1.0 if drop.speed.y >= 0.0 else -1.0)
		layer.stamp(_life.dot, dot, _at(drop.spot), Vector2(2.3, 4.0) * drop.size, lean, 1.0, Color(0.92, 0.98, 1.0, 0.9))


func _draw_birds(layer: ParkLayer) -> void:
	for bird: Bird in _birds:
		if bird.mode == "away":
			continue
		var at := _at(bird.spot)
		if bird.mode == "rest":
			layer.stamp(_life.dot, Rect2(Vector2.ZERO, _life.dot.get_size()), at + Vector2(2.0, 0.0), Vector2(16, 5.5), 0.0, 1.0, Color(0.30, 0.14, 0.16, 0.42))
			if bird.doing == "anda":
				at.y -= absf(sin(bird.clock * 12.0)) * 0.6
		var source := _life.region(bird.pose)
		var size := source.size * BIRD_SCALE
		if bird.pose == "dorme" or bird.pose == "parada":
			size *= 1.0 + sin(bird.clock * 2.4) * 0.012
		var foot: Vector2 = BIRD_FEET[bird.pose]
		# os recortes olham para a direita; virado, o pé também troca de lado
		layer.draw_set_transform(at, 0.0, Vector2(1.0 if bird.right else -1.0, 1.0))
		layer.draw_texture_rect_region(_life.atlas, Rect2(-foot * size, size), source)
