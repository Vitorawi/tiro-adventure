class_name FarmCritters
extends Node2D
## Os bichinhos e as coisas que se mexem no Sítio: borboletas, abelhas, libélulas, peixes, a pata com os patinhos,
## bandeirinhas, fumaça, balanço, moinho, cata-vento... O que está longe da tela não é calculado nem desenhado.

const WINGS := ["azul", "rosa", "amarela", "abelha", "libelula"]
const PUFFS := 9
## Onde cada coisa gira: parte da largura e da altura do desenho.
const PIVOTS := {
	"rotor": Vector2(0.5, 0.5), "cata_roda": Vector2(0.5, 0.5), "sino": Vector2(0.5, 0.0), "florida": Vector2(0.5, 0.0),
	"balanco": Vector2(0.5, 0.0), "porteira_solto": Vector2(0.5, 0.0), "burro0_solto": Vector2(0.75, 0.05), "barco": Vector2(0.5, 0.62),
}
const DUCKS := Vector2(0.27, 0.54)  # trecho do rio onde a família nada
const LAMPS_UNTIL := 800.0  # os fios do quintal à esquerda daqui são o varal de lâmpadas; os outros, a guirlanda
const STILL := ["grade"]

## O que passa por cima de todo mundo (borboletas, fumaça, bandeirinhas).
var air := ParkLayer.new()

var _life: FarmLife
var _things: Array[FarmThing] = []
var _wings: Array = []  # [desenho, lugar no chão, altura, tamanho, fase]
var _flags: Array = []
var _fish: Array = []
var _lilies: Array = []
var _ducks: Array[FarmThing] = []
var _windows: Array = []
var _chimney := Vector2.ZERO
var _cheer := 9.0  # segundos desde o toque nas janelas


func setup(life: FarmLife, data: Dictionary) -> void:
	_life = life
	name = "FarmCritters"
	y_sort_enabled = true
	_windows = data.windows
	_chimney = Vector2(data.chimney[0], data.chimney[1])
	var rooster := false
	for one: Array in data.alive:
		var art := str(one[0])
		var at := Vector2(one[1], one[2])
		var size := Vector2(one[5], one[6])
		var family := art.trim_suffix("0").trim_suffix("1")
		if family in WINGS:
			_wings.append([family, at, -float(one[4]) - size.y * 0.5, size.y, at.x * 0.37 + at.y * 0.11])
		elif art.begins_with("flamula") or art == "fio":
			_flags.append([art, at + Vector2(float(one[3]) if art == "fio" else 0.0, one[4]), size, float(one[9]), str(one[10])])
		elif art == "peixe":
			_fish.append([at + Vector2(0, FarmLand.WATER_DROP), size, at.x * 0.21])
		elif art == "ninfeia" or art == "folha":
			_lilies.append([art, at + Vector2(float(one[3]) + size.x * 0.5, float(one[4]) + size.y * 0.5), size, float(one[9]), at.y * 0.1])
		elif art == "galo" and rooster:
			continue  # o galo do telhado vem duas vezes na lista (um para cada lado)
		else:
			rooster = rooster or art == "galo"
			_add_thing(one)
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
	if thing.kind in ["pata", "patinho_volta"]:
		_ducks.append(thing)
	elif not thing.kind in STILL:
		_things.append(thing)


func advance(delta: float, seen: Rect2) -> void:
	_cheer += delta
	var near := seen.grow(90.0)
	for thing: FarmThing in _things:
		if thing.visible and near.has_point(thing.position):
			_move(thing, delta)
	var swim := _life.wind.time * 0.0035
	for index: int in _ducks.size():
		_swim(_ducks[index], swim - index * 0.0062, delta)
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
		"burro0_solto":
			joint.rotation = 0.16 * sin(t * 1.9) + 0.4 * stir * sin(thing.since() * 11.0)
		"barco":
			joint.position.y = _rest(thing) + sin(t * 1.1) * 1.1
			joint.rotation = 0.018 * sin(t * 0.8) + 0.06 * stir * sin(thing.since() * 4.0)
		"chama0":
			joint.scale = Vector2(1.0 + 0.07 * sin(t * 9.0), 1.0 + 0.12 * sin(t * 7.3) + 0.05 * sin(t * 17.0))
		"galo":
			if fposmod(t, 6.5) < delta:
				thing.facing = -thing.facing
			joint.scale.x = move_toward(joint.scale.x, thing.facing, delta * 5.0)
			joint.rotation = 0.05 * push * sin(t * 2.7) + 0.25 * stir * sin(thing.since() * 8.0)
		"gato_dorme":
			joint.scale = Vector2(1.0 - 0.012 * sin(t * 1.7), 1.0 + (0.03 + 0.08 * stir) * sin(t * (1.7 + stir)))
		"pousado", "coelho0", "coelho1", "esquilo0", "ourico1", "sapo0":
			_hop(thing, t, stir)
		_:  # Feirante, burro: respiram e dão um pulinho quando tocam neles
			joint.scale = Vector2(1.0 - 0.006 * sin(t * 2.0), 1.0 + 0.011 * sin(t * 2.0))
			joint.position.y = _rest(thing) - absf(sin(thing.since() * 7.0)) * 7.0 * stir


## Altura em que a peça descansa (guardada na primeira vez que ela se mexe).
func _rest(thing: FarmThing) -> float:
	if not thing.has_meta("rest"):
		thing.set_meta("rest", thing.joint.position.y)
	return float(thing.get_meta("rest"))


## Bichinho parado que de vez em quando dá uns pulinhos ali em volta.
func _hop(thing: FarmThing, t: float, stir: float) -> void:
	var turn := fposmod(t * 0.17, 1.0)
	var leap := clampf((turn - 0.80) / 0.2, 0.0, 1.0)
	var side := -1.0 if int(floor(t * 0.17)) % 2 == 0 else 1.0
	var reach := 14.0 if thing.kind != "ourico1" else 5.0
	var along := smoothstep(0.0, 1.0, leap)
	thing.position = thing.home + Vector2(side * reach * (along - 0.5), side * 3.0 * (along - 0.5))
	var jumps := absf(sin(leap * PI * 2.0)) * (6.0 if thing.kind != "ourico1" else 1.2)
	thing.joint.position.y = _rest(thing) - jumps - absf(sin(thing.since() * 8.0)) * 9.0 * stir
	thing.joint.scale = Vector2(side, 1.0 + 0.02 * sin(t * 2.3) + jumps * 0.008)


## A família nada devagar, vai e volta, e todo mundo sobe e desce na água.
func _swim(duck: FarmThing, turn: float, delta: float) -> void:
	var lap := pingpong(turn * 10.0, 1.0)
	var at := _life.land.on_river(lerpf(DUCKS.x, DUCKS.y, lap))
	var ahead := _life.land.on_river(lerpf(DUCKS.x, DUCKS.y, pingpong(turn * 10.0 + 0.004, 1.0)))
	duck.position = at
	var stir := duck.stirred(delta)
	duck.joint.scale.x = move_toward(duck.joint.scale.x, 1.0 if ahead.x > at.x else -1.0, delta * 4.0)
	duck.joint.position.y = _rest(duck) + sin(_life.wind.time * 2.1 + duck.phase) * 0.7 - absf(sin(duck.since() * 8.0)) * 6.0 * stir


# --- Desenho na hora ---

func _draw_water(layer: ParkLayer) -> void:
	var time := _life.wind.time
	var seen := _life.view().grow(30.0)
	for fish: Array in _fish:
		var turn: float = time * 0.42 + fish[2]
		var at: Vector2 = fish[0] + Vector2(cos(turn) * 34.0, sin(turn) * 15.0)
		if seen.has_point(at):
			var ahead := Vector2(-sin(turn) * 34.0, cos(turn) * 15.0)
			layer.stamp(_life.atlas, _life.region("peixe"), at, fish[1], ahead.angle() + PI * 0.75 + 0.18 * sin(time * 7.0 + fish[2]), 0.8, Color(0.75, 0.95, 1.0, 0.62))
	for lily: Array in _lilies:
		if seen.has_point(lily[1]):
			layer.stamp(_life.atlas, _life.region(lily[0]), lily[1] + Vector2(sin(time * 0.6 + lily[4]) * 1.4, sin(time * 1.1 + lily[4]) * 0.7), lily[2], lily[3] + 0.05 * sin(time * 0.7 + lily[4]), 1.0, Color.WHITE)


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
	for wing: Array in _wings:
		_draw_wing(layer, wing, time, seen)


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
	var push := _life.wind.at(_chimney.x * 2.0 - 1200.0)
	for index: int in PUFFS:
		var age := fposmod(time * 0.13 + float(index) / PUFFS, 1.0)
		var at := _chimney + Vector2(age * age * 34.0 * (0.5 + push) + sin(time * 0.9 + index * 2.1) * 4.0 * age, -age * 82.0)
		var radius := 4.0 + age * 15.0
		layer.draw_texture_rect(_life.dot, Rect2(at - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, Color(1.0, 0.97, 0.92, 0.42 * smoothstep(0.0, 0.12, age) * (1.0 - age)))


func _draw_wing(layer: ParkLayer, wing: Array, time: float, seen: Rect2) -> void:
	var under: Vector2 = wing[1]
	if not seen.has_point(under):
		return
	var phase: float = wing[4]
	var bee: bool = wing[0] == "abelha"
	var fly := time * (0.85 if bee else 0.5) + phase
	var roam := Vector2(sin(fly) * 26.0 + sin(fly * 2.7) * 8.0, cos(fly * 1.4) * 11.0)
	var high: float = float(wing[2]) + sin(time * (3.0 if bee else 1.9) + phase) * 4.0
	var flap := int(time * (22.0 if wing[0] != "azul" and wing[0] != "rosa" and wing[0] != "amarela" else 7.0) + phase * 3.0) % 2
	var art := "%s%d" % [wing[0], flap]
	var source := _life.region(art)
	var size := Vector2(source.size.x / source.size.y, 1.0) * float(wing[3])
	var side := 1.0 if cos(fly) + cos(fly * 2.7) * 0.8 > 0.0 else -1.0
	var at := under + roam
	layer.draw_texture_rect(_life.dot, Rect2(at - Vector2(4, 2), Vector2(8, 4)), false, Color(0.25, 0.18, 0.05, 0.22))
	layer.draw_set_transform(at - Vector2(0, high), 0.15 * side, Vector2(side, 1.0))
	layer.draw_texture_rect_region(_life.atlas, Rect2(-size * 0.5, size), source)
	layer.draw_set_transform(Vector2.ZERO)


# --- O dedo ---

func tap(point: Vector2) -> bool:
	for list: Array[FarmThing] in [_things, _ducks]:
		for index: int in range(list.size() - 1, -1, -1):
			if list[index].touched(point):
				list[index].react()
				Haptics.tap()
				return true
	for one: Array in _windows:
		if point.distance_to(Vector2(one[0], one[1])) < 16.0:
			_cheer = 0.0
			Haptics.tap()
			return true
	return false
