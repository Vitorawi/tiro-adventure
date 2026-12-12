extends RefCounted
## Níveis do Passear junto na interface: medalhão (bronze 1-3, prata 4-6, ouro 7-9, estrela no 10), painel "Níveis — <caminho>"
## (escada dos 10 níveis, prêmio da primeira vez, o que muda, recorde e combo) e a faixa de início do passeio.
## Só monta; as regras e os números moram em `leash.json` e no `GameState` (`leash_level*`). Sem `class_name`: carregue com preload.

const BRONZE := Color("c98a52")
const SILVER := Color("c4ccd6")
const GOLD := Color("f2c14e")
const STAR := Color("ffd84a")
const INK := Color("5a3a1e")
const ROW_H := 58.0


## Faixa de cor do nível: 0 bronze, 1 prata, 2 ouro, 3 estrela (nível 10).
static func band(level: int) -> int:
	var edges: Array = Database.leash.get("texts", {}).get("level_bands", [1, 4, 7, 10])
	var result := 0
	for n in edges.size():
		if level >= int(edges[n]):
			result = n
	return result


static func band_color(level: int) -> Color:
	return [BRONZE, SILVER, GOLD, STAR][band(level)]


## Medalhão: disco com o número (a estrela de 5 pontas no nível 10). `px` = diâmetro desenhado; o controle tem pelo menos 44 de lado.
## Com `on_tap` vira botão (toque no disco).
static func medal(level: int, px: float, node_name: String = "LevelMedal", on_tap: Callable = Callable()) -> Control:
	var side := maxf(px, 44.0) if on_tap.is_valid() else px
	var node := Control.new()
	node.name = node_name
	node.custom_minimum_size = Vector2(side, side)
	node.size = Vector2(side, side)
	node.set_meta("level", level)
	node.set_meta("band", band(level))
	node.mouse_filter = Control.MOUSE_FILTER_STOP if on_tap.is_valid() else Control.MOUSE_FILTER_IGNORE
	node.draw.connect(func() -> void: _draw_medal(node, level, px))
	if on_tap.is_valid():
		node.gui_input.connect(func(event: InputEvent) -> void:
			var click := event as InputEventMouseButton
			var touch := event as InputEventScreenTouch
			if (click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT) or (touch != null and touch.pressed):
				node.accept_event()
				Motion.bounce(node)
				on_tap.call())
	return node


static func _draw_medal(node: Control, level: int, px: float, at_center: Vector2 = Vector2(-1.0, -1.0)) -> void:
	var center := node.size * 0.5 if at_center.x < 0.0 else at_center
	var r := px * 0.5
	var color := band_color(level)
	if band(level) == 3:
		# Estrela: pontas atrás do disco.
		var points := PackedVector2Array()
		for n in 10:
			var angle := -PI * 0.5 + TAU * float(n) / 10.0
			points.append(center + Vector2(cos(angle), sin(angle)) * (r * (1.18 if n % 2 == 0 else 0.84)))
		node.draw_colored_polygon(points, INK)
		var inner := PackedVector2Array()
		for p: Vector2 in points:
			inner.append(center + (p - center) * 0.88)
		node.draw_colored_polygon(inner, color)
	else:
		node.draw_circle(center, r, INK)
		node.draw_circle(center, r - px * 0.07, color)
		node.draw_arc(center, r - px * 0.2, 0.0, TAU, 24, color.lightened(0.35), maxf(1.0, px * 0.05), true)
	var font: Font = HomeUi.theme(18).default_font
	var size_px := int(px * (0.42 if level >= 10 else 0.5))
	var text := str(level)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var at := Vector2(center.x - width * 0.5, center.y + size_px * 0.36)
	node.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 4, Color(1, 1, 1, 0.85))
	node.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, INK)


# --- O que muda em cada nível (tirado da tabela do leash.json) -------------------------------------------------------

## Ids do que muda ao chegar no nível `n` (comparado com o anterior): scare, hard_chain, hard, warn, powers e sempre speed.
static func changes(n: int) -> Array[String]:
	var table: Array = Database.leash.get("game", {}).get("levels", [])
	var result: Array[String] = []
	if n < 2 or n > table.size():
		return result
	var now: Dictionary = table[n - 1]
	var before: Dictionary = table[n - 2]
	if int(now.get("extra_scares", 0)) > int(before.get("extra_scares", 0)):
		result.append("scare")
	if bool(now.get("hard_chain", false)) and not bool(before.get("hard_chain", false)):
		result.append("hard_chain")
	if int(now.get("max_difficulty", 0)) > int(before.get("max_difficulty", 0)):
		result.append("hard")
	if float(now.get("warn_delta", 0.0)) < float(before.get("warn_delta", 0.0)):
		result.append("warn")
	if int(now.get("powers_max", 0)) < int(before.get("powers_max", 0)) or float(now.get("power_chance", 0.0)) < float(before.get("power_chance", 0.0)):
		result.append("powers")
	result.append("speed")
	return result


## A novidade principal do nível (para a faixa de início): "Mais rápido!", "Agora com +1 susto!"...
static func news(n: int) -> String:
	var texts: Dictionary = Database.leash.get("texts", {})
	var ids := changes(n)
	for id: String in texts.get("level_news_order", []):
		if id in ids:
			return str(texts.get("level_news", {}).get(id, ""))
	return ""


## Tem novidade diferente de "mais rápido"? (a faixa de início só fala disso quando há)
static func has_news(n: int) -> bool:
	return changes(n).size() > 1


static func change_line(n: int) -> String:
	var texts: Dictionary = Database.leash.get("texts", {}).get("level_change", {})
	var parts: Array[String] = []
	var ids := changes(n)
	for id: String in ids:
		if id == "speed" and ids.size() > 1:
			continue  # "Mais rápido" vale para todo nível: só aparece quando é a única mudança
		parts.append(str(texts.get(id, "")))
	return " · ".join(parts)


# --- Painel -----------------------------------------------------------------------------------------------------------

static func open_panel(route: String) -> void:
	Events.sheet_requested.emit(str(Database.leash.get("texts", {}).get("level_panel_title", "Níveis")), panel(route))


## Conteúdo do painel (um VBox marcado `frame_card`: a `Sheet` abre pela `PurchaseCard`, que rola se não couber).
static func panel(route: String) -> Control:
	var texts: Dictionary = Database.leash.get("texts", {})
	var current := GameState.leash_level(route)
	var max_level := int(Database.leash.get("game", {}).get("level_rewards", {}).get("max", 10))
	var box := VBoxContainer.new()
	box.name = "LevelsPanel"
	box.add_theme_constant_override("separation", 6)
	box.set_meta("frame_card", true)
	var route_name := StepCardUi.wood(str(Database.walks.walks[route].name), 18, Palette.WOOD_INK)
	route_name.name = "LevelRoute"
	route_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(route_name)
	var rule := StepCardUi.wood(str(texts.get("level_rule", "")), 13, Palette.WOOD_INK)
	rule.name = "LevelRule"
	rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rule.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(rule)
	var record: Dictionary = GameState.park.leash_record.get(route, {})
	var stats := UiKit.flow(6)
	stats.name = "LevelStats"
	stats.alignment = FlowContainer.ALIGNMENT_CENTER
	var record_text := str(texts.get("level_record", "Recorde %d")) % int(record.get("score", 0))
	stats.add_child(FrameCard.pill(record_text, UiKit.ui_icon("find_paw"), "gold", "LevelRecord"))
	var combo_text := str(texts.get("level_combo", "Melhor combo ×%d")) % int(record.get("combo", 0))
	stats.add_child(FrameCard.pill(combo_text, null, "neutral", "LevelCombo"))
	box.add_child(stats)
	for n in range(max_level, 0, -1):
		box.add_child(_row(route, n, current))
	var tail := Control.new()
	tail.custom_minimum_size.y = 4.0
	tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(tail)
	return box


static func _row(route: String, n: int, current: int) -> Control:
	var texts: Dictionary = Database.leash.get("texts", {})
	var state := "done" if n < current else ("current" if n == current else "next")
	var card := FrameCard.card("Level_%d" % n, state == "current", 8.0, 6.0)
	card.set_meta("state", state)
	card.custom_minimum_size.y = ROW_H
	if state == "next":
		card.modulate = Color(1, 1, 1, 0.62)
	var row := UiKit.hbox(8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	row.add_child(medal(n, 38.0, "LevelMedal_%d" % n))
	var column := UiKit.vbox(2)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(column)
	var head := UiKit.flow(4)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(head)
	var title := str(texts.get("level_banner", "Nível %d")) % n
	if n == 1:
		title += " · " + str(texts.get("level_start", "Começo"))
	elif n >= int(Database.leash.get("game", {}).get("level_rewards", {}).get("max", 10)):
		title += " · " + str(texts.get("level_master", "Mestre"))
	var title_label := StepCardUi.wood(title, 15, Palette.WOOD_INK)
	title_label.name = "LevelTitle_%d" % n
	head.add_child(title_label)
	if n >= 2:
		var gift := GameState.leash_level_gift(route, n)
		head.add_child(StepCardUi.wood_chip(UiKit.ui_icon("coin"), "+%d" % int(gift.coins), "gold"))
		for item_id: String in gift.get("items", {}):
			head.add_child(StepCardUi.wood_chip(Database.item_icon(item_id), "×1", ""))
	var second := UiKit.hbox(6)
	second.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(second)
	if n >= 2:
		var line := StepCardUi.wood(change_line(n), 12, Palette.WOOD_INK)
		line.name = "LevelChange_%d" % n
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.custom_minimum_size.x = 60.0
		second.add_child(line)
	# Direita: check nos feitos; no atual, as patinhas do melhor resultado do nível.
	if state == "done":
		var check := UiKit.icon(FrameCard.check_icon(), 22)
		check.name = "LevelDone_%d" % n
		check.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(check)
	elif state == "current":
		var best := int(GameState.park.leash_best.get(route, 0))
		var paws := UiKit.hbox(0)
		paws.name = "LevelPaws"
		paws.set_meta("paws", best)
		paws.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for i in 3:
			var paw := UiKit.icon(CourageUi.paw_texture(i < best), 18)
			paw.modulate = Color(1, 1, 1, 1.0 if i < best else 0.7)
			paws.add_child(paw)
		second.add_child(paws)
	return card
