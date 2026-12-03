extends SceneTree
## Capturas e MEDIDAS do Caderninho v2 (molde do Livro de receitas/fogão v2). NÃO é teste da suíte, mas imprime FAIL e sai com
## código 1 se a geometria sair torta. Rodar SEM --headless, na resolução desejada:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/codex_shots.gd -- --out=notebook_v2
## PNGs em build/screenshots/<out>/notebook_<largura>x<altura>_<caso>.png. Não grava o save pessoal.

var state: Node
var main: Control
var folder := "res://../build/screenshots/notebook_v2/"
var failures := 0
var muted := false
var current := ""
var notebook_script: GDScript
var disc := 48.0
var filter_h := 30.0
var row2_top := 0.0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = "res://../build/screenshots/%s/" % arg.trim_prefix("--out=")
	_run.call_deferred()
	create_timer(900).timeout.connect(func() -> void: quit(1))


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if not muted:
			print("  FAIL: [%s] %s" % [current, message])


func _near(a: float, b: float, tolerance: float) -> bool:
	return absf(a - b) <= tolerance


func _pause(seconds: float = 0.3) -> void:
	await create_timer(seconds).timeout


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
	var inventory: Object = state.get("inventory")
	for id: String in ["carrot", "egg", "plank", "wheat", "carrot_snack", "milk", "stone", "apple"]:
		inventory.call("add", id, 12)
	for photo: String in ["h_arrival", "f_bath", "h_first_night"]:
		state.call("dev_take_photo", photo)
	state.get("progress").stats["find_item:stick"] = 1
	state.get("progress").stats["arrival_box"] = 1  # a aba Missões só existe depois da caixinha
	state.call("give_rod", "bamboo_rod")
	state.get("fishing").records["fish_lambari"] = {"best_cm": 12.5, "best_class": "large", "count": 3, "gigantes": 1, "perfects": 2, "first_at": 1.0}
	var tastes: Dictionary = state.get("growth").tastes
	tastes["dog_food"] = "liked"
	tastes["carrot_snack"] = "odd"
	tastes["carrot"] = "grimace"
	tastes[str(state.call("favorite_food"))] = "loved"
	await _pause(1.0)
	_hide_modals()


func _panel() -> Control:
	return notebook_script.call("current") as Control


func _grect(control: Control) -> Rect2:
	return control.get_global_rect()


func _text_fits(label: Label) -> void:
	if not label.is_visible_in_tree() or label.text == "":
		return
	var font := label.get_theme_font("font")
	var size := label.get_theme_font_size("font_size")
	var rect := label.get_global_rect()
	# O Label com autowrap desligado cresce para o texto (a caixa "cabe" sempre): o limite real é o pai (cartão, pílula, aba).
	var parent := label.get_parent() as Control
	if parent != null and parent.size.x > 0.0 and not (str(parent.name).begins_with("NotebookTab_") and label.name == "Name"):  # o nome da aba redonda é mais largo que o disco de propósito
		var pr := _grect(parent)
		var tr := _text_rect(label)
		_check(tr.position.x >= pr.position.x - 0.5 and tr.end.x <= pr.end.x + 0.5 and tr.position.y >= pr.position.y - 1.0 and tr.end.y <= pr.end.y + 1.0, "%s: texto sai do pai %s (%s em %s): %s" % [label.name, parent.name, tr, pr, label.text])
	_check(not label.clip_text, "%s com clip_text: %s" % [label.name, label.text])
	_check(label.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING, "%s com reticências/corte (overrun %d): %s" % [label.name, label.text_overrun_behavior, label.text])
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		_check(width <= rect.size.x + 0.5, "%s passa da caixa (%.1f > %.1f): %s" % [label.name, width, rect.size.x, label.text])
		_check(label.get_minimum_size().x <= rect.size.x + 0.5, "%s: largura mínima %.1f passa da caixa %.1f: %s" % [label.name, label.get_minimum_size().x, rect.size.x, label.text])
	else:
		var narrow := label.get_global_transform().get_scale().x
		for word: String in label.text.replace("-", "- ").split(" ", false):
			var word_w := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * narrow
			_check(word_w <= rect.size.x + 0.5, "%s: palavra \"%s\" quebrada no meio (%.1f > %.1f)" % [label.name, word, word_w, rect.size.x])
		var allowed := label.max_lines_visible if label.max_lines_visible > 0 else 99
		_check(label.get_line_count() <= allowed, "%s cortado: %d linhas (máx %d): %s" % [label.name, label.get_line_count(), allowed, label.text])
		var widest := 0.0
		for line in label.get_line_count():
			widest = maxf(widest, font.get_string_size(label.text.get_slice("
", 0), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x if label.get_line_count() == 1 else 0.0)
		_check(widest <= rect.size.x + 0.5, "%s: linha única passa da caixa (%.1f > %.1f): %s" % [label.name, widest, rect.size.x, label.text])

## Retângulo que o texto realmente ocupa (largura da linha mais larga e altura das linhas visíveis), em coordenadas globais.
func _text_rect(label: Label) -> Rect2:
	var font := label.get_theme_font("font")
	var size := label.get_theme_font_size("font_size")
	var box := _grect(label)
	var scale := label.get_global_transform().get_scale()
	var wrap_w := box.size.x / maxf(scale.x, 0.001) if label.autowrap_mode != TextServer.AUTOWRAP_OFF else -1.0
	var measured := font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, wrap_w, size)
	var lines := label.get_line_count() if label.autowrap_mode != TextServer.AUTOWRAP_OFF else 1
	if label.max_lines_visible > 0:
		lines = mini(lines, label.max_lines_visible)
	var text_w := measured.x * scale.x
	var text_h := float(lines) * font.get_height(size) * scale.y
	var x := box.position.x
	match label.horizontal_alignment:
		HORIZONTAL_ALIGNMENT_CENTER:
			x += (box.size.x - text_w) / 2.0
		HORIZONTAL_ALIGNMENT_RIGHT:
			x += box.size.x - text_w
	var y := box.position.y
	match label.vertical_alignment:
		VERTICAL_ALIGNMENT_CENTER:
			y += (box.size.y - text_h) / 2.0
		VERTICAL_ALIGNMENT_BOTTOM:
			y += box.size.y - text_h
	return Rect2(x, y, text_w, text_h)


## Legibilidade e ícones (pedido do Vitor): fonte efetiva >= 12 px; ícone inteiro dentro do container, a >= 4 px da borda e sem tocar o texto.
func _legibility(panel: Control) -> void:
	for node: Node in panel.find_children("*", "Label", true, false):
		var label := node as Label
		if not label.is_visible_in_tree() or label.text == "":
			continue
		var effective := float(label.get_theme_font_size("font_size")) * label.get_global_transform().get_scale().y
		_check(effective >= 11.99, "%s com fonte de %.1f px (< 12): %s" % [label.name, effective, label.text])
	var icon_names := ["Picture", "Icon", "DestIcon", "DetailIcon", "ClothingLock", "EquippedCheck", "GiantStar", "Bowl"]
	for node: Node in panel.find_children("*", "TextureRect", true, false):
		var icon := node as TextureRect
		if not icon.is_visible_in_tree() or not (str(icon.name) in icon_names):
			continue
		var parent := icon.get_parent() as Control
		if parent == null:
			continue
		var container := _grect(parent)
		if str(icon.name) == "DetailIcon":
			var frame := parent.find_child("DetailFrame", false, false) as Control
			if frame != null:
				container = _grect(frame)
		var rect := _grect(icon)
		_check(container.grow(-4.0 + 0.01).encloses(rect) or str(icon.name) == "Bowl" and container.grow(-2.0).encloses(rect), "ícone %s (pai %s) sai ou encosta a <4 px da borda: %s em %s" % [icon.name, parent.name, rect, container])
		for sibling: Node in parent.get_children():
			var label := sibling as Label
			if label == null or not label.is_visible_in_tree() or label.text == "":
				continue
			_check(not rect.intersects(_text_rect(label)), "ícone %s sobre o texto %s (%s x %s): %s" % [icon.name, label.name, rect, _text_rect(label), label.text])
	for node: Node in panel.find_children("TasteFace_*", "Control", true, false):
		var face := node as Control
		var host := face.get_parent() as Control
		if face.is_visible_in_tree() and host != null:
			_check(_grect(host).grow(-4.0 + 0.01).encloses(_grect(face)), "carinha %s sai ou encosta a <4 px do cartão" % face.name)


## Chip (pílula com ícone): o ícone fica dentro da pílula, à esquerda, sem tocar o texto (folga >= 4 px).
var chips_seen := 0


func _chip_ok(chip: Control) -> void:
	chips_seen += 1
	var icon := chip.find_child("Icon", false, false) as Control
	var text := chip.find_child("Text", false, false) as Label
	if icon == null or text == null:
		return
	var chip_rect := _grect(chip)
	var icon_rect := _grect(icon)
	_check(chip_rect.grow(0.5).encloses(icon_rect), "chip %s: ícone fora da pílula (%s em %s)" % [chip.name, icon_rect, chip_rect])
	var text_w := text.get_theme_font("font").get_string_size(text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, text.get_theme_font_size("font_size")).x
	var text_rect := Rect2(_grect(text).position, Vector2(text_w, text.size.y))
	_check(not icon_rect.intersects(text_rect), "chip %s: ícone sobre o texto (%s x %s)" % [chip.name, icon_rect, text_rect])
	_check(text_rect.position.x - icon_rect.end.x >= 4.0, "chip %s: folga ícone-texto %.1f < 4" % [chip.name, text_rect.position.x - icon_rect.end.x])
	_check(chip_rect.end.x >= text_rect.end.x + 2.0, "chip %s: texto passa da borda da pílula" % chip.name)


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "notebook_%dx%d_%s.png" % [image.get_width(), image.get_height(), shot_name])


## Abre o caderninho (e o detalhe, se pedido), mede e captura.
func _case(spec: String, shot_name: String, detail: Array = []) -> void:
	current = shot_name
	var panel: Control = notebook_script.call("open", spec)
	await _pause(0.6)
	_hide_modals()
	panel = _panel()
	_check(panel != null, "painel aberto")
	if panel == null:
		return
	if not detail.is_empty():
		panel.call("_open_detail", str(detail[0]), str(detail[1]))
		await _pause(0.4)
	var wanted: String = spec.get_slice(":", 0)
	if spec != "tutorials":
		_check(str(panel.get("section")) == ("resources" if wanted == "manual" else wanted), "seção pedida (%s) não é a escolhida (%s)" % [wanted, str(panel.get("section"))])
	else:
		_check(str(panel.get("mode")) == "tutorials", "modo tutoriais não ativo")
	_legibility(panel)
	_measure(panel, not detail.is_empty())
	await _shot(shot_name)
	notebook_script.call("close_current", true)
	await _pause(0.2)


func _measure(panel: Control, with_detail: bool) -> void:
	var screen := root.get_visible_rect().size
	var g: RefCounted = panel.get("geo")
	var cream_l: float = g.get("cream_l")
	var cream_r: float = g.get("cream_r")
	var cream_top: float = g.get("cream_top")
	var cream_bot: float = g.get("cream_bot")
	var section_id: String = panel.get("section")
	var frame := panel.find_child("Frame", true, false) as Control
	_check(frame != null, "sem moldura")
	if frame == null:
		return
	var fr := _grect(frame)
	_check(_near(fr.get_center().x, screen.x / 2.0, 1.5), "moldura descentralizada (%s)" % fr)
	_check(cream_bot <= screen.y - 104.0 + 0.5, "creme passa da barra de abas (%.1f)" % cream_bot)
	_check(cream_top >= row2_top - 3.0, "creme sob o HUD (%.1f)" % cream_top)
	_check(_near(cream_l - 0.0, screen.x - cream_r, 1.5), "creme assimétrico (%.1f x %.1f)" % [cream_l, screen.x - cream_r])
	var cream := Rect2(cream_l, cream_top, cream_r - cream_l, cream_bot - cream_top)
	var close := panel.find_child("CloseButton", true, false) as Control
	_check(close != null and close.size.x >= 44.0 and close.size.y >= 44.0, "X menor que 44")
	if close != null:
		_check(Rect2(Vector2.ZERO, screen).encloses(_grect(close).grow(-4.0)), "X fora da tela")
	var title := panel.find_child("Title", true, false) as Label
	_check(title != null and _near(_grect(title).get_center().x, screen.x / 2.0, 1.5), "título descentralizado")
	# Seções: iguais, uma escolhida, nomes inteiros.
	var tabs_scroll := panel.find_child("NotebookTabs", true, false) as Control
	if tabs_scroll != null:
		_check(cream.encloses(_grect(tabs_scroll)), "fileira de seções fora do creme")
		var cards: Array[Node] = tabs_scroll.find_children("NotebookTab_*", "Control", true, false)
		var picked := 0
		for card: Node in cards:
			var control := card as Control
			if not control.has_meta("selected"):
				continue
			_check(control.size.is_equal_approx(Vector2(disc, disc + 20.0)), "aba %s de tamanho diferente" % control.name)
			picked += 1 if bool(control.get_meta("selected")) else 0
			for label: Node in control.find_children("*", "Label", true, false):
				_text_fits(label as Label)
		_check(picked == 1 or with_detail and picked == 1, "deveria haver uma seção escolhida (%d)" % picked)
	# Cabeçalho.
	var header := panel.find_child("NotebookHeader", true, false) as Control
	if header != null:
		_check(cream.encloses(_grect(header)), "cabeçalho fora do creme")
		_check(_near(_grect(header).position.x - cream_l, cream_r - _grect(header).end.x, 1.5), "cabeçalho descentralizado")
		_check(header.size.y >= 44.0, "cabeçalho menor que 44")
	# Filtros: uma linha só, dentro do creme.
	var filters := panel.find_child("NotebookFilters", true, false) as Control
	if filters != null:
		var rect := _grect(filters)
		_check(cream.encloses(rect), "filtros fora do creme")
		_check(_near(rect.position.x - cream_l, cream_r - rect.end.x, 1.5) or section_id == "resources", "filtros descentralizados")
		_check(_near(rect.size.y, filter_h, 0.5), "filtros com altura errada (%.1f)" % rect.size.y)
		var selected := 0
		for node: Node in filters.find_children("NotebookTab_*", "Control", true, false):
			selected += 1 if bool((node as Control).get_meta("selected", false)) else 0
		_check(selected == 1, "um filtro escolhido (%d)" % selected)
		for label: Node in filters.find_children("*", "Label", true, false):
			_text_fits(label as Label)
	var manual := panel.find_child("NotebookTutorials", true, false) as Control
	if manual != null:
		var manual_rect := _grect(manual)
		_check(cream.encloses(manual_rect) and manual_rect.size.y + 14.0 >= 44.0, "link Tutoriais fora do creme/pequeno")
		_check(not _grect(filters).intersects(manual_rect), "Tutoriais cobre os filtros")
	# Grade: dentro do creme, cartões iguais e alinhados.
	var grid := panel.find_child("NotebookGrid", true, false) as Control
	if grid != null:
		_check(cream.encloses(_grect(grid)), "grade fora do creme %s" % _grect(grid))
		var lane: Control = grid
		var sizes := {}
		for child: Node in (lane.get("content") as Control).get_children():
			var card := child as Control
			if card == null or not card.has_meta("on_tap") or str(card.name) == "DiaryLine":
				continue
			if card.has_meta("dim"):
				sizes[Vector2(roundf(card.size.x), roundf(card.size.y))] = true
				_check(card.size.x >= 44.0 and card.size.y >= 44.0, "cartão %s menor que 44 (%s)" % [card.name, card.size])
				_check(card.position.x >= 3.5 and card.position.x + card.size.x <= (lane.get("area_rect") as Rect2).size.x - 3.5, "cartão %s fora da faixa da lista" % card.name)
				var picture := card.find_child("Picture", false, false) as TextureRect
				if picture != null and picture.texture != null:
					var native := picture.texture.get_size()
					if native.x <= 32.0:
						var factor := picture.size.x / native.x
						_check(_near(factor, roundf(factor), 0.01), "ícone pixel de %s em escala não inteira (%.2f)" % [card.name, factor])
					else:
						_check(_near(picture.size.x / picture.size.y, native.x / native.y, 0.03), "ícone de %s distorcido" % card.name)
				for label: Node in card.find_children("*", "Label", true, false):
					_text_fits(label as Label)
				for button_node: Node in card.find_children("Do_*", "Control", true, false):
					var b := button_node as Control
					var pad: Vector2 = b.get_meta("hit_pad", Vector2.ZERO)
					_check(b.size.y + pad.y * 2.0 >= 44.0 - 0.5, "botão %s com toque menor que 44" % b.name)
		_check(sizes.size() <= 1, "cartões de tamanhos diferentes %s" % str(sizes.keys()))
		for label: Node in (lane.get("content") as Control).find_children("*", "Label", true, false):
			_text_fits(label as Label)
	# Detalhe: dentro do creme, botões ≥ 44, textos inteiros.
	var detail := panel.find_child("NotebookDetail", true, false) as Control
	if with_detail:
		_check(detail != null, "detalhe não abriu")
	if detail != null:
		var rect := _grect(detail)
		_check(cream.grow(3.0).encloses(rect), "detalhe fora do creme %s" % rect)
		_check(_near(rect.position.x - cream_l, cream_r - rect.end.x, 1.5), "detalhe descentralizado")
		var dim := panel.find_child("NotebookDim", true, false) as Control
		_check(dim != null and dim.size.x >= screen.x - 1.0, "véu não cobre a largura")
		for label: Node in detail.find_children("*", "Label", true, false):
			_text_fits(label as Label)
		for node: Node in detail.find_children("*", "Control", true, false):
			if (node as Control).find_child("Icon", false, false) != null and (node as Control).find_child("Text", false, false) is Label:
				_chip_ok(node as Control)
		for button_name: String in ["ManualGo_", "Locked_ManualGo_", "FishGo", "Locked_FishGo", "GiveFood_", "SellItem", "GiveGrowth_"]:
			for node: Node in detail.find_children(button_name + "*", "Control", true, false):
				var button := node as Control
				_check(button.size.y >= 42.0 and detail.get_global_rect().encloses(_grect(button)), "botão %s fora da tábua ou pequeno (%s)" % [button.name, button.size])
		var detail_close := detail.find_child("NotebookDetailClose", true, false) as Control
		_check(detail_close != null and detail_close.get_node("Hit").size.x >= 44.0, "X do detalhe com toque < 44")
		var greens := 0
		for node: Node in detail.find_children("*", "Control", true, false):
			if node.has_meta("locked") and not bool(node.get_meta("locked")) and node.get_node_or_null("Art") != null and (node.get_node("Art") as Control).get_meta("piece", "") == "button_green":
				greens += 1
		_check(greens <= 1, "mais de um botão verde (%d)" % greens)
	print("[%s] %dx%d ok" % [current, screen.x, screen.y])


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	saver.set("_save_path", (str(load("res://scripts/util/build_info.gd").call("data_dir")) + "caderninho_descartavel.json"))
	state = root.get_node("GameState")
	notebook_script = load("res://scripts/ui/notebook_panel.gd")
	var consts: Dictionary = notebook_script.get_script_constant_map()
	filter_h = float(consts["FILTER_H"])
	row2_top = float((load("res://scripts/ui/hud.gd") as GDScript).get_script_constant_map()["ROW2_TOP"])
	Motion.reduced = false
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await _pause(1.5)
	_hide_modals()
	await _unlock()
	# Controle negativo: um texto que passa da borda do pai TEM de reprovar.
	var control_parent := Control.new()
	control_parent.size = Vector2(50, 20)
	main.add_child(control_parent)
	var control_label := Label.new()
	control_label.text = "Sítio da Bloblo · Produção"
	control_parent.add_child(control_label)
	await _pause(0.2)
	var before := failures
	current = "controle"
	muted = true
	_text_fits(control_label)
	var caught := failures > before
	muted = false
	failures = before
	control_parent.queue_free()
	if not caught:
		failures += 1
		print("  FAIL: controle negativo do texto cortado não reprovou")
	var cases := [
		["resources", "a_recursos"], ["resources:crop", "b_colheitas"], ["resources:material", "c_materiais"], ["resources:keepsake", "d_tiro"],
		["stations", "e_estacoes"], ["stations:crops", "f_plantas"], ["stations:nature", "g_natureza"],
		["growth", "h_pilares"], ["growth:tastes", "i_paladar"], ["growth:diary", "j_diario"],
		["collection", "m_roupas"], ["collection:finds", "n_achados"], ["collection:friends", "o_amigos"], ["collection:fish", "p_peixes"],
		["tricks", "q_truques"], ["missions", "r_missoes"], ["tutorials", "s_tutoriais"],
	]
	for entry: Array in cases:
		await _case(str(entry[0]), str(entry[1]))
	state.call("dev_set_phase", "explorer")
	await _pause(0.5)
	await _case("growth:pillars", "h2_pilares_fase")
	var details := [
		["resources", "t_detalhe_item", ["item", "carrot_snack"]],
		["resources", "u_detalhe_item_planta", ["item", "carrot"]],
		["stations", "v_detalhe_estacao", ["station", "stove"]],
		["stations:crops", "w_detalhe_planta", ["crop", "carrot"]],
		["stations:nature", "x_detalhe_rota", ["route", "woodcutting"]],
		["growth", "y_detalhe_pilar", ["pillar", "brave"]],
		["collection:fish", "z_detalhe_peixe", ["fish", "fish_lambari"]],
		["collection:fish", "z2_detalhe_peixe_novo", ["fish", "fish_tilapia"]],
	]
	for entry: Array in details:
		await _case(str(entry[0]), str(entry[1]), entry[2])
	print("chips medidos: ", chips_seen)
	print("CODEX SHOTS: ", "OK" if failures == 0 else "%d FAIL" % failures)
	quit(0 if failures == 0 else 1)
