extends RefCounted
## Estados de conhecimento e medidas do almanaque dos peixes, usados pelo teste e pelas capturas.
## Não referencia classes que dependem de autoload por tipo.


static func know(state: Node, id: String, level: int, cm: float = 0.0, count: int = 1, giants: int = 0) -> void:
	var fishing: RefCounted = state.get("fishing")
	fishing.known.erase(id)
	fishing.records.erase(id)
	if level <= 0:
		return
	fishing.known[id] = level
	if level >= 2:
		fishing.records[id] = {"best_cm": cm, "best_class": "large", "count": count, "gigantes": giants,
				"perfects": 1 if level >= 3 else 0, "first_at": 1.0}


static func legend(state: Node, id: String, level: int) -> void:
	var fishing: RefCounted = state.get("fishing")
	fishing.legends.erase(id)
	if level > 0:
		fishing.legends[id] = {"count": 1 if level >= 2 else 0, "best_at": 1.0 if level >= 2 else 0.0, "day": 1}


## O que sai torto numa tela do almanaque: fora da tela, texto cortado, alvo pequeno, blocos sobrepostos.
static func problems(almanac: Node, screen: Vector2) -> Array[String]:
	var out: Array[String] = []
	var root_node: Control = almanac.find_child("AlmanacRoot", true, false)
	var page: Control = null
	for child in almanac.find_child("Leaf", true, false).get_children():
		if child is Control:
			page = child
	for node in root_node.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree():
			continue
		var rect := control.get_global_rect()
		if control is Label:
			var label := control as Label
			var box: Vector2 = label.get_meta("box", label.size)
			var minimum := label.get_minimum_size()
			if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
				if minimum.x > box.x + 1.0:
					out.append("texto largo '%s' (%.0f > %.0f)" % [label.text, minimum.x, box.x])
			elif minimum.y > box.y + 2.0:
				out.append("texto alto '%s' (%.0f > %.0f)" % [label.text, minimum.y, box.y])
			if label.theme.default_font_size < 12:
				out.append("texto pequeno '%s'" % label.text)
			if str(label.name) == "Caption" and str(control.get_parent().name).begins_with("AlmanacCard_") and label.theme.default_font_size < 14:
				out.append("nome pequeno '%s'" % label.text)
			if rect.position.x < -0.5 or rect.end.x > screen.x + 0.5 or rect.end.y > screen.y + 0.5:
				out.append("texto fora da tela '%s' %s" % [label.text, rect])
		if control.has_meta("on_tap"):
			if rect.size.x < 43.5 or rect.size.y < 43.5:
				out.append("alvo pequeno %s %s" % [control.name, rect.size])
			if rect.position.x < -0.5 or rect.end.x > screen.x + 8.0 or rect.end.y > screen.y + 0.5:
				out.append("alvo fora da tela %s %s" % [control.name, rect])
	if page == null:
		return out
	if str(page.name).begins_with("AlmanacPage_"):
		var order := ["Take_bait", "CallCard", "FightCard", "AlmanacRuler", "AlmanacNote"]
		var previous: Control = null
		for block_name: String in order:
			var block: Control = page.find_child(block_name, false, false)
			if block == null:
				out.append("bloco ausente " + block_name)
				continue
			if previous != null and block.position.y < previous.position.y + previous.size.y - 1.0:
				out.append("%s encosta em %s" % [block_name, previous.name])
			if block.position.y + block.size.y > screen.y - 58.0:
				out.append("%s passa do papel" % block_name)
			previous = block
		var names := ["FishName", "Nick", "PawRow"]
		for i in names.size():
			for j in range(i + 1, names.size()):
				var a: Control = page.find_child(names[i], false, false)
				var b: Control = page.find_child(names[j], false, false)
				if a is Label and b != null and _ink(a).intersects(_ink(b)):
					out.append("%s sobre %s" % [names[i], names[j]])
	else:
		var cards: Array = []
		for child in page.get_children():
			if str(child.name).begins_with("AlmanacCard_"):
				cards.append(child)
		for i in cards.size():
			for j in range(i + 1, cards.size()):
				if (cards[i] as Control).get_rect().intersects((cards[j] as Control).get_rect()):
					out.append("cartões sobrepostos %s %s" % [cards[i].name, cards[j].name])
			for tab in almanac.find_child("Tabs", true, false).get_children():
				if (cards[i] as Control).get_global_rect().intersects((tab as Control).get_global_rect()):
					out.append("cartão sob o marcador %s %s" % [cards[i].name, tab.name])
	return out


## Retângulo ocupado pelo desenho: num rótulo centrado, só a largura do texto.
static func _ink(control: Control) -> Rect2:
	var rect := control.get_global_rect()
	if control is Label:
		var label := control as Label
		var width := label.theme.default_font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.theme.default_font_size).x
		return Rect2(rect.position.x + (rect.size.x - width) / 2.0, rect.position.y + 5.0, width, maxf(1.0, rect.size.y - 10.0))
	return rect
