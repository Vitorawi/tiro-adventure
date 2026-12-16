extends SceneTree
## Capturas do capítulo 12 (coleira -> cartão trancado da Praça -> ida a pé -> "Entrar na Praça" -> Nina explica -> primeiro
## passeio -> fim do capítulo -> Pipoca). NÃO é teste: roda SEM --headless e grava em build/screenshots/<out>/ (padrão praca_nina),
## com a resolução no nome. Rode em 360x780 e 412x915:
##   godot --path game --resolution 360x780 -s res://tests/praca_nina_shots.gd -- --out=praca_nina
## Confere por código: o guia ensina "Passear junto" e "Deixar" no painel de passeios (não na conversa), "Entrar na Praça" no fim da ida, os dois cartões inteiros, nada fora da tela.

const T0 := 1791957600.0
const DT := 1.0 / 30.0

var state: Node
var db: Node
var main: Control
var leash: GDScript
var places: GDScript
var failures := 0
var out := "praca_nina"


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	_run.call_deferred()
	create_timer(420.0).timeout.connect(func() -> void: quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", message)


func frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func shot(name: String, wait: float = 0.6) -> void:
	await create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://").path_join("../build/screenshots/" + out)
	DirAccess.make_dir_recursive_absolute(dir)
	var image := root.get_texture().get_image()
	image.save_png(dir.path_join("%s_%dx%d.png" % [name, image.get_width(), image.get_height()]))
	# Nada de botão ou texto fora da tela.
	var view := root.get_visible_rect()
	for node: Node in main.find_children("*", "Button", true, false):
		var control := node as Control
		if control.is_visible_in_tree() and control.get_global_rect().size.x > 1.0 and control.size.x > 20.0:
			var rect := control.get_global_rect()
			if rect.position.x < -1.0 or rect.end.x > view.size.x + 1.0 or rect.end.y > view.size.y + 1.0:
				if control.name != "Art" and not _clipped(control):  # item de lista rolada fica fora de propósito
					check(false, "%s: %s fora da tela %s" % [name, control.name, rect])


## Dentro de uma lista que rola (algum pai recorta o conteúdo): sair da tela é só a rolagem.
func _clipped(control: Control) -> bool:
	var parent := control.get_parent()
	while parent is Control:
		if (parent as Control).clip_contents:
			return true
		parent = parent.get_parent()
	return false


func game() -> Control:
	return leash.call("running") as Control


func step(walk: Control, seconds: float = DT) -> void:
	state.set("test_time", float(state.get("test_time")) + seconds)
	walk.call("tick", seconds)


func _rest() -> void:
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").needs["hunger"] = 100.0
	state.get("dog").updated_at = float(state.get("test_time"))


func _hide_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer:
			layer.hide()
	main.set("_modal_queue", [] as Array[Callable])


func _pill(name: String) -> void:
	var button := main.find_child("NextStep", true, false) as Button
	if button == null or not button.visible:
		print("aviso: ", name, ": pílula coberta pela lição (o cartão já está aberto)")
		await shot(name, 0.3)
		return
	button.pressed.emit()
	await shot(name, 0.6)
	var catcher := root.find_child("PopoverCatcher", true, false)
	if catcher:
		catcher.queue_free()
	await create_timer(0.2).timeout


func _missions(name: String) -> void:
	main.call("show_screen", &"tasks")
	await create_timer(0.6).timeout
	await shot(name, 0.3)
	main.call("show_screen", &"pet")
	await create_timer(0.3).timeout


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	saver.set("_save_path", (str(load("res://scripts/util/build_info.gd").call("data_dir")) + "nina_shots_descartavel.json"))
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	db = root.get_node("Database")
	leash = load("res://scripts/ui/leash_walk.gd")
	places = load("res://scripts/ui/places.gd")
	state.set("test_time", T0)
	state.call("dev_start_teething")
	state.call("grow")
	state.call("claim_quest", "growth_3_teething")
	state.call("acknowledge_growth", "teething")
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await create_timer(1.2).timeout
	_hide_modals()
	main.call("show_screen", &"pet")
	await create_timer(0.4).timeout
	# 1. Coleira, depois a ida a pé (pílula e Missões) e o cartão trancado da Praça.
	await _pill("a1_pilula_coleira")
	main.call("show_screen", &"bag")
	root.get_node("Events").sheet_requested.emit("Coleira", load("res://scripts/ui/sheet_builder.gd").call("item_detail", "first_leash"))
	await shot("a1b_dar_a_coleira", 0.8)
	(main.find_child("GiveGrowth_first_leash", true, false) as Button).pressed.emit()
	await shot("a1c_convite_da_lais", 2.0)
	_hide_modals()
	main.call("show_screen", &"pet")
	await create_timer(0.4).timeout
	await _pill("a2_pilula_ate_a_praca")
	await _missions("a3_missoes_ate_a_praca")
	main.call("_on_tab_pressed", &"map")
	await create_timer(0.3).timeout
	main.call("_on_tab_pressed", &"map")
	await create_timer(0.8).timeout
	await shot("b1_seletor_praca_trancada", 0.4)
	var card := main.find_child("WorldCard_park", true, false) as Button
	check(card != null and card.disabled, "a Praça está trancada no seletor")
	# 2. Tocar no cartão trancado começa a caminhada (o treino).
	_rest()
	card.emit_signal("locked_pressed", "park")
	await create_timer(1.0).timeout
	var walk := game()
	check(walk != null and bool(walk.get("_training")) and bool(walk.get("_arrival")), "o cartão trancado começa a ida")
	if walk == null:
		quit(1)
		return
	walk.set("manual", true)
	walk.set_process(false)
	await shot("c1_ida_inicio", 0.5)
	var bot: GDScript = load("res://tests/helpers/leash_bot.gd")
	var done := {}
	var guard := 0
	var froze := false
	while is_instance_valid(walk) and guard < 12000 and str(walk.get("state")) != "training_done":
		guard += 1
		var wait := str(walk.get("_tut_wait"))
		if str(walk.get("state")) == "tutorial":
			if not froze and wait == "jump":
				froze = true
				walk.call("queue_redraw")
				await shot("c2_ida_primeira_licao", 0.3)
			if wait == "duck":
				walk.call("duck_press")
			else:
				walk.call("jump_press")
		elif str(walk.get("state")) == "walk":
			bot.call("apply_due", walk, float(walk.get("_clock")), done, [])
		step(walk)
	check(str(walk.get("state")) == "training_done", "ida completa")
	for i in 90:
		step(walk)  # deixa o Tiro pousar do último pulo
	check(float((walk.get("_m") as Dictionary).h) == 0.0, "o Tiro está no chão na chegada")
	walk.call("queue_redraw")
	await shot("c3_chegamos_na_praca", 0.5)
	var button := walk.get("_tut_button") as Button
	check(button != null and button.text == "Entrar na Praça", "cartão final: Entrar na Praça")
	button.pressed.emit()
	await create_timer(2.0).timeout
	_hide_modals()
	await shot("d1_praca_depois_de_entrar", 0.5)
	await _pill("d2_pilula_falar_com_a_nina")
	# 3. A Nina: duas falas, sem botões de escolha; "Vamos!" abre o painel de passeios e o guia ensina ali.
	places.call("open_npc", "nina")
	await create_timer(0.8).timeout
	for index in 2:
		await shot("e%d_nina_fala%d" % [index + 1, index + 1], 0.5)
		check(main.find_child("IntroductionLeave", true, false) == null, "conversa sem botão Deixar")
		if index < 1:
			var next := main.find_child("IntroductionNext", true, false) as Button
			check(next != null, "fala %d tem Continuar" % [index + 1])
			if next == null:
				break
			next.pressed.emit()
			await create_timer(0.6).timeout
	var go := main.find_child("IntroductionGo", true, false) as Button
	check(go != null and go.text == "Vamos!", "última fala tem Vamos!")
	if go == null:
		quit(1)
		return
	_rest()
	go.pressed.emit()
	for wait in 40:
		await create_timer(0.1).timeout
		if main.find_child("LeashGo_park_loop", true, false) != null:
			break
	await create_timer(1.0).timeout
	var guide := main.find_child("WeekTutorial", true, false)
	var names := ["e3_guia_passear_junto", "e4_guia_deixar", "e5_guia_escolha"]
	for n in 3:
		for wait in 20:
			if guide != null and guide.visible and str(guide.get("active")) == "walk_choice" and int(guide.get("step")) == n:
				break
			await create_timer(0.1).timeout
		check(guide != null and str(guide.get("active")) == "walk_choice" and int(guide.get("step")) == n, "guia no passo %d do painel" % n)
		await create_timer(0.4).timeout
		await shot(names[n], 0.3)
		var accept := guide.find_child("TutorialAccept", true, false) as Button if guide != null else null
		if n < 2 and accept != null:
			accept.pressed.emit()
			await create_timer(0.3).timeout
	var junto := main.find_child("LeashGo_park_loop", true, false) as Button
	check(junto != null, "botão Passear junto no painel")
	if junto == null:
		quit(1)
		return
	junto.pressed.emit()
	await create_timer(1.0).timeout
	# 4. O primeiro passeio: direto, sem treino.
	var first := game()
	check(first != null and not bool(first.get("_training")) and str(first.get("route")) == "park_loop", "Passear junto abre o passeio direto")
	if first == null:
		quit(1)
		return
	first.set("manual", true)
	first.set_process(false)
	await shot("f1_passeio_inicio", 0.5)
	done = {}
	guard = 0
	var snapped := false
	while is_instance_valid(first) and not bool(first.get("finished")) and guard < 9000:
		guard += 1
		if str(first.get("state")) == "walk":
			bot.call("apply_due", first, float(first.get("_clock")), done, [])
		step(first)
		if not snapped and float(first.get("_clock")) > 12.0:
			snapped = true
			first.call("queue_redraw")
			await shot("f2_passeio_meio", 0.3)
	# 5. Resultado e fim do capítulo 12.
	await create_timer(1.6).timeout
	await shot("g1_volta_do_passeio", 0.4)
	var close := main.find_child("CloseResult", true, false) as Button
	if close != null:
		close.pressed.emit()
		await create_timer(1.2).timeout
	await shot("g2_fim_do_capitulo_12", 0.6)
	var chapter := main.find_child("CardPanel", true, false) as Control
	check(chapter != null, "cartão do fim do capítulo 12")
	if chapter != null:
		var texts: Array = chapter.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
		var buttons: Array = chapter.find_children("*", "Button", true, false).map(func(b: Button) -> String: return b.text)
		print("cartão do capítulo 12: ", texts, " botões ", buttons)
		check("Ir para Praça" in buttons or "Ir para Praça" in texts, "o cartão aponta para a Praça: %s %s" % [texts, buttons])
		check("Amiga da Pipoca" in texts, "o próximo passo mostrado é a Pipoca")
	_hide_modals()
	await create_timer(0.4).timeout
	await _pill("h1_pilula_pipoca")
	await _missions("h2_missoes_pipoca")
	# 6. A conversa com a Nina depois da apresentação, oferecendo o passeio (save zerado até a Nina).
	state.call("dev_start_praca")
	state.call("deliver_growth", "first_leash")
	state.call("finish_leash_training")
	state.call("talk_to", "nina")
	state.get("progress").seen["npc_intro:nina"] = true
	main.call("show_screen", &"pet")
	await create_timer(0.5).timeout
	_hide_modals()
	main.call("_on_world_requested", "park", "")
	await create_timer(2.0).timeout
	places.call("open_npc", "nina")
	await create_timer(0.8).timeout
	await shot("i1_conversa_nina_oferece_passeio", 0.5)
	check(main.find_child("QuestGo_nina_walk", true, false) != null, "a conversa tem o Ir do passeio")
	print("PRACA NINA SHOTS: ", "OK" if failures == 0 else "%d FAIL" % failures)
	quit(0 if failures == 0 else 1)
