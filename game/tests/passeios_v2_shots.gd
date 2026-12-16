extends SceneTree
## Capturas e MEDIDAS do menu Passeios v2 (FramePanel), do detalhe do caminho e da faixa de início do passeio. NÃO é teste da suíte,
## mas imprime FAIL e sai com código 1 se a geometria sair torta. Rodar SEM --headless, na resolução desejada:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/passeios_v2_shots.gd -- --out=passeios_v2
## PNGs em build/screenshots/<out>/<largura>x<altura>_<tela>.png. Não grava o save pessoal.

const T0 := 1791936000.0

var state: Node
var main: Control
var leash: GDScript
var folder := ""
var failures := 0


func _initialize() -> void:
	var out := "passeios_v2"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	folder = ProjectSettings.globalize_path("res://../build/screenshots/" + out)
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(600).timeout.connect(func() -> void:
		push_error("PASSEIOS V2 SHOTS: tempo excedido")
		quit(1))
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: ", message)


func pause(seconds: float) -> void:
	await create_timer(seconds).timeout


func _quiet() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer:
			(layer as CanvasLayer).hide()
	var guide := main.find_child("WeekTutorial", true, false)
	if guide != null and guide.get_parent() is CanvasLayer:
		(guide.get_parent() as CanvasLayer).hide()
	var intro: Variant = main.get("_intro")
	if is_instance_valid(intro) and (intro as Node).is_inside_tree():
		(intro as Node).queue_free()
	main.set("_modal_queue", [] as Array[Callable])
	for hidden_name: String in ["Notice", "Toast", "MomentNotice"]:
		var extra := main.find_child(hidden_name, true, false) as CanvasItem
		if extra != null:
			extra.hide()


func _snap(shot_name: String) -> void:
	_quiet()
	await pause(0.5)
	_quiet()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(folder.path_join("%dx%d_%s.png" % [image.get_width(), image.get_height(), shot_name]))


func _fresh(kind: String) -> void:
	state.set("test_time", T0)
	state.call("reset")
	state.set("test_time", T0)
	var progress: RefCounted = state.get("progress")
	progress.seen["intro"] = true
	state.get("growth").phase = "teething"
	for id: String in ["welcome", "lais_bed", "bloblo_meet", "main_2_order", "nina_meet", "nina_walk", "park_leash", "park_first_walk", "trail_fred_treat", "lookout_walk"]:
		progress.claimed_quests[id] = true
	if kind == "start":
		for id: String in ["trail_fred_treat", "lookout_walk"]:
			progress.claimed_quests.erase(id)
		progress.stats["walk"] = 0
		state.call("dev_reset_courage")
	else:
		state.call("dev_unlock_everything")
		progress.stats["walk"] = 12
		progress.stats["leash_walk"] = 9
		for route: String in ["park_loop", "flower_street", "forest_trail", "sunset_walk", "park_lookout"]:
			progress.stats["leash_walk:" + route] = 3
		state.call("dev_add_courage", 120)
	state.call("dev_skip_leash_hints")
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").sleeping = false
	state.get("dog").updated_at = float(state.call("now"))
	var week: Variant = state.get("week")
	if week != null:
		for row: Dictionary in root.get_node("Database").get("week_tutorials"):
			week.tutorial[str(row.id)] = {"done": true}
	state.call("_mark_all_seen")
	state.call("_changed")
	await pause(0.8)
	_quiet()


func _levels(levels: Dictionary) -> void:
	var park: RefCounted = state.get("park")
	for route: String in levels:
		park.get("leash_level")[route] = int(levels[route])


func _open_menu(shot_name: String, detail: String = "", measure := true) -> void:
	var board: Control = (load("res://scripts/ui/walks_ui.gd") as GDScript).call("detail_board", detail) if detail != "" else (load("res://scripts/ui/walks_ui.gd") as GDScript).call("build")
	root.get_node("Events").sheet_requested.emit("Passeios", board)
	await pause(1.0)
	await _snap(shot_name)
	if measure:
		_measure(shot_name, "WalksBoard", detail)


func _close() -> void:
	root.get_node("Events").sheet_close_requested.emit()
	await pause(0.5)


# --- Medidas ---------------------------------------------------------------------------------

func _measure(label: String, body_name: String, detail: String) -> void:
	var body := root.find_child(body_name, true, false) as Control
	if body == null or not body.is_visible_in_tree():
		_check(false, "[%s] sem %s visível" % [label, body_name])
		return
	var screen := root.get_visible_rect().size
	var cream := rect_body_inner(body)
	var rect := body.get_global_rect()
	_check(rect.position.y >= 100.0 - 0.5, "[%s] corpo sob o HUD (%.1f)" % [label, rect.position.y])
	_check(rect.end.y <= screen.y - 100.0 + 0.5, "[%s] corpo sob as abas (%.1f)" % [label, rect.end.y])
	_check(rect.position.x >= 0.0 and rect.end.x <= screen.x, "[%s] corpo fora da tela" % label)
	var lane_rects: Array[Rect2] = []
	for node: Node in body.find_children("*Scroll", "Control", true, false):
		if _is_scroll(node) and (node as Control).is_visible_in_tree():
			lane_rects.append((node as Control).get_global_rect())
	var greens := 0
	var visible_buttons := 0
	for node: Node in body.find_children("*", "", true, false):
		var item := node as CanvasItem
		if item == null or not item.is_visible_in_tree():
			continue
		if node is Label:
			var l := node as Label
			if l.text == "" or l.get_global_rect().size.x < 2.0:
				continue
			if not _in_view(l, lane_rects):
				continue
			var font := l.get_theme_font("font")
			var size := l.get_theme_font_size("font_size")
			if size < 12:
				_check(false, "[%s] fonte %d em %s: %s" % [label, size, l.name, l.text])
			var wide := font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			if l.autowrap_mode == TextServer.AUTOWRAP_OFF and wide > l.get_global_rect().size.x + 0.5:
				_check(false, "[%s] %s passa da caixa (%.1f > %.1f): %s" % [label, l.name, wide, l.get_global_rect().size.x, l.text])
			elif l.autowrap_mode != TextServer.AUTOWRAP_OFF and l.get_visible_line_count() < l.get_line_count():
				_check(false, "[%s] %s cortado: %s" % [label, l.name, l.text])
		if node is Button:
			var button := node as Button
			if not _in_view(button, lane_rects):
				continue
			visible_buttons += 1
			var br := button.get_global_rect()
			_check(br.size.x >= 43.5 and br.size.y >= 43.5, "[%s] alvo < 44: %s %s" % [label, button.name, br.size])
			if bool(button.get_meta("wood_primary", false)):
				greens += 1
		if node is TextureRect and (node as TextureRect).texture != null:
			var t := node as TextureRect
			var tr := t.get_global_rect()
			if t.stretch_mode == TextureRect.STRETCH_SCALE and t.expand_mode == TextureRect.EXPAND_IGNORE_SIZE and tr.size.y > 0.0 and t.name != "Art" and not str(t.name).begins_with("ListFade"):
				var source := t.texture.get_size()
				var ratio := (tr.size.x / tr.size.y) / (source.x / source.y)
				_check(absf(ratio - 1.0) <= 0.02, "[%s] imagem distorcida %s (razão %.3f)" % [label, t.name, ratio])
			if t.name == "Postcard" and t.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST:
				var sx := tr.size.x / t.texture.get_width()
				_check(absf(sx - roundf(sx)) < 0.01, "[%s] postal pixel em escala não inteira %.3f" % [label, sx])
	_check(greens <= 1, "[%s] %d botões verdes" % [label, greens])
	# Cartões da lista (visíveis) a >= 12 px das bordas internas do creme.
	if cream.size.x > 0.0:
		for node: Node in body.find_children("WalkCard_*", "Button", true, false):
			var card := node as Button
			if not _in_view(card, lane_rects):
				continue
			var face := card.get_node("Face") as Control
			var box := face.get_global_rect()
			_check(box.position.x - cream.position.x >= 12.0 - 0.5 and cream.end.x - box.end.x >= 12.0 - 0.5, "[%s] cartão %s a menos de 12 px do creme (%.1f / %.1f)" % [label, card.name, box.position.x - cream.position.x, cream.end.x - box.end.x])
		if detail != "":
			var plank := body.find_child("RouteDetail_" + detail, true, false) as Control
			_check(plank != null, "[%s] sem o detalhe de %s" % [label, detail])
			if plank != null:
				var pr := plank.get_global_rect()
				_check(pr.position.x - cream.position.x >= 8.0 and cream.end.x - pr.end.x >= 8.0, "[%s] detalhe encosta no creme (%.1f / %.1f)" % [label, pr.position.x - cream.position.x, cream.end.x - pr.end.x])
				_check(cream.end.y - pr.end.y >= 8.0, "[%s] detalhe a menos de 8 px da base do creme (%.1f)" % [label, cream.end.y - pr.end.y])
				for node: Node in plank.find_children("*", "Control", true, false):
					if str(node.name) in ["RouteDetailClose", "RouteLeashGo_" + detail, "RouteWalkGo_" + detail, "Locked_RouteLeashGo_" + detail, "Locked_RouteWalkGo_" + detail]:
						var face_node := node.get_node_or_null("Face") as Control
						var nr := (face_node if face_node != null else node as Control).get_global_rect()
						_check(nr.position.x >= pr.position.x + 8.0 and nr.end.x <= pr.end.x - 8.0 and nr.end.y <= pr.end.y - 8.0, "[%s] %s a menos de 8 px da borda do detalhe" % [label, node.name])
	print("  [%s] ok (%d botões visíveis, %d verdes)" % [label, visible_buttons, greens])


func _in_view(node: Control, lanes: Array[Rect2]) -> bool:
	var center := node.get_global_rect().get_center()
	var inside_lane := false
	var in_any := false
	var parent := node.get_parent()
	while parent != null:
		if _is_scroll(parent):
			in_any = true
			break
		parent = parent.get_parent()
	if not in_any:
		return true
	for lane: Rect2 in lanes:
		if lane.has_point(center):
			inside_lane = true
	return inside_lane


func _is_scroll(node: Node) -> bool:
	return node != null and node.get_script() != null and str(node.get_script().resource_path).ends_with("cook_scroll.gd")

func _scroll_lane(prefix: String, amount: float) -> void:
	for node: Node in root.find_children(prefix + "Scroll", "Control", true, false):
		if _is_scroll(node):
			node.call("scroll_to", amount)
	await pause(0.3)


func _runner(route: String, level: int, shot_name: String) -> void:
	await _fresh("many")
	_levels({route: level})
	_quiet()
	leash.call("open", main, route, {"manual": true})
	await pause(0.6)
	var walk: Control = leash.call("running") as Control
	if walk == null:
		_check(false, "[%s] o passeio não abriu" % shot_name)
		return
	await _snap(shot_name)
	var banner := root.find_child("LevelBanner", true, false) as Control
	_check(banner != null, "[%s] sem a faixa de início" % shot_name)
	if banner != null:
		var screen := root.get_visible_rect().size
		var rect := banner.get_global_rect()
		_check(rect.position.x >= 4.0 and rect.end.x <= screen.x - 4.0, "[%s] faixa fora da tela %s" % [shot_name, rect])
		var goal := banner.find_child("LevelBannerGoal", true, false) as Label
		_check(goal != null and goal.text != "", "[%s] a faixa diz o objetivo" % shot_name)
		if goal != null:
			print("  [%s] faixa: %s" % [shot_name, goal.text])
	walk.call("cancel")
	await pause(0.3)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	saver.set("_save_path", (str(load("res://scripts/util/build_info.gd").call("data_dir")) + "passeios_v2_descartavel.json"))
	state = root.get_node("GameState")
	leash = load("res://scripts/ui/leash_walk.gd")
	Motion.reduced = false
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await pause(1.5)
	_quiet()
	var progress: RefCounted = state.get("progress")

	# 1. Começo: só um caminho.
	await _fresh("start")
	await _open_menu("a_comeco")
	await _close()

	# 2. Vários caminhos, níveis diferentes (1, 4, 7, 10), no topo e rolado.
	await _fresh("many")
	_levels({"park_loop": 4, "flower_street": 7, "sunset_walk": 10})
	await _open_menu("b_varios")
	await _scroll_lane("Walks", 300.0)
	await _snap("b_varios_rolado")
	await _scroll_lane("Walks", 100000.0)
	await _snap("b_varios_fim")
	await _close()

	# Caminho bloqueado + sem energia.
	await _fresh("start")
	progress.stats["walk"] = 3
	state.call("_changed")
	await _open_menu("c_bloqueado")
	await _close()

	# Passeio em andamento.
	await _fresh("many")
	_levels({"park_loop": 3})
	state.call("start_walk", "park_loop")
	await pause(0.4)
	await _open_menu("d_andando")
	await _close()
	state.call("cancel_walk")

	# Detalhe: nível 1, nível 6 com um futuro escolhido, nível 10 (Mestre).
	await _fresh("many")
	_levels({"park_loop": 1})
	await _open_menu("e_detalhe_nivel1", "park_loop")
	await _scroll_lane("Route", 100000.0)
	await _snap("e_detalhe_nivel1_fim")
	await _close()
	await _fresh("many")
	_levels({"park_loop": 6})
	var board: Control = (load("res://scripts/ui/walks_ui.gd") as GDScript).call("detail_board", "park_loop")
	root.get_node("Events").sheet_requested.emit("Passeios", board)
	await pause(1.0)
	var future := root.find_child("Level_9", true, false) as Button
	if future != null:
		future.pressed.emit()
		await pause(0.6)
	await _snap("f_detalhe_nivel6_futuro")
	_measure("f_detalhe_nivel6_futuro", "WalksBoard", "park_loop")
	await _scroll_lane("Route", 100000.0)
	await _snap("f_detalhe_nivel6_futuro_fim")
	await _close()
	await _fresh("many")
	_levels({"park_loop": 10})
	await _open_menu("g_detalhe_mestre", "park_loop")
	await _scroll_lane("Route", 100000.0)
	await _snap("g_detalhe_mestre_fim")
	await _close()

	# Entrada da Trilha (bloqueada e liberada).
	await _fresh("start")
	var trail: Control = (load("res://scripts/ui/walks_ui.gd") as GDScript).call("trail_panel")
	root.get_node("Events").sheet_requested.emit("Trilha", trail)
	await pause(1.0)
	await _snap("h_trilha_bloqueada")
	_measure("h_trilha_bloqueada", "TrailBoard", "")
	await _close()
	await _fresh("many")
	trail = (load("res://scripts/ui/walks_ui.gd") as GDScript).call("trail_panel")
	root.get_node("Events").sheet_requested.emit("Trilha", trail)
	await pause(1.0)
	await _snap("h_trilha_liberada")
	_measure("h_trilha_liberada", "TrailBoard", "")
	await _close()

	# 3. Faixa de início do runner.
	await _runner("park_loop", 4, "i_runner_nivel4")
	await _runner("flower_street", 10, "i_runner_mestre")

	print("PASSEIOS V2 SHOTS: ", "OK" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func rect_body_inner(body: Control) -> Rect2:
	return body.get_global_rect()
