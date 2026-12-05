extends RefCounted
## Medidas comuns das capturas das lojas v2 (banca, encomendas, loja de animais). Devolve a lista de falhas em texto.
## Regras: nada fora da tela nem sob o HUD/abas, texto >= 12 px (nomes >= 14), sem texto cortado, alvos de toque >= 44 px,
## no máximo UM botão verde, tábua fixa centrada e simétrica.

const NAMES_14 := ["Caption", "AnimalName", "CapacityLabel", "OrderName", "Name", "SellSummary", "Title"]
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
	return fails


static func _label(label: Label, tag: String, fails: Array[String]) -> void:
	if label.text == "" or label.get_global_rect().size.x < 2.0:
		return
	var font := label.get_theme_font("font")
	var size := label.get_theme_font_size("font_size")
	var minimum := 14 if str(label.name) in NAMES_14 else 12
	if size < minimum:
		fails.append("[%s] fonte %d < %d em %s: %s" % [tag, size, minimum, label.name, label.text])
	var rect := label.get_global_rect()
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		if width > rect.size.x + 0.5:
			fails.append("[%s] %s passa da caixa (%.1f > %.1f): %s" % [tag, label.name, width, rect.size.x, label.text])
	else:
		if label.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING and label.get_visible_line_count() < label.get_line_count():
			fails.append("[%s] %s cortado (%d linhas): %s" % [tag, label.name, label.get_line_count(), label.text])
