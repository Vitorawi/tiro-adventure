extends SceneTree
## Tela do passeio de plataforma (`LeashRun`, plano "passeio_plataforma" etapa B), sempre por toque real nos botões:
## abrir pela história e pelo menu, 1ª vez calma, segurar pula mais alto, o robô corre o percurso inteiro na tela com o
## MESMO resultado do motor puro, X / aba / Esc, cartão de volta com os ossos, Menos animação e nada de nó sobrando.

const T0 := 1791936000.0
const STEP := 1.0 / 60.0

var failures := 0
var state: Node
var events: Node
var db: Node
var main: Node
var leash: GDScript
var course: GDScript
var bot: GDScript
var toasts: Array[String] = []


func _initialize() -> void:
	create_timer(200).timeout.connect(func() -> void:
		push_error("LEASH RUN: tempo excedido")
		quit(1))
	_run.call_deferred()


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		print("FALHOU: " + message)


func frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func game() -> Control:
	return leash.call("running") as Control


func _fresh(first: bool = false) -> void:
	state.set("test_time", T0)
	state.call("reset")
	state.set("test_time", T0)
	state.get("progress").seen["intro"] = true
	state.get("growth").phase = "teething"
	var p: RefCounted = state.get("progress")
	for id: String in ["main_2_order", "park_leash", "park_training", "park_tour", "park_meet_nina", "nina_meet", "nina_walk", "park_first_walk"]:
		p.claimed_quests[id] = true
	if first:
		p.claimed_quests.erase("park_first_walk")
		p.claimed_quests.erase("nina_walk")
	else:
		p.stats["leash_walk:park_loop"] = 3
	p.stats["walk"] = 10
	p.stats["leash_training"] = 1
	_rest()
	toasts.clear()


func _rest() -> void:
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").updated_at = float(state.get("test_time"))


func quiet() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])


# --- Toque real ----------------------------------------------------------------------------------

func touch(point: Vector2, pressed: bool, index: int = 0) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = pressed
	root.push_input(event)


func center(control: Control) -> Vector2:
	return root.get_final_transform() * (control.get_global_transform_with_canvas() * (control.size * 0.5))


func pad(walk: Control, node_name: String) -> Vector2:
	return center(walk.find_child(node_name, true, false) as Control)


func click(control: Control) -> void:
	touch(center(control), true)
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.position = center(control)
	mouse.global_position = mouse.position
	mouse.pressed = true
	mouse.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(mouse)
	var up := mouse.duplicate() as InputEventMouseButton
	up.pressed = false
	up.button_mask = 0
	root.push_input(up)
	touch(center(control), false)
	await frames(2)


func tick(walk: Control, seconds: float = STEP) -> void:
	state.set("test_time", float(state.get("test_time")) + seconds)
	walk.call("tick", seconds)


func ticks(walk: Control, seconds: float) -> void:
	for i in ceili(seconds / STEP):
		if not is_instance_valid(walk):
			return
		tick(walk)


func open_manual() -> Control:
	_rest()
	var opened: Variant = leash.call("open", main, "park_loop", {"manual": true})
	await frames(3)
	check(opened != null and game() != null, "abre a Volta na praça: " + str(toasts))
	return game()


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	events = root.get_node("Events")
	db = root.get_node("Database")
	leash = load("res://scripts/ui/leash_walk.gd")
	course = load("res://scripts/state/leash_course.gd")
	bot = load("res://tests/helpers/course_bot.gd")
	events.toast_requested.connect(func(text: String) -> void: toasts.append(text))
	root.size = Vector2i(360, 780)
	await frames(2)
	_fresh()
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(5)
	quiet()
	await _open_by_menu_and_close()
	await _open_by_story_calm()
	await _hold_is_higher()
	await _hud_layout()
	await _exits()
	await _full_race(false)
	await _full_race(true)
	await _finish_early()
	print("LEASH RUN: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _nodes() -> int:
	return int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))


func _open_by_menu_and_close() -> void:
	_fresh()
	var panel: Control = load("res://scripts/ui/progression_ui.gd").call("walks_panel")
	root.add_child(panel)
	await frames(3)
	var button := panel.find_child("LeashGo_park_loop", true, false) as Button
	check(button != null, "o menu tem o Passear junto da Volta na praça")
	if button == null:
		return
	button.pressed.emit()
	await frames(3)
	panel.queue_free()
	var walk := game()
	check(walk != null and walk.has_method("world_data") and str(walk.name) == "LeashWalk", "o menu abre a tela nova")
	if walk == null:
		return
	for node_name: String in ["LeashSky", "LeashMid", "LeashWorld", "LeashTiro", "LeashLais", "LeashLine", "LeashScore", "LeashProgress", "LeashFinish", "PadDuck", "PadJump"]:
		check(walk.find_child(node_name, true, false) != null, "nó " + node_name)
	check(main.call("hud_hidden"), "HUD escondido")
	check((main.get("_row2_blockers") as Dictionary).has("leash_walk"), "linha 2 do HUD bloqueada")
	check(main.call("tabs_hidden") and not (main.find_child("TabBarArt", true, false) as CanvasItem).visible, "a barra de abas some")
	# Posições: o chão fica acima dos botões e a Laís aparece inteira (depois da entrada de 0,3 s).
	await create_timer(0.6).timeout
	var world := walk.find_child("LeashWorld", true, false) as Node2D
	var pad_top := (walk.find_child("PadJump", true, false) as Control).position.y
	check(world.position.y <= pad_top - 10.0, "o chão fica acima dos botões (%.0f < %.0f)" % [world.position.y, pad_top])
	var tiro: Rect2 = walk.call("tiro_rect")
	check(tiro.position.x > 40.0 and tiro.end.y < pad_top, "o Tiro aparece: %s" % tiro)
	walk.call("cancel")
	await frames(3)
	check(game() == null and not main.call("hud_hidden"), "cancelar volta o HUD")
	check((state.get("park").leash_open as Dictionary).is_empty(), "cancelar desfaz a rodada")
	# Nada sobrando depois de abrir, correr um pouco e fechar.
	var before := _nodes()
	walk = await open_manual()
	ticks(walk, 6.0)
	walk.call("cancel")
	await frames(6)
	check(_nodes() <= before + 2, "sem nós sobrando (%d -> %d)" % [before, _nodes()])


func _open_by_story_calm() -> void:
	_fresh(true)
	# A história (passo da Nina) usa o "Ir" dos passeios: abre o menu, com o Passear junto da Volta na praça.
	load("res://scripts/ui/places.gd").call("open_leash", "park_loop")
	var button: Button = null
	for i in 200:
		await process_frame
		quiet()
		button = main.find_child("LeashGo_park_loop", true, false) as Button
		if button != null and button.is_visible_in_tree():
			break
	check(button != null, "o Ir da história mostra o Passear junto")
	if button == null:
		return
	button.pressed.emit()
	await frames(4)
	var walk := game()
	check(walk != null and walk.has_method("world_data"), "e abre a tela nova: " + str(toasts))
	if walk == null:
		return
	var ids: Array = []
	for chunk: Dictionary in (walk.call("world_data") as Dictionary).chunks:
		ids.append(str(chunk.id))
	var first: Array = db.get("leash_course").routes.park_loop.first
	check(ids == first, "a 1ª vez é o percurso calmo: %s" % [ids])
	walk.call("cancel")
	await frames(3)


func _hold_is_higher() -> void:
	var heights: Array[float] = []
	for hold: float in [0.02, 0.4]:
		_fresh()
		var walk := await open_manual()
		if walk == null:
			return
		ticks(walk, 0.3)
		var point := pad(walk, "PadJump")
		touch(point, true)
		var peak := 0.0
		var time := 0.0
		while time < 0.9:
			if time >= hold:
				touch(point, false)
			tick(walk)
			time += STEP
			peak = maxf(peak, float(walk.get("run").y))
		heights.append(peak)
		walk.call("cancel")
		await frames(3)
	check(heights.size() == 2 and heights[1] > heights[0] + 20.0, "segurar pula mais alto: %s" % [heights])
	# Agachar: fica agachado enquanto o dedo estiver no botão.
	_fresh()
	var run_walk := await open_manual()
	ticks(run_walk, 0.3)
	var duck := pad(run_walk, "PadDuck")
	touch(duck, true)
	ticks(run_walk, 0.8)
	check(run_walk.call("ducking"), "segurando o botão continua agachado")
	touch(duck, false)
	ticks(run_walk, 0.5)
	check(not run_walk.call("ducking"), "solto, levanta")
	run_walk.call("cancel")
	await frames(3)


## Dica, frase, patinhas da trilha e bolinhas de poder nunca se sobrepõem; dica e frase nunca juntas; recorde uma vez.
func _hud_layout() -> void:
	_fresh()
	state.get("park").leash_record["park_loop"] = {"score": 1, "combo": 1}
	var walk := await open_manual()
	ticks(walk, 0.2)
	var scent := walk.find_child("ScentPaws", true, false) as Control
	scent.show()
	var powers: Array[Control] = []
	for id: String in ["magnet", "bandana", "turbo"]:
		var icon := walk.find_child("Power_" + id, true, false) as Control
		icon.show()
		powers.append(icon)
	walk.call("_place_line3")
	walk.call("_set_hint", str(db.get("leash_course").texts.hints.scent))
	walk.call("_message", "Osso dourado!", "gold")
	await frames(2)
	var hint := walk.find_child("LeashHint", true, false) as Control
	var say := walk.find_child("LeashSay", true, false) as Control
	var rows := Rect2(scent.get_global_rect().position, Vector2(114, 30))
	check(not hint.get_global_rect().intersects(rows), "dica não cobre as patinhas da trilha: %s %s" % [hint.get_global_rect(), rows])
	for icon in powers:
		check(not icon.get_global_rect().intersects(rows), "poder não cobre as patinhas da trilha")
		check(not icon.get_global_rect().intersects(hint.get_global_rect()), "poder não cobre a dica")
	walk.call("_set_hint", "")
	walk.call("_message", "Osso dourado!", "gold")
	await frames(2)
	check(say.visible and not say.get_global_rect().intersects(rows), "frase não cobre as patinhas: %s" % say.get_global_rect())
	for icon in powers:
		check(not say.get_global_rect().intersects(icon.get_global_rect()), "frase não cobre os poderes")
	var guard := 0
	while guard < 1200 and not walk.get("_record_done"):
		guard += 1
		tick(walk)
	check(walk.get("_record_done"), "passar o recorde avisa")
	check((walk.find_child("TreatCount", true, false) as Label).has_theme_color_override("font_color"), "e a contagem fica dourada")
	check(walk.find_child("ComboBadge", true, false) != null, "combo sempre à vista")
	walk.call("cancel")
	await frames(3)
	state.get("park").leash_record.erase("park_loop")


func _exits() -> void:
	_fresh()
	var walk := await open_manual()
	ticks(walk, 2.0)
	await click(walk.find_child("LeashFinish", true, false) as Control)
	check(walk.get("confirming") and walk.find_child("LeashConfirm", true, false) != null, "o X pergunta antes")
	var x := float(walk.get("run").x)
	ticks(walk, 1.0)
	check(is_equal_approx(float(walk.get("run").x), x), "parado enquanto confirma")
	await click(walk.find_child("ConfirmKeep", true, false) as Control)
	check(not walk.get("confirming"), "Continuar fecha o cartão")
	ticks(walk, 1.5)
	check(float(walk.get("run").x) > x, "e a corrida segue")
	main.call("_on_tab_pressed", &"map")
	await frames(2)
	check(game() != null and walk.get("confirming"), "tocar numa aba pergunta, não sai")
	await click(walk.find_child("ConfirmKeep", true, false) as Control)
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.physical_keycode = KEY_ESCAPE
	key.pressed = true
	root.push_input(key)
	await frames(3)
	check(game() == null and not main.call("hud_hidden"), "Esc sai do passeio")
	check((state.get("park").leash_open as Dictionary).is_empty(), "Esc não conta o passeio")
	_tabs_back("Esc")
	quiet()
	# Terminar pelo X e troca de tela também devolvem a barra de abas.
	_fresh()
	walk = await open_manual()
	ticks(walk, 1.0)
	await click(walk.find_child("LeashFinish", true, false) as Control)
	await click(walk.find_child("ConfirmEnd", true, false) as Control)
	await frames(3)
	_tabs_back("X e Terminar")
	quiet()
	_fresh()
	walk = await open_manual()
	main.call("show_screen", &"bag")
	await frames(3)
	_tabs_back("troca de tela")
	main.call("show_screen", &"pet")
	quiet()


func _tabs_back(how: String) -> void:
	var art := main.find_child("TabBarArt", true, false) as CanvasItem
	var bar := main.get_node("Layout/TabBar") as Control
	check(game() == null and not main.call("tabs_hidden") and art.visible and bar.modulate.a == 1.0, "%s: a barra de abas volta" % how)


## O robô resolve o percurso no motor puro e depois aperta os mesmos botões, no mesmo passo, na tela.
func _full_race(reduced: bool) -> void:
	_fresh()
	Motion.reduced = reduced
	var walk := await open_manual()
	if walk == null:
		return
	var plan: Dictionary = walk.get("plan")
	var solved: Dictionary = bot.call("solve", plan, walk.call("world_data"), 12)
	var expected: RefCounted = solved.run
	var inputs: Array = solved.inputs
	var jump := pad(walk, "PadJump")
	var duck := pad(walk, "PadDuck")
	var cursor := 0
	var run: RefCounted = walk.get("run")
	var coins_before := int(state.get("inventory").coins) if "coins" in state.get("inventory") else 0
	var guard := 0
	while is_instance_valid(walk) and not walk.get("finished") and guard < 9000:
		guard += 1
		var step := roundi(float(run.t) * 60.0)
		while cursor < inputs.size() and int(inputs[cursor].s) <= step:
			match str(inputs[cursor].a):
				"pj": touch(jump, true, 0)
				"rj": touch(jump, false, 0)
				"pd": touch(duck, true, 1)
				"rd": touch(duck, false, 1)
			cursor += 1
		tick(walk)
	var tag := "menos animação" if reduced else "normal"
	check(guard < 9000 and walk.get("finished"), "%s: a corrida termina" % tag)
	check(int(run.score) == int(expected.score), "%s: mesmos pontos do motor (%d / %d)" % [tag, run.score, expected.score])
	check(int(run.bones) == int(expected.bones) and int(run.hurts) == int(expected.hurts) and int(run.treats) == int(expected.treats),
			"%s: mesmos ossos, tropeços e biscoitos" % tag)
	_tabs_back("%s, fim da corrida" % tag)
	var outcome: Dictionary = walk.get("outcome")
	check(not outcome.has("error") and not outcome.is_empty(), "%s: o motor aceita o relatório: %s %s" % [tag, outcome, toasts])
	check(int(outcome.get("bones", -1)) == int(expected.bones), "%s: o resultado traz os ossos" % tag)
	# O cartão passa pela fila modal da casca (tempo real): espera por ele, até 3 s.
	var bone := main.find_child("BoneGain", true, false)
	var limit := Time.get_ticks_msec() + 3000
	while bone == null and Time.get_ticks_msec() < limit:
		await frames(1)
		bone = main.find_child("BoneGain", true, false)
	print("%s: cartão em %d ms" % [tag, 3000 - (limit - Time.get_ticks_msec())])
	check(bone != null, "%s: o cartão de volta mostra os ossos (coins %d)" % [tag, coins_before])
	if bone != null:
		var amount := bone.find_child("Amount", true, false) as Label
		check(amount.text == "%d/%d" % [int(expected.bones), int(outcome.bones_total)], "%s: '%s'" % [tag, amount.text])
		check(main.find_child("LeashPaws", true, false) != null, "%s: e as patinhas" % tag)
		await click(main.find_child("CloseResult", true, false) as Control)
	await frames(6)
	check(game() == null and not main.call("hud_hidden"), "%s: a tela fecha e o HUD volta" % tag)
	Motion.reduced = false
	quiet()


func _finish_early() -> void:
	_fresh()
	var walk := await open_manual()
	var guard := 0
	while guard < 3000 and float(walk.get("progress")) < 0.55:
		guard += 1
		tick(walk)
	await click(walk.find_child("LeashFinish", true, false) as Control)
	await click(walk.find_child("ConfirmEnd", true, false) as Control)
	await frames(4)
	var outcome: Dictionary = walk.get("outcome") if is_instance_valid(walk) else {}
	check(game() == null, "terminar antes fecha a tela")
	check(outcome.is_empty() or not outcome.has("error"), "terminar antes é aceito: %s %s" % [outcome, toasts])
	quiet()
