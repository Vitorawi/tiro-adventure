extends SceneTree
## Capturas e medidas da tela de Crescimento redesenhada (herói dinâmico, próximo passo e gavetas de passos).
## NÃO é teste. Rodar SEM --headless, na resolução desejada:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/growth_v2_shots.gd -- --out=growth_v2
## PNGs em build/screenshots/<out>/growth_<largura>x<altura>_<caso>.png. Não grava o save pessoal.
## Imprime FAIL (com o nome do nó) se algo sai da tela/sob o HUD, alvo < 44, texto < 14 px, texto cortado,
## ícone fora do container ou sobre outro conteúdo, mais de um botão verde ou NinePatch torto.

var state: Node
var main: Node
var folder := "res://../build/screenshots/growth_v2/"
var failures := 0
const SHEET_TOP := 128.0  # Hud.SHEET_TOP


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = "res://../build/screenshots/%s/" % arg.trim_prefix("--out=")
	_run.call_deferred()
	create_timer(400).timeout.connect(func() -> void: quit(1))


func _fail(message: String) -> void:
	failures += 1
	print("  FAIL: ", message)


func _save(shot_name: String) -> void:
	await create_timer(0.7).timeout
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "growth_%dx%d_%s.png" % [image.get_width(), image.get_height(), shot_name])


func _greens(node: Node) -> int:
	var count := int(node is Button and bool(node.get_meta("wood_primary", false)) and (node as Control).is_visible_in_tree())
	for child: Node in node.get_children():
		count += _greens(child)
	return count


func _vis(node: Node) -> bool:
	return node is Control and (node as Control).is_visible_in_tree() and (node as Control).size.x > 0.0 and (node as Control).size.y > 0.0


## Folhas visíveis (controles sem filhos de layout) de um container, para conferir sobreposição e folga.
func _leaves(scope: Node) -> Array[Control]:
	var result: Array[Control] = []
	for node: Node in scope.find_children("*", "Control", true, false):
		var control := node as Control
		if not _vis(control): continue
		if control is Label or control is TextureRect or control is RingProgress or control is HBoxContainer and String(control.name).begins_with("GrowthDots"):
			result.append(control)
	return result


func _audit_controls(shot_name: String, scope: Node, screen: Vector2) -> void:
	for node: Node in scope.find_children("*", "Control", true, false):
		var control := node as Control
		if not _vis(control):
			continue
		var r := control.get_global_rect()
		var exempt := String(control.name).begins_with("Frame") or String(control.name).begins_with("Wood") or control is NinePatchRect
		if not exempt and (r.end.x > screen.x + 0.5 or r.position.x < -0.5):
			_fail("%s: %s sai dos lados (%s)" % [shot_name, control.name, r])
		if control is BaseButton and (control.size.x < 43.5 or control.size.y < 43.5) and not String(control.name).begins_with("Dot"):
			_fail("%s: alvo %s pequeno (%s)" % [shot_name, control.name, control.size])
		if control is Label:
			var label := control as Label
			var px := label.get_theme_font_size("font_size")
			if px < 14 and label.text.strip_edges() != "":
				_fail("%s: texto %d px em %s (%s)" % [shot_name, px, control.name, label.text])
			if label.clip_text and label.get_minimum_size().y > label.size.y + 1.0:
				_fail("%s: texto cortado em %s" % [shot_name, control.name])
			if label.autowrap_mode == TextServer.AUTOWRAP_OFF and label.get_minimum_size().x > label.size.x + 1.0:
				_fail("%s: texto largo demais em %s (%s)" % [shot_name, control.name, label.text])
			if label.autowrap_mode != TextServer.AUTOWRAP_OFF and label.get_line_count() > label.get_visible_line_count() and label.get_visible_line_count() >= 0 and label.max_lines_visible > 0:
				_fail("%s: texto com reticências em %s" % [shot_name, control.name])
			if label.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING and label.get_minimum_size().x > label.size.x + 1.0 and label.autowrap_mode == TextServer.AUTOWRAP_OFF:
				_fail("%s: reticências em %s" % [shot_name, control.name])
		if control is NinePatchRect and absf(control.scale.x - control.scale.y) > 0.001:
			_fail("%s: NinePatch %s com escala torta" % [shot_name, control.name])
		if control is TextureRect and (control as TextureRect).texture != null and (control as TextureRect).expand_mode == TextureRect.EXPAND_IGNORE_SIZE and (control as TextureRect).stretch_mode == TextureRect.STRETCH_SCALE:
			var t := (control as TextureRect).texture
			var ratio := control.size.x / maxf(1.0, control.size.y)
			var src := float(t.get_width()) / maxf(1.0, float(t.get_height()))
			if absf(ratio - src) / src > 0.03 and control.size.x > 20.0 and not (control.get_parent() is RingProgress) and String(control.name) != "Disc":
				_fail("%s: imagem %s distorcida (%s x %s)" % [shot_name, control.name, control.size, t.get_size()])


## Linhas e cabeçalhos: nada de ícone/texto fora do container nem um sobre o outro (folga de 4 px entre os blocos).
func _audit_rows(shot_name: String, panel: Node) -> void:
	var holders: Array[Control] = []
	for node: Node in panel.find_children("GrowthReq_*", "Button", true, false):
		holders.append(node as Control)
	for node: Node in panel.find_children("GrowthGroupHead_*", "Button", true, false):
		holders.append(node as Control)
	for holder: Control in holders:
		if not _vis(holder): continue
		var box := holder.get_global_rect()
		var line: Control = null
		for child: Node in holder.get_children():
			if child is HBoxContainer: line = child
		if line == null: continue
		var kids: Array[Control] = []
		for child: Node in line.get_children():
			if _vis(child): kids.append(child as Control)
		for i in kids.size():
			var r := kids[i].get_global_rect()
			if r.position.x < box.position.x - 0.5 or r.end.x > box.end.x + 0.5 or r.position.y < box.position.y - 0.5 or r.end.y > box.end.y + 0.5:
				_fail("%s: %s/%s fora da linha (%s em %s)" % [shot_name, holder.name, kids[i].name, r, box])
			if i + 1 < kids.size():
				var n := kids[i + 1].get_global_rect()
				if n.position.x < r.end.x + 3.5:
					_fail("%s: %s encosta em %s na linha %s" % [shot_name, kids[i].name, kids[i + 1].name, holder.name])


func _audit_hero(shot_name: String, panel: Node) -> void:
	var card := panel.find_child("GrowthHeroCard", true, false) as Control
	var hero := panel.find_child("GrowthHero", true, false) as Control
	if card == null or hero == null:
		_fail(shot_name + ": sem herói")
		return
	var parts: Array[Control] = []
	for child: Node in hero.get_children():
		if _vis(child): parts.append(child as Control)
	for i in parts.size():
		var r := parts[i].get_global_rect()
		if r.position.x < card.get_global_rect().position.x + 6.0 or r.end.x > card.get_global_rect().end.x - 6.0:
			_fail("%s: herói %d fora do cartão (%s em %s)" % [shot_name, i, r, card.get_global_rect()])
		if i + 1 < parts.size() and parts[i + 1].get_global_rect().position.x < r.end.x + 3.5:
			_fail("%s: partes %d e %d do herói encostam" % [shot_name, i, i + 1])
	var phrase := panel.find_child("GrowthPhrase", true, false) as Label
	if phrase != null and phrase.get_line_count() > 3:
		_fail("%s: frase com %d linhas" % [shot_name, phrase.get_line_count()])


## Moldura da casca v2: simétrica, miolo creme sob o HUD e acima das abas, conteúdo dentro do miolo.
func _audit_sheet(shot_name: String) -> void:
	var screen := root.get_visible_rect().size
	var panel := main.find_child("GrowthScreen", true, false) as Control
	if panel == null:
		_fail(shot_name + ": a tela Crescimento não abriu")
		return
	if main.get_node("Sheet").call("is_open"): _fail(shot_name + ": ainda abre como folha")
	var frame := panel.find_child("Frame", true, false) as Control
	var area := panel.find_child("FrameArea", true, false) as Control
	var geo: Variant = panel.get("geo")
	var rect := area.get_global_rect()
	print("[%s] área %s" % [shot_name, rect])
	if frame != null and absf(frame.get_global_rect().get_center().x - screen.x / 2.0) > 1.5:
		_fail("%s: moldura assimétrica (%s)" % [shot_name, frame.get_global_rect()])
	if rect.position.y < SHEET_TOP - 1.0: _fail(shot_name + ": conteúdo sob o HUD")
	if geo != null and absf((rect.position.x - float(geo.cream_l)) - (float(geo.cream_r) - rect.end.x)) > 1.5: _fail("%s: conteúdo assimétrico (%s)" % [shot_name, rect])
	if geo != null and (rect.position.x < float(geo.cream_l) or rect.end.x > float(geo.cream_r) or rect.end.y > float(geo.cream_bot) + 0.5):
		_fail("%s: conteúdo fora do miolo creme" % shot_name)
	var tabs := main.find_child("TabBarArt", true, false) as Control
	if tabs != null and rect.end.y > tabs.get_global_rect().position.y: _fail(shot_name + ": conteúdo sob as abas")
	if _greens(panel) > 1: _fail("%s: %d botões verdes" % [shot_name, _greens(panel)])
	_audit_controls(shot_name, panel, screen)
	# Folhas dentro do miolo (lados) quando visíveis dentro da área rolável.
	for leaf: Control in _leaves(panel.find_child("GrowthPanel", true, false)):
		var r := leaf.get_global_rect()
		if r.end.y < rect.position.y or r.position.y > rect.end.y: continue
		if r.position.x < rect.position.x + 2.0 or r.end.x > rect.end.x - 2.0:
			_fail("%s: %s sai do miolo (%s)" % [shot_name, leaf.name, r])
	for button: Control in panel.find_children("*", "Button", true, false):
		if ["GrowthDetails", "GrowthHistoryButton"].has(String(button.name)):
			var r := button.get_global_rect()
			if r.position.x < 4.0 or r.end.x > screen.x - 4.0: _fail("%s: %s fora da tela" % [shot_name, button.name])
	var growth := panel.find_child("GrowthPanel", true, false)
	if growth != null:
		_audit_rows(shot_name, growth)
		_audit_hero(shot_name, growth)
	var scroll := panel.find_child("FrameScroll", true, false) as ScrollContainer
	if scroll != null:
		var bar := scroll.get_v_scroll_bar()
		print("  rolagem %d de %d" % [int(bar.max_value), int(bar.page)])


func _hide_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			(node as CanvasLayer).hide()
	var intro: Variant = main.get("_intro")
	if is_instance_valid(intro) and (intro as Node).is_inside_tree():
		(intro as Node).queue_free()
	main.set("_modal_queue", [] as Array[Callable])


func _close_sheet() -> void:
	root.get_node("Events").emit_signal("sheet_close_requested")
	await create_timer(0.4).timeout


func _mark(next_id: String, ids: Array) -> void:
	var map := {}
	for id: String in ids: map[id] = true
	state.get("growth").done = {next_id: map}
	state.call("_changed")


func _scroll_to(node: Control) -> void:
	var scroll := main.find_child("FrameScroll", true, false) as ScrollContainer
	if scroll != null and node != null:
		scroll.ensure_control_visible(node)
		await create_timer(0.3).timeout


func _shot(shot_name: String, phase: String, next_id: String, done: Array, extra: Callable = Callable()) -> void:
	state.call("dev_set_phase", phase)
	_mark(next_id, done)
	var growth_ui: Script = load("res://scripts/ui/growth_ui.gd")
	growth_ui.call("open")
	await create_timer(0.9).timeout
	growth_ui.call("_close_pop")
	await create_timer(0.2).timeout
	if extra.is_valid():
		await extra.call()
	await _save(shot_name)
	_audit_sheet(shot_name)
	await _close_sheet()


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	saver.set("_save_path", (str(load("res://scripts/util/build_info.gd").call("data_dir")) + "growth_v2_shots_descartavel.json"))
	state = root.get_node("GameState")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	Motion.reduced = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.5).timeout
	_hide_modals()
	var db: Node = root.get_node("Database")
	var all_teething := ["key", "days", "dishes", "star_dish", "invented", "key_egg", "key_fruit", "key_fish", "play", "name", "rope", "tricks", "sit_good"]
	# Filhotinho: tudo por fazer (muitos faltando) e meio.
	await _shot("a_comeco", "newborn", "puppy", [])
	await _shot("b_meio_filhote", "newborn", "puppy", ["feed", "bath"])
	await _shot("c_falta1", "puppy", "teething", all_teething.filter(func(id: String) -> bool: return id != "days"))
	await _shot("d_dentinhos_comeco", "puppy", "teething", [])
	await _shot("e_dentinhos_meio", "puppy", "teething", ["key", "dishes", "star_dish", "invented", "key_egg", "play"])
	await _shot("f_pronto", "newborn", "puppy", ["feed", "bath", "play", "bed", "home_mash"])
	await _shot("g_grupo_aberto_toque", "puppy", "teething", ["key", "dishes"], func() -> void:
		var head := main.find_child("GrowthGroupHead_play", true, false) as Button
		await _scroll_to(head)
		if head != null: head.pressed.emit()
		await create_timer(0.5).timeout)
	await _shot("h_explica", "puppy", "teething", ["key", "dishes", "star_dish", "invented"], func() -> void:
		var tile := main.find_child("GrowthReq_key_fruit", true, false) as Button
		await _scroll_to(tile)
		if tile != null: tile.pressed.emit()
		await create_timer(0.5).timeout)
	await _shot("i_aventureiro", "teething", "explorer", [])
	await _shot("j_mocinho", "explorer", "young", [])
	await _shot("k_adulto_seda", "young", "adult", [])
	state.call("dev_set_phase", "adult")
	await _shot("l_adulto_seda", "adult", "", [])
	print("growth_v2_shots: %d falha(s)" % failures)
	quit(0 if failures == 0 else 1)

