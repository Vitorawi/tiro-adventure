class_name HelpUi
extends RefCounted
## Tela "Como fazer" no visual "madeira ilustrada", limpa e com o texto SEMPRE inteiro, no mesmo padrão das Missões:
## moldura de madeira com a placa do título e o X (como no detalhe de item, `ItemUi`) e, dentro, UMA coluna que rola:
## um cartão de papel compacto no topo (`HelpCard`: quadradinho com o ícone, nome, pílula n/m e, embaixo, o detalhe) e,
## abaixo, seções com título pequeno marrom (`HelpSection_<nome>` → `PanelTitle` + um cartão de papel `HelpRow_<i>` por
## linha: quadradinho, nome `RowName`, texto `RowText`, pílula `RowPill` à direita e, embaixo à direita, o botão Ir ou
## o ✓ `HelpDone`). Nada é cortado: as alturas vêm do texto quebrado de verdade e a folha cresce até a altura do conteúdo
## (entre o HUD e a base da tela); só passando disso a coluna rola. O único botão verde é o primeiro passo pendente.
## Só monta; as decisões (o que falta, para onde ir) continuam em `TaskHelp.describe`. Nós preservados: `HelpGo`,
## `ItemSource`, `FoodGuideAction`, `GrowthCare_<id>`, `HelpBack`, `HelpTitle`, `HelpCard`, `HelpName`, `HelpPill`,
## `HelpDetail`, `HelpSection_<nome>`, `HelpRow_<i>`, `HelpDone`, `HelpBoard`. As peças `_plate`, `_text_w`, `_measure`,
## `_label` e `_divider` são usadas por outras telas.

const SIDE := ItemUi.SIDE
const IN_L := 28.0  # moldura "map_frame" (a de madeira sem placa): da borda ao creme
const IN_R := 26.0
const HEAD_TOP := 46.0  # topo da moldura até a linha do cabeçalho: botões de 40 a 10 px das bordas do creme
const HEAD_H := 44.0
const TOP := 102.0  # fim do cabeçalho + 14 px
const BOTTOM := 39.0  # base do creme (21) + 18 px
const PAD := 16.0  # respiro do conteúdo até a borda interna da madeira, dos dois lados
const BTN := Vector2(96, 44)  # Ir: 96 de largura, 44 de alvo (39 desenhados)
const BODY_FONT := "res://assets/fonts/font_body.tres"
const GAP := ItemUi.GAP
const TAIL := ItemUi.TAIL
const PANEL_SIDE := ItemUi.PANEL_SIDE
const GUTTER := ItemUi.GUTTER
const SCROLL_TAKE := 12.0  # com rolagem, a coluna perde 12 px: 14 de folga entre o cartão e a barra
const SCROLL_INTO_PAD := 10.0  # e a barra entra 10 px no respiro, ficando a 8 px da madeira
const PLATE := ItemUi.PLATE
const DIVIDER := 2.0
const LINE_COLOR := Color("e2c08f")
const CARD_PAD := Vector4i(14, 14, 14, 14)
const ROW_GAP := 10
const TILE_HEAD := 44.0
const TILE := 44.0
const ACROSS := 12.0
const NAME_PX := 18
const TITLE_PX := 16
const TEXT_PX := 15
const SECTION_PX := 13
const DETAIL_PX := 15


# --- Medidas --------------------------------------------------------------------------------

static func _font(px: int) -> Font:
	return HomeUi.theme(px).default_font

static var _measure_cache: Dictionary = {}
static var _fit_cache: Dictionary = {}


static func _text_w(text: String, px: int) -> float:
	return _font(px).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## Label no estilo da madeira (fonte `px`, quebra por palavra, sem espaço extra entre linhas). `_label` completa.
static func _plain_label(text: String, px: int, width: float) -> Label:
	var label := StationWood.text(text, px)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	label.add_theme_constant_override("line_spacing", 0)
	label.custom_minimum_size = Vector2(width, 0.0)
	label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return label


## Linhas e altura de um texto quebrado em `width` (no máximo `cap` linhas), medidos num Label de verdade: a altura da
## linha muda com os glifos (a seta "→" e os acentos vêm de outra fonte e deixam a linha mais alta).
static func _measure(text: String, px: int, width: float, cap: int) -> Dictionary:
	if text == "":
		return {"lines": 0, "height": 0.0}
	var key := "%s|%d|%d|%d" % [text, px, int(width * 10.0), cap]
	if _measure_cache.has(key):
		return _measure_cache[key]
	var probe := _plain_label(text, px, width)
	probe.visible = false
	(Engine.get_main_loop() as SceneTree).root.add_child(probe)  # o tema só vale dentro da árvore
	probe.size = Vector2(width, 0.0)
	var lines := clampi(probe.get_line_count(), 1, cap)
	var height := 0.0
	for i in lines:
		height += float(probe.get_line_height(i))
	probe.free()
	var result := {"lines": lines, "height": height}
	_measure_cache[key] = result
	return result


## Label marrom de corpo (esquerda, quebra por palavra) com a altura EXATA do texto inteiro em `width`: nunca corta.
static func _words(text: String, px: int, width: float, node_name: String = "", reading: bool = false, color: Color = Palette.WOOD_INK) -> Label:
	var label := MissionUi.text(text, px, color, 0, HORIZONTAL_ALIGNMENT_LEFT)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_style_reading(label, reading)
	label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.custom_minimum_size = Vector2(width, _fit(text, px, width, reading))
	if node_name != "":
		label.name = node_name
	return label


## Texto de leitura (explicações longas): fonte do corpo (Nunito) e entrelinha +2; o resto fica na fonte da madeira.
static func _style_reading(label: Label, reading: bool) -> void:
	if reading:
		label.add_theme_font_override("font", load(BODY_FONT) as Font)
		label.add_theme_constant_override("line_spacing", 2)
	else:
		label.add_theme_constant_override("line_spacing", 0)


## Altura do texto quebrado em `width` (medida num Label igual ao que vai para a tela).
static func _fit(text: String, px: int, width: float, reading: bool = false) -> float:
	if text == "":
		return 0.0
	var key := "%s|%d|%d|%s" % [text, px, int(width * 10.0), reading]
	if _fit_cache.has(key):
		return _fit_cache[key]
	var probe := MissionUi.text(text, px, Palette.WOOD_INK, 0, HORIZONTAL_ALIGNMENT_LEFT)
	probe.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	probe.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_style_reading(probe, reading)
	probe.custom_minimum_size = Vector2(width, 0.0)
	probe.visible = false
	(Engine.get_main_loop() as SceneTree).root.add_child(probe)
	probe.size = Vector2(width, 0.0)
	var height := 0.0
	for i in maxi(1, probe.get_line_count()):
		height += float(probe.get_line_height(i))
	probe.free()
	_fit_cache[key] = height
	return height


# --- Entrada --------------------------------------------------------------------------------

## `history` = etapas anteriores, para o botão de voltar.
static func build(kind: String, id: String, amount: int, history: Array[Dictionary]) -> Control:
	var model := {}
	var live := SheetBuilder.LiveBox.new(func(box: VBoxContainer) -> void:
		box.name = "HelpBoard"
		box.add_theme_constant_override("separation", 0)
		box.add_child(_frame(_spec(kind, id, amount, history), history, model, ItemUi.panel_width()))
		var tail := Control.new()
		tail.custom_minimum_size.y = TAIL
		tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(tail))
	live.set_meta("sheet_bare", true)
	live.set_meta("sheet_fit_content", true)
	live.set_meta("tick_refresh", false)  # a lista rola e os botões não podem sumir sob o dedo
	return live


## Item cuja ilustração (`food_<id>.png`) deve aparecer no lugar do ícone pixel.
static func _food_id(kind: String, id: String) -> String:
	match kind:
		"item", "crop", "produced":
			return id
		"recipe":
			return Database.recipe_output(Database.recipes[id])
	return ""


# --- O que mostrar (decisões; as regras vêm do TaskHelp.describe) --------------------------------

static func _button(caption: String, green: bool, node_name: String, fn: Callable) -> Dictionary:
	return {"caption": caption, "green": green, "name": node_name, "fn": fn}


static func _tone(enough: bool) -> String:
	return "have" if enough else "missing"


static func _spec(kind: String, id: String, amount: int, history: Array[Dictionary]) -> Dictionary:
	var data := TaskHelp.describe(kind, id, amount)
	var header := {"texture": TaskHelp.icon_for(kind, id), "food": _food_id(kind, id), "title": str(data.title), "pill": {}, "detail": ""}
	if data.has("progress_text"):
		header.detail = str(data.progress_text)
	elif data.has("stock") or kind == "item":
		var enough := GameState.inventory.count(id) >= amount
		header.pill = {"text": str(data.get("stock", "%d/%d" % [GameState.inventory.count(id), amount])), "tone": _tone(enough)}
	var path: Array[Dictionary] = history.duplicate()
	path.append({"kind": kind, "id": id, "amount": amount})
	var sections: Array[Dictionary] = []
	# Já tem: só leva ao uso.
	if kind == "item" and GameState.inventory.count(id) >= amount:
		var uses := SheetBuilder._uses(id)
		var target: Dictionary = uses[0].target if not uses.is_empty() else data.target
		# Comida usa o mesmo destino da Tigela; os outros usos vêm do catálogo do item.
		if Database.items[id].has("feed"): target = Places.goal_target({"type": "stat", "key": "feed"})
		if str(Database.items[id].get("category", "")) == "keepsake": target = {"growth": true}
		for req: Dictionary in GameState.growth_info().requirements:
			if str(req.type) == "deliver" and str(req.item) == id and not req.done: target = {"growth": true}
		sections.append({"title": "Pronto", "name": "Have", "rows": [{"texture": TaskHelp.icon_for(kind, id), "food": id, "title": "Você já tem.", "button": _button("Ir", false, "HelpGo", TaskHelp._go.bind(target))}]})
		header.detail = ""
		return {"header": header, "sections": sections}
	if data.has("food_guide"):
		var guide: Dictionary = data.food_guide
		var input_rows: Array[Dictionary] = []
		var primary_used := false
		for input: Dictionary in guide.inputs:
			var enough := int(input.have) >= int(input.amount)
			var seek := TaskHelp.open.bind("item", str(input.id), int(input.amount), path)
			var row := {"texture": Database.item_icon(input.id), "food": str(input.id), "title": str(input.label), "pill": {"text": "%d/%d" % [input.have, input.amount], "tone": _tone(enough)}, "text": str(input.where) if not enough else "", "done": enough}
			if not enough:
				row["button"] = _button("Ir", not primary_used, "", seek)
				primary_used = true
			input_rows.append(row)
		var prep_text := str(guide.preparation) + "\n" + str(guide.status)
		if guide.next != "": prep_text += "\n" + str(guide.next)
		var prep := {"texture": TaskHelp.icon_for(kind, id), "food": _food_id(kind, id), "title": str(guide.place), "text": prep_text, "button": _button("Ir", not primary_used and not bool(guide.done), "FoodGuideAction", TaskHelp._go.bind(guide.target))}
		sections.append({"title": "Preparo", "name": "Prep", "rows": [prep]})
		sections.append({"title": "Ingredientes por preparo", "name": "Inputs", "rows": input_rows})
		return {"header": header, "sections": sections}
	if data.has("steps"):
		var care_rows: Array[Dictionary] = []
		var primary_used := false
		for care: Dictionary in data.steps:
			var done := bool(care.done)
			var row := {"texture": UiKit.ui_icon(str(Database.growth.pillars[care.id].icon)), "title": str(care.title), "pill": {"text": str(care.progress), "tone": "have" if done else ""}, "text": "" if done else str(care.hint), "done": done}
			if not done:
				row["button"] = _button("Ir", not primary_used, "GrowthCare_" + str(care.id), TaskHelp._go.bind(care.target))
				primary_used = true
			care_rows.append(row)
		sections.append({"title": "Cuidados", "name": "Care", "rows": care_rows})
		return {"header": header, "sections": sections}
	# Caso geral: onde conseguir, o primeiro passo (HelpGo) e o que falta, item por item.
	var recipe_destination := str(data.target.get("place", "")).begins_with("recipe:")
	var first: Dictionary = {} if recipe_destination else data.get("next_need", {})
	var step_title := ""
	var step_text := ""
	if recipe_destination:
		var recipe: Dictionary = Database.recipes[str(data.target.place).trim_prefix("recipe:")]
		step_title = "%s → %s" % [Database.worlds[str(data.target.world)].name, Database.stations[str(recipe.station)].name]
	elif data.has("next"):
		step_title = str(data.next)
		step_text = str(data.get("next_target", {}).get("hint", ""))
		if data.has("source_text"):
			step_title = "Primeiro: " + step_title
	else:
		step_title = str(data.get("goal_title", "O que fazer"))
		step_text = str(data.detail).trim_prefix(str(data.get("source_text", "")) + "\n")
		if step_text == "":
			step_title = str(data.title)
	var visible_needs: Array = data.get("ingredients", data.needs)
	var missing_index := -1
	for index in visible_needs.size():
		if int(visible_needs[index].have) < int(visible_needs[index].amount):
			missing_index = index
			break
	var destination: Dictionary = data.target if recipe_destination else data.get("next_target", data.target)
	if str(data.get("source_text", "")) != "":
		var source_row := {"texture": TaskHelp.icon_for(kind, id), "food": _food_id(kind, id), "title": str(data.title), "text": str(data.source_text), "text_name": "ItemSource"}
		if data.target != destination:
			source_row["button"] = _button("Ir", false, "", TaskHelp._go.bind(data.target))
		sections.append({"title": "Onde conseguir", "name": "Source", "rows": [source_row]})
	var step_row := {"texture": TaskHelp.need_icon(first) if not first.is_empty() else TaskHelp.icon_for(kind, id), "food": str(first.id) if not first.is_empty() and str(first.get("kind", "")) == "item" else _food_id(kind, id), "title": step_title, "text": step_text, "button": _button("Ir", missing_index < 0, "HelpGo", TaskHelp._go.bind(destination))}
	sections.append({"title": "Primeiro passo" if data.has("source_text") else "Próximo passo", "name": "Step", "rows": [step_row]})
	if (recipe_destination or data.has("next")) and data.detail != "" and not data.has("source_text"):
		header.detail = str(data.detail)
	if not visible_needs.is_empty():
		var need_rows: Array[Dictionary] = []
		for index in visible_needs.size():
			var need: Dictionary = visible_needs[index]
			var ok := int(need.have) >= int(need.amount)
			var row := {"texture": TaskHelp.need_icon(need), "food": str(need.id) if str(need.kind) == "item" else "", "title": str(need.label), "pill": {"text": "%d/%d" % [int(need.have), int(need.amount)], "tone": _tone(ok)}, "done": ok}
			if not ok:
				row["button"] = _button("Ir", index == missing_index, "", TaskHelp.open.bind(str(need.kind), str(need.id), int(need.amount), path))
			need_rows.append(row)
		sections.append({"title": "Ingredientes", "name": "Needs", "rows": need_rows})
	return {"header": header, "sections": sections}


# --- Moldura --------------------------------------------------------------------------------

## Altura real: com a coluna dentro da árvore (escondida) os temas e as fontes valem, como na tela.
static func _natural(column: Control) -> float:
	var probe_host := (Engine.get_main_loop() as SceneTree).root
	column.visible = false
	probe_host.add_child(column)
	var natural := column.get_combined_minimum_size().y
	probe_host.remove_child(column)
	column.visible = true
	return natural


static func _screen() -> Vector2:
	return (Engine.get_main_loop() as SceneTree).root.get_visible_rect().size


static func _frame(spec: Dictionary, history: Array[Dictionary], model: Dictionary, width: float) -> Control:
	var cw := width - IN_L - IN_R - PAD * 2.0
	var avail := _screen().y - float((load("res://scripts/ui/hud.gd") as GDScript).get_script_constant_map()["SHEET_TOP"]) - TAIL
	var room := maxf(avail - (TOP + BOTTOM), 120.0)
	var column := _column(spec, cw)
	var natural := _natural(column)
	var scrolls := natural > room + 0.5
	if scrolls:
		# Com rolagem a coluna estreita: a barra fica num corredor próprio, longe dos cartões e da madeira.
		column.free()
		column = _column(spec, cw - SCROLL_TAKE)
		natural = _natural(column)
	var shown := minf(natural, room)
	var frame := Control.new()
	frame.name = "HelpFrame"
	frame.mouse_filter = Control.MOUSE_FILTER_PASS
	frame.custom_minimum_size = Vector2(width, TOP + shown + BOTTOM)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame.set_meta("natural_h", natural)
	var art := SellUi.nine("frame", Vector4i(215, 340, 215, 160), "Art", null, "map_")
	frame.add_child(art)
	StepCardUi.stretch(art)
	var grow := SCROLL_INTO_PAD if scrolls else 0.0
	var gutter := SCROLL_TAKE + SCROLL_INTO_PAD
	var area := SellUi.scrolled(column, cw + grow, shown, scrolls, model.get_or_add("stack_state", {"scroll": 0}), "HelpScroll", "HelpBar", gutter)
	area.name = "HelpArea"
	frame.add_child(area)
	SellUi.place(area, 0.0, IN_L + PAD, 1.0, -(IN_R + PAD) + grow, 0.0, TOP, 0.0, TOP + shown)
	var overlay := _overlay(width, history)
	frame.add_child(overlay)
	StepCardUi.stretch(overlay)
	return frame


## Cabeçalho limpo dentro do creme: voltar (só com histórico), título marrom simples e X de madeira, sem placa.
static func _overlay(width: float, history: Array[Dictionary]) -> Control:
	var layer := ItemUi._overlay(width, "Como fazer")
	layer.find_child("ItemTitle", true, false).free()
	var title := MissionUi.text("Como fazer", 20, Palette.WOOD_INK, 0)
	title.name = "HelpTitle"
	layer.add_child(title)
	SellUi.place(title, 0.0, IN_L + 60.0, 1.0, -(IN_R + 62.0), 0.0, HEAD_TOP, 0.0, HEAD_TOP + HEAD_H)
	var close := layer.find_child("CloseButton", true, false) as Control
	SellUi.place(close, 1.0, -(IN_R + 52.0), 1.0, -(IN_R + 8.0), 0.0, HEAD_TOP, 0.0, HEAD_TOP + HEAD_H)
	var close_picture := close.get_child(0) as Control  # X redondo de 40 desenhados (alvo 44)
	close_picture.offset_left = -20.0
	close_picture.offset_right = 20.0
	close_picture.offset_top = -20.0
	close_picture.offset_bottom = 20.0
	if history.is_empty():
		return layer
	var previous: Dictionary = history.back()
	var back := BagUi.plain_button(func() -> void:
		var rest: Array[Dictionary] = history.duplicate()
		rest.pop_back()
		TaskHelp.open(previous.kind, previous.id, previous.amount, rest))
	back.name = "HelpBack"
	back.custom_minimum_size = Vector2(44, 44)
	var plate := SellUi.soft(TextureRect.new())
	plate.texture = ItemUi.tex("plate")
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.stretch_mode = TextureRect.STRETCH_SCALE
	back.add_child(plate)
	plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	plate.offset_left = -20.0
	plate.offset_right = 20.0
	plate.offset_top = -20.0
	plate.offset_bottom = 20.0
	var arrow := UiKit.ctl("back", 22, Palette.WOOD_INK)
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(arrow)
	arrow.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	arrow.offset_left = -11.0
	arrow.offset_right = 11.0
	arrow.offset_top = -11.0
	arrow.offset_bottom = 11.0
	back.pressed.connect(func() -> void: Motion.bounce(plate))
	layer.add_child(back)
	SellUi.place(back, 0.0, IN_L + 8.0, 0.0, IN_L + 52.0, 0.0, HEAD_TOP, 0.0, HEAD_TOP + HEAD_H)
	return layer


# --- Coluna: cartão do topo e seções ---------------------------------------------------------

static func _column(spec: Dictionary, cw: float) -> VBoxContainer:
	var column := UiKit.vbox(0)
	column.name = "HelpPanels"
	column.mouse_filter = Control.MOUSE_FILTER_PASS
	column.custom_minimum_size.x = cw
	column.add_child(_head(spec.header, cw))
	for section: Dictionary in spec.sections:
		column.add_child(_section(section, cw))
	return column


## Item do topo SEM cartão, direto sobre o creme: quadradinho 44, nome (quebra, nunca corta), pílula n/m, o detalhe
## inteiro embaixo e um fio fino separando do resto (12 px acima e abaixo).
static func _head(header: Dictionary, width: float) -> Control:
	var card := UiKit.vbox(0)
	card.name = "HelpCard"
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	var top := UiKit.hbox(int(ACROSS))
	card.add_child(top)
	var tile := _tile(header.texture, str(header.food))
	tile.name = "HelpHero"
	top.add_child(tile)
	var pill: Control = null
	var pill_w := 0.0
	if not (header.pill as Dictionary).is_empty():
		pill = _pill(str(header.pill.text), str(header.pill.tone), "HelpPill")
		pill_w = pill.custom_minimum_size.x + ACROSS
	top.add_child(_words(str(header.title), NAME_PX, width - TILE - ACROSS - pill_w, "HelpName"))
	if pill != null:
		top.add_child(pill)
	if str(header.detail) != "":
		card.add_child(_spacer(8.0))
		card.add_child(_words(str(header.detail), DETAIL_PX, width, "HelpDetail", true))
	card.add_child(_spacer(12.0))
	var line := ColorRect.new()
	line.name = "HelpRule"
	line.color = LINE_COLOR
	line.modulate.a = 0.6
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.custom_minimum_size = Vector2(width, 2.0)
	card.add_child(line)
	card.add_child(_spacer(12.0))
	return card


static func _spacer(height: float) -> Control:
	var space := Control.new()
	space.custom_minimum_size = Vector2(0, height)
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return space


## Quadradinho de papel com o ícone: pixel em escala inteira e nítido (32 px); ilustração reduzida e suave.
static func _tile(texture: Texture2D, food_id: String) -> Control:
	var tile := MissionUi.tile(null, "", "", Vector2(TILE, TILE))
	var food := StationWood.food_texture(food_id)
	var source: Texture2D = food if food != null else texture
	if source == null:
		return tile
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.texture = source
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if source.get_width() <= 32:
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.custom_minimum_size = Vector2(32, 32)
	else:
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.custom_minimum_size = Vector2(36, 36)
	(tile.get_child(1) as CenterContainer).add_child(icon)
	return tile


## n/m em texto colorido (verde se tem, vermelho se falta, marrom no neutro). Largura segue o texto.
static func _pill(text: String, tone: String, node_name: String = "") -> Label:
	var ink := Palette.WOOD_INK
	if tone == "have":
		ink = Palette.GO_INK
	elif tone == "missing":
		ink = Palette.ALERT_INK
	var label := MissionUi.text(text, TITLE_PX, ink, 0, HORIZONTAL_ALIGNMENT_RIGHT)
	label.name = node_name
	label.size_flags_horizontal = Control.SIZE_SHRINK_END
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.custom_minimum_size = Vector2(ceilf(_text_w(text, TITLE_PX)) + 2.0, 24.0)
	return label


## Seção: título pequeno (13, marrom a 65%, 14 acima e 6 abaixo, 4 para dentro) e um cartão de papel por linha (10 de vão).
static func _section(section: Dictionary, width: float) -> Control:
	var box := UiKit.vbox(0)
	box.name = "HelpSection_" + str(section.name)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(_spacer(14.0))
	var heading := MissionUi.text(str(section.title), SECTION_PX, Palette.WOOD_INK, 0, HORIZONTAL_ALIGNMENT_LEFT)
	heading.name = "PanelTitle"
	heading.modulate.a = 0.65
	heading.custom_minimum_size = Vector2(width - 4.0, 18.0)
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 4)
	margin.add_child(heading)
	box.add_child(margin)
	box.add_child(_spacer(6.0))
	var list := UiKit.vbox(ROW_GAP)
	list.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(list)
	var rows: Array = section.rows
	for i in rows.size():
		var row := _row(rows[i], width)
		row.name = "HelpRow_" + str(i)
		list.add_child(row)
	return box


## Uma linha em cartão de papel (14 de padding): quadradinho 44, 12 de vão, título (madeira 16) e explicação (corpo 15);
## n/m e ✓ à direita. O Ir (96x44) fica DENTRO do cartão, à direita: embaixo (12 px do texto) ou, se o texto é curto e
## sobra largura (>= 150 px), na mesma linha, centrado na vertical.
static func _row(row: Dictionary, width: float) -> Control:
	var done := bool(row.get("done", false))
	var card := MissionUi.card("card", CARD_PAD, "Row")
	if done:
		card.get_node("Art/Frame").self_modulate = Color(0.90, 1.0, 0.90)
	var lines := UiKit.vbox(ROW_GAP + 2)
	MissionUi.body(card).add_child(lines)
	var inner := width - float(CARD_PAD.x + CARD_PAD.z)
	var top := UiKit.hbox(int(ACROSS))
	lines.add_child(top)
	var tile := _tile(row.get("texture"), str(row.get("food", "")))
	tile.name = "RowPlate"
	top.add_child(tile)
	var pill_dict: Dictionary = row.get("pill", {})
	var text := str(row.get("text", ""))
	# Ir na mesma linha (centrado com o tile, n/m logo abaixo do título) quando não há explicação ou ela cabe em 1 linha
	# e o título cabe em até 2 linhas sem partir palavra; senão o Ir desce para o fim do cartão.
	var narrow := inner - TILE - ACROSS - BTN.x - ACROSS
	var inline := false
	if row.has("button"):
		var title_text := str(row.title)
		var longest := 0.0
		for word: String in title_text.split(" "):
			longest = maxf(longest, _text_w(word, TITLE_PX))
		var one_line := text == "" or _fit(text, TEXT_PX, narrow, true) <= _fit("Ag", TEXT_PX, 200.0, true) + 1.0
		inline = one_line and longest <= narrow and _fit(title_text, TITLE_PX, narrow) <= _fit("Ag", TITLE_PX, 200.0) * 2.0 + 12.0
	var right: HBoxContainer = null
	var right_w := 0.0
	var pill: Label = null
	if not pill_dict.is_empty():
		pill = _pill(str(pill_dict.text), str(pill_dict.tone), "RowPill")
		if not inline:
			right = UiKit.hbox(6)
			right.add_child(pill)
			right_w += pill.custom_minimum_size.x
	if done:
		if right == null:
			right = UiKit.hbox(6)
		var medal := StepCardUi.done_medal(26.0, "HelpDone")
		medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		right.add_child(medal)
		right_w += 26.0 + (6.0 if right.get_child_count() > 1 else 0.0)
	if right != null:
		right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var words_w := narrow if inline else inner - TILE - ACROSS - (right_w + ACROSS if right != null else 0.0)
	var words := UiKit.vbox(2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(_words(str(row.title), TITLE_PX, words_w, "RowName"))
	if pill != null and inline:
		pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		words.add_child(pill)
	if text != "":
		words.add_child(_words(text, TEXT_PX, words_w, str(row.get("text_name", "RowText")), true))
	top.add_child(words)
	if right != null:
		top.add_child(right)
	if row.has("button"):
		var info: Dictionary = row.button
		var go := MissionUi.button("claim" if bool(info.green) else "go", str(info.caption), info.fn, BTN.x, 16)
		go.size_flags_horizontal = Control.SIZE_SHRINK_END
		go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if str(info.name) != "":
			go.name = str(info.name)
		if bool(info.green):
			go.set_meta("wood_primary", true)
		if inline:
			top.add_child(go)
		else:
			lines.add_child(go)
	return card


# --- Peças compartilhadas com outras telas ----------------------------------------------------

## Label já medido (`m` = resultado de `_measure`): mostra exatamente as linhas previstas, sem cortar no meio.
static func _label(text: String, px: int, m: Dictionary, width: float, node_name: String = "") -> Label:
	var label := _plain_label(text, px, width)
	label.max_lines_visible = int(m.lines)
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.custom_minimum_size = Vector2(width, float(m.height))
	if node_name != "":
		label.name = node_name
	return label


## Pratinho redondo com o ícone: pixel em escala inteira e nítido; ilustração reduzida e suave (como no detalhe de item).
static func _plate(texture: Texture2D, food_id: String, plate_px: float, big_px: float, node_name: String) -> Control:
	var hero := Control.new()
	hero.name = node_name
	hero.custom_minimum_size = Vector2(plate_px, plate_px)
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate := SellUi.soft(TextureRect.new())
	plate.name = "Plate"
	plate.texture = ItemUi.tex("plate")
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.stretch_mode = TextureRect.STRETCH_SCALE
	hero.add_child(plate)
	StepCardUi.stretch(plate)
	var food := StationWood.food_texture(food_id)
	var source: Texture2D = food if food != null else texture
	if source == null:
		return hero
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.texture = source
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var px := big_px
	if source.get_width() <= 32:
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		px = 32.0 if plate_px < 60.0 else big_px  # 32 -> 32 (linha) ou 32 -> 64 (cartão): escala inteira
	else:
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		px = (34.0 if plate_px < 60.0 else big_px - 6.0)
	hero.add_child(icon)
	icon.set_anchors_preset(Control.PRESET_CENTER)
	icon.offset_left = -px / 2.0
	icon.offset_right = px / 2.0
	icon.offset_top = -px / 2.0
	icon.offset_bottom = px / 2.0
	return hero


static func _divider(width: float) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(width, DIVIDER)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := ColorRect.new()
	line.color = LINE_COLOR
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(line)
	StepCardUi.stretch(line)
	line.offset_left = 8.0
	line.offset_right = -8.0
	return holder
