extends RefCounted
## Medidas comuns das capturas das lojas v2 (banca, encomendas, loja de animais). Devolve a lista de falhas em texto.
## Regras: nada fora da tela nem sob o HUD/abas, texto >= 12 px (nomes >= 14, exceto o nome dos cartões de 3 colunas, >= 12), sem texto cortado, alvos de toque >= 44 px,
## no máximo UM botão verde, tábua fixa centrada e simétrica.

const NAMES_14 := ["AnimalName", "CapacityLabel", "OrderName", "Name", "SellSummary", "Title"]
const GREEN := ["BuyItem", "SellSelected", "DeliverOrder"]


static func measure(root: Window, tag: String, body_name: String) -> Array[String]:
	var fails: Array[String] = []
	var body := root.find_child(body_name, true, false) as Control
	if body == null or not body.is_visible_in_tree():
		fails.append("[%s] sem %s visível" % [tag, body_name])
		return fails
	var screen := root.get_visible_rect().size
	var rect := body.get_global_rect()
	if rect.position.y < 100.0 - 0.5:
		fails.append("[%s] corpo sob o HUD (topo %.1f)" % [tag, rect.position.y])
	if rect.end.y > screen.y - 100.0 + 0.5:
		fails.append("[%s] corpo sob as abas (base %.1f)" % [tag, rect.end.y])
	if rect.position.x < 0.0 or rect.end.x > screen.x:
		fails.append("[%s] corpo fora da tela %s" % [tag, rect])
	# Simetria do conteúdo: a folga lateral do corpo (12 px) faz as duas bordas do conteúdo ficarem à mesma distância da tela.
	if absf(rect.position.x + 12.0 - (screen.x - rect.end.x)) > 3.0:
		fails.append("[%s] conteúdo assimétrico (%.1f x %.1f)" % [tag, rect.position.x + 12.0, screen.x - rect.end.x])
	var greens := 0
	for node in body.find_children("*", "", true, false):
		var item := node as CanvasItem
		if item == null or not item.is_visible_in_tree():
			continue
		if node is Label:
			_label(node as Label, tag, fails)
		if node is Button:
			var button := node as Button
			var size := button.get_global_rect().size
			if size.x < 43.5 or size.y < 43.5:
				fails.append("[%s] alvo menor que 44: %s %s" % [tag, button.name, size])
			if str(button.name) in GREEN and not bool(button.get_meta("locked", false)):
				greens += 1
		if node is TextureRect and (node as TextureRect).texture != null:
			var picture := node as TextureRect
			var native := picture.texture.get_size()
			if native.x > 0.0 and native.x <= 64.0 and picture.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and picture.stretch_mode != TextureRect.STRETCH_SCALE:
				var shown := minf(picture.size.x / native.x, picture.size.y / native.y)
				if shown >= 1.0 and absf(shown - roundf(shown)) > 0.01 and str(picture.name) != "Figure":
					fails.append("[%s] pixel em escala não inteira em %s (%.2f)" % [tag, picture.name, shown])
	if greens > 1:
		fails.append("[%s] %d botões verdes" % [tag, greens])
	for plank_name in ["SellPanel", "OrderDetail", "AnimalBoard", "BuyPanel"]:
		var plank := body.find_child(plank_name, true, false) as Control
		if plank != null and plank.is_visible_in_tree():
			var plank_rect := plank.get_global_rect()
			if absf(plank_rect.get_center().x - screen.x / 2.0) > 3.0:
				fails.append("[%s] %s não centralizada (%.1f x %.1f)" % [tag, plank_name, plank_rect.get_center().x, screen.x / 2.0])
			if plank_rect.end.y > rect.end.y + 0.5:
				fails.append("[%s] %s passa da base do corpo" % [tag, plank_name])
	_respiro(root, tag, body, fails)
	return fails


## Medidas de respiro: cartões a >= 12 px das bordas internas do creme, tábua a >= 14 px do creme nos lados e >= 12 embaixo, tudo dentro da
## tábua a >= 10 px da borda dela e números dentro dos cartões a >= 6 px da borda do cartão. `scope` = corpo ou painel.
static func _respiro(root: Window, tag: String, scope: Node, fails: Array[String]) -> void:
	var cream := cream_rect(root)
	if cream.size.x <= 0.0:
		return
	for node in scope.find_children("*", "Button", true, false):
		var button := node as Button
		if not button.is_visible_in_tree() or not _is_card(str(button.name)):
			continue
		var face := button.get_node_or_null("Face") as Control
		if face == null:
			continue
		var box := face.get_global_rect()
		var lane := _lane_of(button)
		if lane != null and not lane.get_global_rect().intersects(box):
			continue  # fora da janela de rolagem
		if box.position.x - cream.position.x < 12.0 - 0.5 or cream.end.x - box.end.x < 12.0 - 0.5:
			fails.append("[%s] cartão %s a menos de 12 px da borda do creme (%.1f / %.1f)" % [tag, button.name, box.position.x - cream.position.x, cream.end.x - box.end.x])
		for label_name: String in ["Price", "Have", "DailyLeft", "Amount", "RewardValue", "Status"]:
			var label := face.find_child(label_name, true, false) as Control
			if label != null and label.is_visible_in_tree() and label is Label and label.get_parent() == face:
				_inside(tag, str(button.name) + "/" + label_name, _text_rect(label as Label), box, 6.0, fails)
		var coin := face.find_child("Coin", true, false) as Control
		if coin != null and coin.is_visible_in_tree() and coin.get_parent() == face:
			_inside(tag, str(button.name) + "/Coin", coin.get_global_rect(), box, 6.0, fails)
	for plank_name in ["SellPanel", "OrderDetail", "AnimalBoard", "BuyPanel"]:
		var plank := scope.find_child(plank_name, true, false) as Control
		if plank == null or not plank.is_visible_in_tree():
			continue
		var plank_rect := plank.get_global_rect()
		if plank_rect.position.x - cream.position.x < 14.0 - 0.5 or cream.end.x - plank_rect.end.x < 14.0 - 0.5:
			fails.append("[%s] %s a menos de 14 px do creme (%.1f / %.1f)" % [tag, plank_name, plank_rect.position.x - cream.position.x, cream.end.x - plank_rect.end.x])
		if cream.end.y - plank_rect.end.y < 12.0 - 0.5:
			fails.append("[%s] %s a menos de 12 px da base do creme (%.1f)" % [tag, plank_name, cream.end.y - plank_rect.end.y])
		_plank_content(tag, plank_name, plank, fails)
		for lane_node in scope.find_children("*Scroll", "Control", true, false):
			var scroll := lane_node as Control
			if scroll.is_visible_in_tree() and scroll.get_global_rect().end.y > plank_rect.position.y - 4.0 + 0.5 and scroll.get_global_rect().position.y < plank_rect.position.y:
				fails.append("[%s] a lista %s encosta na tábua (%.1f px)" % [tag, scroll.name, plank_rect.position.y - scroll.get_global_rect().end.y])


## Tudo o que está dentro da tábua (filhos diretos; botões pelo desenho `Face`) a >= 10 px da borda dela.
static func _plank_content(tag: String, plank_name: String, plank: Control, fails: Array[String]) -> void:
	var plank_rect := plank.get_global_rect()
	for child in plank.get_children():
		var item := child as Control
		if item == null or not item.visible or str(item.name) == "Panel":
			continue
		var rect := item.get_global_rect()
		var face := item.get_node_or_null("Face") as Control
		if face != null:
			rect = face.get_global_rect()
		if item is Label:
			rect = _text_rect(item as Label)
		_inside(tag, plank_name + "/" + str(item.name), rect, plank_rect, 10.0, fails)


static func _inside(tag: String, what: String, rect: Rect2, outer: Rect2, margin: float, fails: Array[String]) -> void:
	var left := rect.position.x - outer.position.x
	var right := outer.end.x - rect.end.x
	var top := rect.position.y - outer.position.y
	var bottom := outer.end.y - rect.end.y
	if minf(minf(left, right), minf(top, bottom)) < margin - 0.5:
		fails.append("[%s] %s a menos de %.0f px da borda (esq %.1f dir %.1f cima %.1f baixo %.1f)" % [tag, what, margin, left, right, top, bottom])


## Retângulo do texto (não da caixa) de um rótulo de uma linha: largura medida e altura = o tamanho da fonte, centrado na vertical.
static func _text_rect(label: Label) -> Rect2:
	var rect := label.get_global_rect()
	var font := label.get_theme_font("font")
	var px := float(label.get_theme_font_size("font_size"))
	var width := minf(font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px)).x, rect.size.x)
	var y := rect.position.y + (rect.size.y - px) / 2.0
	match label.horizontal_alignment:
		HORIZONTAL_ALIGNMENT_RIGHT:
			return Rect2(rect.end.x - width, y, width, px)
		HORIZONTAL_ALIGNMENT_CENTER:
			return Rect2(rect.position.x + (rect.size.x - width) / 2.0, y, width, px)
	return Rect2(Vector2(rect.position.x, y), Vector2(width, px))


static func _is_card(node_name: String) -> bool:
	return node_name.begins_with("Sell_") or node_name.begins_with("Buy_") or node_name.begins_with("Order_") or node_name.begins_with("AnimalCard_")


static func _lane_of(node: Node) -> Control:
	var current := node.get_parent()
	while current != null:
		if current is CookScroll:
			return current as Control
		current = current.get_parent()
	return null


## Retângulo do miolo creme da casca v2 em coordenadas globais.
static func cream_rect(root: Window) -> Rect2:
	var main := root.find_child("Main", true, false) as Control
	if main == null:
		return Rect2()
	var g := CookV2.shell_geo(main, true)
	return Rect2(main.get_global_rect().position + Vector2(g.cream_l, g.cream_top), Vector2(g.cream_r - g.cream_l, g.cream_bot - g.cream_top))


static func _label(label: Label, tag: String, fails: Array[String]) -> void:
	if label.text == "" or label.get_global_rect().size.x < 2.0:
		return
	var font := label.get_theme_font("font")
	var size := label.get_theme_font_size("font_size")
	var minimum := 14 if str(label.name) in NAMES_14 else 12
	if size < minimum:
		fails.append("[%s] fonte %d < %d em %s: %s" % [tag, size, minimum, label.name, label.text])
	var rect := label.get_global_rect()
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF and label.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING:
		var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		if width > rect.size.x + 0.5:
			fails.append("[%s] %s passa da caixa (%.1f > %.1f): %s" % [tag, label.name, width, rect.size.x, label.text])
	else:
		if label.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING and label.get_visible_line_count() < label.get_line_count():
			fails.append("[%s] %s cortado (%d linhas): %s" % [tag, label.name, label.get_line_count(), label.text])
