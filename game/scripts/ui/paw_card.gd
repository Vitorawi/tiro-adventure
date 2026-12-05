class_name PawCard
extends RefCounted
## Cartela de patinhas (F02B): seis espaços como cartão de carimbo. Cada dia bem alimentado carimba o prato que ele comeu;
## o primeiro é o "Dia da chegada"; os espaços que faltam ficam tracejados (dia sem patinha não ocupa espaço). Aparece na folha Hoje e na linha das patinhas
## do painel Crescer. Só consulta o `GameState` (`paw_stamps`, `next_meal_in`).

const CELL := Vector2(48, 58)
const NEED := 6


## Quantas patinhas o Dentinhos pede (padrão 6; lido do requisito `well_fed_day` da fase seguinte).
static func need() -> int:
	for row: Dictionary in GameState.growth_info().requirements:
		if str(row.get("counter", "")) == "well_fed_day":
			return maxi(1, int(row.need))
	return NEED


## Cartela inteira: título com n/m, grade de carimbos, "Dia completo!" e a linha da próxima comidinha.
## `compact` estreita os espaços (cartão de comemoração, onde a cartela é a única coisa e o título já diz "Dia completo!").
static func build(node_name: String = "PawCard", animate: bool = false, compact: bool = false, with_next: bool = true) -> Control:
	var box := UiKit.vbox(4)
	box.name = node_name
	# Só as patinhas ganhas ocupam espaço (da esquerda para a direita): dia sem patinha não aparece, sem castigo.
	var stamps := GameState.paw_stamps().filter(func(entry: Dictionary) -> bool: return entry.kind == "paw" or entry.kind == "bonus")
	var paws := stamps.size()
	var total := need()
	var head := UiKit.hbox(8)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := StepCardUi.wood("Patinhas", 18)
	title.name = "PawTitle"
	head.add_child(title)
	head.add_child(StepCardUi.wood_chip(UiKit.ui_icon("find_paw"), "%d/%d" % [mini(paws, total), total], "have" if paws >= total else "", Callable(), "PawCount"))
	box.add_child(head)
	var grid := HFlowContainer.new()
	grid.name = "PawGrid"
	grid.alignment = FlowContainer.ALIGNMENT_CENTER
	grid.add_theme_constant_override("h_separation", 2 if compact else 0)
	grid.add_theme_constant_override("v_separation", 3)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(grid)
	var count := maxi(total, stamps.size())
	var newest := -1
	var today_info := GameState.meal_info()
	for i in count:
		var entry: Dictionary = stamps[i] if i < stamps.size() else {}
		var cell := _cell(entry, i, compact, entry.is_empty() and i == stamps.size() and not bool(today_info.paw) and not compact)
		grid.add_child(cell)
		if not entry.is_empty() and entry.kind == "paw":
			newest = i
	var today := GameState.meal_info()
	var done_today: bool = bool(today.paw) and newest >= 0 and int(stamps[newest].day) == int(today.day)
	if done_today and not compact:
		var note := StepCardUi.wood("Dia da chegada!" if bool(stamps[newest].arrival) else "Dia completo!", 15, Palette.GO_INK)
		note.name = "PawDone"
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(note)
	if done_today and animate and newest >= 0:
		Motion.pop_in(grid.get_child(newest))  # o carimbo novo salta
	var next := next_text() if with_next else ""
	if next != "":
		var line := StepCardUi.wood(next, 15, Color(Palette.WOOD_INK, 0.8))
		line.name = "PawNext"
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(line)
	return box


## Um espaço: carimbo (prato + patinha), carimbo dourado (Extra) ou vazio tracejado (o de hoje pulsa de leve). Legenda
## pequena do tipo: Chegada, Aula, Extra ou Hoje; as outras ficam sem legenda.
static func _cell(entry: Dictionary, index: int, compact: bool = false, is_today: bool = false) -> Control:
	var state := str(entry.get("kind", "empty"))
	var column := UiKit.vbox(0)
	column.name = "PawSlot_%d" % index
	column.set_meta("state", state)
	column.custom_minimum_size.x = CELL.x - (6.0 if compact else 0.0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var slot := PanelContainer.new()
	slot.name = "Stamp"
	slot.custom_minimum_size = Vector2(CELL.x - (10.0 if compact else 4.0), CELL.y - 16.0)
	slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(10)
	style.set_border_width_all(2)
	match state:
		"paw":
			style.bg_color = Palette.HONEY_SOFT
			style.border_color = Palette.HONEY_EDGE
		"bonus":  # patinha extra do Ensopado Dourado: carimbo dourado
			style.bg_color = Palette.HONEY
			style.border_color = Palette.HONEY_INK
		"missed":
			style.bg_color = Color(Palette.WOOD_INSET, 0.35)
			style.border_color = Color(0, 0, 0, 0)
		_:
			style.bg_color = Color(Palette.WOOD_INSET, 0.45)
			style.border_color = Color(0, 0, 0, 0)
	slot.add_theme_stylebox_override("panel", style)
	if state == "paw" or state == "bonus":
		var inner := UiKit.vbox(0)
		inner.alignment = BoxContainer.ALIGNMENT_CENTER
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var dish := UiKit.icon(_stamp_texture(str(entry.get("item", ""))), 26)
		dish.name = "StampDish"
		dish.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		dish.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		inner.add_child(dish)
		var paw := UiKit.icon(UiKit.ui_icon("find_paw"), 14)
		paw.name = "StampPaw"
		paw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		paw.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		inner.add_child(paw)
		slot.add_child(inner)
	else:
		var color := Color(Palette.WOOD_INK, 0.55 if (state == "missed" or is_today) else 0.3)
		slot.draw.connect(func() -> void: _dashed(slot, color))
		if is_today and not Motion.reduced:
			var tween := slot.create_tween().set_loops()
			tween.tween_property(slot, "modulate:a", 0.55, 0.7).set_trans(Tween.TRANS_SINE)
			tween.tween_property(slot, "modulate:a", 1.0, 0.7).set_trans(Tween.TRANS_SINE)
	column.add_child(slot)
	var label_text := " "
	if bool(entry.get("arrival", false)):
		label_text = "Chegada"
	elif state == "bonus":
		label_text = "Extra"
	elif state == "paw" and _is_lesson(int(entry.get("day", 0))):
		label_text = "Aula"
	elif is_today:
		label_text = "Hoje"
	var caption := StepCardUi.wood(label_text, 12, Color(Palette.WOOD_INK, 0.85))
	caption.name = "Caption"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(caption)
	return column


## Ícone do prato do carimbo: registra o prato do motor antes de pedir a imagem; sem imagem, a papinha (nunca casa vazia).
static func _stamp_texture(item: String) -> Texture2D:
	if item != "":
		Database.ensure_dish(item)
	var texture := Database.item_icon(item) if item != "" else null
	if texture == null:
		texture = Database.item_icon("puppy_mash")
	return texture


## O dia ganhou a patinha pela aula da comida (a refeição do dia foi a da lição)?
static func _is_lesson(day: int) -> bool:
	var record: Dictionary = GameState.week.day_record(day)
	for period: String in Database.meals.periods:
		var entry: Dictionary = record.get(period, {})
		if bool(entry.get("on_time", false)) and (bool(entry.get("lesson", false)) or str(entry.get("item", "")) == "lesson"):
			return true
	return false


## Contorno tracejado do espaço vazio (o StyleBoxFlat não tem tracejado).
static func _dashed(slot: Control, color: Color) -> void:
	var rect := Rect2(Vector2(2, 2), slot.size - Vector2(4, 4))
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y), rect.position]
	for i in 4:
		slot.draw_dashed_line(corners[i], corners[i + 1], color, 2.0, 5.0)


static func _span(seconds: int) -> String:
	var minutes := ceili(float(seconds) / 60.0)
	var hours := minutes / 60
	minutes = minutes % 60
	if hours > 0:
		return "%d h" % hours if minutes == 0 else "%d h %d min" % [hours, minutes]
	return "%d min" % maxi(1, minutes)


## "Hora da comidinha do dia!", "A da noite é a partir das 16h" ou "Amanhã cedo tem mais" (vazio antes da aula da comida: o relógio ainda não existe).
static func next_text() -> String:
	if not GameState.food_clock_on():
		return ""
	var next := GameState.next_meal_in()
	if next.is_empty():
		return ""
	var period := str(next.period)
	if bool(next.open):
		return "Hora da %s!" % str(Database.meals.periods[period].meal)
	if period == str(Database.meals.periods.keys()[1]):
		return "A da noite: %dh" % GameState.meal_window(period).x
	return "Amanhã cedo"
