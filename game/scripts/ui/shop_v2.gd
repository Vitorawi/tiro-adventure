class_name ShopV2
extends RefCounted
## Peças comuns das lojas no visual v2 (banca, encomendas, loja de animais): o mesmo molde do fogão, do Livro de receitas e do
## Caderninho. A tela é um `FramePanel` (placa, X, miolo creme entre o HUD e as abas); o corpo (`LiveBox` com a meta `frame_panel`)
## guarda um único `Control` do tamanho exato do miolo (`area()`), onde tudo é posto em px: filtro Vender · Comprar, lista de
## cartões `cv_card` (rolagem `CookLane`) e, fixa embaixo, a tábua `cv_plank` com retrato, quantidade, total e UM botão verde.
## A `Sheet` reconhece a meta `frame_panel` e abre o corpo como `FramePanel` (sem a casca, o corpo cai na folha comum).
##
## Todo alvo de toque é um `Button` transparente de pelo menos 44 px (`tap`), com o desenho num filho `Face` na escala do retângulo
## pedido. Dentro de uma `CookLane` o botão ignora o mouse (a lista rola arrastando) e o toque curto chama a meta `on_tap`.

const SIDE := 12.0      # folga lateral: o miolo do FramePanel tem 7 px de creme de um lado e 7 + 12 (faixa de rolagem) do outro
const GAP := 8.0
const TAP := 44.0
const BTN_H := 40.0
const STEP_H := 32.0
const FILTER_H := 30.0
const LANE := 14.0
# Respiro (visual "aesthetic"): a tábua tem folga própria do desenho e dos cantos arredondados do miolo creme.
const PAD_X := 16.0       # da borda da tábua até o conteúdo dela, dos lados
const PAD_Y := 11.0       # idem, em cima e embaixo
const ROW_GAP := 9.0      # entre a linha do seletor/total e o botão grande da tábua
const PLANK_GAP := 6.0    # entre o fim da lista e o topo da tábua
const BOTTOM_PAD := 6.0   # entre a base da tábua e a base do corpo (que já tem 6 px sobre a curva do miolo)
const CARD_GAP := 8.0     # entre cartões da grade/lista
const CARD_IN := 8.0      # folga mínima de qualquer número/ícone dentro de um cartão até a borda dele
const SOFT := CookV2.INK_SOFT
const NONE := Color(0, 0, 0, 0)


# --- Geometria ------------------------------------------------------------------------------

static func main_node() -> Control:
	return (Engine.get_main_loop() as SceneTree).root.find_child("Main", true, false) as Control


## Geometria da casca v2 (a do próprio `Main` quando existe; senão a da tela de 360×780 com a barra de abas padrão).
static func geo(banner: bool = false) -> CookV2.Geo:
	var host := main_node()
	if host != null:
		return CookV2.shell_geo(host, banner)
	var screen := (Engine.get_main_loop() as SceneTree).root.get_visible_rect().size
	var plaque_top := (CookV2.banner_height(screen.y) - CookV2.BANNER_OVERLAP) if banner else Hud.ROW2_TOP - 3.0
	return CookV2.geo(screen.x, plaque_top, screen.y - 104.0 - CookV2.TAB_LIFT)


## Tamanho do corpo: a área que o `FramePanel` dá ao conteúdo (a rolagem dele não rola quando o corpo cabe).
static func area(banner: bool = false) -> Vector2:
	var g := geo(banner)
	var top := g.cream_top + 8.0
	return Vector2(g.iw - 12.0, g.cream_bot - 6.0 - top)


## Retângulo da tábua fixa de baixo (altura `h`), alinhada com as bordas da lista e com folga da base do corpo.
static func plank_rect(body: Control, cw: float, h: float) -> Rect2:
	return Rect2(SIDE, body.size.y - BOTTOM_PAD - h, cw, h)


## Onde termina a lista quando há tábua de altura `h` (0 = sem tábua).
static func list_bottom(body: Control, h: float) -> float:
	return body.size.y - (BOTTOM_PAD + h + PLANK_GAP if h > 0.0 else BOTTOM_PAD)


## Largura útil do corpo (sem a folga lateral da esquerda).
static func inner_width() -> float:
	return area().x - SIDE


## Marca o `LiveBox` para a `Sheet` abri-lo como `FramePanel` e cria o corpo (`Control` do tamanho do miolo).
static func mount(live: Control, node_name: String, title: String = "", with_banner: bool = false) -> void:
	live.set_meta("frame_panel", node_name)
	if with_banner:
		live.set_meta("banner", true)
	if title != "":
		live.set_meta("frame_title", title)
	live.set_meta("tick_refresh", false)  # a lista rola: nada de refazer a cada segundo


static func body(box: Control, node_name: String) -> Control:
	var size := area(bool(box.get_meta("banner", false)))
	box.name = node_name
	var result := Control.new()
	result.name = "Body"
	result.custom_minimum_size = size
	result.size = size
	result.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(result)
	return result


## Abre a tela como `FramePanel` com o título dado (devolve false sem a casca `Main`: o chamador mostra na `Sheet`).
static func open_content(title: String, content: Control) -> bool:
	if main_node() == null:
		return false
	var spec := {"name": str(content.get_meta("frame_panel")), "title": str(content.get_meta("frame_title", title)), "content": content, "banner": bool(content.get_meta("banner", false))}
	# Botões redondos ao lado da placa (fábricas que devolvem os controles): `frame_left` (ex.: o (i)) e `frame_right`.
	for side: String in ["left", "right"]:
		if content.has_meta("frame_" + side):
			spec[side] = (content.get_meta("frame_" + side) as Callable).call()
	return FramePanel.open(spec) != null


## Cena de banner (largura da tela, de y = 0 até a junção com a moldura). Dono dela é o `FramePanel` (fica FORA do miolo creme e
## sobrevive às reconstruções do corpo); sem a casca (a folha comum), a cena entra no corpo, no topo.
static func banner_scene(box: Control, scene_id: String, body: Control) -> StageScene:
	var host := main_node()
	var screen_h := host.size.y if host != null else (Engine.get_main_loop() as SceneTree).root.get_visible_rect().size.y
	var screen_w := host.size.x if host != null else (Engine.get_main_loop() as SceneTree).root.get_visible_rect().size.x
	var stage := StageScene.make(scene_id, Vector2(screen_w, CookV2.banner_height(screen_h)), false, true)
	var node: Node = box
	while node != null and not node is FramePanel:
		node = node.get_parent()
	if node != null:
		(node as FramePanel).set_banner(stage)
	else:
		body.add_child(stage)
	return stage


# --- Peças ------------------------------------------------------------------------------------

## Control sem desenho em `rect` (coordenadas do pai).
static func plain(parent: Node, node_name: String, rect: Rect2) -> Control:
	var node := Control.new()
	node.name = node_name
	node.position = rect.position
	node.size = rect.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


## Botão transparente que cobre `rect` com pelo menos 44 px de lado (centrado nele). O desenho vai no filho `Face` (mesmo tamanho
## de `rect`, origem no canto do retângulo). `in_lane` = dentro de uma `CookLane`: ignora o mouse e entrega o toque pela meta `on_tap`.
static func tap(parent: Node, node_name: String, rect: Rect2, action: Callable, in_lane: bool = false) -> Button:
	var pad := Vector2(maxf(0.0, (TAP - rect.size.x) / 2.0), maxf(0.0, (TAP - rect.size.y) / 2.0))
	var button := BagUi.plain_button(action)
	button.name = node_name
	button.custom_minimum_size = Vector2.ZERO
	button.position = rect.position - pad
	button.size = rect.size + pad * 2.0
	button.focus_mode = Control.FOCUS_NONE
	var face := Control.new()
	face.name = "Face"
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.position = pad
	face.size = rect.size
	button.add_child(face)
	if in_lane:
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.set_meta("on_tap", action)
	else:
		button.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(button)
	return button


## Cartão `cv_card` (ou o dourado `cv_card_on` quando escolhido) em `rect`.
static func card_art(parent: Node, rect: Rect2, on: bool, dim: bool = false) -> Control:
	var art := CookV2.box(parent, "card_on" if on else "card", rect, 40, 0.30, "Art")
	if dim:
		art.modulate = Color(1, 1, 1, 0.7)
	return art


## Ícone de item centrado em `center` num quadrado de `size` (pixel em escala inteira e nítido; comida ilustrada suave).
static func item_icon(parent: Node, item_id: String, center: Vector2, size: float, node_name: String = "Picture") -> TextureRect:
	return CookV2.item(parent, item_id, center, size, node_name)


## Moeda desenhada (textura da casca) centrada em `center`, lado `px`.
static func coin(parent: Node, center: Vector2, px: float, node_name: String = "Coin") -> TextureRect:
	return CookV2.picture(parent, StepCardUi.tex("coin"), center, Vector2(px, px), node_name)


static func lock_icon(parent: Node, center: Vector2, px: float, faded: float = 1.0) -> TextureRect:
	return CookV2.picture(parent, load(HomeUi.DIR + "farm_lock.png") as Texture2D, center, Vector2(px, px), "LockIcon", faded)


## Pílula `cv_pill_*` (`tone`: have/missing/gold/neutral) com texto em `rect`.
static func pill(parent: Node, rect: Rect2, tone: String, value: String, px: int = 12, node_name: String = "Pill") -> Control:
	var piece: String = {"have": "pill_ok", "missing": "pill_missing", "gold": "pill_gold"}.get(tone, "pill_neutral")
	var holder := plain(parent, node_name, rect)
	CookV2.box(holder, piece, Rect2(Vector2.ZERO, rect.size), 38, rect.size.y / 77.0, "Art")
	var color: Color = CookV2.WHITE if tone in ["have", "missing"] else CookV2.INK
	var outline: Color = Color(0.1, 0.25, 0.1, 1.0) if tone == "have" else (Color(0.45, 0.1, 0.05, 1.0) if tone == "missing" else NONE)
	CookV2.txt(holder, value, Rect2(4, 0, rect.size.x - 8.0, rect.size.y), px, color, HORIZONTAL_ALIGNMENT_CENTER, 12, 1, outline, 2 if outline.a > 0.0 else 0, "Text")
	return holder


## Botão verde (o único da tela) ou, com `reason`, o bloqueado (cadeado + motivo até em duas linhas; o toque explica pela `action`).
## Nome do nó = `node_name` (o chamador usa "BuyItem"/"Locked_BuyItem"...). O texto fica em `Text` e na meta `caption`.
static func green(parent: Node, node_name: String, caption: String, rect: Rect2, action: Callable, reason: String = "", icon: Texture2D = null) -> Button:
	var locked := reason != ""
	var button := tap(parent, node_name, rect, action)
	var face := button.get_node("Face") as Control
	if locked:
		CookV2.box(face, "button_locked", Rect2(Vector2.ZERO, rect.size), 70, rect.size.y / 141.0, "Art")
		button.set_meta("reason", reason)
		var left := 8.0
		lock_icon(face, Vector2(left + 8.0, rect.size.y / 2.0), 16.0)
		left += 20.0
		if icon != null:
			CookV2.picture(face, icon, Vector2(left + 8.0, rect.size.y / 2.0), Vector2(16, 16), "ReasonIcon")
			left += 20.0
		CookV2.txt(face, reason, Rect2(left, 0, rect.size.x - left - 8.0, rect.size.y), 13, CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 12, 2, NONE, 0, "Text")
	else:
		CookV2.box(face, "button_green", Rect2(Vector2.ZERO, rect.size), 57, rect.size.y / 111.0, "Art")
		CookV2.txt(face, caption, Rect2(6, 0, rect.size.x - 12.0, rect.size.y), 15, CookV2.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 12, 1, CookV2.GREEN_OUTLINE, 2, "Text")
	button.set_meta("caption", caption)
	button.set_meta("locked", locked)
	return button


## Botãozinho amarelo (alvo de 44) com o texto; `locked` = peça apagada. Nome do nó = `node_name`.
static func yellow(parent: Node, node_name: String, caption: String, rect: Rect2, action: Callable, locked: bool = false, in_lane: bool = false) -> Button:
	var button := tap(parent, node_name, rect, action, in_lane)
	var face := button.get_node("Face") as Control
	if locked:
		CookV2.box(face, "button_locked", Rect2(Vector2.ZERO, rect.size), 70, rect.size.y / 141.0, "Art")
	else:
		CookV2.box(face, "button_yellow", Rect2(Vector2.ZERO, rect.size), 57, rect.size.y / 111.0, "Art")
	CookV2.txt(face, caption, Rect2(4, 0, rect.size.x - 8.0, rect.size.y), 14, CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 12, 1, NONE, 0, "Text")
	button.set_meta("caption", caption)
	button.set_meta("locked", locked)
	return button


## X de madeira ou seta para as bolinhas redondas do `FramePanel` não são necessárias aqui; este é o selo "!" de novidade no canto de `rect`.
static func alert_badge(parent: Node, center: Vector2, px: float = 18.0) -> Control:
	return CookV2.contained(parent, "alert", center, px, "NewBadge")


## Filtro segmentado `cv_filter`/`cv_filter_on` em `rect` com um botão `NotebookTab_<id>` por trecho. `entries`: `{id, text, alert}`.
static func segmented(parent: Node, rect: Rect2, entries: Array, current: String, on_pick: Callable) -> Control:
	var holder := plain(parent, "ShopTabs", rect)
	CookV2.box(holder, "filter", Rect2(Vector2.ZERO, rect.size), 50, rect.size.y / 96.0, "Track")
	var seg := rect.size.x / maxf(1.0, float(entries.size()))
	for index in entries.size():
		if str(entries[index].id) == current:
			CookV2.box(holder, "filter_on", Rect2(index * seg, 0, seg, rect.size.y), 50, rect.size.y / 96.0, "On")
	for index in entries.size():
		var data: Dictionary = entries[index]
		var on := str(data.id) == current
		var id := str(data.id)
		var button := tap(holder, "NotebookTab_" + id, Rect2(index * seg, 0, seg, rect.size.y), func() -> void: on_pick.call(id))
		button.set_meta("selected", on)
		CookV2.txt(button.get_node("Face"), str(data.text), Rect2(3, 0, seg - 6.0, rect.size.y), 14, CookV2.INK if on else SOFT, HORIZONTAL_ALIGNMENT_CENTER, 12, 1, NONE, 0, "Text")
		if bool(data.get("alert", false)):
			alert_badge(holder, Vector2((index + 1) * seg - 14.0, 4.0), 16.0)
	return holder


## Tábua `cv_plank` em `rect`.
static func plank(parent: Node, rect: Rect2, node_name: String) -> Control:
	var holder := plain(parent, node_name, rect)
	CookV2.box(holder, "plank", Rect2(Vector2.ZERO, rect.size), 48, CookV2.Geo.PLANK_K, "Panel")
	return holder


## − [N] + (`Quantity` com `Minus`, `QuantityValue`, `Plus`) e a pílula amarela `QuantityMax`, na linha `y` de `holder`, todos no mesmo
## centro vertical. `x0`..`x1` = faixa útil da linha; `reserve` = largura de outra peça colada à direita (o total): as três peças
## ficam com o mesmo espaço entre si. Devolve a linha (do começo do seletor ao fim do Máx).
static func stepper(holder: Control, x0: float, x1: float, y: float, value: int, max_value: int, on_change: Callable, reserve: float = 0.0) -> Control:
	var group_w := 108.0
	var max_w := 50.0
	var free := (x1 - x0) - group_w - max_w - reserve
	var gap := clampf(free / (2.0 if reserve > 0.0 else 1.0), 6.0, 14.0)
	var line := plain(holder, "QuantityRow", Rect2(x0, y, group_w + gap + max_w, STEP_H))
	var group := plain(line, "Quantity", Rect2(0, 0, group_w, STEP_H))
	var can_minus := value > 1
	var can_plus := value < max_value
	var minus := tap(group, "Minus", Rect2(0, 0, 30, STEP_H), func() -> void: on_change.call(clampi(value - 1, 1, max_value)))
	_glyph_tile(minus.get_node("Face") as Control, false, can_minus)
	var well := plain(group, "Well", Rect2(33, 0, 42, STEP_H))
	_solid(well, 8)
	CookV2.txt(well, str(value), Rect2(0, 0, 42, STEP_H), 17, CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 14, 1, NONE, 0, "QuantityValue")
	var plus := tap(group, "Plus", Rect2(78, 0, 30, STEP_H), func() -> void: on_change.call(clampi(value + 1, 1, max_value)))
	_glyph_tile(plus.get_node("Face") as Control, true, can_plus)
	minus.set_meta("limit", not can_minus)
	plus.set_meta("limit", not can_plus)
	var all := yellow(line, "QuantityMax", "Máx", Rect2(group_w + gap, 0, max_w, STEP_H), func() -> void: on_change.call(max_value))
	all.set_meta("limit", value >= max_value)
	return line


## Fundo creme SÓLIDO com contorno marrom firme (sem transparência).
static func _solid(node: Control, radius: int) -> void:
	var panel := Panel.new()
	panel.name = "Art"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color8(250, 232, 200)
	box.border_color = Color8(124, 76, 38)
	box.set_border_width_all(2)
	box.set_corner_radius_all(radius)
	panel.add_theme_stylebox_override("panel", box)
	panel.size = node.size
	node.add_child(panel)
	node.move_child(panel, 0)


## Quadradinho creme sólido com o sinal desenhado (− ou +); apagado quando está no limite.
static func _glyph_tile(face: Control, plus: bool, enabled: bool) -> void:
	_solid(face, 8)
	var color := CookV2.INK if enabled else Color8(140, 98, 62)
	var bar := ColorRect.new()
	bar.name = "Bar"
	bar.color = color
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.size = Vector2(12, 3)
	bar.position = (face.size - bar.size) / 2.0
	face.add_child(bar)
	if plus:
		var cross := ColorRect.new()
		cross.name = "Cross"
		cross.color = color
		cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cross.size = Vector2(3, 12)
		cross.position = (face.size - cross.size) / 2.0
		face.add_child(cross)


## Pílula dourada com a moeda e o total (`node_name` e `<node_name>Value`).
static func total_pill(parent: Node, rect: Rect2, total: int, node_name: String) -> Control:
	var holder := plain(parent, node_name, rect)
	CookV2.box(holder, "pill_gold", Rect2(Vector2.ZERO, rect.size), 38, rect.size.y / 77.0, "Art")
	coin(holder, Vector2(17, rect.size.y / 2.0), 18.0)
	CookV2.txt(holder, str(total), Rect2(30, 0, rect.size.x - 38.0, rect.size.y), 17, CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 12, 1, NONE, 0, node_name + "Value")
	return holder


## Retrato do vendedor/cliente numa moldura quadrada (`cv_ingredient`), imagem nítida (pixel) e inteira dentro dela.
static func portrait(parent: Node, texture: Texture2D, rect: Rect2, node_name: String = "SellerPortrait") -> Control:
	var holder := plain(parent, node_name, rect)
	CookV2.box(holder, "ingredient", Rect2(Vector2.ZERO, rect.size), 30, 0.2, "Frame")
	var face := TextureRect.new()
	face.name = "Face"
	face.texture = texture
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.texture_filter = UiKit.filter_for(face.texture)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var inner := rect.size - Vector2(10, 10)
	face.size = inner
	face.position = Vector2(5, 5)
	holder.add_child(face)
	return holder


## Lista que rola (`CookLane`) em `rect` (a largura de `rect` inclui a faixa de rolagem de 14 px). Devolve a lista; o chamador põe os
## filhos em `lane.content` e termina com `lane.finish(altura)`. `model.scroll` guarda a posição entre as reconstruções.
static func lane(parent: Node, rect: Rect2, step: float, prefix: String, model: Dictionary) -> CookLane:
	var result := CookLane.new()
	parent.add_child(result)
	var grid_w := rect.size.x - LANE - 5.0
	result.setup(Rect2(rect.position.x - 4.0, rect.position.y, grid_w + 8.0, rect.size.y), rect.end.x - LANE / 2.0, step, prefix)
	result.scroll.scrolled.connect(func() -> void: model["scroll"] = int(result.scroll.offset))
	return result


## Termina a lista e devolve a rolagem salva.
static func finish_lane(list: CookLane, height: float, model: Dictionary) -> void:
	list.finish(height)
	list.scroll.move_to(float(model.get("scroll", 0)))
	list.sync()


## Largura útil dos cartões dentro de uma lista de `width` px (sem a faixa de rolagem).
static func lane_width(width: float) -> float:
	return width - LANE - 5.0


# --- Texto ------------------------------------------------------------------------------------

## Linha de texto de uma linha/duas em `rect` (nunca abaixo de `min_px`).
static func label(parent: Node, value: String, rect: Rect2, px: int, node_name: String, color: Color = CookV2.INK, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, lines: int = 1, min_px: int = 12) -> Label:
	var result := CookV2.txt(parent, value, rect, px, color, align, min_px, lines, NONE, 0, node_name)
	if lines > 1:
		# O que não couber em `lines` linhas vira reticências (o nome inteiro aparece no detalhe); a fonte nunca encolhe de `min_px`.
		result.max_lines_visible = lines
		result.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return result
