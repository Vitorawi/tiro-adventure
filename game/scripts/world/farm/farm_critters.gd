class_name FarmCritters
extends Node2D
## O que se mexe no Sítio: junta os bichos soltos (`FarmWild`), os dos cercados (`FarmHerd`) e o que voa (`FarmAir`) e
## cuida das coisas presas num ponto (balanço, moinho, varal, lampiões, plaquinhas), da vida da água (patos, cardume,
## ninfeias, ondinhas, o peixe que pula) e da fumaça. O que está longe da tela não é calculado nem desenhado.

const PUFFS := 9
## Onde cada coisa gira: parte da largura e da altura do desenho.
const PIVOTS := {
	"rotor": Vector2(0.5, 0.5), "cata_roda": Vector2(0.5, 0.5), "sino": Vector2(0.5, 0.0), "florida": Vector2(0.5, 0.0),
	"balanco": Vector2(0.5, 0.0), "porteira_solto": Vector2(0.5, 0.0), "barco": Vector2(0.5, 0.62), "lanterna": Vector2(0.5, 0.05),
	"lencol": Vector2(0.5, 0.04), "avental": Vector2(0.5, 0.04), "bandana": Vector2(0.5, 0.08),
	"pl_martelo": Vector2(0.5, 0.04), "pl_queijo": Vector2(0.5, 0.04), "pl_trigo": Vector2(0.5, 0.04),
}
const LAMPS_UNTIL := 800.0  # os fios do quintal à esquerda daqui são o varal de lâmpadas; os outros, a guirlanda
const STILL := ["grade"]
const FAR := 1250.0  # com mais do que isto à vista, o que é miudinho (insetos, folhas, ondinhas) nem se desenha
const DUCKS := Vector2(0.172, 0.343)  # trecho do rio onde a família nada
const DUCK_LAP := 65.0  # segundos para subir e descer
const BOAT := Vector2(1600, -280)
const SCHOOL := Vector2(1680, -230)  # o cardume, no fundo da lagoa
## Chaminés: dono, lugar na sala e tamanho da fumaça.
const CHIMNEYS := [["dairy", Vector2(423, 343), 0.9], ["", Vector2(1118, 1023), 0.55]]
## Janelas e brasas: dono, lugar na sala e raio.
const WARM := [["dairy", Vector2(326, 412), 32.0], ["dairy", Vector2(419, 429), 20.0], ["workbench", Vector2(494, 484), 34.0], ["mill", Vector2(275, 262), 19.0]]

## O que passa por cima de todo mundo (borboletas, fumaça, bandeirinhas).
var air := ParkLayer.new()
var air_bits := FarmAir.new()
var herd := FarmHerd.new()
var wild := FarmWild.new()

var _life: FarmLife
var _things: Array[FarmThing] = []
var _lamps: Array[FarmThing] = []
var _flags: Array = []
var _lilies: Array = []
var _stones: Array = []
var _ducks: Array[FarmActor] = []
var _ball: FarmActor
var _roll := Vector3.ZERO  # velocidade da bolinha do quintal (x, altura, z)
var _windows: Array = []
var _chimney := Vector2.ZERO
var _cheer := 9.0  # segundos desde o toque nas janelas
var _jump := {"wait": 3.0, "part": 1.0}  # o peixe que pula de tempos em tempos
var _saw := 0.0


func setup(life: FarmLife, data: Dictionary) -> void:
	_life = life
	name = "FarmCritters"
	y_sort_enabled = true
	_windows = data.windows
	_stones = data.stones
	_chimney = Vector2(data.chimney[0], data.chimney[1])
	var rooster := false
	for one: Array in data.alive:
		var art := str(one[0])
		var at := Vector2(one[1], one[2])
		var size := Vector2(one[5], one[6])
		if art.begins_with("flamula") or art == "fio":
			_flags.append([art, at + Vector2(float(one[3]) if art == "fio" else 0.0, one[4]), size, float(one[9]), str(one[10])])
		elif art == "ninfeia" or art == "folha":
			_lilies.append([art, at + Vector2(float(one[3]) + size.x * 0.5, float(one[4]) + size.y * 0.5), size, float(one[9]), at.y * 0.1])
		elif art == "galo" and rooster:
			continue  # o galo do telhado vem duas vezes na lista (um para cada lado)
		elif art != "peixe":
			rooster = rooster or art == "galo"
			_add_thing(one)
	for index: int in 4:
		var duck := FarmActor.new()
		add_child(duck)
		duck.setup(life, Vector2.ZERO, "patinho" if index else "pata", 0.0)
		duck.tall = 13.0 if index else 21.0
		_ducks.append(duck)
	_ball = FarmActor.new()
	add_child(_ball)
	_ball.setup(life, Vector2(-820, -20), "bolinha", 6.5)
	_ball.tall = 12.0
	life.add_owned("week_yard", _ball)
	add_child(wild)
	wild.setup(life)
	add_child(herd)
	herd.setup(life)
	air_bits.setup(life)
	air = ParkLayer.make(_draw_air, "Air")
	air.z_index = 4
	add_child(air)
	life.land.water.painter = _draw_water


func _add_thing(one: Array) -> void:
	var thing := FarmThing.new()
	var part: Vector2 = PIVOTS.get(one[0], Vector2(0.5, 1.0))
	thing.setup(_life, one, Vector2(float(one[3]) + float(one[5]) * part.x, float(one[4]) + float(one[6]) * part.y))
	thing.joint.material = _life.plants
	_life.add_owned(str(one[10]), thing)
	add_child(thing)
	if not thing.kind in STILL:
		_things.append(thing)
	if thing.kind == "lanterna":
		_lamps.append(thing)


func advance(delta: float, seen: Rect2) -> void:
	_cheer += delta
	var near := seen.grow(90.0)
	for thing: FarmThing in _things:
		if thing.visible and near.has_point(thing.position):
			_move(thing, delta)
	_swim(near)
	if _ball.visible and near.has_point(_ball.position):
		_bounce(delta)
	wild.advance(delta, seen)
	herd.advance(delta, seen)
	air_bits.advance(delta, seen)
	_leap(delta, near)
	_saw += delta
	if _saw > 4.6:
		_saw = 0.0
	if _life.owns("workbench") and _saw < 1.9 and fposmod(_saw, 0.45) < delta and near.has_point(Vector2(525, 532)):
		air_bits.chips(FarmLife.to_room(Vector3(-1264, 74, -234)), 2)
	air.queue_redraw()
	_life.land.water.queue_redraw()


## Cada coisa no seu jeito: o vento empurra as penduradas e o toque dá um impulso que vai parando.
func _move(thing: FarmThing, delta: float) -> void:
	var time := _life.wind.time
	var t := time + thing.phase
	var stir := thing.stirred(delta)
	var push := _life.wind.at(thing.position.x * 2.0 - 1200.0)
	var joint := thing.joint
	match thing.kind:
		"rotor":
			joint.rotation += delta * (0.35 + push * 0.5 + stir * 5.0)
		"cata_roda":
			joint.rotation += delta * (0.8 + push * 3.4 + stir * 16.0)
		"balanco":
			joint.rotation = 0.05 * push * sin(t * 1.5) + 0.42 * stir * sin(thing.since() * 2.5)
		"cadeira":
			joint.rotation = 0.02 + (0.045 + 0.06 * stir) * sin(t * 1.55)
		"sino":
			joint.rotation = 0.07 * push * sin(t * 2.1) + 0.5 * stir * sin(thing.since() * 9.0)
		"florida":
			joint.rotation = 0.05 * push * sin(t * 1.5) + 0.22 * stir * sin(thing.since() * 5.0)
		"porteira_solto":
			joint.rotation = 0.03 * push * sin(t * 1.8) + 0.2 * stir * sin(thing.since() * 6.0)
		"lanterna":
			joint.rotation = -(0.05 + 0.12 * push) * sin(t * 1.9) + 0.3 * stir * sin(thing.since() * 7.0)
		"lencol", "avental", "bandana":
			joint.rotation = -(0.03 + 0.16 * push) * (sin(t * 1.6) + 0.6) - 0.5 * stir * sin(thing.since() * 9.0)
			joint.scale.x = 1.0 - 0.05 * push * (1.0 + sin(t * 1.6))
		"pl_martelo", "pl_queijo", "pl_trigo":
			joint.rotation = -(0.03 + 0.09 * push) * sin(t * 1.9) - 0.7 * stir * sin(thing.since() * 9.0)
		"barco":
			joint.position.y = _rest(thing) + sin(t * 1.1) * 1.1
			joint.rotation = 0.018 * sin(t * 0.8) + 0.06 * stir * sin(thing.since() * 4.0)
		"galo":
			if fposmod(t, 6.5) < delta:
				thing.facing = -thing.facing
			joint.scale.x = move_toward(joint.scale.x, thing.facing, delta * 5.0)
			joint.rotation = 0.05 * push * sin(t * 2.7) + 0.25 * stir * sin(thing.since() * 8.0)


## Altura em que a peça descansa (guardada na primeira vez que ela se mexe).
func _rest(thing: FarmThing) -> float:
	if not thing.has_meta("rest"):
		thing.set_meta("rest", thing.joint.position.y)
	return float(thing.get_meta("rest"))


## A família nada devagar, vai e volta, e todo mundo sobe e desce na água.
func _swim(near: Rect2) -> void:
	var time := _life.wind.time
	for index: int in _ducks.size():
		var duck := _ducks[index]
		var turn := fposmod((time - (index * 1.35 + 0.95 if index else 0.0)) / DUCK_LAP, 1.0) * 2.0
		var going := turn < 1.0
		var part := lerpf(DUCKS.x, DUCKS.y, turn if going else 2.0 - turn)
		var at := _life.land.on_river(part, 0.12 + sin(time * 0.35 - index * 0.5) * 0.22)
		if not near.has_point(at):
			duck.visible = false
			continue
		duck.visible = true
		duck.spot = FarmLife.to_plan(at)
		var joy := time - duck.glad
		duck.pose(("patinho" if index else "pata") + ("" if going else "_volta"), sin(time * 2.3 + index * 1.3) * 0.6 + (absf(sin(joy * 8.0)) * 6.0 * exp(-joy * 2.0) if joy < 2.0 else 0.0), Vector2.ONE, sin(time * 2.3 + index * 1.3 + 0.8) * 0.045)


## A bolinha do quintal: o Tiro (ou o dedo) empurra, ela quica, rola e para.
func _bounce(delta: float) -> void:
	var away := _ball.spot - _life.dog_spot
	if away.length() < 34.0 and _ball.high < 8.0:
		_kick(away.angle() + (randf() - 0.5) * 0.6)
	var height := _ball.high / 0.40825 + _roll.y * delta
	_ball.spot += Vector2(_roll.x, _roll.z) * delta
	_roll.y -= 520.0 * delta
	if height < 0.0:
		height = 0.0
		_roll.y = -_roll.y * 0.5 if _roll.y < -50.0 else 0.0
	var drag := exp(-delta * (0.3 if height > 0.0 else 1.1))
	_roll.x *= drag
	_roll.z *= drag
	if (_ball.spot.x < -900.0 and _roll.x < 0.0) or (_ball.spot.x > -480.0 and _roll.x > 0.0):
		_roll.x *= -0.7
	if (_ball.spot.y < -200.0 and _roll.z < 0.0) or (_ball.spot.y > 30.0 and _roll.z > 0.0):
		_roll.z *= -0.7
	_ball.pose("bolinha", height * 0.40825, Vector2.ONE, _ball.lean - (_roll.x - _roll.z) * 0.7071 * delta / 13.0)


func _kick(angle: float) -> void:
	var push := 190.0 + randf() * 80.0
	_roll = Vector3(cos(angle) * push, 120.0, sin(angle) * push)


## De tempos em tempos um peixe pula na lagoa.
func _leap(delta: float, near: Rect2) -> void:
	var lake := FarmLife.to_room(Vector3(1760, 0, -160))
	if not near.has_point(lake):
		return
	if _jump.part >= 1.0:
		_jump.wait -= delta
		if _jump.wait > 0.0:
			return
		_jump = {"wait": 5.0 + randf() * 6.0, "part": 0.0, "spot": Vector2(1740.0 + randf() * 60.0, -120.0 - randf() * 70.0), "way": 1.0 if randf() < 0.5 else -1.0}
		_dive(_leap_at(0.0), 0.6)
		return
	_jump.part = minf(1.0, _jump.part + delta * 1.15)
	if _jump.part >= 1.0:
		_dive(_leap_at(1.0), 1.0)


func _leap_at(part: float) -> Vector2:
	var across: float = (part - 0.5) * 65.0 * float(_jump.way)
	return FarmLife.to_room(Vector3(_jump.spot.x + across, 0, _jump.spot.y - across))


func _dive(at: Vector2, strength: float) -> void:
	air_bits.splash(at, strength)
	_life.land.ripple(at, strength)


# --- Desenho na hora ---

func _draw_water(layer: ParkLayer) -> void:
	var time := _life.wind.time
	var seen := _life.view().grow(40.0)
	var far := seen.size.x > FAR
	for index: int in 0 if far else _stones.size():
		var at := Vector2(_stones[index][0], _stones[index][1])
		if seen.has_point(at):
			var size: float = float(_stones[index][2]) / 42.0
			for ring: int in 2:
				var part := fposmod(time * 0.22 + index * 0.37 + ring * 0.5, 1.0)
				_ring(layer, at - Vector2(0, 2), size * (0.8 + part * 0.55), 0.46 * (1.0 - part) * minf(1.0, part * 5.0))
	for index: int in 5:
		var turn := time * (0.22 + 0.05 * (index % 3)) + index * 1.9
		var wide := 70.0 + index * 24.0
		var spot := SCHOOL + Vector2((index % 3 - 1) * 50.0 + 20.0 + cos(turn) * wide, (index % 2) * 70.0 + 20.0 + sin(turn) * wide * 0.8)
		var at := FarmLife.to_room(Vector3(spot.x, 0, spot.y))
		if seen.has_point(at):
			var ahead := Vector2(-sin(turn) - cos(turn) * 0.8, (-sin(turn) + cos(turn) * 0.8) * 0.577)
			layer.stamp(_life.atlas, _life.region("peixe"), at, _life.region("peixe").size / 5.0, ahead.angle() + 0.75 + sin(time * 7.0 + index * 1.9) * 0.08, 0.8, Color(0.05, 0.24, 0.30, 0.42))
	layer.draw_set_transform(Vector2.ZERO)
	for lily: Array in _lilies:
		if seen.has_point(lily[1]):
			var sway := sin(time * 0.8 + lily[4])
			var at: Vector2 = lily[1] + Vector2(sway * 2.1, sway * -0.3)
			if not far:
				_ring(layer, at + Vector2(0, 3), 0.85 + 0.08 * sway, 0.24)
			layer.stamp(_life.atlas, _life.region(lily[0]), at, lily[2], lily[3] + sway * 0.03, 1.0, Color.WHITE)
	layer.draw_set_transform(Vector2.ZERO)
	if far:
		return
	var boat := FarmLife.to_room(Vector3(BOAT.x, 0, BOAT.y))
	if seen.has_point(boat):
		for ring: int in 2:
			var part := fposmod(time * 0.3 + ring * 0.5, 1.0)
			_ring(layer, boat, 1.6 + part * 0.6, 0.34 * (1.0 - part))
	for index: int in _ducks.size():
		var duck := _ducks[index]
		if duck.visible:
			var way := 1.0 if duck.art.ends_with("_volta") else -1.0
			for ring: int in 2:
				var part := fposmod(time * 0.55 + index * 0.3 + ring * 0.5, 1.0)
				_ring(layer, duck.position + Vector2(way * 5.6 * part, -1.0), (0.68 if index else 0.87) * (0.6 + part * 0.9), 0.55 * (1.0 - part))


func _ring(layer: ParkLayer, at: Vector2, size: float, alpha: float) -> void:
	_life.draw_pose(layer, "onda", at, 1.0, Vector2.ONE * size, 0.0, Color(1, 1, 1, alpha))
	layer.draw_set_transform(Vector2.ZERO)


func _draw_air(layer: ParkLayer) -> void:
	var time := _life.wind.time
	var seen := _life.view().grow(40.0)
	for flag: Array in _flags:
		var at: Vector2 = flag[1]
		if not seen.has_point(at) or not _life.owns(flag[4]):
			continue
		var push := _life.wind.at(at.x * 2.0 - 1200.0)
		var size: Vector2 = flag[2]
		if flag[0] == "fio":
			layer.draw_set_transform(at, flag[3])
			layer.draw_texture_rect_region(_life.atlas, Rect2(Vector2.ZERO, size), _life.region(flag[0]))
			if flag[4] == "week_training" and at.x < LAMPS_UNTIL:
				_draw_lamp(layer, at + Vector2.from_angle(flag[3]) * size.x * 0.5 + Vector2(0, 2.5), time)
		else:
			var flap := sin(time * 5.2 + at.x * 0.5) * (0.06 + 0.16 * push)
			layer.draw_set_transform(at, float(flag[3]) + flap, Vector2(1.0, 0.92 + 0.08 * cos(time * 5.2 + at.x * 0.5)))
			layer.draw_texture_rect_region(_life.atlas, Rect2(Vector2(-size.x * 0.5, 0), size), _life.region(flag[0]))
	layer.draw_set_transform(Vector2.ZERO)
	_draw_house(layer, time, seen)
	for lamp: FarmThing in _lamps:
		if lamp.visible and seen.has_point(lamp.position):
			var warm := 0.82 + 0.1 * sin(time * 3.1 + lamp.phase) + 0.08 * sin(time * 7.3 + lamp.phase)
			var at := lamp.position + lamp.joint.position + Vector2(0, 9).rotated(lamp.joint.rotation)
			layer.draw_texture_rect(_life.dot, Rect2(at - Vector2(24, 24), Vector2(48, 48)), false, Color(1.0, 0.76, 0.36, 0.34 * warm))
	for one: Array in WARM:
		if seen.has_point(one[1]) and _life.owns(one[0]):
			var radius: float = one[2]
			layer.draw_texture_rect(_life.dot, Rect2(one[1] - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, Color(1.0, 0.74, 0.32, 0.24 * (0.84 + 0.1 * sin(time * 3.1 + radius) + 0.06 * sin(time * 7.3))))
	for one: Array in CHIMNEYS:
		if seen.grow(60.0).has_point(one[1]) and _life.owns(one[0]):
			_smoke(layer, one[1], one[2], time)
	if _life.owns("mill"):
		_flour(layer, seen, time)
	air_bits.draw(layer, seen, seen.size.x > FAR)
	layer.draw_set_transform(Vector2.ZERO)
	if _jump.part < 1.0:
		var part: float = _jump.part
		var up := 61.0 * 2.4 * part * (1.0 - part)
		layer.stamp(_life.atlas, _life.region("peixe"), _leap_at(part) - Vector2(0, up * 0.5), _life.region("peixe").size / 3.0 * Vector2(-1.0 if _jump.way < 0.0 else 1.0, 1.0), -(0.5 - part * 2.0) * float(_jump.way), 1.0, Color(1, 1, 1, minf(1.0, minf(part * 9.0, (1.0 - part) * 9.0))))
		layer.draw_set_transform(Vector2.ZERO)


## Lâmpada do varal do quintal: a bolinha quente e o halo que respira.
func _draw_lamp(layer: ParkLayer, at: Vector2, time: float) -> void:
	layer.draw_set_transform(at)
	var glow := 0.3 * (0.72 + 0.18 * sin(time * 2.0 + at.x * 0.13))
	layer.draw_texture_rect(_life.dot, Rect2(-11, -11, 22, 22), false, Color(1.0, 0.78, 0.36, glow))
	layer.draw_circle(Vector2.ZERO, 2.3, Color(0.8, 0.52, 0.24))
	layer.draw_circle(Vector2.ZERO, 1.8, Color(1.0, 0.91, 0.62))


## Fumaça da chaminé e a luz das janelas.
func _draw_house(layer: ParkLayer, time: float, seen: Rect2) -> void:
	if not seen.intersects(Rect2(_chimney - Vector2(60, 180), Vector2(120, 330))):
		return
	var party := exp(-_cheer * 0.9) * (0.5 + 0.5 * sin(_cheer * 14.0))
	for one: Array in _windows:
		var glow := 0.13 + 0.03 * sin(time * 1.7 + one[0]) + 0.02 * sin(time * 4.3) + 0.4 * party
		var radius := float(one[2]) * 1.9
		layer.draw_texture_rect(_life.dot, Rect2(float(one[0]) - radius, float(one[1]) - radius, radius * 2.0, radius * 2.0), false, Color(1.0, 0.82, 0.42, glow))
	_smoke(layer, _chimney, 1.0, time)


## Sai redonda da chaminé, sobe, cresce e deita com o vento.
func _smoke(layer: ParkLayer, from: Vector2, big: float, time: float) -> void:
	var push := _life.wind.at(from.x * 2.0 - 1200.0)
	for index: int in PUFFS:
		var age := fposmod(time * 0.105 + float(index) / PUFFS + from.x * 0.01, 1.0)
		var at := from + Vector2(age * age * (30.0 + 44.0 * push) + sin(time * 0.9 + index * 2.1) * 3.5 * age, -age * 80.0) * big
		var radius := (5.0 + age * 19.0) * big
		layer.draw_texture_rect(_life.dot, Rect2(at - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, Color(1.0, 0.975, 0.92, 0.5 * smoothstep(0.0, 0.14, age) * pow(1.0 - age, 1.2)))


## Pozinho de farinha que sobe na porta do moinho.
func _flour(layer: ParkLayer, seen: Rect2, time: float) -> void:
	for index: int in 4:
		var age := fposmod(time * 0.16 + index / 4.0, 1.0)
		var at := FarmLife.to_room(Vector3(-2130.0 + 14.0 * sin(time + index * 2.0), 58.0 + 44.0 * age, -212.0 - 20.0 * age))
		if seen.has_point(at):
			var radius := 2.5 + 4.0 * age
			layer.draw_texture_rect(_life.dot, Rect2(at - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, Color(1.0, 0.98, 0.9, 0.42 * smoothstep(0.0, 0.2, age) * (1.0 - age)))


# --- O dedo ---

func tap(point: Vector2) -> bool:
	if wild.tap(point) or herd.tap(point):
		Haptics.tap()
		return true
	for duck: FarmActor in _ducks:
		if duck.touched(point):
			duck.glad = _life.wind.time
			air_bits.hearts(duck.position - Vector2(0, duck.tall), 2)
			Haptics.tap()
			return true
	if _ball.touched(point):
		_kick(randf() * TAU)
		Haptics.tap()
		return true
	for index: int in range(_things.size() - 1, -1, -1):
		if _things[index].touched(point):
			_things[index].react()
			Haptics.tap()
			return true
	for one: Array in _windows:
		if point.distance_to(Vector2(one[0], one[1])) < 16.0:
			_cheer = 0.0
			Haptics.tap()
			return true
	return false
