class_name MerchantBoard
extends Control
## O balcão do Feirante na banca: o que ele quer e onde a pessoa está. De cima para baixo: o nível, a encomenda fechada
## (tampas que abrem prato a prato), os pedidos simples e os pratos que já estão prontos. Nada se cozinha aqui.
## Dar um prato: o `GameState` paga antes, e aqui só se mostra o que aconteceu (`merchant_result`); tocar corta para o fim.

const INK := MarketStall.INK
const SOFT := MarketStall.SOFT
const CREAM := MarketStall.CREAM
const GREEN_INK := MarketStall.GREEN_INK
const HEART := Color("d3423a")
const GOLD_INK := Color("b8690a")
const STRIP := Rect2(12, 6, 336, 68)
const CLOSED := Rect2(12, 81, 336, 134)
const ASKS := Rect2(12, 222, 336, 54)
const SHELF_Y := 282.0
const SLOTS := Rect2(62, 25, 204, 38)  # as estrelas do nível, dez por fileira
const TALL := 434.0
const REASON_MS := 180.0
const CLIENT_NAMES := {"bloblo": "a vovó", "nina": "a Nina", "lais": "a Laís"}

var stall: MarketStall
var page := "orders"
var picked := ""  # o prato escolhido na prateleira
var dancing := false

var _anim := HomeAnim.new()
var _strip := Control.new()
var _slots: Array[TextureRect] = []
var _slot_box := Control.new()
var _strip_left: Label
var _total: Label  # todas as estrelas que ele já deu
var _medal: Label
var _prize := Control.new()
var _body := Control.new()
var _pager := CardPager.new()
var _show := Control.new()  # o que ele achou, por cima da prateleira
var _shelf_name: Label
var _lids: Array[Control] = []
var _asks: Array[Control] = []
var _misses := Control.new()
var _stars := 0  # as que a faixa mostra agora (na dança, sobem uma a uma)
var _run := 0  # cada dança tem o seu número: cortar é só passar para o próximo


static func create(owner_stall: MarketStall) -> MerchantBoard:
	var board := MerchantBoard.new()
	board.stall = owner_stall
	board.name = "MerchantBoard"
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board._build()
	return board


func _build() -> void:
	add_child(_anim)
	_build_strip()
	_put(_body, self, "Body")
	_shelf_name = HomeUi.text(self, "", Rect2(12, SHELF_Y, 336, 18), 14, CREAM, Color("2c0f02"), 5, "ShelfName")
	_pager.name = "DishShelf"
	_pager.maker = func() -> PageCard: return DishCard.new()
	_pager.prefix = "Dish_"
	_pager.rows = 1
	_pager.tapped.connect(_on_dish)
	add_child(_pager)
	_put(_show, self, "Verdict")


func _put(node: Control, host: Node, node_name: String) -> Control:
	node.name = node_name
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(node)
	return node


func layout() -> void:
	_pager.position = Vector2(0, SHELF_Y + 14.0)
	_pager.size = Vector2(size.x, CardPager.TOP + PageCard.SIZE.y + 30.0)
	_pager.dots_y = CardPager.TOP + PageCard.SIZE.y - 11.0
	_pager.layout()


## Refaz tudo com o estado de agora (nunca no meio de uma dança).
func refresh(fresh: bool = false) -> void:
	if dancing:
		return
	_dress_strip(GameState.merchant_stars())
	for old: Node in _body.get_children():
		_body.remove_child(old)
		old.queue_free()
	_misses = Control.new()
	_lids.clear()
	_asks.clear()
	_pager.visible = page == "orders"
	_shelf_name.visible = page == "orders"
	if page == "levels":
		_levels_page()
		return
	_closed_card()
	_asks_row()
	_fill_shelf(fresh)


func set_page(id: String, fresh: bool) -> void:
	page = id
	refresh(fresh)


func enter(delay: float) -> void:
	if Motion.reduced:
		return
	var nodes: Array[Control] = [_strip]
	for node: Node in _body.get_children():
		nodes.append(node as Control)
	for i in nodes.size():
		var node := nodes[i]
		var home := node.position.y
		node.modulate.a = 0.0
		_move(node, "enter", 300, func(piece: Control, p: float) -> void:
			piece.modulate.a = minf(1.0, p * 2.0)
			piece.position.y = home + 26.0 * (1.0 - p), MarketStall.SOFT_OUT, delay + i * 45.0)
	if page == "orders":
		_pager.enter((delay + 180.0) / 1000.0)


## Anima uma peça pelo número dela: a tela pode se refazer no meio, e capturar a peça que saiu vira erro por quadro.
func _move(node: Control, key: String, ms: float, act: Callable, curve: Array, delay: float = 0.0) -> void:
	var id := node.get_instance_id()
	_anim.run([id, key], ms, func(p: float) -> void:
		var piece := instance_from_id(id) as Control
		if piece != null: act.call(piece, p), curve, delay)


func show_dish(id: String) -> void:
	_pager.show_id(id)


## A primeira fala: as pistas da encomenda, ou o convite.
func opening_line() -> String:
	if page == "levels":
		return "Cada prato que eu provo te dá estrelas!"
	var lines: Dictionary = Database.merchant.lines
	if GameState.merchant_shelf().is_empty():
		return str(lines.empty)
	var closed := GameState.merchant_closed()
	if not closed.is_empty() and bool(closed.together):
		return str(lines.together)
	return str(lines.hello)


# --- O nível ------------------------------------------------------------------------

func _build_strip() -> void:
	_put(_strip, self, "LevelStrip")
	_strip.position = STRIP.position
	_strip.size = STRIP.size
	_strip.pivot_offset = STRIP.size / 2.0
	var sheet := MarketStall.paper(_strip, "Paper")
	_fit_low(sheet, STRIP.size)
	HomeUi.text(_strip, "Nível", Rect2(6, 4, 50, 16), 13, SOFT, INK, 0, "LevelWord")
	var disc := HomeUi.patch(_strip, Rect2(10, 20, 42, 42), Color("e9a126"), 21)
	disc.name = "Medal"
	disc.pivot_offset = disc.size / 2.0
	disc.add_theme_stylebox_override("panel", SeedBox._pill(Color("f2b63c"), 21, Color("9a5a12"), 2))
	_medal = HomeUi.text(disc, "1", Rect2(0, 0, 42, 40), 24, Color.WHITE, Color("7a3f08"), 6, "LevelNumber")
	SeedBox.pic(_strip, MarketStall.art("star_on.png"), Rect2(SLOTS.position.x, 3, 22, 22), "TotalIcon")
	_total = HomeUi.text(_strip, "", Rect2(SLOTS.position.x + 23.0, 4, 36, 20), 17, GOLD_INK, INK, 0, "TotalNow")
	_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_strip_left = HomeUi.text(_strip, "", Rect2(SLOTS.position.x + 56.0, 4, SLOTS.size.x - 60.0, 20), 14, INK, INK, 0, "LevelLeft")
	_strip_left.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_put(_slot_box, _strip, "StarSlots")
	_put(_prize, _strip, "NextPrize")
	var tap := BagUi.plain_button(func() -> void:
		if not dancing: stall.set_mode("levels" if page == "orders" else "orders"))
	tap.name = "LevelOpen"
	tap.custom_minimum_size = Vector2.ZERO
	tap.size = STRIP.size
	_strip.add_child(tap)


## A faixa com essas estrelas: um lugar por estrela do nível, aceso para cada uma já ganha.
func _dress_strip(stars: int) -> void:
	_stars = stars
	var info := MerchantRules.progress(stars)
	_medal.text = str(int(info.level) + 1)
	_total.text = str(stars)
	_strip_left.text = _left_text(info)
	for box: Control in [_slot_box, _prize]:
		for old: Node in box.get_children():
			box.remove_child(old)
			old.queue_free()
	_slots.clear()
	var need := int(info.need)
	var px := 23.0 if need <= 10 else 18.5
	for i in need:
		var at := SLOTS.position + Vector2((i % 10) * SLOTS.size.x / 10.0 + (SLOTS.size.x / 10.0 - px) / 2.0, 6.0 if need <= 10 else (i / 10) * 19.0)
		var slot := SeedBox.pic(_slot_box, null, Rect2(at, Vector2(px, px)), "Slot_%d" % i)
		slot.pivot_offset = slot.size / 2.0
		_slots.append(slot)
		_light(i, i < int(info.have))
	if bool(info.last):
		for i in 10:
			SeedBox.pic(_prize, MarketStall.art("star_on.png"), Rect2(62.0 + i * 26.0, 30, 25, 25), "Star_%d" % i)
		return
	# O presente do próximo nível, no fim da fileira.
	var icons := _reward_list(info.next)
	HomeUi.text(_prize, "Ganha", Rect2(268, 4, 62, 18), 13, SOFT, INK, 0, "Text")
	var px_gift := 28.0 if icons.size() < 3 else 24.0
	for i in icons.size():
		var spot := Vector2(299.0 - icons.size() * 15.0 + i * 30.0 + (30.0 - px_gift) / 2.0, 29) if icons.size() < 3 else Vector2([272.0, 302.0, 287.0][i], [20.0, 20.0, 41.0][i])
		SeedBox.pic(_prize, icons[i].icon, Rect2(spot, Vector2(px_gift, px_gift)), "Prize_%d" % i)


static func _left_text(info: Dictionary) -> String:
	if bool(info.last):
		return "Nível máximo!"
	return "%s %d para o nível %d" % ["falta" if int(info.left) == 1 else "faltam", int(info.left), int(info.level) + 2]


func _light(index: int, on: bool) -> void:
	_slots[index].texture = MarketStall.art("star_on.png" if on else "star_off.png")
	_slots[index].modulate.a = 1.0 if on else 0.7


## [{icon, text}] de um prêmio: moedas primeiro.
static func _reward_list(rewards: Dictionary) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if int(rewards.get("coins", 0)) > 0:
		list.append({"icon": QuestArt.icon("coin"), "text": str(int(rewards.coins))})
	var items: Dictionary = rewards.get("items", {})
	for id: String in items:
		list.append({"icon": MarketStall.item_art(id), "text": str(int(items[id]))})
	return list


# --- A encomenda fechada ---------------------------------------------------------------

static func ingredient_art(id: String) -> Texture2D:
	var items: Array = DishRules.ingredient(id).get("items", [])
	return MarketStall.item_art(str(items[0])) if not items.is_empty() else null


## Papel baixinho: a borda encolhe junto, senão os cantos se encontram no meio e fazem um biquinho dos lados.
static func _fit_low(sheet: NinePatchRect, wanted: Vector2) -> void:
	var k := 0.21
	var out := 8.0 * k * 3.0
	sheet.scale = Vector2.ONE * k
	sheet.position = Vector2(-out, -out)
	sheet.size = (wanted + Vector2(out, out) * 2.0) / k


func _card(host: Control, rect: Rect2, node_name: String, gold: bool = false) -> Control:
	var card := _put(Control.new(), host, node_name)
	card.position = rect.position
	card.size = rect.size
	card.pivot_offset = rect.size / 2.0
	var sheet := MarketStall.paper(card, "Paper")
	if gold:
		sheet.texture = MarketStall.art("paper_gold.png")
	if rect.size.y < 70.0:
		_fit_low(sheet, rect.size)
	else:
		MarketStall.fit_paper(sheet, Rect2(Vector2.ZERO, rect.size))
	return card


func _closed_card() -> void:
	var data := GameState.merchant_closed()
	var card := _card(_body, CLOSED, "ClosedOrder", true)
	if data.is_empty():
		SeedBox.pic(card, MarketStall.art("lid.png"), Rect2(20, 34, 84, 66), "Lid")
		HomeUi.text(card, "Encomenda surpresa", Rect2(112, 26, 212, 22), 18, INK, INK, 0, "Title")
		var wait := HomeUi.text(card, "", Rect2(112, 52, 212, 46), 15, SOFT, INK, 0, "Text")
		HomeText.fit(wait, "Atenda o primeiro pedido e ela chega!", 208.0, [15, 14] as Array[int], 2)
		return
	var who := str(data.client)
	card.add_child(_portrait(who, Rect2(14, 27, 66, 66)))
	var ask := HomeUi.text(card, "", Rect2(8, 6, 250, 18), 14, SOFT, INK, 0, "Title")
	ask.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	ask.position.x = 14.0
	ask.text = "Encomenda surpresa: o que %s quer?" % CLIENT_NAMES.get(who, "ela") if not bool(data.together) else "Agora todos no mesmo prato!"
	var count: int = data.lids.size()
	var wide := 64.0 if count == 3 else 78.0
	var left := 84.0 + (186.0 - count * wide) / 2.0
	for i in count:
		_lids.append(_lid(card, data.lids[i], Rect2(left + i * wide, 26, wide, 78), i))
	var worth := _put(Control.new(), card, "Worth")
	worth.position = Vector2(270, 24)
	worth.size = Vector2(58, 52)
	worth.pivot_offset = worth.size / 2.0
	SeedBox.pic(worth, MarketStall.art("star_on.png"), Rect2(4, 0, 50, 50), "Star")
	HomeUi.text(worth, "+%d" % int(data.prize.stars), Rect2(0, 10, 58, 32), 22, Color.WHITE, Color("8a4a05"), 7, "PrizeStars")
	SeedBox.pic(card, QuestArt.icon("coin"), Rect2(275, 80, 18, 18), "Coin")
	var coins := HomeUi.text(card, "+%d" % int(data.prize.coins), Rect2(295, 78, 34, 21), 15, INK, INK, 0, "PrizeCoins")
	coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_button(card, func() -> void: _on_closed(data), "ClosedTap")
	_put(_misses, card, "Misses")
	_misses.position = Vector2(14, 104)
	_dress_misses(data.misses)


## O rosto de quem encomendou, dentro de uma bolinha.
func _portrait(who: String, rect: Rect2) -> Control:
	var ring := Panel.new()
	ring.name = "Client"
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.position = rect.position
	ring.size = rect.size
	ring.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	ring.add_theme_stylebox_override("panel", SeedBox._pill(Color("fff6e2"), int(rect.size.x / 2.0), Color("b9854a"), 2))
	var face := SeedBox.pic(ring, QuestArt.face(who), Rect2(1, 3, rect.size.x - 2.0, rect.size.y - 2.0), "Face")
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	return ring


func _dress_misses(ids: Array) -> void:
	for old: Node in _misses.get_children():
		_misses.remove_child(old)
		old.queue_free()
	if ids.is_empty():
		var tip := HomeUi.text(_misses, "Quanto antes acertar, mais estrelas!", Rect2(0, 0, 308, 22), 13, SOFT, INK, 0, "Tip")
		HomeText.fit(tip, tip.text, 308.0, [13, 12] as Array[int], 1)
		return
	var label := HomeUi.text(_misses, "Não tem", Rect2(0, 1, 60, 22), 13, SOFT, INK, 0, "Label")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	for i in ids.size():
		_miss_icon(str(ids[i]), i)


func _miss_icon(id: String, index: int) -> Control:
	var icon := SeedBox.pic(_misses, ingredient_art(id), Rect2(62.0 + index * 25.0, 1, 22, 22), "Miss_" + id)
	icon.modulate = Color(1, 1, 1, 0.75)
	var cut := HomeUi.patch(icon, Rect2(0, 9.5, 24, 3), HEART, 1)
	cut.rotation = -0.6
	cut.position = Vector2(1, 17)
	return icon


func _lid(host: Control, data: Dictionary, rect: Rect2, index: int) -> Control:
	var spot := _put(Control.new(), host, "Lid_%d" % index)
	spot.position = rect.position
	spot.size = rect.size
	var middle := rect.size.x / 2.0
	var plate := SeedBox.pic(spot, QuestArt.icon("plate"), Rect2(middle - 29.0, 26, 58, 26), "Plate")
	plate.stretch_mode = TextureRect.STRETCH_SCALE
	var food := SeedBox.pic(spot, null, Rect2(middle - 20.0, 2, 40, 40), "Food")
	var lid := SeedBox.pic(spot, MarketStall.art("lid.png"), Rect2(middle - 27.0, 0, 54, 44), "Cover")
	lid.pivot_offset = Vector2(27, 40)
	HomeUi.text(spot, "?", Rect2(middle - 20.0, 12, 40, 28), 22, Color.WHITE, Color("7a5a33"), 6, "Ask")
	var note := HomeUi.text(spot, "", Rect2(0, 47, rect.size.x, 30), 12, INK, INK, 0, "Hint")
	_dress_lid(spot, str(data.id), str(data.hint))
	note.visible = true
	return spot


func _dress_lid(spot: Control, id: String, hint: String) -> void:
	var note := spot.get_node("Hint") as Label
	(spot.get_node("Cover") as Control).visible = id == ""
	(spot.get_node("Ask") as Control).visible = id == ""
	var food := spot.get_node("Food") as TextureRect
	food.visible = id != ""
	var text := hint
	if id != "":
		food.texture = ingredient_art(id)
		text = str(DishRules.ingredient(id).name)
	elif hint == "":
		text = "segredo"
	note.modulate.a = 1.0 if text != "segredo" else 0.6
	HomeText.fit(note, text, spot.size.x - 3.0, [13, 12] as Array[int], 2)


# --- Os pedidos simples ------------------------------------------------------------------

static func ask_art(ask: Dictionary) -> Texture2D:
	match str(ask.kind):
		"type":
			return CookV2.bowl_texture(str(ask.key))
		"group":
			return MarketStall.item_art(str(Database.merchant.groups[ask.key].icon))
	return ingredient_art(str(ask.key))


## O pedido de madeira do dia (oficina), se houver: "" ou o id.
static func wood_order() -> String:
	for id: String in GameState.cart_order_ids():
		if not GameState.cart_order_delivered(id):
			return id
	return ""


func _asks_row() -> void:
	var asks := GameState.merchant_asks()
	var wood := wood_order()
	var count := asks.size() + (1 if wood != "" else 0)
	var gap := 6.0
	var wide := (ASKS.size.x - gap * (count - 1)) / count
	for i in asks.size():
		var card := _card(_body, Rect2(ASKS.position + Vector2(i * (wide + gap), 0), Vector2(wide, ASKS.size.y)), "Ask_%d" % i)
		card.set_meta("text", MerchantRules.ask_text(asks[i]))
		_dress_ask(card, asks[i], count > 2)
		_asks.append(card)
		_button(card, _on_ask.bind(i), "AskTap")
	if wood != "":
		_wood_card(Rect2(ASKS.position + Vector2(asks.size() * (wide + gap), 0), Vector2(wide, ASKS.size.y)), wood)


func _dress_ask(card: Control, ask: Dictionary, narrow: bool) -> void:
	var px := 30.0 if narrow else 40.0
	SeedBox.pic(card, ask_art(ask), Rect2(7, (ASKS.size.y - px) / 2.0 - 1.0, px, px), "Icon")
	var left := px + (6.0 if narrow else 11.0)
	var text := MerchantRules.ask_text(ask)
	var label := HomeUi.text(card, "", Rect2(left, 4, card.size.x - left - 6.0, 28), 14, INK, INK, 0, "AskText")
	if narrow:  # com o pedido da oficina ao lado, o desenho e uma palavra bastam
		text = text.trim_prefix("algo com ").trim_prefix("algo ")
	var words := HomeText.fit(label, text.left(1).to_upper() + text.substr(1), card.size.x - left - (4.0 if narrow else 6.0), [15, 14, 13, 12] as Array[int], 1)
	var two := int(words.lines) > 1
	label.position.y = 3.0 if two else 7.0
	label.size.y = 30.0 if two else 20.0
	_gain(card, "star", "+%d" % int(Database.merchant.stars.ask), Vector2(left + (card.size.x - left - 6.0) / 2.0 - 20.0, 31))


func _gain(host: Control, icon: String, text: String, at: Vector2) -> void:
	SeedBox.pic(host, MarketStall.art("star_on.png") if icon == "star" else QuestArt.icon(icon), Rect2(at + Vector2(-2, 0), Vector2(19, 19)), "GainIcon")
	var label := HomeUi.text(host, text, Rect2(at + Vector2(18, -1), Vector2(30, 18)), 14, GOLD_INK if icon == "star" else INK, INK, 0, "Gain")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


func _wood_card(rect: Rect2, id: String) -> void:
	var view := GameState.cart_order_view(id)
	var ready := GameState.order_error(id) == ""
	var card := _card(_body, rect, "Order_" + id, ready)
	var lines: Array = view.lines
	var px := 30.0 if lines.size() == 1 else 26.0
	var left := (rect.size.x - lines.size() * (px + 14.0)) / 2.0 - (7.0 if lines.size() == 1 else 0.0)
	for i in lines.size():
		SeedBox.pic(card, MarketStall.item_art(str(lines[i].icon)), Rect2(left + i * (px + 14.0), 3, px, px), "Line_%d" % i)
		var have := HomeUi.text(card, "%d/%d" % [mini(int(lines[i].have), int(lines[i].count)), int(lines[i].count)], Rect2(left + i * (px + 14.0) + px + 1.0, 10, 28, 18), 13, GREEN_INK if ready else SOFT, INK, 0, "Have_%d" % i)
		have.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if ready:
		HomeUi.text(card, "Entregar!", Rect2(0, 32, rect.size.x, 18), 14, GREEN_INK, INK, 0, "Ready")
	else:
		_gain(card, "coin", "+%d" % int(view.coins_now), Vector2(rect.size.x / 2.0 - 20.0, 33))
	_button(card, func() -> void:
		if not dancing: stall.deliver_wood(id), "WoodTap")


func _button(host: Control, action: Callable, node_name: String) -> void:
	var tap := BagUi.plain_button(action)
	tap.name = node_name
	tap.custom_minimum_size = Vector2.ZERO
	tap.size = host.size
	host.add_child(tap)


## Tocar na encomenda: ele conta as pistas.
func _on_closed(data: Dictionary) -> void:
	if dancing:
		return
	Haptics.tap()
	for lid: Control in _lids:
		_pop(lid)
	var clues := PackedStringArray()
	for lid: Dictionary in data.lids:
		if str(lid.id) == "" and str(lid.hint) != "":
			clues.append(str(lid.hint))
	stall._say("Uma pista: %s!" % " e ".join(clues) if not clues.is_empty() else "Me traz pratos que a gente descobre!")


## Tocar num pedido: ele diz o que quer; quem não tem prato para isso vai à cozinha.
func _on_ask(index: int) -> void:
	if dancing:
		return
	Haptics.tap()
	_pop(_asks[index])
	for dish: Dictionary in GameState.merchant_shelf():
		if index in dish.asks:
			_choose(str(dish.item))
			return
	stall._say("Quero %s! Faz na cozinha e me traz." % str(_asks[index].get_meta("text")))


func _pop(node: Control) -> void:
	_move(node, "pop", 260, func(piece: Control, p: float) -> void:
		piece.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.4, 1.0], [1.0, 1.07, 1.0], p)), HomeAnim.EASE_OUT)


# --- Os pratos prontos ---------------------------------------------------------------------

func _fill_shelf(fresh: bool) -> void:
	var shelf := GameState.merchant_shelf()
	var list: Array[Dictionary] = []
	var found := false
	for dish: Dictionary in shelf:
		found = found or str(dish.item) == picked
	if not found:
		picked = ""
	for dish: Dictionary in shelf:
		var parts: Array[Texture2D] = []
		for id: String in DishRules.distinct(dish.ingredients):
			parts.append(ingredient_art(id))
		var chosen := str(dish.item) == picked
		list.append({"id": str(dish.item), "icon": MarketStall.item_art(str(dish.item)), "name": "" if chosen else _short_name(dish), "parts": parts, "give": chosen,
			"selected": chosen, "count": "×%d" % int(dish.qty) if int(dish.qty) > 1 else "", "seal": "Pediu" if not dish.asks.is_empty() else ("Novo" if dish["new"] else "")})
	list.append({"id": "cook", "icon": load("res://assets/sprites/ui/kitchen/tab_cook.png"), "name": "Cozinhar", "note": "outro prato" if not list.is_empty() else "um prato"})
	_shelf_name.text = "Seus pratos prontos" if not shelf.is_empty() else "Nenhum prato pronto ainda"
	_pager.fill(list, fresh)
	for i in _asks.size():
		var glow := false
		for dish: Dictionary in shelf:
			glow = glow or (str(dish.item) == picked and i in dish.asks)
		(_asks[i].get_node("Paper") as NinePatchRect).texture = MarketStall.art("paper_gold.png" if glow else "paper.png")


## Os desenhos já dizem do que ele é feito: no cartão fica só "Papinha"; prato com nome próprio (Omelete) fica inteiro.
static func _short_name(dish: Dictionary) -> String:
	var whole := Database.item_name(str(dish.item))
	return whole.get_slice(" de ", 0).trim_suffix(" da vovó") if not (dish.ingredients as Array).is_empty() else whole


func _on_dish(id: String) -> void:
	if dancing or stall.closing:
		return
	if id == "cook":
		stall._leave_to({"kitchen": ""})
	elif id == picked:
		_give(id)
	else:
		_choose(id)


func _choose(id: String) -> void:
	Haptics.tap()
	picked = id
	_fill_shelf(false)
	_pager.show_id(id)
	for i in _asks.size():
		for dish: Dictionary in GameState.merchant_shelf():
			if str(dish.item) == id and i in dish.asks:
				_pop(_asks[i])
	stall._say("%s? Posso provar?" % Database.item_name(id))
	stall._cheer(false)


# --- Dar o prato ------------------------------------------------------------------------------

func _give(id: String) -> void:
	var card := _pager.card(id)
	var from := _spot_of(card) + Vector2(47, 30) if card != null else Vector2(180, 330)
	var hud := stall._hud()
	var error := stall.quietly(func() -> String: return GameState.give_dish(id))
	if error != "":
		stall._say(error + ".")
		refresh()
		return
	Haptics.success()
	var result := GameState.merchant_result
	var coins := int(result.coins)
	for level: Dictionary in result.levels:
		coins += int(level.rewards.get("coins", 0))
	picked = ""
	_dance(result, from, hud, coins)


func _spot_of(node: Control) -> Vector2:
	return get_global_transform().affine_inverse() * node.get_global_transform().origin


func _to_stage(point: Vector2) -> Vector2:
	return get_global_transform() * point


## Corta tudo e mostra o estado de agora.
func skip() -> void:
	if not dancing:
		return
	_run += 1
	dancing = false
	_anim.clear()
	stall.hold_for_dance(false)
	stall.drop_guest()
	MissionFx.of(stall).clear()
	var hud := stall._hud()
	if hud != null: hud.release_all()
	for old: Node in _show.get_children():
		_show.remove_child(old)
		old.queue_free()
	_show.modulate.a = 1.0
	_strip.scale = Vector2.ONE
	refresh()
	stall._say(stall._opening_line())


func _later(ms: float, act: Callable) -> void:
	var run := _run
	if ms <= 0.0 or not is_inside_tree():
		act.call()
		return
	get_tree().create_timer(ms / 1000.0).timeout.connect(func() -> void:
		if run == _run and dancing and not stall.closing: act.call())


func _dance(result: Dictionary, from: Vector2, hud: Hud, coins: int) -> void:
	_run += 1
	dancing = true
	stall.hold_for_dance(true)
	if Motion.reduced or not is_inside_tree():
		_verdict(result, false)
		stall._say(str(result.line))
		dancing = false
		refresh()
		dancing = true
		_pager.visible = false
		_shelf_name.visible = false
		_later(2600.0, skip)
		return
	if hud != null: hud.hold_coins(coins)
	var fx := MissionFx.of(stall)
	var mouth := stall._global(stall._person.position + stall._person.size * Vector2(0.5, 0.42))
	var eaten := _pager.card(str(result.item))
	if eaten != null: eaten.modulate.a = 0.35
	fx.fly(MarketStall.item_art(str(result.item)), _to_stage(from), mouth, 74.0, 520.0, 60.0, func() -> void: stall._cheer(true))
	stall._say("Deixa eu provar...")
	var clock := 760.0
	_later(clock, func() -> void:
		stall._say(str(result.line))
		stall._cheer(MerchantRules.total(result.reasons) >= 3))
	clock += 500.0
	# 1. Os pedidos que ele fez.
	for order in result.met.size():
		var index := int(result.met[order])
		_later(clock, func() -> void:
			if index < _asks.size():
				(_asks[index].get_node("Paper") as NinePatchRect).texture = MarketStall.art("paper_gold.png")
				_pop(_asks[index])
				var middle := _to_stage(_spot_of(_asks[index]) + Vector2(27, _asks[index].size.y / 2.0))
				fx.stamp(middle, 42.0, order, false)
				Haptics.tap())
		clock += 520.0
	# 2. A encomenda fechada.
	clock = _dance_closed(result, clock, fx)
	# 3. Por que ganhou, uma linha por vez, e o total.
	_later(clock, func() -> void: _verdict(result, true))
	clock += 500.0 + result.reasons.size() * REASON_MS
	# 4. As estrelas voam uma a uma para os lugares delas; moedas na conta.
	_later(clock, func() -> void:
		if hud != null and is_instance_valid(hud):
			fx.coins(coins, stall._global(stall._hand()), hud.coins_target(), 1.0, hud.release_coins, hud.flash_coins))
	clock = _dance_stars(int(result.gain), clock, fx)
	if not result.levels.is_empty():
		_later(clock, func() -> void: _level_up(result.levels))
		clock += 2300.0
	_later(clock + 500.0, skip)


## Cada estrela sai do total, voa e acende o próximo lugar. Encheu: o número do nível troca e a fileira recomeça.
func _dance_stars(gain: int, clock: float, fx: MissionFx) -> float:
	var step := clampf(1500.0 / maxi(1, gain), 110.0, 230.0)
	var count := _stars
	for n in gain:
		var before := MerchantRules.progress(count)
		count += 1
		var target := count
		if bool(before.last):
			_later(clock, func() -> void: _dress_strip(target))
			continue
		_later(clock, _send_star.bind(int(before.have), target, fx))
		clock += step
		if int(before.left) == 1:
			clock += 480.0
			_later(clock, _next_level.bind(target, fx))
			clock += 700.0
	return clock + 700.0


func _send_star(index: int, target: int, fx: MissionFx) -> void:
	var slot := _slots[index]
	fx.fly(MarketStall.art("star_on.png"), _to_stage(Vector2(303, SHELF_Y + 70.0)), _to_stage(_spot_of(slot) + slot.size / 2.0), 30.0, 420.0, 34.0, func() -> void:
		if not dancing or index >= _slots.size():
			return
		_stars = target
		_total.text = str(target)
		_light(index, true)
		_pop_big(_slots[index])
		_strip_left.text = _left_text(MerchantRules.progress(target)) if index < _slots.size() - 1 else "Subiu de nível!"
		Haptics.tap())


func _next_level(target: int, fx: MissionFx) -> void:
	_dress_strip(target)
	_strip_left.text = "Subiu de nível!"
	var medal := _medal.get_parent() as Control
	_pop_big(medal)
	fx.sparks(_to_stage(_spot_of(medal) + medal.size / 2.0), 12, 60.0)
	Haptics.success()
	_later(640.0, func() -> void: _strip_left.text = _left_text(MerchantRules.progress(_stars)))


func _pop_big(node: Control) -> void:
	_move(node, "pop", 320, func(piece: Control, p: float) -> void:
		piece.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.35, 1.0], [0.6, 1.5, 1.0], p)), HomeAnim.EASE_OUT)


## Por que ele deu essas estrelas, no lugar da prateleira: uma plaquinha por motivo, e o total na estrela grande.
func _verdict(result: Dictionary, animate: bool) -> void:
	for old: Node in _show.get_children():
		_show.remove_child(old)
		old.queue_free()
	_pager.visible = false
	_shelf_name.visible = false
	var card := _card(_show, Rect2(12, SHELF_Y + 2.0, 336, 138), "VerdictCard")
	if animate:
		_move(card, "in", 260, func(piece: Control, p: float) -> void: piece.scale = Vector2.ONE * lerpf(0.86, 1.0, p), MarketStall.BACK)
	HomeUi.text(card, "Estrelas deste prato", Rect2(12, 5, 238, 18), 14, SOFT, INK, 0, "Title")
	var reasons: Array = result.reasons
	var rows := ceili(reasons.size() / 2.0)
	var tall := minf(34.0, 106.0 / rows)
	var top := 25.0 + (106.0 - rows * tall) / 2.0
	for i in reasons.size():
		var reason: Dictionary = reasons[i]
		var worth := int(reason.stars)
		var alone := i == reasons.size() - 1 and i % 2 == 0
		var pill := HomeUi.patch(card, Rect2(10.0 + (61.0 if alone else (i % 2) * 122.0), top + (i / 2) * tall, 118, tall - 3.0), Color("ffe9a8") if worth > 0 else Color("e6d6b8"), 11)
		pill.name = "Reason_" + str(reason.id)
		pill.pivot_offset = pill.size / 2.0
		var left := 7.0
		if reason.has("icon"):
			SeedBox.pic(pill, ingredient_art(str(reason.icon)), Rect2(4, (pill.size.y - 20.0) / 2.0, 20, 20), "Icon")
			left = 26.0
		var text := HomeUi.text(pill, "", Rect2(left, 0, 80.0 - left, pill.size.y - 1.0), 13, INK if worth > 0 else SOFT, INK, 0, "Text")
		HomeText.fit(text, str(reason.text), 82.0 - left, [13, 12] as Array[int], 1)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var count := HomeUi.text(pill, "+%d" % worth, Rect2(74, 0, 24, pill.size.y - 1.0), 14, GOLD_INK if worth > 0 else SOFT, INK, 0, "Count")
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		SeedBox.pic(pill, MarketStall.art("star_on.png" if worth > 0 else "star_off.png"), Rect2(98, (pill.size.y - 17.0) / 2.0, 17, 17), "Star")
		_show_in(pill, i, animate)
	var total := _put(Control.new(), card, "Total")
	total.position = Vector2(256, 30)
	total.size = Vector2(72, 80)
	total.pivot_offset = total.size / 2.0
	SeedBox.pic(total, MarketStall.art("star_on.png"), Rect2(0, 0, 72, 72), "Star")
	HomeUi.text(total, "+%d" % int(result.gain), Rect2(0, 18, 72, 38), 27, Color.WHITE, Color("8a4a05"), 8, "TotalStars")
	_show_in(total, reasons.size(), animate)


func _show_in(node: Control, order: int, animate: bool) -> void:
	if not animate:
		return
	node.modulate.a = 0.0
	_move(node, "in", 260, func(piece: Control, p: float) -> void:
			piece.modulate.a = minf(1.0, p * 3.0)
			piece.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.6, 1.0], [0.4, 1.15, 1.0], p)), HomeAnim.EASE_OUT, 120.0 + order * REASON_MS)


func _dance_closed(result: Dictionary, clock: float, fx: MissionFx) -> float:
	var closed: Dictionary = result.closed
	if closed.is_empty() or _lids.is_empty():
		return clock
	for index: int in closed.opened:
		var id := str(_closed_id(result, index))
		_later(clock, _open_lid.bind(index, id, fx))
		clock += 760.0
	if not closed.missed.is_empty() and not bool(closed.solved):
		_later(clock, func() -> void:
			if _misses.has_node("Tip"): _dress_misses([])
			_note_misses(closed.missed, fx))
		clock += 480.0 + closed.missed.size() * 120.0
	if int(closed.hint) >= 0:
		var index := int(closed.hint)
		_later(clock, func() -> void:
			var fresh := GameState.merchant_closed()
			if index < _lids.size() and not fresh.is_empty():
				_dress_lid(_lids[index], "", str(fresh.lids[index].hint))
				_shake(_lids[index])
				_pop(_lids[index].get_node("Hint")))
		clock += 700.0
	if bool(closed.solved):
		_later(clock, _solved.bind(closed, fx))
		clock += 2600.0
	return clock


## O id de uma tampa que abriu agora (com a encomenda resolvida ela já saiu do estado).
func _closed_id(result: Dictionary, index: int) -> String:
	return str(result.closed.items[index])


func _shake(node: Control) -> void:
	node.pivot_offset = node.size / 2.0
	_move(node, "shake", 420, func(piece: Control, p: float) -> void:
		piece.rotation = 0.09 * sin(p * TAU * 3.0) * (1.0 - p), HomeAnim.LINEAR)


func _open_lid(index: int, id: String, fx: MissionFx) -> void:
	if index >= _lids.size():
		return
	var spot := _lids[index]
	_shake(spot)
	_later(330.0, func() -> void:
		var cover := spot.get_node("Cover") as Control
		var home := cover.position
		_dress_lid(spot, id, "")
		cover.visible = true
		var food := spot.get_node("Food") as Control
		food.pivot_offset = food.size / 2.0
		_move(cover, "open", 420, func(piece: Control, p: float) -> void:
			piece.position = home + Vector2(18.0 * p, -46.0 * p)
			piece.rotation = 0.7 * p
			piece.modulate.a = 1.0 - p, HomeAnim.EASE_OUT)
		_move(food, "open", 420, func(piece: Control, p: float) -> void:
			piece.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.5, 1.0], [0.5, 1.2, 1.0], p)), HomeAnim.EASE_OUT)
		fx.sparks(_to_stage(_spot_of(spot) + Vector2(spot.size.x / 2.0, 22)), 8, 44.0)
		Haptics.success())


func _note_misses(ids: Array, fx: MissionFx) -> void:
	var old := GameState.merchant_closed().get("misses", []) as Array
	_dress_misses(old)
	for i in ids.size():
		var icon := _misses.get_node_or_null("Miss_" + str(ids[i])) as Control
		if icon == null:
			continue
		icon.modulate.a = 0.0
		fx.fly(ingredient_art(str(ids[i])), stall._global(stall._person.position + stall._person.size * Vector2(0.5, 0.42)), _to_stage(_spot_of(icon) + Vector2(11, 11)), 26.0, 460.0, 30.0,
			func() -> void:
				if is_instance_valid(icon): icon.modulate.a = 0.75, i * 110.0)


## Acertou todos no mesmo prato: quem encomendou aparece ao lado do balcão, feliz.
func _solved(closed: Dictionary, fx: MissionFx) -> void:
	var who := str(closed.client)
	var name_of := str(CLIENT_NAMES.get(who, "ela"))
	stall._say(name_of.left(1).to_upper() + name_of.substr(1) + " amou!")
	stall.show_guest(who)
	var card := _body.get_node_or_null("ClosedOrder") as Control
	if card != null:
		_later(300.0, func() -> void:
			if not card.has_node("Worth"): return
			var worth := card.get_node("Worth") as Control
			_pop_big(worth)
			fx.sparks(_to_stage(_spot_of(worth) + worth.size / 2.0), 10, 44.0)
			Haptics.tap())
		_later(1000.0, func() -> void: fx.stamp(_to_stage(CLOSED.position + Vector2(177, 60)), 84.0))
	fx.hearts(8, stall._global(Vector2(stall._v.x * 0.72, stall._y - 120.0)), 120.0)


## Subiu de nível: faixa dourada no próprio balcão, com o que ganhou. Nada escurece.
func _level_up(levels: Array) -> void:
	for old: Node in _show.get_children():
		_show.remove_child(old)
		old.queue_free()
	var card := _card(_show, Rect2(12, SHELF_Y + 2.0, 336, 142), "LevelUpCard", true)
	_move(card, "in", 340, func(piece: Control, p: float) -> void: piece.scale = Vector2.ONE * lerpf(0.7, 1.0, p), MarketStall.BACK)
	HomeUi.text(card, "Nível %d!" % (int(levels[-1].level) + 1), Rect2(12, 12, 312, 32), 27, INK, INK, 0, "Title")
	HomeUi.text(card, "Você ganhou", Rect2(12, 43, 312, 20), 15, SOFT, INK, 0, "Name")
	var all := {"coins": 0, "items": {}}
	for level: Dictionary in levels:
		all.coins = int(all.coins) + int(level.rewards.get("coins", 0))
		for id: String in level.rewards.get("items", {}):
			all.items[id] = int(all.items.get(id, 0)) + int(level.rewards.items[id])
	var list := _reward_list(all)
	var wide := minf(84.0, 320.0 / list.size())
	for i in list.size():
		var spot := _put(Control.new(), card, "Reward_%d" % i)
		spot.position = Vector2(168.0 - list.size() * wide / 2.0 + i * wide, 66)
		spot.size = Vector2(wide, 60)
		spot.pivot_offset = spot.size / 2.0
		SeedBox.pic(spot, list[i].icon, Rect2(8, 6, 42, 42), "Icon")
		HomeUi.text(spot, "+" + str(list[i].text), Rect2(53, 14, 38, 26), 18, INK, INK, 0, "Text").horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_show_in(spot, i, true)
	stall._say("Você está ficando bom nisso!")
	stall._cheer(true)
	MissionFx.of(stall).sparks(_to_stage(Vector2(180, SHELF_Y + 30.0)), 14, 120.0)
	Haptics.big()


# --- Níveis ---------------------------------------------------------------------------------------

func _levels_page() -> void:
	var now := GameState.merchant_level()
	var levels: Array = Database.merchant.levels
	var cell_size := Vector2(165, 44)
	for i in levels.size():
		var current := i == int(now.level)
		var got := i <= int(now.level)
		var row := _card(_body, Rect2(Vector2(12.0 + (i / 5) * 171.0, CLOSED.position.y + (i % 5) * 48.0), cell_size), "Level_%d" % (i + 1), current)
		var disc := HomeUi.patch(row, Rect2(8, 6, 32, 32), Color.WHITE, 16)
		disc.add_theme_stylebox_override("panel", SeedBox._pill(Color("f2b63c") if got else Color("d9c4a0"), 16, Color("9a5a12") if got else Color("b39a72"), 2))
		HomeUi.text(disc, str(i + 1), Rect2(0, 0, 32, 30), 18, Color.WHITE, Color("7a3f08") if got else Color("9a835e"), 5, "Number")
		if current:
			HomeUi.text(row, "Você está aqui", Rect2(44, 12, 114, 20), 14, GREEN_INK, INK, 0, "State")
			continue
		if got:
			HomeUi.text(row, "Conseguiu!", Rect2(44, 12, 114, 20), 14, SOFT, INK, 0, "State")
			continue
		SeedBox.pic(row, MarketStall.art("star_on.png"), Rect2(44, 12, 20, 20), "Star")
		HomeUi.text(row, str(int(levels[i].at)), Rect2(65, 12, 30, 20), 14, INK, INK, 0, "At").horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var list := _reward_list(levels[i].get("rewards", {}))
		for n in list.size():
			SeedBox.pic(row, list[n].icon, Rect2(159.0 - (list.size() - n) * 22.0, 11, 22, 22), "Prize_%d" % n)
	var y := CLOSED.position.y + 5 * 48.0
	var taste := _card(_body, Rect2(12, y, 336, 106), "Tastes")
	HomeUi.text(taste, "Ele adora", Rect2(12, 3, 312, 18), 14, SOFT, INK, 0, "Title")
	var known := GameState.merchant_known()
	var ids: Array = Database.dishes.ingredients.keys()
	for i in ids.size():
		var id := str(ids[i])
		var cell := 40.0
		var at := Vector2(8.0 + (i % 8) * cell, 20.0 + (i / 8) * 40.0)
		var spot := _put(Control.new(), taste, "Taste_" + id)
		spot.position = at
		spot.size = Vector2(cell, 40)
		var pic := SketchPic.new(spot, Rect2(6, 0, 28, 28), "Picture")
		pic.dress(ingredient_art(id), 1.0 if known.has(id) else 0.0)
		if bool(known.get(id, false)):
			SeedBox.pic(spot, QuestArt.icon("heart"), Rect2(24, 18, 16, 16), "Loved")
