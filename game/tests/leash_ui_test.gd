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
	state.call("dev_skip_leash_hints")
	state.set("test_time", T0)
	state.get("progress").seen["intro"] = true
	state.get("growth").phase = "teething"
	var p: RefCounted = state.get("progress")
	for id: String in ["main_2_order", "nina_meet", "nina_walk", "park_leash", "park_first_walk"]:
		p.claimed_quests[id] = true
	p.stats["walk"] = 10
	p.stats["leash_training"] = 1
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


## Centro de um dos dois botões grandes da rodada aberta (em coordenadas da viewport).
func pad_point(walk: Control, node_name: String) -> Vector2:
	var pad := walk.find_child(node_name, true, false) as Control
	return root.get_final_transform() * (pad.get_global_transform_with_canvas() * (pad.size * 0.5))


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


## Bot de toque: pula no instante ideal de cada obstáculo e petisco, segura nos sustos e toca rápido nos cheiros. `perfect`
## falso = não aperta nada. Roda até a rodada terminar.
func play_round(walk: Control, perfect: bool = true) -> void:
	var guard := 0
	var holding := false
	var tapped := {}
	var point := pad_point(walk, "PadJump")
	var hold_point := pad_point(walk, "PadDuck")
	var warn := float(db.get("leash").warn_seconds)
	var hold_for := float(db.get("leash").hold_seconds)
	while is_instance_valid(walk) and not bool(walk.get("finished")) and guard < 9000:
		guard += 1
		var want_hold := false
		var want_tap := false
		if perfect:
			var clock := float(walk.get("_clock"))
			var duration := float(walk.get("_duration"))
			var st := str(walk.get("state"))
			var events_list: Array = walk.get("_events")
			var phases: Dictionary = walk.get("_ev")
			match st:
				"walk":
					load("res://tests/helpers/leash_bot.gd").call("apply_due", walk, clock, tapped)
					for i in range(int(walk.get("_first")), events_list.size()):
						var event: Dictionary = events_list[i]
						var t := float(event.t) * duration
						var phase := str((phases[i] as Dictionary).phase)
						if str(event.kind) in ["scare", "story"] and phase != "done" and clock >= t - warn + 0.05 and clock <= t + hold_for + 0.1:
							want_hold = true
				"standoff":
					want_hold = true
				"tutorial":
					var wait := str(walk.get("_tut_wait"))
					want_tap = wait in ["jump", "treat"]
					want_hold = wait == "scare"
		if want_tap:
			if holding:
				release(hold_point)
				holding = false
			press(point)
			release(point)
		elif want_hold != holding:
			if want_hold:
				press(hold_point)
			else:
				release(hold_point)
			holding = want_hold
		step(walk)
	if holding:
		release(hold_point)
	check(guard < 9000, "a rodada termina (passos %d) estado=%s progresso=%.2f relógio=%.2f espera=%s" % [guard, str(walk.get("state")) if is_instance_valid(walk) else "-", float(walk.get("progress")) if is_instance_valid(walk) else 0.0, float(walk.get("_clock")) if is_instance_valid(walk) else 0.0, str(walk.get("_tut_wait")) if is_instance_valid(walk) else "-"])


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
	# A Trilha do Bosque virou passeio de plataforma; aqui ela volta ao motor antigo, que ainda serve o Pôr do sol e o Mirante.
	(db.get("leash_course").routes as Dictionary).erase("forest_trail")
	# As voltas deste teste são as completas (cheiro, susto, amigo): a calma da 1ª vez (`leash.first`) tem teste próprio.
	(db.get("walks").walks.park_loop.leash as Dictionary).erase("first")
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
	# A tela antiga é provada no pôr do sol (a praça e a rua viraram percurso; a tela dela é outra etapa).
	for key: String in ["courage_level", "quests"]:
		(db.get("walks").walks.sunset_walk.requirements as Dictionary).erase(key)
	await _open_by_button()
	await _touch_jump()
	await _full_round()
	await _scare_hold()
	await _cancel_by_tab()
	await _finish_early()
	await _ir_opens_menu()
	await _confirm_screen()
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
	# A caixa abre no caminho novo mais longo, com UM verde, e mostra os nove passeios de uma vez.
	var fresh := str(panel.get("selected"))
	check(bool(state.call("leash_walk_error", fresh) == ""), "abre num caminho que dá para fazer agora: " + fresh)
	var junto := panel.find_child("LeashGo_" + fresh, true, false)
	check(junto is Button and bool((junto as Button).get_meta("wood_primary", false)), "Passear junto é o botão verde")
	check(_greens(panel) == 1, "só um verde na caixa (%d)" % _greens(panel))
	for id: String in db.get("walks").order:
		check(panel.find_child("WalkCard_" + id, true, false) is Button, "o cartão de %s está à vista" % id)
	panel.call("choose", "park_loop")
	await frames(2)
	check(bool(panel.find_child("WalkCard_park_loop", true, false).get_meta("selected", false)), "o cartão tocado fica marcado")
	check(panel.find_child("LeashGo_park_loop", true, false) != null and _greens(panel) == 1, "tocar no cartão leva o passeio ao palco")
	var start := panel.find_child("StartWalk_park_loop", true, false) as Button
	check(start != null and not bool(start.get_meta("wood_primary", false)), "Deixar é o amarelo")
	check(panel.find_child("CourageReady", true, false) != null, "selo da coragem cheia do período")
	check(panel.find_child("LevelTrack_park_loop", true, false) != null, "a trilha dos níveis está no palco")
	var levels := 0
	for n in 10:
		levels += int(panel.find_child("Level_%d" % (n + 1), true, false) != null)
	check(levels == 10, "os dez níveis à vista (%d)" % levels)
	panel.queue_free()
	await frames(2)
	var detail: Control = load("res://scripts/ui/walks_ui.gd").call("detail_board", "park_loop")
	root.add_child(detail)
	await frames(3)
	var best := detail.find_child("LeashBest_park_loop", true, false)
	check(best != null and int(best.get_meta("paws")) == 0, "melhores patinhas: nenhuma ainda")
	detail.queue_free()
	await frames(2)
	state.get("park").leash_best["park_loop"] = 2
	detail = load("res://scripts/ui/walks_ui.gd").call("detail_board", "park_loop")
	root.add_child(detail)
	await frames(3)
	check(int(detail.find_child("LeashBest_park_loop", true, false).get_meta("paws")) == 2, "melhores patinhas gravadas aparecem (2)")
	detail.queue_free()
	await frames(2)
	panel = load("res://scripts/ui/progression_ui.gd").call("walks_panel")
	root.add_child(panel)
	await frames(3)
	# Coragem cheia usada no período: o selo some.
	state.get("park").courage_period = str(state.call("_leash_period"))
	panel.queue_free()
	await frames(2)
	panel = load("res://scripts/ui/progression_ui.gd").call("walks_panel")
	root.add_child(panel)
	await frames(3)
	panel.call("choose", "park_loop")
	await frames(2)
	check(panel.find_child("LeashGo_park_loop", true, false) != null and panel.find_child("CourageReady", true, false) == null, "coragem do período usada: sem selo")
	# Caminho bloqueado: cadeado com o motivo do motor.
	state.get("progress").stats["walk"] = 0
	state.call("dev_reset_courage")
	state.get("park").leash_best.clear()
	panel.queue_free()
	await frames(2)
	panel = load("res://scripts/ui/progression_ui.gd").call("walks_panel")
	root.add_child(panel)
	await frames(3)
	panel.call("choose", "flower_street")
	await frames(2)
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
	panel.call("choose", "park_loop")
	await frames(2)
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
	panel.call("choose", "sunset_walk")
	await frames(2)
	var button := panel.find_child("LeashGo_sunset_walk", true, false) as Button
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
	for node_name: String in ["LeashStage", "LeashObjects", "LeashTiro", "LeashLais", "LeashLine", "LeashScore", "LeashProgress", "LeashHint"]:
		check(walk.find_child(node_name, true, false) != null, "nó " + node_name)
	check(walk.find_child("LeashExit", true, false) == null, "não há botão Sair: só Terminar (ou Pular no primeiro passeio)")
	walk.call("cancel")
	await frames(2)
	check(game() == null and (state.get("park").leash_open as Dictionary).is_empty(), "Sair desfaz a rodada")
	check(not main.call("hud_hidden"), "HUD volta ao sair")


# --- 3. Tocar pula; o pontos e o relógio andam ------------------------------------------------------

func _touch_jump() -> void:
	_fresh()
	var walk := await open_manual("sunset_walk")
	if walk == null:
		return
	steps(walk, DT)
	check(float(walk.get("_jump_t")) < 0.0, "parado no chão")
	press(stage_point())
	check(float(walk.get("_jump_t")) < 0.0 and (walk.get("_inputs") as Array).is_empty(), "tocar fora dos botões não pula")
	release(stage_point())
	press(pad_point(walk, "PadJump"))
	check(float(walk.get("_jump_t")) >= 0.0, "tocar em Pular faz o Tiro pular na hora")
	steps(walk, 0.2)
	check((walk.get("_tiro") as Control).position.y < (walk.get("_stage") as Control).size.y * 0.8 - 20.0, "no ar o Tiro sobe")
	var taps_before := (walk.get("_inputs") as Array).size()
	release(pad_point(walk, "PadJump"))
	press(pad_point(walk, "PadJump"))
	check((walk.get("_inputs") as Array).size() == taps_before + 1, "no ar o segundo toque em Pular vira o pulo duplo")
	release(pad_point(walk, "PadJump"))
	steps(walk, 1.6)
	check(float(walk.get("_jump_t")) < 0.0, "o pulo duplo termina em menos de dois segundos")
	var before := float(walk.get("progress"))
	steps(walk, 1.0)
	check(float(walk.get("progress")) > before, "o caminho anda sozinho")
	# O Terminar não conta como toque de pulo.
	var jumps := (walk.get("_inputs") as Array).size()
	var finish_button := walk.find_child("LeashFinish", true, false) as Control
	var center := finish_button.get_global_rect().get_center()
	press(center)
	check((walk.get("_inputs") as Array).size() == jumps, "o toque no Terminar não pula")
	release(center)
	await frames(2)
	walk.call("cancel")
	await frames(2)


# --- 4. Rodada inteira por toque ---------------------------------------------------------------------

func _full_round() -> void:
	_fresh()
	var walk := await open_manual("sunset_walk")
	if walk == null:
		return
	quiet_modals()
	await play_round(walk, true)
	var outcome: Dictionary = walk.get("outcome")
	check(not outcome.is_empty() and not outcome.has("error"), "a rodada termina sem erro: %s %s" % [outcome, toasts])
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
	var gain_chip := main.find_child("CourageGain", true, false)
	var gain := gain_chip.find_child("Amount", true, false) as Label if gain_chip != null else null
	check(gain != null and gain.text.begins_with("+"), "ganho de coragem: '%s'" % (gain.text if gain != null else "?"))
	var message := main.find_child("ResultMessage", true, false) as Label
	check(message != null and message.text != "", "o cartão diz uma frase só")
	check(main.find_child("CourageBar", true, false) == null and main.find_child("ResultScore", true, false) == null, "sem régua de coragem nem pontos no cartão")
	check(main.find_child("EnterWorld", true, false) == null and main.find_child("CloseResult", true, false) != null, "caminho comum: só 'Oba!'")
	var ok := main.find_child("CloseResult", true, false) as Control
	check(ok.size.y >= 44.0, "botão da volta com alvo >= 44")
	await click(ok)
	await frames(8)
	# A mesma coisa de novo no mesmo período: a coragem já contou.
	state.set("test_time", float(state.get("test_time")) + 120.0)
	var again := await open_manual("sunset_walk")
	if again == null:
		return
	quiet_modals()
	await play_round(again, false)
	var sheet_two := await wait_for("LeashPaws")
	check(sheet_two != null and main.find_child("ResultHint", true, false) != null and main.find_child("CourageGain", true, false) == null, "2ª rodada do período: sem coragem e com a dica de moedas")
	var ok_two := main.find_child("CloseResult", true, false) as Control
	if ok_two != null:
		await click(ok_two)
	await frames(8)


# --- 5. Susto: só segurando o dedo ------------------------------------------------------------------

func _scare_hold() -> void:
	_fresh()
	var walk := await open_manual("sunset_walk")
	if walk == null:
		return
	quiet_modals()
	var events_list: Array = walk.get("_events")
	var scare := -1
	for event: Dictionary in events_list:
		if str(event.kind) == "scare":
			scare = int(event.i)
	check(scare >= 0, "o plano tem um susto")
	var phases: Dictionary = walk.get("_ev")
	var guard := 0
	while str((phases[scare] as Dictionary).phase) != "warn" and guard < 4000 and is_instance_valid(walk):
		guard += 1
		step(walk)
	check(str((phases[scare] as Dictionary).phase) == "warn", "o susto avisa antes de chegar")
	check(walk.find_child("ScareWarn", true, false).is_visible_in_tree() and walk.find_child("ScareSprite", true, false).visible, "balão do aviso e o susto à vista")
	var hold_hint := walk.find_child("LeashHint", true, false) as Label
	check("Segure" in hold_hint.text and "botão" in hold_hint.text, "dica: '%s'" % hold_hint.text)
	var jumps := (walk.get("_inputs") as Array).size()
	var hold_at := pad_point(walk, "PadDuck")
	check((walk.find_child("PadDuck", true, false) as Control).visible, "o botão de Agachar está na tela")
	press(hold_at)
	check((walk.get("_inputs") as Array).size() == jumps and bool(walk.get("holding")), "durante o aviso, apertar o botão segura (não agacha nem pula)")
	var duration := float(walk.get("_duration"))
	var arrive := float((events_list[scare] as Dictionary).t) * duration
	while float(walk.get("_clock")) < arrive + float(db.get("leash").hold_seconds) + 0.1 and guard < 8000:
		guard += 1
		step(walk)
	check((walk.get("_held") as Array).has(scare), "segurou até passar: Bom garoto")
	release(hold_at)
	await play_round(walk, true)
	var outcome: Dictionary = walk.get("outcome")
	check(not outcome.has("error") and int(outcome.get("paws", 0)) >= 1, "termina depois de segurar: %s" % [outcome])
	quiet_modals()
	await frames(6)


# --- 6. Aba no meio ------------------------------------------------------------------------------------

func _cancel_by_tab() -> void:
	_fresh()
	var energy_before := float(state.get("dog").call("get_need", "energy", state.call("now")))
	var opened: Variant = leash.call("open", main, "sunset_walk", {})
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
	leash.call("open", main, "sunset_walk", {})
	await frames(2)
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	root.push_input(key)
	await frames(2)
	check(game() == null and (state.get("park").leash_open as Dictionary).is_empty(), "Esc sai sem gastar")
	# Tocar numa aba de verdade pergunta antes: um escorregão do dedo não perde o passeio.
	var tab := main.find_child("MapTab", true, false) as Button
	for training: bool in [false, true]:
		_fresh()
		leash.call("open", main, "training" if training else "sunset_walk", {"manual": true, "training": training})
		await frames(3)
		quiet_modals()
		var walk := game()
		walk.set_process(false)
		var screen: StringName = main.get("_current_screen")
		walk.call("duck_press")
		tab.pressed.emit()
		await frames(2)
		check(game() == walk and bool(walk.get("confirming")), "a aba pergunta antes de sair (treino: %s)" % training)
		check(main.get("_current_screen") == screen and not tab.button_pressed, "e continua na mesma tela")
		check(not bool(walk.call("duck_held")) and (walk.get("_pads") as Dictionary).is_empty(), "nenhum botão fica preso")
		check(("treino" in (walk.find_child("ConfirmTitle", true, false) as Label).text) == training, "o título certo")
		await click(walk.find_child("ConfirmKeep", true, false) as Control)
		var held := float(walk.get("_clock"))
		walk.call("tick", 0.3)
		check(is_equal_approx(float(walk.get("_clock")), held), "Continuar dá um instante antes de andar")
		for n in 60:
			walk.call("tick", DT)
		check(training or float(walk.get("_clock")) > held, "e depois o passeio segue")
		tab.pressed.emit()
		await frames(2)
		await click(walk.find_child("ConfirmEnd", true, false) as Control)
		check(game() == null and (state.get("park").leash_open as Dictionary).is_empty(), "confirmou: sai e nada fica aberto")
		await frames(2)


# --- 7. Tutorial (Até a Praça) -------------------------------------------------------------------------

# --- Terminar no meio e Pular o primeiro passeio -----------------------------------------------------

func _finish_early() -> void:
	_fresh()
	var walk := await open_manual("sunset_walk")
	if walk == null:
		return
	quiet_modals()
	var finish := walk.find_child("LeashFinish", true, false) as Button
	var skip := walk.find_child("LeashSkip", true, false) as Button
	check(finish != null and finish.visible and (skip == null or not skip.visible), "passeio normal: Terminar sempre visível, sem Pular")
	check(finish != null and finish.size.y >= 44.0 and finish.size.x >= 44.0, "Terminar com alvo >= 44")
	check(finish != null and Rect2(Vector2.ZERO, Vector2(360, 780)).encloses(finish.get_global_rect()), "Terminar dentro da tela")
	# Longe dos polegares e sem cobrir nada do jogo: no canto de cima, fora da barra, do placar e do palco.
	for other: String in ["_track", "_score", "_stage", "_pad_jump", "_pad_duck"]:
		check(not finish.get_global_rect().intersects((walk.get(other) as Control).get_global_rect()), "Terminar não encosta em %s" % other)
	var jump_zone: Rect2 = walk.call("pad_zone", "jump")
	var duck_zone: Rect2 = walk.call("pad_zone", "duck")
	check(not jump_zone.intersects(duck_zone) and is_equal_approx(jump_zone.size.x + duck_zone.size.x, 360.0), "cada botão responde em metade da tela")
	check(jump_zone.encloses((walk.get("_pad_jump") as Control).get_global_rect()) and duck_zone.encloses((walk.get("_pad_duck") as Control).get_global_rect()), "a área de toque cobre o desenho")
	check(jump_zone.position.y > (walk.call("tiro_rect") as Rect2).position.y, "e não sobe até o Tiro")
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
	walk = await open_manual("sunset_walk")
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
	check(int(state.get("progress").call("stat", "leash_walk:sunset_walk")) == 1, "o caminho conta")
	check(game() == null and (state.get("park").leash_open as Dictionary).is_empty(), "a tela fecha")
	var sheet := await wait_for("LeashPaws")
	var early_message := main.find_child("ResultMessage", true, false) as Label
	check(sheet != null and early_message != null and ("cedo" in early_message.text or "Caminho novo" in early_message.text or "Agora ele" in early_message.text), "o cartão de volta traz uma frase (%s)" % [early_message.text if early_message != null else "?"])
	var ok := main.find_child("CloseResult", true, false) as Control
	if ok != null:
		await click(ok)
	await frames(8)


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

## A confirmação do Terminar (visual v2): texto, botões Continuar (verde) e Terminar (amarelo), alvos >= 44, dentro da tela.
func _confirm_screen() -> void:
	_fresh()
	var walk := await open_manual("sunset_walk")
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
