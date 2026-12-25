class_name Hud
extends Control
## HUD flutuante sobre as telas (nó `TopBar` da casca). Linha 1, encostada na direita nas quatro abas: engrenagem (e o
## selo DEV) · moedas · retrato do Tiro, com um pedacinho do anel aceso por passo do crescimento e o "n/m" embaixo
## (tocar abre o Para crescer). O canto esquerdo é de quem fala: a faixa `NextStep` (só na aba Tiro). A linha 2
## (`HudRow2`) guarda à direita o que a tela pede (ex.: "Pegar tudo").
## Só as peças recebem toque (o resto é `MOUSE_FILTER_IGNORE`). Quem manda atualizar é a casca (`refresh`).

const HEIGHT := 168.0
## Topo mais alto da folha (Sheet): ela cobre a linha 2 (que recolhe) e deixa a linha 1 à vista; mantém a altura útil antiga.
const SHEET_TOP := 128.0
const ROW1_TOP := 10.0
const ROW2_TOP := 100.0
const ROW2_HEIGHT := 65.0
const SIDE := 12.0
const ROW2_LEFT := 8.0
const ROW2_RIGHT := 6.0
## Canto de cima à direita: medidas do protótipo (360 de largura), contadas a partir da borda direita.
const CORNER := 204.0
const FACE_POS := Vector2(134.0, 8.0)
const FACE := 62.0
const COINS_POS := Vector2(42.0, 17.0)
const COINS_SIZE := Vector2(86.0, 27.0)
const GEAR_POS := Vector2(1.0, 12.0)
const GEAR_SIZE := Vector2(35.0, 36.0)
const GEAR_HIT := Vector2(48.0, 48.0)
const RING_RADIUS := 27.0
const RING_WIDTH := 4.6
const RING_LIT := Color("ffb92e")
const RING_READY := Color("8fdc3f")
const RING_OFF := Color("8a5a38")
## Voo da estrela do Tiro até o rostinho (o `fly` do protótipo).
const STAR_SIZE := 40.0
const STAR_MS := 720.0
const STAR_CURVE := [0.45, 0.05, 0.55, 0.95]
## Na primeira refeição o rostinho chega pulando antes de a estrela sair.
const FACE_IN_MS := 420.0

var coins_label: Label
var coins_pill: Control
var dev_button: Button
var settings_button: Button
var avatar_button: Button
var next_step: NextStep
var row2: HBoxContainer

var _anim := HomeAnim.new()
var _head: TextureRect
var _ring: Control
var _ring_have := 0
var _ring_need := 0
var _ring_ready := false
var _ring_phase := -1
var _ring_shown := false
var _ring_lit := 0  # quantos pedacinhos já acenderam (um novo só acende quando a estrela chega)
var _face_known := false  # o primeiro `refresh` não anima o rostinho
var _star: TextureRect
var _count_pill: Panel
var _count_label: Label
var _sparks: Array[TextureRect] = []
var _coins_target: int = -1  # valor para onde o número está contando (-1 = ainda não mostrou)
var _coins_held := 0  # já pagas e ainda voando: só entram no número quando chegam
var _coins_shown: int = 0
var _count_tween: Tween
var _row2_right: Control
var _row2_shown := true
var _row2_tween: Tween
var _flash_tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	offset_bottom = HEIGHT
	add_child(_anim)
	_build_corner()
	_build_row2()
	next_step = NextStep.new()
	add_child(next_step)
	resized.connect(_fit_strip)
	_fit_strip()


func _fit_strip() -> void:
	next_step.set_width(minf(size.x - NextStep.POS.x * 2.0, NextStep.MAX_WIDTH))


static func _empty_button(node_name: String, button_size: Vector2) -> Button:
	var result := Button.new()
	result.name = node_name
	result.focus_mode = Control.FOCUS_NONE
	result.custom_minimum_size = button_size
	result.size = button_size
	for style_name: String in ["normal", "hover", "disabled", "focus", "pressed", "hover_pressed"]:
		result.add_theme_stylebox_override(style_name, StyleBoxEmpty.new())
	Motion.press(result)
	return result


func _build_corner() -> void:
	var corner := Control.new()
	corner.name = "TopCorner"
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.anchor_left = 1.0
	corner.anchor_right = 1.0
	corner.offset_left = -CORNER
	corner.offset_bottom = 80.0
	add_child(corner)
	settings_button = _empty_button("SettingsButton", GEAR_HIT)
	settings_button.position = GEAR_POS - (GEAR_HIT - GEAR_SIZE) / 2.0
	settings_button.pressed.connect(SettingsPanel.open)
	corner.add_child(settings_button)
	HomeUi.pic(settings_button, "settings", Rect2((GEAR_HIT - GEAR_SIZE) / 2.0, GEAR_SIZE), "Disc")
	# Pílula de madeira vazia com a moeda; o número é um rótulo por cima.
	var pill := Control.new()
	pill.name = "CoinsPill"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.position = COINS_POS
	pill.size = COINS_SIZE
	pill.pivot_offset = COINS_SIZE / 2.0
	corner.add_child(pill)
	coins_pill = pill
	HomeUi.pic(pill, "coins", Rect2(Vector2.ZERO, COINS_SIZE), "CoinsArt")
	coins_label = HomeUi.text(pill, "0", Rect2(26.0, 0.0, 50.0, 27.0), 14, Palette.WOOD_INK, Palette.WOOD_INK, 0, "CoinsLabel")
	coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_build_face(corner)
	dev_button = Button.new()
	dev_button.name = "DevButton"
	dev_button.text = "DEV"
	dev_button.theme = HomeUi.theme(12, Palette.CARD)
	dev_button.visible = false
	dev_button.focus_mode = Control.FOCUS_NONE
	dev_button.custom_minimum_size = Vector2(40, 20)
	var dev_style := UiKit.surface(Palette.ALERT, 10)
	dev_style.content_margin_left = 3.0
	dev_style.content_margin_right = 3.0
	dev_style.content_margin_top = 0.0
	dev_style.content_margin_bottom = 0.0
	for style_name: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		dev_button.add_theme_stylebox_override(style_name, dev_style)
	Motion.press(dev_button)
	corner.add_child(dev_button)
	dev_button.size = Vector2(40, 20)  # depois dos estilos: antes, o tamanho mínimo padrão do botão o alargaria


func _build_face(corner: Control) -> void:
	avatar_button = _empty_button("HudAvatar", Vector2(FACE, FACE))
	avatar_button.position = FACE_POS
	avatar_button.pivot_offset = Vector2(31.0, 31.0)
	avatar_button.pressed.connect(func() -> void: GrowthUi.open())
	corner.add_child(avatar_button)
	HomeUi.pic(avatar_button, "nova_face", Rect2(-6.0, -6.0, 74.0, 74.0), "FaceBase")
	_ring = Control.new()
	_ring.name = "HudRing"
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.size = Vector2(FACE, FACE)
	_ring.draw.connect(_draw_ring)
	avatar_button.add_child(_ring)
	var inside := HomeUi.pic(avatar_button, "nova_face_in", Rect2(8.0, 8.0, 46.0, 46.0), "FaceIn")
	inside.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_head = HomeUi.pic(inside, "nova_face_in", Rect2(), "HudHead")
	_count_pill = Panel.new()
	_count_pill.name = "HudCount"
	_count_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var count_style := StyleBoxFlat.new()
	count_style.bg_color = Palette.WOOD_INK
	count_style.set_corner_radius_all(9)
	_count_pill.add_theme_stylebox_override("panel", count_style)
	_count_pill.position = Vector2(11.0, 50.0)
	_count_pill.size = Vector2(40.0, 18.0)
	avatar_button.add_child(_count_pill)
	_count_label = HomeUi.text(_count_pill, "", Rect2(0.0, 0.0, 40.0, 18.0), 12, Palette.WOOD_CREAM, Palette.WOOD_INK, 0, "HudCountText")


## Segunda linha: ····· [conteúdo da tela, à direita].
func _build_row2() -> void:
	row2 = HBoxContainer.new()
	row2.name = "HudRow2"
	row2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row2.alignment = BoxContainer.ALIGNMENT_END
	row2.anchor_right = 1.0
	row2.offset_left = ROW2_LEFT
	row2.offset_right = -ROW2_RIGHT
	row2.offset_top = ROW2_TOP
	row2.offset_bottom = ROW2_TOP + ROW2_HEIGHT
	add_child(row2)
	_row2_right = Control.new()
	_row2_right.name = "Row2Right"
	_row2_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row2_right.custom_minimum_size = Vector2(0, ROW2_HEIGHT)
	row2.add_child(_row2_right)


## Troca o que vive à direita da linha 2 (as Missões põem o "Pegar tudo"). `null` esvazia.
func set_row2_right(control: Control) -> void:
	for child: Node in _row2_right.get_children():
		_row2_right.remove_child(child)
	_row2_right.custom_minimum_size = Vector2(0, ROW2_HEIGHT)
	if control != null:
		_row2_right.add_child(control)
		_row2_right.custom_minimum_size = Vector2(control.get_combined_minimum_size().x, ROW2_HEIGHT)


## Mostra/esconde a linha 2 e a faixa (alfa em 0,12 s). Escondidas não pegam toque: a casca decide quando
## (`main.set_row2_blocker`).
func set_row2_shown(shown: bool) -> void:
	next_step.set_row_shown(shown)
	if shown == _row2_shown and (not shown or row2.visible):
		return
	_row2_shown = shown
	if _row2_tween:
		_row2_tween.kill()
	if shown:
		row2.visible = true
	if Motion.reduced or not is_inside_tree():
		row2.modulate.a = 1.0 if shown else 0.0
		row2.visible = shown
		return
	_row2_tween = create_tween()
	_row2_tween.tween_property(row2, "modulate:a", 1.0 if shown else 0.0, Motion.FADE)
	if not shown:
		_row2_tween.tween_callback(func() -> void: row2.visible = false)


## Chegada do Tiro: engrenagem, moedas e rostinho só aparecem quando ele já está em casa.
func set_corner_shown(on: bool) -> void:
	(get_node("TopCorner") as Control).visible = on


func row2_shown() -> bool:
	return _row2_shown


## Há algo da tela na metade direita da linha 2 (ex.: "Pegar tudo").
func row2_right_used() -> bool:
	return _row2_right.get_child_count() > 0


## Atualiza retrato, anel do crescimento e moedas. `animate` falso = só põe os valores (primeira vez).
func refresh(animate: bool = true) -> void:
	if not HomePace.star_waits():  # ele acabou de ganhar o cuidado: o rostinho e a estrela vêm quando ele terminar
		var arrived := _refresh_face(animate)
		_refresh_ring(animate, FACE_IN_MS + 300.0 if arrived else 0.0)
	_refresh_head()
	# Sem moedas nos Atos 1 e 2: a pílula aparece no capítulo 2 (e espera ele terminar de comer).
	var coins: bool = GameState.ato2_done() and (coins_pill.visible or not HomePace.holding())
	coins_pill.visible = coins
	var gear_x := GEAR_POS.x if coins else FACE_POS.x - 6.0 - GEAR_SIZE.x
	settings_button.position.x = gear_x - (GEAR_HIT.x - GEAR_SIZE.x) / 2.0
	dev_button.position = Vector2(gear_x - 2.0, 52.0)
	_set_coins(GameState.coins - _coins_held, animate)


## O rostinho só existe depois da primeira refeição (ou já Filhotinho) e chega com um pulo. Devolve true se chegou agora.
func _refresh_face(animate: bool) -> bool:
	var there := GameState.progress.stat("feed") > 0 or GameState.growth.phase_index() > 0
	var arrived := there and not avatar_button.visible and _face_known and animate and not Motion.reduced
	avatar_button.visible = there
	_face_known = true
	if arrived:
		_anim.run(&"face", FACE_IN_MS, func(p: float) -> void:
			avatar_button.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.7, 1.0], [0.0, 1.2, 1.0], p)))
	return arrived


## O anel só é redesenhado quando a conta muda; passo novo manda uma estrela do Tiro (se ele está à vista), que acende
## o pedacinho com o pulinho e as faíscas.
func _refresh_ring(animate: bool, delay: float = 0.0) -> void:
	var info := GameState.growth_info()
	var need: int = info.requirements.size() if not info.next.is_empty() else 0
	var have: int = need - GrowthUi.missing(info) if need > 0 else 0
	var ready := bool(info.ready)
	var phase := GameState.growth.phase_index()
	if _ring_shown and need == _ring_need and have == _ring_have and ready == _ring_ready:
		return
	var rose := _ring_shown and phase == _ring_phase and have > _ring_have
	_ring_have = have
	_ring_need = need
	_ring_ready = ready
	_ring_phase = phase
	_ring_shown = true
	_count_pill.visible = need > 0
	var pet := _pet_in_view() if rose and animate and not Motion.reduced else null
	if pet != null:
		_fly_star(pet, delay)
	else:
		_anim.stop(&"star")
		if _star != null:
			_star.hide()
		_light(rose and animate and not Motion.reduced)


func _light(pop: bool) -> void:
	_ring_lit = _ring_have
	_ring.queue_redraw()
	_count_label.text = "%d/%d" % [_ring_lit, _ring_need] if _ring_need > 0 else ""
	if not pop:
		return
	_anim.run(&"face", 520, func(p: float) -> void:
		avatar_button.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.33, 0.66, 1.0], [1.0, 1.28, 0.95, 1.0], p)))
	SpeakerStrip.sparks(avatar_button, _anim, _sparks, Vector2(31.0, 31.0), 54.0)


func _pet_in_view() -> Control:
	var pet := get_parent().find_child("PetScreen", true, false) as Control
	return pet if pet != null and pet.is_visible_in_tree() and is_visible_in_tree() else null


func _fly_star(pet: Control, delay: float) -> void:
	if _star == null:
		_star = TextureRect.new()
		_star.name = "HudStar"
		_star.texture = load(HomeUi.DIR + "step_sparkle.png")
		_star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_star.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_star.size = Vector2.ONE * STAR_SIZE
		_star.pivot_offset = _star.size / 2.0
		_star.z_index = 4
		add_child(_star)
	var from := Vector2(pet.global_position.x + pet.size.x / 2.0, float(pet.call("head_top")) + 60.0)
	var way := avatar_button.get_parent_control().global_position + FACE_POS + Vector2.ONE * FACE / 2.0 - from
	var middle := Vector2(way.x * 0.4, minf(way.y * 0.4, 0.0) - 46.0)
	_anim.run(&"star", STAR_MS, func(p: float) -> void:
		_star.visible = p > 0.0 and p < 1.0
		_star.global_position = from - _star.size / 2.0 + (HomeAnim.keys([0.0, 0.45, 1.0], [Vector2.ZERO, middle, way], p) as Vector2)
		_star.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.45, 1.0], [0.4, 1.25, 0.55], p)), STAR_CURVE, delay, _light.bind(true))


## Um pedacinho por passo, começando em cima (o `ring` do protótipo). Sem próxima fase: anel inteiro dourado.
func _draw_ring() -> void:
	var centre := Vector2(31.0, 31.0)
	if _ring_need <= 0:
		_ring.draw_arc(centre, RING_RADIUS, 0.0, TAU, 72, RING_LIT, RING_WIDTH, true)
		return
	var around := TAU * RING_RADIUS
	var gap := 2.2 if _ring_need > 8 else 4.5
	var piece := maxf(around / _ring_need - gap, 1.0)
	for i in _ring_need:
		var from := -PI / 2.0 + (i * (piece + gap) + gap / 2.0) / RING_RADIUS
		var to := from + piece / RING_RADIUS
		var color := (RING_READY if _ring_lit >= _ring_need else RING_LIT) if i < _ring_lit else RING_OFF
		_ring.draw_arc(centre, RING_RADIUS, from, to, maxi(4, int(72.0 / _ring_need) + 2), color, RING_WIDTH, true)
		if _ring_need <= 8:  # pontas redondas
			for angle: float in [from, to]:
				_ring.draw_circle(centre + Vector2.from_angle(angle) * RING_RADIUS, RING_WIDTH / 2.0, color, true, -1.0, true)


## Cabeça do Tiro no retrato: a imagem do filhote ou o recorte do corpo atual, com a pelagem do estado.
func _refresh_head() -> void:
	var texture := HomeUi.head_texture()
	_head.texture = texture
	if GameState.dog_look().body == "puppy":
		_head.position = Vector2(-5.0, 3.0)
		_head.size = Vector2(56.0, 56.0 * texture.get_height() / maxf(1.0, texture.get_width()))
		_head.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	else:
		_head.position = Vector2(2.0, 3.0)
		_head.size = Vector2(42.0, 42.0)
		_head.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	DogLook.tint(_head)


## "2645" → "2.645" (algarismos de largura fixa no Fredoka: o número que conta não treme).
static func format_coins(value: int) -> String:
	var digits := str(absi(value))
	var out := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += "."
		out += digits[i]
	return ("-" if value < 0 else "") + out


## Número da pílula; passa de 6 caracteres, a fonte encolhe para caber ao lado da moeda.
func _show_coins(value: int) -> void:
	var text := format_coins(value)
	coins_label.text = text
	coins_label.theme = HomeUi.theme(14 if text.length() <= 6 else 12, Palette.WOOD_INK)


func _set_coins(value: int, animate: bool) -> void:
	if value == _coins_target:
		return
	var first := _coins_target < 0
	_coins_target = value
	var shown := _coins_shown
	_coins_shown = value
	if _count_tween:
		_count_tween.kill()
	if first or not animate or Motion.reduced or shown == value:
		_show_coins(value)
		return
	_count_tween = create_tween()
	_count_tween.tween_method(func(step: float) -> void: _show_coins(roundi(step)), float(shown), float(value), Motion.COUNT) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_count_tween.tween_callback(func() -> void: _show_coins(value))
	if value > shown:
		Motion.bounce(coins_pill)


## Centro da pílula de moedas na tela: as moedas do `CollectFx` voam até aqui.
func coins_target() -> Vector2:
	return coins_label.get_global_rect().get_center()


## Antes de pagar um prêmio que vai voar: estas moedas só entram no número quando chegarem.
func hold_coins(amount: int) -> void:
	_coins_held += maxi(amount, 0)


## Uma moedinha chegou à pílula, com a parte dela.
func release_coins(part: int) -> void:
	_coins_held = maxi(0, _coins_held - part)
	_set_coins(GameState.coins - _coins_held, false)
	if Motion.reduced:
		return
	coins_pill.pivot_offset = coins_pill.size / 2.0
	_anim.run(&"coin", 130, func(p: float) -> void:
		coins_pill.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.5, 1.0], [1.0, 1.12, 1.0], p)))


## Fim ou corte da dança: o número certo na hora.
func release_all() -> void:
	_coins_held = 0
	_set_coins(GameState.coins, false)


## O prêmio chegou à pílula: brilho dourado curto, independente da contagem das moedas.
func flash_coins() -> void:
	if Motion.reduced: return
	if _flash_tween:
		_flash_tween.kill()
	coins_pill.modulate = Color(1.35, 1.2, 0.8)
	_flash_tween = create_tween()
	_flash_tween.tween_property(coins_pill, "modulate", Color.WHITE, 0.6)
