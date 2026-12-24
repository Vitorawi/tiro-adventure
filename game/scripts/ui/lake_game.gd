class_name LakeGame
extends Control
## A TELA DA LAGOA (pesca v2 "A lagoa viva", docs/plans/pesca_v2/05_TELA.md): tela cheia, sem HUD nem abas.
## A regra é a do motor `LakeFishing` (passo fixo 1/60); aqui só a casca: entrada (arrasto relativo e toque em
## qualquer lugar), eventos -> efeitos, placar, caixa de pesca, cartão do peixe e a primeira vez com a vovó.
## O mundo é o `LakeStage`. `LakeGame.open(host, opts)`, `LakeGame.running()`, `cancel()`; `closed` ao sair.
## Opções: `manual` (testes: `advance(segundos)`), `on_close` (Callable).

signal closed

const STAGE := "res://scripts/ui/lake_stage.gd"
const DUEL_VIEW := "res://scripts/ui/lake_duel_view.gd"
const HUD := "res://scripts/ui/lake_hud.gd"
const BOX := "res://scripts/ui/tackle_box.gd"
const RESULT := "res://scripts/ui/lake_result.gd"
const BENCH := "res://scripts/ui/lake_bench.gd"
const GUIDE := "res://scripts/ui/lake_tutorial.gd"
const ALMANAC := "res://scripts/ui/fish_almanac.gd"
const CURTAIN := Color("1f86b8")
const MOUSE_ID := -2
const CATCH_WAIT := 1.25
const ESCAPE_WAIT := 2.6
const COIN_ICON := "res://assets/sprites/ui/home/step_coin.png"
const HOLD_BOOK := 0.35

static var current: LakeGame
## Peixe que a pessoa abriu no almanaque: a bancadinha sugere o que levar para ele.
static var interest := ""

var manual := false
## Testes, capturas e medida: quando válido, joga antes de cada passo (`robot.call(run)`).
var robot: Callable
var run: LakeFishing.Run
var stage: LakeStage
var hud: Control
var box: Control
var bench: Control
var duel_view: Control  ## só na briga nova (argola na patinha)
var card: Control
var guide: Node
## Aula revista pelo "?": linha de treino, sem prêmio e sem risco.
var practice := false
var _practice_next := false
## Teste da versão dev (DEV → Pesca): a espécie que vem sempre ("" = pesca normal) e se ela já vem fisgada. A linha é
## de treino: não gasta isca, não guarda peixe e não conta no almanaque.
var trial := ""
var trial_hooked := true
## O X fica por cima de tudo (cartão, caixa, aula): sai sempre.
var exit_button: Button
## "loading", "box", "play", "landed" (pegou/escapou, esperando), "card", "closing".
var phase := "loading"
var confirming := false
var tutorial := false
var outcome: Dictionary = {}

var _main: Node
var _k := 1.0
var _height_u := 780.0
var _acc := 0.0
var _freeze := 0.0
var _zoom_left := 0.0
var _wait := 0.0
var _finger := -1
var _finger_at := Vector2.ZERO
var _cover: ColorRect
var _confirm: Control
var _on_close := Callable()
var _countering := false
var _praise_at := -9.0
var _released := false
var _time := 0.0
var _screen_time := 0.0
var _preview_seed := 1
var _critter_talk := false
## Primeiro avistamento (segundos na tela por peixe) e o toque num peixe enquanto mira.
var _sight := {}
var _rare_hold := 0.0  ## enquanto o "Raro!" está na tela, a etiqueta de avistado espera
var _announced := {}  ## raros já anunciados nesta pescaria
var _tap_fish := -1
var _tap_start := Vector2.ZERO
var _tap_time := 0.0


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
	resized.connect(_on_resized)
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


func _measure() -> void:
	var box_size := size if size.x > 1.0 else get_viewport_rect().size
	_k = box_size.x / 360.0
	_height_u = box_size.y / _k


func _build() -> void:
	if phase == "closing" or stage != null:
		return
	_measure()
	stage = (load(STAGE) as GDScript).new()
	stage.name = "LakeStage"
	stage.base_scale = _k
	stage.scale = Vector2.ONE * _k
	add_child(stage)
	hud = (load(HUD) as GDScript).new()
	hud.name = "LakeHud"
	hud.z_index = 40
	add_child(hud)
	hud.call("setup", self, _k, _height_u)
	bench = (load(BENCH) as GDScript).new()
	bench.name = "LakeBench"
	bench.z_index = 45
	bench.visible = false
	add_child(bench)
	bench.call("setup", self, _k, _height_u)
	guide = (load(GUIDE) as GDScript).new()
	guide.name = "LakeGuide"
	add_child(guide)
	guide.call("setup", self)
	_build_exit()
	_first_round()
	move_child(_cover, -1)
	if manual or Motion.reduced:
		_cover.queue_free()
		_cover = null
	else:
		var cover := _cover
		_cover = null
		var tween := cover.create_tween()
		tween.tween_property(cover, "modulate:a", 0.0, 0.2)
		tween.tween_callback(cover.queue_free)


func _on_resized() -> void:
	if stage == null or run == null:
		return
	var old := _height_u
	_measure()
	stage.base_scale = _k
	stage.scale = Vector2.ONE * _k
	if absf(old - _height_u) > 0.5:
		stage.height_u = _height_u
		stage.surface = LakeStage.surface_for(_height_u)
	hud.call("setup", self, _k, _height_u)
	bench.call("setup", self, _k, _height_u)
	if is_instance_valid(duel_view):
		duel_view.call("setup", self, _k, _height_u)
	_place_exit()


const EXIT_RECT := Rect2(306.0, Hud.ROW1_TOP - 2.0, 48.0, 50.0)

func _build_exit() -> void:
	exit_button = BagUi.plain_button(ask_exit)
	exit_button.name = "LakeExit"
	exit_button.z_index = 70
	exit_button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	exit_button.draw.connect(func() -> void:
		var side := 46.0 * _k
		exit_button.draw_texture_rect(LakeArt.tex("btn_close"), Rect2((exit_button.size - Vector2(side, side)) * 0.5, Vector2(side, side)), false))
	add_child(exit_button)
	_place_exit()


func _place_exit() -> void:
	exit_button.position = EXIT_RECT.position * _k
	exit_button.custom_minimum_size = EXIT_RECT.size * _k
	exit_button.size = exit_button.custom_minimum_size


## O X por último na árvore: o toque é dele mesmo com o cartão, a caixa ou a aula abertos.
func _raise_exit() -> void:
	if is_instance_valid(exit_button):
		move_child(exit_button, -1)


# --- Rodadas -------------------------------------------------------------------------------------------------------

func _first_round() -> void:
	if trial != "":
		_trial_round()
		return
	var cast: Dictionary = GameState.fishing.cast
	# Um peixe esperando espaço na geladeira: mostra o cartão dele primeiro.
	if bool(cast.get("lake", false)) and cast.has("pending_result"):
		_preview_round()
		outcome = GameState.lake_finish()
		if not outcome.is_empty():
			_show_card()
			return
	elif bool(cast.get("lake", false)):
		GameState.cancel_lake()
	new_round()
	if phase == "play" and wants_big() and not tutorial:
		var reel := GameState.bait_allowed(GameState.current_rod(), "bait_dough")
		open_box("bait" if reel else "rod")
		return
	if phase == "play" and not tutorial:
		hud.call("show_challenge")
		if run != null and str(run.plan.legend) != "":
			hud.call("hold_challenge", 3.2)


## A vovó pediu um peixe grande e a caixa ainda está com outra isca: ela abre sozinha.
func wants_big() -> bool:
	return "farm_big_fish" in GameState.progress.active_steps().values() and GameState.fishing.has_rod("reel_rod") \
			and GameState.fishing.bait not in ["bait_dough", "bait_lure"]


## Isca escolhida (ou a primeira com estoque que a vara aceita). A minhoca gorda que já deu a mordida do dia dá lugar
## a outra: o dourado nunca fecha a lagoa.
func _ensure_bait() -> void:
	var rod := GameState.current_rod()
	var bait := GameState.fishing.bait
	if bait != "" and GameState.bait_allowed(rod, bait) and not GameState.bait_resting(bait):
		return
	for id: String in Database.fishing.rods[rod].baits:
		if GameState.inventory.count(id) > 0:
			GameState.choose_bait(id)
			return
	GameState.choose_bait(str(Database.fishing.rods[rod].baits[0]))


func new_round() -> void:
	_close_card()
	_close_box()
	outcome = {}
	if trial != "":
		_trial_round()
		return
	_ensure_bait()
	if _practice_next:
		_practice_next = false
		_practice_round()
		return
	practice = false
	var piece := GameState.fishing.piece
	var error := GameState.lake_cast_error(piece)
	if error != "":
		_preview_round()
		if GameState.inventory.count(GameState.fishing.bait) <= 0:
			open_box("bait")
		else:
			Events.toast_requested.emit(error)
			leave()
		return
	var plan := GameState.start_lake_cast(piece)
	if plan.is_empty():
		leave()
		return
	tutorial = bool(plan.tutorial)
	_start(plan)
	phase = "play"
	if str(plan.legend) != "":
		stage.show_legend_ghost(str(plan.legend))
		stage.fx.call("legend_banner", str(Database.fishing.legends[str(plan.legend)].name))
		hud.call("hold_challenge", 3.2)


## "?" da folha: a aula de novo na próxima linha.
func replay_lesson() -> void:
	_close_box()
	_practice_next = true
	new_round()


## Linha de treino: o plano é montado aqui, o `GameState` não fica sabendo (nada gasta, nada entra).
func _practice_round() -> void:
	var plan := LakeFishing.plan({"level": GameState.fishing_level(), "seed": _preview_seed + int(_screen_time * 60.0),
			"rod": GameState.current_rod(), "bait": "bait_worm", "hour": GameState.lake_hour(), "tutorial": true})
	practice = true
	tutorial = true
	_start(plan)
	phase = "play"


## Linha de teste: só o peixe escolhido na água, com a vara, a isca e a hora dele.
func _trial_round() -> void:
	var def := LakeFishing.species_def(trial)
	var bait := str(def.bait)
	var rod := TackleKit.rod_for(bait)
	var hour := str(def.get("hour", "any"))
	var is_legend: bool = Database.fishing.legends.has(trial)
	_preview_seed += 1
	var plan := LakeFishing.plan({"level": 8 if is_legend else int({"raso": 3, "meio": 5, "fundo": 7}[str(def.zone)]),
			"seed": hash("trial:%d:%d" % [Time.get_ticks_usec(), _preview_seed]), "rod": rod, "bait": bait, "piece": str(def.get("piece", "")),
			"hour": GameState.lake_hour() if hour == "any" else hour, "wanted": [] if is_legend else [trial],
			"legend": trial if is_legend else ""})
	var mine: Array = (plan.fish as Array).filter(func(row: Dictionary) -> bool: return str(row.id) == trial)
	if mine.is_empty():
		leave()
		return
	var row: Dictionary = mine[0]
	row.merge({"i": 0, "present": true, "keep": true}, true)
	plan.merge({"fish": [row], "queue_ok": [], "queue_other": [], "capacity": 1}, true)
	practice = true
	tutorial = false
	_start(plan)
	phase = "play"
	if trial_hooked:
		run.trial_hook(0)
		_drain()


## O cartão do teste: o que a pescaria daria, sem dar.
func _trial_outcome() -> Dictionary:
	var data := run.result()
	return {"caught": true, "fish": trial, "legend": bool(data.legend), "cm": float(data.cm), "class": str(data["class"]),
			"class_index": int(data.class_index), "qty": int(data.qty), "perfect": bool(data.perfect), "paws": int(data.paws),
			"first": false, "record": false, "previous_cm": 0.0, "xp": 0, "coins": 0, "items": {}, "chest": {}, "full": "",
			"challenge": {}, "almanac": [], "new_floats": []}


## Lagoa só de vitrine (sem isca): a cena aparece atrás da caixa de pesca.
func _preview_round() -> void:
	var bait := GameState.fishing.bait
	var plan := LakeFishing.plan({"level": GameState.fishing_level(), "seed": _preview_seed, "rod": GameState.current_rod(),
			"bait": bait if bait != "" else "bait_worm", "hour": GameState.lake_hour()})
	tutorial = false
	_start(plan)
	phase = "box"


func _start(plan: Dictionary) -> void:
	run = LakeFishing.new_run(plan)
	_drop_duel()
	_acc = 0.0
	_freeze = 0.0
	_zoom_left = 0.0
	_finger = -1
	_countering = false
	_sight = {}
	_announced = {}
	_tap_fish = -1
	var known := {}
	for row: Dictionary in plan.fish:
		var id := str(row.id)
		known[id] = seen(id) or bool(plan.get("tutorial", false))
	stage.heat_show = -1.0
	stage.reduced = Motion.reduced
	stage.setup(run, _height_u, known, str(plan.get("hour", GameState.lake_hour())), GameState.lake_float())
	hud.call("refresh")
	guide.call("start", tutorial)


# --- Quadro --------------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	var perf := PerfRecorder.begin()
	_tick(minf(delta, 0.1))
	PerfRecorder.end("lake.process", perf)


## Testes e capturas: avança o tempo em passos de 1/60 (com `manual`).
func advance(seconds: float) -> void:
	for i in maxi(1, roundi(seconds / LakeFishing.STEP)):
		_tick(LakeFishing.STEP)


func almanac_open() -> bool:
	return ResourceLoader.exists(ALMANAC) and (load(ALMANAC) as GDScript).call("current") != null


## Fator do tempo: o salto passa em câmera lenta.
func time_scale() -> float:
	if run != null and run.state == "fight" and run.fight.mood == "jump" and run.fight.warn_left <= 0.0 and not Motion.reduced:
		return 0.5
	return 1.0


func _tick(delta: float) -> void:
	if stage == null or run == null or phase == "closing":
		return
	if almanac_open():
		guide.call("tick", delta)  # a parte do livro da aula corre por cima dele
		return
	_screen_time += delta
	var paused := confirming or is_instance_valid(box)
	if _tap_fish >= 0:
		_tap_time += delta
		if _tap_time >= HOLD_BOOK:
			_open_fish_page(_tap_fish)
	var frozen := paused or bool(guide.call("frozen", run))
	if not paused:
		_time += delta
	if phase == "play" and not frozen:
		_step(delta)
	if run == null or phase == "closing":
		return
	var alpha := 1.0 if manual or phase != "play" or frozen else clampf(_acc / LakeFishing.STEP, 0.0, 1.0)
	if _zoom_left > 0.0:
		_zoom_left = maxf(0.0, _zoom_left - delta)
		stage.zoom = 1.0 + 0.08 * clampf(_zoom_left / 0.5, 0.0, 1.0)
	else:
		stage.zoom = 1.0
	stage.set_caught_time(maxf(0.0, CATCH_WAIT - _wait) if phase != "play" else 0.0)
	stage.render(alpha, 0.0 if paused else delta)
	if phase == "play" and not frozen:
		_watch(delta)
	if is_instance_valid(duel_view):
		duel_view.call("tick", 0.0 if paused else delta, alpha)
	hud.call("tick", delta)
	if is_instance_valid(card):
		card.call("tick", delta)
	guide.call("tick", delta)
	bench.visible = trial == "" and phase in ["play", "box"] and run.state == "aim" and not confirming
	bench.call("tick", delta)
	# O balão da vovó já diz o que fazer: sem a palavra de ordem por baixo.
	# Na briga nova a palavra é uma só, a da `LakeDuelView`.
	stage.fx.set("hush", bool(guide.call("showing")) or LakeDuelView.duel_of(run) != null)
	if phase == "landed" and not confirming:
		_wait -= delta
		if _wait <= 0.0:
			_after_landing()


func _step(delta: float) -> void:
	if _freeze > 0.0:
		_freeze -= delta
		return
	_acc += delta * time_scale()
	while _acc >= LakeFishing.STEP - 0.00001 and phase == "play":
		_acc -= LakeFishing.STEP
		if robot.is_valid():
			robot.call(run)
		run.step()
		_drain()
		if _freeze > 0.0 or bool(guide.call("frozen", run)):
			_acc = 0.0
			break
	_acc = maxf(_acc, 0.0)
	if run.state == "fight":
		if run.fight.countering and not _countering and _time - _praise_at > 2.6:
			_praise_at = _time
			stage.fx.call("praise", "Boa!", Color("9dff86"))
			stage.fx.call("sparks", _fish_pos(), Color("b7ff8a"), 6, 90.0)
			Haptics.tap()
		_countering = run.fight.countering


func _fish_pos() -> Vector2:
	if run.hooked >= 0:
		return run.fish[run.hooked].pos
	return run.lure


## Os eventos do motor viram efeitos, palavras e vibração.
func _drain() -> void:
	if run.events.is_empty():
		return
	var events := run.events
	run.events = []
	for event: Dictionary in events:
		_on_event(event)
		if phase == "closing" or run == null:
			return


## Palavra de ordem: sempre no mesmo lugar, logo acima do controle, uma de cada vez.
func _say(text: String, color := Color.WHITE, life := 1.0) -> void:
	stage.fx.call("order", text, color, life)


func _on_event(event: Dictionary) -> void:
	var fx := stage.fx
	guide.call("event", event)
	if is_instance_valid(duel_view):
		duel_view.call("event", event)
	match str(event.type):
		"splash":
			fx.call("splash", Vector2(float(event.x), 0.0), 1.0)
		"interest":
			Haptics.tap()
		"landed":
			# O "plim": a isca chegou na altura dela.
			var spot := Vector2(float(event.x), float(event.y))
			fx.call("ripple", spot, 30.0, Color("ffe97a"))  # em volta da isca, sem tapar
			fx.call("sparks", spot, Color("ffe97a"), 6, 70.0)
			Haptics.tap()
		"nibble":
			fx.call("ripple", run.lure, 16.0, Color.WHITE)
			Haptics.tap()
		"bored":
			var bored := run.fish[int(event.i)]
			fx.call("word", "...", bored.pos + Vector2(0, -40), Color("fff6dc"), 30, 1.3, 16.0)
		"bite":
			if run.suitor >= 0 and not practice:
				GameState.note_fish_tried(run.fish[run.suitor].id)
			fx.call("bite_on")
			fx.call("splash", Vector2(run.lure.x, 0.0), 0.7)
			stage.shake = 0.0 if Motion.reduced else 0.3
			stage.hop_left = 0.35
			Haptics.big()
		"scare":
			fx.call("bite_off")
			if str(event.why) == "late":
				_say("Fugiu!" if bool(event.get("gone", true)) else "Soltou... ele volta!", Color("ffb0a0"))
		"hooked":
			fx.call("bite_off")
			fx.call("drop_words")
			var perfect := bool(event.perfect)
			_say("Perfeita!" if perfect else "Boa!", Color("ffd93b") if perfect else Color.WHITE, 1.1)
			var one := run.fish[run.hooked]
			if run.duel == null:  # na briga nova a palavra é uma só
				fx.call("word", "Ei!", one.pos + Vector2(float(-one.dir) * 46.0, 34.0), Color("ffffff"), 24, 0.9, 18.0, "ei")
			fx.call("sparks", run.lure, Color("ffd93b") if perfect else Color.WHITE, 14 if perfect else 8, 150.0)
			fx.call("bubbles", run.lure, 8)
			if not Motion.reduced:
				_freeze = 0.06
				_zoom_left = 0.7
				# O zoom ancora perto da linha d'água: o Tiro nunca sai pela borda de cima.
				stage.zoom_focus = Vector2(stage.to_view(run.fish[run.hooked].pos).x, stage.surface * 0.3)
				stage.shake = 0.18
			Haptics.success()
			var species: String = run.fish[run.hooked].id
			var known := 0 if trial != "" else GameState.fish_known(species)  # no teste o cartão dele aparece sempre
			var error := "" if practice else GameState.lake_hook(run.hooked)
			if error != "":
				Events.toast_requested.emit(error)
				leave()
				return
			if run.duel != null:
				_build_duel()
			guide.call("hooked", species, known, bool(run.fish[run.hooked].legend), run.fish[run.hooked].extra_knots)
			hud.call("refresh")
		"warn":
			match str(event.kind):
				"run", "jerk", "wrap":
					_say("Puxe!", Color("ffd93b"))
				"dive", "jump", "shock":
					_say("Solte!", Color.WHITE)
				"feint":
					_say("Virou!", Color("ffd93b"))
				"cry":
					_say("Buá! Puxe!", Color("ffd93b"))
				"stuck":
					_say("Balance!", Color("ffd93b"))
				"sleep":
					_say("Zzz...", Color.WHITE)
			Haptics.tap()
		"mood":
			if str(event.mood) == "jump":
				fx.call("splash", Vector2(_fish_pos().x, 0.0), 1.2)
				stage.wet_left = 1.6 if _fish_pos().x < -30.0 else stage.wet_left
		"mud":
			fx.call("mud", _fish_pos())
		"duel_goal":
			stage.tug_left = 0.6
			stage.shake = 0.0 if Motion.reduced else 0.16
			fx.call("splash", Vector2(_fish_pos().x, 0.0), 0.6)
		"tired":
			_say("Recolha!", Color("9dff86"))
			fx.call("sparks", _fish_pos(), Color("ffe97a"), 8, 80.0)
			Haptics.success()
		"wiggle":
			fx.call("bubbles", _fish_pos(), 4)
			Haptics.tap()
		"unstuck":
			_say("Soltou!", Color("9dff86"))
		"snap":
			var at := stage.knot_at(clampi(int(event.knots), 0, 3))
			fx.call("knot_fall", at)
			fx.call("flash", Color("ff4636"), 0.35)
			_say("Um nó!", Color("ffb0a0"))
			stage.shake = 0.0 if Motion.reduced else 0.28
			Haptics.error()
		"gnaw":
			_say("Roendo!", Color("ffb0a0"))
		"perfect_jump":
			_say("Perfeito!", Color("ffd93b"))
			fx.call("sparks", _fish_pos(), Color("ffd93b"), 16, 170.0)
			Haptics.big()
		"snag":
			fx.call("sparks", Vector2(float(event.x), float(event.y)), Color("ff6a5a"), 8, 90.0)
			Haptics.error()
		"unsnag":
			_say("Livre!", Color("9dff86"))
		"bubble":
			var at := Vector2(float(event.x), float(event.y))
			var prize := LakeArt.tex("chest_closed") if bool(event.chest) else load(COIN_ICON) as Texture2D
			var items: Dictionary = event.get("items", {})
			if not bool(event.chest) and not items.is_empty():
				prize = stage.call("_icon_of", str(items.keys()[0]), COIN_ICON)
			# O prêmio só voa até o placar: nada de texto por cima da briga.
			fx.call("fly", prize, stage.to_view(at), Vector2(300.0, 34.0) if run.state == "fight" else Vector2(180.0, 34.0))
			fx.call("sparks", at, Color("ffe97a"), 10, 100.0)
			fx.call("bubbles", at, 5)
			Haptics.success()
		"power":
			_say("Força!", Color("ffd93b"))
			stage.shake = 0.0 if Motion.reduced else 0.25
			Haptics.big()
		"phase":
			_say("Outro truque!", Color("ffd93b"), 1.3)
		"critter":
			# A frase só nas duas primeiras vezes; depois o anel pulsando basta.
			_critter_talk = _teach("ui:lake_critter")
			if _critter_talk:
				fx.call("word", "Toque nela!", Vector2(clampf(float(event.x), -90.0, 90.0), float(event.y) - 46.0), Color("fff6dc"), 24, 2.0, 0.0, "critter")
		"critter_gone":
			fx.call("bubbles", Vector2(float(event.x), float(event.y)), 8)
			if _critter_talk:
				fx.call("word", "Xô!", Vector2(float(event.x), float(event.y) - 30.0), Color("fff6dc"), 28, 0.7, 24.0, "critter")
			Haptics.tap()
		"turtle_bite":
			fx.call("word", "A tartaruga!", run.lure + Vector2(0, -50), Color("b9f08a"), 28, 1.1, 24.0, "critter")
		"otter_steal":
			_say("A lontra!", Color("ffb0a0"))
			fx.call("flash", Color("ff4636"), 0.25)
			Haptics.error()
		"net":
			fx.call("drop_words")
			_finger = -1
			Haptics.success()
		"net_miss":
			_say("Quase!", Color("ffb0a0"))
			fx.call("splash", Vector2(run.net.center, 0.0), 0.7)
			Haptics.error()
		"caught":
			fx.call("drop_words")
			_say("Na rede!", Color("ffd93b"), 1.3)
			fx.call("splash", Vector2(run.net.center, 0.0), 1.8)
			fx.call("sparks", Vector2(run.net.center, -20.0), Color("ffd93b"), 18, 190.0)
			stage.joy_left = 1.4
			Haptics.big()
			_land(CATCH_WAIT)
		"escaped":
			fx.call("drop_words")
			fx.call("splash", Vector2(_fish_pos().x, maxf(0.0, _fish_pos().y - 20.0)), 0.8)
			_say("Escapou...", Color("ffb0a0"), 1.3)
			Haptics.error()
			_land(ESCAPE_WAIT)
	if str(event.type) == "state":
		hud.call("refresh")


## Verdadeiro nas duas primeiras vezes em que a frase `key` é pedida.
func _teach(key: String) -> bool:
	for step: int in [1, 2]:
		var id := "%s:%d" % [key, step]
		if not GameState.progress.seen.has(id):
			var keys: Array[String] = [id]
			GameState.mark_seen(keys)
			return true
	return false


## A tela da briga nova, criada só quando o peixe fisgado tem uma.
func _build_duel() -> void:
	_drop_duel()
	duel_view = (load(DUEL_VIEW) as GDScript).new()
	duel_view.name = "LakeDuelView"
	duel_view.z_index = 30
	add_child(duel_view)
	duel_view.call("setup", self, _k, _height_u)
	_raise_exit()


func _drop_duel() -> void:
	if is_instance_valid(duel_view):
		remove_child(duel_view)
		duel_view.queue_free()
	duel_view = null


func _land(seconds: float) -> void:
	phase = "landed"
	_wait = seconds
	_finger = -1
	if run.holding:
		run.release()
	hud.call("finger", Vector2.ZERO, false)
	outcome = {}
	if run.state == "escaped" and trial != "":
		hud.call("say_dog", "Argola na patinha. Ficou vermelha, tire o dedo!" if run.duel != null else "Escapou! Vem outro.", trial)
	elif run.state == "escaped" and not practice:
		var legend: bool = run.fish[run.hooked].legend
		var lost := run.fish[run.hooked].id
		outcome = GameState.lake_finish(run.report(), run)
		# O motivo de verdade e o que fazer, com o caminho até a dica.
		var why := str(GameState.fish_tips(lost).last)
		if run.duel != null:
			why = "Argola na patinha. Ficou vermelha, tire o dedo!"
		if why == "":
			why = "Ele volta outro dia!" if legend else "Quase!"
		hud.call("say_dog", why, lost)
		hud.call("refresh")


func _after_landing() -> void:
	if run.state == "escaped":
		if practice:
			_practice_next = true
		new_round()
		return
	if trial != "":
		outcome = _trial_outcome()
		_show_card()
		return
	if practice:
		phase = "lesson"
		guide.call("card", run.fish[run.hooked].id)
		return
	if outcome.is_empty():
		outcome = GameState.lake_finish(run.report(), run)
	if outcome.is_empty():
		new_round()
		return
	if not bool(outcome.caught):
		# A regra do dourado: sem as três patinhas ele volta para a água.
		hud.call("say_dog", "O dourado só se deixa pegar perfeito!" if str(outcome.reason) == "golden" else "Quase!")
		new_round()
		return
	_show_card()


func _show_card() -> void:
	_close_card()
	phase = "card"
	card = (load(RESULT) as GDScript).new()
	card.name = "LakeResult"
	card.z_index = 60
	add_child(card)
	card.call("setup", self, outcome, _k, _height_u)
	_raise_exit()
	hud.call("refresh")
	if trial == "" and bool(outcome.get("caught", false)) and str(outcome.get("full", "")) == "" and not bool(outcome.get("legend", false)):
		guide.call("card", str(outcome.fish))


func _close_card() -> void:
	if is_instance_valid(card):
		remove_child(card)
		card.queue_free()
	card = null


## Cartão: "Pescar mais".
func again() -> void:
	if phase != "card":
		return
	new_round()


func open_almanac(fish_id := "") -> void:
	if not ResourceLoader.exists(ALMANAC):
		return
	_drop_finger()
	(load(ALMANAC) as GDScript).call("open", _main if _main != null else get_tree().root, fish_id)


## Cartão com a geladeira cheia: ir guardar (o peixe espera) ou soltar.
func make_room() -> void:
	leave()
	Events.sheet_requested.emit("Geladeira", SheetBuilder.inventory_view("fridge"))


func release_fish() -> void:
	GameState.release_fish()
	new_round()


# --- Vara, isca e ajuda --------------------------------------------------------------------------------------------

## A folha de uma escolha ("rod", "bait" ou "piece").
func open_box(kind: String = "bait") -> void:
	if is_instance_valid(box) or stage == null or (run != null and run.state in ["fight", "net"]):
		return
	_drop_finger()
	box = (load(BOX) as GDScript).new()
	box.name = "TackleBox"
	box.z_index = 55
	add_child(box)
	box.call("setup", self, _k, _height_u, kind)
	box.z_index = 75  # o X da lagoa escurece junto: tocar fora fecha a folha
	bench.call("refresh")
	hud.call("refresh")


func _close_box() -> void:
	if is_instance_valid(box):
		remove_child(box)
		box.queue_free()
	box = null


## Fechou a folha: a linha volta a ser lançada com o que ficou escolhido (ainda não gastou nada). Sem isca, a lagoa
## fica de vitrine, com a bancadinha à mão.
func close_box(changed: bool) -> void:
	_close_box()
	if GameState.inventory.count(GameState.fishing.bait) <= 0:
		_preview_round()
	elif changed or GameState.lake_plan().is_empty() or phase == "box":
		new_round()
	hud.call("refresh")
	bench.call("refresh")


## O item escolhido voa da folha até o botão dele.
func fly(icon: Texture2D, from: Vector2, kind: String) -> void:
	if manual or Motion.reduced:
		return
	var picture := TextureRect.new()
	picture.texture = icon
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.size = Vector2(56, 40) * _k
	picture.z_index = 65
	add_child(picture)
	picture.position = _local_u(from) * _k + Vector2(120, 40) * _k
	var target: Vector2 = (bench.call("spot", kind) as Vector2) * _k - picture.size * 0.5
	var tween := picture.create_tween()
	tween.tween_property(picture, "position", target, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(picture.queue_free)


# --- Ver os peixes -------------------------------------------------------------------------------------------------

## Um peixe novo ~1 s na tela ganha cor e a etiqueta; o "?" pela metade abre "Para vencer".
func _watch(delta: float) -> void:
	_rare_hold = maxf(0.0, _rare_hold - delta)
	if practice or run.state not in ["aim", "cast", "sink", "lure", "nibble"]:
		return
	for i in run.fish.size():
		var one := run.fish[i]
		if not one.present:
			continue
		_announce_rare(one)
		if one.interest >= 0.5:
			GameState.note_fish_tried(one.id)
		# Com a dica na tela (de olho na isca) já conta como avistado: aparece colorido.
		if one.state in ["look", "approach", "nibble"] and one.interest >= float(run.d.attract.look) - 0.01 \
				and Database.fishing.fish.has(one.id) and not stage.known.get(one.id, false):
			if not seen(one.id):
				GameState.note_fish_sighted(one.id)
			stage.known[one.id] = true
		var view := stage.fish_view(i)
		if view == null or not view.visible or view.position.y < stage.surface_y() or view.position.y > _height_u - 30.0 \
				or view.position.x < 10.0 or view.position.x > 350.0:
			continue
		if _rare_hold > 0.0 or seen(one.id) or not Database.fishing.fish.has(one.id):
			continue
		_sight[i] = float(_sight.get(i, 0.0)) + delta
		if _sight[i] < 1.0:
			continue
		GameState.note_fish_sighted(one.id)
		stage.known[one.id] = true
		if not tutorial:
			hud.call("sighted", i, one.id)
		break


## Peixe raro à vista: "Raro!" (ou "Muito raro!") uma vez; o muito raro deixa o Tiro de orelha em pé.
func _announce_rare(one: LakeFishing.Swimmer) -> void:
	var view := stage.fish_view(one.i)
	if one.rarity < 2 or _announced.has(one.i) or view == null or not view.visible or tutorial:
		return
	if view.position.x < 14.0 or view.position.x > 346.0 or view.position.y < stage.surface_y() + 20.0 or view.position.y > _height_u - 40.0:
		return
	_announced[one.i] = true
	_rare_hold = 1.8
	hud.call("unsight")
	var color := Color("ffe36b") if one.rarity == 2 else Color("e9d6ff")
	hud.call("rare_word", one.i, LakeArt.rarity_name(one.rarity) + "!", color)
	stage.fx.call("sparks", one.pos, color, 10, 90.0)
	if one.rarity >= 3:
		stage.alert_left = 1.8
	Haptics.tap()


## Peixe debaixo do dedo (u de tela); -1 = nenhum.
func _fish_at(at: Vector2) -> int:
	for i in run.fish.size():
		var view := stage.fish_view(i)
		if view == null or not view.visible or not Database.fishing.fish.has(run.fish[i].id):
			continue
		var half := Vector2(maxf(34.0, view.length * 0.45), maxf(26.0, view.length * 0.28))
		if Rect2(view.position - half, half * 2.0).has_point(at):
			return i
	return -1


## Toque num peixe durante a mira: o almanaque abre na página dele, e o voltar devolve à mesma mira.
func _open_fish_page(i: int) -> void:
	_tap_fish = -1
	_finger = -1
	hud.call("finger", Vector2.ZERO, false)
	open_almanac(run.fish[i].id)
	var book: Object = (load(ALMANAC) as GDScript).call("current")
	if book != null:
		book.call("back_to_lake")


# --- Entrada -------------------------------------------------------------------------------------------------------

## Responde no mesmo quadro. Um dedo só (o segundo é ignorado) e o mouse emulado do toque não duplica.
func _input(event: InputEvent) -> void:
	if guide != null and stage != null and bool(guide.call("feed", event)):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_finger_down(touch.index, touch.position)
		else:
			_finger_up(touch.index)
	elif event is InputEventScreenDrag:
		var move := event as InputEventScreenDrag
		_finger_move(move.index, move.position, move.relative)
	elif event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_finger_down(MOUSE_ID, event.position)
			else:
				_finger_up(MOUSE_ID)
		elif event is InputEventMouseMotion:
			_finger_move(MOUSE_ID, event.position, event.relative)


func _local_u(point: Vector2) -> Vector2:
	return (point - global_position) / _k


func _finger_down(index: int, point: Vector2) -> void:
	# Com a folha da vara/isca/ajuda aberta o toque é dela: não atravessa até um peixe atrás.
	if phase != "play" or confirming or is_instance_valid(box) or _finger != -1 or run == null or run.finished() or almanac_open():
		return
	var at := _local_u(point)
	if bool(hud.call("blocks", at)) or bool(bench.call("blocks", at)) or EXIT_RECT.grow(4.0).has_point(at):
		return
	var world := stage.to_world(at)
	for critter in run.critters:
		if run.duel != null and run.state == "fight":
			break  # na briga nova não há bichos: o toque é sempre da argola
		if critter.active and not critter.leaving and critter.pos.distance_to(world) <= float(run.d[critter.kind].tap):
			run.tap_at(world)
			_drain()
			return
	if stage.dog_rect().has_point(at):
		if run.state == "fight" and run.fight.power >= 1.0:
			run.tap_dog()
			_drain()
			return
		if run.state == "lure" and not tutorial:
			# Toque no Tiro recolhe a isca para mirar de novo.
			run.recast()
			_drain()
			return
	_finger = index
	_finger_at = point
	# Mirando, tocar num peixe abre a página dele no almanaque; arrastar continua mirando.
	if run.state == "aim" and not tutorial and not run.holding:
		_tap_fish = _fish_at(at)
		if _tap_fish >= 0:
			_tap_start = point
			_tap_time = 0.0
			return
	hud.call("finger", at, true)
	guide.call("touched")
	run.press(world.x)
	if is_instance_valid(duel_view):
		duel_view.call("press_at", at)
	_drain()


func _finger_move(index: int, point: Vector2, relative: Vector2) -> void:
	if index != _finger or phase != "play" or confirming or run == null:
		return
	_finger_at = point
	if _tap_fish >= 0:
		if point.distance_to(_tap_start) < 10.0 * _k:
			return
		_tap_fish = -1
		run.press(stage.to_world(_local_u(_tap_start)).x)
		relative = point - _tap_start
	hud.call("finger", _local_u(point), true)
	if is_instance_valid(duel_view) and LakeDuelView.duel_of(run) != null:
		duel_view.call("drag_to", _local_u(point))  # argola: o ganho é por lado
	else:
		run.move(relative.x / _k, relative.y / _k)
	_drain()


func _finger_up(index: int) -> void:
	if index != _finger:
		return
	_finger = -1
	if is_instance_valid(duel_view):
		duel_view.call("lift")
	if _tap_fish >= 0:
		_open_fish_page(_tap_fish)
		return
	if stage != null:
		hud.call("finger", _local_u(_finger_at), false)
	if run != null and phase == "play" and not confirming:
		run.release()
		_drain()


func _drop_finger() -> void:
	if _finger != -1:
		_finger_up(_finger)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_ESCAPE and not almanac_open():
		_back()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree() and not almanac_open():
		_back()


# --- Sair ----------------------------------------------------------------------------------------------------------

## Voltar/Esc: fecha primeiro a folha aberta; senão é o X.
func _back() -> void:
	if is_instance_valid(box):
		close_box(false)
	else:
		ask_exit()

## X / voltar: fora da briga sai na hora; na briga pergunta.
func ask_exit() -> void:
	if phase == "closing":
		return
	if phase == "play" and run != null and run.state in ["fight", "net"]:
		if not confirming:
			_show_confirm()
		return
	leave()


func _show_confirm() -> void:
	_drop_finger()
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
	buttons.add_child(FrameCard.button("Sair", "yellow", 120.0, "ConfirmEnd", leave))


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
		GameState.cancel_lake()
		_release_host()
	if current == self:
		current = null
	LakeArt.release()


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
