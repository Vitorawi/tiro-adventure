class_name FarmHerd
extends Node2D
## Os bichos dos cercados, um para cada animal que a pessoa comprou: as galinhas ciscam, fogem do Tiro e vêm correndo
## atrás do milho; as vacas pastam, deitam e dormem. Pintinhos e bezerro acompanham quem já tem dois ou mais.
## Só enfeite: quem manda na produção continua sendo o `GameState`. As contas são as da prévia (animais.js), na planta.

const HEN_YARD := Rect2(-430, -1638, 380, 98)
const COW_YARD := Rect2(-1172, -1666, 344, 108)
const TROUGH := Vector2(-72, -1572)  # ninguém pisa dentro do milho
const CHICKS := 3
const COATS := {"cow_white": ["", Color.WHITE], "cow_brown": ["", Color(0.90, 0.68, 0.47)], "cow_spotted": ["p", Color.WHITE]}

var hens: Array[FarmHen] = []
var chicks: Array[FarmActor] = []
var cows: Array[FarmActor] = []
var calf: FarmActor

var _life: FarmLife
var _call := Vector3.ZERO  # onde caiu o milho e até quando elas correm para lá
var _rosters: Array = []


func setup(life: FarmLife) -> void:
	_life = life
	name = "FarmHerd"
	y_sort_enabled = true


## Confere quem mora no Sítio agora.
func refresh() -> void:
	var now := [GameState.animal_roster("chicken_coop") if _life.owns("chicken_coop") else [], GameState.animal_roster("cow_barn") if _life.owns("cow_barn") else []]
	if now == _rosters:
		return
	_rosters = now
	for one: Node in get_children():
		one.queue_free()
	hens.clear()
	chicks.clear()
	cows.clear()
	calf = null
	for id: String in now[0]:
		var hen := FarmHen.new()
		hen.color = id.trim_prefix("chicken_")
		hen.tall = 21.0
		hen.reach = 13.0
		_join(hen, hens, HEN_YARD, 90.0, "", 10.5)
		hens.append(hen)
	if hens.size() >= 2:
		for index: int in CHICKS:
			var chick := FarmActor.new()
			add_child(chick)
			chick.setup(_life, hens[0].spot + Vector2(20, index * 14), "pintinho0", 5.0)
			chicks.append(chick)
	for id: String in now[1]:
		var cow := FarmActor.new()
		cow.set_meta("coat", COATS.get(id, COATS.cow_white)[0])
		cow.tint = COATS.get(id, COATS.cow_white)[1]
		cow.tall = 44.0
		cow.reach = 26.0
		_join(cow, cows, COW_YARD, 170.0, "vaca0", 25.0)
		cows.append(cow)
	if cows.size() >= 2:
		calf = FarmActor.new()
		calf.tall = 34.0
		calf.reach = 17.0
		add_child(calf)
		calf.setup(_life, cows[0].spot + Vector2(60, 30), "bezerro", 17.0)
		calf.start("look", 0, 1)


func _join(who: FarmActor, others: Array, yard: Rect2, room_each: float, art: String, shadow: float) -> void:
	add_child(who)
	who.setup(_life, yard.get_center(), art, shadow)
	_free_spot(who, others, yard, room_each)
	who.spot = who.goal
	who.wanted_side = 1.0 if randf() < 0.5 else -1.0
	who.side = who.wanted_side
	who.start("look", _life.wind.time, 1.0 + randf() * 3.0)
	who.settle()


## Um lugar do cercado longe de onde os outros estão ou vão.
func _free_spot(who: FarmActor, others: Array, yard: Rect2, room_each: float, away := Vector2.INF) -> void:
	var best := -INF
	for _try: int in 14:
		var at := yard.position + Vector2(randf(), randf()) * yard.size
		var near := room_each
		for other: FarmActor in others:
			if other != who:
				near = minf(near, minf(_apart(other.goal, at), _apart(other.spot, at)))
		if away != Vector2.INF:
			near = minf(near, _apart(away, at))
		var note := near - (200.0 if at.distance_to(TROUGH) < 78.0 else 0.0) - at.distance_to(who.spot) * 0.12
		if note > best:
			best = note
			who.goal = at


## Distância na tela: o que conta é um não ficar na frente do outro.
static func _apart(a: Vector2, b: Vector2) -> float:
	var away := a - b
	return Vector2(away.x - away.y, (away.x + away.y) * 0.9).length() * 0.707


func advance(delta: float, seen: Rect2) -> void:
	var now := _life.wind.time
	if seen.intersects(Rect2(1230, 300, 430, 280)):
		for hen: FarmHen in hens:
			_hen(hen, now, delta)
		for index: int in chicks.size():
			_chick(chicks[index], index, now, delta)
	if seen.intersects(Rect2(960, 130, 460, 320)):
		for cow: FarmActor in cows:
			_cow(cow, now, delta)
		if calf != null:
			_calf(now, delta)


func _hen(hen: FarmHen, now: float, delta: float) -> void:
	var dog := _life.dog_spot
	var peck := 0.0
	var flap := 0.0
	var lift := 0.0
	if now < _call.z and not hen.doing in ["eat", "run"]:
		var angle := hens.find(hen) / float(hens.size()) * TAU + 0.5
		hen.goal = Vector2(_call.x, _call.y) + Vector2.from_angle(angle) * (50.0 + hens.size() * 3.0)
		hen.start("run", now, 9.0)
	elif hen.spot.distance_to(dog) < 74.0 and hen.doing != "flee":
		_free_spot(hen, hens, HEN_YARD, 220.0, dog)
		hen.start("flee", now, 6.0)
		_life.critters.air_bits.feathers(hen.spot, hen.color, 2)
	match hen.doing:
		"walk":
			if hen.walk(delta, 40.0):
				hen.start("scratch" if randf() < 0.75 else "look", now, 2.0 + randf() * 3.5)
		"run":
			flap = 0.3 + 0.3 * sin(now * 30.0 + hen.phase)
			if hen.walk(delta, 120.0):
				hen.start("eat", now, 3.0 + randf() * 1.4)
				hen.look_at_spot(Vector2(_call.x, _call.y))
		"flee":
			flap = 0.7 + 0.6 * sin(now * 34.0 + hen.phase)
			lift = absf(sin((now - hen.since) * 9.0)) * 6.5
			if hen.walk(delta, 135.0):
				hen.start("look", now, 1.4)
		_:
			hen.speed = 0.0
			var beat := now - hen.since + hen.phase
			if hen.doing == "look":
				flap = 0.9 * absf(sin(beat * 20.0)) if fposmod(beat, 4.0) < 0.5 else 0.0
			else:
				var part := fposmod(beat * (2.6 if hen.doing == "eat" else 1.5), 1.0)
				peck = pow(maxf(sin(part * TAU), 0.0), 0.7) if part < 0.5 else 0.0
				if hen.doing == "scratch" and fposmod(beat, 5.0) > 3.6:
					peck = 0.0
			if now > hen.until:
				_free_spot(hen, hens, HEN_YARD, 90.0)
				hen.start("walk", now, 20.0)
	var joy := now - hen.glad
	if joy < 0.7:
		lift += sin(joy / 0.7 * PI) * 12.0
		flap = 0.8 + 0.7 * sin(now * 36.0)
	hen.side = hen.turn_side(delta)
	hen.show_hen(lift, peck, flap, joy < 2.0 or hen.doing == "eat")


## Cada pintinho tem o lugar dele atrás da mãe e chega sempre um pouco atrasado.
func _chick(chick: FarmActor, index: int, now: float, delta: float) -> void:
	var mother := hens[0]
	var way := signf(mother.side)
	chick.goal = Vector2(mother.spot.x + way * (24.0 + index * 15.0) + sin(now * 0.7 + index * 2.0) * 7.0, mother.spot.y - way * (18.0 + index * 13.0) + cos(now * 0.6 + index) * 7.0)
	var far := chick.goal.distance_to(chick.spot)
	if chick.doing == "walk":
		if chick.walk(delta, 34.0 + far * 1.6):
			chick.doing = ""
	else:
		chick.speed = 0.0
		if far > 24.0:
			chick.doing = "walk"
	chick.spot = chick.spot.clamp(HEN_YARD.position - Vector2(14, 14), HEN_YARD.end + Vector2(14, 6))
	var walking := chick.doing == "walk"
	var pecking := not walking and fposmod(now * 1.1 + index * 0.7, 2.4) < 1.1 and fposmod(now * 4.4 + index, 1.0) < 0.5
	chick.side = chick.turn_side(delta)
	chick.pose("pintinho1" if pecking else "pintinho0", absf(sin(chick.walked / 5.0)) * 2.5 if walking else 0.0, Vector2(1.0, 1.0 + 0.04 * sin(now * 5.0 + index)))


func _cow(cow: FarmActor, now: float, delta: float) -> void:
	var dog := _life.dog_spot
	var near := cow.spot.distance_to(dog) < 175.0
	var lying := cow.doing in ["lie", "sleep"]
	var art := "vaca0"
	var tall := 1.0 + 0.009 * sin(now * 1.8 + cow.phase)
	var lift := 0.0
	if near and cow.doing == "sleep":
		cow.start("lie", now, 5.0)
	elif near and not lying and cow.doing != "like":
		cow.start("like", now, 2.5 + randf() * 2.0)
	if cow.doing == "walk":
		if cow.walk(delta, 27.0):
			cow.start(["graze", "graze", "chew", "look", "lie"].pick_random(), now, 4.0 + randf() * 6.0)
		else:
			var step := int(cow.walked / 13.0) % 4
			art = ["vaca1", "vaca0", "vaca2", "vaca0"][step]
			lift = 0.8 if step % 2 else 0.0
	else:
		cow.speed = 0.0
		match cow.doing:
			"like":
				cow.look_at_spot(dog)
				art = "vaca4"
				tall += 0.014 * sin(now * 9.0)
			"chew":
				art = "vaca4"
				tall += 0.012 * sin(now * 8.4)
			"graze":
				art = "vaca3"
				tall += 0.016 * sin(now * 5.5 + cow.phase)
		if now > cow.until:
			if cow.doing == "lie":
				cow.start("sleep", now, 10.0 + randf() * 8.0)
			else:
				_free_spot(cow, cows + ([calf] if calf != null else []), COW_YARD, 170.0)
				cow.start("walk", now, 30.0)
	var fresh := now - cow.since
	tall += 0.07 * sin(fresh * 14.0) * exp(-fresh * 5.0)
	var joy := now - cow.glad
	if joy < 0.55:
		lift += sin(joy / 0.55 * PI) * 7.0
		art = "vaca4"
	elif lying:
		art = "vaca_dorme" if cow.doing == "sleep" else "vaca_deita"
		tall += 0.014 * sin(now * 1.3 + cow.phase) if cow.doing == "sleep" else 0.0
	var flick := fposmod(now + cow.phase * 3.0, 5.0)
	var wag := 0.16 * sin(now * 1.5 + cow.phase) + (0.3 * sin(now * 7.0) if cow.doing == "like" else (0.55 * sin(flick / 0.9 * TAU) if flick < 0.9 else 0.0))
	cow.side = cow.turn_side(delta)
	cow.pose(str(cow.get_meta("coat")) + art, lift, Vector2(1.0, tall), 0.0, wag)


func _calf(now: float, delta: float) -> void:
	var mother := cows[0]
	var far := mother.spot.distance_to(calf.spot)
	if calf.doing == "walk":
		if calf.walk(delta, 74.0 if far > 190.0 else 40.0):
			calf.start("look", now, 1.5 + randf() * 3.0)
	else:
		calf.speed = 0.0
		if calf.spot.distance_to(_life.dog_spot) < 190.0:
			calf.look_at_spot(_life.dog_spot)
		if now > calf.until:
			var angle := randf() * TAU
			calf.goal = (mother.spot + Vector2(cos(angle), sin(angle) * 0.7) * (78.0 + randf() * 30.0)).clamp(COW_YARD.position, COW_YARD.end)
			calf.start("walk", now, 20.0)
	var walking := calf.doing == "walk"
	var joy := now - calf.glad
	var lift := absf(sin(calf.walked / 11.0)) * 4.0 if walking else (sin(joy / 0.6 * PI) * 11.0 if joy < 0.6 else 0.0)
	calf.side = calf.turn_side(delta)
	calf.pose("bezerro", lift, Vector2(1.0, 1.0 + 0.014 * sin(now * 2.6) - (0.05 * cos(calf.walked / 5.5) if walking else 0.0)), 0.04 * sin(calf.walked / 11.0) if walking else 0.0)


## Quem estava embaixo do dedo fica feliz; no chão do galinheiro, cai milho e todas vêm correndo.
func tap(point: Vector2) -> bool:
	var everyone: Array = [calf] if calf != null else []
	everyone.append_array(hens)
	everyone.append_array(cows)
	for who: FarmActor in everyone:
		if who.touched(point):
			who.glad = _life.wind.time
			_life.critters.air_bits.hearts(who.position - Vector2(0, who.tall), 3)
			return true
	var spot := FarmLife.to_plan(point)
	if not hens.is_empty() and HEN_YARD.grow(20.0).has_point(spot):
		var round_size := 50.0 + hens.size() * 3.0
		spot.x = clampf(spot.x, HEN_YARD.position.x + round_size, TROUGH.x - 70.0 - round_size)
		spot.y = clampf(spot.y, HEN_YARD.position.y + round_size - 24.0, HEN_YARD.end.y - round_size + 24.0)
		_call = Vector3(spot.x, spot.y, _life.wind.time + 2.4)
		_life.critters.air_bits.corn(spot)
		return true
	return false
