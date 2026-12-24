class_name CookInvent
extends Control
## Aba "Inventar" do painel do fogão (cozinha v2): bolinhas de tipo de prato (rolam de lado, seta na ponta), título + regra do tipo,
## a panela (bandeja com 1 a 4 espaços grandes de ingrediente, etiqueta de categoria na borda de cada um) e a bandeja
## "N que você já inventou" ocupando o resto até a tábua; embaixo, na MESMA tábua da aba Pratos, a prévia do que sai da panela e os dois botões grandes
## ("Colocar na fila" e "Cozinhar junto"). Tudo vem de `data/invent.json` (tipos de espaço, ingredientes, recomendados, tipos de
## prato): qualquer número de tipos, 1 a 4 espaços, qualquer quantidade de ingredientes. A geometria é a do `CookV2.Geo` do painel;
## a janelinha de ingredientes é o `CookInventPicker`.
##
## Tocar num prato já inventado (bolinha da bandeja) o ESCOLHE: a panela mostra como ele é feito (o que falta fica apagado com
## "Falta") e a tábua vira a dele, igual à da aba Pratos, com os botões que cozinham AQUELE prato. Tocar de novo nele, trocar de
## tipo ou mexer num espaço volta ao Inventar normal. A bandeja rola quando há mais pratos conhecidos do que lugares.
##
## Cada tipo de cartão tem UMA função (`_type_card`, `_slot_card`, `_card`); o estado só muda fundo/conteúdo, nunca a posição.
## Nós para teste: `InventView`, `InvTypes` (rolagem), `InvType_<id>` (meta `selected`, `locked`), `InvTypeArrow`, `InvTitle`,
## `InvRule`, `BoxNote` (a linha de aviso sob a regra), `InvTray`, `InvSlot_<i>` (meta `item`, `kind`; `Figure` = o ingrediente),
## `InvKnown` (`KnownLane` = a rolagem; `Known_<k>` = bolinha tocável, meta `key` e `selected`), `InvCard` (meta `state`), `InvCardName`, `InvStars`, `NutrientChip_<i>` (texto = o nutriente), `InvQueueButton`
## (verde), `InvCookButton` (amarelo, "Cozinhar junto"), `InvPicker` (ver CookInventPicker).

const INK := CookV2.INK
const RIGHT_W := 160.0  # coluna da direita da tábua
const FRAME := 46.0  # quadro do prato na tábua
const GAP := 8.0  # vão entre os blocos do meio (título, panela, já inventados, tábua)
const TRAY_TOP := 17.0  # folga da bandeja acima do espaço (onde fica a etiqueta)
const TRAY_BOTTOM := 10.0
const DARK_TAGS: Array[String] = ["legume", "fruit", "protein", "dairy"]

## Escolhas da sessão: id do tipo -> lista de ingredientes por espaço ("" = vazio). Cozinhar esvazia o tipo.
static var chosen: Dictionary = {}
static var type_id := ""
## Vindo do "Cozinhar" de um amigo: espaço -> ingrediente que falta (o espaço mostra o ingrediente apagado e os botões ficam
## trancados com "Falta <item>"). Qualquer mexida da pessoa nos ingredientes (ou outro tipo) volta ao Inventar normal.
static var friend_missing: Dictionary = {}
## Prato já inventado escolhido na bandeja (chave de `known_of`; "" = nenhum), o tipo de prato em que foi escolhido e os espaços
## da panela que mostram um ingrediente dele que falta na mochila (espaço -> item).
static var picked := ""
static var picked_type := ""
static var picked_missing: Dictionary = {}
static var known_scroll := 0.0
static var known_scroll_type := ""

var _entry: Dictionary = {}  # entrada do prato escolhido (a mesma dos cartões da aba Pratos); vazia sem escolha
var geo: CookV2.Geo
var picker: CookInventPicker

var _types: CookScroll
var _type_nodes: Dictionary = {}
var _tabs_step := 0.0
var _middle: Control
var _card_box: Control
var _signature_key := ""


func _init() -> void:
	name = "InventView"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


# --- Dados ------------------------------------------------------------------------------

static func dish_types() -> Array:
	return Database.invent.get("dish_types", [])


static func type_def(id: String) -> Dictionary:
	for def: Dictionary in dish_types():
		if str(def.id) == id:
			return def
	return {}


## Tipo escolhido (o primeiro aberto se ainda não escolheu nenhum, o id sumiu ou o tipo ainda não abriu no dia).
static func current_def() -> Dictionary:
	var def := type_def(type_id)
	if def.is_empty() or not type_open(str(def.id)):
		def = {}
		for candidate: Dictionary in dish_types():
			if type_open(str(candidate.id)):
				def = candidate
				break
		if def.is_empty() and not dish_types().is_empty():
			def = dish_types()[0]
		type_id = str(def.get("id", ""))
	return def


## O tipo já abriu no dia do jogo (`dishes.json → types.<tipo>.opens`).
static func type_open(id: String) -> bool:
	return GameState.dish_type_open(id)


## Esvazia todas as escolhas (testes/capturas).
func reset_choices() -> void:
	chosen = {}
	type_id = ""
	friend_missing = {}
	picked = ""
	picked_missing = {}
	known_scroll = 0.0
	refresh()


## Quantos espaços a panela mostra no tipo atual: os do tipo, limitados pelo máximo do dia (a 3ª vaga da papinha abre no dia 3).
static func slot_total() -> int:
	var def := current_def()
	return DishRules.slot_count(str(def.get("id", "")), (def.get("slots", []) as Array).size(), GameState.content_day())


## Ingredientes escolhidos no tipo atual, um por espaço ("" = vazio).
static func slot_items() -> Array:
	var def := current_def()
	var id := str(def.get("id", ""))
	var count := slot_total()
	var list: Array = chosen.get(id, [])
	while list.size() < count:
		list.append("")
	if list.size() > count:
		list.resize(count)
	chosen[id] = list
	return list


## Multiconjunto {item: quantidade} do que está nos espaços.
static func multiset() -> Dictionary:
	var result := {}
	for item: String in slot_items():
		if item != "":
			result[item] = int(result.get(item, 0)) + 1
	return result


## Prévia ao vivo do que está na panela (`GameState.dish_preview`).
static func preview() -> Dictionary:
	var picks: Array = []
	for item: String in slot_items():
		if item != "":
			picks.append(item)
	return GameState.dish_preview(str(current_def().get("id", "")), picks)


## Estado do cartão grande: empty, incomplete, blocked, gororoba, new ou known.
static func card_state() -> String:
	return str(preview().state)


## Ingrediente já abriu no dia (a lista só mostra o que o jogador já conhece).
static func ingredient_open(item: String) -> bool:
	return DishRules.ingredient_of_item(item) in DishRules.available(GameState.content_day())


## Nota de bloqueio do ingrediente no espaço `slot` ("Só um leite por prato") quando os OUTROS espaços já têm o limite dele; "" se livre.
static func limit_note(item: String, slot: int) -> String:
	var ingredient_id := DishRules.ingredient_of_item(item)
	var limit := int(DishRules.ingredient(ingredient_id).get("max_per_dish", 0))
	if limit <= 0:
		return ""
	var used := 0
	var list := slot_items()
	for j in list.size():
		if j != slot and DishRules.ingredient_of_item(str(list[j])) == ingredient_id:
			used += 1
	if used < limit:
		return ""
	return "Só %s %s por prato" % ["um" if limit == 1 else str(limit), str(DishRules.ingredient(ingredient_id).name).to_lower()]


## Ingredientes que o jogador ainda pode pôr no espaço `slot` (o que tem menos o que já está nos outros espaços).
static func remaining(item: String, slot: int) -> int:
	var used := 0
	var list := slot_items()
	for j in list.size():
		if j != slot and list[j] == item:
			used += 1
	return GameState.inventory.count(item) - used


## Tipo do espaço `index` do tipo atual.
static func slot_kind(index: int) -> String:
	return str((current_def().get("slots", []) as Array)[index])


## Recomendados do espaço (o tipo de prato pode sobrescrever por posição ou por tipo de espaço).
static func recommended(index: int) -> Array:
	var def := current_def()
	var kind := slot_kind(index)
	var override: Dictionary = def.get("recommended", {})
	var list: Array = Database.invent.get("recommended", {}).get(kind, [])
	if override.has(str(index)):
		list = override[str(index)]
	elif override.has(kind):
		list = override[kind]
	return list.filter(func(item: Variant) -> bool: return ingredient_open(str(item)))


## Ingredientes que combinam com o espaço (free aceita todos).
static func fits(item: String, kind: String) -> bool:
	var kinds: Array = Database.invent.get("items", {}).get(item, [])
	return kind == "free" and not kinds.is_empty() or kind in kinds


static func _node(node_name: String, pos: Vector2, new_size: Vector2) -> Control:
	var node := Control.new()
	node.name = node_name
	node.position = pos
	node.size = new_size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


## "Força 2 · Brilho 1" (só o que o prato rende; lanche e prato sem nutriente dizem a verdade em vez de zeros).
static func nutrient_text(values: Dictionary, meal: bool) -> String:
	var parts: PackedStringArray = []
	for key: String in DishRules.nutrient_ids():
		if int(values.get(key, 0)) > 0:
			parts.append("%s %d" % [str(Database.dishes.nutrients[key].name), int(values[key])])
	if parts.is_empty():
		return "Só enche a barriga"
	return ("" if meal else "Lanche · ") + " · ".join(parts)


# --- Montagem ---------------------------------------------------------------------------

## Monta (de novo) tudo o que depende da geometria do painel.
func layout(g: CookV2.Geo) -> void:
	geo = g
	for child in get_children():
		remove_child(child)
		child.queue_free()
	picker = null
	_type_nodes.clear()
	position = Vector2.ZERO
	size = Vector2(g.w, g.frame_bottom + 80.0)
	_build_types()
	_middle = _node("InvMiddle", Vector2.ZERO, size)
	add_child(_middle)
	_card_box = _node("InvCard", Vector2.ZERO, size)
	add_child(_card_box)
	refresh()


func _build_types() -> void:
	var g := geo
	var defs := dish_types()
	var lay := CookV2.tab_layout(g, defs.size())
	_tabs_step = float(lay.step)
	_types = CookScroll.new()
	_types.name = "InvTypes"
	_types.vertical = false
	_types.position = Vector2(float(lay.x), g.tabs_y)
	_types.size = Vector2(float(lay.avail) + float(lay.pad) * 2.0, geo.disc + 20.0)
	_types.content.size = Vector2(float(lay.pad) * 2.0 + geo.disc + float(maxi(defs.size() - 1, 0)) * _tabs_step, geo.disc + 20.0)
	add_child(_types)
	for i in defs.size():
		var card := _type_card(defs[i], i)
		_types.content.add_child(card)
		_type_nodes[str(defs[i].id)] = card
	var arrow := CookV2.button(self, "InvTypeArrow", Rect2(float(lay.arrow_x), g.tabs_y + geo.disc / 2.0 - g.arrow / 2.0, g.arrow, g.arrow), _scroll_types)
	CookV2.contained(arrow, "arrow", Vector2(g.arrow, g.arrow) / 2.0, g.arrow, "Art")


## Bolinha de tipo de prato (igual para todos): fundo escolhido/não, tigela e nome; fechado no dia = apagada com cadeado.
func _type_card(def: Dictionary, index: int) -> Control:
	var id := str(def.id)
	var locked := not type_open(id)
	var label_width := float(CookV2.tab_layout(geo, dish_types().size()).label)
	var bowl := CookV2.bowl_texture(id)
	var card := CookV2.tab_card("InvType_" + id, str(def.name), bowl, str(def.dish) if bowl == null else "", locked, id == str(current_def().get("id", "")) and not locked, label_width, geo.name_px, geo.disc, geo.name_min)
	card.position = Vector2(float(CookV2.tab_layout(geo, dish_types().size()).pad) + _tabs_step * index, 0)
	card.set_meta("on_tap", choose_type.bind(id))
	return card


func _style_types() -> void:
	if _types == null:
		return
	var current := str(current_def().get("id", ""))
	var defs := dish_types()
	for i in defs.size():
		var id := str(defs[i].id)
		var card: Control = _type_nodes[id]
		if bool(card.get_meta("locked", false)) == type_open(id):
			# O tipo abriu (ou fechou) no dia: a bolinha é refeita no mesmo lugar.
			var fresh := _type_card(defs[i], i)
			var parent := card.get_parent()
			var at := card.get_index()
			parent.remove_child(card)
			card.queue_free()
			parent.add_child(fresh)
			parent.move_child(fresh, at)
			_type_nodes[id] = fresh
			continue
		var on := id == current
		if bool(card.get_meta("selected", false)) != on:
			CookV2.set_tab_art(card, on)


## A seta rola uma bolinha; no fim, volta ao começo.
func _scroll_types() -> void:
	if _types.offset >= _types.max_offset() - 1.0:
		_types.scroll_to(0.0)
	else:
		_types.scroll_to(minf(_types.offset + _tabs_step, _types.max_offset()))


func choose_type(id: String) -> void:
	if not type_open(id):
		Events.toast_requested.emit("Continue a História")
		return
	if id != type_id:
		friend_missing = {}
		if picked != "":
			_leave_pick()
	type_id = id
	if WeekTutorial.enrolled() and not WeekTutorial.record("invent").get("done", false):
		GameState.week.tutorial.invent_type_chosen = true
		Events.week_tutorial_changed.emit()
	refresh()


# --- Meio: título, regra, panela e já inventados ------------------------------------------

func _build_middle() -> void:
	for child in _middle.get_children():
		_middle.remove_child(child)
		child.queue_free()
	var g := geo
	var def := current_def()
	var view := preview()
	var kinds: Array = def.get("slots", [])
	var items := slot_items()
	var total := items.size()
	# De cima para baixo, sem centralizar: título + regra (+ aviso), panela e o que já foi inventado até a tábua.
	var top := g.mid_top + 4.0
	var title := str(def.get("title", ""))
	CookV2.at(_middle, title, g.ix0 + 2.0, top + 10.0, 15, INK, "l", 11, g.iw - 4.0, Color(0, 0, 0, 0), 0, "InvTitle")
	# A regra do tipo vai ao lado do título; encolhe até 11 px e, se nem assim couber, fica só o título.
	var hint := str(def.get("hint", ""))
	var hint_x := g.ix0 + 2.0 + CookPanel.text_width(title, 15) + 8.0
	var hint_w := g.ix1 - 2.0 - hint_x
	if hint_w >= CookPanel.text_width(hint, 11) + 1.0:
		CookV2.at(_middle, hint, hint_x, top + 11.0, 12, CookV2.INK_SOFT, "l", 11, hint_w, Color(0, 0, 0, 0), 0, "InvRule")
	var note := ""
	if str(view.state) == "gororoba":
		for item: String in view.refund:
			note = "Devolve %s" % Database.item_name(item)
	elif not (view.notes as Array).is_empty():
		note = str(view.notes[0])
	var header_h := 20.0
	if note != "":
		CookV2.at(_middle, note, g.ix0 + 2.0, top + 27.0, 11, CookPanel.ORANGE.darkened(0.45), "l", 11, g.iw - 4.0, Color(0, 0, 0, 0), 0, "BoxNote")
		header_h = 35.0
	# A panela: espaços do maior tamanho que cabe na largura, agrupados no meio.
	var inner := g.iw - 14.0  # 10 px de folga de cada lado dentro da bandeja
	var min_gap := 8.0 if total >= 4 else 14.0
	var cap := 100.0 if total == 1 else (92.0 if total == 2 else 88.0)
	var island := floorf(minf(cap, (inner - min_gap * (total - 1)) / float(maxi(total, 1))))
	var gap := 0.0
	if total > 1:
		gap = minf((inner - total * island) / float(total - 1), 30.0)
	var tray_top := top + header_h + GAP
	var tray_h := TRAY_TOP + island + TRAY_BOTTOM
	CookV2.box(_middle, "tray", Rect2(g.ix0 - 3.0, tray_top, g.iw + 6.0, tray_h), 40, 0.30, "InvTray")
	var left := g.mid - (total * island + (total - 1) * gap) / 2.0
	for i in total:
		var slot_x := left + i * (island + gap)
		_middle.add_child(_slot_card(i, str(kinds[i]), str(items[i]), Vector2(slot_x, tray_top + TRAY_TOP), island))
		if i < total - 1:
			CookV2.at(_middle, "+", slot_x + island + gap / 2.0, tray_top + TRAY_TOP + island / 2.0, 22 if gap >= 15.0 else 16, CookV2.INK_SOFT, "c", 14, maxf(gap, 12.0), Color(0, 0, 0, 0), 0, "Plus%d" % i)
	var known_top := tray_top + tray_h + GAP
	_build_known(Rect2(g.ix0 - 3.0, known_top, g.iw + 6.0, g.plank.position.y - GAP - known_top), str(def.get("id", "")), str(def.get("plural", def.get("name", ""))))


## Espaço de ingrediente (um só jeito): peça do espaço (cheio × livre) + ingrediente e nome; etiqueta da categoria na borda de cima.
func _slot_card(index: int, kind: String, item: String, pos: Vector2, island: float) -> Control:
	var card := _node("InvSlot_%d" % index, pos, Vector2(island, island))
	CookV2.square(card, "slot" if item != "" or picked_missing.has(index) else "slot_free", Vector2.ZERO, island, "Art")
	var center_x := island / 2.0
	var missing_key := str(friend_missing.get(index, ""))
	var missing_item := DishRules.main_item(missing_key) if missing_key != "" else str(picked_missing.get(index, ""))
	var figure_size := 52.0 if island >= 84.0 else 42.0
	var figure_y := (island - 16.0) / 2.0 + 2.0
	if item != "":
		_figure(card, item, Vector2(center_x, figure_y), figure_size, island)
		CookV2.at(card, Database.item_name(item), center_x, island - 13.0, 12, INK, "c", 11, island - 2.0, Color(0, 0, 0, 0), 0, "Name")
	elif missing_item != "":
		# O ingrediente que falta (prato do amigo ou prato escolhido): apagado, com "Falta" (tocar leva de onde ele vem).
		var figure := _figure(card, missing_item, Vector2(center_x, figure_y), figure_size, island)
		if figure != null:
			figure.modulate = Color(1, 1, 1, 0.38)
		CookV2.at(card, "Falta", center_x, island - 13.0, 12, CookPanel.ORANGE.darkened(0.45), "c", 11, island - 4.0, Color(0, 0, 0, 0), 0, "Name")
	var kind_name := str(Database.invent.get("slot_kinds", {}).get(kind, {}).get("name", kind))
	var tag_width := maxf(54.0, CookPanel.text_width(kind_name, 12) + 20.0)
	var tag := CookV2.box(card, "tag_" + kind, Rect2(center_x - tag_width / 2.0, -9.0, tag_width, 18.0), 38, 18.0 / 78.0, "Tag")
	tag.set_meta("kind", kind)
	CookV2.at(card, kind_name, center_x, 0.0, 12, CookV2.WHITE if kind in DARK_TAGS else INK, "c", 11, tag_width - 4.0, Color(0, 0, 0, 0), 0, "TagText")
	card.set_meta("item", item)
	card.set_meta("kind", kind)
	if missing_item != "" and item == "":
		card.set_meta("missing", missing_key if missing_key != "" else missing_item)
		CookPanel.tappable(card, TaskHelp.open.bind("item", missing_item))
	else:
		CookPanel.tappable(card, open_picker.bind(index))
	return card


## Ingrediente dentro do espaço. Ícone pixel pequeno fica em escala inteira: dobra só quando o espaço tem folga.
func _figure(card: Control, item: String, center: Vector2, figure_size: float, island: float) -> TextureRect:
	var icon := Database.item_icon(item)
	if StationWood.food_texture(item) == null and icon != null and icon.get_width() <= 32 and island < 84.0:
		figure_size = 32.0
	return CookV2.item(card, item, center, figure_size, "Figure")


## Pratos do tipo que o jogador já conhece, pela mesma conta do Livro de receitas (`recipe_book_entries`: os inventados e as
## receitas fixas equivalentes), sem repetir o mesmo prato. `type` vazio = todos os tipos.
static func known_of(type: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var seen := {}
	for entry: Dictionary in GameState.recipe_book_entries():
		var key := GameState.dish_key(str(entry.type), entry.ingredients)
		if key == "" or seen.has(key) or (type != "" and str(entry.type) != type):
			continue
		seen[key] = true
		result.append(entry)
	return result


# --- Prato já inventado escolhido ---------------------------------------------------------

## Toque numa bolinha: escolhe o prato (ou, se já era ele, volta ao Inventar normal).
func pick_known(key: String) -> void:
	if picked == key:
		_leave_pick()
	else:
		picked = key
		picked_type = str(current_def().get("id", ""))
		friend_missing = {}
	refresh()


## Sai do prato escolhido esvaziando a panela.
func _leave_pick() -> void:
	chosen[picked_type] = []
	picked = ""
	picked_missing = {}


## Atualiza a entrada do prato escolhido e enche a panela com os ingredientes dele (nada de escolha = entrada vazia).
func _sync_pick() -> void:
	_entry = {}
	picked_missing = {}
	if picked == "":
		return
	var panel := CookPanel.current()
	var row := {}
	for each: Dictionary in known_of(""):
		if str(each.key) == picked:
			row = each
			break
	if panel == null or row.is_empty() or str(current_def().get("id", "")) != picked_type:
		_leave_pick()  # o prato sumiu (save trocado) ou o tipo mudou por fora
		return
	_entry = panel.known_entry(row)
	var layout := pot_layout(_entry.inputs)
	chosen[picked_type] = layout.slots
	picked_missing = layout.missing


## Como o prato vai na panela do tipo atual: {slots: item por espaço ("" = vazio ou em falta), missing: {espaço: item}}.
## Cada unidade da receita vai para um espaço do tipo certo (os específicos antes dos livres, trocando de lugar quem puder
## se for preciso); o que não cabe na panela fica só na tábua.
static func pot_layout(inputs: Dictionary) -> Dictionary:
	var total := slot_total()
	var order: Array = range(total)
	order.sort_custom(func(a: int, b: int) -> bool:
		var free_a := slot_kind(a) == "free"
		return a < b if free_a == (slot_kind(b) == "free") else not free_a)
	var units: Array[String] = []
	for item_id: String in inputs:
		for i in int(inputs[item_id]):
			units.append(item_id)
	var placed := {}  # espaço -> unidade
	for unit in units.size():
		_place_unit(unit, units, order, placed, {})
	var slots: Array = []
	var missing := {}
	var used := {}
	for i in total:
		slots.append("")
		if not placed.has(i):
			continue
		var item := units[int(placed[i])]
		if GameState.inventory.count(item) > int(used.get(item, 0)):
			used[item] = int(used.get(item, 0)) + 1
			slots[i] = item
		else:
			missing[i] = item
	return {"slots": slots, "missing": missing}


static func _place_unit(unit: int, units: Array[String], order: Array, placed: Dictionary, seen: Dictionary) -> bool:
	for index: int in order:
		if seen.has(index) or not fits(units[unit], slot_kind(index)):
			continue
		seen[index] = true
		if not placed.has(index) or _place_unit(int(placed[index]), units, order, placed, seen):
			placed[index] = unit
			return true
	return false


## "<Plural> que você já inventou · N de M" numa bandeja igual à da panela, até a tábua: os pratos do tipo que já fez e "?"
## apagado nos que faltam. O número de fileiras e o tamanho das bolinhas saem da altura; a sobra é dividida entre as fileiras.
## Um tipo sem combinações próprias (fora de `dishes.json`) mostra os pratos e o total de todos os tipos.
func _build_known(area: Rect2, type: String, plural: String) -> void:
	var g := geo
	var total := 0
	var all_total := 0
	for combo: Dictionary in DishRules.combinations(GameState.content_day()):
		all_total += 1
		if str(combo.type) == type:
			total += 1
	if total == 0:
		type = ""
		plural = "Pratos"
		total = all_total
	var known := known_of(type)
	var row := _node("InvKnown", Vector2.ZERO, size)
	_middle.add_child(row)
	CookV2.box(row, "tray", area, 40, 0.30, "KnownTray")
	var x0 := g.ix0 + 9.0
	var width := g.iw - 18.0
	CookV2.at(row, "%s que você já inventou" % plural, x0, area.position.y + 19.0, 12, INK, "l", 11, width * 0.74, Color(0, 0, 0, 0), 0, "KnownTitle")
	CookV2.at(row, "%d de %d" % [known.size(), maxi(total, known.size())], x0 + width, area.position.y + 19.0, 12, CookV2.INK_SOFT, "r", 11, width * 0.25, Color(0, 0, 0, 0), 0, "KnownCount")
	var discs_top := area.position.y + 29.0
	var height := area.end.y - 5.0 - discs_top
	var rows := maxi(1, int((height + 4.0) / (44.0 + 4.0)))
	var disc := floorf(clampf((height - 4.0 * (rows - 1)) / float(rows), 30.0, 56.0 if rows <= 2 else (52.0 if rows == 3 else 50.0)))
	var per_row := maxi(1, int((width + 4.0) / (disc + 4.0)))
	# Mais pratos do que lugares: a bandeja rola e a barra fina ocupa uma faixa à direita.
	var scrolls := known.size() > per_row * rows
	var lane_w := CookLane.LANE - 2.0 if scrolls else 0.0
	if scrolls:
		width -= lane_w
		per_row = maxi(1, int((width + 4.0) / (disc + 4.0)))
	var step := (width - disc) / float(maxi(per_row - 1, 1))
	var vgap := (height - rows * disc) / float(rows + 1)
	var dishes := maxi(total, known.size())
	var shown := per_row * (int(ceil(known.size() / float(per_row))) if scrolls else rows)
	var lane := CookLane.new()
	row.add_child(lane)
	lane.setup(Rect2(x0, discs_top, width, height), x0 + width + lane_w / 2.0 + 2.0, disc + vgap, "Known")
	lane.bar.visible = scrolls
	lane.fade.self_modulate.a = 0.0  # a bandeja não é creme: nada de esmaecer
	for k in shown:
		var center := Vector2(disc / 2.0 + (k % per_row) * step, vgap + disc / 2.0 + (k / per_row) * (disc + vgap) + 0.01)  # 0,01: a soma em float32 pelo nó da rolagem não abre o vão de baixo
		var key := str(known[k].key) if k < known.size() else ""
		var on := key != "" and key == picked
		var socket := CookV2.contained(lane.content, "tab_on" if on else "tab", center, disc, "KnownDisc%d" % k)
		if k >= dishes:
			socket.modulate = Color(1, 1, 1, 0.4)  # tipo com poucos pratos: o resto da bandeja fica de lugar vazio
			continue
		if k < known.size():
			var output := str(known[k].get("item", ""))  # receita fixa já traz o item dela
			if output == "":
				output = DishRules.make_id(str(known[k].type), known[k].ingredients, 1)
				Database.ensure_dish(output)
			CookV2.item(lane.content, output, center, roundf(disc * 0.7), "KnownDish%d" % k)
		else:
			var bowl := CookV2.tex("mystery_bowl")
			var bowl_width := roundf(disc * 0.62)
			CookV2.picture(lane.content, bowl, center, Vector2(bowl_width, bowl_width * bowl.get_height() / bowl.get_width()), "KnownMystery%d" % k, 0.35)
		var hit := _node("Known_%d" % k, center - Vector2(disc, disc) / 2.0, Vector2(disc, disc))
		hit.set_meta("key", key)
		hit.set_meta("selected", on)
		if disc < CookV2.MIN_TAP:
			hit.set_meta("hit_pad", Vector2.ONE * (CookV2.MIN_TAP - disc) / 2.0)
		hit.set_meta("on_tap", pick_known.bind(key) if key != "" else func() -> void: Events.toast_requested.emit("Você ainda não inventou esse"))
		lane.content.add_child(hit)
	var content_h := vgap + int(ceil(shown / float(per_row))) * (disc + vgap)
	if known_scroll_type != type:
		known_scroll_type = type
		known_scroll = 0.0
	lane.scroll.offset = known_scroll
	lane.finish(content_h if scrolls else height)
	lane.scroll.scrolled.connect(func() -> void: known_scroll = lane.scroll.offset)


# --- Tábua: prévia do que sai da panela ------------------------------------------------------

## Um só jeito de montar os estados: quadro do prato, nome/tempo à esquerda, coluna da direita (fita ou selo + nutrientes) e os
## dois botões. `GameState.dish_preview` diz o estado: empty, incomplete, blocked, gororoba, new ("Prato novo!") ou known.
func _card() -> void:
	for child in _card_box.get_children():
		_card_box.remove_child(child)
		child.queue_free()
	var g := geo
	if not _entry.is_empty():
		_picked_card()
		return
	var view := preview()
	var state := str(view.state)
	_card_box.set_meta("state", state)
	var name_left := g.px0 + FRAME + 7.0
	var right_left := g.px1 - RIGHT_W
	CookV2.box(_card_box, "ingredient", Rect2(g.px0, g.py, FRAME, FRAME), 30, 0.2, "Frame")
	var plain_width := g.px1 - name_left
	match state:
		"empty", "incomplete", "blocked":
			var bowl := CookV2.tex("mystery_bowl")
			CookV2.picture(_card_box, bowl, Vector2(g.px0 + FRAME / 2.0, g.py + FRAME / 2.0), Vector2(36, 36.0 * bowl.get_height() / bowl.get_width()), "Bowl")
			var title_text := "Escolha os ingredientes"
			var hint := "Dá para inventar algo novo" if GameState.recipe_can_sniff() else "Toque num espaço vazio da panela."
			if state != "empty":
				title_text = "Falta pouco" if state == "incomplete" else "Ainda não dá"
				hint = str(view.reason)
			CookV2.at(_card_box, title_text, name_left, g.py + 12.0, 13, INK, "l", 11, plain_width, Color(0, 0, 0, 0), 0, "InvCardName")
			CookV2.txt(_card_box, hint, Rect2(name_left, g.py + 19.0, plain_width, 30.0), 11, CookV2.INK_SOFT, HORIZONTAL_ALIGNMENT_LEFT, 11, 2, Color(0, 0, 0, 0), 0, "Hint").vertical_alignment = VERTICAL_ALIGNMENT_TOP
		_:
			if state == "new":
				# Combinação ainda não inventada: o desenho do prato é surpresa.
				var mystery := CookV2.tex("mystery_bowl")
				CookV2.picture(_card_box, mystery, Vector2(g.px0 + FRAME / 2.0, g.py + FRAME / 2.0), Vector2(36, 36.0 * mystery.get_height() / mystery.get_width()), "Dish")
			else:
				CookV2.item(_card_box, str(view.output), Vector2(g.px0 + FRAME / 2.0, g.py + FRAME / 2.0), 36.0, "Dish")
			var title := CookV2.txt(_card_box, str(view.name), Rect2(name_left, g.py, right_left - 6.0 - name_left, 48.0), 12, INK, HORIZONTAL_ALIGNMENT_LEFT, 11, 3, Color(0, 0, 0, 0), 0, "InvCardName")
			title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_right_column(view, state, right_left)
	var pair := _buttons(state)
	pair[0].set_meta("locked", _queue_locked(state))
	pair[1].set_meta("locked", _cook_locked(state))


## Tábua do prato escolhido: a mesma da aba Pratos (com as estrelas) e os botões que cozinham esse prato.
func _picked_card() -> void:
	var panel := CookPanel.current()
	_card_box.set_meta("state", "known")
	panel.build_dish_board(_card_box, _entry, "InvCardName", true)
	var error := str(_entry.error)
	panel.board_buttons(_card_box, {"name": "InvQueueButton", "locked": error != "" or CookPanel.together_first(), "action": queue_cook},
		{"name": "InvCookButton", "locked": error != "", "action": cook_together})


## Coluna da direita da tábua: fita "Prato novo!" ou selo "Já conhecido" (com as estrelas), "Só enche a barriga" na Gororoba e
## até dois chips de nutriente (nome, e o número só com a habilidade de prévia exata).
func _right_column(view: Dictionary, state: String, left: float) -> void:
	var g := geo
	var meal := bool(view.meal)
	match state:
		"new":
			CookV2.box(_card_box, "ribbon_new", Rect2(left, g.py - 2.0, RIGHT_W, 22.0), 0, 22.0 / 127.0, "Ribbon")
			CookV2.at(_card_box, "Prato novo!", left + RIGHT_W / 2.0, g.py + 7.0, 12, CookV2.WHITE, "c", 11, RIGHT_W - 20.0, CookV2.RIBBON_OUTLINE, 2, "BoxText")
		"known":
			CookV2.box(_card_box, "pill_gold", Rect2(left, g.py - 1.0, 100.0, 20.0), 38, 20.0 / 77.0, "KnownPill")
			CookV2.at(_card_box, "Já conhecido", left + 50.0, g.py + 9.0, 11, INK, "c", 11, 92.0, Color(0, 0, 0, 0), 0, "BoxText")
			var stars := CookV2.stars(_card_box, int(view.stars), Vector2(left + 106.0, g.py + 3.0), 12.0, "InvStars")
			stars.set_meta("count", int(view.stars))
		"gororoba":
			CookV2.box(_card_box, "pill_neutral", Rect2(left, g.py - 1.0, RIGHT_W, 20.0), 38, 20.0 / 78.0, "TanPill")
			CookV2.at(_card_box, "Só enche a barriga", left + RIGHT_W / 2.0, g.py + 9.0, 11, INK, "c", 11, RIGHT_W - 12.0, Color(0, 0, 0, 0), 0, "BoxText")
	# Linha de chips: relógio com o tempo + até dois nutrientes (ou "Lanche").
	var chips: Array[Dictionary] = [{"text": TimeText.short(int(float(view.seconds))), "icon": CookPanel.tex("clock"), "kind": "time"}]
	var nutrient_chips: Array[Dictionary] = []
	if not meal and state != "gororoba":
		nutrient_chips.append({"text": "Lanche", "icon": null, "kind": "snack"})
	var exact := bool(GameState.chef_info().get("exact_preview", false))
	for id: String in DishRules.nutrient_ids():
		var value := int(view.nutrients.get(id, 0))
		if value > 0 and state != "gororoba":
			var nutrient_name := str(Database.dishes.nutrients[id].name)
			nutrient_chips.append({"text": ("%s %d" % [nutrient_name, value]) if exact else nutrient_name, "icon": CookV2.file_texture("res://assets/sprites/ui/icons/pillar_%s.png" % _pillar_of(id)), "kind": "nutrient"})
	for i in mini(2, nutrient_chips.size()):
		chips.append(nutrient_chips[i])
	var time_w := 56.0
	var gap := 4.0
	var others := chips.size() - 1
	var other_w := (RIGHT_W - time_w - gap * others) / float(others) if others > 0 else 0.0
	var x := left
	for i in chips.size():
		var width := time_w if i == 0 else other_w
		_chip(x, g.py + 26.0, width, chips[i], i)
		x += width + gap


## Pílula pequena (relógio, nutriente ou "Lanche"): ícone à esquerda (some se o texto não couber) e texto de pelo menos 11 px.
func _chip(x: float, y: float, width: float, data: Dictionary, index: int) -> void:
	var chip := _node("NutrientChip_%d" % index if str(data.kind) != "time" else "TimeChip", Vector2(x, y), Vector2(width, 20))
	_card_box.add_child(chip)
	CookV2.box(chip, "pill_neutral", Rect2(0, 0, width, 20), 38, 20.0 / 78.0, "Art")
	var icon: Texture2D = data.icon
	var text := str(data.text)
	var text_w := CookPanel.text_width(text, 11)
	var text_left := 4.0
	if icon != null and (str(data.kind) == "time" or text_w + 4.0 + 14.0 + 2.0 + 4.0 <= width):
		CookV2.picture(chip, icon, Vector2(11.0, 10), Vector2(14, 14), "Icon")
		text_left = 20.0
	CookV2.txt(chip, text, Rect2(text_left, 0, width - text_left - 3.0, 20), 11, INK, HORIZONTAL_ALIGNMENT_CENTER, 11, 1, Color(0, 0, 0, 0), 0, "Text")


## Força → corpo, Brilho → pelagem, Foco → esperteza, Ânimo → coragem (os ícones dos pilares do Tiro).
static func _pillar_of(nutrient: String) -> String:
	return str(Database.dishes.nutrients[nutrient].get("pillar", nutrient))


## "Falta banana" enquanto sobrar ingrediente do pedido de um amigo sem ter na mochila ("" se nada falta).
static func friend_missing_text() -> String:
	var names: PackedStringArray = []
	for index: Variant in friend_missing:
		names.append(Database.item_name(DishRules.main_item(str(friend_missing[index]))).to_lower())
	return "Falta " + ", ".join(names) if not names.is_empty() else ""


## Se o ingrediente que faltava chegou à mochila, ele entra sozinho no espaço dele.
static func _resolve_friend_missing() -> void:
	if friend_missing.is_empty():
		return
	var list := slot_items()
	var used := multiset()
	for index: Variant in friend_missing.keys():
		for item: String in DishRules.ingredient(str(friend_missing[index])).get("items", []):
			if GameState.inventory.count(item) > int(used.get(item, 0)) and int(index) < list.size():
				list[int(index)] = item
				used[item] = int(used.get(item, 0)) + 1
				friend_missing.erase(index)
				break


func _queue_locked(state: String) -> bool:
	return state in ["empty", "incomplete", "blocked"] or CookPanel.together_first() or not friend_missing.is_empty()


func _cook_locked(state: String) -> bool:
	return state in ["empty", "incomplete", "blocked"] or not friend_missing.is_empty()


func _buttons(state: String) -> Array[Control]:
	var g := geo
	var pair := CookV2.two_buttons(_card_box, g.px0, g.px1, g.btn_y,
		{"name": "InvQueueButton", "text": friend_missing_text() if not friend_missing.is_empty() else "Colocar na fila", "locked": _queue_locked(state), "icon": "hat", "action": queue_cook},
		{"name": "InvCookButton", "text": friend_missing_text() if not friend_missing.is_empty() else "Cozinhar junto", "locked": _cook_locked(state), "icon": "heart", "action": cook_together}, g.btn_h)
	return pair


## "Colocar na fila": cozinha o prato da panela como o botão normal (1 estrela, sem minigame). Devolve "" ou o motivo.
func queue_cook() -> String:
	if not _entry.is_empty():
		return CookPanel.current().queue_entry(_entry, _card_box, "InvQueueButton", "InvCookButton")
	if not friend_missing.is_empty():
		Events.toast_requested.emit(friend_missing_text())
		_shake("InvQueueButton")
		return friend_missing_text()
	var items := multiset()
	if items.is_empty():
		Events.toast_requested.emit("Escolha os ingredientes")
		_shake("InvQueueButton")
		return "Escolha os ingredientes"
	if CookPanel.together_first():
		Events.toast_requested.emit("Na primeira papinha, cozinhe junto com a vovó!")
		var together := _card_box.get_node_or_null("InvCookButton") as CanvasItem
		if together != null:
			Motion.pulse(together)
		return "Na primeira papinha, cozinhe junto com a vovó!"
	var type := str(current_def().get("id", ""))
	var failed := GameState.cook_invented_error(items, type)
	var gororoba := str(preview().state) == "gororoba"
	if failed == "":
		failed = GameState.cook_invented(items, type)
	if failed != "":
		Events.toast_requested.emit(failed)
		_shake("InvQueueButton")
		return failed
	if gororoba:
		Events.notice_requested.emit("info", "Não combinou: virou Gororoba! Ela está cozinhando no fogão.", "gororoba")
	_cooked(type)
	return ""


## "Cozinhar junto": abre o minigame (Picar, Mexer e Servir) com o prato da panela; os ingredientes só saem no fim dele
## e os espaços esvaziam quando o prato entra na fila. Gororoba também passa pelo minigame (sai Gororoba e devolve o
## ingrediente): antes ela ia direto para a fila e parecia que os ingredientes tinham sumido.
## Devolve "" ou o motivo (que também vira aviso).
func cook_together() -> String:
	if not _entry.is_empty():
		return CookPanel.current().together_entry(_entry, _card_box, "InvCookButton")
	if not friend_missing.is_empty():
		Events.toast_requested.emit(friend_missing_text())
		_shake("InvCookButton")
		return friend_missing_text()
	var items := multiset()
	if items.is_empty():
		Events.toast_requested.emit("Escolha os ingredientes")
		_shake("InvCookButton")
		return "Escolha os ingredientes"
	var type := str(current_def().get("id", ""))
	var view := preview()
	var failed := GameState.cook_invented_error(items, type)
	if failed == "":
		var picks: Array[String] = []
		for item: String in slot_items():
			if item != "":
				picks.append(item)
		var chosen_now := items.duplicate()
		var spec := {"name": str(view.name), "output": str(view.output), "items": picks,
			"check": func() -> String: return GameState.cook_invented_error(chosen_now, type),
			"cook": func(stars: int, together: bool) -> String: return GameState.cook_invented(chosen_now, type, stars, together),
			"on_done": _cooked.bind(type),
			"mastery_key": str(view.get("mastery_key", ""))}
		var panel := CookPanel.current()
		if panel != null:
			panel.start_together(spec)  # se não abrir, o motivo já virou aviso
			return ""
	if failed == "":
		failed = GameState.cook_invented(items, type)
	if failed != "":
		Events.toast_requested.emit(failed)
		_shake("InvCookButton")
		return failed
	_cooked(type)
	return ""


func _shake(node_name: String) -> void:
	var button := _card_box.get_node_or_null(node_name) as CanvasItem
	if button != null:
		Motion.shake(button)


## Depois de cozinhar: os espaços do tipo esvaziam.
func _cooked(type: String) -> void:
	friend_missing = {}
	chosen[type] = []
	refresh()


# --- Janelinha de ingredientes ----------------------------------------------------------

func open_picker(index: int) -> void:
	close_picker()
	picker = CookInventPicker.new(self, index)
	add_child(picker)


func close_picker() -> void:
	if is_instance_valid(picker):
		picker.close()
	picker = null


func picker_open() -> bool:
	return is_instance_valid(picker) and not picker.is_queued_for_deletion()


## Põe (ou, com "", tira) o ingrediente do espaço.
func set_slot(index: int, item: String) -> void:
	friend_missing = {}  # a pessoa mexeu nos ingredientes por conta própria: volta ao Inventar normal
	picked = ""  # o que já estava de verdade na panela fica: dá para partir do prato e inventar outro
	picked_missing = {}
	var list := slot_items()
	if index >= 0 and index < list.size():
		list[index] = item
	refresh()


# --- Atualização ------------------------------------------------------------------------

## Refaz espaços e prévia (e a janelinha, se aberta) para o estado de agora.
func refresh() -> void:
	if _middle == null or geo == null:
		return
	_resolve_friend_missing()
	_sync_pick()
	_style_types()
	_build_middle()
	_card()
	_signature_key = _signature()
	if picker_open():
		picker.refresh()


## Assinatura do que muda a tela sem mudar a escolha: o que tem de cada ingrediente e a escolha do tipo.
func _signature() -> String:
	var key := str(current_def().get("id", "")) + "|%s|" % [friend_missing.keys()] + "" + ",".join(PackedStringArray(slot_items())) + "|"
	for item: String in Database.invent.get("items", {}):
		key += "%d," % GameState.inventory.count(item)
	if picked != "" and not _entry.is_empty():
		# A receita escolhida pode pedir o que não está na lista de ingredientes e pode trancar/destrancar.
		var error := GameState.cook_many_error(str(_entry.id), 1) if str(_entry.kind) == "recipe" else GameState.cook_known_dish_error(str(_entry.key))
		key += picked + "|%s|" % error
		for item: String in _entry.inputs:
			key += "%d," % GameState.inventory.count(item)
	return key + "%d|%d|%d|%d|%s" % [GameState.station("stove").queue.size(), GameState.station_slots("stove"), GameState.content_day(), GameState.week.dishes.size(), "T" if CookPanel.together_first() else ""]


## Chamado a cada `state_changed`: só refaz se algo mudou.
func on_state_changed() -> void:
	if _signature() != _signature_key:
		refresh()
