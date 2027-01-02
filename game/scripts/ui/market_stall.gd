class_name MarketStall
extends Control
## A banca (Sítio: vovó; Vila: Feirante) e a carroça, em tela cheia: a pessoa atrás do balcão, uma cesta em cima dele e os
## produtos em cartões com páginas. Vender: tocar no produto joga um na cesta, segurar joga vários; ao lado, a notinha
## (`SaleNote`) mostra cada produto escolhido, com − e × para tirar. Comprar: um pacote por vez na cesta. Carroça: a cesta mostra os pratos do pedido. Uma placa com UM botão fecha o negócio.
## Só mostra e chama o `GameState`; preços, limites e motivos vêm dele. Docs: docs/plans/banca/README.md.
##
## Tudo é desenhado numa tela de 360 de largura (`_canvas`) ampliada para o aparelho. Mora na casca por cima da barra de abas
## e por baixo do HUD; sem a casca (teste isolado) funciona como um Control comum.

const DIR := "res://assets/sprites/ui/market/"
const WIDE := 360.0
const TALL := 780.0
const BAR_DROP := 130.0  # o quanto a barra desce para sumir
const MIN_TALL := 700.0
const DESK := 290.0  # onde o balcão começa numa tela de 360×780
const INK := Color("5a2c12")
const SOFT := Color("8a4f24")
const POOR := Color("c23b22")
const GREEN_INK := Color("2f6a08")
const ORANGE_INK := Color("8a3c02")
const CREAM := Color("fff3dc")
const BASKET := Vector2(204.0, 114.5)
const RISE := [0.25, 1.14, 0.45, 1.0]
const SOFT_OUT := [0.2, 0.8, 0.3, 1.0]
const BACK := [0.3, 1.3, 0.5, 1.0]
const AWAY := [0.5, 0.0, 0.8, 0.6]
const HOP := [0.4, 0.05, 0.3, 1.0]
const SHARED_TOP := 130.0  # altura do tampo na cena da caixa
const GOOD := 52.0  # lado do desenho na escala 1
## Lugares dentro da cesta, conforme quantos são: x a partir do meio, base (y) e lado do desenho. Poucos ficam grandes.
const SPOTS := {
	1: [Vector3(0, 91, 82)],
	2: [Vector3(-31, 89, 66), Vector3(31, 89, 66)],
	3: [Vector3(0, 93, 60), Vector3(-43, 86, 58), Vector3(43, 86, 58)],
	5: [Vector3(0, 92, 54), Vector3(-41, 86, 53), Vector3(41, 86, 53), Vector3(-21, 67, 50), Vector3(22, 67, 50)],
	10: [Vector3(0, 90, 50), Vector3(-36, 86, 48), Vector3(36, 86, 48), Vector3(-19, 69, 46), Vector3(20, 69, 46),
		Vector3(-59, 72, 42), Vector3(59, 72, 42), Vector3(0, 57, 44), Vector3(-41, 58, 42), Vector3(41, 58, 42)]}
const FULL := 10
const NOTE_TOP := 101.0  # logo abaixo do toldo e do rosto do Tiro
const NOTE_EDGE := 8.0

## O que aconteceu fora daqui e a carroça conta ao reabrir (o truque da gorjeta): {paid, tip}.
static var news: Dictionary = {}
static var _current: MarketStall

var place := "farm"  # farm, village ou cart
var mode := "sell"   # sell, buy ou orders
var closing := false

var _scene := ""
var _npc := "bloblo"
var _bag: Dictionary = {}  # vender: item -> quantos estão na cesta
var _last := ""            # o último produto tocado: é nele que o − e o + mexem
var _pack := ""            # comprar: o pacote na cesta
var _qty := 1
var _order := ""           # carroça: o pedido escolhido
var _kit: Dictionary = {}  # acabou de montar uma construção: a placa vira o "Ir"
var _thanks := ""          # frase dourada da placa logo depois do negócio
var _thanks_id := 0
var _quiet := false
var _arrived := false
var _goods: Array[Good] = []

var _anim := HomeAnim.new()
var _canvas := Control.new()
var _v := Vector2(WIDE, TALL)
var _y := DESK
var _place := Control.new()
var _bg: TextureRect
var _person: TextureRect
var _desk := Control.new()
var _top: TextureRect
var _front: TextureRect
var _shade: TextureRect
var _basket := Control.new()
var _goods_box := Control.new()
var _minus: Button
var _plus: Button
var _badge: Panel
var _badge_text: Label
var _quantity := Control.new()
var _plate := Control.new()
var _plate_art: NinePatchRect
var _name: Label
var _coin: TextureRect
var _total: Label
var _note: Label
var _hint: Label
var _max: Button
var _act: Button
var _act_art: NinePatchRect
var _act_text: Label
var _act_run := Callable()
var _pager := CardPager.new()
var _ghosts := Control.new()
var _bar := Control.new()
var _bar_down := 0.0  # 0 = no lugar, 1 = fora da tela
var _bar_art: TextureRect
var _tabs: Dictionary = {}
var _awning: TextureRect
var _balloon := Control.new()
var _balloon_art: NinePatchRect
var _tail: TextureRect
var _speech: Label
var _said := ""
var _guided := ""  # a última frase que a lição pediu
var _air := Control.new()
var _sale_note: SaleNote  # vender: a notinha com o que está na cesta
var _aside := 0.0         # 0 = cesta no meio; 1 = cesta e pessoa para a esquerda, com a notinha ao lado
var _clock := 0.0
var _hold := {}
var _main: Node
var _world_bar: CanvasItem
var _world_bar_was := false
var _in_shell := false
var _box: BoxBoard  # a caixa de encomenda (só na carroça)
var _shared := false  # Encomenda, Comprar e Madeira na mesma cena: o Feirante, o fundo e o alto são os da caixa
var _cooking := false  # foi inventar um prato: a cozinha está por cima, e a carroça espera


# --- Abrir --------------------------------------------------------------------------

static func make(where: String, first_mode: String = "", pack: String = "") -> MarketStall:
	var stall := MarketStall.new()
	stall.place = where
	stall._scene = StageScene.scene_for_screen("cart" if where == "cart" else "sell_" + where)
	stall._npc = str(Database.stage.get("scenes", {}).get(stall._scene, {}).get("npc", "bloblo"))
	stall.name = "CartScreen" if where == "cart" else "ShopScreen"
	stall.mode = ("box" if GameState.box_open() else "orders") if where == "cart" else "sell"
	if stall.mode == "box" and ((first_mode == "orders" and pack in GameState.cart_order_ids()) or _crate_time()):
		stall.mode = "orders"
	if first_mode == "buy" and not stall._packs().is_empty():
		stall.mode = "buy"
	if stall.mode == "buy":
		stall._choose_first_pack(pack)
	elif stall.mode == "orders":
		stall._choose_first_order(pack)
	elif pack in stall._sellable():
		stall._bag[pack] = 1  # veio do Vender de um item: ele já está na cesta
		stall._last = pack
	stall._build()
	return stall


## A história pede o primeiro caixote e ele já está na Mochila: a carroça abre no pedido de madeira.
static func _crate_time() -> bool:
	return not GameState.progress.claimed_quests.has("cart_crate") and GameState.inventory.count("crate") > 0 and GameState.cart_order_ids() == (["cart_wood_crate"] as Array[String])


static func current() -> MarketStall:
	return _current if is_instance_valid(_current) and not _current.closing else null


static func close_current(immediate: bool = false) -> void:
	if current() != null:
		_current.close(immediate)


## A `Sheet` entrega a banca para a casca. Sem a casca devolve false (o conteúdo fica na folha, em teste).
func open_in_shell() -> bool:
	var host := ShopV2.main_node()
	if host == null:
		return false
	close_current(true)
	FramePanel.close_current(true)
	CookPanel.close_current(true)
	RecipeBookPanel.close_current(true)
	NotebookScreen.close_current(true)
	ActionTray.close_current(true)
	Events.sheet_close_requested.emit()
	_current = self
	_in_shell = true
	_main = host
	z_as_relative = false
	z_index = 7
	host.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if host.has_method("set_row2_blocker"):
		host.call("set_row2_blocker", "market_stall", true)
	if host.has_method("set_tabs_down"):
		host.call("set_tabs_down", true)
	var notice := host.get_node_or_null("Notice")
	if notice != null:
		notice.call("step_aside")
	_world_bar = host.find_child("WorldBar", true, false) as CanvasItem
	if _world_bar != null:
		_world_bar_was = _world_bar.visible
		_world_bar.visible = false
	for pair: Array in [[Events.sheet_requested, _on_sheet], [Events.sheet_close_requested, _on_sheet_close], [Events.world_requested, _on_world]]:
		(pair[0] as Signal).connect(pair[1])
	_hold_hud(mode == "box")
	_layout()
	_arrive()
	return true


func _ready() -> void:
	if not _in_shell:
		custom_minimum_size = get_viewport_rect().size
		size = custom_minimum_size
		_arrived = true
	resized.connect(_layout)
	Events.state_changed.connect(_on_state)
	_layout()


func _on_sheet(_title: String, _node: Control) -> void:
	if not _cooking:  # com a cozinha por cima, a folha é dela
		close(true)


func _on_sheet_close() -> void:
	if not _cooking:
		close()


func _on_world(_world: String, _spot: String) -> void:
	close(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and _in_shell and not _cooking:
		close()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if _in_shell and not _cooking and key != null and key.pressed and key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


func close(immediate: bool = false) -> void:
	if closing:
		return
	closing = true
	if _current == self:
		_current = null
	_release_shell(immediate)
	if immediate or Motion.reduced or not is_inside_tree():
		if get_parent() != null:
			get_parent().remove_child(self)  # o nome fica livre já para a próxima
		queue_free()
		return
	name = "StallClosing"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pager.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for button: Node in find_children("*", "Button", true, false):
		(button as Button).mouse_filter = Control.MOUSE_FILTER_IGNORE
	if mode == "box":
		_slide_bar(false)
		_anim.run(&"leave", 240, func(p: float) -> void: _box.modulate.a = 1.0 - p, HomeAnim.EASE_IN, 60.0, queue_free)
		return
	_anim.run(&"desk", 300, func(p: float) -> void: _desk.position.y = lerpf(0.0, _v.y - _y + 60.0, p), AWAY)
	_anim.run(&"bar", 260, func(p: float) -> void: _bar.position.y = _bar_y() + BAR_DROP * p, AWAY)
	_anim.run(&"awning", 260, func(p: float) -> void: _awning.position.y = _awning_y() - 130.0 * p, AWAY)
	_anim.to(_balloon, ^"modulate:a", 0.0, 110)
	if _shared:
		_anim.run(&"leave", 240, func(p: float) -> void: _box.modulate.a = 1.0 - p, HomeAnim.EASE_IN, 60.0)
	if _sale_note != null:
		_sale_note.leave()
		_sale_note = null
	_anim.run(&"person", 260, func(p: float) -> void: _person.position.y = _person_y() + (_person.size.y + 40.0) * p, AWAY)
	_anim.run(&"place", 260, func(p: float) -> void:
		_place.modulate.a = 1.0 - p
		_place.scale = Vector2.ONE * lerpf(1.0, 1.1, p), HomeAnim.EASE_IN, 90.0, queue_free)


func _release_shell(immediate: bool, leaving: bool = false) -> void:
	if not _in_shell:
		return
	for pair: Array in [[Events.sheet_requested, _on_sheet], [Events.sheet_close_requested, _on_sheet_close], [Events.world_requested, _on_world]]:
		if (pair[0] as Signal).is_connected(pair[1]):
			(pair[0] as Signal).disconnect(pair[1])
	if Events.state_changed.is_connected(_on_state):
		Events.state_changed.disconnect(_on_state)
	_pause_screens(false, leaving)
	_hold_hud(false)
	if is_instance_valid(_main):
		if _main.has_method("set_row2_blocker"):
			_main.call("set_row2_blocker", "market_stall", false)
		if _main.has_method("set_tabs_down"):
			_main.call("set_tabs_down", false, immediate)
		var notice := _main.get_node_or_null("Notice")
		if notice != null:
			notice.call_deferred("resume")
	if is_instance_valid(_world_bar) and _world_bar_was:
		_world_bar.visible = true
	_world_bar = null


func _exit_tree() -> void:
	if not closing:
		closing = true
		_release_shell(true, true)
		if _current == self:
			_current = null


## A banca cobre a tela toda: o mundo de trás não desenha nem anda enquanto ela está aberta.
## `later`: a banca está saindo da árvore, e mostrar as telas agora faria a casca criar nós no meio disso.
func _pause_screens(on: bool, later: bool = false) -> void:
	var screens := _main.get_node_or_null("Layout/Screens") as Control if is_instance_valid(_main) else null
	if screens == null:
		return
	var mode := Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	if later:
		screens.set_deferred("visible", not on)
		screens.set_deferred("process_mode", mode)
		return
	screens.visible = not on
	screens.process_mode = mode


# --- Montagem -----------------------------------------------------------------------

static func art(file: String) -> Texture2D:
	return load(DIR + file) as Texture2D


## O desenho do produto: o da banca, senão o das Missões (que troca o ícone pequeno pelo grande).
static func item_art(id: String) -> Texture2D:
	var own := DIR + id + ".png"
	return load(own) as Texture2D if ResourceLoader.exists(own) else QuestArt.item(id)


static func pack_art(id: String, data: Dictionary) -> Texture2D:
	for path: String in [DIR + "pack_" + id + ".png", "res://assets/sprites/ui/missions/%s.png" % str(data.get("icon", "-"))]:
		if ResourceLoader.exists(path):
			return load(path) as Texture2D
	var items: Dictionary = data.get("items", {})
	if not items.is_empty():
		return item_art(str(items.keys()[0]))
	if data.has("icon"):
		return QuestArt.icon(str(data.icon))
	var rods: Array = data.get("rods", [])
	return QuestArt.item(str(rods[0])) if not rods.is_empty() else null


func _group(node: Control, host: Control, node_name: String) -> Control:
	node.name = node_name
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(node)
	return node


func _pic(host: Control, texture: Texture2D, rect: Rect2, node_name: String) -> TextureRect:
	return SeedBox.pic(host, texture, rect, node_name)


## Papel creme de qualquer tamanho (placa, balão, bilhete), no traço dos cartões das sementes.
static func paper(host: Control, node_name: String) -> NinePatchRect:
	var sheet := NinePatchRect.new()
	sheet.name = node_name
	sheet.texture = art("paper.png")
	for side: String in ["left", "top", "right", "bottom"]:
		sheet.set("patch_margin_" + side, 90)
	sheet.scale = Vector2.ONE / 3.0
	sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(sheet)
	return sheet


static func fit_paper(sheet: NinePatchRect, rect: Rect2) -> void:
	sheet.position = rect.position - Vector2(8, 8)
	sheet.size = (rect.size + Vector2(16, 16)) * 3.0


func _tap_button(host: Control, node_name: String, action: Callable) -> Button:
	var button := BagUi.plain_button(action)
	button.name = node_name
	button.custom_minimum_size = Vector2.ZERO
	host.add_child(button)
	button.button_down.connect(func() -> void:
		button.pivot_offset = button.size / 2.0
		_anim.to(button, ^"scale", Vector2.ONE * 0.93, 70))
	button.button_up.connect(func() -> void: _anim.to(button, ^"scale", Vector2.ONE, 180, BACK))
	return button


func _build() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	add_child(_anim)
	_group(_canvas, self, "CartBoard" if place == "cart" else "SellBoard")
	_group(_place, _canvas, "Place")
	_bg = _pic(_place, art("bg_%s.webp" % ("vila" if place == "village" else "sitio")), Rect2(), "Backdrop")
	_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_person = _pic(_canvas, QuestArt.person(_npc), Rect2(), "Seller")
	_build_desk()
	_group(_bar, _canvas, "StallTabs")
	_bar_art = _pic(_bar, HomeUi.tex("tabbar"), Rect2(), "Board")
	_bar_art.stretch_mode = TextureRect.STRETCH_SCALE
	_awning = _pic(_canvas, art("awning_%s.png" % ("green" if place == "farm" else "red")), Rect2(), "Awning")
	_awning.stretch_mode = TextureRect.STRETCH_SCALE
	_group(_balloon, _canvas, "Speech")
	_balloon_art = paper(_balloon, "Paper")
	_tail = _pic(_balloon, art("tail.png"), Rect2(-20, 0, 24, 28), "Tail")
	_speech = HomeUi.text(_balloon, "", Rect2(), 16, INK, INK, 0, "SpeechText")
	_group(_air, _canvas, "Air")
	_canvas.move_child(_bar, -1)  # as abas por cima da caixa
	_build_tabs()
	_show_board()
	_fill(true)
	_dress_plate()
	_say(_opening_line())


## Na carroça, a cena é uma só: a da caixa. Comprar e Madeira trocam a caixa pelo balcão, na frente do mesmo Feirante.
func _show_board() -> void:
	var boxed := mode == "box"
	_shared = place == "cart" and (boxed or GameState.box_open())
	if _shared and _box == null:
		_box = BoxBoard.new()
		_box.shop = not boxed
		_box.name = "BoxBoard"
		_canvas.add_child(_box)
		_canvas.move_child(_box, _desk.get_index())
		_box.kitchen_asked.connect(_open_kitchen)
		_box.bar_asked.connect(_slide_bar)
		_box.back_asked.connect(set_mode.bind("box"))
	if _shared:
		_box.set_shop(not boxed)
	for node: Control in [_place, _person, _awning, _balloon, _front, _shade]:
		node.visible = not _shared
	_desk.visible = not boxed
	_hold_hud(_shared and not closing)


## A caixa tem as moedas dela no alto, e as estrelas do nível ocupam o lugar do HUD.
func _hold_hud(on: bool) -> void:
	if _in_shell and is_instance_valid(_main) and _main.has_method("set_hud_hidden"):
		_main.call("set_hud_hidden", "market_box", on)


## A barra sai enquanto a caixa é fechada e levada.
## A barra desce e volta. Guarda o quanto ela desceu, nunca a altura na tela: a tela pode mudar de
## tamanho no meio do caminho (ao abrir, ela ainda nem sabe a altura do celular).
func _slide_bar(shown: bool) -> void:
	var from := _bar_down
	var to := 0.0 if shown else 1.0
	_anim.run(&"bar", 320, func(p: float) -> void:
		_bar_down = lerpf(from, to, p)
		_bar.position.y = _bar_y() + BAR_DROP * _bar_down, RISE)


## Inventar é na cozinha do jogo, na aba que já existe; sair dela volta para a caixa.
func _open_kitchen(type: String) -> void:
	if not _in_shell or closing or _cooking or not GameState.has_upgrade("stove"):
		return
	var worlds := _main.find_child("WorldsScreen", true, false)
	var room := (worlds.get("_views") as Dictionary).get(str(worlds.get("current_world"))) as RoomView if worlds != null else null
	if room == null:
		return
	_cooking = true
	var kitchen := CookPanel.open(room, "stove", "box:" + type) as KitchenPanel
	visible = false
	if kitchen == null:
		_back_from_kitchen()


## A cozinha fechou: a caixa estava atrás dela o tempo todo.
func _back_from_kitchen() -> void:
	_cooking = false
	visible = true
	_pause_screens(true)
	if _main.has_method("set_row2_blocker"):
		_main.call("set_row2_blocker", "market_stall", true)
	if _main.has_method("set_tabs_down"):
		_main.call("set_tabs_down", true, true)
	if is_instance_valid(_world_bar):
		_world_bar.visible = false
	if _box != null:
		_box.back_from_kitchen()


func _build_desk() -> void:
	_group(_desk, _canvas, "Desk")
	_front = _pic(_desk, art("counter_front.png"), Rect2(), "Boards")
	_front.stretch_mode = TextureRect.STRETCH_TILE
	_shade = _pic(_desk, art("counter_shade.png"), Rect2(), "BoardsShade")
	_shade.stretch_mode = TextureRect.STRETCH_SCALE
	_top = _pic(_desk, art("counter_top.png"), Rect2(), "Counter")
	_top.stretch_mode = TextureRect.STRETCH_SCALE
	_group(_basket, _desk, "Basket")
	_basket.size = BASKET
	_basket.pivot_offset = Vector2(BASKET.x / 2.0, BASKET.y)
	_pic(_basket, HomeUi.tex("nova_roda_sombra_prato"), Rect2(4, 88, BASKET.x - 8.0, 34), "Shadow").stretch_mode = TextureRect.STRETCH_SCALE
	_pic(_basket, art("basket.png"), Rect2(Vector2.ZERO, BASKET), "Back")
	_group(_goods_box, _basket, "Goods")
	_pic(_basket, art("basket_front.png"), Rect2(Vector2.ZERO, BASKET), "Front")
	_group(_quantity, _desk, "QuantityRow")
	_minus = _tap_button(_quantity, "Minus", _once.bind(_step.bind(-1)))
	_plus = _tap_button(_quantity, "Plus", _once.bind(_step.bind(1)))
	for button: Button in [_minus, _plus]:
		button.size = Vector2(54, 58)
		_pic(button, load(HomeUi.DIR + ("station_minus" if button == _minus else "station_plus") + ".png") as Texture2D, Rect2(6, 5, 42, 47), "Picture")
		button.button_down.connect(func() -> void: _hold = {"act": _step.bind(-1 if button == _minus else 1), "next": Time.get_ticks_msec() + 380, "n": 0})
		button.button_up.connect(func() -> void: _hold = {})
	_badge = HomeUi.patch(_quantity, Rect2(0, 0, 40, 26), CREAM, 13)
	_badge.name = "Quantity"
	var ring := SeedBox._pill(CREAM, 13, INK, 2)
	_badge.add_theme_stylebox_override("panel", ring)
	_badge_text = HomeUi.text(_badge, "", Rect2(0, 0, 40, 25), 17, INK, INK, 0, "QuantityValue")
	_group(_plate, _desk, "Plate")
	_plate_art = paper(_plate, "Paper")
	_name = HomeUi.text(_plate, "", Rect2(14, 5, 150, 20), 16, INK, INK, 0, "PlateName")
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_coin = _pic(_plate, QuestArt.icon("coin"), Rect2(13, 26, 21, 21), "Coin")
	_total = HomeUi.text(_plate, "", Rect2(37, 24, 90, 24), 20, INK, INK, 0, "TotalValue")
	_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_note = HomeUi.text(_plate, "", Rect2(14, 26, 170, 22), 14, POOR, INK, 0, "PlateNote")
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_hint = HomeUi.text(_plate, "", Rect2(0, 0, 332, 56), 17, INK, INK, 0, "PlateHint")
	_max = _tap_button(_plate, "QuantityMax", _all)
	_max.size = Vector2(56, 46)
	var pill := _pic(_max, load(MissionBalloon.DIR + "ui_plate_small.png") as Texture2D, Rect2(0, 0, 56, 46), "Picture")
	pill.stretch_mode = TextureRect.STRETCH_SCALE
	HomeUi.text(_max, "", Rect2(0, 0, 56, 42), 15, INK, INK, 0, "Text")
	_act = _tap_button(_plate, "PlateAction", func() -> void:
		if _act_run.is_valid(): _act_run.call())
	_act.size = Vector2(112, 48)
	_act_art = NinePatchRect.new()
	_act_art.name = "Art"
	_act_art.scale = Vector2.ONE / 3.0
	_act_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_act_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_act.add_child(_act_art)
	_act_text = HomeUi.text(_act, "", Rect2(0, 0, 112, 44), 19, Color.WHITE, GREEN_INK, 5, "Text")
	_pager.held.connect(_on_card_held)
	_pager.tapped.connect(_on_card)
	_desk.add_child(_pager)
	if place == "cart":
		_pager.maker = func() -> PageCard: return OrderNote.new() if mode == "orders" else PageCard.new()
	_group(_ghosts, _desk, "Ghosts")
	for i in 3:
		var ghost := _pic(_ghosts, SeedBox.art("card_lock"), Rect2(Vector2(i * (PageCard.SIZE.x + CardPager.GAP) - 8.0, -8), PageCard.SIZE + Vector2(16, 16)), "Ghost_%d" % i)
		ghost.stretch_mode = TextureRect.STRETCH_SCALE
		ghost.modulate.a = 0.55


# --- Barra de baixo -----------------------------------------------------------------

func _tab_list() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if place == "cart":
		var boxed := GameState.box_open()
		if boxed:
			list.append({"id": "box", "node": "NotebookTab_box", "text": "Encomenda", "icon": BoxBoard.art("closed.png")})
		if not boxed or not GameState.cart_order_ids().is_empty():
			list.append({"id": "orders", "node": "NotebookTab_orders", "text": "Madeira" if boxed else "Pedidos", "icon": load(MissionBalloon.DIR + "note.png")})
	else:
		list.append({"id": "sell", "node": "NotebookTab_sell", "text": "Vender", "icon": art("tab_sell.png")})
	if not _packs().is_empty():
		list.append({"id": "buy", "node": "NotebookTab_buy", "text": "Comprar", "icon": art("tab_buy.png")})
	list.append({"id": "out", "node": "CloseButton", "text": "Sair", "icon": art("tab_out.png")})
	return list


func _build_tabs() -> void:
	var list := _tab_list()
	for i in list.size():
		var data := list[i]
		var id := str(data.id)
		var button := _tap_button(_bar, str(data.node), _on_tab.bind(id))
		var tab := ScreenBar.tab(button, str(data.text), data.icon as Texture2D)
		_tabs[id] = {"button": button, "tab": tab, "icon": tab.icon}
	_mark_tabs()


func _mark_tabs() -> void:
	for id: String in _tabs:
		var chosen := id == mode
		(_tabs[id].tab as ScreenTab).set_on(chosen, true)
	if not _tabs.has("buy"):
		return
	# A flor enquanto há pacote liberado ainda não visto.
	var button := _tabs.buy.tab as Control
	var badge := button.get_node_or_null("NewBadge") as Control
	var fresh := mode != "buy" and _packs().any(func(id: String) -> bool:
		return GameState.shop_item_locked(id) == "" and not GameState.progress.seen.has("shop_item:" + id))
	if fresh and badge == null:
		Marks.pin_novelty(button, Vector2(28, 12), 27.0)
	elif not fresh and badge != null:
		button.remove_child(badge)
		badge.queue_free()


func _on_tab(id: String) -> void:
	if closing:
		return
	if id == "out":
		Haptics.tap()
		if _in_shell:
			close()
		return
	if _anim.busy(&"arrive"):
		return
	set_mode(id)


## Troca Vender · Comprar · Pedidos: a cesta esvazia, os cartões trocam e a pessoa fala.
func set_mode(id: String, pack: String = "") -> void:
	if id == mode and pack == "":
		return
	mode = id
	if place != "cart":
		SellUi.last_tab = mode
	_kit = {}
	_thanks = ""
	_bag.clear()
	_last = ""
	_order = ""
	_clear_goods()
	if mode == "buy":
		_choose_first_pack(pack)
	elif mode == "orders":
		_choose_first_order()
	_mark_tabs()
	_show_board()
	_fill(true)
	_layout()
	if mode != "box":
		if _shared and not Motion.reduced:
			_anim.run(&"desk", 380, func(p: float) -> void: _desk.position.y = lerpf(_v.y - _y + 60.0, 0.0, p), RISE)
		_pager.enter(0.04)
		_dress_plate(true)
		_show_goods(120.0)
		_say(_opening_line())
	if _tabs.has(id):
		var icon := _tabs[id].icon as Control
		_anim.run(icon, 300, func(p: float) -> void: icon.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.4, 1.0], [0.8, 1.18, 1.0], p)))
	_see_packs()


# --- Medidas ------------------------------------------------------------------------

func _layout() -> void:
	if _bg == null or size.x < 1.0 or size.y < 1.0:
		return
	var zoom := minf(size.x / WIDE, size.y / MIN_TALL)
	_v = size / zoom
	_canvas.scale = Vector2.ONE * zoom
	_canvas.size = _v
	var extra := _v.y - TALL
	_y = DESK + clampf(extra, -80.0, 44.0)
	if _box != null:
		_box.position.x = (_v.x - WIDE) / 2.0
		_box.fit(_v.y)
	if _shared:
		_y = _box.desk_y()
	var spare := maxf(0.0, extra - 44.0)  # telas muito altas: a sobra abre os espaços
	_place.size = _v
	_place.pivot_offset = Vector2(_v.x / 2.0, _y)
	var s := maxf(_v.x / 864.0, _y / 883.0)
	_bg.size = Vector2(864, 1210) * s
	_bg.position = Vector2((_v.x - _bg.size.x) / 2.0, _y - 883.0 * s)
	var tall := minf(232.0, _y - 82.0)
	var look := _person.texture.get_size()
	_person.size = Vector2(tall * look.x / look.y, tall)
	_person.position.y = _person_y()
	_person.pivot_offset = Vector2(_person.size.x / 2.0, tall)
	var wide := _v.x + 24.0
	# Na carroça o tampo é mais fundo: a cesta fica à frente do Feirante, nunca em cima dele.
	var deep := maxf(wide, SHARED_TOP / 0.24) if _shared else wide
	_top.position = Vector2((_v.x - deep) / 2.0, _y)
	_top.size = Vector2(deep, deep * 0.24)
	var edge := _y + _top.size.y
	_shade.position = Vector2(-12, edge - 1.0)
	_shade.size = Vector2(wide, wide * 49.0 / 900.0)
	var k := wide / 900.0
	_front.scale = Vector2.ONE * k
	_front.position = Vector2(-12, edge - 1.0)
	_front.size = Vector2(900, (_v.y + 60.0 - edge) / k)
	_basket.position.y = edge - 16.0 - BASKET.y
	_stand(_aside)
	_place_sale_note()
	_minus.position = Vector2(_v.x / 2.0 - 162.0, _y + 14.0)
	_plus.position = Vector2(_v.x / 2.0 + 108.0, _y + 14.0)
	_quantity.size = Vector2(_v.x, 0)
	_plate.size = Vector2(332, 56)
	_plate.position = Vector2((_v.x - 332.0) / 2.0, edge + 6.0 + spare * 0.2)
	_plate.pivot_offset = _plate.size / 2.0
	fit_paper(_plate_art, Rect2(Vector2.ZERO, _plate.size))
	_max.position = Vector2(153, 4)
	_act.position = Vector2(212, 4)
	_pager.position = Vector2(0, _plate.position.y + 56.0 + spare * 0.2)
	_pager.size = Vector2(_v.x, CardPager.TOP + PageCard.SIZE.y * 2.0 + CardPager.GAP + 8.0)
	_pager.dots_y = _pager.size.y - 21.0
	_pager.layout()
	_ghosts.position = Vector2((_v.x - PageCard.SIZE.x * 3.0 - CardPager.GAP * 2.0) / 2.0, _pager.position.y + CardPager.TOP + 44.0)
	_bar.size = Vector2(_v.x, 104)
	_bar.position = Vector2(0, _bar_y() + BAR_DROP * _bar_down)
	_bar_art.size = _bar.size
	ScreenBar.place(_tabs.values().map(func(one: Dictionary) -> ScreenTab: return one.tab), _v.x)
	var cloth := maxf(435.0, _v.x + 40.0)
	_awning.size = Vector2(cloth, cloth * 272.0 / 1160.0)
	_awning.position = Vector2((_v.x - cloth) / 2.0, _awning_y())
	_place_balloon()
	_place_badge()
	_settle_goods()


## Cesta e pessoa no lugar: `p` = 0 no meio, 1 para a esquerda (a notinha ocupa a direita).
func _stand(p: float) -> void:
	_aside = p
	var middle := lerpf(_v.x / 2.0, (_v.x - SaleNote.WIDE - NOTE_EDGE) / 2.0 + 2.0, p)
	_basket.position.x = middle - BASKET.x / 2.0
	_basket.scale = Vector2.ONE * _basket_zoom()
	_person.position.x = lerpf(_v.x / 2.0 - 68.0, middle - 8.0, p) - _person.size.x / 2.0
	_badge_spot()


func _basket_zoom() -> float:
	return lerpf(1.0, 0.88, _aside)


## Um ponto da cesta na tela da banca.
func _basket_point(inside: Vector2) -> Vector2:
	return _desk.position + _basket.position + _basket.pivot_offset + (inside - _basket.pivot_offset) * _basket_zoom()


func _person_y() -> float:
	return _y + 6.0 - _person.size.y


func _bar_y() -> float:
	return _v.y - ScreenBar.tall(_v.x)


func _awning_y() -> float:
	return -8.0


## Tudo chega: o lugar abre, o toldo desce, a pessoa sobe por trás do balcão, os cartões sobem um a um.
func _arrive() -> void:
	_see_packs()
	if place == "cart" and not news.is_empty():
		var tip := int(news.get("tip", 0))
		_say("Que truque! Gorjeta de %d." % tip if tip > 0 else StageScene.fala(_scene, "done"))
		_thank("Entregue! +%d" % int(news.paid))
	news = {}
	if mode == "box":
		_arrived = true
		_pause_screens(true)
		if not Motion.reduced:
			_anim.run(&"arrive", 200, func(p: float) -> void: _canvas.modulate.a = p)
		return
	if Motion.reduced:
		_arrived = true
		_show_goods(0.0)
		_pause_screens(true)
		return
	_anim.run(&"arrive", 520, func(_p: float) -> void: pass, HomeAnim.LINEAR, 0.0, func() -> void:
		_arrived = true
		_pause_screens(true)
		_show_goods(0.0))
	if _shared:
		_anim.run(&"scene", 200, func(p: float) -> void: _box.modulate.a = p)
	_anim.run(&"place", 480, func(p: float) -> void:
		_place.scale = Vector2.ONE * lerpf(1.22, 1.0, p)
		_place.modulate.a = minf(1.0, p * 1.6), SOFT_OUT)
	_anim.run(&"desk", 460, func(p: float) -> void: _desk.position.y = lerpf(_v.y - _y + 60.0, 0.0, p), RISE)
	_anim.run(&"bar", 420, func(p: float) -> void: _bar.position.y = _bar_y() + BAR_DROP * (1.0 - p), RISE, 90.0)
	_anim.run(&"awning", 460, func(p: float) -> void: _awning.position.y = _awning_y() - 130.0 * (1.0 - p), BACK, 120.0)
	_anim.run(&"person", 460, func(p: float) -> void: _person.position.y = _person_y() + (_person.size.y + 30.0) * (1.0 - p), BACK, 220.0)
	_balloon.modulate.a = 0.0
	_pop_balloon(620.0)
	_pager.enter(0.2)


# --- Fala ---------------------------------------------------------------------------

func _opening_line() -> String:
	match mode:
		"orders":
			if GameState.cart_order_ids().is_empty():
				return GameState.shop_error("week_cart") + "."
			return _order_line()
		"buy":
			return _pack_line() if _pack != "" else "Dê uma olhada!"
	return StageScene.fala(_scene, "idle" if not _sellable().is_empty() else "empty")


func _say(text: String, delay: float = 0.0) -> void:
	if text == "" or text == _said:
		return
	_said = text
	if _shared:
		_box.shop_say(text)
		return
	_place_balloon()
	if _arrived or not _in_shell:
		_pop_balloon(delay)


## A lição fala pela boca de quem vende: uma voz só, no balão dele, e nada solto por cima da tela. Cada fala vem uma vez;
## depois dela quem vende segue reagindo ao que a pessoa faz.
func guide_say(text: String) -> void:
	if mode == "box" and _box != null:
		_box.guide_say(text)
		return
	if text == _guided:
		return
	_guided = text
	_say(text)


## A lição acabou: se a frase dela ainda está no balão, volta a de sempre.
func guide_hush() -> void:
	if _box != null:
		_box.guide_hush()
	if _guided == "":
		return
	var still := _said == _guided
	_guided = ""
	if still:
		_say(_opening_line())


func _place_balloon() -> void:
	if _speech == null or _said == "":
		return
	var left := _v.x / 2.0 + 14.0
	var wide := minf(176.0, _v.x - left - 9.0)
	var fit := HomeText.fit(_speech, _said, wide - 22.0, [17, 16, 15, 14, 13] as Array[int], 3 if _said.length() < 60 else 5)
	var tall := maxf(52.0, HomeText.height_of(int(fit.lines), int(fit.px)) + 22.0)
	var top := clampf(_y - 118.0 - tall / 2.0, 100.0, maxf(100.0, _y - 52.0 - tall))
	_balloon.position = Vector2(left, top)
	_balloon.size = Vector2(wide, tall)
	_balloon.pivot_offset = Vector2(0, tall * 0.6)
	fit_paper(_balloon_art, Rect2(Vector2.ZERO, _balloon.size))
	_speech.position = Vector2(11, 0)
	_speech.size = Vector2(wide - 22.0, tall - 2.0)
	_tail.position = Vector2(-20.6, clampf(tall * 0.6 - 14.0, 12.0, tall - 38.0))


func _pop_balloon(delay: float) -> void:
	if _sale_note != null:  # o lugar do balão é da notinha
		_anim.to(_balloon, ^"modulate:a", 0.0, 90)
		return
	_anim.run(&"balloon", 220, func(p: float) -> void:
		_balloon.modulate.a = minf(1.0, p * 2.0)
		_balloon.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.6, 1.0], [0.7, 1.05, 1.0], p)), HomeAnim.EASE_OUT, delay)


## A pessoa dá um pulinho de alegria (negócio fechado) ou um aceno pequeno (escolheu algo).
func _cheer(big: bool) -> void:
	if _shared:
		_box.cheer(big)
		return
	var high := 16.0 if big else 5.0
	_anim.run(&"cheer", 460 if big else 240, func(p: float) -> void:
		_person.position.y = _person_y() - high * sin(PI * p)
		_person.scale.x = 1.0 + (0.03 if big else 0.012) * sin(TAU * p), HomeAnim.EASE_OUT)


# --- O que há para mostrar ------------------------------------------------------------

func _world() -> String:
	return "village" if place == "village" else "farm"


func _sellable() -> Array[String]:
	var ids: Array[String] = []
	if place == "cart":
		return ids
	for id: String in Database.items:
		if GameState.sale_price(id, _world()) > 0 and GameState.inventory.count(id) > 0:
			ids.append(id)
	return ids


## Pacotes à venda, o trancado (só dica) por último. Só a dica não abre a aba.
func _packs() -> Array[String]:
	var ids: Array[String] = []
	if place == "cart":
		ids = OrdersUi._cart_buy_ids()
	else:
		var shop := Database.shop_of_place(_world(), str(SellUi.seller(_world()).place))
		if shop != "":
			ids = GameState.shop_items(shop)
	var open: Array[String] = []
	var locked: Array[String] = []
	for id: String in ids:
		if GameState.shop_item_locked(id) == "":
			open.append(id)
		else:
			locked.append(id)
	if open.is_empty():
		return open
	open.append_array(locked)
	return open


## O que um passo ativo pede nesta aba, com o rosto de quem pediu: {id: npc}. Vem primeiro na lista.
func _wanted(ids: Array[String]) -> Dictionary:
	var found := {}
	var quests: Array[String] = []
	var main_id := GameState.progress.current_main_quest()
	if main_id != "":
		quests.append(main_id)
	for id: String in GameState.progress.active_steps().values():
		if id not in quests:
			quests.append(id)
	for quest_id: String in quests:
		var quest: Dictionary = Database.quests.get(quest_id, {})
		for goal: Dictionary in quest.get("goals", []):
			if GameState.goal_value(goal) >= int(goal.get("target", 1)):
				continue
			var key := str(goal.get("key", ""))
			var id := ""
			if mode == "sell" and key.begins_with("sold:"):
				id = key.get_slice(":", 2) if key.get_slice_count(":") > 2 else ""
			elif mode == "buy":
				var spot := str(Places.goal_target(goal).get("place", ""))
				id = spot.trim_prefix("shop:") if spot.begins_with("shop:") else ""
			if id in ids and not found.has(id):
				found[id] = str(quest.get("npc", ""))
	return found


func _wanted_first(ids: Array[String], wanted: Dictionary) -> Array[String]:
	var list: Array[String] = []
	for id: String in wanted:
		list.append(id)
	for id: String in ids:
		if id not in list:
			list.append(id)
	return list


func _fill(fresh: bool = false) -> void:
	if mode == "box":
		return
	_pager.prefix = {"sell": "Sell_", "buy": "Buy_", "orders": "Order_"}[mode]
	_pager.name = {"sell": "SellGrid", "buy": "BuyGrid", "orders": "OrderGrid"}[mode]
	var tall := mode == "orders"
	_pager.rows = 1 if tall else 2
	_pager.card_size = OrderNote.TALL if tall else PageCard.SIZE
	var list: Array[Dictionary] = []
	match mode:
		"sell":
			var ids := _sellable()
			var wanted := _wanted(ids)
			for id: String in _wanted_first(ids, wanted):
				list.append(_sell_card(id, wanted))
		"buy":
			var ids := _packs()
			var wanted := _wanted(ids)
			for id: String in _wanted_first(ids, wanted):
				list.append(_buy_card(id, wanted))
		"orders":
			for id: String in GameState.cart_order_ids():
				list.append(_order_card(id))
	_pager.fill(list, fresh)
	_ghosts.visible = list.is_empty()
	if fresh and _pack != "" and mode == "buy":
		_pager.show_id(_pack, false)
	elif fresh and _last != "" and mode == "sell":
		_pager.show_id(_last, false)


func _sell_card(id: String, wanted: Dictionary) -> Dictionary:
	var left := GameState.inventory.count(id) - int(_bag.get(id, 0))
	return {"id": id, "icon": item_art(id), "name": Database.item_name(id), "price": GameState.sale_price(id, _world()), "count": "×%d" % left,
		"faded": left <= 0, "selected": _bag.has(id) and id == _last, "face": QuestArt.face(str(wanted[id])) if wanted.has(id) else null}


func _buy_card(id: String, wanted: Dictionary) -> Dictionary:
	var data := GameState.shop_pack(id)
	var lock := GameState.shop_item_locked(id)
	var items: Dictionary = data.get("items", {})
	var each := int(items.values()[0]) if not items.is_empty() else 1
	var shown := str(data.name)
	var seal := ""
	if Database.progression.shop_items[id].has("rotation") and lock == "":
		shown = shown.trim_suffix(" (hoje)")
		seal = "Hoje"
	var left := GameState.shop_daily_left(id)
	var count := "×%d" % each if each > 1 else ""
	var over := lock == "" and left == 0
	return {"id": id, "icon": pack_art(id, data), "name": shown, "price": int(data.price) if not over else -1, "poor": GameState.coins < int(data.price),
		"count": count, "count_name": "PackCount", "seal": seal, "seal_name": "TodaySeal", "locked": lock != "", "faded": over,
		"note": SellUi._short(lock) if lock != "" else ("Volta amanhã" if over else ""), "selected": id == _pack,
		"face": QuestArt.face(str(wanted[id])) if wanted.has(id) else null}


func _order_card(id: String) -> Dictionary:
	var view := GameState.cart_order_view(id)
	var reason := GameState.order_error(id)
	var gone := reason == "Já entregue"
	var lines: Array[Dictionary] = []
	for line: Dictionary in view.lines:
		var small := str(line.get("with_icon", ""))
		lines.append({"icon": item_art(str(line.icon)), "small": item_art(small) if small not in ["", str(line.icon)] else null,
			"have": int(line.count) if gone else mini(int(line.have), int(line.count)), "count": int(line.count)})
	return {"id": id, "name": str(view.name), "lines": lines, "price": int(view.coins_now), "special": bool(view.special),
		"ready": reason == "", "gone": gone, "selected": id == _order}


func _see_packs() -> void:
	if mode != "buy":
		return
	SellUi._mark_packs_seen(_packs())


# --- Toque nos cartões ----------------------------------------------------------------

func _on_card(id: String) -> void:
	if closing or _anim.busy(&"arrive"):
		return
	match mode:
		"sell": _put(id, 1)
		"buy": _pick_pack(id)
		"orders": _pick_order(id)


func _on_card_held(id: String) -> void:
	if closing or not _arrived:
		return
	if mode == "buy" and id == _pack:
		_step(1)
	elif mode == "sell" or id not in [_pack, _order]:
		_on_card(id)


## Vender: joga `n` deste produto na cesta.
func _put(id: String, n: int) -> void:
	var left := GameState.inventory.count(id) - int(_bag.get(id, 0))
	var node := _pager.card(id)
	if left <= 0:
		if node != null: node.wiggle()
		return
	n = mini(n, left)
	_bag[id] = int(_bag.get(id, 0)) + n
	_last = id
	_thanks = ""
	Haptics.tap()
	if node != null: node.squash()
	if _count_goods(id) == 0:
		_make_room()
	for i in mini(n, FULL):
		_toss(id, item_art(id), node, i * 45.0)
	_fill()
	_dress_plate()


## O × da notinha tira o produto inteiro; o − tira um (`n` = quantos).
func _remove(id: String, n: int) -> void:
	if closing or not _bag.has(id):
		return
	_bag[id] = maxi(0, int(_bag[id]) - n)
	_last = id
	_take_back(id, int(_bag[id]))
	if int(_bag[id]) <= 0:
		_bag.erase(id)
		_last = str(_bag.keys()[-1]) if not _bag.is_empty() else ""
	_top_up()
	_thanks = ""
	Haptics.tap()
	_fill()
	_dress_plate()


## Comprar: − e + mudam quantos pacotes.
func _step(by: int) -> void:
	if closing or mode != "buy" or _pack == "":
		return
	var next := clampi(_qty + by, 1, maxi(1, GameState.shop_max_qty(_pack)))
	if next == _qty:
		_nudge(_plus if by > 0 else _minus)
		return
	_qty = next
	if by > 0:
		_toss(_pack, pack_art(_pack, GameState.shop_pack(_pack)), _pager.card(_pack))
	else:
		_take_back(_pack, _qty)
	_thanks = ""
	Haptics.tap()
	_fill()
	_dress_plate()


## O toque de um botão que também repete quando segurado: soltar depois de repetir não conta mais um.
func _once(act: Callable) -> void:
	if int(_hold.get("n", 0)) == 0:
		act.call()


## "Tudo" (vender) ou "Máx" (comprar).
func _all() -> void:
	if mode == "sell" and _last != "":
		_put(_last, GameState.inventory.count(_last))
	elif mode == "buy" and _pack != "":
		_thanks = ""
		var most := maxi(1, GameState.shop_max_qty(_pack))
		for i in mini(most - _qty, FULL):
			_toss(_pack, pack_art(_pack, GameState.shop_pack(_pack)), _pager.card(_pack), i * 45.0)
		_qty = most
		Haptics.tap()
		_fill()
		_dress_plate()


func _choose_first_pack(pack: String) -> void:
	_pack = ""
	_qty = 1
	var ids := _packs()
	if pack in ids and GameState.shop_item_locked(pack) == "":
		_pack = pack


func _pick_pack(id: String) -> void:
	var lock := GameState.shop_item_locked(id)
	var node := _pager.card(id)
	if _thanks != "" or not _kit.is_empty():  # tocar num cartão encerra a placa dourada: ela volta a dizer o que dá para fazer
		_thanks = ""
		_kit = {}
		_dress_plate()
	if lock != "":
		if node != null: node.wiggle()
		_say(StageScene.fala(_scene, "later", {"reason": lock}))
		return
	if id == _pack:
		if GameState.shop_max_qty(id) > _qty:
			_step(1)
		elif node != null:
			node.wiggle()
		return
	Haptics.tap()
	_clear_goods()
	_pack = id
	_qty = 1
	if node != null: node.squash()
	_toss(id, pack_art(id, GameState.shop_pack(id)), node)
	_say(_pack_line())
	_fill()
	_dress_plate()


func _pack_line() -> String:
	var data := GameState.shop_pack(_pack)
	if data.has("description"):
		return str(data.description)
	return StageScene.fala(_scene, "buy", {"item": _inside(str(data.name).trim_suffix(" (hoje)"))})


## Nome no meio da frase: "Leve aveia!".
static func _inside(text: String) -> String:
	return text.substr(0, 1).to_lower() + text.substr(1)


## `wanted`: o pedido que o "Ir" pediu, pelo id ou "special" (o especial de hoje).
func _choose_first_order(wanted: String = "") -> void:
	var ids := GameState.cart_order_ids()
	_order = ids[0] if not ids.is_empty() else ""
	for id: String in ids:
		if wanted != "" and (id == wanted or (wanted == "special" and bool(Database.progression.cart_catalog[id].get("special", false)))):
			_order = id
			return
	for id: String in ids:
		if GameState.order_error(id) == "":
			_order = id  # o que já dá para entregar vem escolhido
			return


func _pick_order(id: String) -> void:
	var node := _pager.card(id)
	if node != null: node.squash()
	Haptics.tap()
	if id == _order:
		return
	_order = id
	_thanks = ""
	_clear_goods()
	_show_goods(0.0)
	_say(_order_line())
	_fill()
	_dress_plate()


func _order_line() -> String:
	if _order == "":
		return ""
	var view := GameState.cart_order_view(_order)
	var reason := GameState.order_error(_order)
	if reason == "Já entregue":
		return StageScene.fala(_scene, "done")
	var words: PackedStringArray = []
	for line: Dictionary in view.lines:
		words.append(str(line.label) if str(line.get("type", "")) != "" or not line.has("item") else "%d %s" % [int(line.count), str(line.label)])
	var asked := " e ".join(words) if words.size() < 3 else ", ".join(words.slice(0, words.size() - 1)) + " e " + words[words.size() - 1]
	if reason != "":
		return StageScene.fala(_scene, "order", {"item": asked})
	var trick := str(Database.progression.cart_catalog[_order].get("trick", ""))
	if trick != "" and not GameState.cart_order_offer(_order).is_empty():
		return StageScene.fala(_scene, "tip", {"trick": str(Database.progression.tricks[trick].name), "tip": int(Database.progression.cart_catalog[_order].tip)})
	return StageScene.fala(_scene, "ready")


# --- Cesta ----------------------------------------------------------------------------

func _canvas_point(node: Control) -> Vector2:
	return _canvas.get_global_transform().affine_inverse() * node.get_global_rect().get_center()


func _count_goods(id: String) -> int:
	return _goods.filter(func(good: Good) -> bool: return good.id == id).size()


## Lugar do desenho `index` com tudo o que há na cesta agora.
func _spot(index: int) -> Vector3:
	for limit: int in SPOTS:
		if _goods.size() <= limit:
			return SPOTS[limit][mini(index, limit - 1)]
	return SPOTS[FULL][FULL - 1]


func _spot_at(good: Good) -> Vector2:
	var spot := _spot(_goods.find(good))
	return Vector2(BASKET.x / 2.0 + spot.x, spot.y)


func _spot_zoom(good: Good) -> Vector2:
	return Vector2.ONE * (_spot(_goods.find(good)).z / GOOD)


## Todos nos lugares; quem está mais à frente cobre quem está atrás.
func _arrange(animate: bool) -> void:
	var inside: Array[Good] = []
	for good: Good in _goods:
		if good.get_parent() == _goods_box:
			inside.append(good)
	for good: Good in inside:
		if animate:
			_anim.to(good, ^"position", _spot_at(good), 200.0, HomeAnim.EASE_OUT)
			_anim.to(good, ^"scale", _spot_zoom(good), 200.0, HomeAnim.EASE_OUT)
		else:
			good.position = _spot_at(good)
			good.scale = _spot_zoom(good)
	inside.sort_custom(func(a: Good, b: Good) -> bool: return _spot(_goods.find(a)).y < _spot(_goods.find(b)).y)
	for i in inside.size():
		_goods_box.move_child(inside[i], i)


func _settle_goods() -> void:
	_arrange(false)


## O produto pula do cartão para a cesta, gira um pouco no ar, cai e a cesta balança.
func _toss(id: String, texture: Texture2D, from: Control, delay: float = 0.0) -> void:
	if _goods.size() >= FULL:
		if delay == 0.0: _shake_basket()
		return
	var good := Good.new(id, texture)
	_goods.append(good)
	if Motion.reduced or not is_inside_tree() or from == null or not _arrived:
		_goods_box.add_child(good)
		_arrange(false)
		return
	_air.add_child(good)
	_arrange(true)
	var start := _canvas_point(from) + Vector2(0, GOOD * 0.55)
	var spin := deg_to_rad(randf_range(-26.0, 26.0))
	good.visible = false
	_anim.run(good, 390, func(p: float) -> void:
		good.visible = true
		good.position = start.lerp(_basket_point(_spot_at(good)), p) - Vector2(0, 74.0 * 4.0 * p * (1.0 - p))
		good.picture.rotation = spin * sin(PI * p)
		good.scale = Vector2.ONE.lerp(_spot_zoom(good) * _basket_zoom(), p) * float(HomeAnim.keys([0.0, 0.45, 1.0], [1.0, 1.2, 1.0], p)), [0.3, 0.25, 0.6, 1.0], delay, _land.bind(good))


func _land(good: Good) -> void:
	if not is_instance_valid(good) or good.get_parent() != _air or good not in _goods:
		return
	_air.remove_child(good)
	_goods_box.add_child(good)
	good.position = _spot_at(good)
	_arrange(false)
	good.squash(_anim)
	_shake_basket()


func _shake_basket() -> void:
	_anim.run(&"basket", 240, func(p: float) -> void:
		_basket.scale = HomeAnim.keys([0.0, 0.3, 0.65, 1.0], [Vector2.ONE, Vector2(1.03, 0.95), Vector2(0.985, 1.025), Vector2.ONE], p) * _basket_zoom())


## Cesta cheia e chega um produto novo: um repetido dos mais numerosos dá o lugar, para tudo o que foi escolhido aparecer.
func _make_room() -> void:
	if _goods.size() < FULL:
		return
	var most := ""
	for good: Good in _goods:
		if most == "" or _count_goods(good.id) > _count_goods(most):
			most = good.id
	if _count_goods(most) > 1:
		_take_back(most, _count_goods(most) - 1)


## Saiu gente da cesta e sobrou lugar: entram os que estavam só na conta.
func _top_up() -> void:
	for id: String in _bag:
		while _goods.size() < FULL and _count_goods(id) < int(_bag[id]):
			_drop_in(id, item_art(id), false, 120.0)


## Volta para o cartão (o − ou a troca). `keep` = quantos deste ficam.
func _take_back(id: String, keep: int) -> void:
	var wait := 0.0
	while _count_goods(id) > mini(keep, FULL):
		var index := _goods.size() - 1
		while _goods[index].id != id:
			index -= 1
		var good := _goods[index]
		_goods.remove_at(index)
		var card := _pager.card(id)
		var home := _canvas_point(card) if card != null and _pager.page_of(id) == _pager.page else _basket_point(Vector2(BASKET.x / 2.0, -30.0))
		_send(good, home + Vector2(0, 24), 240, 26.0, 0.9, wait)
		wait += 28.0
	_arrange(true)


## Um desenho da cesta vai embora pelo ar: a base dele até `to` (tela da banca), encolhendo até `zoom`.
func _send(good: Good, to: Vector2, ms: float, up: float, zoom: float, delay: float) -> void:
	_forget_moves(good)
	if Motion.reduced or not is_inside_tree():
		good.queue_free()
		return
	if good.get_parent() == _goods_box:
		_goods_box.remove_child(good)
		_air.add_child(good)
		good.position = _basket_point(good.position)
		good.scale *= _basket_zoom()
	var start := good.position
	var from := good.scale.x
	_anim.run(good, ms, func(p: float) -> void:
		good.position = start.lerp(to, p) - Vector2(0, up * 4.0 * p * (1.0 - p))
		good.scale = Vector2.ONE * lerpf(from, zoom, p)
		good.modulate.a = 1.0 if p < 0.75 else (1.0 - p) * 4.0, HOP, delay, good.queue_free)


## Troca de assunto: o que está na cesta encolhe e some.
func _clear_goods() -> void:
	for good: Good in _goods:
		_forget_moves(good)
		if Motion.reduced or not is_inside_tree():
			good.queue_free()
			continue
		var from := good.scale
		_anim.run(good, 130, func(p: float) -> void:
			good.scale = from * (1.0 - p * 0.6)
			good.modulate.a = 1.0 - p, HomeAnim.EASE_IN, 0.0, good.queue_free)
	_goods.clear()


func _forget_moves(good: Good) -> void:
	for key: Variant in [good, [good.get_instance_id(), ^"position"], [good.get_instance_id(), ^"scale"], good.picture]:
		_anim.stop(key)


## O que já está escolhido ao abrir (o pacote do "Ir" ou o pedido da carroça) cai na cesta de cima.
func _show_goods(delay: float) -> void:
	if not _goods.is_empty():
		return
	if mode == "sell":
		for id: String in _bag:
			for i in int(_bag[id]):
				_drop_in(id, item_art(id), false, delay + i * 70.0)
	elif mode == "buy" and _pack != "":
		for i in _qty:
			_drop_in(_pack, pack_art(_pack, GameState.shop_pack(_pack)), false, delay + i * 70.0)
	elif mode == "orders" and _order != "" and not GameState.cart_order_delivered(_order):
		for line: Dictionary in GameState.cart_order_view(_order).lines:
			for i in int(line.count):
				_drop_in(str(line.icon), item_art(str(line.icon)), i >= int(line.have), delay + _goods.size() * 70.0)
	_arrange(false)


## `missing` = falta fazer: só a sombra do prato.
func _drop_in(id: String, texture: Texture2D, missing: bool, delay: float) -> void:
	if _goods.size() >= FULL:
		return
	var good := Good.new(id, texture)
	good.picture.self_modulate = Color(0.24, 0.1, 0.03, 0.5) if missing else Color.WHITE
	_goods.append(good)
	_goods_box.add_child(good)
	_arrange(false)
	if Motion.reduced or not is_inside_tree():
		return
	_anim.run(good, 340, func(p: float) -> void:
		good.picture.position.y = -GOOD - 60.0 * (1.0 - p)
		good.modulate.a = minf(1.0, p * 2.4), [0.3, 1.35, 0.5, 1.0], delay)


## Um produto na cesta: a origem é a base do desenho (escala e lugar mexem no nó; amassar e girar, no desenho).
class Good extends Control:
	var id := ""
	var picture := TextureRect.new()

	func _init(item: String, texture: Texture2D) -> void:
		id = item
		name = "Good"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.name = "Picture"
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.texture = texture
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.texture_filter = UiKit.filter_for(texture) if texture != null else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		picture.size = Vector2.ONE * MarketStall.GOOD
		picture.position = Vector2(-MarketStall.GOOD / 2.0, -MarketStall.GOOD)
		picture.pivot_offset = Vector2(MarketStall.GOOD / 2.0, MarketStall.GOOD * 0.9)
		add_child(picture)

	func squash(anim: HomeAnim) -> void:
		picture.rotation = 0.0
		anim.run(picture, 220, func(p: float) -> void:
			picture.scale = HomeAnim.keys([0.0, 0.3, 0.65, 1.0], [Vector2.ONE, Vector2(1.14, 0.84), Vector2(0.95, 1.07), Vector2.ONE], p))


# --- Placa ----------------------------------------------------------------------------

func _total_value() -> int:
	var sum := 0
	for id: String in _bag:
		sum += int(_bag[id]) * GameState.sale_price(id, _world())
	return sum


func _nudge(node: Control) -> void:
	var x := node.position.x
	_anim.run([node.get_instance_id(), "nudge"], 260, func(p: float) -> void: node.position.x = x + 5.0 * sin(p * TAU * 2.0) * (1.0 - p))


## {name, total, total_name, note, note_poor, hint, max, button, text, kind: go|claim|off, run, reason, gold}
func _plate_content() -> Dictionary:
	if _thanks != "":
		# Dá para levar outro igual: o botão continua no lugar, sem esperar o agradecimento passar.
		if mode == "buy" and _pack != "" and GameState.buy_shop_item_error(_pack, _qty) == "":
			var again := _buy_plate()
			again.merge({"name": _thanks, "gold": true, "max": ""}, true)
			return again
		return {"hint": _thanks, "gold": true}
	if not _kit.is_empty():
		return {"name": str(_kit.ready).trim_suffix("!"), "note": "Venha ver!", "button": "KitAssemblyGo", "text": "Ir", "kind": "claim", "run": _go_kit, "gold": true}
	match mode:
		"sell": return _sell_plate()
		"buy": return _buy_plate()
	return _order_plate()


func _sell_plate() -> Dictionary:
	if _bag.is_empty() and _sellable().is_empty():
		return {"name": "Nada para vender", "note": "Colha na horta e volte aqui", "button": "GoHarvest", "text": "Ir", "kind": "go",
			"run": _leave_to.bind({"world": "farm"})}
	if _bag.is_empty():
		return {"hint": "Toque no que quer vender"}
	var words := Database.item_name(_last)
	if _bag.size() > 1:
		words += " e mais %d" % (_bag.size() - 1)
	return {"name": words, "total": _total_value(), "total_name": "SellTotalValue", "max": "Tudo" if GameState.inventory.count(_last) > int(_bag[_last]) else "",
		"button": "SellSelected", "text": "Vender", "kind": "claim", "run": _sell}


func _buy_plate() -> Dictionary:
	if _pack == "":
		return {"hint": "Toque no que quer comprar"}
	var data := GameState.shop_pack(_pack)
	var error := GameState.buy_shop_item_error(_pack, _qty)
	var most := GameState.shop_max_qty(_pack)
	var plate := {"name": str(data.name).trim_suffix(" (hoje)"), "total": int(data.price) * _qty, "total_name": "BuyTotalValue",
		"max": "Máx" if most > _qty and most > 1 else "", "button": "BuyItem", "text": "Comprar", "kind": "claim", "run": _buy}
	if error == "":
		return plate
	plate.merge({"note": error, "note_poor": true, "max": "", "button": "Locked_BuyItem", "reason": error, "kind": "off", "run": _explain.bind(error)}, true)
	plate.erase("total")
	var shortage := GameState.storage_shortage(GameState._pack_items(data, _qty))
	if error.begins_with("Faltam") and error.ends_with("moedas"):
		plate.merge({"text": "Vender", "kind": "go", "run": _go_sell}, true)
	elif not shortage.is_empty() and error == GameState.storage_error(GameState._pack_items(data, _qty)):
		plate.merge({"text": "Ver", "kind": "go", "run": _leave_to.bind({"storage": str(shortage.depot)})}, true)
	elif data.has("materials") and not GameState.inventory.has_all(GameState._pack_materials(data, _qty)):
		for item: String in data.materials:
			var need := int(data.materials[item]) * _qty
			if GameState.inventory.count(item) < need:
				plate.merge({"text": "Ir", "kind": "go", "run": _leave_to.bind(TaskHelp.describe("item", item, need).get("target", {}))}, true)
				break
	return plate


func _order_plate() -> Dictionary:
	if _order == "":
		return {"hint": "Volte mais tarde"}
	var view := GameState.cart_order_view(_order)
	var reason := GameState.order_error(_order)
	var plate := {"name": str(view.name), "total": int(view.coins_now), "total_name": "OrderReward", "bonus": roundi((float(view.get("mult", 1.0)) - 1.0) * 100.0)}
	if reason == "":
		plate.merge({"button": "DeliverOrder", "text": "Entregar", "kind": "claim", "run": _deliver})
	elif reason == "Já entregue":
		return {"hint": "Entregue! Amanhã tem mais."}
	else:
		var target := OrdersUi._cart_target(view)
		plate.merge({"button": "Locked_DeliverOrder", "text": "Cozinhar" if str(target.get("place", "")) == "stove" else "Ir", "kind": "go",
			"reason": reason, "run": _leave_to.bind(target)})
	return plate


func _dress_plate(fresh: bool = false) -> void:
	if mode == "box":
		return
	var data := _plate_content()
	var gold := bool(data.get("gold", false))
	_plate_art.texture = art("paper_gold.png" if gold else "paper.png")
	var hint := str(data.get("hint", ""))
	_hint.visible = hint != ""
	if hint != "":
		HomeText.fit(_hint, hint, 300, [18, 17, 16, 15, 14] as Array[int], 1)
	var note := str(data.get("note", ""))
	var worth := int(data.get("total", -1))
	_name.visible = data.has("name")
	_coin.visible = worth >= 0
	_total.visible = worth >= 0
	_note.visible = note != ""
	var more := str(data.get("max", ""))
	var text_w := 136.0 if more != "" else 192.0
	if data.has("name"):
		HomeText.fit(_name, str(data.name), text_w, [17, 16, 15, 14, 13, 12] as Array[int], 1)
		_name.size = Vector2(text_w, 22)
	if worth >= 0:
		_total.name = str(data.total_name)
		_total.text = str(worth)
	if note != "":
		HomeText.fit(_note, note, text_w + 4.0, [15, 14, 13, 12] as Array[int], 1)
		_note.theme = HomeUi.theme(_note.theme.default_font_size, POOR if bool(data.get("note_poor", false)) else SOFT)
	_max.visible = more != ""
	(_max.get_node("Text") as Label).text = more
	_max.set_meta("caption", more)
	_dress_bonus(int(data.get("bonus", 0)))
	_dress_action(data)
	_place_badge()
	_dress_sale_note()
	if fresh:
		_anim.run(_plate, 240, func(p: float) -> void: _plate.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.5, 1.0], [0.94, 1.03, 1.0], p)))


## Carroça: pratos com mais estrelas pagam mais ("+25%").
func _dress_bonus(percent: int) -> void:
	var pill := _plate.get_node_or_null("StarBonus") as Panel
	if percent <= 0:
		if pill != null:
			_plate.remove_child(pill)
			pill.queue_free()
		return
	if pill == null:
		pill = HomeUi.patch(_plate, Rect2(0, 26, 66, 21), Color("ffc02e"), 10)
		pill.name = "StarBonus"
		_pic(pill, load(MissionBalloon.DIR + "star.png") as Texture2D, Rect2(4, 2, 17, 17), "Star")
		HomeUi.text(pill, "", Rect2(20, 0, 44, 21), 13, INK, INK, 0, "Text")
	pill.position.x = 46.0 + HomeText.width_of(_total.text, 20)
	(pill.get_node("Text") as Label).text = "+%d%%" % percent


func _dress_action(data: Dictionary) -> void:
	var button := str(data.get("button", ""))
	_act.visible = button != ""
	_act.name = button if button != "" else "PlateAction"
	_act_run = data.get("run", Callable())
	if button == "":
		return
	if data.has("reason"):
		_act.set_meta("reason", str(data.reason))
	elif _act.has_meta("reason"):
		_act.remove_meta("reason")
	var kind := str(data.get("kind", "claim"))
	_act_art.texture = load(HomeUi.DIR + {"claim": "mission_claim", "go": "mission_go", "off": "step_go_locked"}[kind] + ".png") as Texture2D
	var side := 60 if kind != "off" else 48
	for edge: String in ["left", "right"]:
		_act_art.set("patch_margin_" + edge, side)
	var natural := _act_art.texture.get_height()
	_act_art.scale = Vector2.ONE * (46.0 / natural)
	_act_art.size = Vector2(112.0 * natural / 46.0, natural)
	var text := str(data.get("text", ""))
	# O tema vem depois da medida: fora da árvore o rótulo ainda devolve as cores antigas.
	var plan := HomeText.fit(_act_text, text, 98, [19, 18, 17] as Array[int], 1)
	_act_text.theme = HomeUi.theme(int(plan.px), Color.WHITE, {"claim": GREEN_INK, "go": ORANGE_INK, "off": Color("6b5f50")}[kind], 5)


## Quantos estão na cesta: no meio da frente dela, entre o − e o +.
func _place_badge() -> void:
	if _badge == null:
		return
	var n := 0
	if mode == "sell":
		for id: String in _bag:
			n += int(_bag[id])
	elif mode == "buy" and _pack != "" and _kit.is_empty():
		n = _qty
	# Vender tira pela notinha; o − e o + do balcão são só de Comprar.
	var steps := mode == "buy" and n > 0 and (GameState.shop_max_qty(_pack) > 1 or _qty > 1)
	var counted := steps or (mode == "sell" and n > 0)
	_minus.visible = steps
	_plus.visible = steps
	_badge.visible = counted
	_quantity.visible = counted
	if not counted:
		return
	if steps:
		_plus.modulate.a = 1.0 if GameState.shop_max_qty(_pack) > _qty else 0.45
		_minus.modulate.a = 1.0 if _qty > 1 else 0.45
	var before := _badge_text.text
	_badge_text.text = str(n)
	var wide := maxf(34.0, HomeText.width_of(_badge_text.text, 17) + 20.0)
	_badge.size = Vector2(wide, 26)
	_badge_text.size = Vector2(wide, 25)
	_badge.pivot_offset = _badge.size / 2.0
	_badge_spot()
	if before != _badge_text.text and is_inside_tree():
		_anim.run(_badge, 200, func(p: float) -> void: _badge.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.4, 1.0], [1.0, 1.22, 1.0], p)))


func _badge_spot() -> void:
	_badge.position = Vector2(_basket.position.x + (BASKET.x - _badge.size.x) / 2.0, _basket.position.y + BASKET.y - 31.0)


# --- Notinha da venda -------------------------------------------------------------------

func _place_sale_note() -> void:
	if _sale_note == null:
		return
	_sale_note.position = Vector2(_v.x - SaleNote.WIDE - NOTE_EDGE, NOTE_TOP)
	var lines: Array[Dictionary] = []
	for id: String in _bag:
		lines.append({"id": id, "icon": item_art(id), "count": int(_bag[id]), "value": int(_bag[id]) * GameState.sale_price(id, _world())})
	_sale_note.fill(lines, _last, _y + _top.size.y - 4.0 - NOTE_TOP)


## Aparece com o primeiro produto na cesta (a cesta e a pessoa abrem espaço) e vai embora com o último.
func _dress_sale_note() -> void:
	var on := mode == "sell" and not _bag.is_empty()
	if not on:
		if _sale_note != null:
			_sale_note.leave()
			_drop_sale_note(120.0)
		return
	var fresh := _sale_note == null
	if fresh:
		_sale_note = SaleNote.new()
		_canvas.add_child(_sale_note)
		_canvas.move_child(_sale_note, _air.get_index())
		_sale_note.less.connect(func(id: String) -> void: _once(_remove.bind(id, 1)))
		_sale_note.out.connect(func(id: String) -> void: _remove(id, int(_bag.get(id, 0))))
		_sale_note.holding.connect(func(id: String, down: bool) -> void:
			_hold = {"act": _remove.bind(id, 1), "next": Time.get_ticks_msec() + 380, "n": 0} if down else {})
		_pop_balloon(0.0)
		_make_way(1.0)
	_place_sale_note()
	if fresh:
		_sale_note.enter(80.0 if _arrived else 560.0)


func _drop_sale_note(wait: float) -> void:
	_sale_note = null
	_hold = {}
	_make_way(0.0, maxf(0.0, wait - 180.0))  # vendido: a cesta só volta ao meio depois que a notinha saiu dali
	_pop_balloon(wait)


func _make_way(to: float, wait: float = 0.0) -> void:
	if not is_inside_tree() or not _arrived:
		_stand(to)
		return
	var from := _aside
	_anim.run(&"aside", 320, func(p: float) -> void: _stand(lerpf(from, to, p)), HOP, wait)


## Frase dourada na placa por um instante; depois ela volta a convidar.
func _thank(text: String) -> void:
	_thanks = text
	_thanks_id += 1
	var id := _thanks_id
	_dress_plate(true)
	if not is_inside_tree():
		return
	get_tree().create_timer(1.7).timeout.connect(func() -> void:
		if id == _thanks_id and _thanks != "" and not closing:
			_thanks = ""
			_dress_plate())


# --- Negócio fechado --------------------------------------------------------------------

func _hud() -> Hud:
	return _main.get_node_or_null("TopBar") as Hud if is_instance_valid(_main) else null


func _global(point: Vector2) -> Vector2:
	return _canvas.get_global_transform() * point


## A mão de quem vende: de lá saem e para lá vão as moedas.
func _hand() -> Vector2:
	if _shared:
		return _box.position + _box.hand()
	return _person.position + _person.size * Vector2(0.6, 0.72)


## Onde as moedas são contadas: no HUD, ou no alto da cena da caixa.
func _coins_at() -> Vector2:
	return _box.coins_target() if _shared else _hud().coins_target()


func _sell() -> void:
	if closing or _bag.is_empty():
		return
	var total := _total_value()
	var hud := _hud()
	if hud != null:
		hud.hold_coins(total)
	_quiet = true
	var error := ""
	for id: String in _bag:
		error = GameState.sell(id, int(_bag[id]), _world())
		if error != "":
			break
	_quiet = false
	_bag.clear()
	_last = ""
	if error != "":
		if hud != null: hud.release_all()
		_clear_goods()
		_say(error + ".")
		_fill()
		_dress_plate()
		return
	Haptics.success()
	if _sale_note != null:
		_sale_note.sold(_hand())
		_drop_sale_note(700.0)
	_pay(total, hud)
	_say(StageScene.fala(_scene, "sold"), 700.0)
	_thank("Vendido! +%d" % total)
	_fill()


## A cesta esvazia na mão de quem comprou, e as moedas saem de lá para o seu contador.
func _pay(total: int, hud: Hud) -> void:
	var goods := _goods
	_goods = []
	for i in goods.size():
		_send(goods[i], _hand() + Vector2(randf_range(-16, 16), randf_range(0, 18)), 430, 34.0, 0.5, i * 45.0)
	var wait := 0.3 if not Motion.reduced and is_inside_tree() else 0.0
	var show := func() -> void:
		if hud == null or not is_instance_valid(hud):
			return
		if closing or not is_inside_tree():
			hud.release_coins(total)
			if _shared:
				_box.land_coins()
			return
		_cheer(true)
		var fx := MissionFx.of(self)
		fx.hearts(3, _global(_box.position + _box.head() if _shared else _person.position + _person.size * Vector2(0.5, 0.1)), 70.0)
		fx.coins(total, _global(_hand()), _coins_at(), 1.0, hud.release_coins, _box.land_coins if _shared else hud.flash_coins)
	if wait > 0.0:
		get_tree().create_timer(wait).timeout.connect(show)
	else:
		show.call()


func _buy() -> void:
	if closing or _pack == "":
		return
	var id := _pack
	var data := GameState.shop_pack(id)
	var cost := int(data.price) * _qty
	_quiet = true
	var error := GameState.buy_shop_item(id, _qty, GameState.cart_day() if place == "cart" else -1, false)
	_quiet = false
	if error != "":
		_explain(error)
		_fill()
		_dress_plate()
		return
	Haptics.success()
	var hud := _hud()
	if hud != null and is_inside_tree():
		MissionFx.of(self).coins(cost, _coins_at(), _global(_hand()), 0.55, Callable(), _cheer.bind(true))
	_carry_home()
	_qty = 1
	if data.has("ready"):
		_pack = ""
		_kit = data
		_say(str(data.ready).trim_suffix("!") + "!")
		_dress_plate(true)
	else:
		_say(StageScene.fala(_scene, "bought"))
		var again := id in _packs() and GameState.buy_shop_item_error(id) == ""
		_pack = id if id in _packs() else ""
		if again:
			_drop_in.call_deferred(id, pack_art(id, data), false, 760.0)
		_thank("Comprou " + _inside(str(data.name).trim_suffix(" (hoje)")) + "!")
	_fill()


## O que estava na cesta pula para a sacola de papel, que vem até você.
func _carry_home() -> void:
	var goods := _goods
	_goods = []
	if Motion.reduced or not is_inside_tree():
		for good: Good in goods:
			_forget_moves(good)
			good.queue_free()
		return
	var bag := _pic(_air, art("bag.png"), Rect2(0, 0, 78, 96), "PaperBag")
	bag.pivot_offset = Vector2(39, 92)
	var spot := Vector2(_v.x / 2.0 + 100.0, _y - 22.0)
	bag.position = spot
	bag.scale = Vector2.ZERO
	_anim.run(bag, 260, func(p: float) -> void: bag.scale = Vector2.ONE * p, BACK)
	for i in goods.size():
		_send(goods[i], spot + Vector2(39, 46), 330, 46.0, 0.6, 170.0 + i * 50.0)
	var leave := 640.0 + goods.size() * 50.0
	var home := Vector2(_v.x / 2.0 - 39.0, _v.y - 40.0)
	_anim.run([bag.get_instance_id(), "go"], 520, func(p: float) -> void:
		if p <= 0.0:
			return
		bag.position = Vector2(lerpf(spot.x, home.x, p), lerpf(spot.y, home.y, p) - 90.0 * 4.0 * p * (1.0 - p))
		bag.rotation = deg_to_rad(-10.0) * sin(PI * p)
		bag.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.3, 1.0], [1.0, 1.12, 0.6], p))
		bag.modulate.a = 1.0 if p < 0.8 else (1.0 - p) * 5.0, [0.45, 0.05, 0.55, 0.95], leave, bag.queue_free)


func _deliver() -> void:
	if closing or _order == "":
		return
	var day := GameState.cart_day()
	var offer := GameState.cart_order_offer(_order)
	if not offer.is_empty():
		var id := _order
		close(true)
		OrdersUi._offer_cart_trick(id, day)  # a gorjeta do truque; depois a carroça abre de novo
		return
	var paid := int(GameState.cart_order_view(_order).coins_now)
	var hud := _hud()
	if hud != null:
		hud.hold_coins(paid)
		if _shared:
			_box.coins_held = true
	_quiet = true
	var error := GameState.fulfill_order(_order, {}, day)
	_quiet = false
	if error != "":
		if hud != null: hud.release_all()
		if _shared:
			_box.land_coins()
		_explain(error)
		return
	Haptics.success()
	_pay(paid, hud)
	_say(StageScene.fala(_scene, "done"))
	_thank("Entregue! +%d" % paid)
	_fill()


## O botão não vale agora: balança e a pessoa explica.
func _explain(reason: String) -> void:
	Haptics.error()
	_nudge(_act)
	_say(reason + ".")


## Faltam moedas: vai vender (na carroça, na banca da vovó).
func _go_sell() -> void:
	if place == "cart":
		SellUi.last_tab = "sell"
		_leave_to({"world": "farm", "place": "early_market"})
	elif _sellable().is_empty():
		_explain("Colha e venda para juntar moedas")
	else:
		set_mode("sell")


func _go_kit() -> void:
	_leave_to(_kit.get("destination", {}))


func _leave_to(target: Dictionary) -> void:
	if target.is_empty():
		return
	Haptics.tap()
	if _in_shell:
		close(true)
	Places.go(target)


# --- Vida -----------------------------------------------------------------------------

func _on_state() -> void:
	if closing or _quiet or mode == "box":
		return
	for id: String in _bag.keys():
		var have := GameState.inventory.count(id)
		if have < int(_bag[id]):
			_bag[id] = have
			_take_back(id, have)
			if have <= 0:
				_bag.erase(id)
	if _last not in _bag:
		_last = str(_bag.keys()[-1]) if not _bag.is_empty() else ""
	if mode == "buy" and _pack != "" and _pack not in _packs():
		_pack = ""
		_clear_goods()
	if mode == "orders" and _order not in GameState.cart_order_ids():
		_choose_first_order()
		_clear_goods()
		_show_goods(0.0)
	_fill()
	_dress_plate()


func _process(delta: float) -> void:
	if closing:
		return
	if _cooking:
		if CookPanel.current() == null:
			_back_from_kitchen()
		return
	if mode == "box":
		return
	if not _hold.is_empty() and Time.get_ticks_msec() >= int(_hold.next):
		_hold.n = int(_hold.n) + 1
		_hold.next = Time.get_ticks_msec() + maxi(60, 140 - int(_hold.n) * 8)
		(_hold.act as Callable).call()
	if Motion.reduced:
		return
	_clock += delta
	if not _anim.busy(&"cheer"):
		_person.scale.x = 1.0
	_person.scale.y = 1.0 + 0.009 * sin(_clock * 2.1)
	_person.rotation = 0.008 * sin(_clock * 0.9)


## O guia precisa apontar um cartão: se ele está em outra página, vai até ela.
func show_card(node_name: String) -> void:
	if node_name.begins_with(_pager.prefix):
		_pager.show_id(node_name.trim_prefix(_pager.prefix))
