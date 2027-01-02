class_name BoxBoard
extends Control
## A caixa do Feirante (aba Encomenda da carroça): três pratos, a caixa fecha, ele leva e as estrelas enchem o nível.
## Tudo numa tela só. As regras moram em `BoxRules` e no `GameState` (`box_*`); aqui só se mostra e se escolhe.
## Medidas em 360 de largura, as do protótipo aprovado (docs/plans/feirante/README.md). Quem põe na tela é a `MarketStall`.

const DIR := "res://assets/sprites/ui/market/box/"
const STAR_ON := "res://assets/sprites/ui/cook_together/v3/star_on.png"
const STAR_OFF := "res://assets/sprites/ui/cook_together/v3/star_off.png"
const INK := MarketStall.INK
const SOFT := MarketStall.SOFT
const CREAM := MarketStall.CREAM
const DARK := Color("3b1704")
const COUNT_INK := Color("c2470e")
const WIDE := 360.0
const CRATE := Vector2(356.0, 356.0 * 510.0 / 1120.0)
const LID := Vector2(356.0, 356.0 * 302.0 / 1120.0)
const SLOT_X := [88.0, 179.0, 270.0]
const FRONT := 0.539  # daqui para baixo é a tábua da frente da caixa
const MAN := Vector2(170.0, 148.75)
const DISH := 86.0
const CARD := Vector2(88.0, 152.0)
const CARD_STEP := 90.0
const LANE := Rect2(98.0, 22.0, 262.0, 164.0)
const PILLS := {"green": [193.0, 90.0], "orange": [176.0, 82.0], "bar": [222.0, 104.0], "plate": [124.0, 58.0]}  # altura da peça e canto
const SETTLE := [0.3, 1.35, 0.5, 1.0]
const SOFT_OUT := [0.2, 0.8, 0.3, 1.0]
const FALL := [0.5, 0.0, 0.9, 0.5]
const MASCULINE := ["arroz", "ovo", "milho", "peixe", "leite", "peixe_grande"]

## As telas que a caixa pede a quem a segura: abrir a cozinha no Inventar (tipo) e descer/subir a barra de baixo.
signal kitchen_asked(type: String)
signal bar_asked(shown: bool)
signal back_asked()  # o "?" tocado na aba Comprar: a explicação mora na Encomenda

var phase := "arrive"  # arrive, fill, full, send, gift, result

var _anim := HomeAnim.new()
var _tall := 758.0
var _gap := {}  # onde cada andar fica nesta altura de tela
var _view := {}
var _shelf: Array = []
var _level_now := {}
var _mute := false
var _ready_once := false
var _clock := 0.0
var _step := 0

var _back := Control.new()
var _dots: Array[Control] = []
var _man := Control.new()
var _poses := {}
var _pose := ""
var _pose_until := 0.0
var _next_blink := 2.0
var _coins := Control.new()
var _coins_text: Label
var _coins_shown := -1
var _level: Button  # o marcador: medalha do nível e quanto já juntou
var _level_icon: TextureRect
var _level_card := Control.new()  # o balãozinho que abre ao tocar no marcador
var _medal: Control
var _medal_text: Label
var _level_count: Label
var _crate := Control.new()
var _crate_art: TextureRect
var _crate_front: TextureRect
var _slots := {}  # tipo -> as peças do lugar
var _plates := Control.new()
var _lid: TextureRect
var _value := Control.new()
var _value_stars: Array[TextureRect] = []
var _value_shown := 6
var _deal := Control.new()
var _tip: Button
var _tip_seal: Control
var _who := Control.new()
var _tray := Control.new()
var _tray_icons := {}  # ingrediente -> [desenhos]
var _few: Button
var _shelf_box := Control.new()
var _invent: Button
var _lane := Control.new()
var _row := Control.new()
var _empty_text: Label
var _cards := {}  # item -> cartão
var _row_x := 0.0
var _row_speed := 0.0
var _ok := Control.new()
var _close: Button
var _balloon := Control.new()
var _balloon_art: NinePatchRect
var _speech: Label
var _said := ""
var _guided := ""
var _help: Button
var _demo := BoxDemo.new()
var _veiled: Array[String] = []  # na primeira caixa: o que ele ainda não apresentou ("value", "tray", "shelf")
var _veil_at := 0.0
var _pointed := ""  # peça de que o guia fala: ela mesma se mexe
var _wave_at := 0.0
var _air := Control.new()
var _stage := Control.new()  # presente e resultado
var _finger := {}
var _flying := {}  # tipo -> true enquanto o prato está no ar
var _man_y := 0.0
var _man_hop := 0.0
var _man_squash := Vector2.ONE
var _rays: Array[Control] = []
var _ghost: TextureRect
var _gift_button: Button
var _next: Button


static func art(file: String) -> Texture2D:
	return load(DIR + file) as Texture2D


static func ingredient_art(id: String) -> Texture2D:
	return QuestArt.item(str(DishRules.ingredient(id).items[0]))


static func dish_art(item: String) -> Texture2D:
	return StationWood.food_texture(item)


## "a cenoura", "o ovo", "a sopinha".
static func the(id: String, kind: String = "") -> String:
	if kind == "type":
		return ("o " if id in ["petisco", "biscoito", "mingau"] else "a ") + id
	var row: Dictionary = DishRules.ingredient(id)
	return ("o " if id in MASCULINE else "a ") + str(row.get("name", id)).to_lower()


# --- Peças ----------------------------------------------------------------------------

func _group(node: Control, host: Control, node_name: String, rect: Rect2 = Rect2()) -> Control:
	node.name = node_name
	node.position = rect.position
	node.size = rect.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(node)
	return node


func _pic(host: Control, texture: Texture2D, rect: Rect2, node_name: String = "Pic") -> TextureRect:
	return SeedBox.pic(host, texture, rect, node_name)


## Peça pintada que estica sem deformar: o canto acompanha a altura.
func _skin(host: Control, kind: String, rect: Rect2, node_name: String = "Art", border: float = -1.0) -> NinePatchRect:
	var sheet := NinePatchRect.new()
	sheet.name = node_name
	sheet.texture = art(kind + ".png")
	sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var k := 1.0
	if PILLS.has(kind):
		k = rect.size.y / float(PILLS[kind][0])
		for side: String in ["left", "right", "top", "bottom"]:
			sheet.set("patch_margin_" + side, int(PILLS[kind][1]))
	elif kind == "tray":
		k = 30.0 / 96.0
		for side: String in ["left", "right", "top", "bottom"]:
			sheet.set("patch_margin_" + side, 94)
	else:
		k = (border if border > 0.0 else 19.5) / 62.0
		for side: String in ["left", "right", "top", "bottom"]:
			sheet.set("patch_margin_" + side, 62)
	sheet.scale = Vector2.ONE * k
	sheet.position = rect.position
	sheet.size = rect.size / k
	host.add_child(sheet)
	return sheet


func _text(host: Control, value: String, rect: Rect2, px: int, color: Color = INK, outline: int = 0, edge: Color = DARK) -> Label:
	return HomeUi.text(host, value, rect, px, color, edge, outline)


func _tap(host: Control, rect: Rect2, node_name: String, action: Callable) -> Button:
	var button := BagUi.plain_button(action)
	button.name = node_name
	button.custom_minimum_size = Vector2.ZERO
	button.position = rect.position
	button.size = rect.size
	button.pivot_offset = rect.size / 2.0
	host.add_child(button)
	button.button_down.connect(func() -> void: _anim.to(button, ^"scale", Vector2.ONE * 0.94, 70))
	button.button_up.connect(func() -> void: _anim.to(button, ^"scale", Vector2.ONE, 180, SETTLE))
	return button


func _plaque(host: Control, value: String, rect: Rect2, px: int, kind: String = "plate") -> Control:
	var box := _group(Control.new(), host, "Plaque", rect)
	box.pivot_offset = rect.size / 2.0
	_skin(box, kind, Rect2(Vector2.ZERO, rect.size))
	_text(box, value, Rect2(0, 0, rect.size.x, rect.size.y - 1.0), px).name = "Text"
	return box


func _paint(host: Control, value: String, rect: Rect2, kind: String, px: int, node_name: String, action: Callable) -> Button:
	var button := _tap(host, rect, node_name, action)
	_skin(button, kind, Rect2(Vector2.ZERO, rect.size))
	_text(button, value, Rect2(0, 0, rect.size.x, rect.size.y - 3.0), px, Color.WHITE, 5,
		MarketStall.GREEN_INK if kind == "green" else MarketStall.ORANGE_INK).name = "Text"
	return button


func _clear(host: Node) -> void:
	for child: Node in host.get_children():
		host.remove_child(child)
		child.queue_free()


## Faz `action` daqui a `ms` (some junto com a tela; com Menos animação, na hora).
func _later(ms: float, action: Callable) -> void:
	_step += 1
	_anim.run("later_%d" % _step, ms, func(_p: float) -> void: pass, HomeAnim.LINEAR, 0.0, action)


## Anima um nó por `apply(nó, p)`, pelo número dele: a peça pode sair no meio.
func _act(node: Control, tag: String, ms: float, apply: Callable, curve: Array = HomeAnim.EASE_OUT, delay: float = 0.0, done := Callable()) -> void:
	var id := node.get_instance_id()
	_anim.run([id, tag], ms, func(p: float) -> void:
		var alive := instance_from_id(id)
		if alive != null:
			apply.call(alive, p), curve, delay, done)


func _pop(node: Control, ms: float = 260.0, delay: float = 0.0, big: float = 1.14) -> void:
	if node.pivot_offset == Vector2.ZERO:
		node.pivot_offset = node.size / 2.0
	_act(node, "pop", ms, func(piece: Control, p: float) -> void: piece.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.55, 1.0], [0.3, big, 1.0], p)),
		HomeAnim.EASE_OUT, delay)


func _nudge(node: Control) -> void:
	node.pivot_offset = node.size / 2.0
	_act(node, "pop", 300, func(piece: Control, p: float) -> void: piece.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.4, 1.0], [1.0, 1.2, 1.0], p)))


func _shake(node: Control, home_x: float) -> void:
	_act(node, "shake", 320, func(piece: Control, p: float) -> void: piece.position.x = home_x + sin(p * TAU * 2.5) * 6.0 * (1.0 - p), HomeAnim.LINEAR)


## Um desenho que voa de um centro ao outro em arco e some ao chegar.
func _fly(texture: Texture2D, from: Vector2, to: Vector2, side: float, ms: float, arc: float = 34.0, delay: float = 0.0, done := Callable(), shrink: float = 1.0) -> void:
	var piece := _pic(_air, texture, Rect2(0, 0, side, side), "Fly")
	piece.pivot_offset = Vector2(side, side) / 2.0
	piece.visible = delay <= 0.0
	_act(piece, "fly", ms, func(node: Control, p: float) -> void:
		node.visible = p > 0.0 or delay <= 0.0
		node.position = from.lerp(to, p) - Vector2(side, side) / 2.0 - Vector2(0, sin(p * PI) * arc)
		node.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.55, 1.0], [1.0, 1.16, shrink], p)), HomeAnim.EASE_IN_OUT, delay, func() -> void:
			piece.queue_free()
			if done.is_valid():
				done.call())


## Brilho de estrelinhas (ou flores) saindo de um ponto.
func _sparkle(at: Vector2, count: int = 6, reach: float = 46.0, texture: Texture2D = null) -> void:
	if Motion.reduced:
		return
	var look: Texture2D = texture if texture != null else load(STAR_ON) as Texture2D
	for k in count:
		var side := randf_range(11.0, 18.0)
		var way := Vector2.from_angle(TAU * k / count + randf_range(-0.3, 0.3)) * reach * randf_range(0.7, 1.15)
		var piece := _pic(_air, look, Rect2(0, 0, side, side), "Spark")
		piece.pivot_offset = Vector2(side, side) / 2.0
		_act(piece, "spark", randf_range(480, 680), func(node: Control, p: float) -> void:
			node.position = at - Vector2(side, side) / 2.0 + way * p + Vector2(0, 26.0 * p * p)
			node.rotation = p * 2.4
			node.modulate.a = 1.0 - maxf(0.0, p - 0.55) / 0.45, HomeAnim.EASE_OUT, 0.0, piece.queue_free)


func _dust(at: Vector2, side: int) -> void:
	if Motion.reduced:
		return
	for k in 4:
		var px := randf_range(12.0, 24.0)
		var puff := HomeUi.patch(_air, Rect2(at, Vector2(px, px)), Color(1, 0.93, 0.8, 0.7), int(px / 2.0))
		puff.pivot_offset = Vector2(px, px) / 2.0
		var way := Vector2(side * randf_range(10.0, 42.0), -randf_range(4.0, 20.0))
		_act(puff, "puff", 460, func(node: Control, p: float) -> void:
			node.position = at - Vector2(px, px) / 2.0 + way * p
			node.scale = Vector2.ONE * (0.6 + p)
			node.modulate.a = 1.0 - p, HomeAnim.EASE_OUT, k * 25.0, puff.queue_free)


# --- Montagem -------------------------------------------------------------------------

## Aba Comprar (ou Madeira): ele, o fundo e o alto seguem; só a caixa e o que se faz com ela saem de cena.
var shop := false
var coins_held := false  # as moedas ainda estão voando: o contador espera por elas
var _job := Control.new()
var _opened := false


func _init() -> void:
	name = "BoxBoard"
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group(&"box_board")


func _ready() -> void:
	add_child(_anim)
	_group(_back, self, "Back")
	_build_man()
	_build_top()
	_build_level_card()
	_group(_job, self, "Job")
	_group(_crate, _job, "Crate", Rect2(0, 0, WIDE, CRATE.y))
	_crate_art = _pic(_crate, art("box_0.png"), Rect2(Vector2(2, 0), CRATE), "Box")
	_group(_value, _job, "Value", Rect2(59, 0, 242, 36))
	_group(_deal, _job, "Deal")
	_build_deal()
	_group(_tray, _job, "Tray", Rect2(7, 0, 346, 77))
	_build_shelf()
	_group(_ok, _job, "CloseRow")
	_close = _paint(_ok, "Fechar a caixa!", Rect2(42, 0, 276, 66), "green", 26, "CloseBoxButton", _shut.bind(false))
	_text(_ok, "Toque num prato para tirar", Rect2(40, 74, 280, 22), 15, CREAM, 5)
	_ok.visible = false
	_build_balloon()
	_build_help()
	_group(_stage, self, "Stage")
	_demo.setup(self)
	add_child(_demo)
	_group(_air, self, "Air")
	_ready_once = true
	Events.state_changed.connect(_on_state)
	_place()
	if shop:
		_read_box()
		_dress_shop()
	else:
		_opened = true
		_open_box(true)


func _read_box() -> void:
	_view = GameState.box_view()
	if _view.is_empty():
		return
	_level_now = {"level": int(_view.level), "have": int(_view.have), "need": int(_view.need), "total": int(_view.total)}
	_coins_shown = -1
	_sync_coins()
	_build_level()


# --- Aba Comprar ------------------------------------------------------------------------

## Entra e sai da loja. A tela é a mesma: quem troca é só o que está na frente dele.
func set_shop(on: bool) -> void:
	if shop == on:
		return
	shop = on
	if not _ready_once:
		return
	if shop:
		_drop_ghost(false)
		_finger = {}
		guide_hush()
		_close_level()
		_dress_shop()
		return
	_dress_shop()
	_sync_coins()
	if not _opened:
		_opened = true
		_open_box(true)
		return
	_act(_job, "back", 220, func(node: Control, p: float) -> void: node.modulate.a = p)
	if phase in ["fill", "full"]:
		_sync(true)
		_talk()


func _dress_shop() -> void:
	_job.visible = not shop
	_stage.visible = not shop
	_demo.visible = not shop
	if shop:
		_set_pose("point", 1400)
		remove_from_group(&"box_board")  # a lição da caixa espera ele voltar para ela
	else:
		add_to_group(&"box_board")


## Onde o balcão encosta nele: o mesmo lugar em que a caixa encosta.
func desk_y() -> float:
	return float(_gap.crate) + 4.0


func shop_say(text: String) -> void:
	if is_node_ready():
		_speak(text)
	else:
		ready.connect(_speak.bind(text), CONNECT_ONE_SHOT)


func cheer(big: bool) -> void:
	if big:
		_set_pose("party", 1500)
	_hop(14.0 if big else 4.0)


func hand() -> Vector2:
	return _man.position + MAN * Vector2(0.62, 0.72)


func head() -> Vector2:
	return _man.position + MAN * Vector2(0.5, 0.1)


func coins_target() -> Vector2:
	return get_global_transform() * (_coins.position + Vector2(18, 15))


func land_coins() -> void:
	coins_held = false
	_sync_coins()


func _build_man() -> void:
	_group(_man, self, "Merchant", Rect2(Vector2(4, 0), MAN))
	_man.pivot_offset = Vector2(MAN.x / 2.0, MAN.y)
	for pose: String in ["idle", "blink", "point", "think", "party", "whisper"]:
		var look := _pic(_man, art(pose + ".png"), Rect2(Vector2.ZERO, MAN), pose.capitalize())
		look.visible = false
		_poses[pose] = look
	_set_pose("idle")


func _build_top() -> void:
	_group(_coins, self, "Coins", Rect2(272, 6, 82, 31))
	_coins.pivot_offset = Vector2(41, 15)
	_skin(_coins, "bar", Rect2(0, 0, 82, 31))
	_pic(_coins, QuestArt.icon("coin"), Rect2(6, 3, 24, 24), "Coin")
	_coins_text = _text(_coins, "", Rect2(31, 0, 46, 30), 16)
	_level = _tap(self, Rect2(4, 0, 104, 44), "LevelChip", _toggle_level)
	_skin(_level, "bar", Rect2(20, 6, 82, 31))
	_medal = _group(Control.new(), _level, "Medal", Rect2(0, 1, 41, 42))
	_medal.pivot_offset = Vector2(20, 21)
	_pic(_medal, art("medal.png"), Rect2(0, 0, 41, 41.7), "Art")
	_medal_text = _text(_medal, "", Rect2(0, 6, 41, 24), 17, Color.WHITE, 5, Color("8a4a02"))
	_level_icon = _pic(_level, load(STAR_ON) as Texture2D, Rect2(43, 12, 18, 18), "Star")
	_level_icon.pivot_offset = Vector2(9, 9)
	_level_count = _text(_level, "", Rect2(61, 6, 38, 30), 15)


## Balãozinho do nível: as estrelas, quanto falta e o que vem de presente. Qualquer toque fecha.
func _build_level_card() -> void:
	_group(_level_card, self, "LevelCard")
	_level_card.z_index = 3
	_level_card.visible = false


func _toggle_level() -> void:
	Haptics.tap()
	if _level_card.visible:
		_close_level()
		return
	_fill_level_card()
	_level_card.visible = true
	_act(_level_card, "open", 240, func(node: Control, p: float) -> void:
		node.modulate.a = minf(1.0, p * 2.0)
		node.scale = Vector2.ONE * lerpf(0.8, 1.0, p), SETTLE)


func _close_level() -> void:
	if not _level_card.visible:
		return
	_act(_level_card, "open", 120, func(node: Control, p: float) -> void: node.modulate.a = 1.0 - p, HomeAnim.EASE_OUT, 0.0, func() -> void: _level_card.visible = false)


func _fill_level_card() -> void:
	_clear(_level_card)
	var wide := 168.0
	var paper := MarketStall.paper(_level_card, "Paper")
	var tail := _pic(_level_card, MarketStall.art("tail.png"), Rect2(6, -24, 24, 28), "Tail")
	tail.pivot_offset = Vector2(12, 14)
	tail.rotation = PI / 2.0
	var need := int(_level_now.need)
	var y := 8.0
	if need <= 0:
		_text(_level_card, "Nível máximo!", Rect2(8, y, wide - 16.0, 22), 16)
		_text(_level_card, "%d estrelas no total" % int(_level_now.total), Rect2(8, y + 22.0, wide - 16.0, 20), 14, SOFT)
		y += 46.0
	else:
		var have := int(_level_now.have)
		var next := int(_level_now.level) + 1
		_text(_level_card, _lack_text(), Rect2(8, y, wide - 16.0, 22), 16, COUNT_INK)
		_text(_level_card, "para o nível %d" % next, Rect2(8, y + 20.0, wide - 16.0, 20), 14)
		y += 45.0
		var row := mini(need, 9) if need <= 9 else ceili(need / 2.0)
		var pitch := minf(21.0, (wide - 20.0) / row)
		var stars := Control.new()
		for k in need:
			var line := k / row
			var inside := mini(row, need - line * row)
			var x := wide / 2.0 + (k % row - inside / 2.0) * pitch
			_pic(stars, load(STAR_ON if k < have else STAR_OFF) as Texture2D, Rect2(x, y + line * pitch, pitch - 1.0, pitch - 1.0), "Level_%d" % k)
		_group(stars, _level_card, "Stars")
		y += ceilf(need / float(row)) * pitch + 5.0
		var rewards := _next_rewards(int(_level_now.level))
		if not rewards.is_empty():
			_pic(_level_card, _prize_art(rewards), Rect2(12, y + 3.0, 34, 34), "Prize")
			var label := _text(_level_card, _reward_text(rewards), Rect2(52, y, wide - 58.0, 40), 14)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			y += 43.0
	_level_card.position = Vector2(6, 52)
	_level_card.size = Vector2(wide, y + 10.0)
	_level_card.pivot_offset = Vector2(20, 0)
	MarketStall.fit_paper(paper, Rect2(Vector2.ZERO, _level_card.size))


func _build_deal() -> void:
	_tip = _paint(_deal, "", Rect2(230, -51, 122, 42), "orange", 18, "TipButton", ask_tip)
	_pic(_tip, art("lamp.png"), Rect2(11, 9, 22, 22), "Lamp")
	var label := _tip.get_node("Text") as Label
	label.text = "Dica"
	label.position.x = 34.0
	label.size.x = 46.0
	_tip_seal = _group(Control.new(), _tip, "Price", Rect2(80, 8, 36, 23))
	var seal := HomeUi.patch(_tip_seal, Rect2(0, 0, 36, 23), CREAM, 11)
	seal.name = "Back"
	_text(_tip_seal, "−1", Rect2(2, 0, 18, 22), 14, MarketStall.POOR)
	_pic(_tip_seal, load(STAR_ON) as Texture2D, Rect2(18, 4, 15, 15), "Star")
	_group(_who, _deal, "Who", Rect2(172, -60, 54, 56))
	_who.pivot_offset = Vector2(27, 28)


func _build_shelf() -> void:
	_group(_shelf_box, _job, "Shelf", Rect2(0, 0, WIDE, 188))
	_text(_shelf_box, "Seus pratos prontos", Rect2(104, 0, 250, 20), 16, CREAM, 5)
	_lane.clip_contents = true
	_group(_lane, _shelf_box, "Lane", LANE)
	_group(_row, _lane, "Dishes")
	_empty_text = _text(_lane, "Nenhum prato pronto.\nInvente um!", Rect2(16, 30, 226, 80), 17, CREAM, 5)
	_invent = _tap(_shelf_box, Rect2(6, 2, 90, 176), "BoxInvent", func() -> void: _ask_kitchen(""))
	_skin(_invent, "card_green", Rect2(0, 0, 90, 176), "Art", 20.0)
	_pic(_invent, load("res://assets/sprites/ui/kitchen/tab_invent.png") as Texture2D, Rect2(12, 22, 66, 66), "Pot")
	_text(_invent, "Inventar", Rect2(0, 94, 90, 24), 17, Color.WHITE, 5, MarketStall.GREEN_INK)
	_text(_invent, "prato novo", Rect2(0, 115, 90, 20), 14, Color.WHITE, 4, MarketStall.GREEN_INK)
	_pic(_invent, load(HomeUi.DIR + "station_plus.png") as Texture2D, Rect2(30, 136, 30, 31), "Plus")


## "?" ao lado dele, sempre à vista: conta tudo de novo, com a mãozinha jogando, na hora que a pessoa quiser.
func _build_help() -> void:
	_help = _tap(self, Rect2(1, 100, 54, 54), "BoxHelp", _ask_help)
	_help.pivot_offset = Vector2(27, 27)
	_pic(_help, art("help.png"), Rect2(1, 1, 52, 52), "Art")


func _ask_help() -> void:
	Haptics.tap()
	_pop(_help)
	if shop:
		back_asked.emit()
	if phase in ["arrive", "fill"]:
		GameState.week.tutorial["box_help"] = {"asked": true}
	elif phase == "full":
		say("Está pronta! É só fechar a caixa.", true)
	elif phase == "result":
		GameState.week.tutorial["box_help"] = {"asked": true}
		say("Na próxima caixa eu mostro de novo!", true)


func _build_balloon() -> void:
	_group(_balloon, self, "BoxSpeech")
	_balloon_art = MarketStall.paper(_balloon, "Paper")
	_pic(_balloon, MarketStall.art("tail.png"), Rect2(-20, 0, 24, 28), "Tail")
	_speech = _text(_balloon, "", Rect2(), 15)
	_speech.name = "SpeechText"


## Andares da tela: a conta do protótipo (758 de altura até a barra), com a sobra ou a falta repartida entre eles.
func fit(tall: float) -> void:
	_tall = tall
	if _ready_once:
		_place()


func _place() -> void:
	var extra := clampf(_tall - 758.0, -58.0, 150.0)
	var top := extra * (0.62 if extra < 0.0 else 0.4)
	var tray := extra * (0.14 if extra < 0.0 else 0.16)
	var shelf := extra * (0.14 if extra < 0.0 else 0.16)
	# O alto só tem o marcador do nível e as moedas: a fala e ele sobem, e sobra ar entre um andar e outro.
	_gap = {"up": 220.0 + top, "down": 268.0 + top, "crate": 210.0 + top, "tray": 386.0 + top + tray, "shelf": 470.0 + top + tray + shelf}
	_gap["speech"] = maxf(58.0, 66.0 + top * 0.7)
	size = Vector2(WIDE, _tall)
	_help.position.y = float(_gap.speech) - 3.0
	_place_back()
	_man_y = float(_gap.down if phase in ["send", "gift", "result"] else _gap.up) - MAN.y
	_man.position.y = _man_y
	_crate.position.y = _gap.crate
	_value.position.y = float(_gap.crate) + 112.0
	_deal.position.y = _gap.crate
	_tray.position.y = _gap.tray
	_shelf_box.position.y = _gap.shelf
	_ok.position.y = float(_gap.crate) + 306.0 + clampf(extra, -40.0, 20.0)
	_place_balloon()


func _place_back() -> void:
	_clear(_back)
	_dots.clear()
	var host := get_parent_control()
	var wide := maxf(376.0, (host.size.x if host != null else WIDE) + 16.0)
	var high := wide * 1792.0 / 1008.0
	var left := (WIDE - wide) / 2.0
	_pic(_back, art("bg.webp"), Rect2(left, 0, wide, high), "Wood").stretch_mode = TextureRect.STRETCH_SCALE
	var under := _pic(_back, art("bg.webp"), Rect2(left, high - 2.0, wide, high), "WoodUnder")
	under.stretch_mode = TextureRect.STRETCH_SCALE
	under.flip_v = true
	for i in 7:
		var dot := HomeUi.patch(_back, Rect2(0, 0, 5, 5), Color(1, 0.9, 0.6, 0.5), 3)
		_dots.append(dot)


# --- A caixa de agora -----------------------------------------------------------------

## Monta a caixa da vez. `first` = a tela acabou de abrir; senão ela chega deslizando.
func _open_box(first: bool) -> void:
	_view = GameState.box_view()
	if _view.is_empty():
		visible = false
		return
	_read_box()
	_clear(_stage)
	_build_crate()
	_build_tray()
	_build_value()
	_sync_who()
	if not (_view.gift as Dictionary).is_empty():
		_hide_floor(true)
		_deal.visible = false
		_crate.visible = false
		_value.visible = false
		_show_gift(func() -> void: _open_box(false))
		return
	phase = "arrive"
	_crate.visible = true
	_value.visible = true
	_deal.visible = true
	_crate.modulate.a = 1.0
	_crate.rotation = 0.0
	_sync(false)
	_start_veil()
	if _veiled.is_empty():
		_hide_floor(false)
	bar_asked.emit(true)
	_arrive(first)


## Lugares, tampa e caixa do nível.
func _build_crate() -> void:
	for child: Node in _crate.get_children():
		if child != _crate_art:
			_crate.remove_child(child)
			child.queue_free()
	_slots.clear()
	_flying.clear()
	_crate_art.texture = art("box_%d.png" % BoxRules.tier(int(_view.level)))
	_crate.position = Vector2(0, _gap.crate)
	_plates = Control.new()
	for i in 3:
		_slots[str(_view.types[i])] = _build_slot(str(_view.types[i]), i)
	var cut := AtlasTexture.new()
	cut.atlas = _crate_art.texture
	var look := _crate_art.texture.get_size()
	cut.region = Rect2(0, look.y * FRONT, look.x, look.y * (1.0 - FRONT))
	_crate_front = _pic(_crate, cut, Rect2(2, CRATE.y * FRONT, CRATE.x, CRATE.y * (1.0 - FRONT)), "Front")
	_crate_front.stretch_mode = TextureRect.STRETCH_SCALE
	_group(_plates, _crate, "Plates")
	for i in 3:
		var type := str(_view.types[i])
		var plate := _plaque(_plates, str(DishRules.data().types[type].name), Rect2(float(SLOT_X[i]) - 46.0, 83, 92, 26), 14)
		plate.name = "Plate_" + type
		_slots[type].plate = plate
		_slots[type].check = _pic(plate, load("res://assets/sprites/ui/cook_v2/cv_check.png") as Texture2D, Rect2(75, -7, 22, 22), "Check")
	_lid = _pic(_crate, art("lid.png"), Rect2(Vector2(2, 168), LID), "Lid")
	_lid.pivot_offset = Vector2(LID.x / 2.0, LID.y)
	_lid.visible = false


func _build_slot(type: String, i: int) -> Dictionary:
	var box := _group(Control.new(), _crate, "Slot_" + type, Rect2(float(SLOT_X[i]) - 45.0, -2, 90, 112))
	box.pivot_offset = Vector2(45, 100)
	var hole := Hole.new()
	_group(hole, box, "Hole", Rect2(0, 0, 90, 112))
	var bowl := _pic(hole, load("res://assets/sprites/ui/recipe_book/rb_bowl_%s.png" % type) as Texture2D, Rect2(19, 36, 52, 50), "Bowl")
	bowl.modulate = Color(0.82, 0.72, 0.6, 0.5)
	var clues := _group(Control.new(), box, "Clues")
	var dish := _group(Control.new(), box, "Dish", Rect2(0, 0, 90, 112))
	dish.pivot_offset = Vector2(45, 102)
	_pic(dish, HomeUi.tex("nova_roda_sombra_prato"), Rect2(6, 84, 78, 22), "Shadow").stretch_mode = TextureRect.STRETCH_SCALE
	var picture := _pic(dish, null, Rect2(2, 22, DISH, DISH), "Picture")
	var tag := _group(Control.new(), dish, "Tag", Rect2(0, 0, 90, 20))
	dish.visible = false
	return {"x": float(SLOT_X[i]), "box": box, "hole": hole, "clues": clues, "dish": dish, "picture": picture, "tag": tag, "item": "", "told": 0}


func _build_tray() -> void:
	_clear(_tray)
	_tray_icons.clear()
	_few = null
	_skin(_tray, "tray", Rect2(0, 0, 346, 77))
	var limits: Dictionary = _view.limits
	var units := 0.0
	for id: String in limits:
		units += 1.0 + 0.46 * (int(limits[id]) - 1)
	var n := limits.size()
	var z := minf(40.0, 306.0 / (units + (n - 1) * 0.2))
	var gap := minf(16.0, (306.0 - units * z) / maxf(1.0, n - 1))
	var x := 173.0 - (units * z + gap * (n - 1)) / 2.0
	var y := 18.0 + (40.0 - z) / 2.0
	for id: String in limits:
		var list: Array[TextureRect] = []
		for k in int(limits[id]):
			var icon := _pic(_tray, ingredient_art(id), Rect2(x + k * z * 0.46, y, z, z), "Use_%s_%d" % [id, k])
			icon.pivot_offset = Vector2(z, z) / 2.0
			list.append(icon)
		_tray_icons[id] = {"icons": list, "rect": Rect2(x - 4.0, 8, z * (1.0 + 0.46 * (list.size() - 1)) + 8.0, 62)}
		x += z * (1.0 + 0.46 * (list.size() - 1)) + gap
	var one: bool = _view.one
	_plaque(_tray, "Um de cada, sem repetir" if one else "Use só isto", Rect2(12, -12, 192 if one else 116, 25), 14)
	var ways := int(_view.ways)
	var seal := _plaque(_tray, "1 jeito de fechar" if ways == 1 else "%d jeitos de fechar" % ways, Rect2(206, -12, 134, 25), 13)
	seal.name = "Ways"
	_few = _paint(_tray, "Mandar só 2", Rect2(172, -22, 170, 40), "orange", 17, "SendTwo", _shut.bind(true))
	var say := _few.get_node("Text") as Label
	say.size.x = 118.0
	say.position.x = 4.0
	var worth := _group(Control.new(), _few, "Worth", Rect2(122, 7, 40, 23))  # quanto a caixa vale assim
	HomeUi.patch(worth, Rect2(0, 0, 40, 23), CREAM, 11).name = "Back"
	_text(worth, "4", Rect2(3, 0, 15, 22), 15, INK).name = "Stars"
	_pic(worth, load(STAR_ON) as Texture2D, Rect2(18, 3, 17, 17), "Star")
	_few.visible = false


func _build_value() -> void:
	_clear(_value)
	_value_stars.clear()
	_value.modulate.a = 1.0
	HomeUi.patch(_value, Rect2(0, 0, 242, 36), Color(0.26, 0.11, 0.015, 0.55), 18)
	_text(_value, "Vale", Rect2(9, 0, 48, 35), 17, CREAM, 4)
	_value_shown = int(_view.worth)
	for k in int(Database.merchant_box.value):
		var star := _pic(_value, load(STAR_ON if k < _value_shown else STAR_OFF) as Texture2D, Rect2(60 + k * 29, 3, 29, 29), "Star_%d" % k)
		star.pivot_offset = Vector2(14.5, 14.5)
		_value_stars.append(star)


func _sync_who() -> void:
	_clear(_who)
	_pic(_who, art("disc_on.png"), Rect2(4, 0, 46, 46), "Disc")
	_pic(_who, QuestArt.face(str(_view.who)), Rect2(9, 4, 36, 36), "Face")
	_plaque(_who, str({"bloblo": "Vovó", "lais": "Laís", "nina": "Nina"}.get(str(_view.who), "")), Rect2(-1, 37, 56, 20), 12)


# --- Nível ----------------------------------------------------------------------------

func _build_level() -> void:
	_medal_text.text = str(_level_now.level)
	var need := int(_level_now.need)
	_level_icon.visible = need > 0
	_level_count.position.x = 61.0 if need > 0 else 43.0
	_level_count.size.x = 38.0 if need > 0 else 56.0
	_level_count.text = "%d/%d" % [int(_level_now.have), need] if need > 0 else "máximo"


func _next_rewards(level: int) -> Dictionary:
	return BoxRules.level_def(level + 1).get("rewards", {}) if level < BoxRules.max_level() else {}


## O que mais chama a atenção no prêmio: o mordedor, senão um ingrediente, senão moedas.
func _prize_art(rewards: Dictionary) -> Texture2D:
	for item: String in rewards.get("items", {}):
		if item == "chew_ring":
			return load("res://assets/sprites/ui/missions/chew_ring.png") as Texture2D
	return art("gift.png")


func _lack_text() -> String:
	var lack := int(_level_now.need) - int(_level_now.have)
	return "Falta 1 estrela" if lack == 1 else "Faltam %d estrelas" % lack


func _reward_text(rewards: Dictionary) -> String:
	var parts: PackedStringArray = []
	for item: String in rewards.get("items", {}):
		var many := int(rewards.items[item])
		parts.append("Mordedor" if item == "chew_ring" else ("%d× %s" % [many, Database.item_name(item)] if many > 1 else Database.item_name(item)))
	if int(rewards.get("coins", 0)) > 0:
		parts.append("%d moedas" % int(rewards.coins))
	return "\n".join(parts)


func _sync_coins() -> void:
	if _coins_shown == GameState.coins or coins_held:
		return
	if _coins_shown < 0:
		_coins_shown = GameState.coins
		_coins_text.text = str(GameState.coins)
		return
	var from := _coins_shown
	var to := GameState.coins
	_coins_shown = to
	_anim.run(&"coins", 500, func(p: float) -> void: _coins_text.text = str(roundi(lerpf(from, to, p))))
	_nudge(_coins)


# --- Sincroniza com o jogo --------------------------------------------------------------

func _sync(animated: bool) -> void:
	_view = GameState.box_view()
	if _view.is_empty():
		return
	_shelf = GameState.box_shelf()
	for type: String in _slots:
		_sync_slot(type)
	_sync_tray()
	_sync_value(animated)
	_tip_seal.visible = GameState.box_tip_price() > 0
	_sync_shelf(animated)
	if animated and phase in ["fill", "full"]:
		if bool(_view.full) != (phase == "full") and _flying.is_empty():
			_set_full(bool(_view.full))


func _on_state() -> void:
	if _mute or not is_inside_tree():
		return
	_sync_coins()
	if phase in ["fill", "full"] and not shop:
		_sync(true)


func _sync_slot(type: String) -> void:
	var slot: Dictionary = _slots[type]
	var inside: Dictionary = _view.inside.get(type, {})
	var item := str(inside.get("item", ""))
	var clues: Array = _view.tips.get(type, [])
	if clues.size() != int(slot.told):
		slot.told = clues.size()
		_clear(slot.clues)
		var pitch := 33.0 if clues.size() < 3 else 28.0
		for k in clues.size():
			var disc := _pic(slot.clues, art("disc_on.png"), Rect2(45.0 + (k - (clues.size() - 1) / 2.0) * pitch - 16.0, 8, 32, 32), "Clue_%d" % k)
			disc.pivot_offset = Vector2(16, 16)
			_pic(disc, ingredient_art(str(clues[k])), Rect2(5, 5, 22, 22), "Icon")
	if item != str(slot.item) and not _flying.has(type):
		slot.item = item
		if item != "":
			(slot.picture as TextureRect).texture = dish_art(item)
	var shown: bool = item != "" and not _flying.has(type)
	(slot.dish as Control).visible = shown
	(slot.hole as Control).visible = not shown
	(slot.clues as Control).visible = not shown
	(slot.check as Control).visible = shown
	(slot.check as Control).modulate = Color(1.0, 0.72, 0.4) if bool(inside.get("old", false)) else Color.WHITE
	_clear(slot.tag)
	if shown:
		var old := bool(inside.old)
		var label := "Repetido −2" if old else "Novo!"
		var wide := 88.0 if old else 52.0
		var tag := HomeUi.patch(slot.tag, Rect2(45.0 - wide / 2.0, -3, wide, 21), Color("ffe1b8") if old else Color("fff6c9"), 10)
		tag.name = "Back"
		_text(slot.tag, label, Rect2(45.0 - wide / 2.0, -4, wide - (14.0 if old else 0.0), 21), 12, MarketStall.ORANGE_INK if old else MarketStall.GREEN_INK)
		if old:
			_pic(slot.tag, load(STAR_ON) as Texture2D, Rect2(45.0 + wide / 2.0 - 17.0, 0, 14, 14), "Star")


func _sync_tray() -> void:
	for id: String in _tray_icons:
		var left := int(_view.left.get(id, 0))
		var icons: Array = _tray_icons[id].icons
		for k in icons.size():
			var icon: TextureRect = icons[k]
			var used := k >= left
			icon.modulate = Color(0, 0, 0, 0.17) if used else Color.WHITE
			if not _anim.busy([icon.get_instance_id(), "pop"]):
				icon.scale = Vector2.ONE * (0.9 if used else 1.0)
	# Com dois dentro dá para mandar assim mesmo; se já há um terceiro pronto que cabe, não faz sentido oferecer.
	var with_two: bool = (_view.inside as Dictionary).size() == 2 and not GameState.box_made().values().any(func(dish: Dictionary) -> bool: return dish.where == "bag")
	(_few.get_node("Worth/Stars") as Label).text = str(maxi(1, int(_view.worth) - int(Database.merchant_box.old_cost)))
	if with_two != _few.visible:
		_few.visible = with_two
		(_tray.get_node("Ways") as Control).visible = not with_two
		if with_two:
			_pop(_few)


func _sync_value(animated: bool) -> void:
	var worth := int(_view.worth)
	if worth == _value_shown:
		return
	for k in _value_stars.size():
		var star := _value_stars[k]
		var was := k < _value_shown
		var now := k < worth
		if was == now:
			continue
		star.texture = load(STAR_ON if now else STAR_OFF) as Texture2D
		if not animated:
			continue
		if now:
			_pop(star)
		else:
			_lose_star(_value.position + star.position + Vector2(14.5, 14.5))
	_value_shown = worth


func _lose_star(at: Vector2) -> void:
	if Motion.reduced:
		return
	var piece := _pic(_air, load(STAR_ON) as Texture2D, Rect2(0, 0, 29, 29), "Lost")
	piece.pivot_offset = Vector2(14.5, 14.5)
	_act(piece, "lost", 760, func(node: Control, p: float) -> void:
		node.position = at - Vector2(14.5, 14.5) + Vector2(26.0 * p, -34.0 * sin(p * PI * 0.7) + 120.0 * p * p)
		node.rotation = p * 3.6
		node.modulate.a = 1.0 - maxf(0.0, p - 0.6) / 0.4, HomeAnim.LINEAR, 0.0, piece.queue_free)


# --- Seus pratos prontos ---------------------------------------------------------------

func _sync_shelf(animated: bool) -> void:
	var all := _shelf.size()
	_shelf = _shelf.filter(func(dish: Dictionary) -> bool: return (dish.barred as Dictionary).is_empty())  # o que não encaixa nem aparece
	_empty_text.visible = _shelf.is_empty()
	_empty_text.text = "Nenhum prato pronto.\nInvente um!" if all == 0 else "Nenhum prato seu encaixa.\nInvente um!"
	var keep := {}
	for k in _shelf.size():
		var dish: Dictionary = _shelf[k]
		var id := str(dish.item)
		keep[id] = true
		var x := 4.0 + k * CARD_STEP
		var mark := str([dish.qty, dish.old])
		if not _cards.has(id):
			var card := _group(Control.new(), _row, "Ready_" + id, Rect2(Vector2(x, 4), CARD))
			card.pivot_offset = CARD / 2.0
			_cards[id] = card
			if animated:
				_pop(card, 260, 60)
		var node: Control = _cards[id]
		if str(node.get_meta("mark", "")) != mark:
			node.set_meta("mark", mark)
			_dress_card(node, dish)
		if animated and absf(node.position.x - x) > 1.0:
			_anim.to(node, ^"position:x", x, 300, SOFT_OUT)
		elif not _anim.busy([node.get_instance_id(), ^"position:x"]):
			node.position.x = x
	for id: String in _cards.keys():
		if not keep.has(id):
			var gone: Control = _cards[id]
			_cards.erase(id)
			gone.queue_free()
	_row_x = clampf(_row_x, _row_min(), 0.0)
	_row.position.x = _row_x


func _row_min() -> float:
	return minf(0.0, LANE.size.x - (_shelf.size() * CARD_STEP + 6.0))


func _dress_card(card: Control, dish: Dictionary) -> void:
	_clear(card)
	_skin(card, "card", Rect2(Vector2.ZERO, CARD))
	_pic(card, dish_art(str(dish.item)), Rect2(7, 5, 74, 74), "Picture")
	_text(card, str(DishRules.data().types[str(dish.type)].name), Rect2(0, 73, 88, 20), 14)
	var list: Array = dish.it
	var pitch := minf(24.0, 72.0 / list.size())
	for k in list.size():
		var at := Vector2(44.0 + (k - (list.size() - 1) / 2.0) * pitch - 11.5, 93)
		_pic(card, ingredient_art(str(list[k])), Rect2(at, Vector2(23, 23)), "Ing_%d" % k)
	var word := "Cabe!"
	var face := Color("7cb83a")
	if bool(dish.old):
		word = "Cabe −2"
		face = Color("f2a23c")
	HomeUi.patch(card, Rect2(8, 119, 72, 22), face, 11).name = "Pill"
	_text(card, word, Rect2(8, 118, 72 - (14 if word == "Cabe −2" else 0), 22), 13, Color.WHITE)
	if word == "Cabe −2":
		_pic(card, load(STAR_ON) as Texture2D, Rect2(63, 122, 14, 14), "Star")
	if int(dish.qty) > 1:
		HomeUi.patch(card, Rect2(58, 6, 26, 19), CREAM, 9).name = "Many"
		_text(card, "×%d" % int(dish.qty), Rect2(58, 5, 26, 19), 13)


func _dish_of(item: String) -> Dictionary:
	for dish: Dictionary in _shelf:
		if str(dish.item) == item:
			return dish
	return {}


# --- Pôr, tirar, dica ------------------------------------------------------------------

func _slot_center(type: String) -> Vector2:
	return _crate.position + (_slots[type].box as Control).position + Vector2(45, 22.0 + DISH / 2.0)


func _card_center(item: String) -> Vector2:
	if not _cards.has(item):
		return _shelf_box.position + LANE.position + Vector2(40, 45)
	var card: Control = _cards[item]
	return _shelf_box.position + _lane.position + _row.position + card.position + Vector2(44, 42)


func _tray_center(id: String, k: int = 0) -> Vector2:
	var icons: Array = _tray_icons[id].icons
	var icon: TextureRect = icons[clampi(k, 0, icons.size() - 1)]
	return _tray.position + icon.position + icon.size / 2.0


## Põe na caixa um prato pronto. `from` = de onde ele voa; arrastado chega mais rápido.
func put(item: String, from: Vector2 = Vector2.INF, dragged: bool = false) -> void:
	if phase != "fill" or _flying.size() > 2:
		return
	var dish := _dish_of(item)
	if dish.is_empty():
		return
	var type := str(dish.type)
	var start := from if from != Vector2.INF else _card_center(item)
	var before: Dictionary = _view.left
	var old_item := str(_slots[type].item)
	_mute = true
	var reason := GameState.box_put(item)
	_mute = false
	if reason != "":
		say(reason)
		return
	Haptics.tap()
	_flying[type] = true
	_slots[type].item = item
	(_slots[type].picture as TextureRect).texture = dish_art(item)
	_sync(true)
	if old_item != "" and old_item != item:
		_fly(dish_art(old_item), _slot_center(type), _card_center(old_item), 70.0, 400)
	for id: String in _tray_icons:
		for k in range(int(_view.left.get(id, 0)), int(before.get(id, 0))):
			_fly(ingredient_art(id), _tray_center(id, k), _crate.position + Vector2(float(_slots[type].x), 92), 26.0, 420, 20.0)
	_fly(dish_art(item), start, _slot_center(type), DISH, 260.0 if dragged else 440.0, 10.0 if dragged else 34.0, 0.0, _landed.bind(type))


func _landed(type: String) -> void:
	_flying.erase(type)
	if not _slots.has(type) or phase != "fill":
		return
	_sync_slot(type)
	var slot: Dictionary = _slots[type]
	var old: bool = bool(_view.inside.get(type, {}).get("old", false))
	_act(slot.dish, "land", 300, func(node: Control, p: float) -> void: node.scale = HomeAnim.keys([0.0, 0.25, 0.6, 1.0], [Vector2(1.1, 0.84), Vector2(1.1, 0.84), Vector2(0.95, 1.07), Vector2.ONE], p))
	var base: float = _gap.crate
	_act(_crate, "dip", 170, func(node: Control, p: float) -> void: node.position.y = base + sin(p * PI) * 4.0)
	_pop(slot.plate)
	Haptics.success()
	if old:
		_set_pose("think", 1500)
	else:
		_sparkle(_slot_center(type))
	if not _flying.is_empty():
		return
	if bool(_view.full):
		_set_full(true)
	else:
		if str(_view.stuck) != "":
			_set_pose("think", 2200)
		_talk()


func take(type: String) -> void:
	if not phase in ["fill", "full"] or not (_view.inside as Dictionary).has(type) or _flying.has(type):
		return
	var item := str(_slots[type].item)
	var before: Dictionary = _view.left
	_mute = true
	GameState.box_take(type)
	_mute = false
	Haptics.tap()
	if phase == "full":
		_set_full(false)
	_sync(true)
	_fly(dish_art(item), _slot_center(type), _card_center(item), 72.0, 400)
	for id: String in _tray_icons:
		for k in range(int(before.get(id, 0)), int(_view.left.get(id, 0))):
			_fly(ingredient_art(id), _crate.position + Vector2(float(_slots[type].x), 92), _tray_center(id, k), 26.0, 420, 20.0)
	_talk()


## Não cabe: o cartão treme, ele diz o porquê e o ingrediente que falta pulsa na bandeja.
func ask_tip() -> void:
	if phase != "fill" or not _flying.is_empty():
		return
	_mute = true
	var tip := GameState.box_tip()
	_mute = false
	Haptics.tap()
	if tip.has("redo"):
		_set_pose("think", 2200)
		say("De graça: com ess%s %s não fecha. Tire!" % ["e" if the(str(tip.redo), "type").begins_with("o") else "a", tip.redo])
		if _slots.has(str(tip.redo)):
			_shake(_slots[str(tip.redo)].box, float(_slots[str(tip.redo)].x) - 45.0)
		return
	if not tip.has("i"):
		say("Já contei tudo! É só fazer.")
		return
	_set_pose("whisper", 2600)
	var type := str(tip.t)
	var who := the(type, "type")
	say("%s leva %s!" % [who.left(1).to_upper() + who.substr(1), the(str(tip.i)).substr(2)])
	_fly(ingredient_art(str(tip.i)), Vector2(126, _man_y + 82.0), _slot_center(type) + Vector2(0, -30), 34.0, 700, 40.0, 0.0, func() -> void:
		if phase == "fill":
			_sync(true)
			for clue: Node in _slots[type].clues.get_children():
				_pop(clue as Control))


func _ask_kitchen(type: String) -> void:
	if not phase in ["fill"]:
		return
	var wanted := type
	if wanted == "":
		for other: String in _view.types:
			if not (_view.inside as Dictionary).has(other):
				wanted = other
				break
	kitchen_asked.emit(wanted)


# --- Cheia: a tampa ---------------------------------------------------------------------

const LID_WAIT := 184.0
const LID_ON := -12.0

## Voltou da cozinha: o que ficou pronto entra na prateleira à vista.
func back_from_kitchen() -> void:
	if not Motion.reduced:
		modulate.a = 0.0
		_anim.to(self, ^"modulate:a", 1.0, 200)
	_sync(true)
	_talk()


func _set_full(full: bool) -> void:
	phase = "full" if full else "fill"
	_hide_floor(full)
	_lid.visible = full
	_ok.visible = full
	_tip.visible = not full
	if full:
		_lid.position.y = LID_WAIT
		_lid.rotation = 0.0
		_act(_lid, "come", 420, func(node: Control, p: float) -> void:
			node.modulate.a = minf(1.0, p * 2.0)
			node.scale = Vector2.ONE * lerpf(0.8, 1.0, p), SETTLE)
		_pop(_close, 320, 120)
		_set_pose("party", 1600)
		_hop(16.0)
		_sparkle(_crate.position + Vector2(178, 70), 8, 90.0)
		Haptics.success()
	_talk()


## Bandeja e prateleira descem e somem (caixa cheia, fechada ou chegando).
func _hide_floor(hidden: bool, quick: bool = false) -> void:
	for node: Control in [_tray, _shelf_box]:
		var home: float = _gap.tray if node == _tray else _gap.shelf
		if quick:
			node.visible = not hidden
			node.position.y = home + (150.0 if hidden else 0.0)
			node.modulate.a = 0.0 if hidden else 1.0
			continue
		if hidden and not node.visible:
			continue
		node.visible = true
		var start := node.position.y
		var alpha := node.modulate.a
		_act(node, "floor", 300, func(piece: Control, p: float) -> void:
			piece.position.y = lerpf(start, home + (150.0 if hidden else 0.0), p)
			piece.modulate.a = lerpf(alpha, 0.0 if hidden else 1.0, p)
			piece.visible = not (hidden and p >= 1.0), SOFT_OUT)


func _shut(few: bool) -> void:
	if not phase in ["fill", "full"] or not _flying.is_empty():
		return
	_mute = true
	var sent := GameState.box_send(few)
	_mute = false
	if sent.has("error"):
		say(str(sent.error))
		return
	phase = "send"
	_guided = ""
	bar_asked.emit(false)
	_hide_floor(true)
	_ok.visible = false
	_tip.visible = false
	_few.visible = false
	for type: String in _slots:  # selo e check não podem espiar por baixo da tampa
		for part: String in ["tag", "check"]:
			_act(_slots[type][part], "bye", 160, func(node: Control, p: float) -> void: node.modulate.a = 1.0 - p)
	_lid.visible = true
	_lid.modulate.a = 1.0
	_lid.scale = Vector2.ONE
	_act(_lid, "come", 620, func(node: Control, p: float) -> void:
		node.position.y = float(HomeAnim.keys([0.0, 0.5, 0.86, 1.0], [LID_WAIT, LID_ON - 92.0, LID_ON, LID_ON], p, HomeAnim.EASE_IN_OUT))
		node.scale = HomeAnim.keys([0.0, 0.84, 0.9, 1.0], [Vector2.ONE, Vector2.ONE, Vector2(1.04, 0.86), Vector2.ONE], p)
		node.rotation = sin(p * PI) * -0.05, HomeAnim.LINEAR, 0.0, _shut_done.bind(sent))


func _shut_done(sent: Dictionary) -> void:
	var stars := int(sent.stars)
	Haptics.big()
	_lid.rotation = 0.0
	_dust(_crate.position + Vector2(14, 150), -1)
	_dust(_crate.position + Vector2(342, 150), 1)
	_set_pose("party", 2200)
	_hop(20.0)
	_sparkle(_crate.position + Vector2(178, 40), 9, 110.0)
	say("6 estrelas! Tudo novo!" if stars == 6 else "Ficou linda! Valeu %s!" % ("1 estrela" if stars == 1 else "%d estrelas" % stars), true)
	_act(_who, "bye", 200, func(node: Control, p: float) -> void: node.modulate.a = 1.0 - p)
	var from := _man_y
	var down: float = float(_gap.down) - MAN.y
	var base := _crate.position.y
	_later(520, func() -> void:
		_anim.run(&"man_down", 420, func(p: float) -> void: _man_y = lerpf(from, down, p), HomeAnim.EASE_IN_OUT)
		_act(_crate, "dip", 420, func(node: Control, p: float) -> void: node.position.y = base + 110.0 * p, HomeAnim.EASE_IN_OUT)
		_anim.run(&"value_down", 420, func(p: float) -> void: _value.position.y = base + 112.0 + 110.0 * p, HomeAnim.EASE_IN_OUT))
	_later(1050, _give_star.bind(sent, 0))


## As estrelas da caixa voam uma a uma para o nível; completou, sobe na hora e as que sobram caem no próximo.
func _give_star(sent: Dictionary, k: int) -> void:
	if k >= int(sent.stars):
		_later(260, _carry.bind(sent))
		return
	var source := _value_stars[k]
	var start := _value.position + source.position + Vector2(14.5, 14.5)
	source.texture = load(STAR_OFF) as Texture2D
	var end := _level.position + _level_icon.position + _level_icon.size / 2.0
	_fly(load(STAR_ON) as Texture2D, start, end, 29.0, 420, 30.0, 0.0, _star_in.bind(sent, k), 0.75)


func _star_in(sent: Dictionary, k: int) -> void:
	var was := int(_level_now.level)
	var total := int(_level_now.total) + 1
	var now := BoxRules.progress(total)
	Haptics.tap()
	_pop(_level_icon)
	if int(now.level) == was:
		_level_now = {"level": was, "have": int(now.have), "need": int(now.need), "total": total}
		_build_level()
		_give_star(sent, k + 1)
		return
	_level_count.text = "Subiu!"
	_sparkle(_level.position + Vector2(40, 24), 10, 90.0)
	Haptics.success()
	_later(560, func() -> void:
		_level_now = {"level": int(now.level), "have": int(now.have), "need": int(now.need), "total": total}
		_build_level()
		_act(_medal, "pop", 520, func(node: Control, p: float) -> void:
			node.scale = Vector2(absf(cos(p * TAU)) * 0.9 + 0.1, 1.0 + sin(p * PI) * 0.25) if p < 1.0 else Vector2.ONE)
		_later(420, _give_star.bind(sent, k + 1)))


## Ele leva a caixa embora.
func _carry(sent: Dictionary) -> void:
	_set_pose("point", 1400)
	say(str(sent.client.to), true)
	_act(_value, "bye", 200, func(node: Control, p: float) -> void: node.modulate.a = 1.0 - p)
	_act(_crate, "go", 560, func(node: Control, p: float) -> void:
		node.position.x = 470.0 * p
		node.rotation = 0.03 * sin(p * PI), FALL, 420, func() -> void:
			_crate.visible = false
			_value.visible = false
			_deal.visible = false
			if (GameState.box_view().get("gift", {}) as Dictionary).is_empty():
				_show_result(sent)
			else:
				_show_gift(_show_result.bind(sent)))


# --- Presente e resultado ----------------------------------------------------------------

func _add_rays(host: Control, center: Vector2, side: float) -> void:
	var rays := _pic(host, load("res://assets/sprites/ui/missions/rays.png") as Texture2D, Rect2(center - Vector2(side, side) / 2.0, Vector2(side, side)), "Rays")
	rays.pivot_offset = Vector2(side, side) / 2.0
	rays.modulate = Color(1, 0.95, 0.7, 0.55)
	_rays.append(rays)


func _show_gift(done: Callable) -> void:
	phase = "gift"
	_clear(_stage)
	_rays.clear()
	_man_y = float(_gap.down) - MAN.y
	bar_asked.emit(false)
	var y: float = float(_gap.crate) + 158.0
	_add_rays(_stage, Vector2(180, y + 62), 420.0)
	_gift_button = _tap(_stage, Rect2(115, y, 130, 130), "OpenGift", _open_gift.bind(done))
	_pic(_gift_button, art("gift.png"), Rect2(0, 0, 130, 130), "Gift")
	_gift_button.pivot_offset = Vector2(65, 130)
	_text(_stage, "Toque para abrir!", Rect2(60, y + 138, 240, 28), 19, CREAM, 6).name = "Hint"
	_act(_gift_button, "drop", 620, func(node: Control, p: float) -> void:
		node.position.y = y - 420.0 * (1.0 - p)
		node.scale = HomeAnim.keys([0.0, 0.72, 0.82, 1.0], [Vector2.ONE, Vector2(0.96, 1.05), Vector2(1.12, 0.84), Vector2.ONE], p), [0.4, 0.0, 0.6, 1.0])
	_set_pose("party", 1800)
	say("Surpresa para você!", true)
	_later(7000, _open_gift.bind(done))


func _open_gift(done: Callable) -> void:
	if not is_instance_valid(_gift_button) or _gift_button.has_meta("open"):
		return
	_gift_button.set_meta("open", true)
	_gift_button.disabled = true
	_mute = true
	var won := GameState.box_open_gift()
	_mute = false
	Haptics.big()
	(_gift_button.get_node("Gift") as TextureRect).texture = art("gift_open.png")
	(_stage.get_node("Hint") as Label).visible = false
	_nudge(_gift_button)
	_hop(14.0)
	var at := _gift_button.position + Vector2(65, 40)
	_sparkle(at, 10, 120.0)
	_sparkle(at, 8, 90.0, Marks.art("bloom"))
	var words := ""
	var icon: Texture2D = QuestArt.icon("coin")
	if won.has("coins"):
		words = "+%d moedas" % int(won.coins)
	for item: String in won.get("items", {}):
		icon = QuestArt.item(item)
		words = "%d× %s" % [int(won.items[item]), Database.item_name(item)]
	var prize := _group(Control.new(), _stage, "Prize", Rect2(at.x - 90.0, at.y - 120.0, 180, 130))
	prize.pivot_offset = Vector2(90, 130)
	_pic(prize, icon, Rect2(50, 0, 80, 80), "Icon")
	_plaque(prize, words, Rect2(0, 86, 180, 38), 19, "bar")
	_pop(prize, 420)
	if won.has("coins"):
		_sync_coins()
	_later(1700, func() -> void:
		_clear(_stage)
		_rays.clear()
		done.call())


func _show_result(sent: Dictionary) -> void:
	phase = "result"
	_clear(_stage)
	_rays.clear()
	var stars := int(sent.stars)
	var top: float = float(_gap.crate) + 76.0
	var card := _group(Control.new(), _stage, "ResultCard", Rect2(8, top, 344, 340))
	card.pivot_offset = Vector2(172, 340)
	_skin(card, "card", Rect2(0, 0, 344, 340), "Art", 30.0)
	for k in 6:
		var star := _pic(card, load(STAR_ON if k < stars else STAR_OFF) as Texture2D, Rect2(25 + k * 50, 14, 44, 44), "Star_%d" % k)
		star.pivot_offset = Vector2(22, 22)
		if k < stars:
			_pop(star, 260, 200 + k * 80)
	_text(card, _result_title(sent), Rect2(16, 62, 312, 32), 23)
	var after: Dictionary = sent.after
	if bool(sent.up):
		_result_level(card, sent)
	else:
		_result_dishes(card, sent)
		if int(after.need) > 0:
			var lack := int(after.need) - int(after.have)
			_text(card, ("Falta 1 estrela" if lack == 1 else "Faltam %d estrelas" % lack) + " para o nível %d" % (int(after.level) + 1), Rect2(16, 298, 312, 26), 17, COUNT_INK)
	var coins := _group(Control.new(), card, "Pay", Rect2(112, 254, 120, 38))
	_skin(coins, "bar", Rect2(0, 0, 120, 38))
	_pic(coins, QuestArt.icon("coin"), Rect2(14, 4, 30, 30), "Coin")
	_text(coins, "+%d" % int(sent.coins), Rect2(44, 0, 66, 37), 20)
	_act(card, "come", 420, func(node: Control, p: float) -> void:
		node.position.y = top + 260.0 * (1.0 - p)
		node.modulate.a = minf(1.0, p * 2.0), SETTLE)
	for k in 5:
		_fly(QuestArt.icon("coin"), Vector2(140, top + 273), _coins.position + Vector2(18, 15), 22.0, 560, 40.0, 700 + k * 70, _sync_coins if k == 4 else Callable())
	_next = _paint(_stage, "Próxima caixa", Rect2(46, top + 352.0, 268, 64), "green", 25, "NextBox", next_box)
	_pop(_next, 320, 620)
	say(_result_line(sent), true)


func _result_title(sent: Dictionary) -> String:
	var old: int = (sent.old as Array).size()
	if int(sent.stars) == 6:
		return "Caixa perfeita!"
	if int(sent.short) > 0:
		return "Foi com 2 pratos"
	if old > 0:
		return "Um prato já era conhecido" if old == 1 else "%d pratos já eram conhecidos" % old
	return "Muito bem! Com 1 dica" if int(sent.tips) == 1 else "Conseguiu! Com %d dicas" % int(sent.tips)


func _result_line(sent: Dictionary) -> String:
	if bool(sent.up):
		return "Nível %d! Olha o que chegou!" % int(sent.after.level)
	return "Três pratos novos! Que talento!" if int(sent.stars) == 6 else "Muito obrigado! Trago outra já, já."


func _result_dishes(card: Control, sent: Dictionary) -> void:
	var types: Array = (sent.dishes as Dictionary).keys()
	for k in types.size():
		var dish: Dictionary = sent.dishes[types[k]]
		var x := 172.0 + (k - (types.size() - 1) / 2.0) * 106.0
		_pic(card, dish_art(str(dish.item)), Rect2(x - 44.0, 100, 88, 88), "Dish_%d" % k)
		var label := _text(card, "", Rect2(x - 51.0, 188, 102, 36), 13)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size = Vector2(102, 36)
		HomeText.fit(label, Database.item_name(str(dish.item)), 102, [13, 12] as Array[int], 2)
		if not bool(dish.old):
			HomeUi.patch(card, Rect2(x - 26.0, 226, 52, 20), Color("7cb83a"), 10)
			_text(card, "Novo!", Rect2(x - 26.0, 225, 52, 20), 13, Color.WHITE)


func _result_level(card: Control, sent: Dictionary) -> void:
	_plaque(card, "Nível %d!" % int(sent.after.level), Rect2(52, 98, 240, 46), 24, "bar")
	var gains: Array[Dictionary] = []
	var rewards: Dictionary = sent.rewards
	for item: String in rewards.get("items", {}):
		gains.append({"icon": QuestArt.item(item), "text": Database.item_name(item) if int(rewards.items[item]) == 1 else "%d× %s" % [int(rewards.items[item]), Database.item_name(item)]})
	if int(rewards.get("coins", 0)) > 0:
		gains.append({"icon": QuestArt.icon("coin"), "text": "+%d moedas" % int(rewards.coins)})
	for k in gains.size():
		var x := 172.0 + (k - (gains.size() - 1) / 2.0) * minf(112.0, 320.0 / gains.size())
		var disc := _pic(card, art("disc_on.png"), Rect2(x - 36.0, 152, 72, 72), "Gain_%d" % k)
		disc.pivot_offset = Vector2(36, 36)
		_pic(disc, gains[k].icon, Rect2(13, 13, 46, 46), "Icon")
		_pop(disc, 320, 420 + k * 140)
		_text(card, str(gains[k].text), Rect2(x - 62.0, 224, 124, 22), 15)
	_text(card, "Mais difícil e mais gostoso!", Rect2(16, 298, 312, 26), 17, COUNT_INK)


func next_box() -> void:
	if phase != "result":
		return
	Haptics.tap()
	_coins_text.text = str(GameState.coins)
	_who.modulate.a = 1.0
	_open_box(false)


# --- Chegada ------------------------------------------------------------------------------

func _arrive(first: bool) -> void:
	_hide_floor(true, true)
	_ok.visible = false
	_lid.visible = false
	_tip.visible = false
	_who.visible = false
	_who.modulate.a = 1.0
	_value.position.y = float(_gap.crate) + 112.0
	var from := _man_y
	var up: float = float(_gap.up) - MAN.y
	if first:
		_man_y = up
	else:
		_anim.run(&"man_down", 420, func(p: float) -> void: _man_y = lerpf(from, up, p), HomeAnim.EASE_IN_OUT)
	_set_pose("point", 1600)
	var wait := 80.0 if first else 160.0
	_value.modulate.a = 0.0
	_act(_crate, "go", 620, func(node: Control, p: float) -> void: node.position.x = -385.0 * (1.0 - p), [0.2, 0.9, 0.3, 1.03], wait, func() -> void:
		_dust(_crate.position + Vector2(342, 150), 1)
		Haptics.tap())
	_later(wait + 420, func() -> void:
		_value.modulate.a = 1.0
		for k in _value_stars.size():
			_pop(_value_stars[k], 240, k * 80.0)
		_talk())
	_later(wait + 520, func() -> void: _floor_up())
	_later(wait + 900, func() -> void:
		_tip.visible = true
		_who.visible = true
		_pop(_tip)
		_pop(_who, 260, 80))
	_later(wait + 1150, func() -> void:
		if phase != "arrive":
			return
		phase = "fill"
		_sync(true)
		if bool(_view.full):
			_set_full(true))


# --- Primeira caixa: uma coisa por vez -----------------------------------------------------

func _first_box() -> bool:
	return GameState.progress.stat("box_closed") == 0


## Quem nunca fechou uma caixa vê só a caixa; o resto entra quando o Feirante fala dele (`guide_point`).
func _start_veil() -> void:
	_veiled.clear()
	_veil_at = _clock
	if not _first_box() or not WeekTutorial.enrolled() or WeekTutorial.record("cart").get("done", false) or not GameState.box_made().is_empty():
		return
	var read: Array = WeekTutorial.record("cart").get("read", [])
	for lesson: Dictionary in Database.week_tutorials:
		if str(lesson.id) != "cart":
			continue
		var heard: Array = BoxGuide._ints(read).map(func(i: int) -> String: return str(lesson.steps[i].target))
		if "@box_demo_close" in heard:
			return
		_veiled.append_array(["value", "shelf"])
		if "@box_demo_goal" not in heard:
			_veiled.append("tray")


func _unveil_for(target: String, animated: bool = true) -> void:
	match target:
		"@box_demo_goal", "@box_demo_cook": _unveil("tray", animated)
		"@box_demo_close":
			_unveil("tray", animated)
			_unveil("value", animated)
		_: _unveil_all(animated)


func _unveil_all(animated: bool = true) -> void:
	for piece: String in ["tray", "value", "shelf"]:
		_unveil(piece, animated)


func _unveil(piece: String, animated: bool) -> void:
	if piece not in _veiled:
		return
	_veiled.erase(piece)
	if not animated:
		return
	if piece == "value":
		_value.visible = true
		for k in _value_stars.size():
			_pop(_value_stars[k], 260, k * 110.0)
	else:
		_floor_up([_tray if piece == "tray" else _shelf_box])


## Quem manda na vista das peças enquanto a primeira caixa não fecha.
func _keep_veil() -> void:
	if shop or not _first_box():
		_level.visible = not _first_box()
		return
	_level.visible = phase in ["send", "gift", "result"]
	if not _veiled.is_empty() and (phase == "full" or _guided == "" and phase == "fill" and _clock - _veil_at > 3.0):
		_unveil_all()  # sem ninguém explicando, nada fica escondido
	if _guided != "" or phase != "fill":
		_veil_at = _clock
	for piece: String in _veiled:
		({"value": _value, "tray": _tray, "shelf": _shelf_box}[piece] as Control).visible = false
	var stuck := str(_view.get("stuck", "")) != ""
	if phase == "fill":
		_tip.visible = stuck or _demo.scene in ["tip", "follow"]  # a Dica só entra quando faz falta
	(_tray.get_node("Ways") as Control).visible = false
	if _demo.scene != "":
		_few.visible = false


func _floor_up(nodes: Array = [_tray, _shelf_box]) -> void:
	nodes = nodes.filter(func(node: Control) -> bool: return ("tray" if node == _tray else "shelf") not in _veiled)
	for node: Control in nodes:
		var home: float = _gap.tray if node == _tray else _gap.shelf
		node.visible = true
		_act(node, "floor", 380, func(piece: Control, p: float) -> void:
			piece.position.y = home + 150.0 * (1.0 - p)
			piece.modulate.a = minf(1.0, p * 1.6), SETTLE, 0.0 if node == _tray else 90.0)
	var k := 0
	for id: String in (_tray_icons if _tray in nodes else {}):
		for icon: TextureRect in _tray_icons[id].icons:
			var y := icon.position.y
			_act(icon, "fall", 360, func(piece: Control, p: float) -> void: piece.position.y = y - 46.0 * (1.0 - p), SETTLE, 120 + k * 65.0)
			k += 1
	k = 0
	for id: String in (_cards if _shelf_box in nodes else {}):
		_pop(_cards[id], 260, 160 + k * 70.0, 1.06)
		k += 1


# --- O Feirante -----------------------------------------------------------------------------

func _set_pose(pose: String, ms: float = 0.0) -> void:
	if pose != _pose:
		for other: String in _poses:
			(_poses[other] as TextureRect).visible = other == pose
		var fast := pose == "blink" or _pose == "blink"
		_pose = pose
		if not fast:
			_anim.run(&"squash", 220, func(p: float) -> void: _man_squash = Vector2(1.0 + 0.035 * (1.0 - p), 1.0 - 0.04 * (1.0 - p)))
	_pose_until = _clock + ms / 1000.0 if ms > 0.0 else 0.0


func _hop(high: float) -> void:
	_anim.run(&"hop", 520, func(p: float) -> void: _man_hop = absf(sin(p * PI * 2.0)) * high * (1.0 - p * 0.5), HomeAnim.LINEAR)


# --- Fala -------------------------------------------------------------------------------------

func _join(names: Array) -> String:
	return " e ".join(PackedStringArray(names))


func _line() -> String:
	var inside: Dictionary = _view.inside
	var old := 0
	for type: String in inside:
		old += int(bool(inside[type].old))
	if bool(_view.full):
		if old == 0:
			return "Três novos! Posso levar?" if int(_view.worth) == 6 else "Que capricho! Posso levar?"
		return "Um deles eles já conhecem. Levo assim?" if old == 1 else "%d deles eles já conhecem. Levo assim?" % old
	var stuck := str(_view.stuck)
	if stuck != "":
		if inside.size() == 2:
			return "Não sobrou para %s. Troque um, ou levo só 2?" % the(stuck, "type")
		return "Assim não sobra para %s. Tire um!" % the(stuck, "type")
	if not inside.is_empty():
		var missing: Array = []
		for type: String in _view.types:
			if not inside.has(type):
				missing.append(the(type, "type"))
		return ("Falta %s!" if missing.size() == 1 else "Faltam %s!") % _join(missing)
	var closed := GameState.progress.stat("box_closed")
	if closed == 0:
		return "Preciso de 3 pratos nesta caixa!"
	if closed == 1:
		return "Com as 6 estrelas, vem presente surpresa!"
	if bool(_view.one):
		return "Desafio: um de cada, sem repetir!"
	if int(_view.have) == 0 and int(_view.level) > 1:
		return "Mais difícil! Só %d jeitos de fechar." % int(_view.ways) if int(_view.ways) > 1 else "Só tem 1 jeito de fechar!"
	if int(_view.level) == 3:
		return "No nível 4 eu trago o mordedor!"
	return "Encomenda %s! Como vai encaixar?" % str(_view.client.of)


func _talk() -> void:
	say(_line())


## Frase no balão dele. Com a lição falando, as de sempre esperam (`loud` passa na frente).
func say(text: String, loud: bool = false) -> void:
	if shop or _guided != "" and not loud:
		return
	_speak(text)


func _speak(text: String) -> void:
	_said = text
	_place_balloon()
	_anim.run(&"balloon", 260, func(p: float) -> void:
		_balloon.modulate.a = minf(1.0, p * 2.0)
		_balloon.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.6, 1.0], [0.72, 1.05, 1.0], p)))


func _place_balloon() -> void:
	_balloon.visible = _said != ""
	if _said == "":
		return
	var wide := 176.0
	var fitted := HomeText.fit(_speech, _said, wide - 22.0, [16, 15, 14] as Array[int], 2)
	if int(fitted.lines) > 2:
		fitted = HomeText.fit(_speech, _said, wide - 22.0, [15, 14, 13] as Array[int], 3)
	var tall := maxf(46.0, HomeText.height_of(int(fitted.lines), int(fitted.px)) + 16.0)
	# Quem pediu a caixa e a Dica ficam logo embaixo: fala comprida sobe, nunca desce em cima deles.
	_balloon.position = Vector2(176, minf(float(_gap.speech), float(_gap.crate) - 64.0 - tall) if phase not in ["send", "gift", "result"] else float(_gap.speech))
	_balloon.size = Vector2(wide, tall)
	_balloon.pivot_offset = Vector2(0, tall * 0.6)
	MarketStall.fit_paper(_balloon_art, Rect2(Vector2.ZERO, _balloon.size))
	_speech.position = Vector2(11, 0)
	_speech.size = Vector2(wide - 22.0, tall - 2.0)
	(_balloon.get_node("Tail") as Control).position = Vector2(-20.6, clampf(tall * 0.5 - 14.0, 8.0, tall - 36.0))


# --- Dedo --------------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if shop:
		return
	var button := event as InputEventMouseButton
	if button != null:
		if button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed:
				_press(button.position)
			else:
				_release(button.position)
			accept_event()
		return
	var motion := event as InputEventMouseMotion
	if motion != null and not _finger.is_empty():
		if motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_move(motion.position)
		else:
			_release(motion.position)  # o "soltar" se perdeu
		accept_event()


## O iPhone às vezes solta o dedo sem o mouse imitado soltar junto.
func _input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and _level_card.visible and not Rect2(Vector2.ZERO, _level.size).has_point(_level.make_input_local(click).position):
		_close_level()  # tocou em outro lugar: o balãozinho some e o toque segue valendo
	var touch := event as InputEventScreenTouch
	if touch != null and not touch.pressed and not _finger.is_empty():
		_later(60, func() -> void:
			if not _finger.is_empty():
				_release(_finger.last))


func _press(at: Vector2) -> void:
	_drop_ghost(false)
	_finger = {"start": at, "last": at, "mode": "", "what": "", "id": "", "row": _row_x, "time": Time.get_ticks_msec()}
	_row_speed = 0.0
	if phase == "full" and Rect2(_crate.position + _lid.position, LID).has_point(at):
		_finger.what = "lid"
		_finger["home"] = _lid.position.y
		return
	if phase in ["fill", "full"]:
		for type: String in _slots:
			var box: Control = _slots[type].box
			if Rect2(_crate.position + box.position, Vector2(90, 112)).has_point(at):
				_finger.what = "slot"
				_finger.id = type
				return
	if phase != "fill":
		return
	var lane := Rect2(_shelf_box.position + LANE.position, LANE.size)
	if lane.has_point(at):
		_finger.what = "lane"
		for id: String in _cards:
			var card: Control = _cards[id]
			if Rect2(lane.position + _row.position + card.position, CARD).has_point(at):
				_finger.id = id
				_anim.to(card, ^"scale", Vector2.ONE * 0.95, 80)
		return
	for id: String in _tray_icons:
		var area: Rect2 = _tray_icons[id].rect
		if Rect2(_tray.position + area.position, area.size).has_point(at):
			_finger.what = "tray"
			_finger.id = id


func _move(at: Vector2) -> void:
	var walked: Vector2 = at - _finger.start
	var step: Vector2 = at - _finger.last
	_finger.last = at
	if str(_finger.mode) == "" and walked.length() > 9.0:
		_finger.mode = "other"
		if str(_finger.what) == "lid":
			_finger.mode = "lid"
		elif str(_finger.what) == "lane":
			_finger.mode = "scroll"
			if _cards.has(str(_finger.id)):
				_anim.to(_cards[str(_finger.id)], ^"scale", Vector2.ONE, 120)
				if walked.y < -6.0 and absf(walked.y) > 0.8 * absf(walked.x):
					_lift(str(_finger.id))
	match str(_finger.mode):
		"scroll":
			var x: float = float(_finger.row) + walked.x
			var low := _row_min()
			_row_x = x if x <= 0.0 and x >= low else (x * 0.35 if x > 0.0 else low + (x - low) * 0.35)
			_row.position.x = _row_x
			_row_speed = lerpf(_row_speed, step.x * 60.0, 0.5)
		"lid":
			_lid.position.y = clampf(float(_finger.home) + walked.y, LID_ON, LID_WAIT + 20.0)
		"drag":
			_ghost.position = at - Vector2(43, 62)
			_ghost.rotation = lerpf(_ghost.rotation, clampf(step.x * 0.03, -0.3, 0.3), 0.3)
			_heat(_over_crate(at))


## Pegou o prato: ele sobe com o dedo, e o lugar dele na caixa acende.
func _lift(item: String) -> void:
	var dish := _dish_of(item)
	if dish.is_empty():
		return
	_finger.mode = "drag"
	_finger["type"] = str(dish.type)
	(_cards[item] as Control).modulate.a = 0.35
	_ghost = _pic(_air, dish_art(item), Rect2((_finger.last as Vector2) - Vector2(43, 62), Vector2(DISH, DISH)), "Ghost")
	_ghost.pivot_offset = Vector2(43, 43)
	_pop(_ghost, 200, 0.0, 1.1)
	Haptics.tap()


func _over_crate(at: Vector2) -> bool:
	return at.y > float(_gap.crate) - 60.0 and at.y < float(_gap.crate) + CRATE.y + 24.0


func _heat(on: bool) -> void:
	var type := str(_finger.get("type", ""))
	if not _slots.has(type) or bool(_finger.get("hot", false)) == on:
		return
	_finger["hot"] = on
	(_slots[type].hole as Hole).hot = on
	(_slots[type].hole as Hole).queue_redraw()
	_anim.to(_slots[type].box, ^"scale", Vector2.ONE * (1.07 if on else 1.0), 140)


func _drop_ghost(back: bool) -> void:
	if _finger.has("type"):
		_heat(false)
		var id := str(_finger.id)
		if _cards.has(id):
			(_cards[id] as Control).modulate.a = 1.0
		if is_instance_valid(_ghost):
			if back:
				_fly(_ghost.texture, _ghost.position + Vector2(43, 43), _card_center(id), DISH, 260, 0.0, 0.0, Callable(), 0.86)
			_ghost.queue_free()
			_ghost = null


func _release(at: Vector2) -> void:
	if _finger.is_empty():
		return
	var finger := _finger
	var id := str(finger.id)
	if str(finger.what) == "lane" and _cards.has(id):
		_anim.to(_cards[id], ^"scale", Vector2.ONE, 160, SETTLE)
	match str(finger.mode):
		"drag":
			var spot := _ghost.position + Vector2(43, 43) if is_instance_valid(_ghost) else at
			var inside := _over_crate(at) or _over_crate(spot)
			_drop_ghost(not inside)
			_finger = {}
			if inside:
				put(id, spot, true)
			return
		"lid":
			_finger = {}
			if _lid.position.y < LID_WAIT - 60.0:
				_shut(false)
			else:
				_anim.to(_lid, ^"position:y", LID_WAIT, 260, SETTLE)
			return
		"":
			_finger = {}
			_tapped(str(finger.what), id)
			return
	_finger = {}


func _tapped(what: String, id: String) -> void:
	match what:
		"lid":
			_shut(false)
		"slot":
			if (_view.inside as Dictionary).has(id):
				take(id)
			elif phase == "fill":
				_ask_kitchen(id)
		"lane":
			if id != "":
				put(id)
		"tray":
			Haptics.tap()
			var left := int(_view.left.get(id, 0))
			var called := str(DishRules.ingredient(id).name)
			say(called + (": já usou tudo." if left == 0 else (": sobra 1." if left == 1 else ": sobram %d." % left)))
			for icon: TextureRect in _tray_icons[id].icons:
				_nudge(icon)


# --- A cada quadro -----------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_clock += delta
	if not _view.is_empty():
		_keep_veil()
	if phase == "result" and is_instance_valid(_next):
		_next.visible = _guided == ""  # primeiro ele explica o nível, depois vem o botão
	if Motion.reduced:
		if _pose_until > 0.0 and _clock > _pose_until:
			_set_pose("idle")
		return
	if _pose_until > 0.0 and _clock > _pose_until:
		_set_pose("idle")
	if _pose == "idle" and _clock > _next_blink:
		_next_blink = _clock + randf_range(2.3, 4.5)
		_set_pose("blink", 130)
	_man.position.y = _man_y - _man_hop
	_man.scale = _man_squash * Vector2(1.0, 1.0 + 0.012 * sin(_clock * TAU / 3.2))
	for i in _dots.size():
		var t := fmod(_clock * (0.035 + i * 0.006) + i * 0.37, 1.0)
		_dots[i].position = Vector2(24.0 + i * 50.0 + sin(_clock * 0.6 + i) * 14.0, 660.0 * (1.0 - t))
		_dots[i].modulate.a = sin(t * PI) * 0.8
	for type: String in _slots:
		var hole: Hole = _slots[type].hole
		if hole.visible:
			hole.glow = 0.62 + 0.3 * sin(_clock * 3.0)
	if phase == "full" and _finger.is_empty() and not _anim.busy([_lid.get_instance_id(), "come"]) and not _anim.busy([_lid.get_instance_id(), ^"position:y"]):
		_lid.position.y = LID_WAIT - absf(sin(_clock * 3.1)) * 7.0
	for rays: Control in _rays:
		if is_instance_valid(rays):
			rays.rotation += delta * 0.35
	if phase == "gift" and is_instance_valid(_gift_button) and not _gift_button.has_meta("open") and not _anim.busy([_gift_button.get_instance_id(), "drop"]):
		_gift_button.rotation = sin(_clock * 7.0) * 0.05 * maxf(0.0, sin(_clock * 1.8))
	if _finger.is_empty():
		_coast(delta)
	if _pointed != "" and not shop and _clock > _wave_at:
		_wave()


## A fila de pratos desliza um pouco depois do dedo e volta da ponta.
func _coast(delta: float) -> void:
	var low := _row_min()
	if absf(_row_speed) < 8.0 and _row_x <= 0.0 and _row_x >= low:
		return
	_row_x += _row_speed * delta
	_row_speed *= exp(-delta * 5.0)
	if _row_x > 0.0 or _row_x < low:
		_row_x = lerpf(_row_x, clampf(_row_x, low, 0.0), minf(1.0, delta * 12.0))
		_row_speed *= exp(-delta * 14.0)
		if absf(_row_x - clampf(_row_x, low, 0.0)) < 0.5:
			_row_x = clampf(_row_x, low, 0.0)
	_row.position.x = _row_x


# --- Para o tutorial ----------------------------------------------------------------------------

func guide_state() -> Dictionary:
	var inside: Dictionary = _view.get("inside", {})
	var made := GameState.box_made()
	# "fire": tudo o que falta já está no fogão (ou pronto nele, esperando alguém pegar).
	var away: Array = (_view.get("types", []) as Array).filter(func(type: String) -> bool: return not inside.has(type))
	var fire: bool = not away.is_empty() and away.all(func(type: String) -> bool: return made.has(type) and str(made[type].where) == "stove")
	return {"phase": phase, "fire": fire, "filled": inside.size(), "stuck": str(_view.get("stuck", "")) != "", "one": bool(_view.get("one", false)),
		"known": inside.values().any(func(dish: Dictionary) -> bool: return bool(dish.old))}


## Onde está uma peça, em medidas da tela; vazio = não está à vista ou ainda se mexe.
func tutorial_rect(id: String) -> Rect2:
	if not is_visible_in_tree() or _view.is_empty():
		return Rect2()
	# Enquanto ele fala, a peça que acabou de entrar já vale como alvo (senão a fala pularia para a seguinte).
	var fill := phase == "fill" and _flying.is_empty() and (_guided != "" or not _anim.busy([_tray.get_instance_id(), "floor"]) and not _anim.busy([_shelf_box.get_instance_id(), "floor"]))
	var spot := Rect2()
	match id:
		"@box_slots":
			if fill:
				spot = Rect2(_crate.position + Vector2(40, 0), Vector2(278, 112))
		"@box_slot":
			if fill:
				for type: String in _view.types:
					if not (_view.inside as Dictionary).has(type):
						spot = Rect2(_crate.position + Vector2(float(_slots[type].x) - 42.0, 2), Vector2(84, 108))
						break
		"@box_ready":
			if fill:
				spot = _ready_rect()
		"@box_demo_goal", "@box_demo_cook", "@box_demo_close", "@box_demo_two", "@box_demo_old", "@box_demo_tip", "@box_demo_follow":
			if fill:
				spot = Rect2(_crate.position, CRATE)
		"@box_who":
			if fill:
				spot = Rect2(_deal.position + _who.position, _who.size)
		"@box_tray", "@box_most":
			if fill:
				spot = Rect2(_tray.position, Vector2(346, 77))
		"@box_stars":
			if phase in ["fill", "full"]:
				spot = Rect2(_value.position, _value.size)
		"@box_invent":
			if fill:
				# a mãozinha toca embaixo do nome, sem cobrir "Inventar"
				spot = Rect2(_shelf_box.position + _invent.position + Vector2(0, _invent.size.y * 0.64), _invent.size * Vector2(1, 0.36))
		"@box_tip":
			if fill and _tip.visible:
				spot = Rect2(_deal.position + _tip.position, _tip.size)
		"@box_close":
			if phase == "full" and not _anim.busy([_close.get_instance_id(), "pop"]):
				spot = Rect2(_ok.position + _close.position, _close.size)
		"@box_gift":
			if phase == "gift" and is_instance_valid(_gift_button) and not _gift_button.has_meta("open") and not _anim.busy([_gift_button.get_instance_id(), "drop"]):
				spot = Rect2(_gift_button.position, _gift_button.size)
		"@box_level":
			spot = Rect2(_level.position, _level.size)
		"@box_next":
			if phase == "result" and is_instance_valid(_next) and not _anim.busy([_next.get_instance_id(), "pop"]):
				spot = Rect2(_next.position, _next.size)
		"@box_buy":
			var tab := find_parent("CartBoard")
			var button := tab.find_child("NotebookTab_buy", true, false) as Control if tab != null else null
			return button.get_global_rect() if button != null and button.is_visible_in_tree() else Rect2()
	return get_global_transform() * spot if spot.size.x > 0.0 else Rect2()


## O primeiro prato pronto que cabe e ainda deixa fechar com as 6 estrelas.
func _ready_rect() -> Rect2:
	for dish: Dictionary in _shelf:
		if bool(dish.old) or not GameState.box_keeps(str(dish.item)):
			continue
		var card: Control = _cards.get(str(dish.item))
		if card == null:
			continue
		var x := LANE.position.x + _row_x + card.position.x
		if x < LANE.position.x - 2.0 or x + CARD.x > LANE.end.x + 2.0:
			continue
		return Rect2(_shelf_box.position + Vector2(x, LANE.position.y + card.position.y), CARD)
	return Rect2()


func guide_say(text: String) -> void:
	if text == _guided:
		return
	_guided = text
	_set_pose("point", 1500)
	say(text, true)


## A peça de que ele fala chama sozinha, em onda (os três lugares, um por um; as seis estrelas...). "" = ninguém.
func guide_point(id: String) -> void:
	if id == _pointed:
		return
	_pointed = id
	_wave_at = _clock + 0.35
	if id != "":
		_unveil_for(id)
	if id.begins_with("@box_demo_") and phase == "fill":
		_demo.play(id.trim_prefix("@box_demo_"))
	else:
		_demo.stop()


func _wave() -> void:
	_wave_at = _clock + 2.1
	if _finger.size() > 0 or tutorial_rect(_pointed).size.x <= 0.0:
		return
	var pieces: Array = []
	match _pointed:
		"@box_slots", "@box_slot":
			for type: String in _view.types:
				if (_slots[type].hole as Control).visible:
					pieces.append(_slots[type].hole)
		"@box_tray":
			for id: String in _tray_icons:
				pieces.append_array(_tray_icons[id].icons)
		"@box_most":  # só o ingrediente do exemplo
			pieces.append_array(_tray_icons.get(BoxGuide.most_of(_view.limits), {}).get("icons", []))
		"@box_who":
			pieces.append(_who)
		"@box_stars":
			pieces.append_array(_value_stars.slice(0, _value_shown))
		"@box_level":
			pieces.append(_medal)
			pieces.append(_level_icon)
		"@box_tip":
			pieces.append(_tip)
		"@box_invent":
			pieces.append(_invent)
	var many := pieces.size()
	for i in many:
		var piece: Control = pieces[i]
		if _anim.busy([piece.get_instance_id(), "pop"]) or _anim.busy([piece.get_instance_id(), "wave"]):
			continue
		var base := piece.scale
		piece.pivot_offset = piece.size / 2.0
		var big := 1.08 if many == 1 else 1.32
		_act(piece, "wave", 520, func(node: Control, p: float) -> void:
			node.scale = base * float(HomeAnim.keys([0.0, 0.4, 0.7, 1.0], [1.0, big, 0.97, 1.0], p))
			if node is Hole:  # o lugar acende enquanto é a vez dele
				(node as Hole).hot = p > 0.0 and p < 1.0
				node.queue_redraw()
			, HomeAnim.EASE_OUT, i * minf(260.0, 900.0 / maxf(1.0, many)))


func guide_hush() -> void:
	guide_point("")
	if _guided == "":
		return
	var still := _said == _guided
	_guided = ""
	if still and phase in ["fill", "full"]:
		_talk()


## Oval tracejado do lugar vazio.
class Hole extends Control:
	var hot := false
	var glow := 0.8:
		set(value):
			if absf(value - glow) > 0.03:
				glow = value
				queue_redraw()

	func _draw() -> void:
		var tint := Color("ffe27a") if hot else Color(1, 1, 1, glow)
		for k in 16:
			var line := PackedVector2Array()
			for step in 4:
				var turn := TAU * (k + step * 0.19) / 16.0
				line.append(Vector2(45, 69) + Vector2(cos(turn) * 38.0, sin(turn) * 25.0))
			draw_polyline(line, tint, 3.4 if hot else 2.4, true)
