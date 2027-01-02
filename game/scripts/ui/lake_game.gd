class_name LakeGame
extends Control
## A pescaria em tela cheia (lagoa do Sítio): abre a cortina, cria a cena (`LakeScene`) e guarda o caminho de uma pescaria —
## lagoa → briga → cartão → outra. As regras são do `GameState` (`start_lake_cast`, `lake_hook`, `lake_finish`), o motor é o
## `LakeFishing.Run`; aqui só se liga um no outro. Nós (testes): `LakeScene`, `LakeHud`, `LakeExit`, `LakeResult`,
## `LakeHelps`, `LakeConfirm`.

signal closed

const RESULT := "res://scripts/ui/lake_result.gd"
const STAR_RESULT := "res://scripts/ui/lake_star_result.gd"
const HELPS := "res://scripts/ui/lake_helps.gd"
const GUIDE := "res://scripts/ui/lake_tutorial.gd"
const ALMANAC := "res://scripts/ui/fish_almanac.gd"
const CURTAIN := Color("1f86b8")
const MOUSE_ID := -2

static var current: LakeGame

var manual := false:  ## testes e fotos: só anda com `advance`, sem esperar a cortina
	set(value):
		manual = value
		if value and scene != null:
			_uncover()
var robot: Callable  ## func(run): joga no lugar da pessoa, antes de cada passo
var run: LakeFishing.Run
var scene: LakeScene
var hud: LakeHud
var map: LakeMap  ## o mapa das estrelas (só com `LakeStars.active()`)
var target := ""  ## peixe tocado no mapa: vem com certeza nesta pescaria
var card: Control
var helps: Control
var guide: Node

## Teste de um peixe (só na versão dev): nada gasta, nada conta.
var trial := ""
var trial_hooked := true  ## direto na briga
var trial_diff := 1.0  ## 0 calmo, 1 normal, 2 bravo
var trial_piece := ""
var trial_lessons := {}

var phase := "loading"  ## loading | map | play | over | card | closing
var confirming := false
var tutorial := false
var outcome: Dictionary = {}

var _main: Node
var _k := 1.0
var _origin := Vector2.ZERO  ## canto da cena na tela (telas largas ficam centradas)
var _cover: ColorRect
var _confirm: Control
var _on_close := Callable()
var _released := false
var _trial_seed := 1


static func open(host: Node, opts: Dictionary = {}) -> LakeGame:
	if running():
		return current
	if not Packs.has_all(["lagoa"]):
		# Desistir do download volta como sair da lagoa (a câmera recua).
		PackGate.open(["lagoa"], func() -> void: LakeGame.open(host, opts), opts.get("on_close", Callable()))
		return null
	var game := LakeGame.new()
	game.name = "LakeGame"
	game.manual = bool(opts.get("manual", false))
	game._on_close = opts.get("on_close", Callable())
	if BuildInfo.is_dev() and not LakeFishing.species_def(str(opts.get("trial", ""))).is_empty():
		game.trial = str(opts.trial)
		game.trial_hooked = bool(opts.get("trial_hooked", true))
		game.trial_diff = float(opts.get("trial_diff", 1.0))
		game.trial_piece = str(opts.get("trial_piece", ""))
		game._trial_seed = int(opts.get("seed", randi() % 100000))
	current = game
	Events.sheet_close_requested.emit()
	var parent: Node = host if host != null else (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Main")
	(parent if parent != null else (Engine.get_main_loop() as SceneTree).root).add_child(game)
	return game


## Já apareceu na água alguma vez (cor, nome e "Para chamar").
static func seen(id: String) -> bool:
	return GameState.fish_known(id) >= 1 or bool(GameState.fishing.met.get(id, {}).get("seen", false))


static func running() -> bool:
	return is_instance_valid(current) and current.phase != "closing"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	z_index = 4
	var host := get_parent()
	if host != null and host.has_method("set_row2_blocker"):
		_main = host
		host.call("set_row2_blocker", "lake", true)
		host.call("set_hud_hidden", "lake", true)
		host.call("set_tabs_hidden", "lake", true)
		_pause_screens(true)
		# Aviso que estava na tela sai: daqui em diante todos esperam fechar a lagoa.
		var notice: Variant = host.get("_notice")
		if notice != null:
			(notice as Object).call("finish_current")
	resized.connect(_layout)
	_cover = ColorRect.new()
	_cover.name = "LakeCurtain"
	_cover.color = CURTAIN
	_cover.z_index = 100
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cover)
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(not manual)
	if manual:
		_build()
		return
	if not Motion.reduced:
		_cover.anchor_top = 1.0
		_cover.create_tween().tween_property(_cover, "anchor_top", 0.0, 0.22).set_trans(Tween.TRANS_QUAD)
	get_tree().create_timer(0.0 if Motion.reduced else 0.24).timeout.connect(_build)


func _build() -> void:
	if phase == "closing" or scene != null:
		return
	var back := ColorRect.new()
	back.name = "LakeBack"
	back.color = LakePen.DEEP
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scene = LakeScene.new()
	scene.name = "LakeScene"
	add_child(scene)
	scene.setup(self)
	hud = LakeHud.new()
	hud.name = "LakeHud"
	hud.z_index = 40
	add_child(hud)
	hud.setup(self)
	guide = (load(GUIDE) as GDScript).new()
	guide.name = "LakeGuide"
	add_child(guide)
	guide.call("setup", self)
	if trial == "" and LakeStars.active():
		LakeArt.want(LakeMap.art())
		map = LakeMap.new()
		map.name = "LakeMap"
		map.hide()
		add_child(map)
		map.setup(self)
		_skip = DevSkip.put(map, _dev_skip)
	_layout()
	_first_round()
	move_child(_cover, -1)
	if manual:
		_uncover()
		return
	# Atrás da cortina as figuras entram aos poucos; a cena só desenha com tudo carregado.
	scene.hide()
	hud.hide()
	var warm := LakeWarm.new()
	_cover.add_child(warm)
	warm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	warm.done.connect(_uncover)


## Tudo carregado: a cortina some e o dedo passa a valer.
func _uncover() -> void:
	if _cover == null:
		return
	var cover := _cover
	_cover = null
	scene.visible = phase != "map"
	hud.visible = phase != "map"
	if manual or Motion.reduced:
		cover.queue_free()
		return
	var tween := cover.create_tween()
	tween.tween_property(cover, "modulate:a", 0.0, 0.2)
	tween.tween_callback(cover.queue_free)


## A cena ocupa a largura toda no celular em pé; em tela larga fica centrada, como um celular.
func _layout() -> void:
	if scene == null:
		return
	var area := size if size.x > 1.0 else get_viewport_rect().size
	_k = minf(area.x, area.y * 0.54) / 360.0
	var tall := clampf(area.y / _k, 560.0, 860.0)
	_origin = Vector2((area.x - 360.0 * _k) * 0.5, maxf(0.0, (area.y - tall * _k) * 0.5))
	var nodes: Array[Control] = [scene, hud]
	if map != null:
		nodes.append(map)
	for node in nodes:
		node.position = _origin
		node.scale = Vector2.ONE * _k
		node.call("layout", tall)


# --- Rodadas --------------------------------------------------------------------------------------------------------

func _first_round() -> void:
	var cast: Dictionary = GameState.fishing.cast
	# Um peixe esperando espaço na geladeira: mostra o cartão dele primeiro.
	if trial == "" and bool(cast.get("lake", false)):
		if cast.has("pending_result"):
			_start(_still_plan())
			outcome = GameState.lake_finish()
			if not outcome.is_empty():
				_show_card()
				return
		else:
			GameState.cancel_lake()
	if map != null and GameState.fishing.tutorial.done:
		_start(_still_plan())
		_show_map({})
		return
	new_round()


# --- O mapa das estrelas ---

## Atalho DEV no mapa: o peixe do cartão aberto (ou o próximo sem essas estrelas) já chega pego, e o mapa conta a volta.
var _skip: DevSkip


func _dev_skip(stars: int) -> void:
	if phase != "map" or map.busy():
		return
	var id := map.card if map.card.begins_with("fish_") else ""
	var out := GameState.dev_skip_fish(stars, id)
	if out.has("error"):
		Events.toast_requested.emit(str(out.error))
		return
	map.enter(out)

func _show_map(out: Dictionary) -> void:
	_close_card()
	close_helps()
	scene.drop_finger()
	target = ""
	LakeArt.shiny = ""
	phase = "map"
	scene.hide()
	hud.hide()
	hud.refresh()
	if is_instance_valid(_skip):
		_skip.position = Vector2(8.0, map._top() + 54.0)
	_sync_tabs()
	map.show()
	map.sync_corner()
	map.enter(out)
	guide.call("map_entered")


## Do cartão ou da lagoa de volta ao mapa: as estrelas que acenderam são contadas lá.
func to_map() -> void:
	if map == null or phase == "closing" or phase == "map":
		return
	var out := outcome if phase == "card" else {}
	outcome = {}
	if phase == "play":
		GameState.cancel_lake()
	_show_map(out)


## "Continuar" do cartão do fim: de volta ao mapa da lagoa; sem mapa, sai da lagoa.
func go_on() -> void:
	if map != null:
		to_map()
	else:
		leave()


## Tocou em Pescar no cartão do peixe `id`.
func cast_for(id: String) -> void:
	if phase != "map":
		return
	var bait := str(LakeFishing.species_def(id).bait)
	if GameState.fishing.bait != bait:
		var error := GameState.choose_bait(bait)
		if error != "":
			map.tell(error, bait)
			return
	target = id
	map.hide()
	scene.show()
	hud.show()
	new_round()


## Isca escolhida, a que a vovó pediu ou a primeira com estoque que a vara aceita. A minhoca gorda que já deu a mordida
## do dia dá lugar a outra: o dourado nunca fecha a lagoa.
func _ensure_bait() -> void:
	var wish := GameState.lake_wish_bait()
	if wish != "" and wish != GameState.fishing.bait and GameState.lake_bait_error(wish) == "":
		GameState.choose_bait(wish)
	if GameState.lake_bait_error(GameState.fishing.bait) == "":
		return
	for id: String in Database.fishing.rods[GameState.current_rod()].baits:
		if GameState.lake_bait_error(id) == "":
			GameState.choose_bait(id)
			return


func new_round() -> void:
	_close_card()
	close_helps()
	outcome = {}
	if trial != "":
		_trial_seed += 1
		_start(LakeFishing.trial_plan(trial, _trial_seed, trial_diff, trial_piece))
		if trial_hooked:
			run.start_fight(0)
			scene.start_fight()
		return
	if target == "" or GameState.lake_bait_error(GameState.fishing.bait) != "":
		_ensure_bait()
	var error := GameState.lake_cast_error(GameState.fishing.piece)
	var plan := GameState.start_lake_cast(GameState.fishing.piece, target) if error == "" else {}
	LakeArt.shiny = ""
	for row: Dictionary in plan.get("fish", []):
		if bool(row.get("shiny", false)):
			LakeArt.shiny = str(row.id)
	if plan.is_empty():
		# Sem isca nenhuma: a lagoa fica de vitrine, com a caixa à mão para ver onde conseguir.
		_start(_still_plan())
		if GameState.inventory.count(GameState.fishing.bait) > 0:
			Events.toast_requested.emit(error)
			leave()
		return
	_start(plan)
	hud.refresh()
	guide.call("round_started")


## Lagoa só para olhar (não é uma pescaria de verdade: nada gasta, nada entra).
func _still_plan() -> Dictionary:
	return LakeFishing.plan({"level": GameState.fishing_level(), "seed": 7, "rod": GameState.current_rod(), "bait": "bait_worm",
			"hour": GameState.lake_hour()})


func _start(plan: Dictionary) -> void:
	tutorial = bool(plan.tutorial)
	run = LakeFishing.new_run(plan)
	phase = "play"
	_sync_tabs()
	LakeArt.want_plan(plan, str(LakeFishing.data().bait_band[str(plan.bait)]))
	scene.start(run)
	hud.call("refresh")


func _process(delta: float) -> void:
	_tick(minf(delta, 0.1))


## Testes e fotos: anda o relógio à mão, em quadros de 1/60.
func advance(seconds: float) -> void:
	for i in maxi(1, roundi(seconds * 60.0)):
		_tick(1.0 / 60.0)


func _tick(delta: float) -> void:
	if scene == null or phase == "closing" or _cover != null:
		return
	if LakeArt.load_some(0) and Engine.get_process_frames() % 6 == 0:
		LakeArt.load_later()
	if phase == "map":
		if not almanac_open():
			map.tick(delta)
			guide.call("map_tick")
		return
	if not confirming and not is_instance_valid(helps) and not almanac_open() and not bool(guide.call("busy")):
		scene.update(delta)
	hud.tick(delta)
	if is_instance_valid(card) and card.has_method("tick"):
		card.call("tick", delta)
	if guide != null and guide.has_method("tick"):
		guide.call("tick", delta)


func almanac_open() -> bool:
	return (load(ALMANAC) as GDScript).call("current") != null


# --- O que a cena conta ---------------------------------------------------------------------------------------------

## A pessoa tocou no azul e fisgou o peixe `i` do plano: gasta a isca e grava.
func hooked(i: int) -> void:
	if trial != "":
		return
	var error := GameState.lake_hook(i)
	if error != "":
		push_warning("lagoa: " + error)
	hud.refresh()


## A briga terminou (a festa ainda vai passar): entrega na hora, para nada se perder se o app fechar.
func fight_ended() -> void:
	phase = "over"
	outcome = _trial_outcome() if trial != "" else GameState.lake_finish(run.report(), run)


## A festa passou: o cartão.
func fight_over() -> void:
	if phase != "over":
		return
	if outcome.is_empty():
		new_round()
	else:
		_show_card()


## Teste: o cartão de verdade, sem ganhos.
func _trial_outcome() -> Dictionary:
	var data := run.result()
	return {"trial": true, "caught": bool(data.caught), "fish": str(data.id), "legend": bool(data.legend), "cm": float(data.cm), "class": str(data["class"]),
			"class_index": int(data.class_index), "qty": int(data.qty), "perfect": bool(data.perfect), "paws": int(data.paws), "knots_lost": int(data.knots_lost),
			"q": float(data.q), "size": float(data.size), "weak": str(data.weak), "first": false, "record": false, "previous_cm": 0.0, "xp": 0, "level": 1, "level_up": false, "streak": 0, "bubbles": 0, "items": {}, "chest": {},
			"coins": 0, "full": "", "reason": str(data.reason), "why": str(data.why), "help": LakeFishing.help_for_fail(str(data.why), LakeFishing.data().helps.keys(), run.piece),
			"piece": run.piece, "challenge": {}, "almanac": [], "new_floats": []}


## Dá para descer a isca? Sem isca nenhuma a lagoa é só vitrine (a caixa diz onde conseguir).
func can_drop() -> bool:
	return trial != "" or not GameState.lake_plan().is_empty()


# --- Isca e ajuda ---------------------------------------------------------------------------------------------------

## Escolheu uma isca na caixa. Devolve o motivo quando não dá (falta estoque ou vara), "" quando trocou.
func pick_bait(id: String) -> String:
	if trial != "":
		run.set_bait(id)
		return ""
	var error := GameState.lake_bait_error(id)
	if error != "" or run.state != "lake":
		return error
	var other_lake := id == LakeFishing.GOLDEN_BAIT or str(run.plan.bait) == LakeFishing.GOLDEN_BAIT or GameState.lake_plan().is_empty()
	GameState.choose_bait(id)
	if other_lake:
		new_round()  # a do dourado é outra lagoa: só ele nada no raso
	else:
		run.set_bait(id)
		LakeArt.want_plan(run.plan, str(LakeFishing.data().bait_band[id]))
	return ""


## Escolheu uma ajuda ("" = tirar). `from` = de onde ela sai voando (px da tela; ZERO = da própria caixa).
func pick_help(id: String, from := Vector2.ZERO) -> void:
	if run.state != "lake" or id == run.piece:
		return
	if trial != "":
		trial_piece = id
	elif GameState.choose_piece(id) != "":
		return
	run.set_help(id)
	scene.lagoon.gear_changed("help", to_u(from) if from != Vector2.ZERO else Vector2.ZERO)


func open_helps() -> void:
	if is_instance_valid(helps) or phase != "play" or run.state != "lake":
		return
	scene.drop_finger()
	helps = (load(HELPS) as GDScript).new()
	helps.name = "LakeHelps"
	helps.z_index = 60
	add_child(helps)
	helps.call("setup", self)


func close_helps() -> void:
	if is_instance_valid(helps):
		remove_child(helps)
		helps.queue_free()
	helps = null


# --- Cartão do fim --------------------------------------------------------------------------------------------------

func _show_card() -> void:
	_close_card()
	phase = "card"
	scene.drop_finger()
	card = (load(STAR_RESULT if map != null else RESULT) as GDScript).new()
	card.name = "LakeResult"
	card.z_index = 60
	add_child(card)
	card.call("setup", self, outcome)
	# O X fica por cima do cartão: dá para ir embora sem pescar de novo.
	move_child(hud, -1)
	hud.z_index = 70
	hud.refresh()
	guide.call("card", outcome)


func _close_card() -> void:
	if is_instance_valid(card):
		remove_child(card)
		card.queue_free()
		move_child(hud, scene.get_index() + 1)
		hud.z_index = 40
	card = null


## Cartão: "Pescar de novo", com ou sem a ajuda sugerida.
func again(help := "") -> void:
	if phase != "card":
		return
	if help != "":
		if trial != "":
			trial_piece = help
		else:
			GameState.choose_piece(help)
	new_round()


func open_almanac(fish_id := "") -> void:
	scene.drop_finger()
	if map != null:
		map.drop_finger()
	(load(ALMANAC) as GDScript).call("open", _main if _main != null else get_tree().root, fish_id)


## Cartão com a geladeira cheia: ir guardar (o peixe espera) ou soltar.
func make_room() -> void:
	leave()
	Events.sheet_requested.emit("Geladeira", SheetBuilder.inventory_view("fridge"))


func release_fish() -> void:
	GameState.release_fish()
	new_round()


# --- Dedo -----------------------------------------------------------------------------------------------------------

## No mapa da lagoa a barra de abas do jogo continua valendo; na pescaria a tela é toda da lagoa.
func _sync_tabs() -> void:
	if _main != null and _main.has_method("set_tabs_hidden"):
		_main.call("set_tabs_hidden", "lake", phase != "map")


func _has_point(point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(point) and (phase != "map" or point.y < size.y - ScreenBar.tall(size.x))


## Ponto da tela em u da cena.
func to_u(point: Vector2) -> Vector2:
	return (point - global_position - _origin) / _k


## Ponto da cena (u) na tela.
func to_screen(at: Vector2) -> Vector2:
	return at * _k + _origin + global_position


func scale_u() -> float:
	return _k


func _input(event: InputEvent) -> void:
	if scene == null or phase == "closing":
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_finger_down(event.index, event.position)
		else:
			_finger_up(event.index)
	elif event is InputEventScreenDrag:
		_finger_move(event.index, event.position)
	elif event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_finger_down(MOUSE_ID, event.position)
			else:
				_finger_up(MOUSE_ID)
		elif event is InputEventMouseMotion:
			_finger_move(MOUSE_ID, event.position)


## A cena recebe o toque só quando nada está por cima dela.
func _playing() -> bool:
	return phase == "play" and _cover == null and not confirming and not is_instance_valid(helps) and not almanac_open() and not bool(guide.call("busy"))


func map_free() -> bool:
	return _on_map()


func _on_map() -> bool:
	return phase == "map" and _cover == null and not almanac_open() and bool(guide.call("lets_map"))


func _finger_down(id: int, point: Vector2) -> void:
	if _on_map():
		if is_instance_valid(_skip) and _skip.holds(point) or not _has_point(point - global_position) or map.on_corner(to_u(point)):
			return
		map.finger_down(id, to_u(point))
		return
	if not _playing():
		return
	var at := to_u(point)
	if hud.blocks(at):
		return
	guide.call("touched")
	scene.finger_down(id, at)


func _finger_up(id: int) -> void:
	if phase == "map":
		map.finger_up(id)
	else:
		scene.finger_up(id)


func _finger_move(id: int, point: Vector2) -> void:
	if _on_map():
		map.finger_move(id, to_u(point))
		return
	if not _playing():
		return
	if not get_global_rect().grow(-1.0).has_point(point):
		scene.finger_up(id)  # saiu da tela: soltou
	else:
		scene.finger_move(id, to_u(point))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree() and not almanac_open():
		_back()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and scene != null:
		scene.drop_finger()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_ESCAPE and not almanac_open():
		_back()
		get_viewport().set_input_as_handled()


# --- Sair -----------------------------------------------------------------------------------------------------------

## Voltar/Esc: fecha primeiro a folha aberta; senão é o X.
func _back() -> void:
	if is_instance_valid(helps):
		close_helps()
	elif confirming:
		keep_fishing()
	else:
		ask_exit()


## X / voltar: fora da briga sai na hora; na briga pergunta.
func ask_exit() -> void:
	if phase == "closing" or confirming:
		return
	if phase == "play" and run != null and run.state == "fight" and trial == "":
		_show_confirm()
	elif map != null and phase in ["play", "card"] and GameState.fishing.tutorial.done:
		to_map()
	else:
		leave()


func _show_confirm() -> void:
	scene.drop_finger()
	confirming = true
	_confirm = Control.new()
	_confirm.name = "LakeConfirm"
	_confirm.z_index = 80
	add_child(_confirm)
	_confirm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	FrameCard.dim(_confirm)
	var frame := LakeWindow.open(_confirm, "Soltar o peixe?", 124.0, keep_fishing)
	frame.name = "ConfirmCard"
	frame.position -= global_position
	var width := FrameCard.inner_width()
	LakeWindow.txt(frame.body, "A isca vai junto.", Rect2(0, 24, width, 28), 18, CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 1, "ConfirmText")
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 10)
	buttons.position = Vector2(0, 68)
	buttons.size = Vector2(width, 44)
	frame.body.add_child(buttons)
	buttons.add_child(FrameCard.button("Continuar", "green", 160.0, "ConfirmKeep", keep_fishing))
	buttons.add_child(FrameCard.button("Sair", "yellow", 120.0, "ConfirmEnd", _drop_fish))


## Desistiu da briga: com o mapa, volta para ele.
func _drop_fish() -> void:
	keep_fishing()
	if map != null and GameState.fishing.tutorial.done:
		to_map()
	else:
		leave()


func keep_fishing() -> void:
	confirming = false
	if is_instance_valid(_confirm):
		_confirm.queue_free()
	_confirm = null


## Sai da lagoa: recolhe a linha (um peixe esperando a geladeira continua guardado).
func leave() -> void:
	if phase == "closing":
		return
	phase = "closing"
	if trial == "":
		GameState.cancel_lake()
	_release_host()
	closed.emit()
	if _on_close.is_valid():
		_on_close.call()
	if manual or Motion.reduced or not is_inside_tree():
		_free_now()
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process_input(false)
	set_process(false)
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.2)
	tween.tween_callback(_free_now)


func _free_now() -> void:
	if current == self:
		current = null
	hide()
	queue_free()


## Sair por fora (aba, "Ir", troca de sala): na hora, sem perguntar.
func cancel() -> void:
	if phase == "closing":
		return
	manual = true
	leave()


func _exit_tree() -> void:
	if phase != "closing":
		phase = "closing"
		if trial == "":
			GameState.cancel_lake()
		_release_host()
	if current == self:
		current = null
	LakeArt.release()
	LakePen.release()


func _release_host() -> void:
	if _released:
		return
	_released = true
	_pause_screens(false)
	if is_instance_valid(_main) and _main.has_method("set_row2_blocker"):
		_main.call("set_row2_blocker", "lake", false)
		_main.call("set_hud_hidden", "lake", false)
		_main.call("set_tabs_hidden", "lake", false)


## A lagoa cobre a tela toda: as telas de trás não desenham nem animam.
func _pause_screens(on: bool) -> void:
	var screens := _main.get_node_or_null("Layout/Screens") as Control if is_instance_valid(_main) else null
	if screens == null:
		return
	screens.visible = not on
	screens.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


## Lições da semana: a lagoa tem a própria aula, o balão da casca não aparece por cima.
func tutorial_rect() -> Rect2:
	return Rect2()
