class_name PenYard
extends Node2D
## O quintal do abrigo (mundo de 360 de largura): cenário, lugares, animais e milho no chão. Lê o `GameState` e mostra; a
## regra é toda de lá (`cook_many`, `cook_animal`, `collect`). O que a pessoa faz vale na hora; os animais fazem a cena depois.
## Medidas e lugares: `data/pens.json`.

const DIR := "res://assets/sprites/ui/pen/"
const BACK := Vector2(439.0, 780.5)  ## o cenário inteiro, em unidades
const BACK_AT := Vector2(-39.5, 40.0)
const SKY := Color("66baf8")
const FAR_Y := 396.0  ## fileira de trás; a da frente é um pouco maior
const NEAR_Y := 528.0
const PECKS := 5
const PROUD := 0.45  ## quanto ela se abaixa atrás do ninho com ovo
const EGGS_LEFT := 0.9  ## s até ela pedir mais milho

static var _orders: Dictionary = {}  # quem mora em qual ninho, na sessão

var station := ""
var spec: Dictionary = {}
var fx: PenFx
var to_screen: Callable  ## ponto do quintal → ponto da tela
var spots: Array[PenSpot] = []
var hens: Array[PenHen] = []
var order: Array[String] = []
var look: Array[String] = []  ## o que cada uma está mostrando: hungry, feast, laying, ready
var quiet := false  ## loja aberta: some a conversa (milho pedido, placa)

var _back := Node2D.new()
var _field := Node2D.new()
var _grains: Array[Dictionary] = []
var _board: RecipeBoard
var _feed_art: Texture2D
var _tick := 0.0
var _stroll: Array[float] = []
var _reaped: Dictionary = {}  # lugar -> quando pegou o ovo


func setup(station_id: String, effects: PenFx, project: Callable) -> void:
	station = station_id
	spec = Database.pens[station_id]
	fx = effects
	to_screen = project
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_feed_art = Database.produce_texture(str(spec.feed)) if not (Database.farm_art.get("crops", {}).get(spec.feed, {}) as Dictionary).is_empty() else Database.item_icon(str(spec.feed))
	_build_back()
	_field.name = "Field"
	_field.y_sort_enabled = true
	add_child(_field)
	_board = RecipeBoard.new()
	_board.name = "RecipeBoard"
	_board.position = Vector2(float(spec.board[0]), float(spec.board[1]))
	_field.add_child(_board)
	for i in (spec.spots as Array).size():
		var spot := PenSpot.new()
		spot.position = Vector2(float(spec.spots[i][0]), float(spec.spots[i][1]))
		spot.scale = Vector2.ONE * depth(spot.position.y)
		_field.add_child(spot)
		spot.setup(i, 180.0)
		spots.append(spot)
		hens.append(null)
		look.append("")
		_stroll.append(randf_range(2.0, 5.0))
	_settle_order()
	for i in order.size():
		hens[i] = _new_hen(order[i], i)
	refresh(true)


## O cenário e, dos lados, ele mesmo espelhado (tela larga).
func _build_back() -> void:
	add_child(_back)
	var sky := Polygon2D.new()
	sky.color = SKY
	sky.polygon = PackedVector2Array([Vector2(-900, -700), Vector2(1260, -700), Vector2(1260, 60), Vector2(-900, 60)])
	_back.add_child(sky)
	var art := load(DIR + str(spec.get("back", "yard")) + ".webp") as Texture2D
	for k: int in [-1, 1, 0]:
		var sprite := Sprite2D.new()
		sprite.texture = art
		sprite.centered = false
		sprite.flip_h = k != 0
		sprite.scale = BACK / art.get_size()
		sprite.position = BACK_AT + Vector2(k * (BACK.x - 0.5), 0)
		_back.add_child(sprite)


static func depth(y: float) -> float:
	return clampf(lerpf(0.9, 1.02, (y - FAR_Y) / (NEAR_Y - FAR_Y)), 0.8, 1.08)


func _new_hen(breed: String, at: int) -> PenHen:
	var hen := PenHen.new()
	hen.name = "Hen_%d" % at
	_field.add_child(hen)
	hen.position = stand_point(at)
	hen.facing = -spots[at].side
	hen.dress(breed)
	hen.scratched.connect(func() -> void: fx.crumbs(to_screen.call(hen.position + Vector2(-hen.facing * 14.0, -2.0)), 3))
	return hen


## Onde ela fica em pé: do lado do ninho, virada para o meio do quintal.
func stand_point(i: int) -> Vector2:
	var spot := spots[i]
	return spot.position + Vector2(spot.side * 34.0, 31.0) * spot.scale.x


## Botou: fica atrás do ninho, e o ovo aparece inteiro na frente dela.
func proud_point(i: int) -> Vector2:
	var spot := spots[i]
	return spot.position + Vector2(-spot.side * 5.0, -17.0) * spot.scale.x


## A candidata da loja para ao lado do ninho vazio, para ele aparecer.
func offer_point(i: int) -> Vector2:
	var spot := spots[i]
	return spot.position + Vector2(spot.side * 80.0, 26.0) * spot.scale.x


# --- Quem mora onde ----------------------------------------------------------------------------

## Cada uma continua no ninho dela durante a sessão, mesmo que o elenco do jogo mude de ordem ao comprar.
func _settle_order() -> void:
	var roster := GameState.animal_roster(station)
	var saved: Array = _orders.get(station, [])
	var left := roster.duplicate()
	order.clear()
	for breed: String in saved:
		if breed in left:
			order.append(breed)
			left.erase(breed)
	order.append_array(left)
	_orders[station] = order.duplicate()


## Chegou alguém por fora desta tela (ferramenta de teste, presente): ganha o próximo ninho.
func _adopt() -> void:
	if GameState.animal_roster(station).size() <= order.size():
		return
	_settle_order()
	for i in mini(order.size(), spots.size()):
		if hens[i] == null:
			hens[i] = _new_hen(order[i], i)


## Índice do elenco (o que o `GameState` usa) de quem mora no ninho `i`.
func slot_of(i: int) -> int:
	if i < 0 or i >= order.size():
		return -1
	var nth := 0
	for k in i:
		if order[k] == order[i]:
			nth += 1
	var roster := GameState.animal_roster(station)
	for k in roster.size():
		if roster[k] == order[i]:
			if nth == 0:
				return k
			nth -= 1
	return -1


func batch(i: int) -> Dictionary:
	return GameState.animal_batch(station, slot_of(i))


func state_of(i: int) -> String:
	var entry := batch(i)
	if entry.is_empty():
		return "hungry"
	return "ready" if float(entry.ready_at) <= GameState.now() else "laying"


func qty_of(i: int) -> int:
	var entry := batch(i)
	var job: Dictionary = entry.get("job", {})
	return int(job.get("qty", entry.get("qty", 1)))


func hungry() -> Array[int]:
	var result: Array[int] = []
	for i in order.size():
		if state_of(i) == "hungry" and look[i] != "feast":
			result.append(i)
	return result


func ready_spots() -> Array[int]:
	var result: Array[int] = []
	for i in order.size():
		if state_of(i) == "ready":
			result.append(i)
	return result


func egg_art(i: int) -> Texture2D:
	return load(DIR + str((spec.get("eggs", {}) as Dictionary).get(order[i], "egg_white")) + ".png")


## Próximo lugar à venda (ninho vazio) ou −1.
func free_spot() -> int:
	return order.size() if order.size() < mini(GameState.animal_capacity(station), spots.size()) else -1


## Ampliação que já dá para comprar, com o lugar da placa. {} = nada.
func growth() -> Dictionary:
	if free_spot() >= 0:
		return {}
	for id in GameState.animal_pending_expansions(station):
		if GameState.requirement_error(Database.progression.upgrades[id].get("requirements", {})) == "":
			return {"id": id, "spot": GameState.animal_capacity(station)}
	return {}


# --- Mostrar o estado do jogo ------------------------------------------------------------------

## `first` = a tela acabou de abrir: tudo já no lugar.
func refresh(first: bool = false) -> void:
	_adopt()
	var capacity := mini(GameState.animal_capacity(station), spots.size())
	var next := free_spot()
	var grow := growth()
	for i in spots.size():
		var spot := spots[i]
		var kind := "home" if i < order.size() else ("nest" if i < capacity else ("grow" if int(grow.get("spot", -1)) == i else ""))
		if kind != spot.kind:
			var fresh := spot.kind in ["", "grow"] and kind == "nest" and not first
			spot.set_kind(kind)
			if fresh:
				spot.drop_in((i % 2) * 0.12)
				_dust_later(spot, 0.2 + (i % 2) * 0.12)
		if i == next and not quiet:
			spot.sign_board.put(str(GameState.animal_next_price(station)))
		elif kind == "grow" and not quiet:
			spot.sign_board.put("", "Ampliar")
		else:
			spot.sign_board.clear(first)
	_board.put(spec)
	for i in order.size():
		_sync(i, first)


func _dust_later(spot: PenSpot, seconds: float) -> void:
	if Motion.reduced or not is_inside_tree():
		return
	get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if is_instance_valid(spot):
			fx.dust(to_screen.call(spot.position)))


func _sync(i: int, first: bool = false) -> void:
	var hen := hens[i]
	if hen == null or (hen.busy() and not first) or look[i] == "feast":
		return
	var state := state_of(i)
	var was := look[i]
	if state == was:
		if state == "ready" and spots[i].tag.many != _over(i):
			_mark(i)
		return
	look[i] = state
	var spot := spots[i]
	match state:
		"laying":
			spot.put_eggs(null, 0)
			if first or Motion.reduced:
				hen.position = spot.position
				hen.low = 1.0
				hen.low_goal = 1.0
			else:
				hen.then({"do": "hop", "to": spot.position, "low": 1.0, "done": _puff.bind(i)})
			hen.sleepy = true
			hen.facing = spot.side
		"ready":
			if first or was != "laying" or Motion.reduced:
				spot.put_eggs(egg_art(i), qty_of(i))
				hen.position = proud_point(i)
				hen.facing = spot.side
				hen.low = PROUD
				hen.low_goal = PROUD
				hen.sleepy = false
			else:
				_lay(i)
		"hungry":
			spot.put_eggs(null, 0)
			hen.sleepy = false
			if hen.low > 0.5:
				hen.then({"do": "hop", "to": stand_point(i), "high": 26.0})
	_mark(i)


func _over(i: int) -> int:
	return qty_of(i) if qty_of(i) > PenSpot.SHOWN_EGGS else 0


## Os sinais por cima: um só por galinha.
func _mark(i: int) -> void:
	var spot := spots[i]
	var hen := hens[i]
	match look[i]:
		"laying":
			spot.thought.clear()
			_time_tag(i)
		"ready":
			spot.thought.clear()
			if _over(i) > 0:
				spot.tag.show_count(qty_of(i))
			else:
				spot.tag.clear()
		"hungry":
			spot.tag.clear()
			if quiet:
				spot.thought.clear()
			else:
				var since := GameState.now() - float(_reaped.get(i, 0.0))
				spot.thought.ask(_feed_art, maxf(0.15 * i, EGGS_LEFT - since), -spot.side)
		_:
			spot.tag.clear()
			spot.thought.clear()


func _time_tag(i: int) -> void:
	var entry := batch(i)
	if entry.is_empty():
		return
	var left := maxf(0.0, float(entry.ready_at) - GameState.now())
	var total := maxf(1.0, float((entry.get("job", {}) as Dictionary).get("seconds", GameState.recipe_seconds(str(spec.recipe)))))
	var words := TimeText.short(ceili(left)) if left < 60.0 else ("%d min" % ceili(left / 60.0) if left < 3600.0 else TimeText.short(int(left)))
	spots[i].tag.show_time(words, 1.0 - left / total, egg_art(i))


# --- Milho -------------------------------------------------------------------------------------

## O milho cai em `at` e as galinhas `who` vêm comer. A regra já rodou (o lote começou no `GameState`).
func feast(who: Array[int], from_screen: Vector2, at: Vector2 = Vector2.INF) -> void:
	# Casa cheia: um montinho para cada fileira, senão uma esconde a outra.
	if not at.is_finite() and who.size() > 1 and spots.size() > 2 and spots[2].kind != "":
		var rows: Array = [[] as Array[int], [] as Array[int]]
		for i in who:
			(rows[0 if i < 2 else 1] as Array[int]).append(i)
		for r in 2:
			if not (rows[r] as Array).is_empty():
				_feast(rows[r], from_screen, Vector2(180.0, spots[r * 2].position.y + 40.0) if (rows[r] as Array).size() > 1 else at)
		return
	_feast(who, from_screen, at)


func _feast(who: Array[int], from_screen: Vector2, at: Vector2) -> void:
	var center := at if at.is_finite() else Vector2(float(spec.feast[0]), float(spec.feast[1]))
	if who.size() == 1 and not at.is_finite():
		# Uma só: o milho cai na frente dela.
		center = stand_point(who[0]) + Vector2(spots[who[0]].side * 50.0, 6.0)
	center = Vector2(clampf(center.x, 74.0, 286.0), clampf(center.y, FAR_Y + 18.0, NEAR_Y + 50.0))
	if Motion.reduced:
		for i in who:
			look[i] = ""
			hens[i].halt()
			_sync(i, true)
		return
	_throw(from_screen, center, who.size() * PECKS)
	# Quem está à esquerda come pela esquerda.
	var line := who.duplicate()
	line.sort_custom(func(a: int, b: int) -> bool: return hens[a].position.x < hens[b].position.x)
	var seat := [0, 0]
	for k in line.size():
		var i: int = line[k]
		var left_side := k < ceili(line.size() / 2.0) if line.size() > 1 else hens[i].position.x < center.x
		var row: int = seat[0 if left_side else 1]
		seat[0 if left_side else 1] += 1
		var hen := hens[i]
		look[i] = "feast"
		_mark(i)
		hen.halt()
		hen.sleepy = false
		hen.peek()
		var place := center + Vector2((-73.0 if left_side else 73.0) + (6.0 if left_side else -6.0) * row, 3.0 + 25.0 * row)
		if hen.low > 0.5:
			hen.then({"do": "hop", "to": stand_point(i), "high": 24.0, "time": 0.3})
		hen.then({"do": "wait", "time": 0.12 + k * 0.07})
		hen.then({"do": "walk", "to": place, "run": true})
		hen.then({"do": "face", "to": 1.0 if left_side else -1.0})
		hen.then({"do": "eat", "n": PECKS})
		hen.then({"do": "run", "call": hen.smile.bind(0.7)})
		hen.then({"do": "wait", "time": 0.12})
		hen.then({"do": "walk", "to": stand_point(i), "run": true})
		hen.then({"do": "hop", "to": spots[i].position, "low": 1.0, "done": _nestle.bind(i)})
		if not hen.pecked.is_connected(_on_peck.bind(hen)):
			hen.pecked.connect(_on_peck.bind(hen))


func _nestle(i: int) -> void:
	look[i] = "laying"
	hens[i].sleepy = true
	hens[i].facing = spots[i].side
	hens[i].kick(-4.0)
	_puff(i)
	_mark(i)
	_sync(i)


## Palha que voa quando ela se ajeita.
func _puff(i: int) -> void:
	fx.feathers(to_screen.call(spots[i].position + Vector2(0, -26)), 3)


func _throw(from_screen: Vector2, center: Vector2, n: int) -> void:
	var from := (to_screen.call(Vector2.ZERO) as Vector2)
	var zoom := ((to_screen.call(Vector2(100, 0)) as Vector2).x - from.x) / 100.0
	var start := (from_screen - from) / maxf(zoom, 0.001)
	for k in n:
		var a := randf() * TAU
		var r := sqrt(randf())
		var sprite := Sprite2D.new()
		sprite.texture = load(DIR + "grain.png")
		sprite.scale = Vector2.ONE * ART_GRAIN
		sprite.rotation = randf() * TAU
		sprite.visible = false
		_field.add_child(sprite)
		_grains.append({"node": sprite, "from": start + Vector2(randf_range(-8, 8), randf_range(-6, 6)),
			"to": center + Vector2(cos(a) * r * (20.0 + n * 0.9), sin(a) * r * (8.0 + n * 0.35)), "t": -k * 0.018, "time": randf_range(0.36, 0.46),
			"high": randf_range(60, 110), "eaten": false, "age": 0.0})


const ART_GRAIN := 0.3


## O grão mais perto do bico some.
func _on_peck(hen: PenHen) -> void:
	var beak := hen.position + Vector2(hen.facing * 60.0 * hen.size_now, -3.0)
	var best := -1
	var near := INF
	for k in _grains.size():
		if bool(_grains[k].eaten) or float(_grains[k].t) < float(_grains[k].time):
			continue
		var d := ((_grains[k].node as Sprite2D).position - beak).length_squared()
		if d < near:
			near = d
			best = k
	if best < 0:
		return
	_grains[best].eaten = true
	var at := (_grains[best].node as Sprite2D).position
	fx.crumbs(to_screen.call(at), 2)


func _step_grains(dt: float) -> void:
	for g: Dictionary in _grains:
		var node := g.node as Sprite2D
		g.t = float(g.t) + dt
		if float(g.t) < 0.0:
			continue
		node.visible = true
		if bool(g.eaten):
			node.scale = node.scale.move_toward(Vector2.ZERO, dt * 3.2)
			continue
		var u := float(g.t) / float(g.time)
		if u < 1.0:
			var from: Vector2 = g.from
			var to: Vector2 = g.to
			var p := from.lerp(to, u)
			node.position = Vector2(p.x, to.y)
			node.offset = Vector2(0, (p.y - to.y - 4.0 * float(g.high) * u * (1.0 - u)) / ART_GRAIN).rotated(-node.rotation)
		else:
			# um quique e fica
			var b := clampf((u - 1.0) / 0.4, 0.0, 1.0)
			node.position = g.to
			node.offset = Vector2(0, -sin(b * PI) * 6.0 / ART_GRAIN).rotated(-node.rotation)
			g.age = float(g.age) + dt
			if float(g.age) > 7.0:
				g.eaten = true  # ninguém comeu este: some
	for g: Dictionary in _grains:
		if bool(g.eaten) and (g.node as Sprite2D).scale.x <= 0.01:
			(g.node as Sprite2D).queue_free()
	_grains = _grains.filter(func(g: Dictionary) -> bool: return not (bool(g.eaten) and (g.node as Sprite2D).scale.x <= 0.01))


# --- Ovos --------------------------------------------------------------------------------------

## O tempo acabou com a tela aberta: ela se levanta gritando e mostra o que botou.
func _lay(i: int) -> void:
	var hen := hens[i]
	var spot := spots[i]
	hen.sleepy = false
	hen.kick(4.0)
	hen.then({"do": "wait", "time": 0.2 + 0.55 * i})
	hen.then({"do": "hop", "to": proud_point(i), "high": 46.0, "time": 0.5, "low": PROUD})
	hen.then({"do": "run", "call": func() -> void:
		spot.put_eggs(egg_art(i), qty_of(i), true)
		fx.spark(to_screen.call(spot.egg_point() + Vector2(-14, -12)))
		fx.spark(to_screen.call(spot.egg_point() + Vector2(16, -4)), 0.15)
		_mark(i)
		talk(i)})
	hen.then({"do": "face", "to": spot.side})
	hen.then({"do": "joy", "n": 2})


## Pegou o ovo do ninho `i`: `n` ovos foram para o cesto (0 = não coube nenhum).
func reaped(i: int, n: int) -> void:
	var spot := spots[i]
	var hen := hens[i]
	if n <= 0:
		spot.shake()
		return
	fx.eggs(egg_art(i), n, to_screen.call(spot.egg_point()))
	if state_of(i) == "ready":
		spot.put_eggs(egg_art(i), qty_of(i))  # o resto espera aqui
		return
	spot.put_eggs(null, 0)
	_reaped[i] = GameState.now()
	look[i] = "hungry"
	hen.halt()
	hen.sleepy = false
	hen.low_goal = 0.0
	if Motion.reduced:
		hen.position = stand_point(i)
	else:
		hen.then({"do": "joy", "n": 1})
		hen.then({"do": "hop", "to": stand_point(i), "high": 30.0})
	hen.smile()
	_mark(i)


# --- Conversa ----------------------------------------------------------------------------------

func talk(i: int) -> void:
	var hen := hens[i]
	hen.cluck()
	fx.say(PenHen.CALLS[randi() % PenHen.CALLS.size()], to_screen.call(hen.crown() + Vector2(0, 6)))


## Carinho: pulinho, sorriso e corações.
func pet(i: int) -> void:
	var hen := hens[i]
	hen.smile(1.0)
	hen.peek(1.6)
	fx.hearts(to_screen.call(hen.crown()), 3)
	if hen.busy():
		return
	if hen.low > 0.5:
		hen.kick(4.5)
		return
	hen.then({"do": "joy", "n": 1})
	hen.then({"do": "run", "call": talk.bind(i)})


## Boas-vindas: uma cumprimenta depois da outra.
func greet() -> void:
	if Motion.reduced:
		return
	for i in order.size():
		if look[i] == "laying":
			hens[i].peek(1.6 + i * 0.2)
			hens[i].kick(2.6)
		elif look[i] != "":
			hens[i].then({"do": "wait", "time": 0.1 + 0.16 * i})
			hens[i].then({"do": "joy", "n": 1})
	for i in order.size():
		if look[i] != "laying":
			get_tree().create_timer(0.3 + 0.16 * i).timeout.connect(func() -> void:
				if is_inside_tree() and i < hens.size() and hens[i] != null:
					talk(i))
			break


## Quem o dedo pegou (a da frente ganha), ou −1.
func hen_at(point: Vector2) -> int:
	var best := -1
	for i in order.size():
		if hens[i] != null and hens[i].hit(point) and (best < 0 or hens[i].position.y > hens[best].position.y):
			best = i
	return best


func spot_at(point: Vector2) -> int:
	var best := -1
	for i in spots.size():
		if spots[i].kind != "" and spots[i].hit(point) and (best < 0 or point.distance_squared_to(spots[i].position) < point.distance_squared_to(spots[best].position)):
			best = i
	return best


# --- Moradora nova -----------------------------------------------------------------------------

## Comprou: a candidata vira moradora do ninho `i`.
func move_in(i: int, hen: PenHen) -> void:
	order.append(hen.breed)
	_orders[station] = order.duplicate()
	hens[i] = hen
	hen.name = "Hen_%d" % i
	hen.curious = true
	hen.scratched.connect(func() -> void: fx.crumbs(to_screen.call(hen.position + Vector2(-hen.facing * 14.0, -2.0)), 3))
	look[i] = "hungry"
	_reaped[i] = GameState.now() + 0.9
	spots[i].set_kind("home")


## Chegou ao chão pela primeira vez: já pode pedir milho.
func settled(i: int) -> void:
	look[i] = ""
	_sync(i)


# --- Um quadro ---------------------------------------------------------------------------------

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_step_grains(dt)
	for i in order.size():
		var hen := hens[i]
		if hen == null:
			continue
		hen.size_now = depth(hen.position.y)
		var spot := spots[i]
		# Os sinais seguem a galinha (estão dentro do lugar, que tem a própria escala).
		# Do lado de fora do quintal: dois pensamentos nunca ficam um em cima do outro.
		spot.thought.position = (hen.crown() + Vector2(-spot.side * (31.0 if hen.facing == -spot.side else 37.0), 3.0) - spot.position) / spot.scale.x
		spot.tag.position = Vector2(0, 35.0)
		if look[i] == "hungry" and not hen.busy() and not Motion.reduced:
			_stroll[i] -= dt
			if _stroll[i] <= 0.0:
				_stroll[i] = randf_range(3.0, 6.5)
				_wander(i)
	_tick += dt
	if _tick >= 0.25:
		_tick = 0.0
		for i in order.size():
			_sync(i)
			if look[i] == "laying":
				_time_tag(i)


## Com fome ela passeia, cisca e bica o chão, sem esbarrar em ninguém. Bando pequeno usa o quintal todo.
func _wander(i: int) -> void:
	var hen := hens[i]
	var home := stand_point(i)
	var wide := order.size() <= 2 and spots[mini(2, spots.size() - 1)].kind == ""
	for attempt in 6:
		var to := home + (Vector2(spots[i].side * randf_range(-24, 60), randf_range(4, 118)) if wide else Vector2(spots[i].side * randf_range(-20, 26), randf_range(-3, 14)))
		var free := true
		for k in order.size():
			if k == i or hens[k] == null:
				continue
			var there := hens[k].bound_for()
			free = free and (absf(there.x - to.x) > 96.0 or absf(there.y - to.y) > 44.0)
		# Nem na frente de uma placa: o toque ali é da compra.
		for spot in spots:
			if spot.kind in ["nest", "grow"]:
				free = free and (absf(spot.position.x - to.x) > 104.0 or to.y < spot.position.y - 40.0 or to.y > spot.position.y + 150.0)
		if not free:
			continue
		hen.then({"do": "walk", "to": to})
		if randf() < 0.7:
			hen.then({"do": "scratch"})
		hen.then({"do": "eat", "n": randi_range(1, 3)})
		return


## A placa da cerca: o que entra, o que sai.
class RecipeBoard extends Node2D:
	const WIDE := 82.0
	var _art: Texture2D
	var _feed: Texture2D
	var _egg: Texture2D
	var _in := 0
	var _out := 0

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_art = load(DIR + "sign.png")
		_egg = load(DIR + "egg_white.png")

	func put(spec: Dictionary) -> void:
		_feed = QuestArt.item(str(spec.feed))
		var recipe := str(spec.recipe)
		var need := int(GameState.recipe_inputs(recipe).get(str(spec.feed), 1))
		var gives := GameState.recipe_quantity(recipe)
		if need != _in or gives != _out:
			_in = need
			_out = gives
			queue_redraw()

	func _draw() -> void:
		var natural := _art.get_size()
		var tall := WIDE * natural.y / natural.x
		draw_texture_rect(_art, Rect2(-WIDE / 2.0, -tall, WIDE, tall), false)
		var middle := -tall + tall * 0.335
		var paper := StyleBoxFlat.new()
		paper.bg_color = Color("fff3d6")
		paper.border_color = Color("a8672f")
		paper.set_border_width_all(1)
		paper.set_corner_radius_all(8)
		paper.anti_aliasing_size = 0.6
		draw_style_box(paper, Rect2(-34.0, middle - 13.0, 68.0, 26.0))
		_amount(_feed, _in, -18.0, middle)
		_amount(_egg, _out, 18.0, middle)
		# setinha
		draw_colored_polygon(PackedVector2Array([Vector2(-3, middle - 4.5), Vector2(4, middle), Vector2(-3, middle + 4.5)]), Color("b5702c"))

	func _amount(texture: Texture2D, n: int, x: float, y: float) -> void:
		if texture == null:
			return
		var natural := texture.get_size()
		var fit := 19.0 / maxf(natural.x, natural.y)
		var wide := natural.x * fit
		var font := load(HomeUi.FONT) as Font
		var text := str(n)
		var text_w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x if n > 1 else 0.0
		var from := x - (wide + text_w) / 2.0
		if n > 1:
			draw_string(font, Vector2(from, y + font.get_ascent(14) - font.get_height(14) / 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, FarmFx.INK)
		draw_texture_rect(texture, Rect2(Vector2(from + text_w + 1.0, y - natural.y * fit / 2.0), natural * fit), false)
