extends RefCounted
## Joga a Aula e o Show dos truques pelas ações do `GameState`, com um dedo perfeito e sem sorte (para os testes e os
## robôs de ritmo). Uso: `load("res://tests/helpers/trick_round.gd").call("lesson", state, "sit")`.
## O robô com cara de pessoa é o `trick_play_bot.gd`; este só precisa fechar a partida do jeito pedido.


## Joga o plano inteiro. `skill` falso = não encosta na tela (todos os discos passam); na Aula, `cards` limita quantos
## gestos são feitos (os outros passam), para tirar menos estrelas.
static func run(plan: Dictionary, skill: bool = true, cards: int = 99) -> Object:
	var motor: GDScript = load("res://scripts/state/trick_play.gd")
	var game: Object = motor.call("new_run", plan)
	var path := PackedVector2Array()
	var at := 0
	var disc_id := -1
	var guard := 0
	while not game.done and guard < 72000:
		guard += 1
		var live: Array = game.discs.filter(func(disc: Dictionary) -> bool: return disc.state == "in" or disc.state == "live")
		if not skill or (game.mode == "lesson" and game.card >= cards and disc_id < 0):
			pass
		elif disc_id < 0 and not live.is_empty() and str(live[0].kind) in ["tap", "cat", "rub", "pops"]:
			if guard % 6 == 0:
				touch(game, live[0])
		elif disc_id >= 0:
			var alive := live.any(func(disc: Dictionary) -> bool: return int(disc.id) == disc_id)
			at += 2
			if not alive or (not path.is_empty() and at >= path.size() + 2):
				game.finger_up(path[path.size() - 1] if not path.is_empty() else Vector2.ZERO)
				disc_id = -1
			elif not path.is_empty():
				game.finger_move(path[mini(at, path.size() - 1)])
		elif not live.is_empty() and guard % 6 == 0:
			var disc: Dictionary = live[0]
			for other: Dictionary in live:
				if other.requested:
					disc = other
			var visitor: Dictionary = game.butterfly if disc.locked == "butterfly" else (game.hen if disc.locked == "hen" else {})
			if not visitor.is_empty():
				var spot := Vector2(float(visitor.x), float(visitor.y))
				game.finger_down(spot)
				game.finger_up(spot)
			else:
				disc_id = int(disc.id)
				at = 0
				path = PackedVector2Array()
				for point: Vector2 in disc.path:
					path.append(Vector2(float(disc.x), float(disc.y)) + point * float(disc.size))
				if disc.kind == "stay":
					path = PackedVector2Array()
					game.finger_down(Vector2(float(disc.x), float(disc.y)))
				else:
					game.finger_down(path[0])
		game.step()
		game.events.clear()
	return game


## Uma jogada de toque (tocar, pegar o gatinho, escovar, estourar), de uma vez.
static func touch(game: Object, disc: Dictionary) -> void:
	var center := Vector2(float(disc.x), float(disc.y))
	match str(disc.kind):
		"rub":
			game.finger_down(center)
			game.step()
			for i in 12:
				game.finger_move(center + Vector2(40.0 if i % 2 == 0 else -40.0, 0))
				game.step()
			game.finger_up(center)
		"pops":
			for target: Dictionary in disc.targets:
				if not target.popped:
					var at := Vector2(float(target.x), float(target.y))
					game.finger_down(at)
					game.finger_up(at)
					return
		_:
			# Gatinho atravessando: só quando já entrou na tela.
			if absf(center.x) <= 170.0:
				game.finger_down(center)
				game.finger_up(center)


## Uma aula inteira: começa, joga e fecha. Devolve o resultado de `trick_lesson_finish` (ou {error}).
static func lesson(state: Node, id: String, skill: bool = true, cards: int = 99) -> Dictionary:
	var error: String = state.call("start_trick_lesson", id)
	if error != "":
		return {"error": error}
	var game := run(state.call("trick_lesson_plan"), skill, cards)
	return state.call("trick_lesson_finish", id, game.call("report"), game)


## Um show inteiro. Devolve o resultado de `trick_show_finish` (ou {error}).
static func show(state: Node, skill: bool = true) -> Dictionary:
	var offer: Dictionary = state.call("start_trick_show")
	if offer.has("error"):
		return offer
	var game := run(offer.plan, skill)
	return state.call("trick_show_finish", game.call("report"), game)


## Tela de refeição/gorjeta (`TrickGame` com um disco só) com o dedo de verdade: `success` traça a trilha; sem ele faz um
## risco qualquer e deixa o tempo acabar. Avança o relógio da tela à mão até o jogo entregar.
static func swipe(game: Control, success: bool = true) -> void:
	var root: Window = game.get_tree().root
	game.set("manual", true)
	game.call("finish_load")
	game.call("advance", 0.5)
	var live: Array = (game.get("run").get("discs") as Array).filter(func(d: Dictionary) -> bool: return d.state == "in" or d.state == "live")
	if live.is_empty():
		return
	var disc: Dictionary = live[0]
	var k := game.size.x / 360.0
	var extra := game.size.y / k - 780.0
	var center := Vector2(float(disc.x), float(disc.y))
	var trail: PackedVector2Array = disc.path
	if not success:
		trail = PackedVector2Array([Vector2(-0.5, -0.5), Vector2(-0.45, -0.5), Vector2(-0.4, -0.5)])
	var points: Array[Vector2] = []
	for point: Vector2 in trail:
		var at := center + point * float(disc.size)
		points.append(game.global_position + Vector2(at.x + 180.0, at.y + extra) * k)
	_touch(root, points[0], true)
	game.call("advance", 1.0 / 60.0)
	for i in range(1, points.size(), 4):
		var drag := InputEventScreenDrag.new()
		drag.position = points[i]
		root.push_input(drag, true)
		game.call("advance", 1.0 / 60.0)
	_touch(root, points[points.size() - 1], false)
	game.call("advance", 1.5 if success else 14.0)


static func _touch(root: Window, point: Vector2, pressed: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.pressed = pressed
	touch.position = point
	root.push_input(touch, true)
