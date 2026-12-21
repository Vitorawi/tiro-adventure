class_name CookInvent
extends Control
## Aba "Inventar" do painel do fogão (cozinha v2): bolinhas de tipo de prato (rolam de lado, seta na ponta), título + regra do tipo,
## a panela (bandeja com 1 a 4 espaços de ingrediente, etiqueta de categoria na borda de cada um) e, quando sobra altura, a fileira
## "N que você já inventou"; embaixo, na MESMA tábua da aba Pratos, a prévia do que sai da panela e os dois botões grandes
## ("Colocar na fila" e "Cozinhar junto"). Tudo vem de `data/invent.json` (tipos de espaço, ingredientes, recomendados, tipos de
## prato): qualquer número de tipos, 1 a 4 espaços, qualquer quantidade de ingredientes. A geometria é a do `CookV2.Geo` do painel;
## a janelinha de ingredientes é o `CookInventPicker`.
##
## Cada tipo de cartão tem UMA função (`_type_card`, `_slot_card`, `_card`); o estado só muda fundo/conteúdo, nunca a posição.
## Nós para teste: `InventView`, `InvTypes` (rolagem), `InvType_<id>` (meta `selected`, `locked`), `InvTypeArrow`, `InvTitle`,
## `InvRule`, `BoxNote` (a linha de aviso sob a regra), `InvTray`, `InvSlot_<i>` (meta `item`, `kind`; `Figure` = o ingrediente),
## `InvKnown`, `InvCard` (meta `state`), `InvCardName`, `InvStars`, `NutrientChip_<i>` (texto = o nutriente), `InvQueueButton`
## (verde), `InvCookButton` (amarelo, "Cozinhar junto"), `InvPicker` (ver CookInventPicker).

const INK := CookV2.INK
const RIGHT_W := 160.0  # coluna da direita da tábua: três cartões de ingrediente de 50 px com 5 px entre eles
const DARK_TAGS: Array[String] = ["legume", "fruit", "protein", "dairy"]

## Escolhas da sessão: id do tipo -> lista de ingredientes por espaço ("" = vazio). Cozinhar esvazia o tipo.
static var chosen: Dictionary = {}
static var type_id := ""
## Vindo do "Cozinhar" de um amigo: espaço -> ingrediente que falta (o espaço mostra o ingrediente apagado e os botões ficam
## trancados com "Falta <item>"). Qualquer mexida da pessoa nos ingredientes (ou outro tipo) volta ao Inventar normal.
static var friend_missing: Dictionary = {}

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
	_types.position = Vector2(g.ix0 - 3.0, g.tabs_y)
	_types.size = Vector2(float(lay.avail) + 6.0, CookV2.Geo.DISC + 20.0)
	_types.content.size = Vector2(6.0 + CookV2.Geo.DISC + float(maxi(defs.size() - 1, 0)) * _tabs_step, CookV2.Geo.DISC + 20.0)
	add_child(_types)
	for i in defs.size():
		var card := _type_card(defs[i], i)
		_types.content.add_child(card)
		_type_nodes[str(defs[i].id)] = card
	var arrow := CookV2.button(self, "InvTypeArrow", Rect2(g.ix1 - CookV2.Geo.ARROW, g.tabs_y + CookV2.Geo.DISC / 2.0 - CookV2.Geo.ARROW / 2.0, CookV2.Geo.ARROW, CookV2.Geo.ARROW), _scroll_types)
	CookV2.contained(arrow, "arrow", Vector2(CookV2.Geo.ARROW, CookV2.Geo.ARROW) / 2.0, CookV2.Geo.ARROW, "Art")


## Bolinha de tipo de prato (igual para todos): fundo escolhido/não, tigela e nome; fechado no dia = apagada com cadeado.
func _type_card(def: Dictionary, index: int) -> Control:
	var id := str(def.id)
	var locked := not type_open(id)
	var label_width := minf(maxf(_tabs_step, CookV2.Geo.DISC), 64.0) - 2.0
	var bowl := CookV2.bowl_texture(id)
	var card := CookV2.tab_card("InvType_" + id, str(def.name), bowl, str(def.dish) if bowl == null else "", locked, id == str(current_def().get("id", "")) and not locked, label_width)
	card.position = Vector2(3.0 + _tabs_step * index, 0)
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
	var island := g.slot + 4.0
	var tray_pad_top := 16.0
	var tray_pad_bottom := 9.0
	var space := g.plank.position.y - 6.0 - g.mid_top
	var header_h := 46.0 if space >= 46.0 + tray_pad_top + island + tray_pad_bottom else 34.0  # 12 px a mais para a linha de aviso
	var block_h := header_h + tray_pad_top + island + tray_pad_bottom
	var known_disc := 36.0
	var known_h := 14.0 + 18.0 + known_disc
	var show_known := space - block_h >= known_h + 16.0
	var total_h := block_h + (known_h if show_known else 0.0)
	var top := g.mid_top + maxf(0.0, (space - total_h) / 2.0)
	CookV2.at(_middle, str(def.get("title", "")), g.ix0 + 2.0, top + 8.0, 15, INK, "l", 11, g.iw - 4.0, Color(0, 0, 0, 0), 0, "InvTitle")
	var note := ""
	var state := str(view.state)
	if state == "gororoba":
		for item: String in view.refund:
			note = "Devolve %s" % Database.item_name(item)
	elif not (view.notes as Array).is_empty():
		note = str(view.notes[0])
	var note_color: Color = CookPanel.ORANGE.darkened(0.45)
	if header_h > 34.0:
		CookV2.at(_middle, str(def.get("hint", "")), g.ix0 + 2.0, top + 25.0, 11, CookV2.INK_SOFT, "l", 9, g.iw - 4.0, Color(0, 0, 0, 0), 0, "InvRule")
		if note != "":
			CookV2.at(_middle, note, g.ix0 + 2.0, top + 38.0, 10, note_color, "l", 9, g.iw - 4.0, Color(0, 0, 0, 0), 0, "BoxNote")
	elif note != "":
		CookV2.at(_middle, note, g.ix0 + 2.0, top + 25.0, 11, note_color, "l", 9, g.iw - 4.0, Color(0, 0, 0, 0), 0, "BoxNote")
	else:
		CookV2.at(_middle, str(def.get("hint", "")), g.ix0 + 2.0, top + 25.0, 11, CookV2.INK_SOFT, "l", 9, g.iw - 4.0, Color(0, 0, 0, 0), 0, "InvRule")
	var tray_top := top + header_h
	var tray_h := tray_pad_top + island + tray_pad_bottom
	CookV2.box(_middle, "tray", Rect2(g.ix0 - 3.0, tray_top, g.iw + 6.0, tray_h), 40, 0.30, "InvTray")
	var inner_left := g.ix0 + 6.0
	var inner_right := g.ix1 - 6.0
	var gap := (inner_right - inner_left - total * island) / float(total - 1) if total > 1 else 0.0
	for i in total:
		var slot_x := inner_left + i * (island + gap)
		if total == 1:
			slot_x = (inner_left + inner_right - island) / 2.0
		_middle.add_child(_slot_card(i, str(kinds[i]), str(items[i]), Vector2(slot_x, tray_top + tray_pad_top), island))
		if i < total - 1:
			CookV2.at(_middle, "+", slot_x + island + gap / 2.0, tray_top + tray_pad_top + island / 2.0, 22, CookV2.INK_SOFT, "c", 14, 24.0, Color(0, 0, 0, 0), 0, "Plus%d" % i)
	if show_known:
		_build_known(tray_top + tray_h + 14.0, known_disc, str(def.get("id", "")), str(def.get("plural", def.get("name", ""))))


## Espaço de ingrediente (um só jeito): peça do espaço (cheio × livre) + ingrediente e nome; etiqueta da categoria na borda de cima.
func _slot_card(index: int, kind: String, item: String, pos: Vector2, island: float) -> Control:
	var card := _node("InvSlot_%d" % index, pos, Vector2(island, island))
	CookV2.square(card, "slot" if item != "" else "slot_free", Vector2.ZERO, island, "Art")
	var center_x := island / 2.0
	var missing_key := str(friend_missing.get(index, ""))
	if item != "":
		CookV2.item(card, item, Vector2(center_x, island / 2.0 - 5.0), 32.0, "Figure")
		CookV2.at(card, Database.item_name(item), center_x, island - 12.0, 10, INK, "c", 8, island - 4.0, Color(0, 0, 0, 0), 0, "Name")
	elif missing_key != "":
		# O ingrediente que falta para o prato do amigo: apagado, com "Falta" (tocar leva de onde ele vem).
		var figure := CookV2.item(card, DishRules.main_item(missing_key), Vector2(center_x, island / 2.0 - 5.0), 32.0, "Figure")
		if figure != null:
			figure.modulate = Color(1, 1, 1, 0.38)
		CookV2.at(card, "Falta", center_x, island - 12.0, 10, CookPanel.ORANGE.darkened(0.45), "c", 8, island - 4.0, Color(0, 0, 0, 0), 0, "Name")
	var kind_name := str(Database.invent.get("slot_kinds", {}).get(kind, {}).get("name", kind))
	var tag_width := maxf(46.0, CookPanel.text_width(kind_name, 10) + 18.0)
	var tag := CookV2.box(card, "tag_" + kind, Rect2(center_x - tag_width / 2.0, -8.0, tag_width, 16.0), 38, 16.0 / 78.0, "Tag")
	tag.set_meta("kind", kind)
	CookV2.at(card, kind_name, center_x, 0.0, 10, CookV2.WHITE if kind in DARK_TAGS else INK, "c", 8, tag_width - 4.0, Color(0, 0, 0, 0), 0, "TagText")
	card.set_meta("item", item)
	card.set_meta("kind", kind)
	if missing_key != "" and item == "":
		card.set_meta("missing", missing_key)
		CookPanel.tappable(card, TaskHelp.open.bind("item", DishRules.main_item(missing_key)))
	else:
		CookPanel.tappable(card, open_picker.bind(index))
	return card


## "<Plural> que você já inventou · N de M": bolinhas com os pratos do tipo que já fez e "?" apagado nos que faltam.
func _build_known(top: float, disc: float, type: String, plural: String) -> void:
	var g := geo
	var known: Array[Dictionary] = []
	for entry: Dictionary in GameState.known_dishes():
		if str(entry.type) == type:
			known.append(entry)
	var total := 0
	for combo: Dictionary in DishRules.combinations(GameState.content_day()):
		if str(combo.type) == type:
			total += 1
	var row := _node("InvKnown", Vector2.ZERO, size)
	_middle.add_child(row)
	CookV2.at(row, "%s que você já inventou" % plural, g.ix0 + 2.0, top + 7.0, 12, INK, "l", 9, g.iw * 0.7)
	CookV2.at(row, "%d de %d" % [known.size(), maxi(total, known.size())], g.ix1 - 2.0, top + 7.0, 12, CookV2.INK_SOFT, "r", 9, g.iw * 0.28, Color(0, 0, 0, 0), 0, "KnownCount")
	var disc_top := top + 18.0
	var per_row := int((g.iw + 8.0) / (disc + 8.0))
	var step := (g.iw - disc) / float(maxi(per_row - 1, 1))
	for k in per_row:
		var center := Vector2(g.ix0 + disc / 2.0 + k * step, disc_top + disc / 2.0)
		CookV2.contained(row, "tab", center, disc, "KnownDisc%d" % k)
		if k < known.size():
			var output := DishRules.make_id(str(known[k].type), known[k].ingredients, 1)
			Database.ensure_dish(output)
			CookV2.item(row, output, center, 24.0, "KnownDish%d" % k)
		else:
			var bowl := CookV2.tex("mystery_bowl")
			CookV2.picture(row, bowl, center, Vector2(22, 22.0 * bowl.get_height() / bowl.get_width()), "KnownMystery%d" % k, 0.35)


# --- Tábua: prévia do que sai da panela ------------------------------------------------------

## Um só jeito de montar os estados: quadro do prato, nome/tempo à esquerda, coluna da direita (fita ou selo + nutrientes) e os
## dois botões. `GameState.dish_preview` diz o estado: empty, incomplete, blocked, gororoba, new ("Prato novo!") ou known.
func _card() -> void:
	for child in _card_box.get_children():
		_card_box.remove_child(child)
		child.queue_free()
	var g := geo
	var view := preview()
	var state := str(view.state)
	_card_box.set_meta("state", state)
	var name_left := g.px0 + 48.0 + 7.0
	var right_left := g.px1 - RIGHT_W
	CookV2.box(_card_box, "ingredient", Rect2(g.px0, g.py, 48, 48), 30, 0.2, "Frame")
	var plain_width := g.px1 - name_left
	match state:
		"empty", "incomplete", "blocked":
			var bowl := CookV2.tex("mystery_bowl")
			CookV2.picture(_card_box, bowl, Vector2(g.px0 + 24.0, g.py + 24.0), Vector2(38, 38.0 * bowl.get_height() / bowl.get_width()), "Bowl")
			var title_text := "Escolha os ingredientes"
			var hint := "Dá para inventar algo novo" if GameState.recipe_can_sniff() else "Toque num espaço vazio da panela."
			if state != "empty":
				title_text = "Falta pouco" if state == "incomplete" else "Ainda não dá"
				hint = str(view.reason)
			CookV2.at(_card_box, title_text, name_left, g.py + 12.0, 13, INK, "l", 11, plain_width, Color(0, 0, 0, 0), 0, "InvCardName")
			CookV2.txt(_card_box, hint, Rect2(name_left, g.py + 22.0, plain_width, 30.0), 11, CookV2.INK_SOFT, HORIZONTAL_ALIGNMENT_LEFT, 11, 2, Color(0, 0, 0, 0), 0, "Hint").vertical_alignment = VERTICAL_ALIGNMENT_TOP
		_:
			CookV2.item(_card_box, str(view.output), Vector2(g.px0 + 24.0, g.py + 24.0), 38.0, "Dish")
			var title := CookV2.txt(_card_box, str(view.name), Rect2(name_left, g.py + 1.0, right_left - 6.0 - name_left, 48.0), 12, INK, HORIZONTAL_ALIGNMENT_LEFT, 11, 3, Color(0, 0, 0, 0), 0, "InvCardName")
			title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_right_column(view, state, right_left)
	var pair := _buttons(state)
	pair[0].set_meta("locked", _queue_locked(state))
	pair[1].set_meta("locked", _cook_locked(state))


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
		{"name": "InvCookButton", "text": friend_missing_text() if not friend_missing.is_empty() else "Cozinhar junto", "locked": _cook_locked(state), "icon": "heart", "action": cook_together})
	return pair


## "Colocar na fila": cozinha o prato da panela como o botão normal (1 estrela, sem minigame). Devolve "" ou o motivo.
func queue_cook() -> String:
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
	return key + "%d|%d|%d|%d|%s" % [GameState.station("stove").queue.size(), GameState.station_slots("stove"), GameState.content_day(), GameState.week.dishes.size(), "T" if CookPanel.together_first() else ""]


## Chamado a cada `state_changed`: só refaz se algo mudou.
func on_state_changed() -> void:
	if _signature() != _signature_key:
		refresh()
