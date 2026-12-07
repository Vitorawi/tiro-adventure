class_name WalkResultSheet
extends WelcomeSheet
## Cartão "Voltou do passeio!" (passeio comum) no visual "madeira ilustrada", no molde da `WelcomeSheet` (herda a moldura, a
## placa, o X, a entrada e a saída): o postal na moldura de madeira do seletor de mundos (pixel em escala INTEIRA, nítido),
## o nome do caminho, o selo "Primeira vez!", os achados em pratinhos bege com "×N" e "Novo!", os ganhos em chips de madeira
## (negativos em vermelho suave) e UM botão verde ("Oba!"). Os achados já foram guardados sozinhos pelo `GameState`; se algo
## não coube, uma linha com cadeado avisa e um botão amarelo leva até o depósito. Raro, lendário e roupa seguem no ModalCard.
## Só monta; nada aqui premia. Nós preservados: `RewardSheet` (esta folha), `WalkResultScroll`, `CloseResult`, `FirstTime`,
## `Found_<item>`; novos: `ResultPostcard`, `ResultName`, `ResultChips`, `LeftoverNote`, `StoreBaggage` (Liberar espaço).

const POST_SCALE := 0.22               # escala do NinePatch `map_frame`
const POST_PAD := Vector4i(24, 26, 24, 16)  # madeira + folga até o postal (esq, topo, dir, base)
const RES_GAP := 6.0                  # vão entre os blocos da janela (a lista de achados rola; os botões nunca saem da tela)
const CELL_W := 58.0
const CELL_H := 70.0
const CELL_GAP := 4.0


static func show_for(host_node: Node, result: Dictionary, on_close: Callable, animate: bool = true) -> WalkResultSheet:
	for child: Node in host_node.get_children():
		host_node.remove_child(child)
		child.queue_free()
	var sheet := WalkResultSheet.new()
	sheet.name = "RewardSheet"
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host_node.add_child(sheet)
	sheet._build(host_node, {"result": result, "on_close": on_close, "animate": animate})
	return sheet


## Moldura de madeira + postal no dobro exato (128x80 -> 256x160, NEAREST). Nó `ResultPostcard` é o postal.
static func postcard_frame(texture: Texture2D, node_name: String = "ResultPostcard", factor: float = 2.0) -> Control:
	var frame := Control.new()
	frame.name = "PostcardFrame"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var art := NinePatchRect.new()
	art.name = "Frame"
	art.texture = load(HomeUi.DIR + "map_frame.png") as Texture2D
	art.patch_margin_left = 190
	art.patch_margin_top = 210
	art.patch_margin_right = 190
	art.patch_margin_bottom = 200
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.scale = Vector2.ONE * POST_SCALE
	frame.add_child(art)
	var size := Vector2(128, 80) * factor
	if texture != null:
		size = texture.get_size() * factor
	var outer := size + Vector2(POST_PAD.x + POST_PAD.z, POST_PAD.y + POST_PAD.w)
	frame.custom_minimum_size = outer
	art.size = outer / POST_SCALE
	var picture := TextureRect.new()
	picture.name = node_name
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.texture_filter = UiKit.filter_for(picture.texture)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.position = Vector2(POST_PAD.x, POST_PAD.y)
	picture.size = size
	frame.add_child(picture)
	return frame


static func _pill(text: String, node_name: String) -> Control:
	var pill := FrameCard.pill(text, null, "gold", node_name, Callable(), 16)
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return pill


func _build(host_node: Node, options: Dictionary) -> void:
	host = host_node
	_on_close = options.get("on_close", Callable()) as Callable
	_animate = bool(options.get("animate", true))
	dim = FrameCard.dim(self, close)
	var result: Dictionary = options.get("result", {})
	var items: Dictionary = result.get("items", {})
	var fresh: Array = result.get("new", [])
	var left: Dictionary = GameState.walk_state.baggage_left()
	_width = FrameCard.panel_width()
	var cw := FrameCard.inner_width()
	var avail := FrameCard.max_content()
	var texture := WalkResult.postcard_texture(str(result.get("postcard", "")))
	var factor := 2.0
	var post_size := Vector2.ZERO
	# Ganhos (pílulas v2) e quantas fileiras ocupam.
	var chips: Array[Control] = []
	var widths: Array[float] = []
	if int(result.get("coins", 0)) > 0:
		var text := "+%d" % int(result.coins)
		chips.append(FrameCard.pill(text, UiKit.ui_icon("coin"), "gold", "GainCoins"))
		widths.append(pill_width(text, true))
	var needs: Dictionary = result.get("needs", {})
	for need_id: String in needs:
		var amount := int(needs[need_id])
		var text := "%+d" % amount
		chips.append(FrameCard.pill(text, Database.need_icon(need_id), "ok" if amount > 0 else "missing", "Gain_" + need_id))
		widths.append(pill_width(text, true))
	var chip_rows := 0
	var used := 0.0
	for width in widths:
		if chip_rows == 0 or used + 6.0 + width > cw:
			chip_rows += 1
			used = width
		else:
			used += 6.0 + width
	var chips_h := chip_rows * PILL_H + maxf(0.0, chip_rows - 1.0) * 4.0
	var first := bool(result.get("first", false))
	var name_h := 26.0 + (4.0 + 22.0 if first else 0.0)
	var leftover_h := 0.0
	if not left.is_empty():
		leftover_h = ACTION_H  # um botão só: o aviso "N ficaram na sacola" mora no texto dele
	var count := items.size()
	var min_panel := HEAD_H + ROW_SEP + CELL_H + 20.0
	for attempt in 2:
		post_size = (texture.get_size() * factor if texture != null else Vector2(128, 80) * factor) + Vector2(POST_PAD.x + POST_PAD.z, POST_PAD.y + POST_PAD.w)
		var base := post_size.y + RES_GAP + name_h + ACTION_H + (RES_GAP + chips_h if not chips.is_empty() else 0.0) + (RES_GAP + leftover_h if leftover_h > 0.0 else 0.0)
		if factor <= 1.0 or count == 0 or base + RES_GAP + min_panel <= avail:
			break
		factor = 1.0  # postal em escala inteira: se o dobro não cabe com o painel de achados, usa o tamanho original
	var fixed := post_size.y + RES_GAP + name_h + RES_GAP + ACTION_H
	if not chips.is_empty():
		fixed += RES_GAP + chips_h
	if leftover_h > 0.0:
		fixed += RES_GAP + leftover_h
	# Cartão de achados: altura natural; se não couber, só ele rola por dentro.
	var cols := maxi(1, floori((cw - CARD_PAD_X * 2.0 - GUTTER) / CELL_W))
	var rows := ceili(count / float(cols))
	var list_h := rows * CELL_H + maxf(0.0, rows - 1.0) * CELL_GAP
	var panel_h := 0.0
	var scrolls := false
	if count > 0:
		panel_h = HEAD_H + ROW_SEP + CARD_PAD_Y * 2.0 + list_h
		var room := avail - fixed - RES_GAP
		if panel_h > room + 0.5:
			scrolls = true
			panel_h = maxf(room, HEAD_H + ROW_SEP + CARD_PAD_Y * 2.0 + CELL_H)
		fixed += RES_GAP + panel_h
	var total := ceilf(fixed)
	frame = FrameCard.new("Voltou do passeio!", close, true)
	frame.name = "WelcomeFrame"
	add_child(frame)
	frame.fit(total)
	var plaque := frame.find_child("RibbonTitle", true, false)
	if plaque != null:
		plaque.name = "ResultTitle"
	var body := frame.body
	var y := 0.0
	var post := postcard_frame(texture, "ResultPostcard", factor)
	body.add_child(post)
	SellUi.place(post, 0.5, -post_size.x / 2.0, 0.5, post_size.x / 2.0, 0.0, y, 0.0, y + post_size.y)
	y += post_size.y + RES_GAP
	var names := UiKit.vbox(4)
	names.name = "ResultNames"
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := StepCardUi.wood(str(result.get("name", "")), 19)
	title.name = "ResultName"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.clip_text = true
	title.custom_minimum_size.y = 26.0
	names.add_child(title)
	if first:
		var first_label := StepCardUi.wood("Primeira vez!", 17, Palette.GO_INK)
		first_label.name = "FirstTime"
		first_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		first_label.custom_minimum_size.y = 22.0
		names.add_child(first_label)
	body.add_child(names)
	SellUi.place(names, 0.0, 0.0, 1.0, 0.0, 0.0, y, 0.0, y + name_h)
	y += name_h + RES_GAP
	if count > 0:
		var panel := _finds_panel(items, fresh, cw, panel_h, list_h, cols, scrolls)
		body.add_child(panel)
		SellUi.place(panel, 0.0, 0.0, 1.0, 0.0, 0.0, y, 0.0, y + panel_h)
		y += panel_h + RES_GAP
	if not chips.is_empty():
		var flow := UiKit.flow(6)
		flow.name = "ResultChips"
		flow.alignment = FlowContainer.ALIGNMENT_CENTER
		flow.add_theme_constant_override("v_separation", 4)
		flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for chip in chips:
			flow.add_child(chip)
		body.add_child(flow)
		SellUi.place(flow, 0.0, 0.0, 1.0, 0.0, 0.0, y, 0.0, y + chips_h)
		y += chips_h + RES_GAP
	if leftover_h > 0.0:
		var box := UiKit.vbox(6)
		box.name = "Leftover"
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var total_left := 0
		for amount: int in left.values():
			total_left += amount
		var depot := GameState.walk_baggage_depot()
		var caption := "Liberar espaço · %d na sacola" % total_left
		var go := FrameCard.button(caption, "yellow", FrameCard.inner_width(), "StoreBaggage", func() -> void:
			close()
			if depot != "":
				Places.go({"storage": depot})
			else:
				var at := Database.place_with_panel("walks")
				Events.world_requested.emit(str(at[0]), str(at[1])))
		go.set_meta("reason", "Sem espaço: %d ficaram na sacola" % total_left)
		go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(go)
		body.add_child(box)
		SellUi.place(box, 0.0, 0.0, 1.0, 0.0, 0.0, y, 0.0, y + leftover_h)
		y += leftover_h + RES_GAP
	var closing := FrameCard.button("Oba!", "green", 168.0, "CloseResult", close)
	body.add_child(closing)
	SellUi.place(closing, 0.5, -84.0, 0.5, 84.0, 0.0, y, 0.0, y + ACTION_H)
	resized.connect(layout)
	layout.call_deferred()


## Cartão "Achados": uma bolinha creme por item, com "×N" embaixo e o selo "Novo!" na primeira vez.
func _finds_panel(items: Dictionary, fresh: Array, cw: float, height: float, list_h: float, cols: int, scrolls: bool) -> Control:
	var panel := Control.new()
	panel.name = "ResultFinds"
	panel.custom_minimum_size = Vector2(cw, height)
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var heading := StepCardUi.wood("Achados", 16)
	heading.name = "PanelTitle"
	panel.add_child(heading)
	SellUi.place(heading, 0.0, 4.0, 1.0, -4.0, 0.0, 0.0, 0.0, HEAD_H)
	var card := FrameCard.card_panel("FindsCard")
	panel.add_child(card)
	var card_h := height - HEAD_H - ROW_SEP
	SellUi.place(card, 0.0, 0.0, 1.0, 0.0, 0.0, HEAD_H + ROW_SEP, 0.0, height)
	var area_h := card_h - CARD_PAD_Y * 2.0
	var flow := HFlowContainer.new()
	flow.name = "Found"
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", int(CELL_GAP))
	flow.add_theme_constant_override("v_separation", int(CELL_GAP))
	flow.mouse_filter = Control.MOUSE_FILTER_PASS
	flow.custom_minimum_size.x = cols * CELL_W + (cols - 1) * CELL_GAP
	flow.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for id: String in items:
		flow.add_child(_found_cell(id, int(items[id]), id in fresh))
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.add_child(flow)
	var inner_w := cw - CARD_PAD_X * 2.0
	var area := SellUi.scrolled(center, inner_w, area_h if scrolls else list_h, scrolls, {"scroll": 0}, "WalkResultScroll", "WalkResultBar", GUTTER)
	card.add_child(area)
	SellUi.place(area, 0.0, CARD_PAD_X, 0.0, CARD_PAD_X + inner_w, 0.0, CARD_PAD_Y, 0.0, CARD_PAD_Y + (area_h if scrolls else list_h))
	return panel


func _found_cell(id: String, amount: int, is_new: bool) -> Control:
	var cell := Control.new()
	cell.name = "Found_" + id
	cell.custom_minimum_size = Vector2(CELL_W, CELL_H)
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate := FrameCard.disc(Database.item_icon(id), 46.0, "Plate")
	cell.add_child(plate)
	SellUi.place(plate, 0.5, -23.0, 0.5, 23.0, 0.0, 0.0, 0.0, 46.0)
	var count := StepCardUi.wood("×%d" % amount, 16)
	count.name = "Amount"
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.add_child(count)
	SellUi.place(count, 0.0, 0.0, 1.0, 0.0, 0.0, 47.0, 0.0, 69.0)
	if is_new:
		var badge := CookV2.box(cell, "ribbon_new", Rect2(CELL_W - 46.0, -2.0, 46.0, 46.0 * 127.0 / 325.0), 0, 18.0 / 127.0, "NewBadge")
		CookV2.txt(badge, "Novo!", Rect2(8.0, 1.0, 30.0, 14.0), 12, CookV2.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 12, 1, Color(0, 0, 0, 0), 0, "NewText")
	return cell
