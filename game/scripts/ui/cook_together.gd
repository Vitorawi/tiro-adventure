class_name CookTogether
extends Control
## "Capricha, chef!", o Cozinhar junto (docs/plans/cozinha/JUNTO_V3_JOGO.md): Picar, Mexer e Montar com o Tiro chef, em
## tela cheia. Casca: abre e fecha, toque, pausa, cartões e o registro do resultado. A regra é `CookPlay` (motor puro),
## o desenho é `CookStage`, o Tiro é `CookChef` e as ajudas são `CookHelp`.
## `spec` = {name, output, items, check: Callable, cook: Callable(estrelas, junto) -> "", on_done: Callable, mastery_key}.
## Os ingredientes só são gastos quando a pessoa escolhe Dar ao Tiro ou Guardar (fechar no cartão final = Guardar).

const PHASES := ["picar", "mexer", "montar"]
const TAP := 48.0

static var _current: CookTogether

var spec: Dictionary = {}
var phase := "intro"
var closing := false
var paused := false
var run: CookPlay.Run
var result: Dictionary = {}
## Melhor tentativa desta abertura (0 = nenhuma ainda).
var best_stars := 0
var last_stars := 0
## Testes: `manual` não anda sozinho (use `advance`); `robot.call(run, passo)` joga no lugar do dedo.
var manual := false
var robot := Callable()

var world: Node2D
var chef: CookChef
var stage: CookStage
var help: CookHelp

var _main: Node
var _background: Node2D
var _help_button: Button
var _quit_button: Button
var _card_host: Control
var _items: Array[String] = []
var _dish_type := ""
var _design := "paw"
var _scale := 1.0
var _acc := 0.0
var _committed := false
var _done_t := -1.0
var _rng := RandomNumberGenerator.new()


# --- Abrir / fechar ---------------------------------------------------------------------

static func open(host: Node, options: Dictionary) -> CookTogether:
	if is_instance_valid(_current):
		_current.cancel()
	var err := ""
	if (options.get("check", Callable()) as Callable).is_valid():
		err = str((options.check as Callable).call())
	if err != "":
		Events.toast_requested.emit(err)
		return null
	if not Packs.has_all(["cozinha"]):
		PackGate.open(["cozinha"], func() -> void: CookTogether.open(host, options))
		return null
	var game := CookTogether.new()
	game.name = "CookTogether"
	game.spec = options
	_current = game
	host.add_child(game)
	game._start()
	return game


static func current() -> CookTogether:
	return _current if is_instance_valid(_current) and not _current.closing else null


func _start() -> void:
	z_index = 4  # acima das telas; o HUD e as abas somem enquanto o minigame está aberto
	z_as_relative = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rng.randomize()
	for item: Variant in spec.get("items", []):
		_items.append(str(item))
	if _items.is_empty():
		_items.append("carrot")
	_dish_type = _find_dish_type()
	_design = CookPlay.design_for(_dish_type)
	_build()
	_hold_host()
	resized.connect(_layout)
	_new_run()
	_layout()
	set_process(true)
	set_process_unhandled_key_input(true)
	if _restore_tutorial_checkpoint():
		_begin()
	elif _guided():
		_begin()  # na aula guiada entra direto, sem cartão
	else:
		_show_intro()


func _find_dish_type() -> String:
	var key := str(spec.get("mastery_key", ""))
	if key.begins_with("dish:"):
		return key.get_slice(":", 1)
	var recipe_id := key.trim_prefix("recipe:")
	if not Database.recipes.has(recipe_id):
		for id: String in Database.recipes:
			if str(Database.recipes[id].get("output", "")) == str(spec.get("output", "")):
				recipe_id = id
				break
	var kind := str(Database.recipes.get(recipe_id, {}).get("dish_type", ""))
	if kind != "":
		return kind
	return str(DishRules.parse(str(spec.get("output", ""))).get("type", ""))


func _build() -> void:
	world = Node2D.new()
	world.name = "World"
	add_child(world)
	_background = Node2D.new()
	_background.name = "Kitchen"
	_background.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_background.draw.connect(_draw_background)
	world.add_child(_background)
	chef = CookChef.new()
	chef.name = "Chef"
	world.add_child(chef)
	stage = CookStage.new()
	stage.name = "Stage"
	world.add_child(stage)
	help = CookHelp.new()
	help.name = "Help"
	world.add_child(help)
	_help_button = _round_button("HelpButton", _ask_help)
	var mark := Label.new()
	mark.text = "?"
	mark.theme = HomeUi.theme(28, Color("4a2410"))
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_help_button.add_child(mark)
	mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_quit_button = _round_button("QuitButton", pause, "leash/hud/close")


## Botões redondos do topo com a arte dos outros minigames.
func _round_button(node_name: String, action: Callable, art: String = "circle") -> Button:
	var button := BagUi.plain_button(action)
	button.name = node_name
	button.focus_mode = Control.FOCUS_NONE
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var box := StyleBoxTexture.new()
	box.texture = CookArt.tex(art)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		button.add_theme_stylebox_override(state, box)
	button.visible = false
	add_child(button)
	return button


func _hold_host() -> void:
	var host := get_parent()
	if host == null or not host.has_method("set_hud_hidden"):
		return
	_main = host
	host.call("set_row2_blocker", "cook_together", true)
	host.call("set_hud_hidden", "cook_together", true)
	host.call("set_tabs_hidden", "cook_together", true)
	_pause_screens(true)


## A tela de trás não desenha nem anda enquanto o minigame está aberto.
func _pause_screens(on: bool) -> void:
	var screens := _main.get_node_or_null("Layout/Screens") as Control if is_instance_valid(_main) else null
	if screens == null:
		return
	screens.visible = not on
	screens.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


## Devolve ao jogo o que o minigame bloqueou (idempotente).
func _release_host() -> void:
	# A casca sendo desmontada junto (troca de save, teste reabrindo) não tem mais o que devolver.
	if not is_instance_valid(_main) or _main.is_queued_for_deletion() or _main.get_node_or_null("%MapTab") == null:
		_main = null
		return
	_pause_screens(false)
	_main.call("set_row2_blocker", "cook_together", false)
	_main.call("set_hud_hidden", "cook_together", false)
	_main.call("set_tabs_hidden", "cook_together", false)
	_main = null


func cancel() -> void:
	if closing:
		return
	# No cartão final nada se perde: fechar por qualquer motivo guarda o prato.
	if phase == "done":
		_commit()
	else:
		_note("quit")
	if GameState.week.tutorial.erase("cooking"):
		Events.week_tutorial_changed.emit()
	_close()


## Pular: cozinha como o botão Cozinhar (1 estrela, tempo cheio) e fecha. Nada queima, nada se perde.
func skip() -> void:
	if closing or _committed or phase == "done":
		return
	_committed = true
	_note("quit", {"pulou": 1})
	var err := str((spec.cook as Callable).call(1, false))
	if err != "":
		Events.toast_requested.emit(err)
	else:
		Events.toast_requested.emit("%s na fila" % str(spec.get("name", "Prato")))
		_done()
	_close()


func _done() -> void:
	var on_done: Callable = spec.get("on_done", Callable())
	if on_done.is_valid():
		on_done.call()


func _close() -> void:
	if closing:
		return
	closing = true
	if _current == self:
		_current = null
	_release_host()
	queue_free()


func _exit_tree() -> void:
	if not closing and phase == "done":
		_commit()
	if _current == self:
		_current = null
	_release_host()
	# Outra partida já aberta (teste reabrindo) continua usando os caches.
	if _current == null:
		CookArt.release()
		CookChef.release()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_ESCAPE and not closing:
		_back()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if closing:
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if not manual and phase in PHASES and not paused:
			pause()


## Esc ou voltar: no jogo pausa (ou continua); nos cartões fecha.
func _back() -> void:
	if phase in PHASES:
		if paused:
			resume()
		else:
			pause()
	elif phase != "done" or not _guided():  # na aula, o cartão final só sai pelo Dar ao Tiro
		cancel()


# --- Partida --------------------------------------------------------------------

func _level() -> int:
	return clampi(int(GameState.chef_info().level) + 1, 1, 9)


func _mastery_gesture_scale() -> float:
	return float(GameState.recipe_mastery(str(spec.get("mastery_key", ""))).get("gesture_scale", 1.0)) * GameState.chef_gesture_scale()


func _guided() -> bool:
	return WeekTutorial.enrolled() and not bool(WeekTutorial.record("cook").get("done", false))


func _new_run() -> void:
	var seen := {}
	for key: String in CookPlay.data().gestures:
		if GameState.progress.seen.has("ui:cook_" + key):
			seen[key] = true
	if _guided():
		seen.erase("drop")  # na aula, a primeira peça espera em cima do lugar em toda tentativa
	run = CookPlay.new_run(_items, _level(), {"h": _height(), "scale": _mastery_gesture_scale(), "design": _design, "seen": seen, "seed": _rng.randi()})
	var colors: Array = []
	for ing: Dictionary in run.ings:
		colors.append(CookStage.soup_color(str(ing.item)))
	stage.setup(run)
	stage.color = colors[0]
	for i in range(1, colors.size()):
		stage.color = stage.color.lerp(colors[i], 1.0 / (i + 1))
	stage.color = Color.from_hsv(stage.color.h, minf(1.0, stage.color.s * 1.18), stage.color.v)
	stage.dark = stage.color.darkened(0.2)
	help.setup(run)
	_done_t = -1.0
	_acc = 0.0


## Começa (ou recomeça) a jogar.
func _begin() -> void:
	_drop_card()
	paused = false
	phase = PHASES[run.stage]
	stage.quiet = false
	_help_button.visible = true
	_quit_button.visible = true
	chef.enter()
	_note("open", {"nivel": _level()})


## Cada rodada do fogão é uma partida no histórico.
func _note(phase_name: String, data: Dictionary = {}) -> void:
	GameState.note_play(phase_name, "cozinhar_junto:" + str(spec.get("output", spec.get("name", ""))), data)


func play_again() -> void:
	_new_run()
	_begin()
	_layout()


func pause() -> void:
	if closing or paused or not phase in PHASES:
		return
	paused = true
	run.drop_finger()
	var card := _card({"title": CookPlay.text("pause_title"), "animate": not Motion.reduced})
	card.add(_dish_picture(150.0, false))  # cartão curto demais deixa o miolo da moldura vazar pelas laterais
	card.add_text(CookPlay.text("pause_text"), &"SmallLabel")
	card.add_primary(CookPlay.text("continue"), resume).name = "ContinueButton"
	card.add_ghost(CookPlay.text("skip"), skip).name = "SkipButton"
	var quit := FrameCard.button(CookPlay.text("quit"), "yellow", 200.0, "QuitCardButton", cancel)
	card.box.add_child(quit)
	_tall_buttons(card)


func resume() -> void:
	if not paused:
		return
	paused = false
	_drop_card()


func _ask_help() -> void:
	if not paused and phase in PHASES:
		run.start_demo()
		chef.react("point")


func _process(delta: float) -> void:
	if not manual:
		advance(delta)


## Avança o minigame (a cena chama a cada quadro; os testes chamam com um passo fixo).
func advance(delta: float) -> void:
	var perf := PerfRecorder.begin()
	var dt := minf(delta, 0.1)
	var playing := phase in PHASES and not paused
	if playing:
		_acc += dt
		var steps := 0
		while _acc >= CookPlay.STEP and steps < 24 and not run.done:
			if robot.is_valid():
				robot.call(run, CookPlay.STEP)
			run.step(CookPlay.STEP)
			_acc -= CookPlay.STEP
			steps += 1
			_handle_events()
		if steps >= 24:
			_acc = 0.0
		_handle_events()
		if not run.done:
			var now: String = PHASES[run.stage]
			if now != phase:
				phase = now
				_save_checkpoint()
		chef.sniffing = run.stage == 1 and run.started and run.turn.is_empty() and run.speed_n >= run.green().x and run.speed_n <= run.green().y
		if run.stage == 2 and run.pstep == "cream" and not run.down:
			chef.maybe_lick()
		if help.advance(dt) and chef.reaction != "wave":
			chef.react("point")
		stage.advance(dt)
		if run.done:
			if _done_t < 0.0:
				_done_t = 0.0
			_done_t += dt
			if _done_t > 0.15:
				_finish_round()
	elif phase == "done" or phase == "intro":
		stage.advance(dt)
	chef.advance(dt)
	PerfRecorder.end("cook_together.tick", perf)


func _handle_events() -> void:
	for event: Dictionary in run.take_events():
		stage.apply(event)
		match str(event.e):
			"judge":
				var q := int(event.q)
				chef.react(["oops", "happy", "laugh"][q])
				if q == 0:
					Haptics.error()
				else:
					Haptics.tap()
			"mult":
				chef.react("party")
			"star":
				chef.react("party")
				Haptics.success()
			"turn":
				chef.react("point")
				Haptics.success()
			"cloche_down":
				Haptics.tap()
			"cloche_up":
				chef.react("cheer")
			"cream_done":
				chef.react("laugh")
			"stage":
				stage.clear_trail()
			"seen":
				GameState.mark_seen(["ui:cook_" + str(event.key)] as Array[String])


func _finish_round() -> void:
	phase = "done"
	run.drop_finger()
	last_stars = run.stars()
	best_stars = maxi(best_stars, last_stars)
	_note("end", {"estrelas": last_stars, "pontos": roundi(run.score)})
	_help_button.visible = false
	_quit_button.visible = false
	chef.react("cheer" if last_stars >= 2 else "happy")
	Haptics.success()
	_show_result()


# --- Registro ------------------------------------------------------------------

## Grava o prato (uma vez só) com a melhor tentativa. Devolve false se o fogão recusou.
func _commit() -> bool:
	if _committed:
		return not result.is_empty()
	_committed = true
	var stars := maxi(1, best_stars)
	var queue_before := GameState.station("stove").queue.size()
	var err := str((spec.cook as Callable).call(stars, true))
	if err != "":
		Events.toast_requested.emit(err)
		return false
	var entry: Dictionary = GameState.station("stove").queue[queue_before]
	result = {"stars": stars, "index": queue_before, "output": Database.entry_output(entry), "seconds": Database.entry_seconds(entry)}
	if WeekTutorial.enrolled():
		WeekTutorial.finish("cook")
		GameState.week.tutorial.erase("cooking")
	_done()
	return true


func _keep() -> void:
	_commit()
	_close()


func _give() -> void:
	if not _commit():
		_close()
		return
	var plate := GameState.cook_plate_now("stove", int(result.index))
	_close()
	if plate.has("error"):
		Events.toast_requested.emit(str(plate.error))
		return
	CookPanel.close_current(true)
	Events.screen_requested.emit(&"pet")
	var output := str(plate.item)
	# Antes da aula da comida (F02B) a papinha não é comida na hora: vai para a Mochila e a aula manda arrastá-la até ele.
	if output == GameState.food_lesson_item() and not GameState.food_lesson_done():
		Events.care_requested.emit("feed")
		return
	SheetBuilder.request_food(output, func() -> void:
		var line := GameState.taste_line(output)
		if line != "":
			Events.toast_requested.emit(line))


# --- Cartões -------------------------------------------------------------------

func _card(options: Dictionary) -> ModalCard:
	_drop_card()
	_card_host = Control.new()
	_card_host.name = "CookResultHost"
	_card_host.z_index = 11
	_card_host.z_as_relative = false
	_card_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card_host)
	_card_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return ModalCard.open(_card_host, options)


func _drop_card() -> void:
	if is_instance_valid(_card_host):
		_card_host.name = "OldCard"
		_card_host.queue_free()
	_card_host = null


func _tall_buttons(card: ModalCard) -> void:
	for node: Node in card.box.find_children("*", "Button", true, false):
		var button := node as Button
		button.custom_minimum_size.y = maxf(button.custom_minimum_size.y, TAP)


## Prato desenhado dentro da tigela, para os cartões. `played` mostra como a pessoa fez; senão o desenho pronto.
func _dish_picture(width: float, played: bool) -> Control:
	var holder := Control.new()
	holder.name = "DishPicture"
	var size_art: Array = CookPlay.data().art.bowl
	var height := width * float(size_art[1]) / float(size_art[0])
	holder.custom_minimum_size = Vector2(width, height)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var picture := CookStage.new()
	picture.setup(run)
	picture.color = stage.color
	picture.dark = stage.dark
	picture.preview = Rect2(0, 0, width, height)
	picture.preview_played = played
	holder.add_child(picture)
	return holder


func _best_record() -> Dictionary:
	return GameState.dish_record(str(spec.get("mastery_key", "")))


func _show_intro() -> void:
	phase = "intro"
	stage.quiet = true
	_help_button.visible = false
	_quit_button.visible = false
	var card := _card({"title": "Cozinhar junto"})
	card.add_text(str(spec.get("name", "Prato")), &"TitleLabel")
	card.add(_dish_picture(200.0, false))
	var record := _best_record()
	var best := int(record.get("stars", 0))
	if best > 0 and int(record.get("made", 0)) > 0:
		card.add_text(CookPlay.text("best") % best, &"SmallLabel")
		card.add(_stars_row(best, "BestStars"))
	else:
		card.add_text(CookPlay.text("best_none"), &"SmallLabel")
	card.add(_chip(CookPlay.text("card_prize"), "PrizeChip"))
	card.add_primary(CookPlay.text("cook"), _begin).name = "CookButton"
	card.add_ghost(CookPlay.text("skip"), skip).name = "SkipButton"
	_tall_buttons(card)


func _chip(value: String, node_name: String) -> Control:
	var chip := StepCardUi.wood_chip(UiKit.ctl_icon("clock"), value, "", Callable(), node_name)
	chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return chip


func _stars_row(count: int, node_name: String) -> Control:
	var row := Control.new()
	row.name = node_name
	row.custom_minimum_size = Vector2(170, 46)
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.set_meta("count", count)
	var picture := TextureRect.new()
	picture.texture = CookPanel.stars_texture(count, true)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(picture)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return row


## Barras por etapa; a mais fraca fica destacada quando faltou estrela.
func _stage_bars(worst: int) -> Control:
	var list := UiKit.vbox(6)
	list.name = "StageBars"
	for i in 3:
		var row := UiKit.hbox(8)
		var label := Label.new()
		label.text = str(CookPlay.data().stage_names[i])
		label.theme = HomeUi.theme(16, Color("b0461a") if i == worst else Color("4a2410"))
		label.custom_minimum_size.x = 70
		row.add_child(label)
		var value := run.part(i)
		var bar := Control.new()
		bar.name = "Bar%d" % i
		bar.set_meta("value", value)
		bar.custom_minimum_size = Vector2(150, 16)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.draw.connect(func() -> void:
			var back := StyleBoxFlat.new()
			back.bg_color = Color("e3c9a0")
			back.set_corner_radius_all(8)
			bar.draw_style_box(back, Rect2(Vector2.ZERO, bar.size))
			var fill := back.duplicate() as StyleBoxFlat
			fill.bg_color = Color("ff8a4c") if i == worst else Color("ffb21f")
			bar.draw_style_box(fill, Rect2(0, 0, maxf(16.0, bar.size.x * value), bar.size.y)))
		row.add_child(bar)
		list.add_child(row)
	return list


func _show_result() -> void:
	var stars := best_stars
	var perfect := run.counts[0] == 0 and run.counts[1] == 0
	var short := size.y < 720.0
	var card := _card({"title": CookPlay.text("card_perfect" if perfect else "card_title"), "confetti": stars == 3 and not Motion.reduced,
		"haptic": "success", "separation": 6})
	card.add(_dish_picture(104.0 if short else 134.0, true))
	card.add_text(str(spec.get("name", "Prato")), &"StrongLabel")
	card.add(_stars_row(stars, "ResultStars"))
	var chips := HFlowContainer.new()
	chips.alignment = FlowContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_child(StepCardUi.wood_chip(UiKit.ctl_icon("clock"), "Tempo −%d%%" % roundi(CookRules.time_cut(stars) * 100.0), "", Callable(), "TimeChip"))
	card.add(chips)
	if last_stars < best_stars:
		card.add_text(CookPlay.text("this_try") % last_stars, &"SmallLabel")
	var worst := -1
	if stars < 3:
		worst = 0
		for i in range(1, 3):
			if run.part(i) < run.part(worst):
				worst = i
	card.add(_stage_bars(worst))
	if _guided():
		_only_give(card)
	elif stars < 3:
		var cuts := run.cuts()
		var next := float(cuts.second) if stars == 1 else float(cuts.third)
		var tip := str(CookPlay.data().text.tips[worst])
		if next - run.fraction() <= 0.12:
			tip = CookPlay.text("almost") % str(CookPlay.data().stage_names[worst])
		var label := card.add_text(tip, &"SmallLabel")
		label.name = "Tip"
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_primary(CookPlay.text("retry"), play_again).name = "RetryButton"
		_button_pair(card, "yellow")
	else:
		_button_pair(card, "green")
	_tall_buttons(card)


## Na aula só dá para seguir: um botão, com a mãozinha em cima. Guardar e tentar de novo vêm a partir da próxima.
func _only_give(card: ModalCard) -> void:
	var button := card.add_primary(CookPlay.text("give"), _give)
	button.name = "GiveToTiro"
	var hand := GuideHand.new()
	hand.z_index = 1
	_card_host.add_child(hand)
	hand.tap(func() -> Vector2: return button.get_global_rect().get_center() + Vector2(0, 8) if is_instance_valid(button) else Vector2.INF, 1.0)


## Dar ao Tiro e Guardar lado a lado; `give_kind` = o verde é o Dar ao Tiro só quando não há "Tentar de novo".
func _button_pair(card: ModalCard, give_kind: String) -> void:
	var gap := 8.0
	var row := UiKit.hbox(int(gap))
	row.name = "PairRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var keep_w := 104.0
	var give_w := card.inner() - gap - keep_w
	row.add_child(FrameCard.button(CookPlay.text("keep"), "yellow", keep_w, "KeepDish", _keep))
	row.add_child(FrameCard.button(CookPlay.text("give"), give_kind, give_w, "GiveToTiro", _give))
	card.box.add_child(row)


# --- Tutorial e retomada --------------------------------------------------------

## Área de trabalho da etapa atual, na tela (para quem precisar apontar).
func tutorial_rect() -> Rect2:
	if run == null:
		return Rect2()
	var rect := Rect2()
	match phase:
		"picar":
			rect = Rect2(12, run.chop_y() - 74, 336, 148)
		"mexer":
			var pot := run.pot()
			rect = Rect2(pot.x, pot.y, pot.w, pot.h)
		"montar":
			var bowl := run.bowl()
			rect = Rect2(bowl.x, bowl.y, bowl.w, bowl.h)
		_:
			return Rect2()
	return Rect2(global_position + to_screen(rect.position), rect.size * _scale)


func _save_checkpoint() -> void:
	if not _guided():
		return
	GameState.week.tutorial.cooking = {"phase": phase, "output": spec.get("output", ""), "items": _items.duplicate(),
		"key": spec.get("mastery_key", ""), "score": run.score, "by": run.by.duplicate(), "combo": run.combo, "counts": run.counts.duplicate()}
	Events.week_tutorial_changed.emit()


## Volta ao começo da etapa em que a aula guiada foi fechada.
func _restore_tutorial_checkpoint() -> bool:
	var checkpoint: Dictionary = GameState.week.tutorial.get("cooking", {})
	if not _guided() or checkpoint.get("output", "") != spec.get("output", "") or checkpoint.get("items", []) != _items:
		return false
	var index := PHASES.find(str(checkpoint.get("phase", "")))
	if index < 1:
		return false
	run.score = float(checkpoint.get("score", 0.0))
	var by: Array = checkpoint.get("by", [0.0, 0.0, 0.0])
	var counts: Array = checkpoint.get("counts", [0, 0, 0])
	for i in 3:
		run.by[i] = float(by[i])
		run.counts[i] = int(counts[i])
	run.combo = int(checkpoint.get("combo", 0))
	run.mult = CookPlay.combo_mult(run.combo)
	run._enter_stage(index)
	run.take_events()
	return true


# --- Tela e toque ---------------------------------------------------------------

func _height() -> float:
	var k := minf(size.x / 360.0, size.y / 640.0)
	return clampf(size.y / maxf(0.01, k), 640.0, 820.0) if size.x > 1.0 else 780.0


func _layout() -> void:
	if size.x < 2.0:
		return
	_scale = minf(size.x / 360.0, size.y / 640.0)
	var h := _height()
	if run != null:
		run.h = h
	world.scale = Vector2(_scale, _scale)
	world.position = Vector2(roundf((size.x - 360.0 * _scale) / 2.0), roundf(maxf(0.0, size.y - h * _scale) / 2.0))
	chef.position = Vector2(180.0, run.counter())
	# O balão mora entre a barra de estrelas e o chapéu: em tela baixa o Tiro encolhe um pouco para caber.
	help.balloon_h = 58.0 if h >= 740.0 else 50.0
	chef.size = clampf((run.counter() - 62.0 - help.balloon_h) / CookChef.TALL, 140.0, 214.0)
	help.tail_y = run.counter() - chef.size * CookChef.TALL + 2.0
	for entry: Array in [[_help_button, Vector2(278, 34)], [_quit_button, Vector2(328, 34)]]:
		var button: Button = entry[0]
		var side := maxf(46.0, 44.0 * _scale)
		button.size = Vector2(side, side)
		button.position = to_screen(entry[1]) - button.size / 2.0
		button.queue_redraw()
	_background.queue_redraw()


func _draw_background() -> void:
	if run == null:
		return
	var counter := run.counter()
	var full := Rect2(-world.position / _scale, size / _scale)
	_background.draw_rect(full.grow(2.0), Color("c06a22"))
	var kitchen := CookArt.tex("kitchen")
	var grow := maxf(1.0, (full.end.y - counter) / (782.0 - 332.0))
	var width := 360.0 * grow
	var rect := Rect2(180.0 - width / 2.0, counter - 332.0 * grow, width, CookArt.height_for(kitchen, width))
	_background.draw_texture_rect(kitchen, rect, false)
	# Telas largas: a mesma cozinha espelhada dos lados (a emenda some no espelho).
	var i := 1
	while rect.position.x - width * (i - 1) > full.position.x or rect.end.x + width * (i - 1) < full.end.x:
		for side: int in [-1, 1]:
			var x := rect.position.x + width * i * side
			var mirrored := i % 2 == 1
			_background.draw_set_transform(Vector2(x + (width if mirrored else 0.0), rect.position.y), 0.0, Vector2(-1.0 if mirrored else 1.0, 1.0))
			_background.draw_texture_rect(kitchen, Rect2(Vector2.ZERO, rect.size), false)
			_background.draw_set_transform(Vector2.ZERO)
		i += 1


## Ponto do mundo (360 de largura) em coordenadas deste Control: serve ao toque e aos testes.
func to_screen(point: Vector2) -> Vector2:
	return world.position + point * _scale


func to_world(point: Vector2) -> Vector2:
	return (point - world.position) / maxf(_scale, 0.001)


## Só o mouse: o toque chega como mouse (`emulate_mouse_from_touch`) e o segundo dedo é ignorado.
func _gui_input(event: InputEvent) -> void:
	if closing or paused or not phase in PHASES:
		return
	var button := event as InputEventMouseButton
	if button != null:
		if button.button_index != MOUSE_BUTTON_LEFT:
			return
		var at := to_world(button.position)
		if button.pressed:
			stage.clear_trail()
			run.press(at)
			if run.stage == 0:
				stage.trail_point(at)
		else:
			run.release(at)
		_handle_events()
		accept_event()
		return
	var motion := event as InputEventMouseMotion
	if motion != null and run.down:
		var at := to_world(motion.position)
		run.move(at)
		if run.stage == 0:
			stage.trail_point(at)
		_handle_events()
		accept_event()
