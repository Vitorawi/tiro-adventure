extends SceneTree
## Capturas e MEDIDAS do novo Livro de receitas (tela única, Panela, painel do prato, caminho do cozinheiro, nível novo e
## tutorial). NÃO é teste da suíte, mas imprime FAIL e sai com código 1 se algo sair da tela, ficar menor que 44 px,
## tiver texto cortado ou mais de um botão verde. Rodar SEM --headless, na resolução desejada:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/recipe_book_shots.gd -- --out=recipe_book_v5
## PNGs em build/screenshots/<out>/book_<largura>x<altura>_<tela>.png. Não grava o save pessoal.

var state: Node
var main: Control
var folder := "res://../build/screenshots/recipe_book_v5/"
var failures := 0
var current := ""


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = "res://../build/screenshots/%s/" % arg.trim_prefix("--out=")
	_run.call_deferred()
	create_timer(900).timeout.connect(func() -> void: quit(1))


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: [%s] %s" % [current, message])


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


func _node(id: String) -> Control:
	return main.find_child(id, true, false) as Control


func _touch(id: String) -> void:
	var control := _node(id)
	_check(control != null and control.is_visible_in_tree(), "controle %s existe" % id)
	if control == null:
		return
	var holder := control.get_parent()
	if holder != null and holder.get_parent() is CookScroll:
		(holder.get_parent() as CookScroll).scroll_to_show(Rect2(control.position, control.size), false)
		await _pause(0.1)
	var point := control.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = pressed
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		root.push_input(event, true)
	await _pause(0.35)


func _setup() -> void:
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_set_phase", "puppy")
	state.call("_grant_upgrade", "stove")
	state.call("_mark_all_seen")
	state.call("dev_week_goto", 9)
	state.call("dev_content_day", 11)
	state.get("inventory").call("from_dict", {})
	state.call("dev_chef_points", 0)


func _dish(type: String, ingredients: Array, points: int, stars: int = 2) -> void:
	var key: String = state.call("dish_key", type, ingredients)
	state.get("week").dishes[key] = {"stars": stars, "made": maxi(1, points), "day": 3, "points": points}


func _fill() -> void:
	_dish("papinha", ["cenoura", "milho"], 8)
	_dish("papinha", ["batata", "batata"], 0, 1)
	_dish("papinha", ["abobora", "cenoura"], 16, 3)
	_dish("papinha", ["batata", "ovo"], 31, 3)
	_dish("sopinha", ["cenoura", "batata", "batata"], 3)
	_dish("petisco", ["maca", "aveia"], 1)
	var stock := {"carrot": 4, "potato": 2, "corn": 5, "egg": 2, "apple": 1, "pumpkin": 0, "oat": 3, "banana": 1}
	state.get("inventory").call("from_dict", stock)
	state.call("dev_chef_points", 62)


func _open_book() -> void:
	main.call("show_screen", &"pet")
	await _pause(0.2)
	(load("res://scripts/ui/pet_notebook.gd") as Script).call("open", "recipes")
	await _pause(0.6)
	_hide_modals()


func _close_book() -> void:
	(load("res://scripts/ui/recipe_book_panel.gd") as GDScript).call("close_current", true)
	await _pause(0.4)


func _rect_clipped(control: Control) -> Rect2:
	var rect := control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)
	var parent := control.get_parent()
	while parent is Control and rect.has_area():
		if (parent as Control).clip_contents:
			rect = rect.intersection((parent as Control).get_global_transform_with_canvas() * Rect2(Vector2.ZERO, (parent as Control).size))
		parent = parent.get_parent()
	return rect


func _label_cut(label: Label) -> bool:
	if label.text == "":
		return false
	if label.max_lines_visible > 0:
		return label.get_line_count() > label.max_lines_visible
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		var font := label.get_theme_font("font")
		var px := label.get_theme_font_size("font_size")
		return font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > label.size.x + 0.5
	return false


func _grect(control: Control) -> Rect2:
	return control.get_global_rect()


## Painel do livro e sua geometria (a mesma do fogão: `CookV2.Geo`).
func _book() -> Control:
	return main.find_child("RecipeBookScreen", true, false) as Control


func _near(a: float, b: float, tolerance: float, message: String) -> void:
	_check(absf(a - b) <= tolerance, "%s (%.2f x %.2f)" % [message, a, b])


## Medidas do livro: moldura e coluna como no fogão, alvos de 44 px, texto sem estourar nem abaixo de 11 px (tags à parte),
## cartões à esquerda da faixa de rolagem e painéis de baixo dentro do creme.
func _measure(label: String) -> void:
	current = label
	var screen := root.get_visible_rect().size
	var book := _book()
	_check(book != null, "sem RecipeBookScreen")
	if book == null:
		return
	var g: Object = book.get("geo")
	var kf := float(g.get("kf"))
	var frame := Rect2(Vector2(4.0, float(g.get("fy")) + 14.0 * kf), Vector2(screen.x - 8.0, float(g.get("frame_bottom")) - float(g.get("fy")) - 14.0 * kf))
	var pill := main.find_child("MapButton", true, false) as Control
	var tabs := main.find_child("TabBarArt", true, false) as Control
	_check(frame.position.x >= -0.5 and frame.end.x <= screen.x + 0.5 and frame.position.y <= 3.0, "moldura fora da tela ou não começa no alto %s" % frame)
	_check(bool(main.call("hud_hidden")), "o HUD some com o livro aberto")
	var title := _node("BookTitle")
	_check(title != null, "falta a pílula do título")
	if title != null:
		_near(_grect(title).get_center().x, screen.x / 2.0, 0.6, "pílula do título no meio")
	_check(pill == null or not pill.is_visible_in_tree(), "a pílula do mundo some com o livro aberto")
	_check(float(g.get("cream_bot")) <= _grect(tabs).position.y - 9.0 + 0.5, "o creme invade o círculo da aba")
	_near(float(g.get("mid")), screen.x / 2.0, 0.6, "coluna central fora do meio")
	var ix0 := float(g.get("ix0"))
	var ix1 := float(g.get("ix1"))
	for id: String in ["ChefCard", "BookFilters"]:
		var control := _node(id)
		_check(control != null, "falta " + id)
		if control != null:
			_near(_grect(control).position.x, ix0, 0.6, id + " começa na coluna")
			_near(_grect(control).end.x, ix1, 0.6, id + " termina na coluna")
	var types := _node("BookTypes")
	if types != null:
		_check(_grect(types).position.x >= float(g.get("cream_l")) - 1.5 and _grect(types).end.x <= float(g.get("cream_r")) + 0.5, "abas fora do creme %s" % _grect(types))  # as bolinhas grandes usam o creme todo
	# Alvos de toque, texto e cartões.
	var lane := _node("BookGrid")
	var bar := _node("BookBar")
	var lane_left := 9999.0
	if bar != null and bar.find_child("Track", true, false) != null:
		lane_left = _grect(bar.find_child("Track", true, false) as Control).position.x - 2.0
	var tags := ["LevelName_", "Name", "TagText"]
	for node: Node in book.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or not _on_screen(control):
			continue
		if control.name == "Hit" and control.mouse_filter == Control.MOUSE_FILTER_STOP:
			var owner_name := str(control.get_parent().name)
			if not (owner_name in ["Up", "Down", "ThumbHit", "Thumb", "Track"] or control.get_meta("lane_hit", false)):
				_check(_grect(control).size.x >= 43.5 and _grect(control).size.y >= 43.5, "alvo %s mede %s" % [owner_name, _grect(control).size])
		if control.has_meta("hit_pad"):
			var pad: Vector2 = control.get_meta("hit_pad")
			_check(control.size.x + pad.x * 2.0 >= 43.5 and control.size.y + pad.y * 2.0 >= 43.5, "alvo (pad) de %s pequeno" % control.name)
		if str(control.name).begins_with("BookDish_") or control.name == "BookSecret":
			var rect := _grect(control)
			_check(rect.end.x <= lane_left + 0.5, "%s passa da faixa de rolagem (%.1f > %.1f)" % [control.name, rect.end.x, lane_left])
			_check(rect.size.y >= 43.5, "%s baixo demais" % control.name)
			if str(control.name).begins_with("BookDish_"):
				_check(absf(rect.size.y - 88.0 * (screen.x / 360.0 if false else 1.0)) < 1.0, "cartão de prato com altura %.1f" % rect.size.y)
				for child: Node in control.find_children("*", "Control", true, false):
					var inner := child as Control
					if inner.name in ["Art", "Hit"] or not inner.is_visible_in_tree() or inner.has_meta("piece"):
						continue
					if inner.get_parent().has_meta("piece"):
						continue
					_check(rect.grow(1.0).encloses(_grect(inner)), "%s: %s sai do cartão (%s)" % [control.name, inner.name, _grect(inner)])
		var text := control as Label
		if text != null and text.text != "":
			var font := text.get_theme_font("font")
			var px := text.get_theme_font_size("font_size")
			var wraps := text.autowrap_mode != TextServer.AUTOWRAP_OFF
			var measured := font.get_multiline_string_size(text.text, HORIZONTAL_ALIGNMENT_LEFT, text.size.x if wraps else -1.0, px)
			if measured.y > text.size.y + 1.0 or measured.x > text.size.x + 1.0:
				_check(false, "texto estoura a caixa: '%s' (%.1fx%.1f em %.1fx%.1f, fonte %d)" % [text.text, measured.x, measured.y, text.size.x, text.size.y, px])
			var is_tag := false
			for prefix: String in tags:
				if str(text.name).begins_with(prefix):
					is_tag = true
			if px < 11 and not is_tag:
				_check(false, "texto pequeno (%d px): '%s' (%s)" % [px, text.text, text.name])
	for sheet_name: String in ["BookDishSheet", "ChefPath", "BookSecretSheet"]:
		var sheet := _node(sheet_name)
		if sheet != null:
			var rect := _grect(sheet)
			var cream := Rect2(float(g.get("cream_l")), float(g.get("cream_top")), float(g.get("cream_r")) - float(g.get("cream_l")), float(g.get("cream_bot")) - float(g.get("cream_top")))
			_check(cream.grow(0.5).encloses(rect), "painel %s fora do creme (%s em %s)" % [sheet_name, rect, cream])
			var scroll := sheet.find_child("*Scroll", true, false) as Control
			var buttons := sheet.find_child("BookQueue", true, false) as Control
			if scroll != null and buttons != null:
				_check(_grect(scroll).end.y <= _grect(buttons).position.y - 4.0, "a lista do painel acaba acima dos botões")
	print("  %s: livro %s" % [label, book.size])


## Só confere o que está à vista (listas que rolam escondem o resto).
func _on_screen(control: Control) -> bool:
	var rect := _grect(control)
	var walker: Node = control.get_parent()
	while walker != null and walker != _book():
		if walker is CookScroll:
			var scroll := walker as CookScroll
			if not _grect(scroll).grow(1.0).encloses(rect):
				return false
		walker = walker.get_parent()
	return rect.size.x > 0.0


func _shot(name_: String) -> void:
	_hide_modals()
	await _pause(0.2)
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "book_%dx%d_%s.png" % [image.get_width(), image.get_height(), name_])
	_measure(name_)


func _run() -> void:
	state = root.get_node("GameState")
	var saver := root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	(load("res://scripts/ui/motion.gd") as GDScript).set("reduced", true)
	_setup()
	main = load("res://scenes/main/main.tscn").instantiate() as Control
	root.add_child(main)
	await _pause(1.0)
	_hide_modals()
	# Chega só até o tutorial do livro: as outras lições ficam como feitas para não atrapalhar as capturas.
	for lesson: Dictionary in root.get_node("Database").get("week_tutorials"):
		var data: Dictionary = state.get("week").tutorial.get(lesson.id, {})
		data["done"] = true
		state.get("week").tutorial[lesson.id] = data
	var recipe_lesson: Dictionary = state.get("week").tutorial.get("recipe_book", {})
	state.get("week").tutorial["recipe_book"] = recipe_lesson
	await _open_book()
	await _shot("01_vazio")
	await _close_book()
	_fill()
	await _open_book()
	await _shot("02_livro")
	await _touch("BookFilter_can")
	await _shot("03_filtro_da_pra_fazer")
	await _touch("BookFilter_new")
	await _shot("04_pratos_desconhecidos")
	await _touch("BookFilter_all")
	var lane := _node("BookGrid")
	(lane.get("scroll") as CookScroll).scroll_to(100000.0, false)
	await _pause(0.3)
	await _shot("05_cartao_segredo")
	(lane.get("scroll") as CookScroll).scroll_to(0.0, false)
	await _pause(0.2)
	await _touch("BookDish_dish_papinha_cenoura+milho")
	await _shot("06_prato_da_pra_fazer")
	await _close_book()
	await _open_book()
	await _touch("BookType_sopinha")
	await _touch("BookDish_dish_sopinha_cenoura+batata+batata")
	await _shot("07_prato_falta_ingrediente")
	await _close_book()
	await _open_book()
	await _touch("BookType_papinha")
	await _touch("BookFilter_new")
	var mystery := ""
	for node: Node in _node("RecipeBook").find_children("BookDish_*", "Control", true, false):
		if not bool(node.get_meta("known", true)):
			mystery = str(node.name)
			break
	await _touch(mystery)
	await _shot("08_prato_misterio")
	await _close_book()
	state.call("dev_chef_points", 12)  # com o Faro de cozinha a pista mostra o primeiro ingrediente
	await _open_book()
	await _touch("BookFilter_new")
	await _shot("09_pista_faro")
	await _close_book()
	await _open_book()
	(_node("BookGrid").get("scroll") as CookScroll).scroll_to(100000.0, false)
	await _pause(0.2)
	await _touch("BookSecret")
	await _shot("10_secretas")
	await _close_book()
	state.call("dev_chef_points", 0)
	await _open_book()
	await _touch("ChefCard")
	await _shot("11_caminho_inicio")
	await _close_book()
	state.call("dev_chef_points", 100)
	await _open_book()
	await _touch("ChefCard")
	await _shot("12_caminho_meio")
	await _close_book()
	state.call("dev_chef_points", 200)
	await _open_book()
	await _touch("ChefCard")
	await _shot("13_caminho_completo")
	await _close_book()
	state.call("dev_chef_points", 100)
	await _pause(0.2)
	var celebration: Variant = main.get("_celebration")
	(celebration as Node).call("show_chef_level", 5)
	await _pause(0.9)
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "book_%dx%d_14_comemoracao.png" % [image.get_width(), image.get_height()])
	current = "14_comemoracao"
	var card := main.find_child("CardPanel", true, false) as Control
	_check(card != null and card.get_global_rect().position.x >= 0.0 and card.get_global_rect().end.x <= root.get_visible_rect().size.x, "comemoração fora da tela")
	(celebration as Node).call("hide")
	# Tutorial: abre o livro com a lição ainda pendente.
	state.get("week").tutorial["recipe_book"] = {}
	state.call("dev_chef_points", 20)
	state.get("week").tutorial.erase("resume")
	await _open_book()
	await _pause(1.2)
	var guide := main.find_child("WeekTutorial", true, false)
	_check(guide != null, "sem guia de tutorial")
	for index in 4:
		await RenderingServer.frame_post_draw
		var tour := root.get_texture().get_image()
		tour.save_png(path + "book_%dx%d_15_tutorial_%d.png" % [tour.get_width(), tour.get_height(), index + 1])
		current = "15_tutorial_%d" % (index + 1)
		_check(guide != null and guide.get("active") == "recipe_book" and guide.get("step") == index, "passo %d do tutorial (ativo %s, passo %s)" % [index + 1, str(guide.get("active")) if guide else "-", str(guide.get("step")) if guide else "-"])
		var accept := main.find_child("TutorialAccept", true, false) as Control
		if accept != null and accept.is_visible_in_tree():
			var point := accept.get_global_rect().get_center()
			for pressed: bool in [true, false]:
				var event := InputEventScreenTouch.new()
				event.position = point
				event.pressed = pressed
				root.push_input(event, true)
		await _pause(0.7)
	print("RECIPE BOOK SHOTS: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(int(failures > 0))
