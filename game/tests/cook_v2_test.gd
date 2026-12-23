extends SceneTree
## Cozinha v2 compacta (o fogão cobre o HUD; 3 colunas): (1) cada PNG `cv_*` tem a borda desenhada (alpha > 200) onde `CookV2.CORE` diz; (2) o painel aberto no fogão fica
## reto e simétrico nas três resoluções (coluna centrada, bordas comuns, botões iguais, nada fora da tela, alvos >= 44, texto sem
## estourar nem abaixo de 11 px), nas duas abas e com a janelinha de ingredientes; (3) HUD some/volta (fechar e Cozinhar junto),
## aviso de info continua aparecendo, 9 pratos inteiros à vista e a ordem da lista (trancados no fim, congelada ao cozinhar).
## --headless --path game -s res://tests/cook_v2_test.gd

const SIZES: Array[Vector2i] = [Vector2i(360, 737), Vector2i(360, 780), Vector2i(390, 844), Vector2i(412, 915)]
const EPS := 0.6

var failures := 0
var state: Node
var events: Node
var main: Control
var cook: Script


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("COOK V2: " + message)


func frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func panel() -> Control:
	return cook.call("current") as Control


func node(node_name: String) -> Control:
	return panel().find_child(node_name, true, false) as Control if panel() != null else null


func tap(target: Control) -> void:
	var hit := target.get_node_or_null("Hit") as Control
	if hit != null:
		target = hit
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = target.size / 2.0
		target.gui_input.emit(click)


func tap_card(scroll: Control, card: Control) -> void:
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = card.position + scroll.get("content").position + card.size / 2.0
		scroll.call("_gui_input", click)


# --- 1. Bordas desenhadas ---------------------------------------------------------------

func _check_core() -> void:
	var core: Dictionary = load("res://scripts/ui/cook_v2.gd").CORE
	for piece: String in core:
		var path := "res://assets/sprites/ui/cook_v2/cv_%s.png" % piece
		var image := (load(path) as Texture2D).get_image() if ResourceLoader.exists(path) else null
		check(image != null, "cv_%s.png existe" % piece)
		if image == null:
			continue
		var x0 := image.get_width()
		var y0 := image.get_height()
		var x1 := -1
		var y1 := -1
		for y in image.get_height():
			for x in image.get_width():
				if image.get_pixel(x, y).a8 > 200:
					x0 = mini(x0, x)
					y0 = mini(y0, y)
					x1 = maxi(x1, x)
					y1 = maxi(y1, y)
		var expected: Array = core[piece]
		var got := [image.get_width(), image.get_height(), x0, y0, x1 + 1, y1 + 1]  # CORE guarda o fim exclusivo
		check(got == expected, "CORE de %s = %s (PNG: %s)" % [piece, expected, got])


# --- 2. Alinhamento ---------------------------------------------------------------------

func reset_world() -> void:
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("dev_week_goto", 7)
	state.call("_mark_all_seen")
	state.set("coins", 5000)
	for id: String in state.get("stations"):
		state.get("stations")[id].queue.clear()
	state.get("inventory").call("from_dict", {})
	state.set("animals", {})


func _near(a: float, b: float, message: String) -> void:
	check(absf(a - b) <= EPS, "%s (%.2f x %.2f)" % [message, a, b])


## Retângulo global do nó (é um Control sem escala própria).
func _rect(target: Control) -> Rect2:
	return target.get_global_rect()


func _walk(root_node: Node, out: Array[Control]) -> void:
	for child in root_node.get_children():
		var control := child as Control
		if control != null:
			if not control.is_visible_in_tree():
				continue
			out.append(control)
		_walk(child, out)


## Peças `cv_*` têm sombra/folga transparente: o que vale é a borda desenhada, conferida à parte.
func _in_art(control: Control) -> bool:
	var walker: Node = control
	while walker != null and walker != panel():
		if walker.has_meta("piece"):
			return true
		walker = walker.get_parent()
	return false


func _audit(label: String, size: Vector2i, allow_clip: Array[String]) -> void:
	var g: Object = panel().get("geo")
	var view := Rect2(Vector2.ZERO, Vector2(size))
	var all: Array[Control] = []
	_walk(panel(), all)
	for control in all:
		# Alvos de toque.
		if control.name == "Hit" and control.mouse_filter == Control.MOUSE_FILTER_STOP:
			var parent_name := str(control.get_parent().name)
			if not (parent_name.begins_with("Thumb") or parent_name == "Up" or parent_name == "Down" or parent_name == "Track" or parent_name == "InvPickerBar" or parent_name == "DishScrollBar"):
				check(control.size.x >= 43.99 and control.size.y >= 43.99, "%s: alvo de toque %s mede %s" % [label, parent_name, control.size])
		# Texto sem estourar.
		var text_label := control as Label
		if text_label != null and text_label.text != "" and text_label.autowrap_mode == TextServer.AUTOWRAP_OFF and not text_label.get_meta("allow_clip", false):
			var font := text_label.get_theme_font("font")
			var px := text_label.get_theme_font_size("font_size")
			var width := font.get_string_size(text_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			if text_label.size.x > 0.0 and not allow_clip.has(str(text_label.name)):
				check(width <= text_label.size.x + 1.0, "%s: texto \"%s\" (%.1f) passa da caixa (%.1f)" % [label, text_label.text, width, text_label.size.x])
		# Dentro da tela (peças fora de uma rolagem).
		var inside_scroll := false
		var walker: Node = control.get_parent()
		while walker != null and walker != panel():
			if walker is CookScroll:
				inside_scroll = true
				break
			walker = walker.get_parent()
		if not inside_scroll and control.size.x > 0.0 and control.size.y > 0.0 and control.mouse_filter != Control.MOUSE_FILTER_STOP or (control.name == "Hit" and not inside_scroll):
			var rect := _rect(control)
			if control.name != "Hit" and rect.size.x < 2000.0 and not _in_art(control):
				check(view.grow(0.5).encloses(rect), "%s: %s fora da tela %s" % [label, control.name, rect])
	# Moldura simétrica e plataforma reta.
	_near(float(g.get("mid")), size.x / 2.0, "%s: coluna central no meio da tela" % label)
	_near(float(g.get("ix0")) - float(g.get("cream_l")), float(g.get("cream_r")) - float(g.get("ix1")), "%s: folgas laterais iguais" % label)
	var plank := g.get("plank") as Rect2
	_near(plank.position.x + plank.size.x / 2.0, size.x / 2.0, "%s: tábua centrada" % label)
	check(float(g.get("cream_bot")) <= float(size.y) - round(size.x * 311.0 / 1080.0) - 9.0, "%s: o creme termina acima do círculo da aba ativa" % label)
	check(float(g.get("fy")) + 14.0 * float(g.get("kf")) <= 3.0, "%s: a moldura enxuta começa no alto" % label)
	check(bool(main.call("hud_hidden")), "%s: HUD escondido com o fogão aberto" % label)
	check(panel().find_child("Title", true, false) == null or label.contains("janelinha"), "%s: sem a placa Fogão" % label)
	for each in panel().find_children("*", "Label", true, false):
		var any_text := each as Label
		if any_text.text != "" and any_text.is_visible_in_tree():
			check(any_text.get_theme_font_size("font_size") >= 11, "%s: texto \"%s\" com %d px" % [label, any_text.text, any_text.get_theme_font_size("font_size")])
	# Botões da tábua: mesma largura, bordas coincidentes com a tábua.
	for pair: Array in [["QueueButton", "TogetherButton"], ["InvQueueButton", "InvCookButton"], ["InvSelect", "InvRemove"]]:
		var left := node(pair[0])
		var right := node(pair[1])
		if left == null or right == null or not left.is_visible_in_tree() or not right.is_visible_in_tree():
			continue
		_near(left.size.x, right.size.x, "%s: %s e %s do mesmo tamanho" % [label, pair[0], pair[1]])
		_near(_rect(left).position.x, float(g.get("px0")), "%s: %s encosta na borda esquerda" % [label, pair[0]])
		_near(_rect(right).end.x, float(g.get("px1")), "%s: %s encosta na borda direita" % [label, pair[1]])
		_near(_rect(left).position.y, _rect(right).position.y, "%s: %s e %s na mesma altura" % [label, pair[0], pair[1]])
		var heart := right.find_child("Icon", true, false) as TextureRect
		if str(pair[0]) != "InvSelect":
			check(heart != null and heart.is_visible_in_tree() and heart.texture != null and heart.size.x > 4.0, "%s: ícone do coração no botão %s" % [label, pair[1]])
			var hat := left.find_child("Icon", true, false) as TextureRect
			check(hat != null and hat.is_visible_in_tree() and hat.texture != null, "%s: ícone do chapéu no botão %s" % [label, pair[0]])
	# Rótulos da fila: dentro da borda do espaço com 3 px de folga, todos na mesma linha.
	var label_ys: Array[float] = []
	for i in 4:
		var slot_node := node("Slot_%d" % i)
		if slot_node == null:
			continue
		var inner := _rect(slot_node).grow(-3.0)
		for each_name: String in ["Time", "ReadyBadge"]:
			var part := slot_node.get_node_or_null(each_name) as Control
			if part != null and part.is_visible_in_tree():
				check(inner.encloses(_rect(part)), "%s: %s do espaço %d passa da borda (%s em %s)" % [label, each_name, i, _rect(part), inner])
		var time_label := slot_node.get_node_or_null("Time") as Control
		if time_label != null:
			label_ys.append(_rect(time_label).get_center().y)
	for y in label_ys:
		_near(y, label_ys[0], "%s: rótulos da fila na mesma linha" % label)
	# Tábua: nenhum texto abaixo de 11 px.
	var plank_roots: Array[Control] = []
	var detail := panel().get("_detail") as Control
	if detail != null and detail.is_visible_in_tree():
		plank_roots.append(detail)
	var card_node := node("InvCard")
	if card_node != null and card_node.is_visible_in_tree():
		plank_roots.append(card_node)
	for plank_root in plank_roots:
		for each in plank_root.find_children("*", "Label", true, false):
			var plank_text := each as Label
			if plank_text.text != "" and plank_text.is_visible_in_tree():
				check(plank_text.get_theme_font_size("font_size") >= 11, "%s: texto \"%s\" na tábua com %d px" % [label, plank_text.text, plank_text.get_theme_font_size("font_size")])


func _run() -> void:
	cook = load("res://scripts/ui/cook_panel.gd")
	_check_core()
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	events = root.get_node("Events")
	Motion.reduced = true
	reset_world()
	state.get("progress").owned.erase("stove_queue_3")
	state.get("inventory").call("add", "carrot", 3)
	state.get("inventory").call("add", "potato", 3)
	for window_size in SIZES:
		var size := window_size
		root.size = window_size
		await frames(3)
		size = Vector2i(root.get_visible_rect().size.round())  # o tamanho lógico (stretch expand) é o que o painel usa
		main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
		root.add_child(main)
		await frames(4)
		main.call("_on_world_requested", "house", "")
		main.call("show_screen", &"map")
		await frames(4)
		for member: String in ["_celebration", "_welcome", "_walk_result"]:
			(main.get(member) as CanvasLayer).hide()
		main.set("_modal_queue", [] as Array[Callable])
		var house := main.find_child("World_house", true, false) as Control
		house.call("_animate_objects")
		var label := "%dx%d" % [size.x, size.y]
		cook.set("invent_mode", false)
		house.call("close_tray")
		house.call("open_station_tray", "stove", "")
		await frames(4)
		check(panel() != null, "%s: painel abre" % label)
		if panel() == null:
			break
		await _audit_pratos(label, size)
		tap(node("InventHalf"))
		await frames(3)
		await _audit_invent(label, size)
		panel().call("close", true)
		await frames(2)
		check(not bool(main.call("hud_hidden")), "%s: o HUD volta ao fechar" % label)
		await _audit_behavior(label, house)
		await _audit_book_tabs(label)
		if size == SIZES[-1]:  # por último: o mundo volta ao começo
			await _audit_invent_day_one(label, house)
		main.queue_free()
		await frames(3)
	print("COOK V2: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _audit_pratos(label: String, size: Vector2i) -> void:
	_audit(label + " pratos vazio", size, [])
	tap_card(node("DishList"), node("Dish_carrot_snack"))
	await frames(2)
	_audit(label + " pratos com prato", size, [])
	var g: Object = panel().get("geo")
	# Lista: cartões alinhados nas mesmas duas colunas.
	var xs := {}
	for card in panel().find_children("Dish_*", "Control", true, false):
		if card.is_visible_in_tree():
			xs[snappedf(card.position.x, 0.1)] = true
	check(xs.size() == 3, "%s: cartões da lista em %d colunas" % [label, xs.size()])
	_audit_tabs(label, "Cat_*", "CatScroll")
	var area := _rect(node("DishList"))
	var full := 0
	for card in panel().find_children("Dish_*", "Control", true, false):
		if area.grow(0.5).encloses(_rect(card as Control)):
			full += 1
	check(full >= 9, "%s: só %d pratos inteiros à vista" % [label, full])
	check(node("Filter_all") != null and node("Filter_can") != null and node("Filter_tiro") != null, "%s: três filtros" % label)
	var slot_rects: Array[Rect2] = []
	for i in 4:
		slot_rects.append(_rect(node("Slot_%d" % i)))
	for i in 3:
		_near(slot_rects[i + 1].position.x - slot_rects[i].end.x, slot_rects[1].position.x - slot_rects[0].end.x, "%s: espaços da fila com o mesmo vão" % label)
		_near(slot_rects[i].position.y, slot_rects[i + 1].position.y, "%s: espaços da fila na mesma altura" % label)
	_near((slot_rects[0].position.x + slot_rects[3].end.x) / 2.0, float(size.x) / 2.0, "%s: fila centrada" % label)
	check(g != null, "geo")


func _audit_invent(label: String, size: Vector2i) -> void:
	_audit(label + " inventar vazio", size, [])
	_audit_tabs(label + " inventar", "InvType_*", "InvTypes")
	var view := node("InventView")
	view.call("set_slot", 0, "carrot")
	view.call("set_slot", 1, "potato")
	await frames(2)
	_audit(label + " inventar com prato", size, [])
	var spaces := panel().find_children("InvSlot_*", "Control", true, false)
	check(spaces.size() == 3, "%s: três espaços (papinha no dia 7)" % label)
	if spaces.size() == 3:
		var a := _rect(spaces[0] as Control)
		var b := _rect(spaces[1] as Control)
		_near(a.size.x, b.size.x, "%s: espaços iguais" % label)
		_near(a.position.y, b.position.y, "%s: espaços na mesma altura" % label)
	tap(node("InvSlot_0"))
	await frames(3)
	check(node("InvPicker") != null, "%s: janelinha abre" % label)
	_audit(label + " janelinha", size, [])
	_audit_picker(label)
	tap(node("InvPickerClose"))
	await frames(2)
	view.call("reset_choices")
	await frames(2)
	await _audit_invent_fill(label, view)


## Bolinhas de tipo grandes (56 px; na tela lógica de 360, pelo menos 50; o mesmo passo nas três telas): cinco inteiras à vista, sem encostar uma na outra.
var tab_steps := {}


func _audit_tabs(label: String, pattern: String, scroll_name: String, root_node: Control = null) -> void:
	var host: Control = root_node if root_node != null else panel()
	var clip := _rect(host.find_child(scroll_name, true, false) as Control)
	var cards: Array = host.find_children(pattern, "Control", true, false)
	cards.sort_custom(func(a: Control, b: Control) -> bool: return a.position.x < b.position.x)
	var full := 0
	for card: Control in cards:
		var disc := _rect(card.get_node("Art") as Control)
		check(card.size.x >= (55.0 if root.get_visible_rect().size.x >= 380.0 else 50.0), "%s: bolinha de %.1f px" % [label, card.size.x])
		if clip.grow(0.5).encloses(Rect2(card.global_position, Vector2(card.size.x, card.size.x))):
			full += 1
		var name_label := card.get_node("Name") as Label
		check(name_label.get_theme_font_size("font_size") >= 12, "%s: nome %s com %d px" % [label, name_label.text, name_label.get_theme_font_size("font_size")])
		check(disc.size.x > 0.0, "%s: bolinha sem arte" % label)
	check(full >= mini(5, cards.size()), "%s: só %d bolinhas inteiras" % [label, full])
	# A primeira bolinha e a seta ficam longe da madeira, com a mesma folga dos dois lados.
	var g: Object = (root_node if root_node != null else panel()).get("geo")
	var arrow_name: String = {"CatScroll": "CatArrow", "InvTypes": "InvTypeArrow", "BookTypes": "BookTypeArrow"}[scroll_name]
	var arrow_node := host.find_child(arrow_name, true, false) as Control
	var left_gap := _rect(cards[0] as Control).position.x - float(g.get("cream_l"))
	check(left_gap >= 8.0, "%s: bolinhas a %.1f px da madeira" % [label, left_gap])
	if arrow_node != null and arrow_node.visible:
		_near(float(g.get("cream_r")) - _rect(arrow_node).end.x, left_gap, "%s: seta com a mesma folga das bolinhas" % label)
	if cards.size() > 1:
		var step: float = (cards[1] as Control).position.x - (cards[0] as Control).position.x
		check(step - (cards[0] as Control).size.x >= 3.0, "%s: bolinhas encostadas (passo %.1f)" % [label, step])
		var width := str(snappedf(root.get_visible_rect().size.x, 1.0))
		if not tab_steps.has(width):
			tab_steps[width] = step
		if cards.size() >= 5:
			check(absf(float(tab_steps[width]) - step) < 0.6, "%s: passo %.1f diferente do das outras telas (%.1f)" % [label, step, tab_steps[width]])


## O Livro de receitas usa a mesma fileira.
func _audit_book_tabs(label: String) -> void:
	var book: Script = load("res://scripts/ui/recipe_book_panel.gd")
	book.call("open", "")
	await frames(4)
	var screen := main.find_child("RecipeBookScreen", true, false) as Control
	check(screen != null, "%s: livro abre" % label)
	if screen != null:
		_audit_tabs(label + " livro", "BookType_*", "BookTypes", screen)
	book.call("close_current", true)
	await frames(3)


## Começo do jogo (2 vagas na papinha, poucos tipos abertos): a mesma medida de buracos.
func _audit_invent_day_one(label: String, house: Control) -> void:
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.get("progress").owned["stove"] = true
	state.call("_mark_all_seen")
	cook.set("invent_mode", true)
	house.call("open_station_tray", "stove", "")
	await frames(4)
	var view := node("InventView")
	check(view != null, "%s: Inventar no dia 1" % label)
	if view != null:
		view.call("reset_choices")
		await frames(2)
		await _audit_invent_fill(label + " começo", view)
	panel().call("close", true)
	await frames(2)


## Borda desenhada de uma peça `cv_*` (sem a sombra/folga transparente), em coordenadas da tela.
func _core_rect(holder: Control) -> Rect2:
	var c: Array = load("res://scripts/ui/cook_v2.gd").CORE[str(holder.get_meta("piece"))]
	var k := float(holder.get_meta("k"))
	var rect := _rect(holder)
	return Rect2(rect.position + Vector2(float(c[2]), float(c[3])) * k, rect.size - Vector2(float(c[2] + c[0] - c[4]), float(c[3] + c[1] - c[5])) * k)


## Inventar sem buracos: para cada tipo aberto, vazio e com ingredientes, nenhum vão vertical entre blocos passa de 14 px.
func _audit_invent_fill(label: String, view: Control) -> void:
	var day := int(state.call("content_day"))
	for def: Dictionary in view.call("dish_types"):
		var id := str(def.id)
		if not bool(state.call("dish_type_open", id)):
			continue
		view.call("choose_type", id)
		for filled in [false, true]:
			if filled:
				view.call("set_slot", 0, "carrot")
				view.call("set_slot", 1, "carrot")
			await frames(2)
			var where := "%s %s%s (dia %d)" % [label, id, " cheio" if filled else "", day]
			var note := node("BoxNote")
			var header := _rect(note if note != null else node("InvTitle")).end.y
			var tray := _core_rect(node("InvTray"))
			var known := _core_rect(node("KnownTray"))
			var tabs_bottom := 0.0
			for text in node("InvTypes").find_children("*", "Label", true, false):
				tabs_bottom = maxf(tabs_bottom, _rect(text as Control).end.y)
			var gaps := {"bolinhas-título": _rect(node("InvTitle")).position.y - tabs_bottom, "regra-panela": tray.position.y - header, "panela-inventados": known.position.y - tray.end.y, "inventados-tábua": float(panel().get("geo").plank.position.y) + panel().global_position.y - known.end.y}
			var discs := panel().find_children("KnownDisc*", "Control", true, false)
			var first := 100000.0
			var last := 0.0
			for disc in discs:
				var rect := _core_rect(disc as Control)
				first = minf(first, rect.position.y)
				last = maxf(last, rect.end.y)
				check(known.grow(0.5).encloses(rect), "%s: bolinha fora da bandeja" % where)
			gaps["título-bolinhas"] = first - _rect(node("KnownTitle")).end.y
			gaps["bolinhas-fundo"] = known.end.y - last
			for key: String in gaps:
				check(float(gaps[key]) <= 14.0 and float(gaps[key]) >= -1.0, "%s: vão %s de %.1f px" % [where, key, float(gaps[key])])
			for i in int(view.call("slot_total")):
				var space := _rect(node("InvSlot_%d" % i))
				check(space.size.x >= 64.0 and tray.encloses(space), "%s: espaço %d pequeno ou fora da panela (%s)" % [where, i, space])
			if label.begins_with("381x"):
				print("  [%s] espaços %d × %d · panela y %d h %d · inventados y %d h %d · vãos %s" % [where, int(view.call("slot_total")), int(_rect(node("InvSlot_0")).size.x), int(tray.position.y), int(tray.size.y), int(known.position.y), int(known.size.y), gaps])
		view.call("reset_choices")
		await frames(2)


func _audit_picker(label: String) -> void:
	var scroll := node("InvPickerScroll") as CookScroll
	var bar := node("InvPickerBar")
	check(scroll != null and bar != null, "%s: janelinha tem rolagem e barra" % label)
	if scroll == null or bar == null:
		return
	var view_rect := _rect(scroll)
	var track := bar.find_child("Track", true, false) as Control
	var lane_left := _rect(track).position.x - 2.0
	var buttons_top := _rect(node("InvSelect")).position.y
	check(view_rect.end.y <= buttons_top - 4.0, "%s: a lista acaba acima dos botões (%.1f x %.1f)" % [label, view_rect.end.y, buttons_top])
	check(view_rect.end.x <= lane_left + 0.5, "%s: a lista fica à esquerda da faixa da barra" % label)
	check(_rect(track).size.x >= 9.5 and _rect(track).size.x <= 13.0, "%s: trilho fino (10 px desenhados)" % label)
	var thumb := bar.find_child("Thumb", true, false) as Control
	if thumb != null and thumb.visible:
		check(absf(_rect(thumb).size.x - 7.0) <= 1.0, "%s: pegador com 7 px" % label)
	check(bar.find_child("Up", true, false) != null and bar.find_child("Down", true, false) != null, "%s: setas da barra" % label)
	for each in scroll.content.get_children():
		var cell := each as Control
		if cell == null or not str(cell.name).begins_with("InvCell_"):
			continue
		var rect := _rect(cell)
		if rect.position.y >= view_rect.position.y and rect.end.y <= view_rect.end.y:
			check(rect.position.x >= view_rect.position.x and rect.end.x <= view_rect.end.x, "%s: célula %s dentro da lista" % [label, cell.name])
			check(rect.end.x <= lane_left, "%s: célula %s sobrepõe a barra" % [label, cell.name])
			var cell_name := cell.get_node_or_null("Name") as Label
			var pill := cell.get_node_or_null("QtyPill")
			if pill == null:
				pill = cell.get_node_or_null("OutPill")
			if cell_name != null and pill != null:
				var font := cell_name.get_theme_font("font")
				var px := cell_name.get_theme_font_size("font_size")
				var text_w := font.get_string_size(cell_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
				check(text_w <= cell_name.size.x + 0.5, "%s: nome \"%s\" cortado (%.1f > %.1f)" % [label, cell_name.text, text_w, cell_name.size.x])
				var name_text_rect := Rect2(_rect(cell_name).get_center() - Vector2(text_w, font.get_height(px)) / 2.0, Vector2(text_w, font.get_height(px)))
				check(not name_text_rect.intersects(_rect(pill as Control).grow(-1.0)), "%s: selo sobre o nome em %s" % [label, cell.name])
			var tag := cell.get_node_or_null("PotTag") as Control
			if tag != null:
				check(rect.position.y + tag.position.y >= view_rect.position.y, "%s: etiqueta Na panela cortada" % label)
				check(tag.position.x >= -0.5 and tag.position.x + tag.size.x <= cell.size.x + 0.5, "%s: etiqueta Na panela fora da célula" % label)


## Ids dos cartões na ordem em que aparecem (linha, coluna).
func _order() -> Array[String]:
	var cards: Array = panel().find_children("Dish_*", "Control", true, false)
	cards.sort_custom(func(a: Control, b: Control) -> bool: return a.position.y < b.position.y if absf(a.position.y - b.position.y) > 1.0 else a.position.x < b.position.x)
	var result: Array[String] = []
	for card: Control in cards:
		result.append(str(card.name))
	return result


func _toast_text() -> String:
	var toast := main.find_child("Toast", true, false) as Control
	if toast == null or not toast.is_visible_in_tree():
		return ""
	var text := toast.find_child("ToastText", true, false) as Label
	return text.text if text != null else ""


func _audit_behavior(label: String, house: Control) -> void:
	var database: Node = root.get_node("Database")
	var recipe: Dictionary = database.get("recipes")["carrot_snack"]
	var had: Variant = recipe.get("requirements")
	recipe["requirements"] = {"stats": {"zz_never": 99}}
	state.get("stations")["stove"].queue.clear()
	state.get("inventory").call("add", "carrot", 3)
	state.get("inventory").call("add", "potato", 3)
	cook.set("invent_mode", false)
	house.call("open_station_tray", "stove", "")
	await frames(4)
	var order := _order()
	var locked_from := order.size()
	var unlocked_after: Array[String] = []
	for i in order.size():
		if node(order[i]).find_child("LockIcon", false, false) != null:
			locked_from = mini(locked_from, i)
		elif i > locked_from:
			unlocked_after.append(order[i])
	check(order.size() > 9 and unlocked_after.is_empty() and order.find("Dish_carrot_snack") >= locked_from, "%s: os trancados vão para o fim (%s depois de um trancado)" % [label, unlocked_after])
	check(node("Dish_carrot_snack").find_child("LockIcon", true, false) != null, "%s: o trancado tem cadeado" % label)
	var can_before := 0
	var seen_missing := false
	for card_name in order:
		var badge := node(card_name).find_child("Badge", false, false)
		if badge == null or node(card_name).find_child("GrowBadge", false, false) != null:
			continue
		if bool(badge.get_meta("ok")):
			check(not seen_missing, "%s: %s (dá para fazer) depois de um que falta" % [label, card_name])
			can_before += 1
		else:
			seen_missing = true
	check(can_before > 0, "%s: há pratos que dá para fazer" % label)
	# Cozinhar não embaralha a lista.
	state.call("cook_many", "potato_puree", 1)
	state.get("inventory").call("from_dict", {})
	events.emit_signal("state_changed")
	await frames(3)
	check(_order() == order, "%s: a ordem não muda ao cozinhar" % label)
	# Aviso de info continua aparecendo com o fogão aberto.
	check(not bool(main.call("minigame_running")), "%s: fogão aberto não é minijogo" % label)
	events.emit_signal("toast_requested", "Aviso de teste")
	await frames(4)
	check(_toast_text() == "Aviso de teste", "%s: o aviso aparece com o fogão aberto (\"%s\")" % [label, _toast_text()])
	# Cozinhar junto por cima: o HUD volta e some de novo.
	state.get("stations")["stove"].queue.clear()
	state.get("inventory").call("add", "potato", 6)
	panel().call("start_together", {"name": "Teste", "output": "potato_puree", "items": ["potato"], "check": func() -> String: return "", "cook": func(_stars: int, _together: bool) -> String: return ""})
	await frames(3)
	var together: Script = load("res://scripts/ui/cook_together.gd")
	var game: Control = together.call("current")
	check(game != null and not bool(main.call("hud_hidden")), "%s: o HUD volta no Cozinhar junto" % label)
	if game != null:
		game.call("cancel")
	await frames(3)
	check(panel() != null and bool(main.call("hud_hidden")), "%s: o HUD some de novo depois do Cozinhar junto" % label)
	panel().call("close", true)
	await frames(2)
	if had == null:
		recipe.erase("requirements")
	else:
		recipe["requirements"] = had
