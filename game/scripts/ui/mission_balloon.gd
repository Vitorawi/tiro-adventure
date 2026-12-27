class_name MissionBalloon
extends Control
## O balão da tela de Missões (340×182): frase, desenhos ou selos, um botão só, plaquinha do prêmio e etiqueta do
## nome. Só mostra: quem decide o conteúdo é a tela, por `set_content`. Os nós nascem uma vez.
##
## Conteúdo: {key, name, index, total, text, chat, slots: [{icon, have, need, done, text?}], now, icon, have, need,
## prizes: [{kind, icon, amount, name, label?}], gold, btn: "" | "go" | "give" | "claim" | "open" | "play", btn_text, clock, more}
## Na compra (`BuyBalloon`): `label` troca o número do prêmio por um texto ("12 → 24") e `btn_cost` põe a moeda e o preço no botão.

signal action(kind: String)
signal turned(direction: int)
signal more
signal slot_tapped(index: int)
signal prize_tapped
signal tag_tapped  # etiqueta com reloginho

const SIZE := Vector2(340.0, 182.0)
const DIR := "res://assets/sprites/ui/missions/"
# Guardadas de uma vez: a que sai de cena não é descomprimida de novo na troca.
const BALLOON := preload(DIR + "ui_balloon.png")
const BALLOON_GOLD := preload(DIR + "ui_balloon_gold.png")
const TAIL := preload(DIR + "ui_tail.png")
const TAIL_GOLD := preload(DIR + "ui_tail_gold.png")
const SLOT := preload(DIR + "ui_slot.png")
const SLOT_NOW := preload(DIR + "ui_slot_now.png")
const GO_ORANGE := preload(HomeUi.DIR + "mission_go.png")
const GO_GREEN := preload(HomeUi.DIR + "mission_claim.png")
const MAX_SLOTS := 4
const MAX_PICS := 5
const MAX_PRIZES := 4
const GREEN := ["give", "claim", "open"]
const GO_RECT := Rect2(91.0, 114.0, 158.0, 56.0)
const GO_WIDE := 206.0  # com o preço, o botão vai até as setas
const COIN := preload(DIR + "coin.png")
const SINGLE: Array[int] = [25, 23, 21, 19]
const DOUBLE: Array[int] = [18, 17, 16, 15]
const CHAT: Array[int] = [20, 19, 18, 17]
const CHAT_LINE := 25.0
const DOUBLE_LINE := 20.0
const NAME_SIZES: Array[int] = [16, 15, 14, 13, 12]
const GOLD_TEXT := Color("ffcf6b")
const LINE_COLOR := Color("dcbf92")
const SHADOW := Color(0.27, 0.11, 0.02, 0.25)
const PLATE_RIGHT := 322.0
const PLATE_Y := -26.0
const PLATE_GAP := 8.0  # folga entre o nome e a plaquinha
const NAME_AT := Vector2(26.0, -14.0)
const TAG_PAD := 10.0  # a etiqueta tem 25 de altura; o alvo de toque, 45
const BEAT := 1.05
const NUDGE := 1.1

var _anim := HomeAnim.new()
var _holder := Control.new()  # todo o balão; a posição do nó é da tela
var _inside := Control.new()  # o que troca na conversa e na troca simples
var _art := TextureRect.new()
var _tail := TextureRect.new()
var _text: Label
var _pips := Control.new()
var _pictures: Array[TextureRect] = []
var _picture_shadows: Array[TextureRect] = []
var _big: TextureRect
var _padlock := Padlock.new()   # no lugar do desenho grande quando a coisa está trancada
var _count: Label
var _gold_icons: Array[TextureRect] = []
var _gold_shadows: Array[TextureRect] = []
var _gold_numbers: Array[Label] = []
var _slot_row := Control.new()
var _line := Panel.new()
var _slots: Array[Button] = []
var _go: Button
var _prev: Button
var _next: Button
var _more: Button
var _plate: Button
var _plate_art := NinePatchRect.new()
var _plate_icons: Array[TextureRect] = []
var _plate_numbers: Array[Label] = []
var _tag: Button
var _tag_name: Label
var _tag_count: Label
var _tag_clock := TextureRect.new()
var _gray := ShaderMaterial.new()

var _content: Dictionary = {}
var _latest: Dictionary = {}
var _two := false
var _clock := 0.0
var _press_at := Vector2.INF


func _init() -> void:
	name = "MissionBalloon"
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_PASS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_gray.shader = preload("res://assets/shaders/home_gray.gdshader")
	add_child(_anim)
	_box(_holder, self, "BalloonHolder", Rect2(Vector2.ZERO, SIZE))
	_holder.pivot_offset = Vector2(SIZE.x / 2.0, 0.0)
	_picture(_art, _holder, "BalloonArt")
	_art.stretch_mode = TextureRect.STRETCH_SCALE
	_box(_inside, _holder, "BalloonInside", Rect2(Vector2.ZERO, SIZE))
	_text = HomeUi.text(_inside, "", Rect2(), 25, Palette.WOOD_INK, Palette.WOOD_INK, 0, "BalloonText")
	_build_pips()
	_build_slots()
	_go = _button("BalloonGo", GO_RECT)
	var go_art := _picture(TextureRect.new(), _go, "Art")
	go_art.size = _go.size
	go_art.stretch_mode = TextureRect.STRETCH_SCALE
	_build_price_art()
	HomeUi.text(_go, "", Rect2(Vector2.ZERO, GO_RECT.size), 23, Color.WHITE, Color("8a3f00"), 3, "Caption")
	HomeUi.text(_go, "", Rect2(), 23, Color.WHITE, Color("2f6a08"), 3, "Cost")
	_go.pressed.connect(func() -> void: action.emit(str(_go.get_meta("kind", ""))))
	_prev = _arrow("BalloonPrev", Vector2(20.0, 119.0), true)
	_prev.pressed.connect(func() -> void: turned.emit(-1))
	_next = _arrow("BalloonNext", Vector2(274.0, 119.0), false)
	_next.pressed.connect(func() -> void: turned.emit(1))
	_more = _arrow("BalloonMore", Vector2(284.0, 127.0), false)
	_more.pressed.connect(func() -> void: more.emit())
	_picture(_tail, _holder, "BalloonTail")
	_tail.position = Vector2(154.0, -13.0)
	_tail.size = Vector2(32.0, 18.0)
	_build_plate()
	_build_tag()
	visible = false
	set_process(false)


func _ready() -> void:
	visibility_changed.connect(_wake)


# --- Montagem ------------------------------------------------------------------------------------------------

static func _box(node: Control, host: Control, node_name: String, rect: Rect2) -> Control:
	node.name = node_name
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.position = rect.position
	node.size = rect.size
	host.add_child(node)
	return node


static func _picture(node: TextureRect, host: Control, node_name: String) -> TextureRect:
	node.name = node_name
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	host.add_child(node)
	return node


static func _show_art(node: TextureRect, texture: Texture2D, rect: Rect2) -> void:
	node.texture = texture
	node.texture_filter = UiKit.filter_for(texture)
	var place := rect
	if texture != null and UiKit.is_pixel(texture):
		# Pixel só em escala inteira, centrado na caixa.
		var native := texture.get_size()
		var times := maxf(1.0, floorf(minf(rect.size.x / native.x, rect.size.y / native.y)))
		place = Rect2((rect.get_center() - native * times / 2.0).round(), native * times)
	node.position = place.position
	node.size = place.size
	node.pivot_offset = place.size / 2.0
	node.scale = Vector2.ONE
	node.visible = true


func _button(node_name: String, rect: Rect2, host: Control = null) -> Button:
	var button := Button.new()
	button.name = node_name
	button.focus_mode = Control.FOCUS_NONE
	button.position = rect.position
	button.size = rect.size
	button.pivot_offset = rect.size / 2.0
	for style: String in ["normal", "hover", "disabled", "focus", "pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	Motion.press(button)
	(host if host != null else _inside).add_child(button)
	return button


## O botão com preço é mais largo: a mesma arte em nove partes (os cantos não esticam) e a moeda.
func _build_price_art() -> void:
	var wide := NinePatchRect.new()
	wide.name = "WideArt"
	wide.texture = GO_GREEN
	wide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		wide.set("patch_margin_" + side, 48)
	var zoom := GO_RECT.size.y / GO_GREEN.get_height()
	wide.scale = Vector2.ONE * zoom
	wide.size = Vector2(0.0, GO_GREEN.get_height())
	wide.visible = false
	_go.add_child(wide)
	var coin := _picture(TextureRect.new(), _go, "Coin")
	coin.texture = COIN
	coin.size = Vector2(30.0, 30.0)
	coin.visible = false


func _arrow(node_name: String, at: Vector2, mirrored: bool) -> Button:
	var button := _button(node_name, Rect2(at, Vector2(46.0, 46.0)))
	var texture := load("res://assets/sprites/ui/cook_v2/cv_arrow.png") as Texture2D
	for part: String in ["Shadow", "Art"]:
		var picture := _picture(TextureRect.new(), button, part)
		picture.texture = texture
		picture.position = Vector2(1.0, 3.0 if part == "Shadow" else 1.0)
		picture.size = Vector2(44.0, 44.0)
		picture.flip_h = mirrored
		if part == "Shadow": picture.self_modulate = SHADOW
	return button


func _build_pips() -> void:
	_box(_pips, _inside, "BalloonPips", Rect2(Vector2.ZERO, SIZE))
	for i in MAX_PICS:
		_picture_shadows.append(_picture(TextureRect.new(), _pips, "PicShadow_%d" % i))
		_pictures.append(_picture(TextureRect.new(), _pips, "Pic_%d" % i))
	_big = _pictures[0]
	_padlock.name = "BalloonLock"
	_padlock.shaded = true
	_padlock.visible = false
	_pips.add_child(_padlock)
	_count = HomeUi.text(_pips, "", Rect2(), 28, Palette.WOOD_INK, Palette.WOOD_INK, 0, "PicCount")
	for i in MAX_PRIZES:
		_gold_shadows.append(_picture(TextureRect.new(), _pips, "GoldShadow_%d" % i))
		_gold_icons.append(_picture(TextureRect.new(), _pips, "Gold_%d" % i))
		_gold_numbers.append(HomeUi.text(_pips, "", Rect2(), 28, Palette.WOOD_INK, Palette.WOOD_INK, 0, "GoldCount_%d" % i))


func _build_slots() -> void:
	_box(_slot_row, _inside, "BalloonSlots", Rect2(Vector2.ZERO, SIZE))
	_line.name = "SlotLine"
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line.add_theme_stylebox_override("panel", UiKit.surface(LINE_COLOR, 3))
	_slot_row.add_child(_line)
	for i in MAX_SLOTS:
		var slot := _button("Slot_%d" % i, Rect2(), _slot_row)
		var art := _picture(TextureRect.new(), slot, "Art")
		art.stretch_mode = TextureRect.STRETCH_SCALE
		_picture(TextureRect.new(), slot, "Icon")
		var check := _picture(TextureRect.new(), slot, "Check")
		check.texture = load(HomeUi.DIR + "step_done.png")
		check.size = Vector2(22.0, 22.0)
		var pill := HomeUi.patch(slot, Rect2(0.0, 0.0, 34.0, 17.0), Palette.WOOD_INK, 9)
		pill.name = "Pill"
		HomeUi.text(pill, "", Rect2(0.0, 0.0, 34.0, 17.0), 12, Palette.WOOD_CREAM, Palette.WOOD_INK, 0, "Count")
		slot.pressed.connect(func() -> void: slot_tapped.emit(i))
		_slots.append(slot)


func _build_plate() -> void:
	_plate = _button("BalloonPrize", Rect2(0.0, PLATE_Y - 3.0, 90.0, 44.0), _holder)
	_plate_art.name = "Art"
	_plate_art.texture = load(DIR + "ui_plate.png")
	_plate_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right", "top", "bottom"]:
		_plate_art.set("patch_margin_" + side, 81)
	_plate_art.scale = Vector2.ONE / 3.0
	_plate_art.position = Vector2(-8.0, -5.0)
	_plate.add_child(_plate_art)
	for i in MAX_PRIZES:
		_plate_icons.append(_picture(TextureRect.new(), _plate, "Icon_%d" % i))
		var number := HomeUi.text(_plate, "", Rect2(), 21, Palette.WOOD_INK, Palette.WOOD_INK, 0, "Count_%d" % i)
		_plate_numbers.append(number)
	_plate.pressed.connect(func() -> void: prize_tapped.emit())


func _build_tag() -> void:
	_tag = _button("BalloonName", Rect2(NAME_AT - Vector2(0.0, TAG_PAD), Vector2(60.0, 45.0)), _holder)
	var back := HomeUi.patch(_tag, Rect2(0.0, TAG_PAD, 60.0, 25.0), Palette.WOOD_INK, 13)
	back.name = "Back"
	_tag_name = HomeUi.text(_tag, "", Rect2(), 16, Palette.WOOD_CREAM, Palette.WOOD_INK, 0, "Name")
	_tag_count = HomeUi.text(_tag, "", Rect2(), 16, GOLD_TEXT, Palette.WOOD_INK, 0, "Count")
	_picture(_tag_clock, _tag, "Clock")
	_tag_clock.texture = load("res://assets/sprites/ui/ctl/clock.svg")
	_tag_clock.self_modulate = Palette.WOOD_CREAM
	_tag_clock.size = Vector2(14.0, 14.0)
	_tag.pressed.connect(func() -> void: tag_tapped.emit())


# --- O que a tela pede ---------------------------------------------------------------------------------------

## `mode`: "" (troca simples), "enter" (o balão chega; "enter:150" espera antes), "deal:1" / "deal:-1" (sai por um lado,
## entra pelo outro).
func set_content(content: Dictionary, mode: String = "") -> void:
	if content.is_empty():
		leave()
		return
	var next := content.duplicate(true)
	if visible and next == _latest and not _anim.busy(&"leave"):
		return
	_latest = next
	var animate := is_visible_in_tree() or not visible
	if Motion.reduced or not animate:
		_stop()
		_put(next)
		return
	if not visible or mode.begins_with("enter") or _anim.busy(&"leave"):
		_stop()
		_put(next)
		_arrive(maxf(0.0, mode.get_slice(":", 1).to_float()) if mode.contains(":") else 0.0)
		return
	if mode.begins_with("deal:"):
		_deal(int(mode.get_slice(":", 1)))
		return
	if _anim.busy(&"out"):
		return  # a troca em andamento já pega o conteúdo mais novo
	if _signature(next) == _signature(_content):
		var before := _content
		_put(next)
		_pop_changed(before)
		return
	_swap()


func leave() -> void:
	if not visible:
		return
	_latest = {}
	_anim.stop(&"out")
	_anim.stop(&"deal")
	_anim.run(&"leave", 190, func(p: float) -> void:
		_holder.position = Vector2(0.0, 50.0 * p)
		_holder.scale = Vector2.ONE * lerpf(1.0, 0.86, p)
		_holder.modulate.a = 1.0 - p, HomeAnim.EASE_IN, 0.0, func() -> void:
		visible = false
		_content = {})


## Troca só a frase (toque num selo, nomes do prêmio).
func phrase(text: String) -> void:
	if not visible or _content.is_empty() or str(_content.get("text", "")) == text:
		return
	_content["text"] = text
	_latest = _content.duplicate(true)
	var y := _text.position.y
	_anim.run(&"phrase", 100, func(p: float) -> void:
		_text.position.y = y - 7.0 * p
		_text.modulate.a = 1.0 - p, HomeAnim.EASE_IN, 0.0, func() -> void:
		_put_text(_content)
		var top := _text.position.y
		_anim.run(&"phrase", 180, func(p: float) -> void:
			_text.position.y = top + 9.0 * (1.0 - p)
			_text.modulate.a = p))


## Troca só o nome da etiqueta, sem refazer o balão (várias prontas: as pessoas se revezam).
func rename(who: String) -> void:
	if _content.is_empty():
		return
	_content["name"] = who
	_latest = _content.duplicate(true)
	_put_tag(_content)
	if not Motion.reduced:
		_pop(_tag, 1.16, 220.0, 0.0)


# --- A dança dos prêmios (`MissionDance`) ----------------------------------------------------------------------

## O toque valeu: o botão e as setas somem. O próximo `set_content` põe tudo de volta.
func take_buttons_away() -> void:
	_latest = {}
	for button: Button in [_go, _prev, _next]:
		if button.visible:
			_vanish(button, func() -> void: button.visible = false)


## Um sumiço curto no lugar (170 ms). Protótipo: `off1`.
func _vanish(node: Control, done := Callable()) -> void:
	_anim.run(node, 170, func(p: float) -> void:
		var at := [0.0, 0.45, 1.0]
		node.scale = Vector2.ONE * float(HomeAnim.keys(at, [1.0, 0.84, 0.3], p))
		node.modulate.a = float(HomeAnim.keys(at, [1.0, 1.0, 0.0], p)), HomeAnim.EASE, 0.0, done)


## O carimbo bateu: o balão afunda e volta.
func push() -> void:
	_anim.run(&"push", 230, func(p: float) -> void:
		var at := [0.0, 0.25, 0.6, 1.0]
		_holder.position.y = float(HomeAnim.keys(at, [0.0, 5.0, -2.0, 0.0], p))
		_holder.scale = Vector2.ONE * float(HomeAnim.keys(at, [1.0, 0.985, 1.0, 1.0], p)))


## O obrigado no lugar da frase.
func thank(text: String) -> void:
	_anim.stop(&"phrase")
	_latest = {}
	_content["text"] = text
	_text.modulate.a = 1.0
	_put_text(_content)
	_text.pivot_offset = _text.size / 2.0
	_pop(_text, 1.16, 260.0, 0.0)


## O desenho, a sombra e o número de cada prêmio à vista: a linha grande da dourada, ou a plaquinha.
func _prize_nodes() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var gold := bool(_content.get("gold", false))
	var prizes: Array = _content.get("prizes", [])
	for i in mini(prizes.size(), MAX_PRIZES):
		var picture := _gold_icons[i] if gold else _plate_icons[i]
		if picture.visible and (gold or _plate.visible):
			result.append({"prize": prizes[i], "picture": picture, "shadow": _gold_shadows[i] if gold else null,
				"number": _gold_numbers[i] if gold else _plate_numbers[i]})
	return result


## De onde cada prêmio sai voando: [{kind, amount, art, rect, off, label_off}].
func prize_sources() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for nodes: Dictionary in _prize_nodes():
		var prize: Dictionary = nodes.prize
		result.append({"kind": str(prize.kind), "amount": int(prize.amount), "art": prize.icon,
			"rect": (nodes.picture as Control).get_global_rect(), "off": _take_prize.bind(nodes), "label_off": _drop_number.bind(nodes)})
	return result


func _drop_number(nodes: Dictionary) -> void:
	var number := nodes.number as Label
	if number.visible:
		number.pivot_offset = number.size / 2.0
		_vanish(number, func() -> void: number.visible = false)


## A moeda e a sacola encolhem no lugar (o que voa sai delas); os outros somem já, porque o próprio desenho é que voa.
func _take_prize(nodes: Dictionary) -> void:
	_latest = {}
	_drop_number(nodes)
	var shadow := nodes.shadow as TextureRect
	if shadow != null:
		shadow.visible = false
	var picture := nodes.picture as TextureRect
	_anim.stop(picture)
	if str(nodes.prize.kind) in ["coin", "bag"]:
		_vanish(picture, func() -> void: picture.visible = false)
	else:
		picture.visible = false
	if not bool(_content.get("gold", false)) and not _plate_icons.any(func(icon: TextureRect) -> bool:
			return icon.visible and not _anim.busy(icon)):
		_anim.run(_plate, 190, func(p: float) -> void: _plate.modulate.a = 1.0 - p, HomeAnim.EASE, 0.0, func() -> void:
			_plate.visible = false)


## Os prêmios destes tipos pulam no lugar; o que não está à vista está dentro da sacola.
func hop_prizes(kinds: Array[String]) -> void:
	var nodes := _prize_nodes()
	for order in kinds.size():
		var found := nodes.filter(func(entry: Dictionary) -> bool: return str(entry.prize.kind) == kinds[order])
		if found.is_empty():
			found = nodes.filter(func(entry: Dictionary) -> bool: return str(entry.prize.kind) == "bag")
		for entry: Dictionary in found:
			for part: Variant in [entry.shadow, entry.picture, entry.number]:
				if part != null and (part as Control).visible:
					_hop_node(part as Control, order * 60.0)


func _hop_node(node: Control, delay: float) -> void:
	var rest: Vector2 = node.get_meta("rest", node.position)
	node.set_meta("rest", rest)
	node.pivot_offset = node.size / 2.0
	_anim.run(node, 360, func(p: float) -> void:
		var at := [0.0, 0.35, 0.7, 1.0]
		node.position.y = rest.y + float(HomeAnim.keys(at, [0.0, -9.0, 2.0, 0.0], p))
		node.scale = Vector2.ONE * float(HomeAnim.keys(at, [1.0, 1.12, 0.97, 1.0], p)), HomeAnim.EASE_OUT, delay)


## O meio dos `count` primeiros desenhos do pedido, na tela: de lá sai o que se entrega.
func give_points(count: int) -> Array[Vector2]:
	var drawn: Array[Control] = []
	if _slot_row.visible:
		drawn.append(_slots[clampi(int(_content.get("now", 0)), 0, MAX_SLOTS - 1)])
	else:
		for picture: TextureRect in _pictures:
			if picture.visible:
				drawn.append(picture)
	var result: Array[Vector2] = []
	for i in count:
		result.append(get_global_rect().get_center() if drawn.is_empty() else drawn[mini(i, drawn.size() - 1)].get_global_rect().get_center())
	return result


func hide_pictures() -> void:
	_latest = {}
	_pips.visible = false
	_slot_row.visible = false


## Onde uma peça está na tela (mãozinha e voos).
func rect_of(node_name: String) -> Rect2:
	var node := find_child(node_name, true, false) as Control
	return Rect2() if node == null else node.get_global_rect()


# --- Desenho do estado -----------------------------------------------------------------------------------------

## Tudo o que não é contagem: se só ela mudou, o balão não troca.
static func _signature(content: Dictionary) -> String:
	var copy := content.duplicate(true)
	copy.erase("have")
	for slot: Dictionary in copy.get("slots", []):
		slot.erase("have")
		slot.erase("done")
	copy.erase("now")
	return str(copy)


func _stop() -> void:
	for key: StringName in [&"leave", &"out", &"deal", &"phrase", &"art", &"push"]:
		_anim.stop(key)


func _put(content: Dictionary) -> void:
	_content = content.duplicate(true)
	visible = true
	_holder.position = Vector2.ZERO
	_holder.scale = Vector2.ONE
	_holder.rotation = 0.0
	_holder.modulate.a = 1.0
	_inside.modulate.a = 1.0
	_text.modulate.a = 1.0
	_text.scale = Vector2.ONE
	_pips.visible = true
	# O que a dança dos prêmios deixou no meio do caminho (ou já encolheu) volta inteiro.
	for group: Array in [_gold_icons, _gold_shadows, _gold_numbers, _plate_icons, _plate_numbers, [_go, _prev, _next, _plate, _text]]:
		for node: Control in group:
			_anim.stop(node)
			node.scale = Vector2.ONE
			node.modulate.a = 1.0
			node.remove_meta("rest")
	var gold := bool(content.get("gold", false))
	var chat := bool(content.get("chat", false))
	mouse_filter = Control.MOUSE_FILTER_STOP if chat else Control.MOUSE_FILTER_PASS
	# A arte sai inteira, com a sombra em volta (margem 12; a dourada, 14).
	var pad := 14.0 if gold else 12.0
	_art.texture = BALLOON_GOLD if gold else BALLOON
	_art.position = -Vector2.ONE * pad
	_art.size = SIZE + Vector2.ONE * pad * 2.0
	_tail.texture = TAIL_GOLD if gold else TAIL
	var slots: Array = [] if chat or gold else content.get("slots", [])
	_put_text(content)
	_put_pictures(content, slots)
	_put_slots(content, slots)
	_put_buttons(content)
	_put_plate(content)
	_put_tag(content)
	_wake()


func _is_wide(value: String) -> bool:
	return HomeText.width_of(value, SINGLE[-1]) > 316.0


func _put_text(content: Dictionary) -> void:
	var value := str(content.get("text", ""))
	var chat := bool(content.get("chat", false))
	var gold := bool(content.get("gold", false))
	var slots: Array = [] if chat or gold else content.get("slots", [])
	_two = not chat and _is_wide(value)
	for slot: Dictionary in slots:
		_two = _two or (not chat and _is_wide(str(slot.get("text", ""))))
	if chat:
		_fit(value, Rect2(26.0, 0.0, 288.0, 176.0), CHAT, 4, CHAT_LINE)
		return
	var top := 64.0
	if gold:
		top = 13.0
	elif slots.size() > 1:
		top = 16.0
	elif _picture_need(content) > 0:
		top = 20.0
	elif str(content.get("btn", "")) != "":
		top = 50.0 if content.has("btn_cost") else 40.0
	if _is_wide(value):
		# Duas linhas na mesma altura de sempre, sem descer nos desenhos.
		_fit(value, Rect2(20.0, maxf(6.0, top - 2.0), 300.0, 40.0), DOUBLE, 2, DOUBLE_LINE)
	else:
		_fit(value, Rect2(12.0, 16.0 if _two else top - 2.0, 316.0, 40.0 if _two else 29.0), SINGLE, 1, 0.0)


func _fit(value: String, rect: Rect2, sizes: Array[int], lines: int, line: float) -> void:
	var plan := HomeText.fit(_text, value, rect.size.x, sizes, lines)
	if line > 0.0:
		_text.add_theme_constant_override("line_spacing", roundi(line - HomeText.font().get_height(int(plan.px))))
	_text.position = rect.position
	_text.size = rect.size


static func _picture_need(content: Dictionary) -> int:
	if content.get("icon") == null or bool(content.get("gold", false)) or bool(content.get("chat", false)) \
			or (content.get("slots", []) as Array).size() > 1:
		return 0
	return maxi(1, int(content.get("need", 0)))


func _put_pictures(content: Dictionary, slots: Array) -> void:
	for i in MAX_PICS:
		_pictures[i].visible = false
		_pictures[i].material = null
		_picture_shadows[i].visible = false
	for i in MAX_PRIZES:
		_gold_icons[i].visible = false
		_gold_shadows[i].visible = false
		_gold_numbers[i].visible = false
	_count.visible = false
	_padlock.visible = false
	_padlock.alive = false
	if bool(content.get("gold", false)):
		_put_gold(content.get("prizes", []))
		return
	var need := _picture_need(content)
	if need == 0 or not slots.is_empty() and slots.size() > 1:
		return
	var art: Texture2D = content.icon
	var have := int(content.get("have", 0))
	var y := 63.0 if _two else 57.0
	if art == Padlock.WHOLE:
		_padlock.size = Vector2(56.0, 56.0)
		_padlock.position = Vector2(SIZE.x / 2.0 - 28.0, y - 8.0)
		_padlock.visible = true
		_padlock.alive = true
	elif need == 1:
		_shadowed(_big, _picture_shadows[0], art, Rect2(145.0, y - 5.0, 50.0, 50.0))
	elif need <= MAX_PICS:
		var x := SIZE.x / 2.0 - (need * 38.0 + (need - 1) * 7.0) / 2.0
		for i in need:
			_show_art(_pictures[i], art, Rect2(x + i * 45.0, y, 38.0, 38.0))
			_pictures[i].material = null if i < have else _gray
	else:
		var counted := "%d/%d" % [have, need]
		var width := ceilf(HomeText.width_of(counted, 28))
		var x := SIZE.x / 2.0 - (50.0 + 7.0 + width) / 2.0
		_shadowed(_big, _picture_shadows[0], art, Rect2(x, y - 5.0, 50.0, 50.0))
		_count.visible = true
		_count.text = counted
		_count.position = Vector2(x + 57.0, y)
		_count.size = Vector2(width, 40.0)
		_count.pivot_offset = _count.size / 2.0


func _shadowed(picture: TextureRect, shadow: TextureRect, art: Texture2D, rect: Rect2) -> void:
	_show_art(picture, art, rect)
	_show_art(shadow, art, Rect2(rect.position + Vector2(0.0, 2.0), rect.size))
	shadow.self_modulate = SHADOW


## Os prêmios grandes, na linha deles (y 50 a 100), centrados.
func _put_gold(prizes: Array) -> void:
	var many := prizes.size() > 3
	var px := 38.0 if many else 47.0
	var font_px := 22 if many else 28
	var after := 3.0 if many else 8.0
	var shown := mini(prizes.size(), MAX_PRIZES)
	var widths: Array[float] = []
	var total := 0.0
	for i in shown:
		var entry: Dictionary = prizes[i]
		var number := str(int(entry.amount)) if entry.kind == "coin" or int(entry.amount) > 1 else ""
		var width := 0.0 if number == "" else ceilf(HomeText.width_of(number, font_px))
		widths.append(width)
		total += px + (0.0 if number == "" else 6.0 + width + after) + (6.0 if i > 0 else 0.0)
	var x := SIZE.x / 2.0 - total / 2.0
	for i in shown:
		var entry: Dictionary = prizes[i]
		_shadowed(_gold_icons[i], _gold_shadows[i], entry.icon, Rect2(x, 75.0 - px / 2.0, px, px))
		_gold_shadows[i].position.y += 1.0
		x += px
		if widths[i] > 0.0:
			var label := _gold_numbers[i]
			label.visible = true
			label.text = str(int(entry.amount))
			HomeUi.resize(label, font_px)
			label.position = Vector2(x + 6.0, 50.0)
			label.size = Vector2(widths[i], 50.0)
			x += 6.0 + widths[i] + after
		x += 6.0


func _put_slots(content: Dictionary, slots: Array) -> void:
	var count := mini(slots.size(), MAX_SLOTS) if slots.size() > 1 else 0
	_slot_row.visible = count > 0
	var px := 46.0 if _two else 52.0
	var step := 62.0 if _two else 66.0
	var top := 59.0 if _two else 48.0
	var ratio := px / 52.0
	var first := SIZE.x / 2.0 - (count - 1) * step / 2.0
	_line.position = Vector2(first, top + (23.0 if _two else 26.0))
	_line.size = Vector2(maxf(0.0, (count - 1) * step), 6.0)
	for i in MAX_SLOTS:
		var slot := _slots[i]
		slot.visible = i < count
		if i >= count:
			continue
		var data: Dictionary = slots[i]
		var done := bool(data.get("done", false))
		var now := not done and i == int(content.get("now", 0))
		slot.position = Vector2(first + i * step - px / 2.0, top)
		slot.size = Vector2(px, px)
		slot.pivot_offset = slot.size / 2.0
		slot.scale = Vector2.ONE
		var art := slot.get_node("Art") as TextureRect
		var pad := (10.0 if now else 2.0) * ratio
		art.texture = SLOT_NOW if now else SLOT
		art.position = -Vector2.ONE * pad
		art.size = Vector2.ONE * (px + pad * 2.0)
		var icon := slot.get_node("Icon") as TextureRect
		var icon_px := 34.0 if _two else 36.0
		var inset := 6.0 if _two else 8.0
		_show_art(icon, data.icon, Rect2(inset, inset, icon_px, icon_px))
		icon.modulate.a = 1.0 if done or now else 0.62
		var check := slot.get_node("Check") as TextureRect
		check.visible = done
		check.position = Vector2(px + 5.0 - 22.0, -4.0)
		check.pivot_offset = check.size / 2.0
		check.scale = Vector2.ONE
		var pill := slot.get_node("Pill") as Panel
		var need := int(data.get("need", 1))
		pill.visible = need > 1 and not done
		if pill.visible:
			var label := pill.get_node("Count") as Label
			label.text = "%d/%d" % [int(data.get("have", 0)), need]
			var width := maxf(34.0, ceilf(HomeText.width_of(label.text, 12)) + 12.0)
			pill.size = Vector2(width, 17.0)
			pill.position = Vector2((px - width) / 2.0, px - 17.0 + (6.0 if _two else 8.0))
			label.size = pill.size


func _put_buttons(content: Dictionary) -> void:
	var chat := bool(content.get("chat", false))
	var kind := "" if chat else str(content.get("btn", ""))
	_go.visible = kind != ""
	_go.scale = Vector2.ONE
	_go.set_meta("kind", kind)
	if _go.visible:
		var green := kind in GREEN
		(_go.get_node("Art") as TextureRect).texture = GO_GREEN if green else GO_ORANGE
		var caption := _go.get_node("Caption") as Label
		caption.theme = HomeUi.theme(23, Color.WHITE, Color("2f6a08") if green else Color("8a3f00"), 3)
		caption.text = str(content.get("btn_text", ""))
		_put_cost(caption, int(content.get("btn_cost", 0)))
	var arrows := kind != "" and not bool(content.get("gold", false)) and int(content.get("total", 1)) > 1
	for button: Button in [_prev, _next]:
		button.visible = arrows
		button.scale = Vector2.ONE
	_more.visible = chat and bool(content.get("more", true))  # a saudação não tem próxima fala
	_more.scale = Vector2.ONE


## "Comprar" + moeda + preço, centrados juntos no botão largo; sem preço, o botão de sempre.
func _put_cost(caption: Label, cost: int) -> void:
	var price := _go.get_node("Cost") as Label
	var coin := _go.get_node("Coin") as TextureRect
	var wide := _go.get_node("WideArt") as NinePatchRect
	for part: Control in [price, coin, wide]:
		part.visible = cost > 0
	(_go.get_node("Art") as TextureRect).visible = cost <= 0
	var width := GO_WIDE if cost > 0 else GO_RECT.size.x
	_go.position = Vector2(SIZE.x / 2.0 - width / 2.0, GO_RECT.position.y)
	_go.size = Vector2(width, GO_RECT.size.y)
	_go.pivot_offset = _go.size / 2.0
	caption.position = Vector2.ZERO
	caption.size = _go.size
	if cost <= 0:
		return
	wide.size.x = width / wide.scale.x
	price.text = str(cost)
	var px := 23
	var words := 0.0
	var number := 0.0
	while px > 17:
		words = ceilf(HomeText.width_of(caption.text, px))
		number = ceilf(HomeText.width_of(price.text, px))
		if words + number + 30.0 + 12.0 <= width - 30.0:
			break
		px -= 1
	HomeUi.resize(caption, px)
	HomeUi.resize(price, px)
	var x := (width - (words + number + 30.0 + 12.0)) / 2.0
	caption.position = Vector2(x, 0.0)
	caption.size = Vector2(words, GO_RECT.size.y)
	coin.position = Vector2(x + words + 8.0, 11.0)
	price.position = Vector2(x + words + 42.0, 0.0)
	price.size = Vector2(number, GO_RECT.size.y)


func show_tail(on: bool) -> void:
	_tail.visible = on


## Afinar o rabinho para quem está em cima: `x` é o meio dele, em px do balão. Ele fica no vão entre o nome e a
## plaquinha; sem vão, some.
func aim(x: float) -> void:
	var half := 17.0
	var left := 40.0
	var right := SIZE.x - 40.0
	for label: Control in [_tag, _plate]:
		if not label.visible:
			continue
		if label.position.x < SIZE.x * 0.3:
			left = maxf(left, label.position.x + label.size.x + half)
		else:
			right = minf(right, label.position.x - half)
	_tail.visible = right >= left
	_tail.position.x = clampf(x, left, maxf(left, right)) - _tail.size.x / 2.0


func _put_plate(content: Dictionary) -> void:
	var prizes: Array = [] if bool(content.get("chat", false)) or bool(content.get("gold", false)) else content.get("prizes", [])
	_plate.visible = not prizes.is_empty()
	_plate.scale = Vector2.ONE
	var x := 12.0
	for i in MAX_PRIZES:
		var shown := i < prizes.size()
		_plate_icons[i].visible = shown
		_plate_numbers[i].visible = false
		if not shown:
			continue
		var entry: Dictionary = prizes[i]
		if i > 0:
			x += 5.0
		# A plaquinha tem 38 de altura; o alvo de toque, 44 (3 acima e 3 abaixo).
		_show_art(_plate_icons[i], entry.icon, Rect2(x, 8.0, 28.0, 28.0))
		x += 28.0
		var words := str(entry.get("label", ""))
		if words != "" or entry.kind == "coin" or int(entry.amount) > 1:
			var label := _plate_numbers[i]
			label.visible = true
			label.text = words if words != "" else str(int(entry.amount))
			var width := ceilf(HomeText.width_of(label.text, 21))
			label.position = Vector2(x + 5.0, 3.0)
			label.size = Vector2(width, 38.0)
			x += 5.0 + width
	if prizes.is_empty():
		return
	var width := x + 16.0
	_plate.position = Vector2(NAME_AT.x if content.get("plate_left", false) else PLATE_RIGHT - width, PLATE_Y - 3.0)
	_plate.size = Vector2(width, 44.0)
	_plate.pivot_offset = _plate.size / 2.0
	_plate_art.size = Vector2(width + 16.0, 54.0) * 3.0


func _put_tag(content: Dictionary) -> void:
	var who := str(content.get("name", ""))
	_tag.visible = who != ""
	_tag.scale = Vector2.ONE
	if who == "":
		return
	var total := int(content.get("total", 1))
	var fraction := "%d/%d" % [int(content.get("index", 1)), total] if total > 1 else ""
	var clock := int(content.get("clock", 0)) > 0
	var room := (_plate.position.x - PLATE_GAP if _plate.visible else SIZE.x - 12.0) - NAME_AT.x
	# O nome perde o "1/5" antes de encolher.
	if fraction != "" and _tag_width(who, fraction, clock, NAME_SIZES[0]) > room:
		fraction = ""
	var px := NAME_SIZES[0]
	for candidate: int in NAME_SIZES:
		px = candidate
		if _tag_width(who, fraction, clock, px) <= room:
			break
	var width := _tag_width(who, fraction, clock, px)
	_tag.size = Vector2(width, 45.0)
	_tag.pivot_offset = _tag.size / 2.0
	_tag.mouse_filter = Control.MOUSE_FILTER_STOP if clock else Control.MOUSE_FILTER_IGNORE
	(_tag.get_node("Back") as Panel).size = Vector2(width, 25.0)
	var x := 14.0
	HomeUi.resize(_tag_name, px)
	_tag_name.text = who
	_tag_name.position = Vector2(x, TAG_PAD)
	_tag_name.size = Vector2(ceilf(HomeText.width_of(who, px)), 25.0)
	x += _tag_name.size.x
	_tag_count.visible = fraction != ""
	if fraction != "":
		HomeUi.resize(_tag_count, px)
		_tag_count.text = fraction
		var part := ceilf(HomeText.width_of(fraction, px))
		_tag_count.position = Vector2(x + 7.0, TAG_PAD)
		_tag_count.size = Vector2(part, 25.0)
		x += 7.0 + part
	_tag_clock.visible = clock
	_tag_clock.position = Vector2(x + 4.0, TAG_PAD + 5.5)


static func _tag_width(who: String, fraction: String, clock: bool, px: int) -> float:
	var width := 28.0 + ceilf(HomeText.width_of(who, px))
	if fraction != "":
		width += 7.0 + ceilf(HomeText.width_of(fraction, px))
	return width + (18.0 if clock else 0.0)


# --- Movimento ---------------------------------------------------------------------------------------------------

## Quando alguém vem voando da faixa, o balão espera (`delay`), sobe vazio e fala logo depois.
func _arrive(delay: float = 0.0) -> void:
	_anim.run(&"deal", 360, func(p: float) -> void:
		_holder.position.y = float(HomeAnim.keys([0.0, 0.7, 1.0], [46.0, -5.0, 0.0], p))
		_holder.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.7, 1.0], [0.8, 1.02, 1.0], p))
		_holder.modulate.a = float(HomeAnim.keys([0.0, 0.7, 1.0], [0.0, 1.0, 1.0], p)), HomeAnim.EASE_OUT, delay)
	_speak(120.0 if delay <= 0.0 else delay + 140.0)


## Troca simples: o de antes some (110 ms), espera até 120 e o novo entra.
func _swap() -> void:
	_anim.run(&"out", 120, func(p: float) -> void:
		var fade := 1.0 - minf(1.0, p * 120.0 / 110.0)
		_inside.modulate.a = fade
		_plate.modulate.a = fade
		_tag.modulate.a = fade, HomeAnim.LINEAR, 0.0, func() -> void:
		_plate.modulate.a = 1.0
		_tag.modulate.a = 1.0
		_put(_latest)
		_speak(0.0))


## Outro pedido da mesma pessoa: um sai por um lado, o outro entra pelo outro.
func _deal(direction: int) -> void:
	var from := _holder.position.x
	_anim.run(&"out", 140, func(p: float) -> void:
		_holder.position.x = lerpf(from, -90.0 * direction, p)
		_holder.rotation_degrees = -6.0 * direction * p
		_holder.modulate.a = 1.0 - p, HomeAnim.EASE_IN, 0.0, func() -> void:
		_put(_latest)
		_anim.run(&"deal", 260, func(p: float) -> void:
			_holder.position.x = float(HomeAnim.keys([0.0, 0.68, 1.0], [84.0 * direction, -6.0 * direction, 0.0], p))
			_holder.rotation_degrees = float(HomeAnim.keys([0.0, 0.68, 1.0], [4.0 * direction, 0.0, 0.0], p))
			_holder.modulate.a = float(HomeAnim.keys([0.0, 0.68, 1.0], [0.0, 1.0, 1.0], p)))
		_speak(30.0))


func _speak(delay: float) -> void:
	var top := _text.position.y
	_anim.run(&"phrase", 220, func(p: float) -> void:
		_text.position.y = top + 12.0 * (1.0 - p)
		_text.modulate.a = p, HomeAnim.EASE_OUT, delay)
	var drawn: Array[Control] = []
	for picture: TextureRect in _pictures:
		if picture.visible: drawn.append(picture)
	if _padlock.visible:
		_padlock.pivot_offset = _padlock.size / 2.0
		drawn.append(_padlock)
	if _picture_shadows[0].visible:
		_pop(_picture_shadows[0], 1.25, 280.0, delay + 110.0)
	if _count.visible: drawn.append(_count)
	for i in MAX_PRIZES:
		if _gold_icons[i].visible: drawn.append(_gold_icons[i])
		if _gold_numbers[i].visible:
			_gold_numbers[i].pivot_offset = _gold_numbers[i].size / 2.0
			drawn.append(_gold_numbers[i])
	for slot: Button in _slots:
		if slot.visible and _slot_row.visible: drawn.append(slot)
	for i in drawn.size():
		_pop(drawn[i], 1.25, 280.0, delay + 110.0 + i * 60.0)
	for button: Button in [_go, _prev, _next]:
		if button.visible: _pop(button, 1.16, 320.0, delay + 190.0)
	if _more.visible: _pop(_more, 1.16, 300.0, delay + 320.0)
	if _tag.visible: _pop(_tag, 1.16, 240.0, delay + 60.0)
	if _plate.visible: _pop(_plate, 1.16, 300.0, delay + 260.0)


## Só a conta mudou: só o que é novo salta.
func _pop_changed(before: Dictionary) -> void:
	var have := int(_content.get("have", 0))
	for i in range(int(before.get("have", 0)), mini(have, MAX_PICS)):
		if _pictures[i].visible: _pop(_pictures[i], 1.25, 280.0, 0.0)
	if _count.visible and have != int(before.get("have", 0)):
		_pop(_count, 1.35, 260.0, 0.0)
	var old: Array = before.get("slots", [])
	var slots: Array = _content.get("slots", [])
	for i in mini(slots.size(), MAX_SLOTS):
		if i < old.size() and _slots[i].visible and old[i] != slots[i]:
			var check := _slots[i].get_node("Check") as TextureRect
			_pop(check if check.visible else _slots[i], 1.25, 280.0, 0.0)


func _pop(target: Control, peak: float, ms: float, delay: float) -> void:
	_anim.run(target, ms, func(p: float) -> void:
		target.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.7, 1.0], [0.0, peak, 1.0], p)), HomeAnim.EASE_OUT, delay)


## O botão dourado pulsa e a seta da conversa chama: só trabalha quando um dos dois está à vista.
func _wake() -> void:
	set_process(is_visible_in_tree() and not Motion.reduced and (_more.visible or (bool(_content.get("gold", false)) and _go.visible)))


func _process(delta: float) -> void:
	_clock += delta
	if _more.visible:
		var p := fmod(_clock, NUDGE) / NUDGE
		var shift := float(HomeAnim.keys([0.0, 0.5, 1.0], [0.0, 4.0, 0.0], p, HomeAnim.EASE_IN_OUT))
		(_more.get_node("Art") as TextureRect).position.x = 1.0 + shift
		(_more.get_node("Shadow") as TextureRect).position.x = 1.0 + shift
	if bool(_content.get("gold", false)) and not _anim.busy(_go) and not _go.button_pressed:
		var p := fmod(_clock, BEAT) / BEAT
		_go.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.5, 1.0], [1.0, 1.07, 1.0], p, HomeAnim.EASE_IN_OUT))


## Na conversa o balão inteiro aceita o toque (arrastar não conta).
func _gui_input(event: InputEvent) -> void:
	if not bool(_content.get("chat", false)) or not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		_press_at = event.position
	elif _press_at.distance_to(event.position) < 10.0:
		more.emit()
