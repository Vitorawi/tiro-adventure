class_name LakeTutorial
extends Control
## A vovó ensina a pesca, uma coisa por vez e só na hora em que ela aparece (docs/plans/pesca_estrelas/README.md, "Aulas").
## Os gestos da briga quem ensina é a própria cena; aqui: o peixe cresce, as três estrelas, a linha que desce, quem acende,
## não enrolar, o cartão do peixe e o almanaque, o raro e as varas. A fala é a faixa das outras telas (`PageTalk`): a pessoa
## manda no ritmo e nada escurece. Cada aula é dada uma vez (`GameState.lake_lesson`); o "?" do mapa repete.
## Nós: `GuideBalloon`, `LakeTalk`, `LakeGrowDemo`.

const SAYS := "Vamos pescar! Leve a isca até um peixe."
const TALL := 100.0
const DEMO := "res://scripts/ui/lake_grow_demo.gd"
const MARK := Color("ffd23c")
const DRAG_U := 70.0  ## quanto a lagoa desce para a aula de arrastar valer

var game: LakeGame
var talk: PageTalk
var lesson := ""  ## a aula que está na tela
var _pen := LakePen.new()
var _balloon: Control
var _ring: Control  ## o contorno que pulsa em volta do que a fala mostra
var _hand: GuideHand
var _map_turn := false  ## ainda cabe uma aula nesta visita ao mapa
var _beats: Array = []
var _from := 0.0
var _clock := 0.0


func setup(p_game: LakeGame) -> void:
	game = p_game
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 75


func busy() -> bool:
	return talk != null and talk.running()


## O mapa recebe o dedo? Com a vovó falando, só na hora de arrastar.
func lets_map() -> bool:
	return not busy() or _beat().has("drag")


func _beat() -> Dictionary:
	return _beats[talk.index] if busy() else {}


func _knows(key: String) -> bool:
	return bool(GameState.lake_lesson("t_" + key))


## A pessoa encostou o dedo na cena.
func touched() -> void:
	pass


## O cartão do fim apareceu.
func card(_outcome: Dictionary) -> void:
	if _balloon != null:
		_balloon.visible = false


func map_entered() -> void:
	_map_turn = true


## Repete as aulas do mapa e a de não enrolar.
func replay() -> void:
	for key: String in ["map", "fish", "grow"]:
		GameState.learn_lake("t_" + key, false)
	_map_turn = true


## Uma pescaria começou: na primeira depois da estreia, o desenho de por que não enrolar.
func round_started() -> void:
	if game.map == null or game.tutorial or game.trial != "" or _knows("grow") or not (_knows("map") or lesson == "map"):
		return
	GameState.learn_lake("t_grow")
	var demo := (load(DEMO) as GDScript).new() as Control
	demo.name = "LakeGrowDemo"
	demo.z_index = 60
	game.helps = demo  # como a caixa de ajudas: a lagoa espera
	game.add_child(demo)
	demo.call("setup", game)


func tick(_delta: float) -> void:
	_intro()
	if busy() and lesson in ["map", "fish", "rare", "rod"]:
		_stop()  # saiu do mapa no meio da aula: ela volta na próxima visita
	if game.map == null or game.trial != "" or busy():
		return
	if game.phase == "play" and game.scene.mode == "fight" and not game.confirming and not _knows("bar") and game.scene.fight.grew_at_rest():
		var plate: Rect2 = game.scene.fight.size_rect()
		game.scene.drop_finger()
		_teach("bar", [{"text": "Jogou bem? O peixe cresce!", "hold": 1.1, "low": true, "mark": func() -> Rect2: return _screen(plate)}])
	elif game.phase == "card" and not _knows("stars") and is_instance_valid(game.card) and game.card.has_method("settled") and bool(game.card.call("settled")):
		_teach_stars()


func _teach_stars() -> void:
	var paper := game.card
	var well := bool(paper.call("earned_well"))
	var at := func(i: int) -> Callable: return func() -> Rect2: return paper.call("star_rect", i) if is_instance_valid(paper) else Rect2()
	_teach("stars", [
		{"text": "Pegou? Uma estrela!", "mark": at.call(0)},
		{"text": "Pescou bem? Mais uma!" if well else "Pesque bem e ganhe outra!", "mark": at.call(1)},
		{"text": "Agora ele pode vir gigante!" if well else "Depois ele vem gigante!", "mark": at.call(2)}])


## O mapa está na tela (todo quadro): depois que ele conta as novidades, no máximo uma aula por visita.
func map_tick() -> void:
	var map := game.map
	map.quiet = busy()
	if busy():
		_follow_drag()
		return
	map.scroll_only = false
	if not _map_turn or map.busy() or map.card != "" or game.trial != "":
		return
	_map_turn = false
	if not _knows("map"):
		_teach_map()
	elif not map._visit.is_empty() and not _knows("rare"):
		_teach("rare", [{"text": "Um raro! É uma chance só.", "enter": func() -> void: map._show_visit(), "hold": 1.0, "mark": _spot("visit")},
			_press("Toque nele!", "visit")])
	elif GameState.has_rod("reel_rod") and not _knows("rod"):
		var other := "bamboo_rod" if map.rod > 0 else "reel_rod"
		_teach("rod", [{"text": "Cada vara pesca numa água.", "mark": func() -> Rect2: return _screen(map._slot(0).merge(map._slot(2)))},
			_press("Troque aqui!", "rod:" + other)])
	elif not _knows("fish"):
		_teach_fish()


func _teach_map() -> void:
	var map := game.map
	var beats: Array = []
	if GameState.progress.stat("path_stars") > 0:
		beats.append({"text": "Somam com as do quintal!", "low": true, "mark": _spot("bar")})
	if not map._gates.is_empty():
		var gate: Dictionary = map._gates[0]
		beats.append({"text": "Com %d estrelas, abre mais fundo!" % int(gate.need), "hold": 1.1, "mark": _spot("gate:" + str(gate.id)),
			"enter": func() -> void: map._look(float(gate.y) - map.height * 0.42, 0.8)})
	beats.append({"text": "Arraste para cima: a isca desce.", "drag": true, "target": func() -> Rect2: return Rect2(),
		"enter": func() -> void:
			map._look(0.0, 0.5)
			_from = -1.0})
	beats.append({"text": "Quem acende é quem vem!", "mark": func() -> Rect2: return _near_rect()})
	beats.append(_press("Pronto? É só pescar!", "cast"))
	_teach("map", beats)


func _teach_fish() -> void:
	var map := game.map
	var id := ""
	for one in map._fish:
		if bool(one.open) and int(one.known) >= 2 and not (one.stars as Array).is_empty():
			id = str(one.id)
			break
	if id == "":
		return
	var beats := [_press("Toque num peixe.", "fish:" + id)]
	beats[0]["enter"] = func() -> void: map._look(float(map._of(id).y) - map.height * 0.42, 0.5)
	beats.append({"text": "Cada peixe tem três estrelas.", "hold": 0.9, "mark": _spot("trio")})
	beats.append({"text": "O raro, de outra cor, dá mais duas!", "mark": _spot("trio_rare")})
	beats.append(_press("Aqui tem tudo sobre ele!", "more"))
	_teach("fish", beats)


## Uma fala que só passa quando a pessoa toca no alvo `hit` do mapa.
func _press(text: String, hit: String) -> Dictionary:
	return {"text": text, "target": _spot(hit), "mark": _spot(hit), "hit": func(at: Vector2) -> bool:
		if not (_spot(hit).call() as Rect2).grow(6.0).has_point(at):
			return false
		game.map.quiet = false
		game.map.press(hit)
		return true}


func _spot(key: String) -> Callable:
	return func() -> Rect2: return _screen(game.map.spots[key]) if game.map.spots.has(key) else Rect2()


func _near_rect() -> Rect2:
	var map := game.map
	var out := Rect2()
	for one in map.near:
		var wide := float(one.wide) + 20.0
		var tall := float(one.tall) + 22.0
		var rect := Rect2(float(one.px) - wide * 0.5, float(one.py) - map.scroll - tall * 0.5, wide, tall)
		out = rect if not out.has_area() else out.merge(rect)
	return _screen(out)


func _screen(rect: Rect2) -> Rect2:
	return Rect2(game.to_screen(rect.position), rect.size * game.scale_u())


func _teach(key: String, beats: Array) -> void:
	lesson = key
	_beats = beats
	if talk == null:
		_build_talk()
	game.move_child(self, -1)  # o dedo segue a ordem da árvore, não o z
	talk.start("bloblo", beats)
	_place_talk()


## A faixa fica embaixo do que há no alto da lagoa; quando a fala mostra o próprio alto, desce para a vovó não tapar.
func _place_talk() -> void:
	talk.top = game.to_screen(Vector2(0.0, game.scene.top + (134.0 if _beat().has("low") else 62.0))).y - game.global_position.y
	talk.place(game.size)
	(talk.strip.get_parent() as Control).position.x = maxf(PageTalk.MARGIN, (game.size.x - 404.0) * 0.5)


func _build_talk() -> void:
	_ring = Control.new()
	_ring.name = "LakeMark"
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ring.draw.connect(_draw_ring)
	add_child(_ring)
	talk = PageTalk.new()
	talk.name = "LakeTalk"
	talk.hint_under = true
	add_child(talk)
	talk.beat_changed.connect(_on_beat)
	talk.finished.connect(_on_done)
	_hand = GuideHand.new()
	_hand.name = "LakeDragHand"
	add_child(_hand)


func _on_beat(_index: int) -> void:
	_place_talk()
	var drag := _beat().has("drag")
	talk.mouse_filter = Control.MOUSE_FILTER_IGNORE if drag else Control.MOUSE_FILTER_STOP
	game.map.scroll_only = drag
	game.map.drop_finger()
	_hand.rest()
	Haptics.tap()


func _on_done() -> void:
	GameState.learn_lake("t_" + lesson)
	lesson = ""
	_hand.rest()
	game.map.scroll_only = false
	game.map.quiet = false
	_ring.queue_redraw()


func _stop() -> void:
	talk.index = -1
	talk.hide()
	lesson = ""
	_hand.rest()
	game.map.scroll_only = false
	_ring.queue_redraw()


## A mãozinha sobe pela água até a pessoa descer a isca um bom pedaço.
func _follow_drag() -> void:
	if not _beat().has("drag"):
		return
	var map := game.map
	if _from < 0.0:
		if not map._glide.is_empty():
			return
		_from = map.scroll
	_hand.drag(game.to_screen(Vector2(250.0, map.height * 0.66)), game.to_screen(Vector2(250.0, map.height * 0.4)))
	if map.scroll - _from >= DRAG_U and map._finger == -99:
		talk.advance()


func _process(delta: float) -> void:
	_clock += delta
	if busy():
		_ring.queue_redraw()


func _draw_ring() -> void:
	var beat := _beat()
	if not beat.has("mark"):
		return
	var rect: Rect2 = (beat.mark as Callable).call()
	if not rect.has_area():
		return
	var beat_k := 0.0 if Motion.reduced else 0.5 + 0.5 * sin(_clock * 5.0)
	rect = rect.grow(5.0 + 4.0 * beat_k)
	rect.position -= _ring.global_position
	_pen.begin(_ring)
	_pen.box(rect.position.x, rect.position.y, rect.size.x, rect.size.y, 20.0, Color(1.0, 0.86, 0.3, 0.1), 9.0, Color(1.0, 0.82, 0.24, 0.32))
	_pen.box(rect.position.x, rect.position.y, rect.size.x, rect.size.y, 20.0, Color(1, 1, 1, 0.0), 4.0, MARK)


# --- Estreia: o convite, até a isca entrar na água ---

func _intro() -> void:
	var run := game.run
	var on := game.tutorial and game.phase == "play" and run != null and run.state == "lake" and run.lake.phase == "air"
	if on and _balloon == null:
		_build()
	if _balloon == null:
		return
	_balloon.visible = on
	if on:
		var k := game.scale_u()
		_balloon.scale = Vector2.ONE * k
		_balloon.position = game.to_screen(Vector2(8.0, game.scene.height - game.scene.safe_bottom - TALL - 8.0)) - game.global_position


func _build() -> void:
	_balloon = Control.new()
	_balloon.name = "GuideBalloon"
	_balloon.size = Vector2(344.0, TALL)
	_balloon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_balloon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_balloon.draw.connect(func() -> void:
		_pen.begin(_balloon)
		_pen.nine("wood_box", 0.0, 0.0, _balloon.size.x, TALL, LakeHelps.BOX_K))
	add_child(_balloon)
	var face := TextureRect.new()
	face.texture = ProgressionUi.npc_portrait("bloblo")
	var frame := StepCardUi.portrait_frame(face, 72.0, "GuideFace")
	frame.position = Vector2(16.0, (TALL - 72.0) * 0.5)
	frame.size = Vector2(72, 72)
	_balloon.add_child(frame)
	LakeWindow.txt(_balloon, SAYS, Rect2(98, 16, 230, TALL - 32.0), 19, CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 3, "GuideText")
