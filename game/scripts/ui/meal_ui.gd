class_name MealUi
extends RefCounted
## Telas da comida do Tiro, de dia e de noite (regra única em `docs/plans/alimentacao/README.md`): o potinho do HUD
## (`MealDay`: sol e lua), a folha "Hoje", a pergunta "Ele já comeu" e os avisos. Toda a regra mora no GameState
## (`meal_*`, `store_meal`); aqui só se lê e se desenha.

const DISC := 30.0
const HUD_DISC := 24.0  # discos do potinho no canto do retrato do HUD

## Estados de uma metade do dia: done (✓) · stored (na tigela) · open (aberta e sem ✓) · soon (ainda não começou) · closed (passou).
const STATE_NOTES := {"soon": "%dh", "closed": "Passou"}

## Rótulo do atalho que guarda a comida na tigela (folha Hoje e Boa noite do dia 1).
const BOWL_TEXT := "Guardar na tigela"


static func _periods() -> Array:
	return Database.meals.periods.keys()


## "sun" ou "moon": nome do ícone vetorial de cada metade.
static func period_icon(period: String) -> String:
	return "sun" if _periods().find(period) <= 0 else "moon"


## Dia do Tiro absoluto de hoje (o mesmo número de `week.stored[].day`).
static func _today_absolute() -> int:
	return GameState.week.started_day + int(GameState.meal_info().day) - 1


## Estado de uma metade do dia hoje.
static func period_state(period: String) -> String:
	var info := GameState.meal_info()
	var record: Dictionary = info.done.get(period, {})
	if bool(record.get("on_time", false)):
		return "done"
	for stored: Dictionary in GameState.stored_meals():
		if str(stored.period) == period and int(stored.day) == _today_absolute():
			return "stored"
	if str(info.period) == period:
		return "open"
	var order := _periods()
	if order.find(period) > order.find(str(info.period)):
		return "soon"
	return "closed"


## Há refeição pedindo agora (metade aberta, sem ✓ e a patinha ainda precisa dela)? Devolve a metade ou "".
static func asking_period() -> String:
	if GameState.dog.sleeping or GameState.walking() or not GameState.food_clock_on():  # o relógio já existe durante a aula
		return ""
	var info := GameState.meal_info()
	var period := str(info.period)
	if info.arrival and int(info.on_time) >= int(info.needed):
		return ""
	if period == "" or period_state(period) != "open":
		return ""
	return period


## Com a metade aberta já ✓, o que ele diz ao ser tocado ("Barriga cheia!"); vazio nos outros casos.
static func fed_text() -> String:
	if not GameState.food_lesson_done() or GameState.dog.sleeping or GameState.walking():
		return ""
	var period := str(GameState.meal_info().period)
	if period == "" or period_state(period) != "done":
		return ""
	return str(Database.week_routine.text.get("fed_" + period, ""))


static func period_name(period: String) -> String:
	return str(Database.meals.periods.get(period, {}).get("name", ""))


## "Comidinha do dia" / "Comidinha da noite" (com a primeira letra maiúscula).
static func meal_title(period: String) -> String:
	var meal := str(Database.meals.periods.get(period, {}).get("meal", ""))
	return meal.substr(0, 1).to_upper() + meal.substr(1)


static func hours_text(period: String) -> String:
	var w := GameState.meal_window(period)
	return "%dh–%dh" % [w.x, w.y]


## "a noite" · "amanhã de dia" · "amanhã à noite": para onde vai a comida guardada ("Guardar para ...").
static func target_phrase(target: Dictionary) -> String:
	if target.is_empty():
		return ""
	var tomorrow := int(target.get("week_day", 0)) > int(GameState.meal_info().day)
	var night := str(target.period) == str(_periods()[1])
	if not tomorrow:
		return "a noite" if night else "o dia"
	return "amanhã à noite" if night else "amanhã de dia"


## Quando uma refeição guardada será comida: "hoje à noite", "amanhã de dia"...
static func stored_when(entry: Dictionary) -> String:
	var tomorrow := int(entry.day) > _today_absolute()
	var night := str(entry.period) == str(_periods()[1])
	if tomorrow:
		return "amanhã à noite" if night else "amanhã de dia"
	return "hoje à noite" if night else "hoje de dia"


## Texto curto do estado da metade, para o cartão da folha Hoje.
static func state_text(period: String, state: String) -> String:
	match state:
		"done":
			var item := str(GameState.meal_info().done.get(period, {}).get("item", ""))
			var name := Database.item_name(item) if Database.items.has(item) or item.begins_with(DishRules.PREFIX) else "Comeu"
			return name
		"stored":
			return "Na tigela"
		"open":
			var info := GameState.meal_info()
			if info.arrival and int(info.on_time) >= int(info.needed):
				return "Hoje uma basta"
			return "Com fome!"
		"soon":
			return "Mais tarde"
	return str(STATE_NOTES.closed)


# --- Disco do sol e da lua --------------------------------------------------------------------

## Disco de uma metade: sol ou lua dentro de um círculo, com o selo do estado (✓ verde ou reloginho mel).
## `pulse` faz o disco com fome pulsar (parado em Menos animação).
static func period_disc(period: String, state: String, px: float = DISC, pulse: bool = false) -> Control:
	var disc := Control.new()
	disc.name = "Disc_" + period
	disc.custom_minimum_size = Vector2(px, px)
	disc.size = Vector2(px, px)
	disc.pivot_offset = Vector2(px, px) / 2.0
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disc.size_flags_vertical = Control.SIZE_SHRINK_CENTER  # redondo: nunca estica para a altura da pílula
	disc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	disc.set_meta("state", state)
	var fill := Palette.CARD
	var ink := Palette.WOOD_INK
	var alpha := 1.0
	match state:
		"open":
			fill = Palette.GO
			ink = Color.WHITE
		"soon":
			alpha = 0.6
		"closed":
			alpha = 0.38
	var back := Panel.new()
	back.name = "Back"
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = Palette.GO_EDGE if state == "open" else Color("c9935f")
	style.set_border_width_all(2)
	style.set_corner_radius_all(int(px))
	back.add_theme_stylebox_override("panel", style)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	disc.add_child(back)
	var glyph_px := int(round(px * 0.6))
	var glyph := UiKit.ctl(period_icon(period), glyph_px, ink)
	glyph.name = "Glyph"
	glyph.set_anchors_preset(Control.PRESET_CENTER)
	glyph.offset_left = -glyph_px / 2.0
	glyph.offset_right = glyph_px / 2.0
	glyph.offset_top = -glyph_px / 2.0
	glyph.offset_bottom = glyph_px / 2.0
	disc.add_child(glyph)
	if state in ["done", "stored"]:
		var seal_px := roundf(px * 0.5)
		var seal := Panel.new()
		seal.name = "Seal"
		var seal_style := StyleBoxFlat.new()
		seal_style.bg_color = Palette.GO if state == "done" else Palette.HONEY
		seal_style.border_color = Color.WHITE if state == "done" else Palette.HONEY_EDGE
		seal_style.set_border_width_all(1)
		seal_style.set_corner_radius_all(int(seal_px))
		seal.add_theme_stylebox_override("panel", seal_style)
		seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		seal.position = Vector2(px - seal_px + 3.0, px - seal_px + 3.0)
		seal.size = Vector2(seal_px, seal_px)
		var mark_px := int(round(seal_px * 0.66))
		var mark := UiKit.ctl("check" if state == "done" else "clock", mark_px, Color.WHITE if state == "done" else Palette.WOOD_INK)
		mark.position = Vector2((seal_px - mark_px) / 2.0, (seal_px - mark_px) / 2.0)
		seal.add_child(mark)
		disc.add_child(seal)
	disc.modulate.a = alpha
	if pulse and state == "open" and not Motion.reduced:
		var tween := disc.create_tween().set_loops()
		tween.tween_property(disc, "scale", Vector2.ONE * 1.12, 0.6).set_trans(Tween.TRANS_SINE)
		tween.tween_property(disc, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_SINE)
	return disc


# --- Potinho do HUD ------------------------------------------------------------------------------

## Potinho do dia, junto ao avatar: só os dois discos (sol e lua), pequenos, no canto de baixo à direita do retrato,
## sem pílula de fundo, para a carinha do Tiro aparecer inteira. Tocar abre a folha Hoje (alvo 56×44).
static func day_button() -> Button:
	var button := _corner_button("MealDay")
	# A lua fica no outro canto do retrato: botão filho (o HUD posiciona com `place_day`), mesmo toque.
	button.add_child(_corner_button("MealDayMoon"))
	# O tempo passa sem mudar o estado do jogo: o potinho se confere sozinho de vez em quando.
	var timer := Timer.new()
	timer.name = "Tick"
	timer.wait_time = 5.0
	timer.autostart = true
	timer.timeout.connect(func() -> void: sync_day(button))
	button.add_child(timer)
	return button


## Um cantinho tocável de 44×44 com um disco no meio (o sol no MealDay, a lua no MealDayMoon).
static func _corner_button(node_name: String) -> Button:
	var button := BagUi.plain_button(open_today)
	button.name = node_name
	button.custom_minimum_size = Vector2(44, 44)
	button.size = Vector2(44, 44)
	button.focus_mode = Control.FOCUS_NONE
	var row := CenterContainer.new()
	row.name = "Discs"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.add_child(row)
	Motion.press(button)
	return button


## Põe o sol com o centro em `sun` e a lua com o centro em `moon` (coordenadas do pai do MealDay).
static func place_day(button: Button, sun: Vector2, moon: Vector2) -> void:
	button.position = sun - button.size / 2.0
	var moon_button := button.get_node_or_null("MealDayMoon") as Control
	if moon_button != null:
		moon_button.position = moon - sun + button.size / 2.0 - moon_button.size / 2.0


## Atualiza os dois discos (chamado pelo HUD a cada refresh). Só refaz quando o desenho muda.
static func sync_day(button: Button) -> void:
	var row := button.get_node_or_null("Discs") as Control
	var moon_button := button.get_node_or_null("MealDayMoon") as Control
	if row == null or not GameState.food_clock_on():
		return
	var asking := asking_period()
	var states: Array[String] = []
	for period: String in _periods():
		var state := period_state(period)
		if state == "open" and asking != period:
			state = "soon"  # a metade aberta que a patinha não pede (dia da chegada já completo) fica calma
		states.append(state)
	var signature := "|".join(states) + ("~" if Motion.reduced else "")
	if str(button.get_meta("sig", "")) == signature:
		return
	button.set_meta("sig", signature)
	var rows: Array[Control] = [row, moon_button.get_node("Discs") as Control if moon_button != null else row]
	for target: Control in rows:
		for child in target.get_children():
			target.remove_child(child)
			child.queue_free()
	var order := _periods()
	for i in order.size():
		rows[mini(i, 1)].add_child(period_disc(str(order[i]), states[i], HUD_DISC, true))
	button.set_meta("state", "asking" if asking != "" else "calm")
	button.tooltip_text = ""


## A patinha deste dia acabou de sair COM O JOGO ABERTO? Devolve {day, arrival, from_bowl, hour, minute} para o cartão
## "Dia completo!", ou vazio. Vazio também durante a aula da comida (ela mostra a própria patinha) e para a patinha que se
## completou com o jogo fechado ou em segundo plano (a tigela comeu à 16h e o jogador abriu o app às 17h): essas o Bom dia
## conta. A diferença é a hora do ✓ que fechou o dia: ao vivo ela é de agora (a tigela come no tique de 1 s depois da virada).
static func live_paw(day: int) -> Dictionary:
	if not GameState.food_lesson_done() or GameState.food_lesson_running() or LessonGuide.is_active():
		return {}
	var record: Dictionary = GameState.week.day_record(day)
	var latest := {}
	var latest_period := ""
	for period: String in _periods():
		var entry: Dictionary = record.get(period, {})
		if bool(entry.get("on_time", false)) and (latest.is_empty() or float(entry.get("at", 0.0)) >= float(latest.at)):
			latest = entry
			latest_period = period
	if latest.is_empty() or str(latest.get("item", "")) == "lesson" or absf(GameState.week_now() - float(latest.at)) > 10.0:
		return {}
	var from_bowl := bool(latest.get("stored", false))
	return {"day": day, "arrival": GameState.is_arrival_day(day), "from_bowl": from_bowl, "period": latest_period,
		"hour": GameState.meal_window(latest_period).x if from_bowl else 0, "minute": 0}


## Aviso do ✓ ao vivo quando a outra metade ainda falta: "Comidinha do dia ✓ · A da noite é a partir das 16h" ou
## "Comidinha da noite ✓ · Amanhã cedo tem mais". Vazio: não foi ao vivo (tigela), a patinha saiu (o cartão "Dia completo!"
## cuida), a aula da comida está rodando (ela tem as falas) ou o relógio ainda não existe. Chamar depois do registro do dia.
static func counted_notice(period: String) -> String:
	if not GameState.food_lesson_done() or GameState.food_lesson_running() or LessonGuide.is_active():
		return ""
	var day := int(GameState.meal_info().day)
	var record: Dictionary = GameState.week.day_record(day)
	var entry: Dictionary = record.get(period, {})
	if not bool(entry.get("on_time", false)) or bool(entry.get("stored", false)) or bool(record.get("paw", false)):
		return ""
	return "%s feita" % meal_title(period)


static func open_today() -> void:
	GameState.note_screen_opened("meal_today")  # a lição do potinho termina no primeiro toque nele
	FramePanel.open({"name": "TodayScreen", "title": "Hoje", "content": today_panel(), "right": _header_actions()})


# --- Folha Hoje -----------------------------------------------------------------------------------

const SUN_COLOR := Color("f2bf4a")
const MOON_COLOR := Color("8c9fd4")
const SLOT_H := 96.0

## Folha "Hoje": dia do Tiro, a linha do dia (6h a 16h a 6h) com o marcador da hora, os dois cartões (dia e noite), a ação
## do momento (Dar comida / Dia completo), a regra da patinha, a cartela e a comida na tigela.
static func today_panel() -> Control:
	var panel := ProjectUi.wood_sheet(SheetBuilder.LiveBox.new(func(box: VBoxContainer) -> void:
		box.name = "TodayPanel"
		box.add_theme_constant_override("separation", 8)
		var info := GameState.meal_info()
		var asking := asking_period()
		var clock := GameState.food_clock_on()
		if clock:
			_timeline_card(box, asking, info)
		else:
			box.add_child(_day_head(info))
		var cards := UiKit.hbox(10)
		cards.name = "TodayCards"
		box.add_child(cards)
		for period: String in _periods():
			cards.add_child(_slot_card(period, asking))
		_action_area(box, info, asking)
		var stored_list := GameState.stored_meals()
		for stored: Dictionary in stored_list:
			_stored_card(box, stored)
		# Com o dia completo ou com algo já na tigela a tela não tem espaço: o "deixar pronto" fica para depois.
		if stored_list.is_empty() and not bool(info.get("paw", false)):
			_store_row(box)
		var paw_box := StepCardUi.inner_card(box, "PawCardBox", Vector4i(4, 10, 4, 8))
		paw_box.add_theme_constant_override("separation", 6)
		var rule_row := UiKit.hbox(8)
		rule_row.name = "PawRuleRow"
		rule_row.alignment = BoxContainer.ALIGNMENT_CENTER
		rule_row.add_child(_equation(info))
		paw_box.add_child(rule_row)
		var cartela := PawCard.build("PawCard", false, false, false)
		var repeated := cartela.get_node_or_null("PawDone")  # o "Dia completo!" já está na faixa de cima
		if repeated != null:
			cartela.remove_child(repeated)
			repeated.free()
		paw_box.add_child(cartela)
		_paw_goal(paw_box)
	))
	panel.set_meta("sheet_actions", _header_actions)
	return panel


## O "?" de madeira ao lado do X da folha: abre a revisão da regra.
static func _header_actions() -> Array[Control]:
	var help := StepCardUi.help_button(MealReview.open)
	help.name = "MealHelp"
	return [help]


## "Dia 4" no meio, com o sol e a lua ao lado: de relance, em que dia do Tiro estamos.
static func _day_head(info: Dictionary) -> Control:
	var row := UiKit.hbox(8)
	row.name = "TodayHead"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	var chip := StepCardUi.wood_chip(null, "Dia %d" % int(info.day), "", Callable(), "TodayDay")
	row.add_child(chip)
	if GameState.food_clock_on():
		var now := StepCardUi.wood(_now_text(), 14, Color(Palette.WOOD_INK, 0.85))
		now.name = "TodayNow"
		now.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		now.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(now)
	return row


## "Agora 12h00 · noite em 4 h": a hora e quanto falta para a outra metade começar (só com a atual já alimentada).
static func _now_text() -> String:
	var text := "Agora %dh%02d" % [GameState.week_hour(), GameState.week_minute()]
	var next := GameState.next_meal_in()
	if not next.is_empty() and not bool(next.open) and int(next.seconds) > 0:
		text += " · %s em %s" % [period_name_short(str(next.period)), PawCard._span(int(next.seconds))]
	return text


## "dia" ou "noite" (a metade, sem o "De").
static func period_name_short(period: String) -> String:
	return "dia" if _periods().find(period) <= 0 else "noite"


## Horas decimais do relógio da semana (0..24).
static func _hour_now() -> float:
	return float(GameState.week_hour()) + float(GameState.week_minute()) / 60.0


## Fração (0..1) da linha do dia onde está o marcador: metade do sol primeiro, depois a da lua.
static func day_fraction() -> float:
	var order := _periods()
	var sun: Vector2i = GameState.meal_window(str(order[0]))
	var span_sun := float(posmod(sun.y - sun.x, 24))
	var span_moon := 24.0 - span_sun
	var offset := fposmod(_hour_now() - float(sun.x), 24.0)
	if span_sun <= 0.0:
		return 0.0
	if offset < span_sun:
		return 0.5 * offset / span_sun
	return 0.5 + 0.5 * (offset - span_sun) / maxf(span_moon, 1.0)


## Segundos que faltam para a janela da metade fechar (0 quando não é a atual).
static func seconds_left(period: String) -> int:
	if str(GameState.meal_info().period) != period:
		return 0
	var end := float(GameState.meal_window(period).y)
	return int(fposmod(end - _hour_now(), 24.0) * 3600.0)


## "faltam 1 h 20 min" quando a janela fecha em menos de 3 h; vazio senão.
static func closing_text(period: String) -> String:
	var left := seconds_left(period)
	if left <= 0 or left > 3 * 3600:
		return ""
	return "faltam " + PawCard._span(left)


## A linha do dia: uma régua metade sol, metade lua, com o marcador da hora de agora e as horas embaixo.
static func _timeline_card(parent: Control, asking: String, info: Dictionary) -> void:
	var card := StepCardUi.inner_card(parent, "DayTimeline", Vector4i(14, 10, 14, 8))
	card.add_theme_constant_override("separation", 4)
	card.add_child(_day_head(info))
	var bar := Control.new()
	bar.name = "TimelineBar"
	bar.custom_minimum_size = Vector2(0, 30)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(bar)
	var order := _periods()
	for i in order.size():
		var period := str(order[i])
		var state := period_state(period)
		var half := Panel.new()
		half.name = "Half_" + period
		var style := StyleBoxFlat.new()
		style.bg_color = SUN_COLOR if i == 0 else MOON_COLOR
		style.border_color = Color("8a6240")
		style.set_border_width_all(2)
		style.corner_radius_top_left = 15 if i == 0 else 0
		style.corner_radius_bottom_left = 15 if i == 0 else 0
		style.corner_radius_top_right = 15 if i == 1 else 0
		style.corner_radius_bottom_right = 15 if i == 1 else 0
		half.add_theme_stylebox_override("panel", style)
		half.mouse_filter = Control.MOUSE_FILTER_IGNORE
		half.anchor_left = 0.0 if i == 0 else 0.5
		half.anchor_right = 0.5 if i == 0 else 1.0
		half.anchor_top = 0.0
		half.anchor_bottom = 1.0
		half.modulate.a = 1.0 if state in ["done", "stored", "open"] else 0.5
		bar.add_child(half)
		var glyph := UiKit.ctl(period_icon(period), 18, Color.WHITE if i == 1 else Color("7a4e12"))
		glyph.name = "Glyph_" + period
		glyph.position = Vector2(10, 6)
		half.add_child(glyph)
		if state in ["done", "stored"]:
			var mark := UiKit.ctl("check" if state == "done" else "clock", 18, Color.WHITE)
			mark.name = "Mark_" + period
			mark.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
			mark.offset_left = -28.0
			mark.offset_right = -10.0
			mark.offset_top = -9.0
			mark.offset_bottom = 9.0
			half.add_child(mark)
	var marker := Panel.new()
	marker.name = "NowMarker"
	var marker_style := StyleBoxFlat.new()
	marker_style.bg_color = Color.WHITE
	marker_style.border_color = Palette.WOOD_INK
	marker_style.set_border_width_all(2)
	marker_style.set_corner_radius_all(4)
	marker.add_theme_stylebox_override("panel", marker_style)
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fraction := day_fraction()
	marker.anchor_left = fraction
	marker.anchor_right = fraction
	marker.anchor_top = 0.0
	marker.anchor_bottom = 1.0
	marker.offset_left = -4.0
	marker.offset_right = 4.0
	marker.offset_top = -3.0
	marker.offset_bottom = 3.0
	bar.add_child(marker)
	var hours := UiKit.hbox(0)
	hours.name = "TimelineHours"
	var marks: Array[String] = [str(GameState.meal_window(str(order[0])).x), str(GameState.meal_window(str(order[1])).x), str(GameState.meal_window(str(order[1])).y)]
	var aligns: Array[HorizontalAlignment] = [HORIZONTAL_ALIGNMENT_LEFT, HORIZONTAL_ALIGNMENT_CENTER, HORIZONTAL_ALIGNMENT_RIGHT]
	for i in 3:
		var label := StepCardUi.wood("%sh" % marks[i], 13, Color(Palette.WOOD_INK, 0.85))
		label.name = "Hour_%d" % i
		label.horizontal_alignment = aligns[i]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hours.add_child(label)
	card.add_child(hours)
	card.set_meta("asking", asking)


## Cartão de uma metade: nome com o ícone do sol/lua, o prato (ou a tigela) e o estado em poucas palavras, com a janela.
static func _slot_card(period: String, asking: String) -> Control:
	var state := period_state(period)
	var tone := state
	if state == "open" and asking != period:
		tone = "soon"
	var card := MissionUi.card("card", Vector4i(6, 6, 6, 6), "Slot_" + period, 10, SLOT_H)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.set_meta("state", state)
	var column := UiKit.vbox(4)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	MissionUi.body(card).add_child(column)
	var head := UiKit.hbox(6)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(UiKit.ctl(period_icon(period), 20, Color("c98a1a") if period_icon(period) == "sun" else Color("5f74b4")))
	var title := StepCardUi.wood(period_name(period), 17)
	title.name = "SlotName"
	head.add_child(title)
	column.add_child(head)
	# O prato do dia (ou a tigela vazia, apagada quando ainda não é a hora).
	var item := ""
	if state == "done":
		item = str(GameState.meal_info().done.get(period, {}).get("item", ""))
	elif state == "stored":
		for stored: Dictionary in GameState.stored_meals():
			if str(stored.period) == period and int(stored.day) == _today_absolute():
				item = str(stored.item)
	var texture := _dish_texture(item) if item != "" else Database.item_icon("dog_food")
	var plate := UiKit.icon(texture, 30)
	plate.name = "SlotDish"
	plate.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if item == "":
		plate.modulate.a = 0.9 if tone == "open" else 0.4
	column.add_child(plate)
	var line := UiKit.hbox(4)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	var ink := Palette.GO_INK if state in ["done", "open"] and tone != "soon" else Palette.WOOD_INK
	if state == "done":
		var check := UiKit.ctl("check", 16, Palette.GO_INK)
		check.name = "SlotCheck"
		check.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(check)
	var note := StepCardUi.wood(state_text(period, state), 14, ink)
	note.name = "SlotState"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL  # com autowrap, sem largura própria o texto vira uma coluna de letras
	note.custom_minimum_size.x = 60.0
	line.add_child(note)
	column.add_child(line)
	if state == "open" and tone == "open" and not Motion.reduced:
		var tween := note.create_tween().set_loops()
		tween.tween_property(note, "modulate:a", 0.55, 0.7).set_trans(Tween.TRANS_SINE)
		tween.tween_property(note, "modulate:a", 1.0, 0.7).set_trans(Tween.TRANS_SINE)
	var when := when_text(period, state)
	var sub := StepCardUi.wood(when if when != "" else " ", 13, Color(Palette.WOOD_INK, 0.8))
	sub.name = "SlotWhen"
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.custom_minimum_size.y = 18.0
	column.add_child(sub)
	return card


## Ícone do prato (registra o prato do motor antes de pedir a imagem); a papinha quando o item não existe mais.
static func _dish_texture(item: String) -> Texture2D:
	Database.ensure_dish(item)
	var texture := Database.item_icon(item) if item != "" else null
	if texture == null:
		texture = Database.item_icon("puppy_mash")
	return texture


## A janela da metade em poucas palavras: "até 16h" · "faltam 1 h" · "a partir das 16h" · "ele come às 16h".
static func when_text(period: String, state: String) -> String:
	var window := GameState.meal_window(period)
	match state:
		"open":
			var closing := closing_text(period)
			return closing if closing != "" else "até %dh" % window.y
		"soon":
			return "a partir das %dh" % window.x
		"stored":
			return "ele come às %dh" % window.x
	return ""


## A ação do momento: Dar comida (verde, único) quando uma metade está pedindo; "Dia completo" com a patinha; senão, a
## próxima comidinha com a hora.
static func _action_area(parent: Control, info: Dictionary, asking: String) -> void:
	if asking != "" and GameState.food_lesson_done():
		var give := ProjectUi.green("Dar comida", give_food, Database.item_icon("dog_food"))
		give.name = "GiveFood"
		parent.add_child(give)
		return
	if bool(info.paw):
		var done := StepCardUi.inner_card(parent, "DayDone", Vector4i(12, 8, 12, 8))
		var line := UiKit.hbox(8)
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		var paw := UiKit.icon(UiKit.ui_icon("find_paw"), 30)
		paw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		line.add_child(paw)
		var text := StepCardUi.wood("Dia da chegada! +1 patinha" if bool(info.arrival) else "Dia completo! +1 patinha", 17, Palette.GO_INK)
		text.name = "DayDoneText"
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(text)
		done.add_child(line)
		return


## Dar comida: fecha a folha, vai para a tela do Tiro e abre a guia de comida (como o balão da comidinha).
static func give_food() -> void:
	Events.sheet_close_requested.emit()
	var tree := Engine.get_main_loop() as SceneTree
	var main := tree.root.find_child("Main", true, false)
	if main == null:
		return
	main.call("show_screen", &"pet")
	for node in main.find_children("*", "Control", true, false):
		if node.has_method("open_food_menu"):
			node.call_deferred("open_food_menu")
			return


## "Faltam 2 para Dentinhos" e o link para o painel de crescimento, no pé da cartela.
static func _paw_goal(parent: Control) -> void:
	var info := GameState.growth_info()
	var next_name := str(info.get("next", {}).get("name", ""))
	var paws := GameState.paw_stamps().filter(func(entry: Dictionary) -> bool: return entry.kind == "paw" or entry.kind == "bonus").size()
	var left := PawCard.need() - paws
	var text := ""
	if next_name != "":
		text = "Faltam %d para %s" % [left, next_name] if left > 0 else "Patinhas completas para %s!" % next_name
	var row := UiKit.hbox(8)
	row.name = "PawGoalRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	if text != "":
		var goal := StepCardUi.wood(text, 14, Palette.GO_INK if left <= 0 else Palette.WOOD_INK)
		goal.name = "PawGoal"
		goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		goal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		goal.custom_minimum_size.x = 90.0
		row.add_child(goal)
	var link := WelcomeSheet._button("Ver crescimento", false, 124.0, "GrowthLink", func() -> void:
		Events.sheet_close_requested.emit()
		GrowthUi.open())
	row.add_child(link)
	parent.add_child(row)


## A conta, desenhada: sol + lua = patinha. Os discos mostram o que já está feito hoje.
static func _equation(info: Dictionary) -> Control:
	return equation_row(info, "", "PawEquation", 28.0)


## A conta com um rótulo opcional na frente ("Amanhã"): com `info` vazio nada está feito (discos e patinha apagados).
static func equation_row(info: Dictionary, label: String = "", node_name: String = "PawEquation", disc_px: float = 34.0) -> Control:
	var row := UiKit.hbox(6)
	row.name = node_name
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	if label != "":
		row.add_child(StepCardUi.wood(label, 16))
	var order := _periods()
	for i in order.size():
		var period := str(order[i])
		var state := period_state(period) if not info.is_empty() else "soon"
		row.add_child(period_disc(period, "done" if state == "done" else "soon", disc_px))
		if i == 0:
			row.add_child(StepCardUi.wood("+", 20))
	row.add_child(StepCardUi.wood("=", 20))
	var paw := UiKit.icon(UiKit.ui_icon("find_paw"), int(disc_px) + 2)
	paw.name = "EquationPaw"
	paw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	paw.modulate = Color.WHITE if bool(info.get("paw", false)) else Color(1, 1, 1, 0.55)
	row.add_child(paw)
	return row


## A comida guardada na tigela: prato, nome, quando ele come e "Pegar de volta".
static func _stored_card(parent: Control, stored: Dictionary) -> void:
	var card := StepCardUi.inner_card(parent, "StoredCard", Vector4i(12, 10, 12, 10))
	var line := UiKit.hbox(10)
	var bowl := UiKit.icon(preload("res://assets/sprites/ui/home/bowl_stored.png"), 44)  # a reserva: tigela coberta
	bowl.name = "StoredBowl"
	bowl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(bowl)
	var dish := UiKit.icon(_dish_texture(str(stored.item)), 36)
	dish.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dish.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(dish)
	var text := UiKit.vbox(0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var label := StepCardUi.wood(Database.item_name(str(stored.item)), 16)
	label.name = "StoredLabel"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(label)
	line.add_child(text)
	var cancel := WelcomeSheet._button("Pegar de volta", false, 118.0, "CancelStored", func() -> void:
		var error := GameState.cancel_stored_meal(str(stored.period))
		if error != "": Events.toast_requested.emit(error))
	line.add_child(cancel)
	card.add_child(line)


## Deixar pronto direto da folha Hoje: só quando a metade atual já foi alimentada e a tigela tem lugar. Um botão por refeição.
static func _store_row(parent: Control) -> void:
	if not GameState.food_lesson_done() or GameState.week.stored.size() >= int(Database.meals.get("stored_slots", 2)):
		return
	var items: Array[String] = []
	for id: String in GameState.meal_items_owned():
		if GameState.store_meal_error(id) == "":
			items.append(id)
	if items.is_empty():
		return
	var card := StepCardUi.inner_card(parent, "StoreCard", Vector4i(12, 10, 12, 10))
	var target := GameState.meal_next_target()
	var phrase := target_phrase(target)
	var title := StepCardUi.wood(("Deixar pronto para " + phrase) if phrase != "" else BOWL_TEXT, 15)
	title.name = "StoreTitle"
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(title)
	var buttons := HFlowContainer.new()
	buttons.add_theme_constant_override("h_separation", 6)
	buttons.add_theme_constant_override("v_separation", 6)
	for id: String in items.slice(0, 2):
		var button := WelcomeSheet._button(Database.item_name(id), false, maxf(112.0, 7.0 * Database.item_name(id).length() + 52.0), "StoreNow_" + id, func() -> void:
			var error := GameState.store_meal(id)
			if error != "": Events.toast_requested.emit(error))
		button.icon = Database.item_icon(id)
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 18)
		button.add_theme_font_size_override("font_size", 14)
		buttons.add_child(button)
	card.add_child(buttons)


static func offer_trick(offer: Dictionary, serve: Callable) -> void:
	var root := GameState.get_tree().root
	var host := root.get_node_or_null("Main")
	TrickLesson.offer_meal(host if host != null else root, offer, serve)


# --- Ele já comeu -----------------------------------------------------------------------------------

## Quando a refeição arrastada não contaria (a metade já tem ✓) mas dá para guardar: Guardar na tigela ou Dar assim mesmo.
static func store_choice(item_id: String, give_now: Callable) -> void:
	var target := GameState.meal_next_target()
	var phrase := target_phrase(target)
	var content := ProjectUi.wood_sheet(SheetBuilder.LiveBox.new(func(box: VBoxContainer) -> void:
		box.name = "StoreChoice"
		box.add_theme_constant_override("separation", 8)
		var plate := UiKit.icon(Database.item_icon(item_id), 64)
		plate.name = "StoreItem"
		plate.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(plate)
		var store := ProjectUi.green("Guardar para " + phrase, func() -> void:
			var error := GameState.store_meal(item_id)
			Events.sheet_close_requested.emit()
			Events.toast_requested.emit(error if error != "" else "Pronto! Ele come %s." % stored_when(target)))
		store.name = "StoreMeal"
		box.add_child(store)
		var now := WelcomeSheet._button("Dar assim mesmo", false, 300.0, "GiveNow", func() -> void:
			Events.sheet_close_requested.emit()
			give_now.call())
		now.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(now)
	))
	Events.sheet_requested.emit("Ele já comeu", content)
