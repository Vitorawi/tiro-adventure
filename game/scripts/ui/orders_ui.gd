class_name OrdersUi
extends RefCounted
## Encomendas da Vila e contratos da banca no visual "madeira ilustrada": moldura de cipó com a faixa de pergaminho no topo,
## uma pílula creme (clientes ou nível da banca) e a lista de cartões que rola (barra fina à direita) dentro do papel; embaixo,
## separada, a tábua fixa com "Entrega" (um cartãozinho por ingrediente do pedido escolhido) e "Prêmio total" + o botão verde.
## As imagens `delivery_*.png` vêm de `tools/delivery_art.gd` (~3x o tamanho final: os NinePatch usam escala 1/3, então moram
## num Control comum). Só monta; as regras (entregar, recarga, requisitos) ficam no `GameState`.
## Nós preservados: `OrderBoard`/`ContractBoard`, `OrderGrid` (a lista), `Order_<id>`, `OrderMissionBadge`, `OrderMission_<missão>`,
## `OrderDetail` (a tábua), `DeliverOrder`/`Locked_DeliverOrder`, `CustomerSummary`, `Customer_<npc>`, `OrdersHelp`, `UpgradeStall`.

const FRAME_MARGINS := Vector4i(374, 474, 374, 212)  # esq, topo, dir, base do NinePatch da moldura (px guardados, 3x)
const IN_L := 38.0       # borda da moldura até o creme (px exibidos)
const IN_R := 38.0
const IN_T := 100.0      # topo da moldura até o creme (abaixo da faixa)
const IN_B := 22.0
const GAP := 6.0
const CARD_H := 90.0
const CARD_PAD := 10.0
const TOP_H := 44.0      # pílula do topo (alvo de toque inteiro)
const ICON := 32.0       # cada ingrediente: 32 px inteiros (pixel nítido), com espaço próprio
const ICON_GAP := 4.0
const NAME_H := 28.0
const REWARD := Vector2(70.0, 30.0)
const BOARD_INSET := 10.0
const BOARD_EST := 170.0  # altura estimada da tábua (para o quanto da lista cabe)
const PRIZE_W := 140.0
const NEED := Vector2(46.0, 76.0)
const MIN_LIST := 100.0
const GOLD := Color("e8a33a")
const AREA_BG := Color("9a5a36")
const AREA_EDGE := Color("c17b48")


static func tex(file: String) -> Texture2D:
	return load(HomeUi.DIR + "delivery_" + file + ".png") as Texture2D


# --- Tela ----------------------------------------------------------------------------------

static func build_cart() -> Control:
	return ProjectUi.wood_sheet(SheetBuilder.LiveBox.new(func(box: VBoxContainer) -> void:
		box.name = "CartBoard"
		var ids := GameState.cart_order_ids()
		if ids.is_empty():
			box.add_child(StepCardUi.wood(GameState.shop_error("week_cart"), 18))
			return
		ProgressionUi.npc_header(box, "merchant", "Encomendas de hoje", false, true, 48.0)
		for id: String in ids:
			_cart_order(box, id)
		var shop := StepCardUi.wood("À venda", 20)
		shop.name = "CartShop"
		box.add_child(shop)
		var offer := GameState.shop_pack("cart_offer")
		var ids_for_sale := GameState.shop_items("week_cart")
		var discounted := ""
		if "cart_offer" in ids_for_sale and GameState.shop_daily_left("cart_offer") > 0:
			for id: String in ids_for_sale:
				var pack := GameState.shop_pack(id)
				if pack.get("items", {}) == offer.get("items", {}) and int(pack.price) > int(offer.price):
					discounted = id
					break
		for id: String in ids_for_sale:
			if id == "cart_offer" and discounted != "":
				continue
			box.add_child(SellUi.cart_buy_row("cart_offer" if id == discounted else id, GameState.cart_day()))))


static func _cart_order(box: VBoxContainer, id: String) -> void:
	var data: Dictionary = Database.progression.cart_catalog[id]
	var view := GameState.cart_order_view(id)
	var card := StepCardUi.inner_card(box, "Order_" + id, Vector4i(10, 7, 10, 8))
	var head := UiKit.hbox(6)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(head)
	var title := StepCardUi.wood(str(data.name), 17)
	title.name = "OrderName"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	head.add_child(title)
	if bool(view.special):
		head.add_child(_special_seal())
	for index in view.lines.size():
		card.add_child(_cart_line(view.lines[index], index))
	var foot := UiKit.hbox(6)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(foot)
	foot.add_child(_reward_box(int(view.coins_now)))
	var mult := float(view.get("mult", 1.0))
	if mult > 1.001:
		var percent := roundi((mult - 1.0) * 100.0)
		var chip := StepCardUi.wood_chip(UiKit.ui_icon("rare_star"), "+%d%%" % percent, "have", Callable(), "StarBonus")
		foot.add_child(chip)
	foot.add_child(SellUi.spacer())
	var trick := str(data.get("trick", ""))
	if trick != "" and not GameState.cart_order_offer(id).is_empty():
		var tip := StepCardUi.wood("+%d · %s" % [int(data.tip), Database.progression.tricks[trick].name], 14)
		tip.name = "TipNote"
		foot.add_child(tip)
	var reason := GameState.order_error(id)
	if reason != "":
		var status := StepCardUi.lock_note(reason)
		status.name = "CartOrderStatus"
		status.set_meta("reason", reason)
		card.add_child(status)
		return
	var day := GameState.cart_day()
	var deliver := StepCardUi.go_button("Entregar", _offer_cart_trick.bind(id, day))
	deliver.name = "DeliverOrder"
	card.add_child(deliver)


## Uma linha do pedido: ícone do tipo de prato, ×N, o ingrediente-chave (se pedir) e o "tem/precisa". Toque = "Como fazer".
static func _cart_line(line: Dictionary, index: int) -> Control:
	var ok := int(line.have) >= int(line.count)
	var result := BagUi.plain_button(TaskHelp.open.bind("item", str(line.icon), int(line.count)))
	result.name = "CartLine_%d" % index
	result.custom_minimum_size = Vector2(0.0, 44.0)
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := UiKit.hbox(6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.add_child(row)
	StepCardUi.stretch(row)
	var holder := Control.new()
	holder.name = "Picture"
	holder.custom_minimum_size = Vector2(40.0, 40.0)
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := SellUi.item_icon(str(line.icon))
	holder.add_child(icon)
	icon.position = (holder.custom_minimum_size - icon.size) / 2.0
	row.add_child(holder)
	var amount := StepCardUi.wood("×%d" % int(line.count), 18)
	amount.name = "Amount"
	row.add_child(amount)
	if str(line.with) != "":
		var chip := StepCardUi.wood_chip(Database.item_icon(str(line.with_icon)), "com " + str(line.with_name).to_lower(), "", Callable(), "WithChip")
		row.add_child(chip)
	row.add_child(SellUi.spacer())
	var count := pill("green" if ok else "orange", Vector2(42.0, 20.0), 65, 65, "Count")
	count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var label := MissionUi.text("%d/%d" % [int(line.have), int(line.count)], 12, Palette.WOOD_CREAM, 3)
	label.name = "CountLabel"
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	count.add_child(label)
	label.position = Vector2.ZERO
	label.size = Vector2(42.0, 18.0)
	row.add_child(count)
	return result


## Selo dourado dos pedidos especiais da carroça.
static func _special_seal() -> Control:
	var panel := PanelContainer.new()
	panel.name = "SpecialSeal"
	var style := StyleBoxFlat.new()
	style.bg_color = Color("f6cf5c")
	style.border_color = Color("b8862b")
	style.set_border_width_all(2)
	style.set_corner_radius_all(15)
	style.content_margin_left = 8.0
	style.content_margin_right = 10.0
	style.content_margin_top = 2.0
	style.content_margin_bottom = 2.0
	panel.add_theme_stylebox_override("panel", style)
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := UiKit.hbox(4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var star := UiKit.icon(UiKit.ui_icon("rare_star"), 20)
	star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_child(star)
	row.add_child(StepCardUi.wood("Especial", 14))
	panel.add_child(row)
	return panel


static func _offer_cart_trick(id: String, day: int) -> void:
	var offer := GameState.cart_order_offer(id)
	if day == GameState.cart_day() and not offer.is_empty():
		MealUi.offer_trick(offer, func(success: Dictionary) -> void:
			_finish_cart_order(id, day, success)
			Places.open("farm", "week_cart"))
	else:
		_finish_cart_order(id, day, {})


static func _finish_cart_order(id: String, day: int, offer: Dictionary) -> void:
	var tip := int(offer.get("tip", 0)) if offer == GameState.cart_order_offer(id) else 0
	var paid := int(GameState.cart_order_view(id).coins_now)  # antes da baixa: depois o prato já saiu do estoque
	var error := GameState.fulfill_order(id, offer, day)
	if error != "":
		Events.toast_requested.emit(error)
		return
	Events.items_gained.emit({}, paid + tip, Vector2(-1, -1))
	Haptics.success()
	if tip > 0:
		Events.toast_requested.emit("Gorjeta do cliente · +%d moedas" % tip)


static func _screen() -> Vector2:
	return (Engine.get_main_loop() as SceneTree).root.get_visible_rect().size


static func _customers() -> Array[String]:
	var seen: Array[String] = []
	for id: String in Database.progression.orders:
		var customer := str(Database.progression.orders[id].get("customer", ""))
		if customer != "" and not customer in seen and GameState.requirement_error(Database.progression.orders[id].get("requirements", {})) == "":
			seen.append(customer)
	return seen


static func _help(seen: Array[String]) -> void:
	var content := UiKit.vbox(8)
	content.add_child(UiKit.label("Sem prazo. Pedidos com ! ajudam uma missão."))
	for customer in seen:
		content.add_child(MarketUi.customer_row(customer))
	MarketUi.next_order(content, "neighbors")
	content.add_child(UiKit.soft("Voltar às encomendas", func() -> void: Events.sheet_requested.emit("Encomendas", MarketUi.orders())))
	Events.sheet_requested.emit("Sobre as encomendas", content)


## Rostinho redondo do cliente.
static func _face(npc_id: String, px: float) -> TextureRect:
	var face := TextureRect.new()
	face.name = "Face"
	face.texture = ProgressionUi.npc_portrait(npc_id)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	face.custom_minimum_size = Vector2(px, px)
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return face


## Caixinha creme com a moeda desenhada e o valor do prêmio na parte clara.
static func _reward_box(coins: int) -> Control:
	var box := pill("reward", REWARD, 130, 60, "Reward")
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var amount := StationWood.text(str(coins), 15)
	amount.name = "RewardValue"
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	amount.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	amount.clip_text = true
	box.add_child(amount)
	var cap := REWARD.y * 130.0 / float(tex("reward").get_height())
	amount.position = Vector2(cap - 2.0, 0.0)
	amount.size = Vector2(REWARD.x - cap - 6.0, REWARD.y - 3.0)
	return box


static func _rank(id: String) -> int:
	if GameState.order_error(id) == "":
		return 0
	return 2 if GameState.progress.cooldown_left("order:" + id, GameState.now()) > 0 else 1


## Pílula ilustrada de altura fixa: as tampas (`cap_left`/`cap_right`, em px do arquivo) não esticam, só o miolo; nunca distorce.
static func pill(file: String, size: Vector2, cap_left: int, cap_right: int, node_name: String = "Pill") -> Control:
	var texture := tex(file)
	var host := Control.new()
	host.name = node_name
	host.custom_minimum_size = size
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var factor := float(texture.get_height()) / size.y
	var patch := NinePatchRect.new()
	patch.name = "Frame"
	patch.texture = texture
	patch.patch_margin_left = cap_left
	patch.patch_margin_right = cap_right
	patch.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	patch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	patch.scale = Vector2.ONE / factor
	patch.size = size * factor
	host.add_child(patch)
	host.resized.connect(func() -> void: patch.size = host.size * factor)
	return host


# --- Tábua ---------------------------------------------------------------------------------


# --- Tela v2 (casca `FramePanel`) ----------------------------------------------------------------

const DETAIL_H := 168.0   # tábua fixa da entrega
const TOP_PILL_H := 40.0
const STATUS_W := 72.0

## Encomendas dos vizinhos (`neighbors`) e contratos da banca (`contracts`): pílula de clientes/nível da banca, lista de cartões
## `cv_card` que rola e, fixa embaixo, a tábua com a entrega do pedido escolhido. Só monta; as regras ficam no `GameState`.
static func build(focus: String, channel: String) -> Control:
	var model := {"selected": focus, "scroll": 0, "focused": false}
	var live := SheetBuilder.LiveBox.new(func(box: VBoxContainer) -> void:
		var body := ShopV2.body(box, "ContractBoard" if channel == "contracts" else "OrderBoard")
		var ids := MarketUi.order_ids(channel)
		var refresh := func() -> void: (box as SheetBuilder.LiveBox).refresh()
		if focus != "" and focus in ids and not bool(model.focused):
			model.focused = true
			model.scroll = maxi(0, int(ids.find(focus) * (CARD_H + GAP)))
		if not str(model.selected) in ids:
			model.selected = ids[0] if not ids.is_empty() else ""
		var cw := body.size.x - ShopV2.SIDE
		_top_row(body, channel, Rect2(ShopV2.SIDE, 0, cw, TOP_PILL_H))
		var y := TOP_PILL_H + 8.0
		var quests := MarketUi.mission_quests(str(model.selected)) if str(model.selected) != "" else ([] as Array[String])
		for quest_id in quests:
			_mission_line(body, quest_id, Rect2(ShopV2.SIDE, y, cw, 20))
			y += 22.0
		var show_detail := str(model.selected) != "" and (focus == "" or focus in ids)
		var list_bottom := body.size.y - (DETAIL_H + 8.0 if show_detail else 0.0)
		_list(body, ids, model, refresh, Rect2(ShopV2.SIDE, y, cw, list_bottom - y), channel, focus)
		if show_detail:
			_detail(body, str(model.selected), Rect2(ShopV2.SIDE - 3.0, body.size.y - DETAIL_H, cw + 6.0, DETAIL_H)))
	ShopV2.mount(live, "OrdersScreen", "Minha banca" if channel == "contracts" else "Encomendas")
	return live


## Pílula sob o título: clientes (rosto + nível, tocáveis) e o "?" ou, na banca, o nível dela e Montar/Ampliar.
static func _top_row(body: Control, channel: String, rect: Rect2) -> void:
	var row := ShopV2.plain(body, "CustomerSummary" if channel != "contracts" else "StallSummary", rect)
	var help_w := 0.0 if channel == "contracts" else 44.0
	var track := ShopV2.plain(row, "TopPill", Rect2(0, 0, rect.size.x - help_w - (4.0 if help_w > 0.0 else 0.0), rect.size.y))
	CookV2.box(track, "filter", Rect2(Vector2.ZERO, track.size), 50, track.size.y / 96.0, "Art")
	if channel == "contracts":
		var level := MarketUi.stall_level()
		var upgrade_w := 92.0 if level < 3 else 0.0
		ShopV2.label(track, "Banca · nível %d/3" % level, Rect2(10, 0, track.size.x - upgrade_w - 18.0, track.size.y), 15, "StallLevel", CookV2.INK, HORIZONTAL_ALIGNMENT_LEFT, 1, 14)
		if level < 3:
			var upgrade := "stall" if level == 0 else "stall_%d" % (level + 1)
			var button := ShopV2.yellow(track, "UpgradeStall", "Montar" if level == 0 else "Ampliar", Rect2(track.size.x - upgrade_w - 4.0, 4, upgrade_w, track.size.y - 8.0), func() -> void:
				Events.sheet_requested.emit(str(Database.progression.upgrades[upgrade].name), ProgressionUi.purchase(upgrade)))
			button.set_meta("upgrade", upgrade)
		return
	var seen := _customers()
	if seen.is_empty():
		ShopV2.label(track, "Pedidos dos vizinhos", Rect2(8, 0, track.size.x - 16.0, track.size.y), 15, "Empty", CookV2.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER, 1, 14)
	var seg := track.size.x / maxf(1.0, float(seen.size()))
	for index in seen.size():
		var customer := seen[index]
		var button := ShopV2.tap(track, "Customer_" + customer, Rect2(index * seg + 2.0, 2, seg - 4.0, track.size.y - 4.0), func() -> void:
			Events.sheet_requested.emit(str(Database.npcs[customer].name), MarketUi.customer_info(customer)))
		button.tooltip_text = MarketUi.customer_text(customer)
		var face := button.get_node("Face") as Control
		var text := "Nv. %d" % GameState.progress.customer_level(customer)
		var total := 28.0 + 4.0 + CookPanel.text_width(text, 14)
		var left := (face.size.x - total) / 2.0
		var picture := _face(customer, 28.0)
		picture.custom_minimum_size = Vector2.ZERO
		picture.size = Vector2(28, 28)
		picture.position = Vector2(left, (face.size.y - 28.0) / 2.0)
		face.add_child(picture)
		ShopV2.label(face, text, Rect2(left + 32.0, 0, face.size.x - left - 32.0, face.size.y), 14, "Level", CookV2.INK, HORIZONTAL_ALIGNMENT_LEFT, 1, 12)
	var help := ShopV2.tap(row, "OrdersHelp", Rect2(rect.size.x - 36.0, (rect.size.y - 36.0) / 2.0, 36, 36), func() -> void: _help(seen))
	var face := help.get_node("Face") as Control
	CookV2.box(face, "ingredient", Rect2(Vector2.ZERO, face.size), 30, 0.2, "Art")
	CookV2.txt(face, "?", Rect2(Vector2.ZERO, face.size), 20, CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 14, 1, ShopV2.NONE, 0, "Mark")


## Linha fixa (não rola) com a missão que o pedido escolhido ajuda: "! Missão: ...".
static func _mission_line(body: Control, quest_id: String, rect: Rect2) -> void:
	var line := ShopV2.plain(body, "OrderMission_" + quest_id, rect)
	ShopV2.alert_badge(line, Vector2(10, rect.size.y / 2.0), 18.0).name = "MissionBadge"
	ShopV2.label(line, "Missão: " + str(Database.quests[quest_id].name), Rect2(24, 0, rect.size.x - 24.0, rect.size.y), 13, "MissionText", CookV2.INK, HORIZONTAL_ALIGNMENT_LEFT, 1, 12)


# --- Lista -------------------------------------------------------------------------------------

static func _list(body: Control, ids: Array[String], model: Dictionary, refresh: Callable, rect: Rect2, channel: String, focus: String) -> void:
	var shown_ids := ids if (focus == "" or focus in ids) else ([] as Array[String])
	var list := ShopV2.lane(body, rect, CARD_H + GAP, "Order", model)
	var grid_w := ShopV2.lane_width(rect.size.x)
	var holder := ShopV2.plain(list.content, "OrderGrid", Rect2(4, 4, grid_w, 10))
	var y := 0.0
	if focus != "" and not focus in ids:
		var data: Dictionary = Database.progression.orders[focus]
		ShopV2.label(holder, str(data.name), Rect2(0, 0, grid_w, 24), 17, "LockedName", CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 1, 14)
		var why := GameState.requirement_error(data.get("requirements", {}))
		var note := ShopV2.green(holder, "Locked_Order", "", Rect2(0, 30, grid_w, 46), TaskHelp.open.bind("order", focus), why)
		note.set_meta("reason", why)
		y = 84.0
	elif shown_ids.is_empty():
		var empty := ShopV2.label(holder, "Novos contratos chegam com a evolução da banca." if channel == "contracts" else "Os pedidos chegam depois da primeira colheita.", Rect2(0, 10, grid_w, 60), 16, "OrdersEmpty", CookV2.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER, 3, 14)
		empty.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		y = 80.0
	for id in shown_ids:
		var card := _card(holder, id, id == str(model.selected), Rect2(0, y, grid_w, CARD_H), func() -> void:
			model.selected = id
			refresh.call(), refresh)
		card.name = "Order_" + id
		y += CARD_H + GAP
	if channel == "contracts":
		y = _stall_footer(holder, y, grid_w)
	y = _next_footer(holder, y, grid_w, channel)
	holder.size.y = maxf(y, 10.0)
	ShopV2.finish_lane(list, holder.size.y + 8.0, model)


## Banca: texto do nível e o progresso da ampliação, no fim da lista.
static func _stall_footer(holder: Control, y: float, width: float) -> float:
	var level := MarketUi.stall_level()
	var text: String = ["Monte sua banca para receber contratos.", "Banca de bairro · primeiros contratos.", "Banca ampliada · novos produtos e materiais.", "Banca da vila · contratos especiais."][level]
	ShopV2.label(holder, text, Rect2(0, y, width, 34), 13, "StallText", CookV2.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER, 2, 12)
	y += 36.0
	if level < 3:
		var upgrade := "stall" if level == 0 else "stall_%d" % (level + 1)
		var need: Dictionary = Database.progression.upgrades[upgrade].get("requirements", {})
		var goal := int(need.get("stats", {}).get("contracts", 0))
		if goal > 0:
			var kinds := int(need.get("distinct_orders", {}).get("contracts", 0))
			var progress := "Próxima ampliação: %d/%d contratos · %d/%d tipos" % [mini(GameState.progress.stat("contracts"), goal), goal, mini(GameState.progress.distinct_orders("contracts"), kinds), kinds]
			ShopV2.label(holder, progress, Rect2(0, y, width, 34), 13, "StallProgress", CookV2.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER, 2, 12)
			y += 36.0
	return y


## "Próximo: nome · requisito" do primeiro pedido ainda fechado do canal (toque = "Como fazer").
static func _next_footer(holder: Control, y: float, width: float, channel: String) -> float:
	for id: String in Database.progression.orders:
		if MarketUi.is_contract(id) != (channel == "contracts"):
			continue
		var data: Dictionary = Database.progression.orders[id]
		var error := GameState.requirement_error(data.get("requirements", {}))
		if error == "":
			continue
		var note := ShopV2.tap(holder, "NextOrder", Rect2(0, y, width, 44), TaskHelp.open.bind("order", id))
		note.set_meta("reason", error)
		var face := note.get_node("Face") as Control
		CookV2.box(face, "pill_neutral", Rect2(Vector2.ZERO, face.size), 38, face.size.y / 77.0, "Art")
		ShopV2.lock_icon(face, Vector2(18, face.size.y / 2.0), 18.0)
		ShopV2.label(face, "Próximo: %s · %s" % [data.name, error], Rect2(32, 0, face.size.x - 40.0, face.size.y), 13, "Text", CookV2.INK, HORIZONTAL_ALIGNMENT_LEFT, 2, 12)
		return y + 52.0
	return y


# --- Cartão ------------------------------------------------------------------------------------

## Cartão do pedido: rosto do cliente e nome em cima; embaixo os ingredientes soltos, o prêmio e o estado (Preparar/Pronto/tempo).
static func _card(parent: Control, id: String, selected: bool, rect: Rect2, choose: Callable, refresh: Callable) -> Button:
	var data: Dictionary = Database.progression.orders[id]
	var button := ShopV2.tap(parent, "Order", rect, choose, true)
	var face := button.get_node("Face") as Control
	button.set_meta("selected", selected)
	ShopV2.card_art(face, Rect2(Vector2.ZERO, rect.size), selected)
	if selected:
		ShopV2.plain(face, "Selected", Rect2(Vector2.ZERO, rect.size))
	var w := rect.size.x
	var left := 10.0
	var customer := str(data.get("customer", ""))
	if customer != "":
		var picture := _face(customer, 28.0)
		picture.name = "Customer_" + customer
		picture.custom_minimum_size = Vector2.ZERO
		picture.size = Vector2(28, 28)
		picture.position = Vector2(left, 9.0)
		face.add_child(picture)
		left += 34.0
	var has_mission := not MarketUi.mission_quests(id).is_empty()
	var name_w := w - left - (30.0 if has_mission else 10.0)
	# Nome sempre em 14 px: o que não couber vira reticências (o nome inteiro aparece no detalhe).
	var shown := str(data.name)
	while shown.length() > 3 and CookPanel.text_width(shown, 14) > name_w - 2.0:
		shown = shown.substr(0, shown.length() - 2).strip_edges()
		if CookPanel.text_width(shown + "…", 14) <= name_w - 2.0:
			shown += "…"
			break
	var caption := ShopV2.label(face, shown, Rect2(left, 8, name_w, 30), 14, "Caption", CookV2.INK, HORIZONTAL_ALIGNMENT_LEFT, 1, 14)
	caption.tooltip_text = str(data.name)
	if has_mission:
		ShopV2.alert_badge(face, Vector2(w - 19.0, 22.0), 20.0).name = "OrderMissionBadge"
	# Embaixo: ingredientes (32 px inteiros), prêmio e estado.
	var ix := 10.0
	var holder := ShopV2.plain(face, "Ingredients", Rect2(ix, 46, 104, 36))
	var index := 0
	for item: String in data.inputs:
		var icon := CookV2.item(holder, item, Vector2(index * 36.0 + 18.0, 18.0), 32.0, "Need_" + item)
		icon.name = "Need_" + item
		index += 1
	var reward := ShopV2.pill(face, Rect2(ix + 110.0, 50, 62, 28), "gold", "", 14, "Reward")
	(reward.get_node("Text") as Label).queue_free()
	ShopV2.coin(reward, Vector2(14, 14), 18.0)
	CookV2.txt(reward, str(int(data.rewards.get("coins", 0))), Rect2(25, 0, 33, 28), 14, CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 12, 1, ShopV2.NONE, 0, "RewardValue")
	_status(face, id, Rect2(w - STATUS_W - 8.0, 49, STATUS_W, 30), refresh)
	return button


## Estado à direita: "Preparar" (vermelho, falta algo), "Pronto" (verde) ou o tempo da recarga (pílula com relógio).
static func _status(face: Control, id: String, rect: Rect2, refresh: Callable) -> void:
	var rank := _rank(id)
	if rank == 2:
		_cooldown(face, id, rect, refresh)
		return
	var holder := ShopV2.pill(face, rect, "have" if rank == 0 else "missing", "Pronto" if rank == 0 else "Preparar", 13, "Status")
	(holder.get_node("Text") as Label).name = "StatusLabel"


## Recarga: pílula com o relógio e o tempo, que anda sozinha e reconstrói a lista quando acaba.
static func _cooldown(face: Control, id: String, rect: Rect2, refresh: Callable) -> void:
	var holder := ShopV2.pill(face, rect, "neutral", "", 13, "Status")
	(holder.get_node("Text") as Label).queue_free()
	CookV2.clock(holder, Vector2(8, (rect.size.y - 16.0) / 2.0), 16.0)
	var time := CookV2.txt(holder, "", Rect2(26, 0, rect.size.x - 30.0, rect.size.y), 13, CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 12, 1, ShopV2.NONE, 0, "StatusLabel")
	var update := func() -> void:
		var left := int(GameState.progress.cooldown_left("order:" + id, GameState.now()))
		if left <= 0:
			refresh.call()
		else:
			time.text = TimeText.short(left)
	update.call()
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.autostart = true
	timer.timeout.connect(update)
	holder.add_child(timer)


# --- Tábua da entrega --------------------------------------------------------------------------

## Tábua fixa: "Entrega" (um quadradinho por ingrediente, tocável) e "Prêmio total" lado a lado e, embaixo, Entregar ou o motivo.
static func _detail(body: Control, id: String, rect: Rect2) -> void:
	var data: Dictionary = Database.progression.orders[id]
	var plank := ShopV2.plank(body, rect, "OrderDetail")
	var x0 := CookV2.Geo.P_IN
	var x1 := rect.size.x - CookV2.Geo.P_IN
	var delivery := ShopV2.plain(plank, "Area_delivery", Rect2(x0, 10, 176, 92))
	ShopV2.label(delivery, "Entrega", Rect2(0, 0, 100, 18), 13, "AreaTitle_delivery", CookV2.INK_SOFT, HORIZONTAL_ALIGNMENT_LEFT, 1, 12)
	var index := 0
	for item: String in data.inputs:
		_need(delivery, item, int(data.inputs[item]), Rect2(index * 58.0, 22, 54, 70))
		index += 1
	var customer := str(data.get("customer", ""))
	if customer != "":
		var tag := _face(customer, 24.0)
		tag.name = "Customer_" + customer
		tag.tooltip_text = MarketUi.customer_text(customer)
		tag.custom_minimum_size = Vector2.ZERO
		tag.position = Vector2(176.0 - 24.0, -2.0)
		tag.size = Vector2(24, 24)
		delivery.add_child(tag)
	var prize := ShopV2.plain(plank, "Area_prize", Rect2(x0 + 184.0, 10, x1 - x0 - 184.0, 92))
	ShopV2.label(prize, "Prêmio total", Rect2(0, 0, prize.size.x, 18), 13, "AreaTitle_prize", CookV2.INK_SOFT, HORIZONTAL_ALIGNMENT_LEFT, 1, 12)
	var coins := ShopV2.plain(prize, "PrizeCoins", Rect2(0, 22, prize.size.x, 24))
	ShopV2.coin(coins, Vector2(11, 12), 20.0)
	ShopV2.label(coins, str(int(data.rewards.get("coins", 0))), Rect2(26, 0, prize.size.x - 26.0, 24), 18, "PrizeValue", CookV2.INK, HORIZONTAL_ALIGNMENT_LEFT, 1, 14)
	var extras := ShopV2.plain(prize, "PrizeExtras", Rect2(0, 50, prize.size.x, 40))
	var at := 0
	for item: String in data.rewards.get("items", {}):
		var line := ShopV2.plain(extras, "PrizeItem_" + item, Rect2(at * 40.0, 0, 38, 40))
		CookV2.item(line, item, Vector2(16, 17), 32.0, "Picture")
		var count := ShopV2.pill(line, Rect2(10, 24, 28, 16), "neutral", "×%d" % int(data.rewards.items[item]), 12, "Count")
		count.name = "PrizeCount"
		at += 1
	var action_y := rect.size.y - CookV2.Geo.P_IN - ShopV2.BTN_H
	var reason := GameState.order_error(id)
	var action_rect := Rect2(x0, action_y, x1 - x0, ShopV2.BTN_H)
	if reason == "":
		ShopV2.green(plank, "DeliverOrder", "Entregar", action_rect, func() -> void:
			var error := GameState.fulfill_order(id)
			if error != "":
				Events.toast_requested.emit(error)
			else:
				Events.items_gained.emit(data.rewards.get("items", {}), int(data.rewards.get("coins", 0)), Vector2(-1, -1))
				Haptics.success())
	else:
		ShopV2.green(plank, "Locked_DeliverOrder", "Entregar", action_rect, TaskHelp.open.bind("order", id), reason)


## Ingrediente do pedido: quadradinho com o ícone e a pílula "tem/precisa" (verde se tem, vermelha se falta); toque = "Como fazer".
static func _need(parent: Control, item: String, need: int, rect: Rect2) -> Button:
	var have := GameState.inventory.count(item)
	var button := ShopV2.tap(parent, "Ingredient_" + item, rect, TaskHelp.open.bind("item", item, need))
	var face := button.get_node("Face") as Control
	CookV2.box(face, "ingredient", Rect2(2, 0, rect.size.x - 4.0, 46), 30, 0.2, "Art")
	CookV2.item(face, item, Vector2(rect.size.x / 2.0, 23.0), 32.0, "Picture")
	var holder := ShopV2.pill(face, Rect2(2, 50, rect.size.x - 4.0, 20), "have" if have >= need else "missing", "%d/%d" % [have, need], 12, "Count")
	(holder.get_node("Text") as Label).name = "CountLabel"
	return button
