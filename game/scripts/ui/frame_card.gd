class_name FrameCard
extends Control
## Casca COMPACTA das janelas de comemoração, de prêmio e de compra no padrão "v2" (o mesmo do fogão, Livro de receitas,
## Caderninho, Crescimento e Hoje): a moldura `cv_frame` com a placa de título no topo, o X redondo `cv_close` e o miolo creme,
## mas do tamanho do CONTEÚDO (não tela cheia), centrada na vertical entre o HUD e a barra de abas, com a largura da tela − 8
## (como o `FramePanel`). A moldura estica só a faixa do meio, então qualquer altura serve.
##
## Uso: `var card := FrameCard.new(titulo, on_close, com_x)`, `card.fit(altura_do_conteudo)`, monte o conteúdo dentro de
## `card.body` (um Control do tamanho do miolo creme menos a folga `PAD`) e posicione com `card.position = Vector2(x, FrameCard.rest_y(card.size.y))`.
## Nós: `Art` (moldura), `RibbonTitle` (texto da placa, uma ou duas linhas, nunca abaixo de 14 px), `CloseButton` (X de 44 px
## de toque) e `Body`. Nenhuma regra mora aqui.
##
## Peças estáticas para os corpos (todas a partir dos PNG `cv_*` do `CookV2`, reduzidos UMA vez para o tamanho de uso, então
## ficam nítidos e funcionam dentro de containers): `style` (StyleBoxTexture), `button` (verde = ação principal, amarelo = calmo,
## `locked` = bloqueado, que ainda recebe o toque e explica), `pill` e `skin_chip` (pílulas com ícone + número), `card` (cartão
## `cv_card`/`cv_card_on`), `disc` (bolinha creme com ícone), `lock_icon`, `check_icon`, `dim`, `attach_bar` (barra fina de rolagem).

const PAD := 8.0                  # folga entre o miolo creme e o conteúdo
const MIN_CONTENT := 80.0         # a moldura de 150 + 110 px da fonte não deixa o miolo menor que isso
const MAX_WIDTH := 420.0
const SOURCE_WOOD := 590.0        # largura da madeira na fonte (14..603)
const SOURCE_ART := 618.0
const SOURCE_LEFT := 14.0
const TAP := 44.0
const BAR_W := 8.0
const TITLE_W := 150.0
const TITLE_H := 38.0
const TITLE_MIN := 14
const TITLE_LIFT := 5.0           # a letra desta fonte fica baixa na linha: sobe para o meio exato da madeira da placa

static var _scaled: Dictionary = {}
static var _lock: Texture2D
static var _check: Texture2D

var body: Control
var on_close := Callable()
var with_close := true
var kf := 1.0

var _title := ""
var _width := 0.0
var _content_h := MIN_CONTENT
var _art: Control
var _title_label: Label
var _ribbon: Control
var _close_button: Control


func _init(title_text: String = "", close_call: Callable = Callable(), close_visible: bool = true) -> void:
	_title = title_text
	on_close = close_call
	with_close = close_visible
	_width = panel_width()
	kf = _width / SOURCE_WOOD
	name = "CardPanel"
	mouse_filter = Control.MOUSE_FILTER_STOP  # o toque dentro da janela nunca chega ao fundo escurecido
	body = Control.new()
	body.name = "Body"
	body.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(body)
	custom_minimum_size = Vector2(_width, in_top() + MIN_CONTENT + in_bot())
	size = custom_minimum_size


func _ready() -> void:
	_art = CookV2.box(self, "frame", _art_rect(), [0, CookV2.F_TOP_BAND, 0, CookV2.F_BOT_BAND], kf, "Art")
	move_child(_art, 0)
	_build_title()
	if with_close:
		_build_close()
	resized.connect(_layout)
	_layout()


# --- Medidas ---------------------------------------------------------------------------------

static func screen() -> Vector2:
	return ItemUi._screen()


static func panel_width() -> float:
	return maxf(280.0, minf(screen().x - 8.0, MAX_WIDTH))


static func _k() -> float:
	return panel_width() / SOURCE_WOOD


## Do canto da madeira até o miolo creme (esquerda e direita).
static func in_l() -> float:
	return (CookV2.F_CREAM_L - CookV2.F_WOOD_L) * _k()


## Do topo da madeira (a placa) até o miolo creme.
static func in_top() -> float:
	return (CookV2.F_PLAQUE_BOT - 4) * _k()


## Do miolo creme até a borda de baixo da madeira.
static func in_bot() -> float:
	return (1400 - CookV2.F_CREAM_BOT) * _k()


## Largura útil do corpo (miolo creme menos a folga dos dois lados).
static func inner_width() -> float:
	return floorf((panel_width() - 2.0 * (in_l() + PAD)) / 2.0) * 2.0  # par: o centro cai em pixel inteiro (pixel art nítida)


## Faixa vertical livre da tela: do HUD até a barra de abas. x = topo, y = base.
static func area() -> Vector2:
	var tree := Engine.get_main_loop() as SceneTree
	var top := Hud.SHEET_TOP
	var bottom := screen().y - 96.0
	var tab := tree.root.find_child("TabBarArt", true, false) as Control
	if tab != null and tab.is_visible_in_tree():
		bottom = tab.get_global_rect().position.y - 6.0
	return Vector2(top, maxf(top + 240.0, bottom))


## Maior altura de CONTEÚDO que cabe na faixa livre (acima disso o corpo rola por dentro).
static func max_content() -> float:
	var a := area()
	return maxf(MIN_CONTENT, a.y - a.x - 4.0 - in_top() - in_bot() - PAD * 2.0)


## Topo da janela de altura `height` centrada na vertical dentro da faixa livre.
static func rest_y(height: float) -> float:
	var a := area()
	return roundf(a.x + maxf(0.0, (a.y - a.x - height) / 2.0))


## X da janela centrada na tela (a janela tem a largura da madeira).
static func rest_x() -> float:
	return roundf((screen().x - panel_width()) / 2.0)


## Define a altura do conteúdo (o corpo) e redimensiona a moldura.
func fit(content_height: float) -> void:
	_content_h = maxf(content_height, MIN_CONTENT)
	custom_minimum_size = Vector2(_width, in_top() + _content_h + in_bot() + PAD * 2.0)
	size = custom_minimum_size
	if is_inside_tree():
		_layout()


func content_height() -> float:
	return _content_h


func _art_rect() -> Rect2:
	return Rect2(-SOURCE_LEFT * kf, 0.0, SOURCE_ART * kf, size.y)


func _layout() -> void:
	if _art == null:
		return
	CookV2.place(_art, _art_rect())
	var body_w := inner_width()
	body.position = Vector2(floorf((size.x - body_w) / 2.0), roundf(in_top() + PAD))  # inteiros: pixel art e texto nítidos
	body.size = Vector2(body_w, maxf(0.0, roundf(size.y - in_top() - in_bot() - PAD * 2.0)))
	if _ribbon != null:
		_ribbon.position = Vector2(size.x / 2.0 - TITLE_W / 2.0 + 0.5, 41.0 * kf - TITLE_H / 2.0 - TITLE_LIFT)
	if _close_button != null:
		_close_button.position = Vector2(size.x - 20.0, 60.0 * kf) - Vector2(TAP, TAP) / 2.0


## Troca o título da placa.
func set_title(text: String) -> void:
	_title = text
	if is_instance_valid(_ribbon):
		_ribbon.queue_free()
		_ribbon = null
		_title_label = null
	if _art != null:
		_build_title()
		_layout()


func _build_title() -> void:
	if _title == "":
		return
	_ribbon = Control.new()
	_ribbon.name = "Ribbon"
	_ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ribbon.size = Vector2(TITLE_W, TITLE_H)
	add_child(_ribbon)
	# Cabe em uma linha; senão quebra em duas, sempre a partir de 20 px e nunca abaixo de 14.
	_title_label = CookV2.txt(_ribbon, _title, Rect2(0, 0, TITLE_W, TITLE_H), 20, CookV2.PLAQUE_TEXT, HORIZONTAL_ALIGNMENT_CENTER, TITLE_MIN, 2, CookV2.PLAQUE_OUTLINE, 3, "RibbonTitle")


func _build_close() -> void:
	_close_button = BagUi.plain_button(func() -> void:
		if on_close.is_valid():
			on_close.call())
	_close_button.name = "CloseButton"
	_close_button.custom_minimum_size = Vector2(TAP, TAP)
	_close_button.size = Vector2(TAP, TAP)
	CookV2.contained(_close_button, "close", Vector2(TAP, TAP) / 2.0, 36.0, "Art")
	add_child(_close_button)


# --- Peças ---------------------------------------------------------------------------------------

## Fundo escurecido que cobre a tela; `on_tap` (se houver) é chamado ao tocar fora da janela.
static func dim(parent: Node, on_tap: Callable = Callable()) -> ColorRect:
	var result := ColorRect.new()
	result.name = "Dim"
	result.color = Palette.SCRIM
	result.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(result)
	if on_tap.is_valid():
		result.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed:
				on_tap.call())
	return result


## Peça `cv_<piece>` reduzida pela escala `k` (uma vez, Lanczos) para usar como StyleBoxTexture 1:1.
static func _scaled_texture(piece: String, k: float) -> ImageTexture:
	var key := "%s|%.3f" % [piece, k]
	if _scaled.has(key):
		return _scaled[key]
	var image := CookV2.tex(piece).get_image()
	if image.is_compressed():
		image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	image.resize(maxi(2, roundi(image.get_width() * k)), maxi(2, roundi(image.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	var texture := ImageTexture.create_from_image(image)
	_scaled[key] = texture
	return texture


## StyleBoxTexture de uma peça `cv_*`: `k` = unidades por pixel da fonte, `margin` = margem do nine-patch na fonte.
static func style(piece: String, k: float, margin: int, pad_x: float = 0.0, pad_y: float = 0.0) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = _scaled_texture(piece, k)
	var m := float(margin) * k
	box.texture_margin_left = m
	box.texture_margin_right = m
	box.texture_margin_top = m
	box.texture_margin_bottom = m
	box.content_margin_left = pad_x
	box.content_margin_right = pad_x
	box.content_margin_top = pad_y
	box.content_margin_bottom = pad_y
	return box


static func lock_icon() -> Texture2D:
	if _lock == null:
		_lock = load(HomeUi.DIR + "farm_lock.png") as Texture2D
	return _lock


## O check verde de `cv_check` (não use "✓" em texto: a fonte da madeira não tem o glifo).
static func check_icon() -> Texture2D:
	return CookV2.tex("check")


## Cartão `cv_card` (ou `cv_card_on`, o dourado) como PanelContainer com folga `pad_x`/`pad_y` em volta dos filhos.
static func card(node_name: String = "", gold: bool = false, pad_x: float = 12.0, pad_y: float = 10.0) -> PanelContainer:
	var panel := PanelContainer.new()
	if node_name != "":
		panel.name = node_name
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_theme_stylebox_override("panel", card_style(gold, pad_x, pad_y))
	return panel


static func card_style(gold: bool = false, pad_x: float = 12.0, pad_y: float = 10.0) -> StyleBoxTexture:
	# `cv_card` (220x276, margem 40) a 0,30: cantos de 12 px; `cv_card_on` tem o mesmo desenho com o contorno dourado.
	return style("card_on" if gold else "card", 0.30, 40, pad_x, pad_y)


## Fundo de cartão para um nó `Panel` de tamanho conhecido (a linha cria o seu próprio Panel).
static func card_panel(node_name: String, gold: bool = false) -> Panel:
	var panel := Panel.new()
	panel.name = node_name
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_theme_stylebox_override("panel", card_style(gold, 0.0, 0.0))
	return panel


## Largura que o texto pede em `px`.
static func text_w(text: String, px: int) -> float:
	return ItemUi._text_w(text, px)


## Botão de 44 px de altura: `kind` = "green" (a ação principal: um só por janela), "yellow" (calmo) ou "locked" (bloqueado:
## NÃO é `disabled`, o toque chama `on_pressed`, que explica o motivo). O texto nunca fica abaixo de 14 px (o botão cresce).
static func button(caption: String, kind: String, width: float, node_name: String, on_pressed: Callable, icon: Texture2D = null) -> Button:
	var locked := kind == "locked"
	var green := kind == "green"
	var piece := "button_locked" if locked else ("button_green" if green else "button_yellow")
	var k := TAP / (141.0 if locked else 111.0)
	var margin := 70 if locked else 57
	var icon_w := 0.0
	if icon != null:
		icon_w = float(icon.get_width()) if icon.get_width() <= 32 else 24.0
		icon_w += 6.0
	var px := 14
	for candidate in [18, 16, 15]:
		if text_w(caption, candidate) + icon_w + 28.0 <= width:
			px = candidate
			break
	var wanted := maxf(width, text_w(caption, px) + icon_w + 28.0)
	var result := BagUi.plain_button(on_pressed)
	result.name = node_name
	result.custom_minimum_size = Vector2(wanted, TAP)
	result.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	result.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var base := style(piece, k, margin, 12.0, 2.0)
	for phase: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		result.add_theme_stylebox_override(phase, base)
	var ink := CookV2.INK_SOFT if locked else (CookV2.WHITE if green else CookV2.INK)
	result.theme = HomeUi.theme(px, ink, CookV2.GREEN_OUTLINE if green else Color(0, 0, 0, 0), 2 if green else 0)
	result.text = caption
	result.clip_text = false
	if icon != null:
		result.icon = icon
		result.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		result.add_theme_constant_override("h_separation", 6)
		if icon.get_width() <= 32:
			result.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		else:
			result.expand_icon = true
			result.add_theme_constant_override("icon_max_width", 24)
		for tint: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
			result.add_theme_color_override(tint, Color(1, 1, 1, 0.55 if locked else 1.0))
	if green:
		result.set_meta("wood_primary", true)
	if locked:
		result.set_meta("locked", true)
		result.set_meta("reason", caption)
	result.pressed.connect(func() -> void: Motion.bounce(result))
	return result


## Botão bloqueado com cadeado e o motivo (tocar explica). Mesmo desenho do `button(..., "locked")`.
static func locked_button(reason: String, node_name: String = "LockHint", on_tap: Callable = Callable(), width: float = 0.0, icon: Texture2D = null) -> Button:
	var action := func() -> void:
		if on_tap.is_valid():
			on_tap.call()
		else:
			Events.toast_requested.emit(reason)
	var result := button(reason, "locked", width, node_name, action, icon if icon != null else lock_icon())
	result.set_meta("reason", reason)
	return result


## Pílula `cv_pill_*` com ícone (opcional) e texto: `kind` = "ok" (verde: já tem), "missing" (vermelha: falta), "neutral" (bege)
## ou "gold" (dourada: prêmio). O número entra pela fonte da madeira em 18 px; ícone pixel (≤ 32) em escala 1:1, nítido.
static func pill(text: String, icon: Texture2D, kind: String = "neutral", node_name: String = "", on_tap: Callable = Callable(), px: int = 18) -> PanelContainer:
	var panel := PanelContainer.new()
	if node_name != "":
		panel.name = node_name
	panel.custom_minimum_size.y = 40.0
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.mouse_filter = Control.MOUSE_FILTER_PASS if on_tap.is_valid() else Control.MOUSE_FILTER_IGNORE
	var row := UiKit.hbox(6)
	row.name = "Row"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	if icon != null:
		row.add_child(_pill_icon(icon))
	var label := StepCardUi.wood(text, px, CookV2.WHITE if kind == "ok" or kind == "missing" else CookV2.INK)
	label.name = "Text"
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(label)
	apply_pill(panel, kind)
	if on_tap.is_valid():
		UiKit.on_tap(panel, on_tap)
	return panel


static func _pill_icon(icon: Texture2D) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = icon
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if icon.get_width() <= 32:
		picture.custom_minimum_size = Vector2(icon.get_width(), icon.get_height())  # pixel: escala 1:1 e nítido
		picture.texture_filter = UiKit.filter_for(picture.texture)
	else:
		picture.custom_minimum_size = Vector2(28, 28)
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return picture


## Põe o fundo `cv_pill_<kind>` num PanelContainer.
static func apply_pill(panel: PanelContainer, kind: String) -> void:
	var piece := "pill_" + kind
	var margin := 34 if kind == "ok" or kind == "missing" else 38
	panel.theme_type_variation = &""
	panel.add_theme_stylebox_override("panel", style(piece, 0.5, margin, 12.0, 3.0))
	panel.custom_minimum_size.y = 40.0


## Veste um chip liso do `UiKit.chip` (ícone + número) como pílula v2: dourada para prêmio, bege para o resto; ícone pixel 1:1.
static func skin_chip(chip: Control, kind: String = "gold") -> void:
	if chip == null or not chip is PanelContainer or chip.get_child_count() == 0:
		return
	apply_pill(chip as PanelContainer, kind)
	var ink := CookV2.WHITE if kind == "ok" or kind == "missing" else CookV2.INK
	for child: Node in chip.get_child(0).get_children():
		if child is TextureRect:
			var picture := child as TextureRect
			if picture.texture != null and picture.texture.get_width() <= 32:
				picture.custom_minimum_size = Vector2(picture.texture.get_width(), picture.texture.get_height())
				picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		elif child is Label:
			var label := child as Label
			label.theme_type_variation = &""
			label.theme = HomeUi.theme(18, ink)
			label.autowrap_mode = TextServer.AUTOWRAP_OFF


## Bolinha creme (`cv_tab`/`cv_tab_on`) de lado `px` com um ícone centrado (pixel em escala inteira e nítido, ilustração suave).
static func disc(icon: Texture2D, px: float, node_name: String = "", on: bool = false, icon_px: float = 0.0) -> Control:
	var holder := Control.new()
	if node_name != "":
		holder.name = node_name
	holder.custom_minimum_size = Vector2(px, px)
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring := TextureRect.new()
	ring.name = "Ring"
	ring.texture = CookV2.tex("tab_on" if on else "tab")
	ring.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ring.stretch_mode = TextureRect.STRETCH_SCALE
	ring.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(ring)
	if icon != null:
		var picture := TextureRect.new()
		picture.name = "Icon"
		picture.texture = icon
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var drawn := icon_px if icon_px > 0.0 else px - 14.0
		if icon.get_width() <= 32:
			drawn = float(icon.get_width()) * maxf(1.0, floorf(drawn / icon.get_width()))
			picture.texture_filter = UiKit.filter_for(picture.texture)
		else:
			picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		holder.add_child(picture)
		picture.set_anchors_preset(Control.PRESET_CENTER)
		picture.offset_left = -drawn / 2.0
		picture.offset_right = drawn / 2.0
		picture.offset_top = -drawn / 2.0
		picture.offset_bottom = drawn / 2.0
	return holder


## Barra fina de rolagem (trilho creme e pegador mel, como a do `FramePanel`) presa à direita da rolagem `scroll`; só aparece se
## o conteúdo passar. Devolve a barra.
static func attach_bar(scroll: ScrollContainer, bar_name: String = "CardBar", host: Control = null) -> VScrollBar:
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	var bar := VScrollBar.new()
	bar.name = bar_name
	SellUi.style_bar(bar)
	(host if host != null else scroll.get_parent()).add_child(bar)
	bar.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	bar.offset_left = 1.0
	bar.offset_right = BAR_W - 1.0  # a barra mora na folga (PAD) fora do corpo, sem cobrir o conteúdo
	var inner := scroll.get_v_scroll_bar()
	var sync := func() -> void:
		bar.min_value = inner.min_value
		bar.max_value = inner.max_value
		bar.page = inner.page
		bar.set_value_no_signal(inner.value)
		bar.modulate.a = 1.0 if inner.max_value - inner.page > 1.0 else 0.0
	var follow := func(value: float) -> void: bar.set_value_no_signal(value)
	inner.changed.connect(sync)
	inner.value_changed.connect(follow)
	# Quando a barra sai, solta os sinais da rolagem (senão eles chamam funções que capturaram a barra já liberada).
	bar.tree_exiting.connect(func() -> void:
		if is_instance_valid(inner):
			if inner.changed.is_connected(sync):
				inner.changed.disconnect(sync)
			if inner.value_changed.is_connected(follow):
				inner.value_changed.disconnect(follow))
	bar.value_changed.connect(func(value: float) -> void: scroll.scroll_vertical = int(value))
	sync.call()
	return bar
