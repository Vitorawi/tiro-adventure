class_name WelcomeSheet
extends Control
## Janela das boas-vindas ("Bem-vindo de volta!") no padrão v2: a `FrameCard` (moldura `cv_frame` com placa e X, do tamanho do
## conteúdo, centrada entre o HUD e a barra de abas), um cartão dourado com o Tiro e o presente do dia (só quando há presente) e,
## abaixo, uma lista de cartões `cv_card` com uma linha por novidade (bolinha, texto, ícones e botão Ir). Embaixo, um botão
## amarelo calmo ("Depois") ou o verde ("Vamos lá!" quando não há presente). Só monta: o que fazer (pegar o presente, ir até a
## novidade) chega pronto do `WelcomeBack`. A janela nunca passa da faixa entre o HUD e as abas; a lista rola por dentro se tiver
## muitas linhas.
##
## Nós preservados: `RewardSheet` (esta janela), `DailyGift`, `Line_<tipo>`; botões com o texto "Pegar", "Depois" e "Vamos lá!".
## Novos: `WelcomeFrame` (a `FrameCard`), `CloseButton`, `GiftPlate`, `GiftChips`, `WelcomePanel`, `WelcomeScroll`, `LineGo`.
##
## Opções de `open`: gift (Dictionary de prêmios, vazio = sem presente), on_gift (Callable do "Pegar"), lines (Array de
## {name, texture, title, icons: Array[Texture2D], go: Callable}), on_close (Callable), animate (true).
##
## Também guarda os botões e bolinhas de madeira "antigos" (`_button`, `_plate`) que outras folhas ainda usam.

const ACTION_H := 44.0
const GAP := 8.0
const GUTTER := 8.0
const CARD_PAD_X := 12.0
const CARD_PAD_Y := 10.0
const GIFT_PLATE := 56.0
const GIFT_BTN_W := 84.0
const HEAD_H := 24.0
const ROW_PLATE := 44.0
const ROW_PAD_X := 10.0
const ROW_PAD_Y := 8.0
const ROW_GAP := 8.0
const ROW_SEP := 6.0
const GO_W := 64.0
const TITLE_PX := 15
const LINE_COLOR := Color("e2c08f")
const ICON_PX := 32.0
const ICON_GAP := 4.0
const PILL_H := 40.0

var host: Node
var dim: ColorRect
var frame: FrameCard
var _on_close := Callable()
var _animate := true
var _rest_y := 0.0
var _width := 0.0
var _tween: Tween


static func open(host_node: Node, options: Dictionary) -> WelcomeSheet:
	for child: Node in host_node.get_children():
		host_node.remove_child(child)
		child.queue_free()
	var sheet := WelcomeSheet.new()
	sheet.name = "RewardSheet"
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host_node.add_child(sheet)
	sheet._build(host_node, options)
	return sheet


# --- Medidas --------------------------------------------------------------------------------

static func _screen() -> Vector2:
	return (Engine.get_main_loop() as SceneTree).root.get_visible_rect().size


static func _text_w(text: String, px: int) -> float:
	return HelpUi._text_w(text, px)


## Largura de uma pílula `cv_pill_*` com ícone (32, pixel) e texto de 18 px.
static func pill_width(text: String, has_icon: bool) -> float:
	return 12.0 + 14.0 + (38.0 if has_icon else 0.0) + _text_w(text, 18)


## Altura da linha: o título quebrado em até 3 linhas (medido de verdade) e, abaixo, os ícones em quantas fileiras couberem.
static func _row_plan(row: Dictionary, width: float) -> Dictionary:
	var body_w := width - ROW_PAD_X * 2.0 - ROW_PLATE - ROW_GAP * 2.0 - GO_W
	var title_m := HelpUi._measure(str(row.title), TITLE_PX, body_w, 3)
	var count := (row.get("icons", []) as Array).size()
	var per_row := maxi(1, floori((body_w + ICON_GAP) / (ICON_PX + ICON_GAP)))
	var icon_rows := ceili(count / float(per_row)) if count > 0 else 0
	var icons_h := icon_rows * ICON_PX + maxf(0.0, icon_rows - 1.0) * ICON_GAP
	var content := float(title_m.height) + (3.0 + icons_h if icon_rows > 0 else 0.0)
	return {"height": ROW_PAD_Y * 2.0 + maxf(ROW_PLATE, content), "body_w": body_w, "title_m": title_m}


## Pílulas do presente e a altura do cartão (nada é medido depois: a moldura depende dela).
static func _gift_plan(gift: Dictionary, cw: float) -> Dictionary:
	var inner_w := cw - CARD_PAD_X * 2.0
	var chips: Array[Control] = []
	var widths: Array[float] = []
	var coins := int(gift.get("coins", 0))
	if coins > 0:
		var text := "+%d" % coins
		chips.append(FrameCard.pill(text, UiKit.ui_icon("coin"), "gold", "GiftCoins"))
		widths.append(pill_width(text, true))
	var items: Dictionary = gift.get("items", {})
	for id: String in items:
		var text := "+%d" % int(items[id])
		chips.append(FrameCard.pill(text, Database.item_icon(id), "gold", "GiftItem_" + id))
		widths.append(pill_width(text, true))
	var rows := 0
	var used := 0.0
	for width in widths:
		if rows == 0 or used + 6.0 + width > inner_w:
			rows += 1
			used = width
		else:
			used += 6.0 + width
	var chips_h := rows * PILL_H + maxf(0.0, rows - 1.0) * 4.0
	return {"height": CARD_PAD_Y * 2.0 + GIFT_PLATE + (6.0 + chips_h if rows > 0 else 0.0), "chips": chips, "inner_w": inner_w}


# --- Montagem -------------------------------------------------------------------------------

func _build(host_node: Node, options: Dictionary) -> void:
	host = host_node
	_on_close = options.get("on_close", Callable()) as Callable
	_animate = bool(options.get("animate", true))
	dim = FrameCard.dim(self, close)
	var gift: Dictionary = options.get("gift", {})
	var has_gift := not gift.is_empty()
	var lines: Array[Dictionary] = []
	lines.assign(options.get("lines", []))
	_width = FrameCard.panel_width()
	var cw := FrameCard.inner_width()
	var avail := FrameCard.max_content()
	var gift_plan := _gift_plan(gift, cw) if has_gift else {}
	# Lista: altura natural das linhas; se não couber, só ela rola por dentro (o resto da janela não muda de tamanho).
	var row_plans: Array[Dictionary] = []
	var list_h := 0.0
	var plan_w := cw
	for line in lines:
		var plan := _row_plan(line, plan_w)
		row_plans.append(plan)
		list_h += float(plan.height)
	list_h += maxf(0.0, lines.size() - 1.0) * ROW_SEP
	var has_panel := not lines.is_empty()
	var panel_h := HEAD_H + ROW_SEP + list_h if has_panel else 0.0
	var fixed := ACTION_H + (float(gift_plan.height) + GAP if has_gift else 0.0) + (GAP if has_panel else 0.0)
	var scrolls := false
	if has_panel and fixed + panel_h > avail + 0.5:
		scrolls = true
		panel_h = maxf(avail - fixed, HEAD_H + ROW_SEP + 120.0)
		# Com a barra, as linhas perdem a coluna dela: replaneja a altura das linhas.
		row_plans.clear()
		list_h = 0.0
		plan_w = cw - GUTTER
		for line in lines:
			var plan := _row_plan(line, plan_w)
			row_plans.append(plan)
			list_h += float(plan.height)
		list_h += maxf(0.0, lines.size() - 1.0) * ROW_SEP
	var total := fixed + panel_h
	frame = FrameCard.new("Bem-vindo de volta!", close, true)
	frame.name = "WelcomeFrame"
	add_child(frame)
	frame.fit(total)
	var body := frame.body
	var y := 0.0
	if has_gift:
		var card := _gift_card(gift, gift_plan, options.get("on_gift", Callable()) as Callable)
		body.add_child(card)
		SellUi.place(card, 0.0, 0.0, 1.0, 0.0, 0.0, y, 0.0, y + float(gift_plan.height))
		y += float(gift_plan.height) + GAP
	if has_panel:
		var panel := _panel(lines, row_plans, cw, plan_w, list_h, panel_h, scrolls)
		body.add_child(panel)
		SellUi.place(panel, 0.0, 0.0, 1.0, 0.0, 0.0, y, 0.0, y + panel_h)
		y += panel_h + GAP
	var closing := _action(has_gift)
	body.add_child(closing)
	var button_w := closing.custom_minimum_size.x
	SellUi.place(closing, 0.5, -button_w / 2.0, 0.5, button_w / 2.0, 0.0, y, 0.0, y + ACTION_H)
	resized.connect(layout)
	layout.call_deferred()


func _action(has_gift: bool) -> Button:
	var caption := "Depois" if has_gift else "Vamos lá!"
	return FrameCard.button(caption, "yellow" if has_gift else "green", 132.0 if has_gift else 168.0, caption, close)


## Botão de madeira (verde = a ação principal; amarelo = calmo). O texto fica no próprio Button.
## É o botão "antigo" que outras folhas ainda usam; as janelas v2 usam `FrameCard.button`.
static func _button(caption: String, green: bool, width: float, node_name: String, on_pressed: Callable) -> Button:
	var button := BagUi.plain_button(on_pressed)
	button.name = node_name
	button.custom_minimum_size = Vector2(width, ACTION_H)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var art := SellUi.nine("btn_green" if green else "btn_gold", Vector4i(66, 66, 66, 66), "Art", null, "item_")
	art.show_behind_parent = true
	button.add_child(art)
	StepCardUi.stretch(art)
	button.text = caption
	button.clip_text = true
	var px := 18
	for candidate in [18, 16, 14]:
		px = candidate
		if _text_w(caption, candidate) <= width - 24.0:
			break
	button.theme = HomeUi.theme(px, Palette.WOOD_CREAM, ItemUi.GREEN_OUTLINE if green else Palette.WOOD_INK, 3)
	button.add_theme_constant_override("outline_size", 3)
	if green:
		button.set_meta("wood_primary", true)
	button.pressed.connect(func() -> void: Motion.bounce(button))
	return button


## Pratinho redondo desenhado por `draw` (não é um TextureRect solto) com um ícone centrado por cima, se houver.
static func _plate(plate_px: float, icon: Texture2D, node_name: String, pixel_px: float = 0.0) -> Control:
	var hero := Control.new()
	hero.name = node_name
	hero.custom_minimum_size = Vector2(plate_px, plate_px)
	hero.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var plate_texture := ItemUi.tex("plate")
	hero.draw.connect(func() -> void: hero.draw_texture_rect(plate_texture, Rect2(Vector2.ZERO, hero.size), false))
	if icon != null:
		var picture := TextureRect.new()
		picture.name = "Icon"
		picture.texture = icon
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if icon.get_width() <= 32 else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var px := pixel_px if pixel_px > 0.0 else plate_px - 12.0
		hero.add_child(picture)
		picture.set_anchors_preset(Control.PRESET_CENTER)
		picture.offset_left = -px / 2.0
		picture.offset_right = px / 2.0
		picture.offset_top = -px / 2.0
		picture.offset_bottom = px / 2.0
	return hero


## Cartão do presente (dourado): o Tiro numa bolinha, "Presente do dia", o botão Pegar (único verde) e as pílulas do prêmio.
func _gift_card(gift: Dictionary, plan: Dictionary, on_gift: Callable) -> Control:
	var card := FrameCard.card_panel("DailyGift", true)
	var column := UiKit.vbox(6)
	column.name = "Body"
	column.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_child(column)
	StepCardUi.stretch(column)
	column.offset_left = CARD_PAD_X
	column.offset_right = -CARD_PAD_X
	column.offset_top = CARD_PAD_Y
	column.offset_bottom = -CARD_PAD_Y
	var top := UiKit.hbox(10)
	top.mouse_filter = Control.MOUSE_FILTER_PASS
	top.custom_minimum_size.y = GIFT_PLATE
	var head := HomeUi.head_texture()
	var plate := FrameCard.disc(head, GIFT_PLATE, "GiftPlate", false, 44.0)
	top.add_child(plate)
	var title := StepCardUi.wood("Presente do dia", 16)
	title.name = "GiftTitle"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(title)
	var take := FrameCard.button("Pegar", "green", GIFT_BTN_W, "Pegar", on_gift)
	take.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(take)
	column.add_child(top)
	var flow := UiKit.flow(6)
	flow.name = "GiftChips"
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("v_separation", 4)
	for chip: Control in plan.chips:
		flow.add_child(chip)
	if flow.get_child_count() > 0:
		column.add_child(flow)
	else:
		flow.free()
	return card


## Título pequeno e uma linha por novidade (cartões `cv_card`). Rola por dentro quando `scrolls`.
func _panel(lines: Array[Dictionary], plans: Array[Dictionary], cw: float, row_w: float, list_h: float, height: float, scrolls: bool) -> Control:
	var panel := Control.new()
	panel.name = "WelcomePanel"
	panel.custom_minimum_size = Vector2(cw, height)
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var heading := StepCardUi.wood("Enquanto você estava fora", 16)
	heading.name = "PanelTitle"
	heading.clip_text = true
	panel.add_child(heading)
	SellUi.place(heading, 0.0, 4.0, 1.0, -4.0, 0.0, 0.0, 0.0, HEAD_H)
	var list := UiKit.vbox(int(ROW_SEP))
	list.name = "WelcomeList"
	list.mouse_filter = Control.MOUSE_FILTER_PASS
	list.custom_minimum_size.x = row_w
	for i in lines.size():
		list.add_child(_row(lines[i], plans[i], row_w, not scrolls))
	var area_h := height - HEAD_H - ROW_SEP
	if scrolls:
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_PASS
		holder.custom_minimum_size = Vector2(row_w, list_h)
		holder.add_child(list)
		var area := SellUi.scrolled(holder, cw, area_h, true, {"scroll": 0}, "WelcomeScroll", "WelcomeBar", GUTTER)
		panel.add_child(area)
		SellUi.place(area, 0.0, 0.0, 0.0, cw, 0.0, HEAD_H + ROW_SEP, 0.0, HEAD_H + ROW_SEP + area_h)
	else:
		panel.add_child(list)
		SellUi.place(list, 0.0, 0.0, 1.0, 0.0, 0.0, HEAD_H + ROW_SEP, 0.0, HEAD_H + ROW_SEP + list_h)
	return panel


## Uma linha (cartão): bolinha com o ícone do tipo, título (até 3 linhas) + ícones pequenos embaixo e o botão Ir à direita.
## Tocar na linha também vai (só quando a lista não rola, para o arrasto não disparar o Ir).
func _row(line: Dictionary, plan: Dictionary, width: float, tap_row: bool) -> Control:
	var holder := FrameCard.card_panel(str(line.name))
	holder.custom_minimum_size = Vector2(width, float(plan.height))
	var go: Callable = line.go
	if tap_row:
		UiKit.on_tap(holder, go)
	var box := UiKit.hbox(int(ROW_GAP))
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	holder.add_child(box)
	StepCardUi.stretch(box)
	box.offset_left = ROW_PAD_X
	box.offset_right = -ROW_PAD_X
	box.offset_top = ROW_PAD_Y
	box.offset_bottom = -ROW_PAD_Y
	box.add_child(FrameCard.disc(line.get("texture"), ROW_PLATE, "RowPlate"))
	var body := UiKit.vbox(3)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	body.mouse_filter = Control.MOUSE_FILTER_PASS
	body.add_child(HelpUi._label(str(line.title), TITLE_PX, plan.title_m, float(plan.body_w), "RowName"))
	var icons: Array = line.get("icons", [])
	if not icons.is_empty():
		var flow := UiKit.flow(int(ICON_GAP))
		flow.name = "RowIcons"
		flow.mouse_filter = Control.MOUSE_FILTER_PASS
		flow.custom_minimum_size.x = float(plan.body_w)
		flow.add_theme_constant_override("v_separation", int(ICON_GAP))
		for texture: Texture2D in icons:
			var icon := UiKit.icon(texture, int(ICON_PX))
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if texture.get_width() <= 32 else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			flow.add_child(icon)
		body.add_child(flow)
	box.add_child(body)
	var button := FrameCard.button("Ir", "yellow", GO_W, "LineGo", go)
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	box.add_child(button)
	return holder


# --- Entrada, saída e posição ---------------------------------------------------------------

func present() -> void:
	layout.call_deferred()
	if not Motion.reduced and _animate:
		_animate_open.call_deferred()


func close() -> void:
	if _tween:
		_tween.kill()
	if _on_close.is_valid():
		_on_close.call()
	elif is_instance_valid(host) and host is CanvasLayer:
		(host as CanvasLayer).hide()


## Janela centrada na vertical entre o HUD e a barra de abas.
func layout() -> void:
	if not is_instance_valid(frame) or not is_inside_tree():
		return
	_rest_y = FrameCard.rest_y(frame.size.y)
	if _tween == null or not _tween.is_running():
		frame.position = Vector2(FrameCard.rest_x(), _rest_y)


func _animate_open() -> void:
	if not is_instance_valid(frame) or not is_inside_tree():
		return
	layout()
	if _tween:
		_tween.kill()
	frame.position.y = get_viewport().get_visible_rect().size.y
	_tween = create_tween()
	_tween.tween_property(frame, "position:y", _rest_y, Motion.SHEET_IN).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		close()
