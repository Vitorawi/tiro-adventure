class_name FarmWild
extends Node2D
## Quem vive solto no Sítio: coelhos que vão aos pulinhos, esquilo, ouriço, o sapo que troca de folha na lagoa, passarinhos
## que pousam e fogem, o gatinho da vovó, o Feirante que acena e o burrinho dele. Contas da prévia (recantos.js,
## casa.js, portao.js), na planta: x e z em unidades dela.

const RABBITS := [[Vector2(-250, 330), Vector2(-330, 400), Vector2(-440, 420), Vector2(-520, 350), Vector2(-400, 330)],
	[Vector2(560, -640), Vector2(620, -590), Vector2(668, -660), Vector2(600, -706)], [Vector2(1250, 930), Vector2(1320, 1000), Vector2(1400, 960), Vector2(1340, 900)],
	[Vector2(1690, 2560), Vector2(1790, 2620), Vector2(1880, 2560), Vector2(1800, 2500)]]
const SQUIRREL := [Vector2(-560, -742), Vector2(-470, -660), Vector2(-372, -640), Vector2(-300, -612)]
const HEDGEHOG := [Vector2(250, -470), Vector2(310, -520), Vector2(400, -600), Vector2(440, -690), Vector2(400, -600), Vector2(310, -520)]
const PADS := [Vector2(1884, -196), Vector2(1908, -136), Vector2(1862, -104)]
const PERCHES := [Vector2(-118, 172), Vector2(96, 566), Vector2(-352, -34), Vector2(330, 568), Vector2(-240, 180), Vector2(566, 330), Vector2(-30, -70), Vector2(-420, 210), Vector2(240, 566)]
const CAT := Vector2(-318, 66)
const MERCHANT := Vector2(996, -1290)
const DONKEY := Vector2(1375, -1368)
const WATER := Vector2(20, 20)  # a água fica um degrau abaixo da grama

var _life: FarmLife
var _rabbits: Array[FarmActor] = []
var _birds: Array[FarmActor] = []
var _squirrel: FarmActor
var _hedgehog: FarmActor
var _frog: FarmActor
var _cat: FarmActor
var _merchant: FarmActor
var _donkey: FarmActor
var _dog_near := false


func setup(life: FarmLife) -> void:
	_life = life
	name = "FarmWild"
	y_sort_enabled = true
	for index: int in RABBITS.size():
		var rabbit := _add(RABBITS[index][0], "coelho0", 9.0, 24.0, 12.0)
		rabbit.since = -randf() * 2.0
		_rabbits.append(rabbit)
	_squirrel = _add(SQUIRREL[0], "esquilo0", 9.0, 22.0, 13.0)
	_hedgehog = _add(HEDGEHOG[0], "ourico0", 9.0, 15.0, 11.0)
	_frog = _add(PADS[0] + WATER, "sapo0", 0.0, 15.0, 12.0)
	for index: int in 3:
		var bird := _add(PERCHES[index], "pousado", 5.0, 12.0, 9.0)
		bird.until = 3.0 + index * 4.0
		_birds.append(bird)
	_cat = _add(CAT, "gato_dorme", 11.0, 20.0, 14.0)
	_cat.doing = "sleep"
	_cat.until = 6.0
	_merchant = _add(MERCHANT, "feirante0", 13.0, 62.0, 17.0)
	_donkey = _add(DONKEY, "burro0", 21.0, 52.0, 26.0)
	_donkey.doing = "burro0"
	_donkey.until = 6.0
	life.add_owned("week_cart", _merchant)
	life.add_owned("week_cart", _donkey)


func _add(at: Vector2, art: String, shadow: float, tall: float, reach: float) -> FarmActor:
	var one := FarmActor.new()
	add_child(one)
	one.setup(_life, at, art, shadow)
	one.tall = tall
	one.reach = reach
	return one


func advance(delta: float, seen: Rect2) -> void:
	var now := _life.wind.time
	var near := seen.grow(120.0)
	for index: int in _rabbits.size():
		if near.has_point(_rabbits[index].position):
			_rabbit(_rabbits[index], RABBITS[index], now, delta)
	if near.has_point(_squirrel.position):
		_run_squirrel(now, delta)
	if near.has_point(_hedgehog.position):
		_walk_hedgehog(now, delta)
	if near.has_point(_frog.position):
		_leap_frog(now, delta)
	if near.has_point(_cat.position):
		for bird: FarmActor in _birds:
			_bird(bird, now, delta)
		_nap_cat(now)
	if _merchant.visible and near.has_point(_merchant.position):
		_serve(now)
		_graze(now, delta)


## Senta, olha, come a cenourinha e segue aos pulinhos; se o Tiro chega perto, sai antes.
func _rabbit(rabbit: FarmActor, path: Array, now: float, delta: float) -> void:
	var step: int = rabbit.get_meta("step", 0)
	var target: Vector2 = path[(step + 1) % path.size()]
	var clock := now - rabbit.since
	var art := "coelho0"
	var lift := 0.0
	var size := Vector2.ONE
	if rabbit.doing == "hop":
		var part := clock / 0.4
		if part >= 1.0:
			rabbit.since = now
			if rabbit.spot.distance_to(target) < 14.0:
				rabbit.doing = "eat" if randf() < 0.5 else ""
				rabbit.set_meta("step", (step + 1) % path.size())
			part = 0.0
		if part < 0.2:
			art = "coelho2"
			size = Vector2(1.06, 0.92)
		else:
			var air := (part - 0.2) / 0.8
			rabbit.look_at_spot(target)
			rabbit.spot = rabbit.spot.move_toward(target, delta * 118.0)
			art = "coelho3" if air < 0.85 else "coelho2"
			lift = 10.6 * 4.0 * air * (1.0 - air)
	else:
		var eating := rabbit.doing == "eat"
		art = "coelho4" if eating else ("coelho1" if fposmod(clock, 3.4) < 1.0 else "coelho0")
		size.y = 1.0 + (0.03 * sin(now * 13.0) if eating else 0.012 * sin(now * 4.0))
		if clock > (4.2 if eating else 3.0) or rabbit.spot.distance_to(_life.dog_spot) < 90.0:
			rabbit.start("hop", now, 0.0)
	rabbit.side = rabbit.turn_side(delta)
	rabbit.pose(art, lift, size)


## Corre de uma árvore à outra em ondas, para e rói a noz.
func _run_squirrel(now: float, delta: float) -> void:
	var one := _squirrel
	var step: int = one.get_meta("step", 0)
	var way: int = one.get_meta("way", 1)
	var clock := now - one.since
	if one.doing == "run":
		var target: Vector2 = SQUIRREL[step + way]
		one.look_at_spot(target)
		one.spot = one.spot.move_toward(target, delta * 165.0)
		if one.spot.distance_to(target) < 6.0:
			step += way
			one.set_meta("step", step)
			if step + way < 0 or step + way >= SQUIRREL.size():
				one.set_meta("way", -way)
				one.start("", now, 0.0)
			elif randf() < 0.4:
				one.start("", now - 3.0, 0.0)
		var beat := fposmod(clock * 3.4, 1.0)
		one.side = one.turn_side(delta)
		one.pose("esquilo1" if beat < 0.55 else "esquilo2", 5.7 * sin(beat * PI), Vector2.ONE, (0.12 if beat < 0.55 else -0.08) * -signf(one.side))
		return
	one.side = one.turn_side(delta)
	one.pose("esquilo0", 0.0, Vector2(1.0, 1.0 + (0.025 * sin(now * 15.0) if sin(now * 2.1) > 0.0 else 0.0)))
	if clock > 5.0:
		one.start("run", now, 0.0)


## Passinho miúdo, para e cheira.
func _walk_hedgehog(now: float, delta: float) -> void:
	var one := _hedgehog
	var step: int = one.get_meta("step", 0)
	var target: Vector2 = HEDGEHOG[(step + 1) % HEDGEHOG.size()]
	var walking := fposmod(now, 6.0) < 3.8
	if walking:
		one.look_at_spot(target)
		one.spot = one.spot.move_toward(target, delta * 26.0)
		if one.spot.distance_to(target) < 3.0:
			one.set_meta("step", (step + 1) % HEDGEHOG.size())
	one.side = one.turn_side(delta)
	one.pose("ourico1" if walking and fposmod(now * 7.0, 2.0) < 1.0 else "ourico0", 0.0, Vector2(1.0, 1.0 if walking else 1.0 + 0.05 * sin(now * 12.0)), 0.035 * sin(now * 22.0) if walking else 0.0)


## O sapo coaxa numa folha e salta para a outra.
func _leap_frog(now: float, _delta: float) -> void:
	var step: int = _frog.get_meta("step", 0)
	var from: Vector2 = PADS[step] + WATER
	var to: Vector2 = PADS[(step + 1) % PADS.size()] + WATER
	var clock := now - maxf(_frog.since, 0.0)
	_frog.look_at_spot(to)
	_frog.side = _frog.wanted_side
	if clock < 5.2:
		var croaking := fposmod(clock, 2.6) > 1.2 and fposmod(clock, 2.6) < 2.1
		_frog.spot = from
		_frog.pose("sapo1" if croaking else "sapo0", 1.6, Vector2(1.0, 1.0 + (0.05 * sin(now * 16.0) if croaking else 0.0)))
		return
	var part := (clock - 5.2) / 0.55
	if part >= 1.0:
		_frog.set_meta("step", (step + 1) % PADS.size())
		_frog.since = now
		_life.land.ripple(FarmLife.to_room(Vector3(to.x, 0, to.y)), 0.5)
		return
	_frog.spot = from.lerp(to, part)
	_frog.pose("sapo2", 1.6 + 61.0 * part * (1.0 - part), Vector2.ONE, (part - 0.5) * -0.7)


## Pousam, ciscam e voam para outro canto quando o Tiro chega.
func _bird(bird: FarmActor, now: float, delta: float) -> void:
	if bird.doing != "fly" and (now > bird.until or bird.spot.distance_to(_life.dog_spot) < 85.0):
		var free: Array = PERCHES.filter(func(one: Vector2) -> bool: return _birds.all(func(other: FarmActor) -> bool: return other.goal != one))
		bird.set_meta("from", bird.spot)
		bird.goal = free.pick_random()
		bird.look_at_spot(bird.goal)
		bird.start("fly", now, 1.7)
	bird.side = bird.wanted_side
	if bird.doing == "fly":
		var part := clampf((now - bird.since) / 1.7, 0.0, 1.0)
		var smooth_part := smoothstep(0.0, 1.0, part)
		bird.spot = (bird.get_meta("from") as Vector2).lerp(bird.goal, smooth_part)
		if part >= 1.0:
			bird.start("", now, 7.0 + randf() * 10.0)
		bird.pose("voando", 2.5 + sin(smooth_part * PI) * 53.0, Vector2(1.0, 0.72 + 0.4 * sin(now * 26.0 + bird.phase)), 0.08 * sin(now * 5.0))
		return
	var pecking := maxf(0.0, sin(now * 11.0 + bird.phase)) if sin(now * 1.3 + bird.phase * 2.0) > 0.45 else 0.0
	bird.pose("pousado", 0.0, Vector2.ONE, bird.side * 0.34 * pecking)


## Dorme no sol e de vez em quando senta.
func _nap_cat(now: float) -> void:
	if now > _cat.until:
		_cat.start("sit" if _cat.doing == "sleep" else "sleep", now, (4.0 if _cat.doing == "sleep" else 12.0) + randf() * 6.0)
	var sleeping := _cat.doing == "sleep"
	var fresh := now - _cat.since
	var breath := 1.0 + (0.035 if sleeping else 0.015) * sin(now * 2.0) + 0.16 * sin(fresh * 11.0) * exp(-fresh * 5.0)
	_cat.pose("gato_dorme" if sleeping else "gato", 0.0, Vector2(2.0 - breath, breath))


## Olha a estrada, mostra uma maçã de vez em quando e acena quando o Tiro aparece.
func _serve(now: float) -> void:
	var one := _merchant
	var far := one.spot.distance_to(_life.dog_spot)
	if far < 250.0 and not _dog_near:
		_dog_near = true
		if now - one.glad > 6.0:
			one.glad = now
	elif far > 320.0:
		_dog_near = false
	var hello := now - one.glad
	var apple := now - one.since
	var art := "feirante0"
	var tall := 1.0 + 0.009 * sin(now * 2.0)
	var lift := 0.0
	var turn := 0.01 * sin(now * 0.8)
	if hello < 2.6:
		art = "feirante2" if int(hello * 5.0) % 2 else "feirante1"
		var fade := maxf(0.0, 1.0 - hello / 1.4)
		lift = absf(sin(hello * 7.0)) * 4.0 * fade
		tall += 0.035 * sin(hello * 14.0) * fade
		turn += 0.03 * sin(hello * 10.0)
	elif apple < 3.4:
		art = "feirante3"
		tall += 0.05 * sin(apple * 13.0) * exp(-apple * 4.0)
	elif apple > 11.0:
		one.since = now
	elif apple > 7.6 and apple < 8.8:
		art = "feirante2"
	one.pose(art, lift, Vector2(1.0, tall), turn)


## O burrinho come, cochila e abana o rabo.
func _graze(now: float, _delta: float) -> void:
	var one := _donkey
	if now > one.until:
		var next := "burro0" if one.doing != "burro0" else ("burro2" if randf() < 0.6 else "burro1")
		one.start(next, now, (4.0 if next == "burro0" else 7.0) + randf() * 4.0)
	if one.doing != "burro0" and one.spot.distance_to(_life.dog_spot) < 210.0:
		one.start("burro0", now, 5.0)
	var fresh := now - one.since
	var joy := now - one.glad
	var flick := fposmod(now + 2.0, 4.4)
	var wag := 0.14 * sin(now * 1.6) + (0.5 * sin(flick / 0.8 * TAU) if flick < 0.8 else 0.0) + (0.3 * sin(joy * 16.0) if joy < 1.6 else 0.0)
	var tall := 1.0 + 0.01 * sin(now * 1.7) + 0.05 * sin(fresh * 14.0) * exp(-fresh * 5.0) + (0.012 * sin(now * 6.0) if one.doing == "burro2" else 0.0)
	one.pose(one.doing, sin(joy / 0.5 * PI) * 6.0 if joy < 0.5 else 0.0, Vector2(1.0, tall), 0.0, wag)


func tap(point: Vector2) -> bool:
	var now := _life.wind.time
	for one: FarmActor in get_children():
		if not one.touched(point):
			continue
		one.glad = now
		if one in _rabbits:
			one.start("hop", now, 0.0)
		elif one == _squirrel:
			one.start("run", now, 0.0)
		elif one == _frog:
			one.since = now - 5.2
		elif one == _donkey:
			one.start("burro0", now, 5.0)
		elif one == _cat:
			one.start("sit", now, 5.0)
		elif one in _birds:
			one.until = 0.0
			return true
		_life.critters.air_bits.hearts(one.position - Vector2(0, one.tall), 3 if one.tall > 40.0 else 2)
		return true
	return false
