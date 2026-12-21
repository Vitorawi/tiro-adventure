extends SceneTree
## Capturas e MEDIDAS do cartão "Voltou do passeio!" no padrão v2 (Passear junto e Deixar). NÃO é teste da suíte, mas imprime FAIL e
## sai com código 1 se algo sair torto. Rodar SEM --headless, uma vez por resolução:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/walk_result_v2_shots.gd -- --out=passeios_v2_result
## PNGs em build/screenshots/<out>/result_<largura>x<altura>_<caso>.png. Não grava o save pessoal.
## Termina com "WALK RESULT V2 SHOTS: OK" quando nada falhou.

var state: Node
var main: Control
var folder := "res://../build/screenshots/passeios_v2_result/"
var failures := 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = "res://../build/screenshots/%s/" % arg.trim_prefix("--out=")
	_run.call_deferred()
	create_timer(900).timeout.connect(func() -> void: quit(1))


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: ", message)


func _hide_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_growth_ceremony", "_quest_reward"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			(node as CanvasLayer).hide()
	var intro: Variant = main.get("_intro")
	if is_instance_valid(intro) and (intro as Node).is_inside_tree():
		(intro as Node).queue_free()
	main.set("_modal_queue", [] as Array[Callable])
	for hidden_name: String in ["Notice", "Toast", "MomentNotice"]:
		var extra := main.find_child(hidden_name, true, false) as CanvasItem
		if extra:
			extra.hide()


func _fresh() -> void:
	state.call("reset")
	var progress: RefCounted = state.get("progress")
	progress.seen["intro"] = true
	state.call("dev_unlock_everything")
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").sleeping = false
	state.call("_mark_all_seen")
	state.call("_changed")
	await create_timer(1.0).timeout
	_hide_modals()


## Resumo do Passear junto no formato que o `leash_walk_finish` devolve (campos de `GameState.leash_walk_finish`).
func _leash(extra: Dictionary) -> Dictionary:
	var base := {"route": "park_loop", "paws": 3, "best": 3, "courage": 6, "courage_before": 20, "items": {}, "greeted": [], "buddy": "",
			"first_route": false, "level_up": 0, "end_world": "", "story": "", "coins": 36, "needs": {"happiness": 18, "hygiene": -8},
			"early": false, "progress": 1.0, "skipped": false, "score": 950, "max_score": 1180, "max_combo": 11, "record": 950, "new_record": false,
			"prev_record": 900, "level": 3, "level_new": 0, "level_gift": {}, "level_after": 3, "level_hint": false, "tutorial": false}
	for key: String in extra:
		base[key] = extra[key]
	return base


func _view(leash: Dictionary) -> Dictionary:
	return (load("res://scenes/ui/walk_result/walk_result.gd") as GDScript).call("leash_view", leash)


func _snap(shot_name: String) -> void:
	await create_timer(1.6).timeout  # as patinhas e o medalhão terminam de entrar
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "result_%dx%d_%s.png" % [image.get_width(), image.get_height(), shot_name])


func _show(shot_name: String, result: Dictionary) -> void:
	var card: CanvasLayer = main.get("_walk_result")
	card.call("show_result", result)
	await create_timer(0.3).timeout
	for member: String in ["_celebration", "_welcome"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			(node as CanvasLayer).hide()
	await _snap(shot_name)
	var frame := card.find_child("WelcomeFrame", true, false) as Control
	var tab_node := main.find_child("TabBarArt", true, false) as Control
	for message: String in load("res://tests/helpers/window_audit.gd").call("audit", root, frame, shot_name, tab_node.get_global_rect().position.y if tab_node != null and tab_node.is_visible_in_tree() else -1.0):
		_check(false, message)
	_extra_checks(shot_name, frame)
	card.hide()
	await create_timer(0.3).timeout


## Medidas próprias: tudo do corpo dentro da moldura, botões visíveis, uma ação verde, UMA frase, ganhos iguais e centralizados.
func _extra_checks(shot_name: String, frame: Control) -> void:
	if frame == null:
		return
	var rect := frame.get_global_rect()
	var close := frame.find_child("CloseResult", true, false) as Control
	_check(close != null and rect.encloses(close.get_global_rect()), "[%s] CloseResult fora da moldura" % shot_name)
	var scroll := frame.find_child("WalkResultScroll", true, false) as Control
	var clip := scroll.get_global_rect() if scroll != null else rect
	var scroll_container := scroll as ScrollContainer
	var scrolls := scroll_container != null and scroll_container.get_v_scroll_bar().max_value - scroll_container.get_v_scroll_bar().page > 1.0
	for node_name: String in ["ResultName", "ResultPaws", "ResultHero", "ResultMessageBox", "ResultGains", "ResultHint", "Leftover"]:
		var section := frame.find_child(node_name, true, false) as Control
		if section == null:
			continue
		var sr := section.get_global_rect()
		if node_name == "ResultGains" and frame.find_child("ResultGainsScroll", true, false) != null:
			section = frame.find_child("ResultGainsScroll", true, false) as Control
			sr = section.get_global_rect()
		if not scrolls:
			_check(clip.grow(1.0).encloses(sr), "[%s] %s sai da área do cartão (%s fora de %s)" % [shot_name, node_name, sr, clip])
		_check(sr.size.x <= rect.size.x, "[%s] %s mais larga que a moldura" % [shot_name, node_name])
	# Só uma frase; nada de pontos, recorde, combo, nível "N de 10", cuidados ou cartões dentro do cartão.
	var messages := 0
	for node: Node in frame.find_children("ResultMessage", "", true, false):
		messages += 1
	_check(messages == 1, "[%s] deve haver UMA ResultMessage (%d)" % [shot_name, messages])
	for gone: String in ["ResultScore", "RecordPill", "ComboPill", "NewRecord", "ResultLevel", "ResultLevelLine", "ResultFinds", "ResultNews", "Gain_happiness", "Gain_hygiene", "CourageUsed", "CourageBar", "EarlyChip", "FirstRoute", "CoinsAgain"]:
		_check(frame.find_child(gone, true, false) == null, "[%s] %s não deveria existir" % [shot_name, gone])
	var hero_paws := frame.find_child("ResultPaws", true, false)
	var hero_post := frame.find_child("ResultPostcard", true, false)
	_check((hero_paws == null) != (hero_post == null), "[%s] herói: patinhas OU postal (nunca os dois, nunca nenhum)" % shot_name)
	# Ganhos: quadradinhos iguais, centralizados na moldura (primeira linha).
	var gains := frame.find_child("ResultGains", true, false)
	if gains != null:
		var first_y := -1.0
		var left := INF
		var right := -INF
		var size0 := Vector2.ZERO
		for cell: Node in gains.get_children():
			var c := cell as Control
			if size0 == Vector2.ZERO:
				size0 = c.size
			_check(c.size.is_equal_approx(size0), "[%s] quadradinho %s com tamanho diferente" % [shot_name, c.name])
			var cr := c.get_global_rect()
			if first_y < 0.0:
				first_y = cr.position.y
			if absf(cr.position.y - first_y) < 2.0:
				left = minf(left, cr.position.x)
				right = maxf(right, cr.end.x)
			var amount := c.find_child("Amount", true, false) as Label
			_check(amount != null and amount.get_theme_font_size("font_size") >= 15, "[%s] número do quadradinho %s pequeno" % [shot_name, c.name])
		if not scrolls and left < INF:
			var middle := (left + right) / 2.0
			_check(absf(middle - rect.get_center().x) <= 6.0, "[%s] fileira de ganhos fora do centro (%.1f x %.1f)" % [shot_name, middle, rect.get_center().x])
	print("  [%s] moldura %s" % [shot_name, rect])


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	saver.set("_save_path", (str(load("res://scripts/util/build_info.gd").call("data_dir")) + "walk_result_v2_descartavel.json"))
	state = root.get_node("GameState")
	Motion.reduced = false
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.5).timeout
	_hide_modals()
	await _fresh()
	main.call("show_screen", &"pet")
	await create_timer(0.5).timeout
	var name_of: String = str(state.call("walk_def", "park_loop").get("name", "Volta na praça"))
	_hide_modals()

	# (a) subiu do nível 3 para o 4 (nada além do presente).
	await _show("a_subiu_3_4", _view(_leash({"level_new": 4, "level_after": 4, "level_gift": {"coins": 20}, "score": 1010, "record": 1010, "new_record": true, "prev_record": 900})))
	# (a2) subiu com achado.
	await _show("a2_subiu_achado", _view(_leash({"level_new": 4, "level_after": 4, "level_gift": {"coins": 20}, "items": {"stick": 2}, "new": ["stick"]})))
	# (b) subiu + degrau de coragem + achados e presente em item.
	await _show("b_subiu_degrau", _view(_leash({"level": 4, "level_new": 5, "level_after": 5, "level_gift": {"coins": 25, "items": {"smooth_pebble": 1}},
			"items": {"stick": 2, "ribbon": 1, "wildflower": 3}, "first_route": true, "greeted": ["pipoca"], "level_up": 2, "courage": 14})))
	# (c) faltou pouco para os 3 patinhas; (c2) faltou bastante; (c3) uma patinha só.
	await _show("c_faltou_pouco", _view(_leash({"paws": 2, "score": 780, "items": {"stick": 1}})))
	await _show("c2_tres_patinhas_sobem", _view(_leash({"paws": 2, "score": 500, "items": {"stick": 1}})))
	await _show("c3_uma_patinha", _view(_leash({"paws": 1, "score": 300, "coins": 22, "courage": 3})))
	# (d) terminou cedo.
	await _show("d_terminou_cedo", _view(_leash({"early": true, "progress": 0.55, "paws": 2, "score": 380, "coins": 20, "courage": 3})))
	# (e) caminho novo e (e2) amigo novo.
	await _show("e_caminho_novo", _view(_leash({"first_route": true, "level": 1, "level_after": 1, "paws": 2, "score": 700, "courage": 5, "items": {"stick": 1, "ribbon": 1}, "new": ["stick", "ribbon"]})))
	await _show("e2_amigo_novo", _view(_leash({"greeted": ["pipoca"], "paws": 3, "courage": 5})))
	# (g) Mestre do caminho, sem subir; (g2) subiu ao nível 10.
	await _show("g_mestre", _view(_leash({"paws": 3, "level": 10, "level_after": 10, "score": 1170, "max_combo": 20})))
	await _show("g2_subiu_mestre", _view(_leash({"paws": 3, "level": 9, "level_new": 10, "level_after": 10, "level_gift": {"coins": 50, "items": {"smooth_pebble": 1}}, "score": 1170})))
	# (g3) repetiu no mesmo período: moedas menores e a dica de quando voltam a ser cheias.
	await _show("g3_repetiu", _view(_leash({"coins": 5, "coins_full": false, "courage": 0})))
	# (g4) 8 achados no Passear junto.
	var eight := {}
	for item in ["stick", "ribbon", "wildflower", "yarn", "color_button", "smooth_pebble", "river_shell", "bird_feather"]:
		eight[item] = 2
	await _show("g4_oito_achados", _view(_leash({"items": eight, "new": ["river_shell", "bird_feather"]})))
	# (h) Deixar comum (caminho novo), (h2) muitos achados e (i) com sobra na sacola.
	var common := {"id": "park_loop", "name": name_of, "postcard": state.call("walk_postcard", "park_loop"), "items": {"stick": 2, "ribbon": 1}, "new": ["ribbon"], "first": true, "coins": 14, "needs": {"happiness": 20, "hygiene": -10}}
	await _show("h_deixar_comum", common)
	var many_items := {}
	for item in ["stick", "ribbon", "wildflower", "yarn", "color_button", "smooth_pebble", "river_shell", "bird_feather", "wild_mint", "golden_leaf"]:
		many_items[item] = 2
	await _show("h2_deixar_muitos_achados", {"id": "creek_walk", "name": "Beira do riacho", "postcard": state.call("walk_postcard", "creek_walk"), "items": many_items, "new": ["river_shell", "golden_leaf"], "first": false, "coins": 22, "needs": {"happiness": 30, "hygiene": -20}})
	var walk_state: RefCounted = state.get("walk_state")
	walk_state.pending_return = {"id": "park_loop", "started_at": 0.0, "ready_at": 0.0, "returned_at": 0.0, "seed": 1, "result": common, "left": {"stick": 3}, "rewards_applied": true, "result_shown": false}
	await _show("i_deixar_com_sobra", common)
	walk_state.pending_return = {}
	# (j) Tiro cansado: o "De novo" fica bloqueado com o motivo.
	state.get("dog").needs["energy"] = 0.0
	await _show("j_de_novo_bloqueado", _view(_leash({"items": {"stick": 1}})))
	# (k) terminou em outro mundo: Entrar na mata + Depois.
	state.get("dog").needs["energy"] = 100.0
	await _show("k_entrar_mundo", _view(_leash({"route": "forest_trail", "end_world": "nature", "first_route": true})))

	print("WALK RESULT V2 SHOTS: ", "OK" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
