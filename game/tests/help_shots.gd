extends SceneTree
## Capturas e MEDIDAS da tela "Como fazer" em "madeira ilustrada". NÃO é teste da suíte, mas imprime FAIL e sai com código 1
## se a geometria sair torta. Rodar SEM --headless, na resolução desejada:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/help_shots.gd -- --out=help
## PNGs em build/screenshots/<out>/help_<largura>x<altura>_<caso>.png. Não grava o save pessoal.

var state: Node
var main: Control
var sheet: Control
var folder := "res://../build/screenshots/help/"
var failures := 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = "res://../build/screenshots/%s/" % arg.trim_prefix("--out=")
	_run.call_deferred()
	create_timer(600).timeout.connect(func() -> void: quit(1))


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: ", message)


func _near(a: float, b: float, tolerance: float) -> bool:
	return absf(a - b) <= tolerance


func _hide_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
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


func _unlock() -> void:
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("_mark_all_seen")
	state.set("coins", 5000)
	await create_timer(1.0).timeout
	_hide_modals()


func _give(id: String, amount: int) -> void:
	var inventory: Object = state.get("inventory")
	inventory.call("remove", id, int(inventory.call("count", id)))
	if amount > 0:
		inventory.call("add", id, amount)
	state.call("_changed")


func _close() -> void:
	root.get_node("Events").sheet_close_requested.emit()
	for i in 20:
		await process_frame


func _all_buttons() -> Array[Button]:
	var result: Array[Button] = []
	for node in sheet.find_children("*", "Button", true, false):
		var button := node as Button
		if button.is_visible_in_tree():
			result.append(button)
	return result


func _transforms() -> Dictionary:
	var result := {}
	for node in sheet.find_children("*", "Control", true, false):
		var control := node as Control
		if control.is_visible_in_tree():
			result[str(control.get_path())] = [control.scale, control.size]
	return result


func _open(kind: String, id: String, amount: int, shot_name: String, history: Array = []) -> void:
	var typed: Array[Dictionary] = []
	for entry in history:
		typed.append(entry)
	(load("res://scripts/ui/task_help.gd") as Script).call("open", kind, id, amount, typed)
	await create_timer(1.0).timeout
	_hide_modals()
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "help_%dx%d_%s.png" % [image.get_width(), image.get_height(), shot_name])
	var before := _transforms()
	for i in 60:
		await process_frame
	var after := _transforms()
	for key: String in before:
		if after.has(key):
			_check(before[key][0] == after[key][0], "[%s] escala mudou em %s" % [shot_name, key])
			_check((before[key][1] as Vector2).is_equal_approx(after[key][1]), "[%s] tamanho mudou em %s" % [shot_name, key])
	_measure(shot_name, not history.is_empty())


func _label_ok(label: Label, tag: String, bounds: Rect2) -> void:
	if label == null:
		return
	var lines := label.get_line_count()
	var need := 0.0
	for i in lines:
		need += float(label.get_line_height(i))
	_check(label.max_lines_visible <= 0 and label.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING, "[%s] %s pode cortar o texto (%s)" % [tag, label.name, label.text])
	_check(label.get_visible_line_count() >= lines, "[%s] texto cortado em %s: %s (linhas visíveis %d/%d)" % [tag, label.name, label.text, label.get_visible_line_count(), lines])
	_check(label.size.y + 0.6 >= need, "[%s] caixa baixa demais em %s: %.1f < %.1f (%s)" % [tag, label.name, label.size.y, need, label.text])
	_check("..." not in label.text and "…" not in label.text, "[%s] reticências no texto de %s: %s" % [tag, label.name, label.text])
	_check(bounds.grow(0.6).encloses(label.get_global_rect()), "[%s] %s sai da caixa %s %s" % [tag, label.name, label.get_global_rect(), bounds])


func _card_of(node: Node) -> Control:
	var current := node
	while current != null and not (str(current.name) == "HelpCard" or str(current.name).begins_with("HelpRow_")):
		current = current.get_parent()
	return current as Control


func _measure(tag: String, with_back: bool) -> void:
	var screen := root.get_visible_rect().size
	var frame := sheet.find_child("HelpFrame", true, false) as Control
	if frame == null:
		_check(false, "[%s] sem HelpFrame" % tag)
		return
	var fr := frame.get_global_rect()
	_check(fr.position.x >= 0.0 and fr.end.x <= screen.x, "[%s] moldura fora da tela %s" % [tag, fr])
	_check(_near(fr.get_center().x, screen.x / 2.0, 1.0), "[%s] moldura não centralizada" % tag)
	_check(fr.position.y >= 127.5, "[%s] folha passa do HUD (topo %.1f)" % [tag, fr.position.y])
	_check(fr.end.y <= screen.y + 0.5, "[%s] folha passa da base da tela (%.1f > %.1f)" % [tag, fr.end.y, screen.y])
	var title := sheet.find_child("HelpTitle", true, false) as Label
	_check(_near(title.get_global_rect().get_center().x, fr.get_center().x, 1.0), "[%s] título fora do centro" % tag)
	var close := sheet.find_child("CloseButton", true, false) as Control
	_check(close != null and close.size.x >= 43.5 and close.size.y >= 43.5, "[%s] X menor que 44" % tag)
	var back := sheet.find_child("HelpBack", true, false) as Control
	_check((back != null) == with_back, "[%s] botão voltar %s" % [tag, "ausente" if with_back else "inesperado"])
	if back:
		_check(back.size.x >= 43.5 and back.size.y >= 43.5, "[%s] voltar menor que 44" % tag)
		_check(back.get_global_rect().end.x <= title.get_global_rect().position.x + 1.0, "[%s] voltar encosta no título" % tag)
	var scroll := sheet.find_child("HelpScroll", true, false) as ScrollContainer
	var scroll_rect := scroll.get_global_rect()
	var bar := scroll.get_v_scroll_bar()
	var scrolls := bar.max_value - bar.page > 1.0
	_check(fr.grow(0.5).encloses(scroll_rect), "[%s] área de rolagem fora da moldura" % tag)
	_check(fr.end.y - scroll_rect.end.y >= 38.5, "[%s] área invade a base da moldura (%.1f)" % [tag, fr.end.y - scroll_rect.end.y])
	var column := sheet.find_child("HelpPanels", true, false) as Control
	if not scrolls:
		_check(scroll_rect.grow(1.0).encloses(column.get_global_rect()), "[%s] conteúdo maior que a área sem rolar (%s x %s)" % [tag, column.get_global_rect(), scroll_rect])
		_check(scroll_rect.end.y - column.get_global_rect().end.y <= 2.0, "[%s] vazio embaixo do conteúdo: %.1f px" % [tag, scroll_rect.end.y - column.get_global_rect().end.y])
	# Cartão do topo.
	var card := sheet.find_child("HelpCard", true, false) as Control
	var card_rect := card.get_global_rect()
	var hero := card.find_child("HelpHero", true, false) as Control
	_check(_near(hero.size.x, 44.0, 0.1) and _near(hero.size.y, 44.0, 0.1), "[%s] quadradinho do topo %s" % [tag, hero.size])
	_check_icon(hero.find_child("Icon", true, false) as TextureRect, hero, tag)
	# Respiro: nada encostado na madeira (>= 12 px da borda interna do creme) nem na borda do cartão.
	var cream_l := fr.position.x + 28.0
	var cream_r := fr.end.x - 26.0
	_check(card_rect.position.x - cream_l >= 12.0 and cream_r - card_rect.end.x >= 12.0, "[%s] topo encosta na madeira (%.1f / %.1f)" % [tag, card_rect.position.x - cream_l, cream_r - card_rect.end.x])
	for node in column.find_children("HelpRow_*", "Control", true, false):
		var rect := (node as Control).get_global_rect()
		_check(rect.position.x - cream_l >= 12.0 and cream_r - rect.end.x >= 12.0, "[%s] %s encosta na madeira (%.1f / %.1f)" % [tag, node.name, rect.position.x - cream_l, cream_r - rect.end.x])
		_check(_near(rect.position.x, card_rect.position.x, 0.6), "[%s] %s desalinhado à esquerda do topo" % [tag, node.name])
		var own_bar := sheet.find_child("HelpBar", true, false) as Control
		if scrolls and own_bar and own_bar.is_visible_in_tree():
			_check(own_bar.get_global_rect().position.x - rect.end.x >= 10.0, "[%s] %s encosta na barra de rolagem (%.1f px)" % [tag, node.name, own_bar.get_global_rect().position.x - rect.end.x])
			_check(cream_r - own_bar.get_global_rect().end.x >= 6.0, "[%s] barra encosta na madeira" % tag)
		for inner in node.find_children("*", "Control", true, false):
			var child := inner as Control
			if not child.is_visible_in_tree() or child is NinePatchRect or child.name == "Art" or child.name == "Frame" or child.name == "Body" or child.get_parent().name == "Art" or child.get_parent().name == "Body":
				continue
			var cr := child.get_global_rect()
			if cr.size.x < 1.0:
				continue
			_check(cr.position.x - rect.position.x >= 12.0 and rect.end.x - cr.end.x >= 12.0 and rect.end.y - cr.end.y >= 12.0 and cr.position.y - rect.position.y >= 12.0, "[%s] %s encosta na borda do cartão %s (%s em %s)" % [tag, child.name, node.name, cr, rect])
	var close_rect := (frame.find_child("CloseButton", true, false) as Control).get_global_rect()
	_check(cream_r - close_rect.end.x >= 7.5 and cream_r - close_rect.end.x <= 9.0, "[%s] X a %.1f px da borda (esperado ~8 + 2 de folga do alvo)" % [tag, cream_r - close_rect.end.x])
	# Todo texto da tela: inteiro e dentro do cartão dele.
	var texts := 0
	for node in column.find_children("*", "Label", true, false):
		var label := node as Label
		if not label.is_visible_in_tree():
			continue
		var owner_card := _card_of(label)
		if owner_card == null:
			continue  # título da seção
		texts += 1
		_label_ok(label, tag, owner_card.get_global_rect())
		_check(label.get_global_rect().position.x >= 0.0 and label.get_global_rect().end.x <= screen.x, "[%s] %s fora da tela" % [tag, label.name])
	_check(texts > 0, "[%s] nenhum texto medido" % tag)
	var first_title := true
	for node in column.find_children("PanelTitle", "Label", true, false):
		var heading := node as Label
		_check(heading.get_line_count() == 1 and heading.get_global_rect().end.x <= screen.x, "[%s] título da seção %s torto" % [tag, heading.text])
		first_title = false
	var pill := card.find_child("HelpPill", true, false) as Control
	if pill:
		_check(card_rect.grow(0.5).encloses(pill.get_global_rect()), "[%s] pílula fora do cartão" % tag)
	# Botões: alvo, verdes, tamanho.
	var greens := 0
	for button in _all_buttons():
		_check(button.size.x >= 43.5 and button.size.y >= 43.5, "[%s] alvo menor que 44 em %s %s" % [tag, button.name, button.size])
		if bool(button.get_meta("wood_primary", false)):
			greens += 1
		if column.is_ancestor_of(button):
			_check(_near(button.size.x, 96.0, 0.1) and _near(button.size.y, 44.0, 0.1), "[%s] botão %s com tamanho %s" % [tag, button.name, button.size])
			var owner_row := _card_of(button)
			_check(owner_row != null and owner_row.get_global_rect().grow(0.5).encloses(button.get_global_rect()), "[%s] botão %s fora do cartão" % [tag, button.name])
	_check(greens <= 1, "[%s] %d botões verdes" % [tag, greens])
	var rows_total := 0
	var plate_left := -1.0
	for node in column.find_children("HelpRow_*", "Control", true, false):
		var row := node as Control
		rows_total += 1
		_check(row.get_global_rect().grow(0.5).encloses(row.find_child("RowPlate", true, false).get_global_rect()), "[%s] quadradinho fora de %s" % [tag, row.name])
		var plate := row.find_child("RowPlate", true, false) as Control
		_check(_near(plate.size.x, 44.0, 0.1) and _near(plate.size.y, 44.0, 0.1), "[%s] quadradinho torto em %s" % [tag, row.name])
		if plate_left < 0.0:
			plate_left = plate.get_global_rect().position.x
		_check(_near(plate.get_global_rect().position.x, plate_left, 0.6), "[%s] quadradinhos desalinhados em %s" % [tag, row.name])
		_check_icon(plate.find_child("Icon", true, false) as TextureRect, plate, tag)
	print("[%s] %dx%d moldura %s conteúdo %.0f rola %s textos %d linhas %d" % [tag, screen.x, screen.y, fr, column.size.y, scrolls, texts, rows_total])


func _check_icon(icon: TextureRect, plate: Control, tag: String) -> void:
	if icon == null:
		return
	var pr := plate.get_global_rect()
	_check(_near(icon.get_global_rect().get_center().x, pr.get_center().x, 0.6) and _near(icon.get_global_rect().get_center().y, pr.get_center().y, 0.6), "[%s] ícone fora do centro do pratinho" % tag)
	if icon.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST:
		var ratio := minf(icon.size.x / icon.texture.get_width(), icon.size.y / icon.texture.get_height())
		_check(_near(ratio, roundf(ratio), 0.001) and ratio >= 0.99, "[%s] ícone pixel com escala não inteira (%.3f)" % [tag, ratio])


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	saver.set("_save_path", (str(load("res://scripts/util/build_info.gd").call("data_dir")) + "help_descartavel.json"))
	state = root.get_node("GameState")
	Motion.reduced = false
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.5).timeout
	sheet = main.find_child("Sheet", true, false)
	_hide_modals()
	var db: Node = root.get_node("Database")

	# a) Suco de morango: receita com ingrediente faltando (0/2).
	await _unlock()
	_give("strawberry", 0)
	_give("strawberry_juice", 0)
	await _open("item", "strawberry_juice", 2, "a_suco")
	await _close()

	# b) Parafuso no começo: fonte de missão + "Primeiro:" + Madeira.
	state.call("reset")
	state.get("progress").seen["intro"] = true
	await create_timer(0.5).timeout
	_hide_modals()
	await _open("item", "bolt", 1, "b_parafuso")
	await _close()

	# c) Ingrediente com history (botão voltar).
	await _unlock()
	_give("strawberry", 0)
	await _open("item", "strawberry", 6, "c_historico", [{"kind": "item", "id": "strawberry_juice", "amount": 2}])
	await _close()

	# d) Já tem.
	await _unlock()
	_give("carrot_snack", 2)
	await _open("item", "carrot_snack", 1, "d_ja_tem")
	await _close()

	# e) Comida de crescimento: preparo + ingredientes por preparo.
	await _unlock()
	state.call("dev_set_phase", "teething")
	state.get("progress").owned["stove"] = true
	state.get("progress").claimed_quests["growth_1_puppy"] = true
	state.call("_changed")
	await create_timer(0.5).timeout
	_hide_modals()
	await _open("growth_req", "meals", 1, "e_comida_crescimento")
	await _close()

	# f) Cuidados de crescimento.
	await _unlock()
	state.call("dev_set_phase", "newborn")
	state.get("growth").phase_moments = {"body": 2, "brave": 0}
	state.get("growth").done = {}
	state.call("_changed")
	await create_timer(0.5).timeout
	_hide_modals()
	await _open("growth_req", "pillars", 1, "f_cuidados")
	await _close()

	# g) Muitos ingredientes (rolagem): enche a receita com insumos extras só para o teste.
	await _unlock()
	var recipes: Dictionary = db.get("recipes")
	var old_inputs: Dictionary = (recipes["carrot_snack"]["inputs"] as Dictionary).duplicate()
	recipes["carrot_snack"]["inputs"] = {"carrot": 2, "egg": 1, "milk": 1, "wheat": 2, "strawberry": 3, "potato": 2, "pumpkin": 1}
	for item: String in ["carrot", "egg", "milk", "wheat", "strawberry", "potato", "pumpkin", "carrot_snack"]:
		_give(item, 0)
	await _open("item", "carrot_snack", 4, "g_muitos")
	recipes["carrot_snack"]["inputs"] = old_inputs
	await _close()

	# h) Missão secreta da minhoca (texto longo do passo, sem corte).
	await _unlock()
	await _open("quest", "bloblo_secret", 1, "h_minhoca")
	await _close()

	# i) Parafuso depois de reabrir com a Laís no meio da história (passo + fonte).
	state.call("reset")
	state.get("progress").seen["intro"] = true
	await create_timer(0.5).timeout
	_hide_modals()
	await _open("quest", "bloblo_secret", 1, "i_minhoca_comeco")
	await _close()

	print("HELP SHOTS: ","OK" if failures == 0 else "%d FAIL" % failures)
	quit(0 if failures == 0 else 1)


## Centro vertical onde pratinho e botão devem ficar: o da linha, ou o da cabeça (nome + pílula) se o texto longo desce.
func _head_center(row: Control, rr: Rect2) -> float:
	var text := row.find_child("RowText", true, false) as Label
	if text == null or text.get_global_rect().position.x > rr.position.x + 52.0:
		return rr.get_center().y
	var head := 44.0
	var name_label := row.find_child("RowName", true, false) as Control
	var pill := row.find_child("RowPill", true, false) as Control
	var top := name_label.get_global_rect().position.y
	var bottom := name_label.get_global_rect().end.y
	if pill:
		bottom = pill.get_global_rect().end.y
	head = maxf(head, bottom - top)
	return rr.position.y + 7.0 + head / 2.0
