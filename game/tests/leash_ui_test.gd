extends SceneTree
## Etapa 02 do plano "Praça e mata": a tela do Passear junto (LeashWalk), o painel Passeios com os dois jeitos de passear
## e a volta do passeio com patinhas e régua de coragem. Toque real (eventos de mouse empurrados na viewport); o relógio
## do jogo é passado nos passos (`tick`) e no `test_time`, para a rodada inteira rodar em segundos.
##   godot --headless --path game -s res://tests/leash_ui_test.gd

const T0 := 1791936000.0
const DT := 1.0 / 30.0

var failures := 0
var state: Node
var events: Node
var db: Node
var main: Control
var leash: GDScript
var toasts: Array[String] = []
var worlds: Array[String] = []
var places: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()
	create_timer(240.0).timeout.connect(func() -> void:
		push_error("LEASH UI: tempo excedido")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("LEASH UI: " + message)


func frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func game() -> Control:
	return leash.call("running") as Control


func _fresh() -> void:
	state.set("test_time", T0)
	state.set("unlimited_storage", false)
	state.call("reset")
	state.set("test_time", T0)
	state.get("progress").seen["intro"] = true
	state.get("growth").phase = "teething"
	var p: RefCounted = state.get("progress")
	for id: String in ["main_2_order", "nina_meet", "nina_walk", "park_leash", "park_first_walk"]:
		p.claimed_quests[id] = true
	p.stats["walk"] = 10
	state.call("dev_add_courage", 6)  # Praça e mata: Rua das flores pede o degrau 1 de coragem
	_rest()
	toasts.clear()
	worlds.clear()


func _rest() -> void:
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").updated_at = float(state.get("test_time"))


func quiet_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])


# --- Toque real ----------------------------------------------------------------------------------

func press(point: Vector2) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = point
	click.global_position = point
	click.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(click)


func release(point: Vector2) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = false
	click.position = point
	click.global_position = point
	root.push_input(click)


func stage_point() -> Vector2:
	return Vector2(180, 300)


func click(button: Control) -> void:
	var center := root.get_final_transform() * (button.get_global_transform_with_canvas() * (button.size * 0.5))
	press(center)
	release(center)
	await frames(2)


## Um passo do jogo + o relógio de parede do teste.
func step(walk: Control, seconds: float = DT) -> void:
	state.set("test_time", float(state.get("test_time")) + seconds)
	walk.call("tick", seconds)


func steps(walk: Control, seconds: float) -> void:
	var left := seconds
	while left > 0.0 and is_instance_valid(walk):
		var d := minf(DT, left)
		step(walk, d)
		left -= d


func open_manual(route: String) -> Control:
	_rest()
	var opened: Variant = leash.call("open", main, route, {"manual": true})
	await frames(2)
	check(opened != null and game() != null, "abre " + route + ": " + str(toasts))
	return game()


## Bot de toque: segura nos sustos e solta nos cheiros; no resto mantém o ritmo no verde. Roda até a rodada terminar.
func play_round(walk: Control, perfect: bool = true) -> void:
	var guard := 0
	var holding := false
	var last_point := stage_point()
	while is_instance_valid(walk) and not bool(walk.get("finished")) and guard < 6000:
		guard += 1
		var want := false
		var st := str(walk.get("state"))
		var rhythm := float(walk.get("rhythm"))
		var events_list: Array = walk.get("_events")
		var next := int(walk.get("_next"))
		var duration := float(walk.get("_duration"))
		var progress := float(walk.get("progress"))
		if perfect:
			want = rhythm > 0.58
			if next < events_list.size():
				var event: Dictionary = events_list[next]
				var ahead := (float(event.t) - progress) * duration
				if str(event.kind) in ["scare", "story"] and ahead < float(db.get("leash").warn_seconds) + 0.2:
					want = true
				elif str(event.kind) == "scent" and ahead < 1.1:
					want = false
		if st == "sulk":
			want = false
		if st == "frozen":
			var rect := walk.call("tiro_rect") as Rect2
			if not holding or not rect.has_point(last_point):
				if holding:
					release(last_point)
					holding = false
				last_point = rect.get_center()
				press(last_point)
				holding = true
		elif st == "tutorial":
			want = str(walk.get("_tut_wait")) == "scare"
			if want != holding:
				if want:
					last_point = stage_point()
					press(last_point)
				else:
					release(last_point)
				holding = want
		else:
			if want != holding:
				if want:
					last_point = stage_point()
					press(last_point)
				else:
					release(last_point)
				holding = want
		step(walk)
	if holding:
		release(last_point)
	check(guard < 6000, "a rodada termina (passos %d) estado=%s progresso=%.2f ritmo=%.2f prox=%s esp=%s" % [guard, str(walk.get("state")) if is_instance_valid(walk) else "-", float(walk.get("progress")) if is_instance_valid(walk) else 0.0, float(walk.get("rhythm")) if is_instance_valid(walk) else 0.0, str(walk.get("_next")) if is_instance_valid(walk) else "-", str(walk.get("_tut_wait")) if is_instance_valid(walk) else "-"])


func wait_for(node_name: String, max_frames: int = 160) -> Node:
	for i in max_frames:
		await process_frame
		var found := main.find_child(node_name, true, false)
		if found != null and found.is_visible_in_tree():
			return found
	return null


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))  # relógio injetado: o teste passa o tempo
	events = root.get_node("Events")
	db = root.get_node("Database")
	leash = load("res://scripts/ui/leash_walk.gd")
	Motion.reduced = true
	events.toast_requested.connect(func(text: String) -> void: toasts.append(text))
	events.world_requested.connect(func(world: String, place: String) -> void:
		worlds.append(world)
		places.append(place))
	root.size = Vector2i(360, 780)
	await frames(2)
	_fresh()
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(4)
	quiet_modals()
	check((db.call("leash_problems") as Array).is_empty(), "leash.json coerente: %s" % [db.call("leash_problems")])
	await _panel()
	await _open_by_button()
	await _touch_rhythm()
	await _full_round()
	await _scare_and_calm()
	await _cancel_by_tab()
	await _finish_early()
	await _only_first_skips()
	await _ir_opens_menu()
	await _confirm_screen()
	await _skip_first()  # antes do tutorial: ele termina entrando na Praça e daí 'Conhecer a Praça' não aparece mais
	await _tutorial()
	await _forest()
	print("LEASH UI: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


# --- 1. Painel Passeios ----------------------------------------------------------------------------

func _greens(panel: Node) -> int:
	var count := 0
	for button: Node in panel.find_children("*", "Button", true, false):
		if bool(button.get_meta("wood_primary", false)):
			count += 1
	return count


func _panel() -> void:
	_fresh()
	var panel: Control = load("res://scripts/ui/progression_ui.gd").call("walks_panel")
	root.add_child(panel)
	await frames(3)
	var junto := panel.find_child("LeashGo_park_loop", true, false)
	check(junto is Button and not bool((junto as Button).get_meta("wood_primary", false)), "Passear junto da Volta na praça é amarelo (o verde vai ao caminho novo)")
	check(_greens(panel) == 1, "só um verde no painel (%d)" % _greens(panel))
	var start := panel.find_child("StartWalk_park_loop", true, false) as Button
	check(start != null and "Deixar" in start.text and "2 min" in start.text and not bool(start.get_meta("wood_primary", false)), "Deixar passear é amarelo: '%s'" % (start.text if start != null else "?"))
	var flower := panel.find_child("LeashGo_flower_street", true, false)
	check(flower is Button and bool(flower.get_meta("wood_primary", false)), "o Passear junto do caminho novo (aberto mais recente) é o único verde")
	check(panel.find_child("WalkCard_to_park", true, false) == null and panel.find_child("WalkCard_forest_trail", true, false) == null, "caminhos só-junto ficam fora da lista")
	check(panel.find_child("CourageStrip", true, false) != null and panel.find_child("CourageBar", true, false) != null, "régua de coragem no topo")
	check(panel.find_child("CourageReady", true, false) != null, "selo da coragem cheia do período")
	var best := panel.find_child("LeashBest_park_loop", true, false)
	check(best != null and int(best.get_meta("paws")) == 0, "melhores patinhas: nenhuma ainda")
	state.get("park").leash_best["park_loop"] = 2
	panel.queue_free()
	await frames(2)
	panel = load("res://scripts/ui/progression_ui.gd").call("walks_panel")
	root.add_child(panel)
	await frames(3)
	check(int(panel.find_child("LeashBest_park_loop", true, false).get_meta("paws")) == 2, "melhores patinhas gravadas aparecem (2)")
	# Coragem cheia usada no período: o selo some.
	state.get("park").courage_period = str(state.call("_leash_period"))
	panel.queue_free()
	await frames(2)
	panel = load("res://scripts/ui/progression_ui.gd").call("walks_panel")
	root.add_child(panel)
	await frames(3)
	check(panel.find_child("CourageReady", true, false) == null, "coragem do período usada: sem selo")
	# Caminho bloqueado: cadeado com o motivo do motor.
	state.get("progress").stats["walk"] = 0
	state.call("dev_reset_courage")
	state.get("park").leash_best.clear()
	panel.queue_free()
	await frames(2)
	panel = load("res://scripts/ui/progression_ui.gd").call("walks_panel")
	root.add_child(panel)
	await frames(3)
	var locked := panel.find_child("Locked_LeashGo_flower_street", true, false)
	var reason := str(state.call("leash_walk_error", "flower_street"))
	check(locked != null and reason != "" and str(locked.get_meta("reason", "")) == reason, "caminho bloqueado mostra o motivo '%s'" % reason)
	check(panel.find_child("LeashGo_flower_street", true, false) == null, "bloqueado não tem botão de ir")
	# Sem energia: nenhum botão, só o motivo.
	state.get("progress").stats["walk"] = 10
	state.get("dog").needs["energy"] = 6.0
	state.get("dog").updated_at = float(state.get("test_time"))
	panel.queue_free()
	await frames(2)
	panel = load("res://scripts/ui/progression_ui.gd").call("walks_panel")
	root.add_child(panel)
	await frames(3)
	check(panel.find_child("LeashGo_park_loop", true, false) == null and panel.find_child("StartWalk_park_loop", true, false) == null, "sem energia: nada de botão")
	check(panel.find_child("Locked_StartWalk_park_loop", true, false) != null, "sem energia: o motivo aparece")
	panel.queue_free()
	await frames(2)


# --- 2. Abrir pelo botão -----------------------------------------------------------------------------

func _open_by_button() -> void:
	_fresh()
	var panel: Control = load("res://scripts/ui/progression_ui.gd").call("walks_panel")
	root.add_child(panel)
	await frames(3)
	var button := panel.find_child("LeashGo_park_loop", true, false) as Button
	var energy_before := float(state.get("dog").call("get_need", "energy", state.call("now")))
	button.pressed.emit()
	await frames(2)
	var walk := game()
	check(walk != null, "o minigame abre pelo botão")
	panel.queue_free()
	if walk == null:
		return
	check(main.call("hud_hidden"), "HUD escondido durante o passeio")
	check((main.get("_row2_blockers") as Dictionary).has("leash_walk"), "linha 2 do HUD bloqueada")
	check(not (state.get("park").leash_open as Dictionary).is_empty(), "a rodada fica aberta no estado")
	check(float(state.get("dog").call("get_need", "energy", state.call("now"))) < energy_before, "gasta energia ao começar")
	for node_name: String in ["LeashStage", "LeashTiro", "LeashLais", "LeashLine", "RhythmMeter", "RhythmMarker", "LeashProgress", "LeashHint"]:
		check(walk.find_child(node_name, true, false) != null, "nó " + node_name)
	check(walk.find_child("LeashExit", true, false) == null, "não há botão Sair: só Terminar (ou Pular no primeiro passeio)")
	walk.call("cancel")
	await frames(2)
	check(game() == null and (state.get("park").leash_open as Dictionary).is_empty(), "Sair desfaz a rodada")
	check(not main.call("hud_hidden"), "HUD volta ao sair")


# --- 3. Segurar e soltar mexe no ritmo ---------------------------------------------------------------

func _touch_rhythm() -> void:
	_fresh()
	var walk := await open_manual("park_loop")
	if walk == null:
		return
	steps(walk, DT)
	var start := float(walk.get("rhythm"))
	var marker := walk.find_child("RhythmMarker", true, false) as Control
	var start_x := marker.position.x
	press(stage_point())
	check(bool(walk.get("holding")), "dedo encostado = segurando")
	steps(walk, 0.5)
	var low := float(walk.get("rhythm"))
	check(low < start, "segurar baixa o ritmo (%.2f -> %.2f)" % [start, low])
	check(marker.position.x < start_x, "o marcador desce junto")
	release(stage_point())
	check(not bool(walk.get("holding")), "soltou")
	steps(walk, 0.8)
	check(float(walk.get("rhythm")) > low, "soltar sobe o ritmo")
	var before := float(walk.get("progress"))
	steps(walk, 1.0)
	check(float(walk.get("progress")) > before, "o caminho anda")
	# Guia curta anda mais devagar que a solta.
	var slow_from := float(walk.get("progress"))
	press(stage_point())
	steps(walk, 1.0)
	var held_gain := float(walk.get("progress")) - slow_from
	release(stage_point())
	check(held_gain > 0.0 and held_gain < 1.0 / float(walk.get("_duration")), "segurando anda a 0,6 da velocidade (%.4f)" % held_gain)
	# Tocar no Terminar não conta como segurar a guia (e a confirmação que abre pausa o jogo).
	var finish_button := walk.find_child("LeashFinish", true, false) as Control
	var center := finish_button.get_global_rect().get_center()
	press(center)
	check(not bool(walk.get("holding")), "o toque no Terminar não segura a guia")
	release(center)
	await frames(2)
	walk.call("cancel")
	await frames(2)


# --- 4. Rodada inteira por toque ---------------------------------------------------------------------

func _full_round() -> void:
	_fresh()
	var walk := await open_manual("park_loop")
	if walk == null:
		return
	quiet_modals()
	await play_round(walk, true)
	var outcome: Dictionary = walk.get("outcome")
	check(not outcome.is_empty() and not outcome.has("error"), "a rodada termina sem erro: %s" % [outcome])
	check(int(outcome.get("paws", 0)) >= 2, "rodada boa dá 2 ou 3 patinhas (%s)" % outcome.get("paws", 0))
	check((state.get("park").leash_open as Dictionary).is_empty(), "rodada fechada no estado")
	check(game() == null and not main.call("hud_hidden"), "a tela fecha e o HUD volta")
	var sheet := await wait_for("LeashPaws")
	check(sheet != null, "a volta do passeio mostra as patinhas")
	if sheet == null:
		return
	var earned := 0
	for paw: Node in sheet.get_children():
		if bool(paw.get_meta("earned", false)):
			earned += 1
	check(earned == int(outcome.paws), "patinhas douradas = resultado (%d de %d)" % [earned, int(outcome.paws)])
	var gain := main.find_child("CourageGain", true, false) as Label
	check(gain != null and ((gain.text.begins_with("+") and "coragem" in gain.text) or gain.text.begins_with("Agora ele é")), "ganho de coragem: '%s'" % (gain.text if gain != null else "?"))
	check(main.find_child("CourageBar", true, false) != null, "régua de coragem na volta")
	check(main.find_child("FirstRoute", true, false) != null, "selo de caminho novo na 1ª vez")
	check(main.find_child("EnterWorld", true, false) == null and main.find_child("CloseResult", true, false) != null, "caminho comum: só 'Oba!'")
	var ok := main.find_child("CloseResult", true, false) as Control
	check(ok.size.y >= 44.0, "botão da volta com alvo >= 44")
	await click(ok)
	await frames(8)
	# A mesma coisa de novo no mesmo período: a coragem já contou.
	state.set("test_time", float(state.get("test_time")) + 120.0)
	var again := await open_manual("park_loop")
	if again == null:
		return
	quiet_modals()
	await play_round(again, false)
	var sheet_two := await wait_for("LeashPaws")
	check(sheet_two != null and main.find_child("CourageUsed", true, false) != null, "2ª rodada do período: 'Coragem já contou'")
	var ok_two := main.find_child("CloseResult", true, false) as Control
	if ok_two != null:
		await click(ok_two)
	await frames(8)


# --- 5. Susto: foge, trava e só o dedo em cima dele acalma --------------------------------------------

func _scare_and_calm() -> void:
	_fresh()
	var walk := await open_manual("park_loop")
	if walk == null:
		return
	quiet_modals()
	var events_list: Array = walk.get("_events")
	var scare := -1
	for event: Dictionary in events_list:
		if str(event.kind) == "scare":
			scare = int(event.i)
	check(scare >= 0, "o plano tem um susto")
	var guard := 0
	while str(walk.get("state")) != "frozen" and guard < 4000 and is_instance_valid(walk):
		guard += 1
		step(walk)
	check(str(walk.get("state")) == "frozen", "sem segurar, o Tiro foge e trava")
	check(walk.find_child("CalmRing", true, false).is_visible_in_tree() and walk.find_child("ScareSprite", true, false).visible, "anel de acalmar e o susto à vista")
	steps(walk, 1.0)
	var stopped := float(walk.get("progress"))
	steps(walk, 2.0)
	check(is_equal_approx(float(walk.get("progress")), stopped), "o caminho para enquanto ele está travado")
	# Dedo fora do Tiro não acalma.
	var rect := walk.call("tiro_rect") as Rect2
	var far := Vector2(20, 760)
	press(far)
	steps(walk, 2.0)
	check(str(walk.get("state")) == "frozen" and float(walk.get("_calm_t")) == 0.0, "toque fora do Tiro não acalma")
	release(far)
	# Dedo em cima dele, mas solto antes do tempo: zera.
	rect = walk.call("tiro_rect") as Rect2
	press(rect.get_center())
	steps(walk, 0.5)
	check(float(walk.get("_calm_t")) > 0.3, "segurando em cima dele o anel enche")
	release(rect.get_center())
	steps(walk, 0.1)
	check(float(walk.get("_calm_t")) == 0.0, "soltar antes do tempo zera o anel")
	# Segura até acalmar.
	rect = walk.call("tiro_rect") as Rect2
	press(rect.get_center())
	steps(walk, float(db.get("leash").calm_seconds) + 0.3)
	release(rect.get_center())
	check(str(walk.get("state")) == "walk" and (walk.get("_calmed") as Array).has(scare), "acalmou e o passeio segue")
	await play_round(walk, true)
	var outcome: Dictionary = walk.get("outcome")
	check(not outcome.has("error") and int(outcome.get("paws", 0)) >= 1, "termina depois de acalmar: %s" % [outcome])
	quiet_modals()
	await frames(6)


# --- 6. Aba no meio ------------------------------------------------------------------------------------

func _cancel_by_tab() -> void:
	_fresh()
	var energy_before := float(state.get("dog").call("get_need", "energy", state.call("now")))
	var opened: Variant = leash.call("open", main, "park_loop", {})
	await frames(3)
	check(opened != null and game() != null, "abre com o relógio de verdade")
	check(float(state.get("dog").call("get_need", "energy", state.call("now"))) < energy_before, "energia gasta enquanto joga")
	main.call("show_screen", &"map")
	await frames(3)
	check(game() == null, "tocar numa aba fecha o minijogo")
	check((state.get("park").leash_open as Dictionary).is_empty(), "a rodada aberta some")
	check(is_equal_approx(float(state.get("dog").call("get_need", "energy", state.call("now"))), energy_before), "energia devolvida")
	check(not main.call("hud_hidden") and not (main.get("_row2_blockers") as Dictionary).has("leash_walk"), "HUD e linha 2 de volta")
	check(int(state.get("progress").call("stat", "leash_walk")) == 0, "nada foi contado")
	main.call("show_screen", &"pet")
	await frames(2)
	# Esc também sai.
	_rest()
	leash.call("open", main, "park_loop", {})
	await frames(2)
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	root.push_input(key)
	await frames(2)
	check(game() == null and (state.get("park").leash_open as Dictionary).is_empty(), "Esc sai sem gastar")


# --- 7. Tutorial (Até a Praça) -------------------------------------------------------------------------

func _tutorial() -> void:
	_fresh()
	state.get("park").leash_tutorial = 0
	var walk := await open_manual("to_park")
	if walk == null:
		return
	quiet_modals()
	var panel := walk.find_child("LeashTutorial", true, false) as Control
	check(panel != null and panel.visible, "o tutorial abre explicando o passo 1")
	check(str(walk.get("state")) == "tutorial", "o jogo está pausado no passo 1")
	steps(walk, 2.0)
	check(float(walk.get("progress")) == 0.0, "pausado: nada anda até segurar")
	press(stage_point())
	check(int(state.get("park").leash_tutorial) == 1, "segurou: passo 1 salvo")
	check(panel.visible and "Solte" in (walk.find_child("TutorialText", true, false) as Label).text, "agora pede para soltar")
	steps(walk, 1.0)
	check(float(walk.get("progress")) == 0.0, "ainda pausado até soltar")
	release(stage_point())
	check(int(state.get("park").leash_tutorial) == 2 and str(walk.get("state")) == "walk", "soltou: passo 2 salvo e o jogo anda")
	# Dali em diante: cheiro e susto pausam e só seguem com a ação certa.
	var saw_scent := false
	var saw_scare := false
	var guard := 0
	var holding := false
	while is_instance_valid(walk) and str(walk.get("state")) != "ending" and guard < 6000:
		guard += 1
		if str(walk.get("state")) == "tutorial":
			var wait := str(walk.get("_tut_wait"))
			if wait == "scent":
				saw_scent = true
				if holding:
					release(stage_point())
					holding = false
			elif wait == "scare":
				saw_scare = true
				var frozen_progress := float(walk.get("progress"))
				steps(walk, 0.5)
				check(float(walk.get("progress")) == frozen_progress, "susto no tutorial: pausado até segurar")
				if not holding:
					press(stage_point())
					holding = true
		step(walk)
	if holding:
		release(stage_point())
	check(saw_scent or saw_scare, "o tutorial explicou cheiro ou susto")
	check(str(walk.get("state")) == "ending", "chegou ao fim do caminho")
	check(str(walk.get("_tut_wait")) == "end" and (walk.find_child("LeashTutorialNext", true, false) as Control).visible, "o fim espera o toque em 'Vamos!'")
	steps(walk, 3.0)
	check(not bool(walk.get("finished")), "o fim não passa sozinho")
	(walk.find_child("LeashTutorialNext", true, false) as Button).pressed.emit()
	steps(walk, 1.5)
	var outcome: Dictionary = walk.get("outcome")
	check(not outcome.is_empty() and not outcome.has("error"), "o tutorial termina sem falhar: %s" % [outcome])
	check(int(state.get("park").leash_tutorial) >= 5, "tutorial concluído no estado")
	check(str(outcome.get("end_world", "")) == "park", "termina na Praça")
	var enter := await wait_for("EnterWorld")
	check(enter != null, "a volta oferece 'Conhecer a Praça'")
	if enter != null:
		check(bool((enter as Button).get_meta("wood_primary", false)) and "Praça" in (enter as Button).text, "EnterWorld é o verde: '%s'" % (enter as Button).text)
		check(main.find_child("CloseResult", true, false) != null, "e o amarelo 'Depois' fecha")
		worlds.clear()
		await click(enter as Control)
		check("park" in worlds, "tocar leva à Praça (%s)" % [worlds])
	await frames(6)
	# Depois do tutorial a mesma rota não repete os balões.
	_rest()
	var again := await open_manual("to_park")
	if again != null:
		check(not (again.find_child("LeashTutorial", true, false) as Control).visible and str(again.get("state")) == "walk", "tutorial concluído não pausa de novo")
		again.call("cancel")
		await frames(2)


# --- Terminar no meio e Pular o primeiro passeio -----------------------------------------------------

func _finish_early() -> void:
	_fresh()
	var walk := await open_manual("park_loop")
	if walk == null:
		return
	quiet_modals()
	var finish := walk.find_child("LeashFinish", true, false) as Button
	var skip := walk.find_child("LeashSkip", true, false) as Button
	check(finish != null and finish.visible and (skip == null or not skip.visible), "passeio normal: Terminar sempre visível, sem Pular")
	check(finish != null and finish.size.y >= 44.0 and finish.size.x >= 44.0, "Terminar com alvo >= 44")
	check(finish != null and Rect2(Vector2.ZERO, Vector2(360, 780)).encloses(finish.get_global_rect()), "Terminar dentro da tela")
	# No começo (antes do mínimo): a confirmação diz que não conta; Continuar volta ao passeio parado até então.
	steps(walk, 3.0)
	await click(finish)
	await frames(2)
	check(bool(walk.get("confirming")) and walk.find_child("ConfirmText", true, false) != null, "Terminar abre a confirmação")
	check("não conta" in str(walk.call("confirm_text")), "antes de 20 por cento: diz que não conta (%s)" % walk.call("confirm_text"))
	var held_progress := float(walk.get("progress"))
	walk.call("tick", 5.0)
	check(is_equal_approx(float(walk.get("progress")), held_progress), "com a confirmação aberta o passeio fica parado")
	await click(walk.find_child("ConfirmKeep", true, false) as Control)
	check(game() == walk and not bool(walk.get("confirming")) and walk.find_child("LeashConfirm", true, false) == null, "Continuar volta ao passeio")
	await click(finish)
	await frames(2)
	await click(walk.find_child("ConfirmEnd", true, false) as Control)
	check(game() == null and int(state.get("progress").call("stat", "leash_walk")) == 0, "terminar cedo demais não conta nada")
	check(not toasts.is_empty() and "cedo" in toasts[toasts.size() - 1], "e avisa (%s)" % [toasts])
	# No meio: conta o caminho, mostra o cartão com o selo "Terminou cedo".
	_fresh()
	walk = await open_manual("park_loop")
	if walk == null:
		return
	quiet_modals()
	steps(walk, float(walk.get("_duration")) * 0.55)
	check(float(walk.get("progress")) > 0.3, "andou um trecho (%.2f)" % float(walk.get("progress")))
	finish = walk.find_child("LeashFinish", true, false) as Button
	var seen: Array[Dictionary] = []
	events.leash_walk_finished.connect(func(result: Dictionary) -> void: seen.append(result), CONNECT_ONE_SHOT)
	await click(finish)
	await frames(2)
	var text := str(walk.call("confirm_text"))
	check("%" in text and "andou" in text and "coragem" in text, "a confirmação diz o que ele ganha (%s)" % text)
	await click(walk.find_child("ConfirmEnd", true, false) as Control)
	var outcome: Dictionary = seen[0] if not seen.is_empty() else {}
	check(not outcome.is_empty() and not outcome.has("error") and bool(outcome.get("early", false)), "Terminar no meio conclui: %s" % [outcome])
	check(int(state.get("progress").call("stat", "leash_walk:park_loop")) == 1, "o caminho conta")
	check(game() == null and (state.get("park").leash_open as Dictionary).is_empty(), "a tela fecha")
	var sheet := await wait_for("LeashPaws")
	check(sheet != null and main.find_child("EarlyChip", true, false) != null, "o cartão de volta mostra 'Terminou cedo'")
	var ok := main.find_child("CloseResult", true, false) as Control
	if ok != null:
		await click(ok)
	await frames(8)


## Depois do primeiro passeio (andando ou pulando) o passeio da Praça só tem Terminar: sem Pular e sem botão Sair.
func _only_first_skips() -> void:
	for how: String in ["skip", "stat"]:
		_fresh()
		state.get("park").leash_tutorial = 0
		var first := await open_manual("to_park")
		if first == null:
			return
		quiet_modals()
		check(bool(state.call("leash_tutorial_pending", "to_park")), "antes de passear: tutorial pendente (%s)" % how)
		if how == "skip":
			await click(first.find_child("LeashSkip", true, false) as Control)
		else:
			# Passeio contado por outro caminho (DEV/antigo): o tutorial não pode reaparecer.
			first.call("cancel")
			await frames(2)
			state.get("progress").stats["leash_walk:to_park"] = 1
		check(int(state.get("progress").call("stat", "leash_walk:to_park")) >= 1, "primeiro passeio contado (%s)" % how)
		check(not bool(state.call("leash_tutorial_pending", "to_park")), "tutorial feito para sempre (%s)" % how)
		quiet_modals()
		var again := await open_manual("to_park")
		if again != null:
			check(not (again.find_child("LeashSkip", true, false) as Control).visible, "o mesmo caminho de novo não tem Pular (%s)" % how)
			again.call("cancel")
			await frames(2)
		var loop := await open_manual("park_loop")
		if loop == null:
			return
		quiet_modals()
		var finish := loop.find_child("LeashFinish", true, false) as Control
		var skip := loop.find_child("LeashSkip", true, false) as Control
		check(finish != null and finish.visible and (skip == null or not skip.visible), "park_loop: só Terminar, sem Pular (%s)" % how)
		check(loop.find_child("LeashExit", true, false) == null, "park_loop: sem botão Sair (%s)" % how)
		loop.call("cancel")
		await frames(2)
		await frames(4)


## O "Ir" de um passo que pede Passear junto abre o menu de Passeios (e não o minijogo); só o primeiro passeio vai direto.
func _ir_opens_menu() -> void:
	_fresh()
	quiet_modals()
	var places_script := load("res://scripts/ui/places.gd") as GDScript
	worlds.clear()
	places.clear()
	places_script.call("go", {"leash": "park_loop"})
	await frames(2)
	check(game() == null, "o Ir não começa o minijogo direto")
	check("park" in worlds and "walk" in places, "o Ir abre o menu de Passeios no portão da Praça (%s / %s)" % [worlds, places])
	check(str((load("res://scripts/ui/walks_ui.gd") as GDScript).get("focus_route")) == "park_loop", "o caminho pedido fica em destaque")
	# O primeiro passeio (cartão trancado da Praça) continua indo direto.
	state.get("park").leash_tutorial = 0
	state.get("progress").stats.erase("leash_walk:to_park")
	places_script.call("go", {"leash": "to_park"})
	await frames(2)
	check(game() != null, "o primeiro passeio (Até a Praça) começa direto")
	if game() != null:
		game().call("cancel")
		await frames(2)


## A confirmação do Terminar (visual v2): texto, botões Continuar (verde) e Terminar (amarelo), alvos >= 44, dentro da tela.
func _confirm_screen() -> void:
	_fresh()
	var walk := await open_manual("park_loop")
	if walk == null:
		return
	quiet_modals()
	steps(walk, float(walk.get("_duration")) * 0.3)
	await click(walk.find_child("LeashFinish", true, false) as Control)
	await frames(3)
	var keep := walk.find_child("ConfirmKeep", true, false) as Button
	var end := walk.find_child("ConfirmEnd", true, false) as Button
	var card := walk.find_child("ConfirmCard", true, false) as Control
	check(keep != null and end != null and card != null, "confirmação com Continuar e Terminar")
	if keep != null and end != null and card != null:
		check(keep.size.y >= 44.0 and end.size.y >= 44.0 and keep.size.x >= 44.0 and end.size.x >= 44.0, "botões com alvo >= 44")
		check(bool(keep.get_meta("wood_primary", false)) and not bool(end.get_meta("wood_primary", false)), "Continuar é o verde, Terminar o amarelo")
		check(Rect2(Vector2.ZERO, Vector2(360, 780)).encloses(card.get_global_rect()), "cartão dentro da tela (%s)" % card.get_global_rect())
		check(card.get_global_rect().encloses(keep.get_global_rect()) and card.get_global_rect().encloses(end.get_global_rect()), "botões dentro do cartão")
	check("andou" in str(walk.call("confirm_text")) and "guardada" in str(walk.call("confirm_text")), "antes da metade: diz que a coragem do dia fica guardada (%s)" % walk.call("confirm_text"))
	await click(keep)
	check(game() == walk and not bool(walk.get("confirming")), "Continuar volta ao passeio")
	walk.call("cancel")
	await frames(2)


func _skip_first() -> void:
	_fresh()
	state.get("park").leash_tutorial = 0
	var walk := await open_manual("to_park")
	if walk == null:
		return
	quiet_modals()
	var skip := walk.find_child("LeashSkip", true, false) as Button
	var finish := walk.find_child("LeashFinish", true, false) as Button
	check(skip != null and skip.visible and (finish == null or not finish.visible), "primeiro passeio: Pular no lugar de Terminar")
	check(skip != null and skip.size.y >= 44.0 and Rect2(Vector2.ZERO, Vector2(360, 780)).encloses(skip.get_global_rect()), "Pular com alvo >= 44 e dentro da tela")
	var coins_before := int(state.get("coins"))
	await click(skip)
	check(game() == null and (state.get("park").leash_open as Dictionary).is_empty(), "a tela fecha")
	check(int(state.get("progress").call("stat", "leash_walk:to_park")) == 1, "Pular conta o caminho: a Praça abre")
	check(int(state.get("coins")) == coins_before, "sem prêmio")
	var enter := await wait_for("EnterWorld")
	check(enter != null, "a volta oferece Conhecer a Praça")
	check(main.find_child("CourageUsed", true, false) != null, "texto de passeio pulado")
	var later := main.find_child("CloseResult", true, false) as Control
	if later != null:
		await click(later)  # 'Depois': o botão da Praça fica para o tutorial testar (ele leva o mundo atual para lá)
	await frames(6)


# --- 8. Trilha do Bosque termina na mata ---------------------------------------------------------------

func _forest() -> void:
	_fresh()
	state.call("dev_leash_ready", "forest_trail")
	var walk := await open_manual("forest_trail")
	if walk == null:
		return
	quiet_modals()
	await play_round(walk, true)
	var outcome: Dictionary = walk.get("outcome")
	check(not outcome.has("error") and str(outcome.get("end_world", "")) == "nature", "a trilha termina na Natureza: %s" % [outcome])
	var enter := await wait_for("EnterWorld")
	check(enter != null and "mata" in (enter as Button).text, "botão 'Entrar na mata'")
	if enter != null:
		worlds.clear()
		await click(enter as Control)
		check("nature" in worlds, "tocar leva à mata (%s)" % [worlds])
	await frames(4)
