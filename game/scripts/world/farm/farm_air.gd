class_name FarmAir
extends RefCounted
## O que voa, cai e brilha por cima do Sítio: folhas e pétalas que a rajada leva, vaga-lumes, borboletas e abelhas de flor em
## flor, libélulas, faíscas da fogueira, coraçõezinhos, penas, milho, frutas que caem e papel picado do palco. Tudo some
## sozinho, tem limite de quantidade e só é desenhado o que está à vista. Lugares na planta (x, altura, z).

const FLOWERS := [Vector2(-15, -583), Vector2(255, -583), Vector2(-110, -755), Vector2(350, -755)]
const HIVES := [Vector2(-320, -760), Vector2(-255, -880)]
const MEADOW := [Vector2(-280, 260), Vector2(300, 800), Vector2(900, 300), Vector2(820, 900), Vector2(-760, 300), Vector2(1330, 320), Vector2(60, 470), Vector2(470, 60), Vector2(2300, 2700), Vector2(1500, 1700), Vector2(2900, 2300)]
const COLORS := ["azul", "rosa", "amarela"]
const GLOW_SPOTS := [Vector2(1640, 60), Vector2(160, -760), Vector2(1500, 420), Vector2(-880, -640)]
const DRAGONFLIES := [Vector2(230, -1110), Vector2(1000, -1020), Vector2(1620, -400), Vector2(1760, -60)]
const FIRE := Vector2(800, 1275)
const STAGE := Vector2(-880, -500)
const TREES := [[Vector2(910, -250), "orchard", Color(0.90, 0.24, 0.19)]]
const CONFETTI := [Color(0.93, 0.42, 0.34), Color(0.98, 0.78, 0.28), Color(0.36, 0.66, 0.78), Color(0.95, 0.62, 0.74)]
const GOLD := Color(1.0, 0.72, 0.30)

var _life: FarmLife
var _bits: Array[Dictionary] = []  # tudo o que nasce, vive um pouco e some
var _flyers: Array[Dictionary] = []
var _glows: Array[Dictionary] = []
var _show := 0.0  # o quanto as luzes do palco estão acesas
var _now := 0.0


func setup(life: FarmLife) -> void:
	_life = life
	for index: int in 8:
		_flyers.append({"kind": COLORS[index % 3], "speed": 95.0, "high": 46.0, "rest": 2.4, "seed": index})
	for index: int in 6:
		_flyers.append({"kind": "abelha", "speed": 150.0, "high": 28.0, "rest": 1.1, "seed": index + 20})
	for flyer: Dictionary in _flyers:
		flyer.from = _petal(flyer)
		flyer.to = flyer.from
		flyer.part = 1.0
		flyer.wait = fposmod(float(flyer.seed) * 0.37, float(flyer.rest))
		flyer.at = flyer.from
		flyer.side = 1.0
	for index: int in 22:
		_glows.append({"home": GLOW_SPOTS[index % 4], "turn": randf() * TAU, "wide": 40.0 + randf() * 190.0, "beat": randf() * 9.0, "speed": 0.1 + randf() * 0.16})


func _petal(flyer: Dictionary) -> Vector3:
	var spot: Vector2 = (FLOWERS + HIVES if flyer.kind == "abelha" else FLOWERS).pick_random()
	var angle := randf() * TAU
	var away := randf() * 40.0
	return Vector3(spot.x + cos(angle) * away, 50.0 + randf() * 8.0, spot.y + sin(angle) * away * 0.8)


# --- O que nasce ---

func hearts(at: Vector2, count: int) -> void:
	for index: int in count:
		_bits.append({"kind": "heart", "at": at, "age": -index * 0.16, "life": 1.5, "side": (index - (count - 1) / 2.0) * 9.0, "seed": randf() * 9.0})


func feathers(spot: Vector2, color: String, count: int) -> void:
	for index: int in count:
		_bits.append({"kind": "feather", "at": FarmLife.to_room(Vector3(spot.x, 26, spot.y)), "age": 0.0, "life": 2.4, "seed": randf() * 9.0,
			"tint": {"white": Color.WHITE, "brown": Color(0.86, 0.58, 0.4)}.get(color, Color(0.44, 0.43, 0.5))})


func corn(spot: Vector2) -> void:
	for index: int in 22:
		_bits.append({"kind": "corn", "at": FarmLife.to_room(Vector3(spot.x + (randf() - 0.5) * 74.0, 0, spot.y + (randf() - 0.5) * 74.0)), "high": 28.0 + randf() * 25.0, "fall": 0.0, "age": 0.0, "life": 3.6 + randf() * 2.0})


## Gotas de um mergulho.
func splash(at: Vector2, strength: float) -> void:
	for index: int in int(9 * strength):
		var angle := randf() * TAU
		_bits.append({"kind": "drop", "at": at, "high": 1.0, "fall": -(37.0 + randf() * 37.0 * strength), "push": Vector2(cos(angle), sin(angle) * 0.5) * (10.0 + randf() * 24.0), "age": 0.0, "life": 2.0, "wide": 1.0 + randf() * 1.3})


func chips(at: Vector2, count: int) -> void:
	for index: int in count:
		_bits.append({"kind": "chip", "at": at, "high": 0.0, "fall": -(20.0 + randf() * 34.0), "push": Vector2(randf() * 40.0 - 8.0, 6.0 + randf() * 8.0), "age": 0.0, "life": 2.2, "turn": randf() * TAU, "ground": 28.0})


func drop_fruit(index: int) -> void:
	var tree: Array = TREES[index]
	if _life.owns(tree[1]):
		var spot: Vector2 = tree[0]
		_bits.append({"kind": "fruit", "at": FarmLife.to_room(Vector3(spot.x + (randf() - 0.2) * 70.0, 0, spot.y + 20.0 + randf() * 50.0)), "high": 49.0, "fall": 0.0, "age": 0.0, "life": 9.0, "tint": tree[2]})


# --- O compasso ---

func advance(delta: float, seen: Rect2) -> void:
	_now = _life.wind.time
	var near := seen.grow(60.0)
	for flyer: Dictionary in _flyers:
		_fly(flyer, delta)
	# a rajada solta folhas e pétalas em algum lugar da vista
	var gust := _life.wind.at(seen.get_center().x * 2.0 - 1200.0)
	if _bits.size() < 60 and seen.size.x < 1300.0 and randf() < delta * (1.6 + 5.0 * gust):
		var land := seen.intersection(Rect2(-150, 0, 2280, 2600))
		if land.has_area():
			_bits.append({"kind": "leaf" if randf() < 0.6 else "petal", "at": land.position + Vector2(randf() * 0.9, randf()) * land.size, "high": 24.0 + randf() * 53.0, "age": 0.0, "life": 14.0, "seed": randf() * 9.0, "art": "folha%d" % (randi() % 3), "size": 0.75 + randf() * 0.4})
	var fire := FarmLife.to_room(Vector3(FIRE.x, 0, FIRE.y))
	if near.has_point(fire) and randf() < delta * 7.0:
		_bits.append({"kind": "spark", "at": fire + Vector2((randf() - 0.5) * 8.0, -16.0), "age": 0.0, "life": 1.5, "rise": 24.0 + randf() * 24.0, "seed": randf() * 9.0})
	for index: int in TREES.size():
		if randf() < delta * 0.035:
			drop_fruit(index)
	var dog := _life.dog_spot - STAGE
	var on_stage := absf(dog.x) < 125.0 and dog.y < 70.0 and dog.y > -80.0
	_show += ((1.0 if on_stage else 0.0) - _show) * (1.0 - exp(-delta * 3.0))
	if on_stage and randf() < delta * 16.0:
		_bits.append({"kind": "confetti", "at": FarmLife.to_room(Vector3(STAGE.x + (randf() - 0.5) * 230.0, 34, STAGE.y + (randf() - 0.5) * 120.0)), "high": 88.0, "age": 0.0, "life": 9.0, "seed": randf() * 9.0, "tint": CONFETTI.pick_random()})
	for index: int in range(_bits.size() - 1, -1, -1):
		if not _live(_bits[index], delta):
			_bits.remove_at(index)


## Pulos suaves de flor em flor; pousa um pouquinho e segue.
func _fly(flyer: Dictionary, delta: float) -> void:
	if flyer.part >= 1.0:
		flyer.at = flyer.from
		flyer.wait -= delta
		flyer.moving = false
		if flyer.wait > 0.0:
			return
		flyer.to = _petal(flyer)
		flyer.part = 0.0
		var across: float = flyer.to.x - flyer.from.x - flyer.to.z + flyer.from.z
		flyer.side = -1.0 if across > 0.0 else 1.0
	var from: Vector3 = flyer.from
	var to: Vector3 = flyer.to
	flyer.moving = true
	flyer.part = minf(1.0, flyer.part + delta * flyer.speed / (60.0 + Vector2(to.x - from.x, to.z - from.z).length()))
	var smooth_part := smoothstep(0.0, 1.0, flyer.part)
	var arc := sin(smooth_part * PI)
	var beat: float = flyer.seed
	flyer.at = from.lerp(to, smooth_part) + Vector3(sin(_now * 3.0 + beat) * 13.0, flyer.high + sin(_now * 5.0 + beat) * 6.0, cos(_now * 2.6 + beat) * 13.0) * arc
	if flyer.part >= 1.0:
		flyer.from = to
		flyer.wait = 0.6 + randf() * float(flyer.rest)


func _live(bit: Dictionary, delta: float) -> bool:
	bit.age += delta
	match str(bit.kind):
		"leaf", "petal":
			if bit.high > 0.8:
				bit.high -= delta * (6.5 + 4.0 * sin(bit.age * 2.0 + bit.seed))
				bit.at.x += (11.0 + 42.0 * _life.wind.at(bit.at.x * 2.0 - 1200.0)) * 0.95 * delta
				bit.at.y += 4.0 * delta
			else:
				bit.life = minf(bit.life, bit.age + 1.6)
		"spark":
			bit.at += Vector2((sin(bit.age * 6.0 + bit.seed) * 18.0 + 16.0) * 0.35, -bit.rise) * delta
		"confetti":
			bit.high -= 25.0 * delta
			return bit.high > 0.0
		"corn":
			bit.fall += 170.0 * delta
			bit.high = maxf(0.0, bit.high - bit.fall * delta)
		"fruit":
			if bit.high > 0.0 or bit.fall < -12.0:
				bit.fall += 228.0 * delta
				bit.high -= bit.fall * delta
				if bit.high < 0.0:
					bit.high = 0.0
					bit.fall = -bit.fall * 0.38 if bit.fall > 28.0 else 0.0
		"drop":
			bit.fall += 171.0 * delta
			bit.high -= bit.fall * delta
			bit.at += bit.push * delta
			return bit.high > 0.0
		"chip":
			if bit.high > -bit.ground:
				bit.fall += 135.0 * delta
				bit.high -= bit.fall * delta
				bit.at += bit.push * delta
				bit.turn += delta * 7.0
	return bit.age < bit.life


# --- O desenho ---

func draw(layer: ParkLayer, seen: Rect2, far: bool) -> void:
	_draw_warm(layer, seen)
	if far:
		return
	for index: int in MEADOW.size():
		var beat := index * 1.7
		var spot: Vector2 = MEADOW[index]
		_butterfly(layer, seen, COLORS[(index + 1) % 3], Vector3(spot.x + sin(_now * 0.31 + beat) * 150.0 + sin(_now * 1.3 + beat) * 20.0, 52.0 + sin(_now * 2.1 + beat) * 16.0, spot.y + cos(_now * 0.27 + beat * 2.0) * 130.0),
			0.5 + 0.5 * sin(_now * 15.0 + beat), -1.0 if cos(_now * 0.31 + beat) > 0.0 else 1.0)
	for flyer: Dictionary in _flyers:
		if flyer.kind == "abelha":
			var at := FarmLife.to_room(flyer.at + Vector3(0, 12, 0))
			if seen.has_point(at):
				_life.draw_pose(layer, "abelha%d" % (int(_now * 18.0 + flyer.seed) % 2), at, flyer.side, Vector2.ONE, 0.12 * sin(_now * 4.0 + flyer.seed))
		else:
			_butterfly(layer, seen, flyer.kind, flyer.at, 0.5 + 0.5 * sin(_now * (17.0 if flyer.get("moving", false) else 2.4) + flyer.seed), flyer.side)
	for index: int in DRAGONFLIES.size():
		_dragonfly(layer, seen, index)
	for bit: Dictionary in _bits:
		if bit.age >= 0.0 and seen.has_point(bit.at):
			_draw_bit(layer, bit)
	for glow: Dictionary in _glows:
		var light := maxf(0.0, sin(_now * 1.3 + glow.beat))
		if light > 0.05:
			var turn: float = glow.turn + _now * glow.speed
			var at := FarmLife.to_room(Vector3(glow.home.x + cos(turn) * glow.wide, 40.0 + 18.0 * sin(_now * 0.8 + glow.beat), glow.home.y + sin(turn * 1.3) * glow.wide * 0.8))
			if seen.has_point(at):
				_soft(layer, at, 7.5, Color(1.0, 0.88, 0.40, 0.42 * light))
				layer.draw_circle(at, 1.3, Color(1.0, 0.96, 0.62, light))


## Luz da fogueira, dos lampiões de pedra e das lâmpadas da beira do palco, que acendem mais quando o Tiro sobe nele.
func _draw_warm(layer: ParkLayer, seen: Rect2) -> void:
	var fire := FarmLife.to_room(Vector3(FIRE.x, 0, FIRE.y))
	if seen.grow(90.0).has_point(fire):
		_soft(layer, fire, 95.0, Color(GOLD, 0.24 * _flicker(1.0)), 0.56)
		_soft(layer, fire - Vector2(0, 16), 44.0, Color(GOLD, 0.40 * _flicker(2.0)))
		var frame: int = [0, 1, 2, 1][int(_now * 9.0) % 4]
		var size := 1.0 + 0.06 * sin(_now * 11.0)
		_life.draw_pose(layer, "chama0", fire + Vector2(4, -4), -1.0, Vector2.ONE * 0.68 * size, -0.1 + 0.08 * sin(_now * 8.0))
		_life.draw_pose(layer, "chama%d" % frame, fire - Vector2(0, 5), 1.0, Vector2.ONE * size, 0.05 * sin(_now * 6.0) - 0.1 * _life.wind.at(fire.x * 2.0 - 1200.0))
	for lamp: Vector2 in [Vector2(20, -482), Vector2(1420, 92)]:
		var at := FarmLife.to_room(Vector3(lamp.x, 46, lamp.y))
		if seen.has_point(at):
			_soft(layer, at, 20.0, Color(GOLD, 0.36 * _flicker(lamp.x)))
	if _life.owns("week_training") and seen.grow(60.0).has_point(FarmLife.to_room(Vector3(STAGE.x, 0, STAGE.y))):
		for index: int in 6:
			var at := FarmLife.to_room(Vector3(STAGE.x - 104.0 + index * 41.0, 32, STAGE.y + 80.0))
			_soft(layer, at, 12.0, Color(GOLD, 0.45 * (0.5 + 0.12 * sin(_now * 3.0 + index) + _show * (0.35 + 0.3 * sin(_now * 7.0 + index * 1.6)))))
			layer.draw_circle(at, 1.9, Color(1.0, 0.90, 0.58))
		if _show > 0.05:
			_soft(layer, FarmLife.to_room(Vector3(_life.dog_spot.x, 60, _life.dog_spot.y)), 48.0, Color(1.0, 0.84, 0.5, 0.26 * _show))


func _flicker(beat: float) -> float:
	return 0.84 + 0.1 * sin(_now * 3.1 + beat) + 0.06 * sin(_now * 7.3 + beat * 2.0)


func _soft(layer: ParkLayer, at: Vector2, radius: float, color: Color, flat := 1.0) -> void:
	layer.draw_texture_rect(_life.dot, Rect2(at.x - radius, at.y - radius * flat, radius * 2.0, radius * 2.0 * flat), false, color)


func _butterfly(layer: ParkLayer, seen: Rect2, color: String, at: Vector3, beat: float, side: float) -> void:
	var spot := FarmLife.to_room(at)
	if not seen.has_point(spot):
		return
	_soft(layer, FarmLife.to_room(Vector3(at.x, 2, at.z)), 4.5, Color(0.29, 0.15, 0.13, 0.18), 0.5)
	_life.draw_pose(layer, color + ("0" if beat > 0.45 else "1"), spot, side, Vector2(0.55 + 0.45 * absf(beat * 2.0 - 1.0), 1.0), 0.25 * side)


## Para no ar e dispara para o lado.
func _dragonfly(layer: ParkLayer, seen: Rect2, index: int) -> void:
	var beat := index * 1.9
	var turn := _now * 0.5 + beat
	var hop := floorf(turn)
	var part := smoothstep(0.0, 1.0, minf(1.0, (turn - hop) * 3.0))
	var from := _hover(index, hop, beat)
	var to := _hover(index, hop + 1.0, beat)
	var spot := from.lerp(to, part)
	var at := FarmLife.to_room(Vector3(spot.x, 46.0 + sin(_now * 6.0 + beat) * 2.0, spot.y))
	if seen.has_point(at):
		_soft(layer, FarmLife.to_room(Vector3(spot.x + 20.0, 0, spot.y + 20.0)), 5.5, Color(0.05, 0.2, 0.22, 0.2), 0.5)
		_life.draw_pose(layer, "libelula%d" % (int(_now * 14.0 + index) % 2), at, -1.0 if to.x - from.x < to.y - from.y else 1.0, Vector2.ONE, 0.0, Color(0.8, 0.85, 1.1) if index % 2 else Color.WHITE)


func _hover(index: int, turn: float, beat: float) -> Vector2:
	return DRAGONFLIES[index] + Vector2(sin(turn * 2.3 + beat) * (190.0 if index < 3 else 90.0), cos(turn * 3.1 + beat) * 60.0)


func _draw_bit(layer: ParkLayer, bit: Dictionary) -> void:
	var left := float(bit.life) - float(bit.age)
	match str(bit.kind):
		"heart":
			var part: float = bit.age / bit.life
			var pop := minf(1.0, part * 4.0)
			_life.draw_pose(layer, "coracao", bit.at + Vector2(bit.side * (0.4 + part) + sin(bit.age * 5.0 + bit.seed) * 2.0, -29.0 * smoothstep(0.0, 1.0, part)), 1.0, Vector2.ONE * (1.0 + 0.25 * sin(pop * PI)) * pop, 0.2 * sin(bit.age * 4.0 + bit.seed), Color(1, 1, 1, minf(1.0, (1.0 - part) * 3.0)))
		"feather":
			var part: float = bit.age / bit.life
			var at: Vector2 = bit.at + Vector2(sin(bit.age * 3.0 + bit.seed) * 8.0 + (bit.seed - 4.5) * 2.5 * part, -24.0 * sin(minf(1.0, part * 2.4) * PI / 2.0) + 32.0 * part)
			_life.draw_pose(layer, "feather", at, 1.0, Vector2.ONE, sin(bit.age * 3.0 + bit.seed) * 0.7, Color(bit.tint, minf(1.0, (1.0 - part) * 3.0)))
		"leaf":
			var flip := 0.45 + 0.55 * absf(sin(bit.age * 2.3 + bit.seed))
			_life.draw_pose(layer, bit.art, bit.at - Vector2(0, bit.high), 1.0, Vector2(flip, 1.0) * bit.size, bit.age * 1.4 * (1.0 if bit.seed > 4.0 else -1.0) + sin(bit.age * 2.0 + bit.seed), Color(1, 1, 1, minf(1.0, minf(bit.age * 3.0, left * 1.4))))
		"petal":
			_oval(layer, bit.at - Vector2(0, bit.high), 2.1 * (0.5 + 0.5 * absf(sin(bit.age * 3.0 + bit.seed))), 2.1, Color(0.98, 0.74, 0.80, minf(1.0, minf(bit.age * 3.0, left * 1.4))))
		"spark":
			layer.draw_circle(bit.at, 1.5 * (1.0 - bit.age / 1.7), Color(1.0, 0.78, 0.36, 1.0 - bit.age / 1.5))
		"confetti":
			_oval(layer, bit.at + Vector2(sin(_now * 3.0 + bit.seed) * 8.0, -bit.high), 2.1, 2.1 * (0.35 + 0.65 * absf(sin(_now * 6.0 + bit.seed))), Color(bit.tint, minf(1.0, bit.high / 8.0)))
		"corn":
			_oval(layer, bit.at - Vector2(0, bit.high), 1.5, 1.1, Color(0.98, 0.80, 0.28, minf(1.0, left * 2.0)))
		"drop":
			layer.draw_circle(bit.at - Vector2(0, bit.high), bit.wide, Color(0.92, 1.0, 0.98, 0.85))
		"chip":
			_life.draw_pose(layer, "lasca", bit.at - Vector2(0, bit.high), 1.0, Vector2.ONE * 0.8, bit.turn, Color(1, 1, 1, minf(1.0, left * 2.0)))
		"fruit":
			var fade := minf(1.0, left * 1.5)
			_soft(layer, bit.at, 5.0, Color(0.29, 0.15, 0.13, 0.3 * fade), 0.5)
			layer.draw_circle(bit.at - Vector2(0, bit.high + 3.0), 3.6, Color(bit.tint, fade))
			layer.draw_circle(bit.at - Vector2(1.0, bit.high + 4.4), 1.0, Color(1.0, 0.92, 0.82, 0.75 * fade))


func _oval(layer: ParkLayer, at: Vector2, wide: float, tall: float, color: Color) -> void:
	layer.draw_set_transform(at, 0.0, Vector2(wide, maxf(tall, 0.05)))
	layer.draw_circle(Vector2.ZERO, 1.0, color)
	layer.draw_set_transform(Vector2.ZERO)
