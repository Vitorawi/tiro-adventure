class_name ModalCard
extends Control
## Cartão modal único da interface (nível, capítulo, Novo!, vínculo, truque, tesouro, achado,
## volta do passeio raro, roupa nova). Tela cheia com fundo `DIM` e, no meio, a janela no padrão v2 (`FrameCard`: moldura
## `cv_frame` com a placa de título, miolo creme do tamanho do conteúdo, centrada entre o HUD e a barra de abas), com o ícone
## grande numa bolinha creme com raios girando atrás, o corpo que cada tela monta (`box`), pílulas que entram uma por uma e os
## botões (um verde `primary` + `ghost` amarelo opcional).
## Quem usa é um CanvasLayer (Celebration, WalkResult, GrowthCeremony): `ModalCard.open(self, {...})`
## troca o cartão anterior e devolve este. Os botões fecham o CanvasLayer pelos callbacks de quem usa.
##
## Opções de `open`: title, ribbon (Color, hoje só guardada), icon (Texture2D), icon_px (64), rays (true com ícone),
## hero (Control no lugar do ícone), scroll_name, separation (12), confetti (false),
## haptic ("" | "big" | "success"), animate (true; false = cartão reaberto sem repetir a entrada),
## fixed_body (false; true mantém o corpo fixo e reserva a rolagem para add_scroll_area).
##
## Nós: `CardPanel` (a `FrameCard`), `Ribbon`/`RibbonTitle` (placa), `Stage`/`Plate`/`BigIcon`/`Rays`, `Body`, o rolável
## (`scroll_name`), botões `Primary`/`Ghost` (a tela que usa pode renomear).

const SCREEN_GAP := 8.0  # folga mínima até as bordas laterais da tela
const PLATE_EXTRA := 20  # bolinha = ícone + 20
const RAYS_PATH := "res://assets/sprites/ui/fx/rays.png"
const RAYS_PX := 128
const RAYS_DEGREES_PER_SECOND := 20.0
const CONFETTI_COUNT := 40

static var _confetti_texture: ImageTexture

var panel: FrameCard
var body: Control
var scroll: ScrollContainer
var box: VBoxContainer
var dim: ColorRect
var ribbon: Control
var stage: Control
var icon_node: TextureRect
var rays: TextureRect
var confetti: CPUParticles2D
var _want_confetti := false
var _animate := true
const FADE_H := 20.0  # vão sob a última linha inteira, onde mora o esmaecido
var _fixed_body := false
var _side_bar: VScrollBar  # só no corpo fixo: acompanha a área que rola (`_process`)
var _checking := false
var _fade: TextureRect
var _outer: ScrollContainer  # só existe se a parte fixa não couber (ver `_wrap_overflow`)
var _scroll_content: Control


## Troca o cartão que estiver em `host` por um novo, já com placa, ícone e raios.
static func open(host: Node, options: Dictionary) -> ModalCard:
	for child: Node in host.get_children():
		host.remove_child(child)
		child.queue_free()
	var card := ModalCard.new()
	card.name = "ModalCard"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(card)
	card._build(options)
	return card


## Largura útil do corpo (a mesma das janelas v2).
static func inner() -> float:
	return FrameCard.inner_width()


func _build(options: Dictionary) -> void:
	dim = FrameCard.dim(self)
	panel = FrameCard.new(str(options.get("title", "")), Callable(), false)
	add_child(panel)
	body = panel.body
	ribbon = panel.find_child("Ribbon", false, false) as Control
	scroll = ScrollContainer.new()
	scroll.name = str(options.get("scroll_name", "ModalScroll"))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_fixed_body = bool(options.get("fixed_body", false))
	if not _fixed_body:
		body.add_child(scroll)
		StepCardUi.stretch(scroll)
		FrameCard.attach_bar(scroll, "CardBar")
	box = UiKit.vbox(int(options.get("separation", 12)))
	box.custom_minimum_size.x = inner()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _fixed_body:
		body.add_child(box)
		StepCardUi.stretch(box)
	else:
		scroll.add_child(box)
	if options.get("hero") is Control:
		box.add_child(_centered(options.hero as Control))
	elif options.get("icon") is Texture2D:
		box.add_child(_stage(options.icon as Texture2D, int(options.get("icon_px", 64)), bool(options.get("rays", true))))
	if _fixed_body:
		box.add_child(scroll)
		# A barra mora no corpo, não na coluna: ali ela viraria um item a mais (14 px perdidos e tracinhos soltos).
		_side_bar = FrameCard.attach_bar(scroll, "CardBar", body)
		_side_bar.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_side_bar.hide()
		scroll.hide()
	_animate = bool(options.get("animate", true))
	_want_confetti = bool(options.get("confetti", false))
	match str(options.get("haptic", "")):
		"big":
			Haptics.big()
		"success":
			Haptics.success()
	box.minimum_size_changed.connect(_resize_panel)
	get_viewport().size_changed.connect(_resize_panel)
	_resize_panel.call_deferred()
	_resize_panel()
	_start()


## Ícone grande num pratinho bege, com os raios girando devagar atrás. Pixel (até 32 px) sempre em escala INTEIRA e
## nítido; ilustração maior é reduzida e suave.
func _stage(texture: Texture2D, icon_px: int, with_rays: bool) -> Control:
	stage = Control.new()
	stage.name = "Stage"
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.clip_contents = true
	var pixel := texture.get_width() <= 32
	var drawn := icon_px
	if pixel:
		drawn = texture.get_width() * maxi(1, roundi(icon_px / float(texture.get_width())))
	var plate_px := drawn + PLATE_EXTRA
	var height := plate_px + 28 if with_rays else plate_px + 4
	stage.custom_minimum_size = Vector2(inner(), height)
	if with_rays and ResourceLoader.exists(RAYS_PATH):
		rays = TextureRect.new()
		rays.name = "Rays"
		rays.texture = load(RAYS_PATH)
		rays.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rays.stretch_mode = TextureRect.STRETCH_SCALE
		rays.size = Vector2(height, height)
		rays.position = Vector2((inner() - height) / 2.0, 0)
		rays.pivot_offset = rays.size / 2.0
		rays.modulate.a = 0.35
		rays.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(rays)
	# Bolinha creme da peça `cv_tab` atrás do ícone (a bolinha dourada `cv_tab_on` quando há raios).
	var plate := FrameCard.disc(null, plate_px, "Plate", with_rays)
	plate.position = Vector2((inner() - plate_px) / 2.0, (height - plate_px) / 2.0)
	stage.add_child(plate)
	icon_node = TextureRect.new()
	icon_node.name = "BigIcon"
	icon_node.texture = texture
	icon_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if pixel else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon_node.size = Vector2(drawn, drawn)
	icon_node.position = Vector2((inner() - drawn) / 2.0, (height - drawn) / 2.0)
	icon_node.pivot_offset = icon_node.size / 2.0
	stage.add_child(icon_node)
	return stage


## Entrada: fundo escurece, cartão salta de 0,7, ícone salta, raios giram e (se pedido) cai confete.
func _start() -> void:
	if Motion.reduced or not _animate:
		return
	dim.modulate.a = 0.0
	panel.modulate.a = 0.0
	create_tween().tween_property(dim, "modulate:a", 1.0, 0.2)
	if icon_node:
		icon_node.modulate.a = 0.0
	if rays:
		rays.create_tween().set_loops().tween_property(rays, "rotation_degrees", 360.0, 360.0 / RAYS_DEGREES_PER_SECOND).from(0.0)
	await get_tree().process_frame
	if not is_inside_tree():
		return
	Motion.pop_in(panel, Vector2.ONE, 0.7)
	if icon_node:
		get_tree().create_timer(0.12).timeout.connect(func() -> void:
			if is_instance_valid(icon_node) and is_inside_tree():
				Motion.pop_in(icon_node))
	if _want_confetti:
		fire_confetti()


## Confete: 40 retângulos 4×6 que sobem do cartão e caem (CPUParticles2D: serve no Web/Compatibility).
## "Menos animação" não solta confete.
func fire_confetti() -> void:
	if Motion.reduced or is_instance_valid(confetti):
		return
	confetti = CPUParticles2D.new()
	confetti.name = "Confetti"
	confetti.texture = _confetti_tex()
	confetti.amount = CONFETTI_COUNT
	confetti.lifetime = 1.6
	confetti.one_shot = true
	confetti.explosiveness = 0.95
	confetti.emitting = false
	confetti.direction = Vector2(0, -1)
	confetti.spread = 70.0
	confetti.gravity = Vector2(0, 300)
	confetti.initial_velocity_min = 220.0
	confetti.initial_velocity_max = 380.0
	confetti.angle_min = 0.0
	confetti.angle_max = 360.0
	confetti.angular_velocity_min = -360.0
	confetti.angular_velocity_max = 360.0
	var colors := Gradient.new()
	colors.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	colors.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8])
	colors.colors = PackedColorArray([Palette.GO, Palette.HONEY, Palette.HONEY, Palette.SKY, Palette.ALERT])
	confetti.color_initial_ramp = colors
	var area := get_viewport_rect().size
	confetti.position = Vector2(area.x / 2.0, area.y * 0.55)
	add_child(confetti)
	confetti.restart()
	confetti.emitting = true


static func _confetti_tex() -> ImageTexture:
	if _confetti_texture == null:
		var image := Image.create_empty(4, 6, false, Image.FORMAT_RGBA8)
		image.fill(Color.WHITE)
		_confetti_texture = ImageTexture.create_from_image(image)
	return _confetti_texture


## Cartões curtos ficam centrados entre o HUD e a barra de abas; listas longas cabem na faixa e rolam até os botões finais.
func _resize_panel() -> void:
	if not is_instance_valid(panel) or not is_instance_valid(box) or not is_inside_tree():
		return
	var limit := FrameCard.max_content()
	if _fixed_body and is_instance_valid(_scroll_content):
		# Só a grade cede altura: placa, herói e ações nunca entram na rolagem.
		var fixed_height := box.get_combined_minimum_size().y - scroll.custom_minimum_size.y
		if fixed_height > limit and _outer == null and not _checking:
			_recheck_overflow()
		var available := limit - fixed_height
		var height := _snap_height(_scroll_content.get_combined_minimum_size().y, available)
		if _outer != null:
			height = _scroll_content.get_combined_minimum_size().y
		if not is_equal_approx(scroll.custom_minimum_size.y, height):
			scroll.custom_minimum_size.y = height
	panel.fit(minf(box.get_combined_minimum_size().y, limit))
	panel.position = Vector2(FrameCard.rest_x(), FrameCard.rest_y(panel.size.y))
	panel.pivot_offset = panel.size / 2.0


## Altura da área que rola: se o conteúdo inteiro cabe, ele todo; senão só LINHAS INTEIRAS (a última visível fica completa) mais um vão
## de `FADE_H` onde entra o esmaecido. Sem linha medida ainda (layout não assentou), usa o que cabe.
func _snap_height(content_min: float, available: float) -> float:
	if content_min <= available:
		return maxf(0.0, content_min)
	var bottoms: Array[float] = []
	_row_bottoms(_scroll_content, 0.0, bottoms)
	var best := -1.0
	for bottom in bottoms:
		if bottom + FADE_H <= available and bottom > best:
			best = bottom
	if best < 0.0:
		if bottoms.is_empty():
			return maxf(0.0, available)
		var first: float = bottoms.min()
		return first if first <= available else maxf(0.0, available)  # a primeira linha inteira, mesmo sem o vão do esmaecido
	return best + FADE_H


## Bordas de baixo (em coordenadas do conteúdo) das linhas: filhos de Flow/Grid/VBox; o resto (cartão, tile, botão) é uma peça só.
func _row_bottoms(node: Control, offset: float, out: Array[float]) -> void:
	for child: Node in node.get_children():
		var control := child as Control
		if control == null or not control.visible or control.size.y <= 0.0:
			continue
		if control is FlowContainer or control is GridContainer or control is VBoxContainer:
			_row_bottoms(control, offset + control.position.y, out)
		else:
			out.append(offset + control.position.y + control.size.y)


func _process(_delta: float) -> void:
	if not is_instance_valid(_fade) or not is_instance_valid(scroll) or not _fade.is_inside_tree() or not scroll.is_inside_tree():
		return
	var bar := scroll.get_v_scroll_bar()
	if is_instance_valid(_side_bar):
		_side_bar.visible = _outer == null and scroll.visible and bar.max_value - bar.page > 1.0
		if _side_bar.visible:
			var lane := scroll.get_global_rect()
			_side_bar.global_position = Vector2(body.get_global_rect().end.x + 1.0, lane.position.y)
			_side_bar.size = Vector2(FrameCard.BAR_W - 2.0, lane.size.y)
	var more := scroll.visible and bar.max_value - bar.page > 1.0 and bar.value < bar.max_value - bar.page - 1.0
	_fade.visible = more
	if more:
		var rect := scroll.get_global_rect()
		_fade.global_position = Vector2(rect.position.x, rect.end.y - FADE_H)
		_fade.size = Vector2(rect.size.x, FADE_H)


## Nem a parte fixa cabe (tela baixa, bloqueio com motivo longo)? Confere depois de assentar o layout (as primeiras medidas
## são provisórias) e só então manda a janela toda rolar, para os botões ficarem ao alcance.
func _recheck_overflow() -> void:
	_checking = true
	for i in 3:
		await (Engine.get_main_loop() as SceneTree).process_frame
	_checking = false
	if not is_instance_valid(self) or not is_inside_tree() or not is_instance_valid(box) or not is_instance_valid(scroll) or _outer != null:
		return
	var fixed_height := box.get_combined_minimum_size().y - scroll.custom_minimum_size.y
	if fixed_height > FrameCard.max_content():
		_wrap_overflow()
		_resize_panel()


## Último recurso do corpo fixo: o corpo inteiro vai para uma rolagem (barra fina), como nos cartões sem corpo fixo.
func _wrap_overflow() -> void:
	_outer = ScrollContainer.new()
	_outer.name = "ModalOverflow"
	_outer.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_outer)
	StepCardUi.stretch(_outer)
	FrameCard.attach_bar(_outer, "OverflowBar")
	body.remove_child(box)
	_outer.add_child(box)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Adiciona ao corpo e devolve o próprio controle.
func add(control: Control) -> Control:
	box.add_child(control)
	return control


## Corpo fixo opcional: somente este conteúdo rola no espaço restante do cartão.
func add_scroll_area(content: Control) -> void:
	_scroll_content = content
	box.move_child(scroll, -1)
	scroll.show()
	scroll.add_child(content)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.minimum_size_changed.connect(_resize_panel)
	_resize_panel.call_deferred()
	# Esmaecido creme embaixo da área que rola: indica que continua (nunca um tile cortado sem aviso).
	_fade = TextureRect.new()
	_fade.name = "ScrollFade"
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(1.0, 0.965, 0.9, 0.0), Color(1.0, 0.965, 0.9, 1.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0, 0)
	texture.fill_to = Vector2(0, 1)
	texture.width = 8
	texture.height = 32
	_fade.texture = texture
	_fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fade.stretch_mode = TextureRect.STRETCH_SCALE
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(_fade)
	_fade.z_index = 1
	set_process(true)


## Texto centralizado no corpo, na fonte da madeira (forte/título maiores; `color` null = marrom da madeira).
func add_text(text: String, variation: StringName = &"", color: Variant = null) -> Label:
	var px := 16
	var ink := Palette.WOOD_INK
	match variation:
		&"TitleLabel":
			px = 22
		&"StrongLabel", &"NumberLabel":
			px = 20
		&"SmallLabel":
			px = 15
			ink = Palette.WOOD_INK.lightened(0.18)
	var label := StepCardUi.wood(text, px, color as Color if color is Color else ink)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(label)
	return label


## Pílula creme pequena (a mesma do "Quantidade" do detalhe de item) com um texto curto, ex.: "2/16".
func add_pill(text: String, node_name: String = "CountPill") -> Control:
	var pill := FrameCard.pill(text, null, "neutral", node_name, Callable(), 16)
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(pill)
	return pill


## Chips de prêmio em madeira, centralizados; entram um por um e os números contam.
func add_chips(chips: Container) -> Container:
	if chips.get_child_count() == 0:
		chips.queue_free()
		return chips
	if chips is FlowContainer:
		(chips as FlowContainer).alignment = FlowContainer.ALIGNMENT_CENTER
	for chip: Node in chips.get_children():
		wood_skin_chip(chip as Control)
	box.add_child(chips)
	reveal(chips)
	return chips


## Veste um chip liso do `UiKit.chip` como pílula v2 dourada (`cv_pill_gold`): ícone pixel 1:1 e número na fonte da madeira.
static func wood_skin_chip(chip: Control) -> void:
	FrameCard.skin_chip(chip, "gold")


## Largura do botão de madeira: segue o texto, entre 168 e a largura do corpo.
static func button_width(text: String) -> float:
	return clampf(ItemUi._text_w(text, 18) + 56.0, 168.0, inner())


## O botão principal do cartão (um só): verde de madeira.
func add_primary(text: String, on_pressed: Callable) -> Button:
	var button := FrameCard.button(text, "green", button_width(text), "Primary", on_pressed)
	box.add_child(button)
	return button


## Ação fraca embaixo ("Continuar"): amarelo de madeira.
func add_ghost(text: String, on_pressed: Callable) -> Button:
	var button := FrameCard.button(text, "yellow", button_width(text), "Ghost", on_pressed)
	box.add_child(button)
	return button


## "Continuar" e o principal lado a lado (cartões cheios, como o fim de capítulo): economiza uma linha. Se o texto do principal
## não couber na metade maior, fica só `short_text` (o destino já aparece no cartão do próximo passo, logo acima).
func add_pair(ghost_text: String, on_ghost: Callable, text: String, short_text: String, on_pressed: Callable) -> void:
	var gap := 8.0
	var ghost_w := maxf(112.0, FrameCard.text_w(ghost_text, 18) + 32.0)
	var primary_w := inner() - gap - ghost_w
	var caption := text if FrameCard.text_w(text, 16) + 28.0 <= primary_w else short_text
	var row := UiKit.hbox(int(gap))
	row.name = "PairRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(FrameCard.button(ghost_text, "yellow", ghost_w, "Ghost", on_ghost))
	row.add_child(FrameCard.button(caption, "green", primary_w, "Primary", on_pressed))
	box.add_child(row)


## Os filhos de `container` entram um por um (pop_in, 80 ms entre eles); "+N" e "×N" contam de 0.
## Com Motion.reduced ficam visíveis e com o número final na hora.
func reveal(container: Container) -> void:
	Motion.reveal_rewards(container, _animate)


func _centered(control: Control) -> Control:
	if control is Label:
		(control as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		control.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return control
