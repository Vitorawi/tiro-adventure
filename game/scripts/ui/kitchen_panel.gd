class_name KitchenPanel
extends CookPanel
## A cozinha do fogão em tela cheia (docs/plans/cozinha/COZINHA_NOVA.md): a mesma cozinha do Cozinhar junto. No alto o varal
## com quem está pedindo comida (`KitchenOrders`), no meio o Tiro atrás da panela e as panelinhas da fila dos lados, embaixo a
## faixa do prato com UMA ação clara e a caixa de cartões em páginas; na barra, Cozinhar · Inventar · Livro · Sair.
##
## Cozinhar: tocar num prato joga os ingredientes na panela; o que falta vira sombra com "?" e o botão vira "Ir".
## Inventar: tocar (ou puxar) um ingrediente joga ele na panela; os tipos que podem sair acendem.
## Só mostra e chama o `GameState` (`cook_many`, `cook_known_dish`, `cook_invented`, `collect`): nenhuma regra nova. O que é
## dado (entradas, fila, Cozinhar junto) vem do `CookPanel`, que continua sendo o painel das estações de fazer coisas.
##
## Tudo é desenhado numa tela de 360 de largura (`_canvas`) ampliada para o aparelho, acima da barra de abas e sem o HUD.
## Nós para teste: `Order_<id>`, `Pan_<0..3>` (meta `state`), `Dish_<id>`, `InvCell_<item>`, `Cat_<tipo>`/`InvType_<tipo>`,
## `Pot`, `DetailName`, `DetailTime`, `QueueButton`/`TogetherButton` (Inventar: `InvQueueButton`/`InvCookButton`),
## `DishesHalf`, `InventHalf`, `BookTab`, `CloseButton`, `NewDish` (a revelação do prato inventado).

const WIDE := 360.0
const MIN_TALL := 720.0
const KDIR := "res://assets/sprites/ui/kitchen/"
const V3 := "res://assets/sprites/ui/cook_together/v3/"
const BROWN := Color("5a2c12")
const SOFT := Color("8a4f24")
const RED := Color("c23b22")
const CREAM := Color("fff3dc")
const WOOD := Color("6a3214")
const RISE := [0.25, 1.14, 0.45, 1.0]
const AWAY := [0.5, 0.0, 0.8, 0.6]
const COLORS: Array[String] = ["r", "b", "g", "y"]
const FEW := 3  # até tantos pratos: uma fileira só, sem tipos nem páginas
const TYPE_ORDER: Array[String] = ["papinha", "petisco", "sopinha", "biscoito", "mingau"]

var goal := ""  # id do pedido escolhido no varal
var orders: Array[Dictionary] = []
var picks: Array[String] = []  # ingredientes na panela (Inventar)
var type_id := ""

var _type_kept := false
var _few := false
var _v := Vector2(WIDE, 780)
var _edge := 210.0  # beirada da mesa
var _plate_y := 370.0
var _box_y := 420.0
var _bar_y := 704.0
var _busy := false
var _arrived := false
var _dirty := false
var _cached: Array[Dictionary] = []
var _ranks: Dictionary = {}
var _ranks_key := ""
var _seats: Array[String] = ["", "", "", ""]
var _pot_key := ""
var _plate_key := ""
var _rail_wait := 0
var _last_idea := ""
var _run := 0

var _anim := HomeAnim.new()
var _canvas := Control.new()
var _place := Control.new()
var _bg: TextureRect
var _shade := TextureRect.new()
var _chef: CookChef
var _chef_hit := Control.new()
var _stove := Control.new()
var _pans: Array[KitchenPan] = []
var _pot := KitchenPot.new()
var _pot_hit := Control.new()
var _rail := KitchenRail.new()
var _say_box: Balloon
var _box := Control.new()
var _wood: TextureRect
var _chips := Control.new()
var _chip_nodes: Dictionary = {}
var _chips_key := ""
var _pager := KitchenPager.new()
var _empty_text: Label
var _plate := Control.new()
var _plate_art: Panel
var _name: Label
var _sub := Control.new()
var _main_button: Button
var _side_button: Button
var _bar_box := Control.new()
var _bar_art: TextureRect
var _tabs: Dictionary = {}
var _fx := KitchenFx.new()
var _ghost: TextureRect


## Balão de fala do Tiro: uma frase curta que some sozinha.
class Balloon:
	extends Control
	var label: Label

	func _init() -> void:
		name = "Speech"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		label = HomeUi.text(self, "", Rect2(), 16, BROWN, BROWN, 0, "SpeechText")
		modulate.a = 0.0

	func _draw() -> void:
		var tail := PackedVector2Array([Vector2(2, size.y * 0.42), Vector2(-9, size.y * 0.72), Vector2(6, size.y * 0.78)])
		draw_style_box(SeedBox._pill(Color8(255, 250, 240), 15, WOOD, 3), Rect2(Vector2.ZERO, size))
		draw_colored_polygon(tail, Color8(255, 250, 240))
		draw_polyline(tail, WOOD, 2.6, true)


# --- Abrir e fechar -----------------------------------------------------------------------

func _build(focus: String) -> void:
	_focus = focus
	_blocked_main = _find_main()
	_host = room.get_tree().root.find_child("WorldsScreen", true, false) as Control
	var shell: Node = _blocked_main if _blocked_main is Control else (_host if _host != null else room.get_parent())
	ActionTray.close_current(true)
	SeedBox.close_current(true)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents = true
	z_as_relative = false
	z_index = 7  # acima da barra de abas, abaixo das folhas e dos avisos
	invent_mode = false
	category = "all"
	_make()
	shell.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _blocked_main != null:
		_blocked_main.call("set_row2_blocker", "cook_panel", true)
		if _blocked_main.has_method("set_tabs_down"):
			_blocked_main.call("set_tabs_down", true)
		_world_bar = _blocked_main.find_child("WorldBar", true, false) as CanvasItem
	_hold_hud(true)
	if _world_bar != null:
		_world_bar_was = _world_bar.visible
		_world_bar.visible = false
	resized.connect(_apply_layout)
	Events.state_changed.connect(_on_state_changed)
	Events.world_requested.connect(_on_leave)
	Events.screen_requested.connect(_on_screen)
	_read()
	_open_focus(focus)
	_apply_layout()
	_refresh_everything(false)
	_arrive()


func _on_leave(_world: String, _place_id: String) -> void:
	close(true)


func _on_screen(_screen: StringName) -> void:
	close(true)


## A cozinha fica embaixo das folhas (comprar uma boca do fogão, "Como fazer"): fechar a folha volta para ela.
func _on_sheet(_title: String, _content: Control) -> void:
	pass


func close(immediate: bool = false) -> void:
	if closing:
		return
	closing = true
	_run += 1
	if _current == self:
		_current = null
	_release_shell(immediate)
	if immediate or Motion.reduced or not is_inside_tree():
		if get_parent() != null:
			get_parent().remove_child(self)
		queue_free()
		return
	name = "KitchenClosing"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mute(self)
	_anim.run(&"bar", 220, func(p: float) -> void: _bar_box.position.y = _bar_y + 120.0 * p, AWAY)
	_anim.run(&"box", 260, func(p: float) -> void:
		_box.position.y = _box_y + (_v.y - _box_y + 40.0) * p
		_plate.position.y = _plate_y + (_v.y - _box_y + 40.0) * p, AWAY)
	_anim.run(&"rail", 220, func(p: float) -> void: _rail.position.y = -130.0 * p, AWAY)
	_anim.run(&"leave", 240, func(p: float) -> void: modulate.a = 1.0 - p, HomeAnim.EASE_IN, 90.0, queue_free)


func _mute(node: Node) -> void:
	for child: Node in node.get_children():
		if child is Control:
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_mute(child)


func _release_shell(immediate: bool) -> void:
	for pair: Array in [[Events.state_changed, _on_state_changed], [Events.world_requested, _on_leave], [Events.screen_requested, _on_screen]]:
		if (pair[0] as Signal).is_connected(pair[1]):
			(pair[0] as Signal).disconnect(pair[1])
	if CookTogether.current() == null:
		_pause_screens(false)
		CookChef.release()
	if is_instance_valid(_blocked_main):
		_blocked_main.call("set_row2_blocker", "cook_panel", false)
		if _blocked_main.has_method("set_tabs_down"):
			_blocked_main.call("set_tabs_down", false, immediate)
	_hold_hud(false)
	if is_instance_valid(_world_bar) and _world_bar_was:
		_world_bar.visible = true
	_world_bar = null


func _exit_tree() -> void:
	if not closing:
		closing = true
		_release_shell(true)
	if _current == self:
		_current = null


## A cozinha cobre a tela toda: o mundo de trás não desenha nem anda enquanto ela está aberta.
func _pause_screens(on: bool) -> void:
	var screens := _blocked_main.get_node_or_null("Layout/Screens") as Control if is_instance_valid(_blocked_main) else null
	if screens != null and screens.visible == on:
		screens.visible = not on
		screens.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_ESCAPE and visible:
		get_viewport().set_input_as_handled()
		close()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not closing and visible and is_inside_tree():
		close()


## "Ir" de uma missão, do Livro ou de um amigo: `recipe:<id>`, `dish:<tipo>:<ingredientes>`, `invent`, `invent:<tipo>:<ingredientes>`
## ou `together:<...>` (abre o Cozinhar junto direto). Sem foco, o primeiro pedido que dá para atender já vem escolhido.
func _open_focus(focus: String) -> void:
	var want := focus.trim_prefix("together:")
	if Database.recipes.has(want):
		want = "recipe:" + want
	if want.begins_with("invent") and GameState.invent_open():
		invent_mode = true
		var key := want.trim_prefix("invent").trim_prefix(":")
		if key != "":
			for order: Dictionary in orders:
				if str(order.focus) == want:
					goal = str(order.id)
			_fill_from_key(key)
		return
	if want.begins_with("recipe:"):
		selected = want.trim_prefix("recipe:")
	elif want.begins_with("dish:"):
		selected = _entry_of_key(want.trim_prefix("dish:"))
	if _entry(selected).is_empty():
		var list := _dishes()
		selected = str(list[0].id) if not list.is_empty() else ""
	goal = _goal_for(_entry(selected))
	if focus.begins_with("together:") and selected != "":
		_together_selected.call_deferred()


## Cartão do prato `tipo:ingredientes`: o do motor ou a receita fixa equivalente.
func _entry_of_key(key: String) -> String:
	for entry: Dictionary in _entries():
		if str(KitchenOrders.dish_of(str(entry.output)).get("key", "")) == DishRules.key_of(key.get_slice(":", 0), key.get_slice(":", 1).split("+")):
			return str(entry.id)
	return ""


# --- Montagem ----------------------------------------------------------------------------

func _pic(host: Control, path: String, box: Rect2, node_name: String) -> TextureRect:
	return SeedBox.pic(host, load(path) as Texture2D, box, node_name)


func _group(node: Control, host: Node, node_name: String) -> Control:
	node.name = node_name
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(node)
	return node


func _button(host: Control, node_name: String, box: Rect2, action: Callable) -> Button:
	var button := BagUi.plain_button(action)
	button.name = node_name
	button.custom_minimum_size = Vector2.ZERO
	button.position = box.position
	button.size = box.size
	button.pivot_offset = box.size / 2.0
	host.add_child(button)
	button.button_down.connect(func() -> void: _anim.to(button, ^"scale", Vector2.ONE * 0.93, 70))
	button.button_up.connect(func() -> void: _anim.to(button, ^"scale", Vector2.ONE, 180, [0.3, 1.7, 0.5, 1.0]))
	return button


func _make() -> void:
	add_child(_anim)
	_group(_canvas, self, "Canvas")
	_group(_place, _canvas, "Place")
	_bg = _pic(_place, V3 + "kitchen.png", Rect2(), "Backdrop")
	_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_chef = CookChef.new()
	_chef.name = "Chef"
	_canvas.add_child(_chef)
	_group(_chef_hit, _canvas, "ChefHit")
	_chef_hit.mouse_filter = Control.MOUSE_FILTER_STOP
	UiKit.on_tap(_chef_hit, func() -> void:
		_chef.react(["laugh", "shy", "wave"].pick_random())
		_say(["Au au!", "Cheirinho bom!", "Tô com fome!"].pick_random()))
	_group(_stove, _canvas, "Stove")
	for i in 4:
		var pan := KitchenPan.new()
		pan.name = "Pan_%d" % i
		pan.color_key = COLORS[i]
		pan.pressed.connect(_tap_pan.bind(i))
		_stove.add_child(pan)
		_pans.append(pan)
	for i in [2, 3]:  # as de trás ficam por baixo
		_stove.move_child(_pans[i], 0)
	_pot.name = "Pot"
	_canvas.add_child(_pot)
	_group(_pot_hit, _canvas, "PotHit")
	_pot_hit.mouse_filter = Control.MOUSE_FILTER_STOP
	_pot_hit.gui_input.connect(_on_pot_input)
	_group(_rail, _canvas, "Orders")
	_rail.picked.connect(pick_order)
	_shade.name = "Shade"
	_shade.texture = _fade()
	_shade.stretch_mode = TextureRect.STRETCH_SCALE
	_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_shade)
	_say_box = Balloon.new()
	_canvas.add_child(_say_box)
	_make_box()
	_make_plate()
	_make_bar()
	_fx.name = "Air"
	_canvas.add_child(_fx)
	_ghost = SeedBox.pic(_canvas, null, Rect2(0, 0, 64, 60), "Ghost")
	_ghost.visible = false


## Escurece a mesa atrás da caixa, para os cartões saltarem.
static func _fade() -> Texture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.31, 0.13, 0.03, 0.0))
	gradient.set_color(1, Color(0.31, 0.13, 0.03, 0.42))
	var result := GradientTexture2D.new()
	result.gradient = gradient
	result.fill_to = Vector2(0, 1)
	result.width = 4
	result.height = 64
	return result


func _make_box() -> void:
	_group(_box, _canvas, "Box")
	_wood = SeedBox.pic(_box, SeedBox.art("box2"), Rect2(), "Wood")
	_wood.stretch_mode = TextureRect.STRETCH_SCALE
	_group(_chips, _box, "Types")
	_pager.name = "Cards"
	_pager.maker = func() -> PageCard: return KitchenCard.new(Vector2(75, 100) if invent_mode else PageCard.SIZE)
	_pager.tapped.connect(_on_card)
	_pager.can_lift = func(id: String) -> bool: return invent_mode and not _busy and left_of(_ingredient_of(id)) > 0
	_pager.lifted.connect(_on_lift)
	_pager.lift_moved.connect(_on_lift)
	_pager.lift_ended.connect(_on_drop)
	_box.add_child(_pager)
	_empty_text = HomeUi.text(_box, "", Rect2(), 16, CREAM, BROWN, 4, "ListEmpty")


func _make_plate() -> void:
	_group(_plate, _canvas, "Plate")
	_plate_art = HomeUi.patch(_plate, Rect2(0, 0, 344, 58), Color.WHITE, 20)
	_plate_art.name = "Art"
	_name = HomeUi.text(_plate, "", Rect2(), 16, BROWN, BROWN, 0, "DetailName")
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_group(_sub, _plate, "DetailTime")
	_side_button = _button(_plate, "TogetherButton", Rect2(273, 4, 67, 50), func() -> void: _side_run.call())
	_main_button = _button(_plate, "QueueButton", Rect2(169, 4, 102, 50), func() -> void: _main_run.call())
	for button: Button in [_side_button, _main_button]:
		var art := NinePatchRect.new()
		art.name = "Art"
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(art)
		SeedBox.pic(button, QuestArt.icon("heart") if button == _side_button else null, Rect2(23, 5, 21, 19), "Heart")
		HomeUi.text(button, "", Rect2(), 18, Color.WHITE, Color("2f6a08"), 5, "Text")


var _main_run := func() -> void: pass
var _side_run := func() -> void: pass


func _make_bar() -> void:
	_group(_bar_box, _canvas, "KitchenTabs")
	_bar_art = SeedBox.pic(_bar_box, HomeUi.tex("tabbar"), Rect2(), "Board")
	_bar_art.stretch_mode = TextureRect.STRETCH_SCALE
	_make_tabs()


func _tab_list() -> Array[Dictionary]:
	var list: Array[Dictionary] = [{"id": "cook", "node": "DishesHalf", "text": "Cozinhar", "icon": KDIR + "tab_cook.png"}]
	if GameState.invent_open():
		list.append({"id": "invent", "node": "InventHalf", "text": "Inventar", "icon": KDIR + "tab_invent.png"})
	if GameState.recipe_book_open():
		list.append({"id": "book", "node": "BookTab", "text": "Livro", "icon": "res://assets/sprites/ui/missions/book.png"})
	list.append({"id": "out", "node": "CloseButton", "text": "Sair", "icon": KDIR + "tab_out.png"})
	return list


func _make_tabs() -> void:
	for id: String in _tabs:
		var old := _tabs[id].button as Control
		_bar_box.remove_child(old)
		old.queue_free()
	_tabs.clear()
	for data: Dictionary in _tab_list():
		var button := _button(_bar_box, str(data.node), Rect2(0, 0, 86, 74), _on_tab.bind(str(data.id)))
		var off := _pic(button, "res://assets/sprites/ui/recipe_book/rb_tab.png", Rect2(16, 0, 54, 54), "Disc")
		var on := _pic(button, "res://assets/sprites/ui/recipe_book/rb_tab_on.png", Rect2(9.5, -5.5, 67, 66), "DiscOn")
		var icon := _pic(button, str(data.icon), Rect2(23, 7, 40, 38), "Icon")
		icon.pivot_offset = Vector2(20, 19)
		HomeUi.text(button, str(data.text), Rect2(-6, 53, 98, 18), 14, CREAM, Color("2c0f02"), 5, "Text")
		_tabs[str(data.id)] = {"button": button, "on": on, "off": off, "icon": icon}
	_mark_tabs()


func _mark_tabs() -> void:
	for id: String in _tabs:
		var chosen := id == ("invent" if invent_mode else "cook")
		(_tabs[id].on as Control).visible = chosen
		(_tabs[id].off as Control).visible = not chosen
		(_tabs[id].button as Button).set_meta("selected", chosen)


# --- Medidas ------------------------------------------------------------------------------

func _apply_layout() -> void:
	if closing or _bg == null or size.x < 1.0 or size.y < 1.0:
		return
	var zoom := minf(size.x / WIDE, size.y / MIN_TALL)
	_v = size / zoom
	_canvas.scale = Vector2.ONE * zoom
	_canvas.size = _v
	var cx := _v.x / 2.0
	var tabs := 0.0 if _few else 56.0
	var rows := 1 if _few else 2
	var cards := rows * 107.0 + CardPager.TOP
	var tail := 14.0 if _few else 26.0
	var box_h := 9.0 + tabs + cards + tail
	_bar_y = _v.y - 78.0
	_box_y = _bar_y - box_h
	_plate_y = _box_y - 53.0
	_edge = clampf(_plate_y - (168.0 if _plate_y > 400.0 else 118.0), 170.0, 300.0)
	var free := _plate_y - _edge
	_place.size = _v
	var tall := _bg.texture.get_height() / float(_bg.texture.get_width())
	var wide := maxf(_v.x, _v.y / tall)
	_bg.size = Vector2(wide, wide * tall)
	_bg.position = Vector2((_v.x - wide) / 2.0, _edge - 334.0 * wide / WIDE)
	_shade.position = Vector2(0, _plate_y - 60.0)
	_shade.size = Vector2(_v.x, 120)
	_chef.size = clampf(146.0 + (_edge - 172.0) * 0.5, 146.0, 190.0)
	_chef.position = Vector2(cx, _edge + 10.0)
	_chef_hit.position = Vector2(cx - _chef.size * 0.3, _edge - _chef.size * 0.86)
	_chef_hit.size = Vector2(_chef.size * 0.6, _chef.size * 0.8)
	var pot_w := clampf(150.0 + (free - 118.0) * 0.7, 150.0, 190.0)
	_pot.size = Vector2(pot_w, pot_w * KitchenPot.RATIO)
	_pot.position = Vector2(cx - pot_w / 2.0, _plate_y - _pot.size.y + 4.0)
	_pot_hit.position = _pot.position + Vector2(18, 0)
	_pot_hit.size = _pot.size - Vector2(36, 6)
	for i in 4:
		var foot := Vector2(45.0 if i % 2 == 0 else _v.x - 45.0, _plate_y - (4.0 if i < 2 else 93.0))
		_pans[i].scale = Vector2.ONE * (1.0 if i < 2 else 0.86)
		_pans[i].position = foot - _pans[i].pivot_offset
	_rail.size = Vector2(_v.x, 98)
	_rail.queue_redraw()
	_place_box(box_h, tabs)
	_plate.size = Vector2(344, 58)
	_plate.position = Vector2(cx - 172.0, _plate_y)
	_plate.pivot_offset = _plate.size / 2.0
	_bar_box.position = Vector2(0, _bar_y)
	_bar_art.size = Vector2(_v.x, 112)
	var count := _tabs.size()
	var gap := minf(104.0, (_v.x - 8.0) / count)
	var i := 0
	for id: String in _tabs:
		(_tabs[id].button as Control).position = Vector2(cx + (i - (count - 1) / 2.0) * gap - 43.0, 5)
		i += 1
	_fx.size = _v
	_place_say()


func _place_box(box_h: float, tabs: float) -> void:
	_box.position = Vector2(_v.x / 2.0 - 178.0, _box_y)
	_box.size = Vector2(356, box_h + 14.0)
	_wood.texture = SeedBox.art("box1" if _few else "box2")
	_wood.size = _box.size
	_chips.position = Vector2(8, 13)
	_chips.size = Vector2(340, 52)
	_chips.visible = not _few
	_pager.rows = 1 if _few else 2
	_pager.cols = 4 if invent_mode else 3
	_pager.card_size = Vector2(75, 100) if invent_mode else PageCard.SIZE
	_pager.prefix = "InvCell_" if invent_mode else "Dish_"
	_pager.position = Vector2(9, 8.0 + tabs)
	_pager.size = Vector2(338, CardPager.TOP + _pager.rows * 107.0 + 4.0)
	_pager.dots_y = _pager.size.y - 21.0
	_pager.layout()
	_empty_text.position = Vector2(20, 9.0 + tabs)
	_empty_text.size = Vector2(316, _pager.size.y)


# --- Chegada ------------------------------------------------------------------------------

func _arrive() -> void:
	if Motion.reduced:
		_arrived = true
		_pause_screens(true)
		return
	var down := _v.y - _plate_y + 60.0
	_anim.run(&"arrive", 520, func(_p: float) -> void: pass, HomeAnim.LINEAR, 0.0, func() -> void:
		_arrived = true
		_pause_screens(true))
	_anim.run(&"place", 300, func(p: float) -> void:
		modulate.a = minf(1.0, p * 1.5)
		_place.pivot_offset = Vector2(_v.x / 2.0, _edge)
		_place.scale = Vector2.ONE * lerpf(1.12, 1.0, p), [0.2, 0.8, 0.3, 1.0])
	_anim.run(&"box", 420, func(p: float) -> void: _box.position.y = _box_y + down * (1.0 - p), RISE)
	_anim.run(&"plate", 420, func(p: float) -> void: _plate.position.y = _plate_y + down * (1.0 - p), RISE, 60.0)
	_anim.run(&"bar", 400, func(p: float) -> void: _bar_box.position.y = _bar_y + 130.0 * (1.0 - p), RISE, 90.0)
	_chef.enter()
	_pager.enter(0.2)


# --- Dados --------------------------------------------------------------------------------

func _entries() -> Array[Dictionary]:
	if _cached.is_empty():
		_cached = super()
	return _cached


func _read() -> void:
	_cached.clear()
	orders = KitchenOrders.list()


func order_of(id: String) -> Dictionary:
	for order: Dictionary in orders:
		if str(order.id) == id:
			return order
	return {}


## Pedido que ainda precisa deste prato (o escolhido no varal primeiro).
func _wanted_by(entry: Dictionary) -> Dictionary:
	if entry.is_empty():
		return {}
	var chosen := order_of(goal)
	if not chosen.is_empty() and _needs(chosen) and KitchenOrders.serves(chosen, str(entry.output)):
		return chosen
	for order: Dictionary in orders:
		if _specific(order) and _needs(order) and KitchenOrders.serves(order, str(entry.output)):
			return order
	return {}


## "Qualquer prato com 2 estrelas" e "pratos diferentes" serviriam a quase todos os cartões: não ganham rostinho.
func _specific(order: Dictionary) -> bool:
	return not (order.food as Dictionary).is_empty() and not order.food.has("fresh")


func _needs(order: Dictionary) -> bool:
	return int(order.have) + KitchenOrders.cooking(order) < int(order.need)


func _goal_for(entry: Dictionary) -> String:
	return str(_wanted_by(entry).get("id", ""))


func _can(entry: Dictionary) -> bool:
	return str(entry.error) == "" or str(entry.error) == "Fila cheia"


## Pratos da caixa: os pedidos na frente, depois os que dá para fazer agora. A ordem fica parada enquanto a pessoa mexe
## (só muda ao abrir ou trocar de tipo). Receita trancada só aparece se alguém está pedindo ou se veio de um "Ir".
func _dishes() -> Array[Dictionary]:
	var key := category
	if key != _ranks_key:
		_ranks_key = key
		_ranks.clear()
	var result: Array[Dictionary] = []
	var index := 0
	for entry: Dictionary in _entries():
		index += 1
		var id := str(entry.id)
		var asked := not _wanted_by(entry).is_empty()
		if bool(entry.locked) and not asked and id != selected:
			continue
		if category != "all" and (str(entry.type) if str(entry.type) != "" else "other") != category:
			continue
		if not _ranks.has(id):
			_ranks[id] = (0 if asked else 1000) + (0 if _missing_items(entry).is_empty() else 500) + (300 if bool(entry.locked) else 0) + index
		result.append(entry)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(_ranks[str(a.id)]) < int(_ranks[str(b.id)]))
	return result


## Itens que faltam para o prato, um por unidade (os que mais faltam primeiro).
func _missing_items(entry: Dictionary) -> Array[String]:
	var result: Array[String] = []
	var inputs: Dictionary = entry.get("inputs", {})
	for item: String in inputs:
		for i in maxi(0, int(inputs[item]) - GameState.inventory.count(item)):
			result.append(item)
	return result


## Quantos desse prato já estão guardados (qualquer número de estrelas).
func _owned(entry: Dictionary) -> int:
	var output := str(entry.output)
	var key := str(KitchenOrders.dish_of(output).get("key", ""))
	var total := 0
	for item: String in GameState.inventory.counts:
		if item == output or (key != "" and str(KitchenOrders.dish_of(item).get("key", "")) == key):
			total += GameState.inventory.count(item)
	return total


# --- Atualização --------------------------------------------------------------------------

func _on_state_changed() -> void:
	_dirty = true


## Aplica já o que mudou (os testes chamam depois de uma ação).
func flush() -> void:
	_dirty = false
	_read()
	if goal != "" and (order_of(goal).is_empty() or not _needs(order_of(goal))):
		goal = ""
	_refresh_everything(true)


func _refresh_everything(animate: bool) -> void:
	if _tabs.size() != _tab_list().size():
		_make_tabs()
		_apply_layout()
	_refresh_slots()
	_refresh_rail(animate)
	_refresh_cards()
	_refresh_pot()
	_refresh_plate(animate)


func _refresh_rail(animate: bool) -> void:
	if _rail_wait > 0:
		return  # um prato ainda está voando até o bilhete
	var hot := {}
	for order: Dictionary in orders:
		if KitchenOrders.cooking(order) > 0:
			hot[str(order.id)] = true
	_rail.fill(orders, goal, hot, animate)


func _process(delta: float) -> void:
	if closing:
		return
	var game := CookTogether.current()
	if visible != (game == null):
		visible = game == null
		_dirty = _dirty or visible
	if game != null:
		return
	if not is_instance_valid(room) or not GameState.has_upgrade("stove") or _selector_open():
		close(true)
		return
	if _arrived:
		_pause_screens(true)
	_chef.advance(delta)
	if _dirty and not _busy:
		flush()
	_tick += delta
	if _tick < TICK:
		return
	_tick = 0.0
	for pan: KitchenPan in _pans:
		if pan.state() == "busy" and pan.remaining() <= 0.0:
			var at := pan.food_point()
			_refresh_slots()
			_refresh_rail(true)
			_refresh_plate(true)
			_fx.sparks(at, 8, 30.0)
			break
	if randf() < 0.32:
		_steam()


func _steam() -> void:
	if not _pot.bites.is_empty() and not _busy and _pot.bites.any(func(bite: KitchenPot.Bite) -> bool: return not bite.missing and not bite.hidden):
		_fx.puff(_pot.position + _pot.soup_point() + Vector2(randf_range(-30, 30), -14), randf_range(18, 28), -24.0)
	for pan: KitchenPan in _pans:
		if pan.visible and pan.state() == "busy" and randf() < 0.5:
			_fx.puff(pan.food_point() + Vector2(randf_range(-6, 6), -4), 16.0, -22.0)


# --- Panelinhas ---------------------------------------------------------------------------

## Cada lote fica na boca em que começou, mesmo quando a fila anda.
func _refresh_slots() -> void:
	var states := _slot_states()
	var batches := {}
	var total := 0
	var locked := {}
	for info: Dictionary in states:
		if info.has("output"):
			batches["%s|%.1f" % [info.output, info.ready_at]] = info
		if str(info.state) != "locked":
			total += 1
		elif locked.is_empty():
			locked = info
	for i in 4:
		if not batches.has(_seats[i]):
			_seats[i] = ""
	for key: String in batches:
		if key not in _seats:
			var seat := _seats.find("")
			if seat >= 0:
				_seats[seat] = key
	for i in 4:
		var pan := _pans[i]
		var next := i == total and not locked.is_empty() and _upgrade_open(str(locked.upgrade))
		pan.visible = i < total or next
		if next:
			pan.dress({"state": "locked", "upgrade": locked.upgrade, "price": int(Database.progression.upgrades[locked.upgrade].get("cost", 0))})
		elif i < total:
			pan.dress(batches[_seats[i]] if _seats[i] != "" else {"state": "free"})


## A próxima boca só aparece quando já dá para comprar (nada de cadeado que não se pode abrir).
func _upgrade_open(id: String) -> bool:
	return GameState.requirement_error(Database.progression.upgrades[id].get("requirements", {})) == ""


func _tap_pan(index: int) -> void:
	if _busy:
		return
	var pan := _pans[index]
	match pan.state():
		"locked":
			pan.hop()
			_open_upgrade(str(pan.info.upgrade))
		"busy":
			pan.hop()
			_say("Faltam " + TimeText.short(ceili(pan.remaining())))
		"queued":
			pan.hop()
			_say("Espera a vez!")
		"ready":
			_collect()


## Recolhe tudo o que está pronto: cada prato voa até quem pediu, ou para a caixa.
func _collect() -> void:
	var done: Array[Dictionary] = []
	for pan: KitchenPan in _pans:
		if pan.visible and pan.state() == "ready":
			var target := ""
			for order: Dictionary in orders:
				if str(order.done) != "" and _specific(order) and int(order.have) < int(order.need) and KitchenOrders.serves(order, str(pan.info.output), true):
					target = str(order.id)
					break
			done.append({"item": str(pan.info.output), "from": pan.food_point(), "order": target})
	var got := GameState.collect("stove")
	if got.is_empty():
		_chef.react("oops")
		return  # sem espaço: o aviso do jogo já diz onde
	Haptics.success()
	_read()
	var run := _run
	for i in done.size():
		var info := done[i]
		if not got.has(info.item):
			continue
		var icon := KitchenOrders.item_icon(str(info.item))
		_fx.puff(info.from, 30.0, -40.0)
		if str(info.order) != "":
			_rail_wait += 1
			_fx.toss(icon, info.from, _rail.dish_point(str(info.order)), {"px": 52.0, "turn": 0.0, "end": 0.8, "up": 30.0, "ms": 430.0, "delay": i * 0.08}, func() -> void:
				_rail_wait -= 1
				if run == _run:
					_refresh_rail(true)
					_fx.sparks(_rail.dish_point(str(info.order)), 8, 30.0))
		else:
			_fx.toss(icon, info.from, Vector2(_v.x / 2.0, _box_y + 50.0), {"px": 52.0, "turn": 0.0, "end": 0.7, "up": 44.0, "ms": 400.0, "delay": i * 0.08})
	var asked := done.any(func(info: Dictionary) -> bool: return str(info.order) != "")
	_chef.react("happy" if asked else "sniff_1")
	_say("Prontinho!" if asked else "Guardei na Mochila!")
	flush()


# --- Varal --------------------------------------------------------------------------------

## Tocou num bilhete: pronto = leva; cozinhando = mostra onde; senão escolhe o prato certo (ou abre o Inventar com o que ele pede).
func pick_order(id: String) -> void:
	if _busy:
		return
	var order := order_of(id)
	if order.is_empty():
		return
	Haptics.tap()
	if KitchenOrders.ready(order):
		Places.go(order.go)
		close(true)
		return
	if not _needs(order):
		for pan: KitchenPan in _pans:
			if pan.visible and pan.info.has("output") and KitchenOrders.serves(order, str(pan.info.output), true):
				pan.hop()
		_say("Já está no fogo!")
		return
	goal = id
	var found: Array[Dictionary] = []
	for entry: Dictionary in _entries():
		if not bool(entry.locked) and KitchenOrders.serves(order, str(entry.output)):
			found.append(entry)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var short_a := _missing_items(a).size()
		var short_b := _missing_items(b).size()
		return short_a < short_b if short_a != short_b else (a.inputs as Dictionary).size() < (b.inputs as Dictionary).size())
	var recipe := str(order.focus).trim_prefix("recipe:") if str(order.focus).begins_with("recipe:") else ""
	if not found.is_empty() or (recipe != "" and not _entry(recipe).is_empty()):
		var target := str(found[0].id) if not found.is_empty() else recipe
		_go_tab(false, true)
		if category != "all":
			category = "all"
		_select(target, _rail.dish_point(id))
		_pager.show_id(target)
		_say("Assim ganha estrelas!" if int(order.stars) > 1 else _for_whom(order))
		_chef.react("point")
	elif GameState.invent_open():
		_go_tab(true, true)
		picks.clear()
		type_id = str(order.type)
		_pot.empty()
		_chef.react("point")
		_say(_for_whom(order))
		if str(order.focus).begins_with("invent:"):
			_fill_from_key(str(order.focus).trim_prefix("invent:"), _rail.dish_point(id))
		elif str(order.ingredient) != "":
			for ingredient: String in _pantry():
				if _asked_ingredient(order, ingredient) and left_of(ingredient) > 0:
					put(ingredient, _rail.dish_point(id))
					break
		_refresh_cards()
		_refresh_plate(true)
	else:
		goal = ""
		_say("Ainda vou aprender!")
	_refresh_rail(false)


func _for_whom(order: Dictionary) -> String:
	var who := KitchenOrders.who_name(str(order.who))
	if str(order.done) == "give" or who == "Tiro":
		return "É para mim!"
	return "Para %s!" % who


# --- Caixa: cartões -----------------------------------------------------------------------

func _refresh_cards() -> void:
	_refresh_chips()
	var list: Array[Dictionary] = []
	if invent_mode:
		var hint := _hints()
		for ingredient: String in _pantry():
			var item := DishRules.main_item(ingredient)
			var count := left_of(ingredient)
			list.append({"id": item, "icon": ingredient_art(item), "name": str(DishRules.ingredient(ingredient).name), "count": count, "faded": count <= 0,
				"want": ingredient in hint.want, "good": count > 0 and ingredient in hint.good, "tint": _tint_of([ingredient])})
	else:
		for entry: Dictionary in _dishes():
			var missing: Array = []
			for item: String in _missing_items(entry):
				if missing.size() < 2:
					missing.append(ingredient_art(item))
			var asked := _wanted_by(entry)
			list.append({"id": str(entry.id), "icon": KitchenOrders.item_icon(str(entry.output)), "name": str(entry.name), "stars": int(entry.stars),
				"faded": not missing.is_empty() or bool(entry.locked), "missing": missing, "selected": str(entry.id) == selected,
				"face": KitchenOrders.face(str(asked.who)) if not asked.is_empty() else null, "tint": _tint_of(KitchenOrders.dish_of(str(entry.output)).get("ingredients", []))})
	_pager.fill(list, _pager_key != _list_key_now())
	_pager_key = _list_key_now()
	_empty_text.text = "Nenhum prato aqui ainda" if list.is_empty() else ""


var _pager_key := ""


func _list_key_now() -> String:
	return "invent" if invent_mode else "cook:" + category


func _tint_of(ingredients: Array) -> Color:
	var known := ingredients.filter(func(id: String) -> bool: return Database.dish_art.get("ingredients", {}).has(id))
	return DishArt.mix_color("papinha", known).lightened(0.25) if not known.is_empty() else PageCard.TINT


## Desenho grande do ingrediente: o da horta, o das Missões, o do prato montado ou o ícone do jogo.
static var _arts: Dictionary = {}


static func ingredient_art(item: String) -> Texture2D:
	if _arts.has(item):
		return _arts[item]
	var result: Texture2D = null
	var garden := "res://assets/sprites/ui/horta/v_%s.png" % item
	if ResourceLoader.exists(garden):
		result = load(garden) as Texture2D
	else:
		result = QuestArt.item(item)
		var ingredient := DishRules.ingredient_of_item(item)
		if (result == null or result.get_width() <= 64) and ingredient != "":
			var piece := DishArt.piece("ing_%s_dry" % ingredient)
			if piece != null:
				var copy := piece.duplicate() as Image
				copy.generate_mipmaps()
				result = ImageTexture.create_from_image(copy)
	_arts[item] = result
	return result


func _ingredient_of(item: String) -> String:
	return DishRules.ingredient_of_item(item)


func _on_card(id: String) -> void:
	if _busy:
		return
	Haptics.tap()
	var card := _pager.card(id)
	if invent_mode:
		put(_ingredient_of(id))
		return
	if id == selected:
		card.squash()
		_pot.squash(0.8)
		return
	card.squash()
	_select(id, _card_point(id))


func _card_point(id: String) -> Vector2:
	var card := _pager.card(id)
	if card == null:
		return Vector2(_v.x / 2.0, _box_y + 60.0)
	return _box.position + _pager.position + card.position + Vector2(-_pager.page * _pager.step(), 0) + card.area / 2.0


## Escolhe um prato: os ingredientes voam do cartão para a panela.
func _select(id: String, from: Vector2 = Vector2.INF) -> void:
	selected = id
	var entry := _entry(id)
	var chosen := order_of(goal)
	if chosen.is_empty() or not KitchenOrders.serves(chosen, str(entry.get("output", ""))):
		goal = _goal_for(entry)
		_refresh_rail(false)
	_refresh_cards()
	_refresh_pot(from)
	_refresh_plate(true)
	if entry.is_empty():
		return
	if not _missing_items(entry).is_empty():
		_chef.react("shy")
	else:
		_chef.react("lick" if int(entry.stars) >= 3 else ["happy", "wave", "lick"].pick_random())


# --- Caixa: tipos --------------------------------------------------------------------------

func _types() -> Array[String]:
	var result: Array[String] = []
	for id: String in TYPE_ORDER:
		if GameState.dish_type_open(id):
			result.append(id)
	return result


func _refresh_chips() -> void:
	var ids: Array[String] = []
	if not invent_mode:
		ids.append("all")
	ids.append_array(_types())
	if not invent_mode and _entries().any(func(entry: Dictionary) -> bool: return str(entry.type) == "" and not bool(entry.locked)):
		ids.append("other")
	var key := "%s|%s" % [invent_mode, ids]
	if key != _chips_key:
		_chips_key = key
		for old: Node in _chips.get_children():
			_chips.remove_child(old)
			old.queue_free()
		_chip_nodes.clear()
		var wide := minf(76.0, 336.0 / ids.size())
		for i in ids.size():
			var id := ids[i]
			var text := "Todos" if id == "all" else ("Outros" if id == "other" else str(DishRules.type_def(id).name))
			var icon: Texture2D = load(KDIR + "basket.png") if id == "all" else (KitchenOrders.item_icon("treat_box") if id == "other" else CookV2.bowl_texture(id))
			var chip := KitchenChip.new(("InvType_" if invent_mode else "Cat_") + id, text, icon, wide, _on_chip.bind(id))
			chip.position = Vector2(170.0 - wide * ids.size() / 2.0 + i * wide, 0)
			_chips.add_child(chip)
			_chip_nodes[id] = chip
	for id: String in _chip_nodes:
		var chip: KitchenChip = _chip_nodes[id]
		if not invent_mode:
			chip.dress(id == category, "")
			continue
		var mark := ""
		if not picks.is_empty():
			match judge(id, picks):
				"now": mark = "old" if _known(id, picks) else "new"
				"no": mark = "dark"
		if chip.dress(id == type_id and mark != "dark", mark):
			Haptics.tap()


func _on_chip(id: String) -> void:
	if _busy:
		return
	Haptics.tap()
	if not invent_mode:
		if category == id:
			return
		category = id
		_refresh_cards()
		_pager.enter()
		var list := _dishes()
		if not list.is_empty() and not list.any(func(entry: Dictionary) -> bool: return str(entry.id) == selected):
			_select(str(list[0].id))
		return
	if judge(id, picks) == "no":
		Motion.shake(_chip_nodes[id])
		var most := DishRules.max_count(id, GameState.content_day())
		_say("%s leva só %d" % [str(DishRules.type_def(id).name), most] if picks.size() > most else "Assim não dá!")
		_chef.react("oops")
		return
	type_id = id
	_type_kept = true
	_refresh_chips()
	_refresh_plate(true)
	Events.week_tutorial_changed.emit()


# --- Inventar ------------------------------------------------------------------------------

## Ingredientes que a pessoa já conhece; os que ela tem na frente (ordem parada enquanto mexe).
func _pantry() -> Array[String]:
	if _pantry_order.is_empty():
		var have: Array[String] = []
		var none: Array[String] = []
		for id: String in DishRules.available(GameState.content_day()):
			(have if stock_of(id) > 0 else none).append(id)
		_pantry_order.append_array(have)
		_pantry_order.append_array(none)
	return _pantry_order


var _pantry_order: Array[String] = []


func stock_of(ingredient: String) -> int:
	var total := 0
	for item: Variant in DishRules.ingredient(ingredient).get("items", []):
		total += GameState.inventory.count(str(item))
	return total


func left_of(ingredient: String) -> int:
	return stock_of(ingredient) - picks.count(ingredient)


## Lugares da panela: o máximo que algum tipo aberto aceita.
func space() -> int:
	var most := 1
	for id: String in _types():
		most = maxi(most, DishRules.max_count(id, GameState.content_day()))
	return mini(3, most)


## O que estes ingredientes viram nesse tipo: "now" (já dá), "soon" (falta pôr mais) ou "no".
static func judge(type: String, list: Array) -> String:
	if list.is_empty():
		return "soon"
	var def := DishRules.type_def(type)
	var most := DishRules.max_count(type, GameState.content_day())
	if list.size() > most:
		return "no"
	for ingredient: String in list:
		if not (def.get("allow", []) as Array).any(func(rule: Dictionary) -> bool: return DishRules._matches(rule, ingredient)):
			return "no"
		var limit := int(DishRules.ingredient(ingredient).get("max_per_dish", 0))
		if limit > 0 and list.count(ingredient) > limit:
			return "no"
	var short := 0
	for need: Dictionary in def.get("need", []):
		short += maxi(0, int(need.get("min", 1)) - list.filter(func(id: String) -> bool: return DishRules._matches(need, id)).size())
	var least := int(def.get("min", 1))
	if list.size() >= least and short == 0:
		return "now"
	return "soon" if list.size() + maxi(short, least - list.size()) <= most else "no"


## O que ainda falta para o tipo sair: [quantos, categoria ("" = qualquer)].
static func lack(type: String, list: Array) -> Array:
	var def := DishRules.type_def(type)
	for need: Dictionary in def.get("need", []):
		var short := int(need.get("min", 1)) - list.filter(func(id: String) -> bool: return DishRules._matches(need, id)).size()
		if short > 0:
			return [short, str(need.get("category", ""))]
	return [maxi(0, int(def.get("min", 1)) - list.size()), ""]


## Já inventado (ou receita fixa já feita com os mesmos ingredientes).
func _known(type: String, list: Array) -> bool:
	if GameState.dish_known(type, list):
		return true
	var recipe := GameState.dish_recipe_match(type, GameState.dish_inputs(list))
	return recipe != "" and GameState.recipe_stars(recipe) > 0


func _goal_types() -> Array[String]:
	var order := order_of(goal)
	if order.is_empty():
		return []
	if str(order.type) != "":
		return [str(order.type)]
	var result: Array[String] = []
	if order.food.has("group") or order.food.has("fresh") or order.food.has("taste"):
		for id: String in _types():
			if DishRules.is_meal(id): result.append(id)
	return result


## O tipo que a panela mostra: o que o pedido quer, o que a pessoa tocou, um prato novo, um já conhecido ou o que falta pouco.
func _best_type() -> String:
	for id: String in _goal_types():
		if judge(id, picks) != "no": return id
	if _type_kept and type_id != "" and judge(type_id, picks) != "no":
		return type_id
	_type_kept = false
	var now: Array[String] = []
	for id: String in _types():
		if judge(id, picks) == "now": now.append(id)
	for id: String in now:
		if not _known(id, picks): return id
	if not now.is_empty():
		return now[0]
	for id: String in _types():
		if judge(id, picks) == "soon": return id
	return ""


func _asked_ingredient(order: Dictionary, ingredient: String) -> bool:
	var key := str(order.get("ingredient", ""))
	if key == "":
		return false
	return DishRules.matches_key(ingredient, key) if not DishRules.ingredient(key).is_empty() else str(DishRules.ingredient(ingredient).get("category", "")) == key


## Dourado = serve ao pedido; estrelinha = forma dupla com o que já está na panela.
func _hints() -> Dictionary:
	var result := {"want": [], "good": []}
	var order := order_of(goal)
	if not order.is_empty() and picks.size() < space():
		var rest: Array = []
		if order.food.has("dish"):
			rest = (DishRules.parse_key(str(order.food.dish)).get("ingredients", []) as Array).duplicate()
			for id: String in picks: rest.erase(id)
		var has_key := str(order.ingredient) == "" or picks.any(func(id: String) -> bool: return _asked_ingredient(order, id))
		for ingredient: String in _pantry():
			if order.food.has("dish"):
				if ingredient in rest: result.want.append(ingredient)
			elif left_of(ingredient) <= 0:
				continue
			elif not has_key:
				if _asked_ingredient(order, ingredient): result.want.append(ingredient)
			else:
				var more: Array = picks + [ingredient]
				for type: String in _goal_types():
					var need := str(lack(type, picks)[1])
					if judge(type, picks) != "now" and judge(type, more) != "no" and (need == "" or str(DishRules.ingredient(ingredient).category) == need):
						result.want.append(ingredient)
						break
	if not picks.is_empty() and picks.size() < space():
		var before := DishRules.duples_of(picks).size()
		for ingredient: String in _pantry():
			if ingredient in picks or left_of(ingredient) <= 0:
				continue
			var more: Array = picks + [ingredient]
			if DishRules.duples_of(more).size() > before and _types().any(func(type: String) -> bool: return judge(type, more) != "no"):
				result.good.append(ingredient)
	return result


## Joga um ingrediente na panela.
func put(ingredient: String, from: Vector2 = Vector2.INF) -> void:
	if _busy or ingredient == "":
		return
	var item := DishRules.main_item(ingredient)
	var card := _pager.card(item)
	if left_of(ingredient) <= 0:
		if card != null: card.wiggle()
		if stock_of(ingredient) > 0:
			_say("Acabou!")
		else:
			_offer(item)
		return
	if picks.size() >= space():
		_pot.shake()
		_chef.react("oops")
		_say("Tá cheia!")
		return
	var limit := int(DishRules.ingredient(ingredient).get("max_per_dish", 0))
	if limit > 0 and picks.count(ingredient) >= limit:
		if card != null: card.wiggle()
		_say("Só %s %s por prato" % ["um" if limit == 1 else str(limit), str(DishRules.ingredient(ingredient).name).to_lower()])
		return
	_want_item = ""
	var pairs := DishRules.duples_of(picks).size()
	picks.append(ingredient)
	var bite := _pot.add(ingredient, ingredient_art(item), false, true)
	type_id = _best_type()
	if card != null: card.squash()
	_refresh_cards()
	_refresh_plate(true)
	var run := _run
	_fx.toss(ingredient_art(item), from if from != Vector2.INF else _card_point(item), _pot.position + _pot.bite_point(bite), {}, func() -> void:
		if run != _run or bite not in _pot.bites:
			return
		_pot.land(bite)
		Haptics.tap()
		var at := _pot.position + _pot.bite_point(bite)
		_fx.splash(at, _pot.color(), 8)
		_fx.ring(at + Vector2(0, 8))
		var found := DishRules.duples_of(picks)
		if found.size() > pairs:
			_fx.sparks(_pot.position + _pot.soup_point(), 12, 62.0)
			_chef.react("laugh")
			_say(str(found.back().name) + "!")
		elif type_id == "":
			_chef.react("oops")
			_say("Eca!")
		else:
			_chef.react(["happy", "wave", "lick"].pick_random()))


func take_out(bite: KitchenPot.Bite) -> void:
	var index := _pot.bites.find(bite)
	if _busy or index < 0 or index >= picks.size():
		return
	var at := _pot.position + _pot.bite_point(bite)
	picks.remove_at(index)
	_pot.take(bite)
	type_id = _best_type()
	_fx.splash(at, _pot.color(), 5)
	_fx.toss(bite.image, at, _card_point(DishRules.main_item(bite.id)) - Vector2(0, 14), {"ms": 330.0, "end": 0.9})
	Haptics.tap()
	_refresh_cards()
	_refresh_plate(true)


func _on_pot_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT or not button.pressed or _busy:
		return
	_pot_hit.accept_event()
	var at := button.position + _pot_hit.position - _pot.position
	var bite := _pot.bite_at(at) if invent_mode else null
	if bite != null:
		take_out(bite)
		return
	_pot.squash(1.0)
	_fx.ring(_pot.position + _pot.soup_point(), 30.0)
	if invent_mode and picks.is_empty():
		_say("Jogue aqui dentro!")


func _on_lift(id: String, point: Vector2) -> void:
	var at := _canvas.get_global_transform().affine_inverse() * point
	_ghost.visible = true
	_ghost.texture = ingredient_art(id)
	_ghost.position = at - Vector2(32, 62)
	var over := at.y < _box_y
	if over and not _pot.glow:
		_pot.squash(0.5)
	_pot.glow = over
	_chef.watch = at


func _on_drop(id: String, point: Vector2) -> void:
	var at := _canvas.get_global_transform().affine_inverse() * point
	_ghost.visible = false
	_pot.glow = false
	_chef.watch = Vector2.INF
	if at.y < _box_y:
		put(_ingredient_of(id), at - Vector2(0, 32))


## O pedido (ou o Livro) já diz a combinação: o que a pessoa tem entra na panela, o resto fica dourado na caixa.
func _fill_from_key(key: String, from: Vector2 = Vector2.INF) -> void:
	var info := DishRules.parse_key(key)
	if info.is_empty():
		return
	picks.clear()
	type_id = str(info.type)
	_type_kept = true
	var lacking := ""
	for ingredient: String in info.ingredients:
		if left_of(ingredient) <= 0:
			lacking = ingredient if lacking == "" else lacking
			continue
		picks.append(ingredient)
	_pot.empty()
	_pot.set_holes(space())
	var run := _run
	for i in picks.size():
		var item := DishRules.main_item(picks[i])
		var bite := _pot.add(picks[i], ingredient_art(item), false, from != Vector2.INF)
		if from == Vector2.INF:
			continue
		_fx.toss(ingredient_art(item), from, _pot.position + _pot.bite_point(bite), {"delay": i * 0.1}, func() -> void:
			if run == _run and bite in _pot.bites:
				_pot.land(bite)
				_fx.splash(_pot.position + _pot.bite_point(bite), _pot.color(), 6))
	_pot._tint()
	_want_item = DishRules.main_item(lacking) if lacking != "" else ""


var _want_item := ""  # ingrediente que falta para a combinação pedida (o botão vira "Ir")


## O Tiro joga uma combinação nova na panela (do que a pessoa tem; se há pedido, uma que sirva para ele).
func idea() -> void:
	if _busy:
		return
	var own: Array = _pantry().filter(func(id: String) -> bool: return left_of(id) > 0)
	var order := order_of(goal)
	var found: Array = []
	for round_index in 3:
		own.shuffle()
		var some: Array = own.slice(0, 9)
		if not order.is_empty() and str(order.ingredient) != "":
			for id: String in own:
				if _asked_ingredient(order, id) and id not in some: some.append(id)
		var lists: Array = []
		for a in some.size():
			for b in range(a + 1, some.size()):
				lists.append([some[a], some[b]])
				for c in range(b + 1, some.size()):
					lists.append([some[a], some[b], some[c]])
		for list: Array in lists:
			for type: String in _types():
				if judge(type, list) != "now" or _known(type, list):
					continue
				if not order.is_empty():
					var allowed := _goal_types()
					if not allowed.is_empty() and type not in allowed: continue
					if str(order.ingredient) != "" and not list.any(func(id: String) -> bool: return _asked_ingredient(order, id)): continue
				var key := DishRules.key_of(type, list)
				found.append([(6.0 if not DishRules.named(type, list).is_empty() else 0.0) + DishRules.duples_of(list).size() * 3.0 + randf() * 4.0 + list.size() - (20.0 if key == _last_idea else 0.0), type, list])
		if not found.is_empty():
			break
	if found.is_empty():
		_chef.react("shy")
		_say("Preciso de mais coisas!")
		return
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var chosen: Array = found[randi() % mini(5, found.size())]
	_last_idea = DishRules.key_of(chosen[1], chosen[2])
	type_id = chosen[1]
	_type_kept = true
	_chef.react("party")
	_say("Já sei!")
	var run := _run
	for i in (chosen[2] as Array).size():
		var ingredient: String = chosen[2][i]
		get_tree().create_timer(0.0 if Motion.reduced else 0.26 + i * 0.23).timeout.connect(func() -> void:
			if run == _run and not closing and invent_mode:
				put(ingredient, _chef.position - Vector2(0, 40)))


# --- Panela dos pratos ---------------------------------------------------------------------

## Mostra na panela como o prato escolhido é feito: o que tem boia, o que falta é sombra com "?".
func _refresh_pot(from: Vector2 = Vector2.INF) -> void:
	if invent_mode:
		_pot.set_holes(space())
		_pot_key = ""
		return
	_pot.set_holes(0)
	var entry := _entry(selected)
	var units: Array[Dictionary] = []
	var inputs: Dictionary = entry.get("inputs", {})
	for item: String in inputs:
		for i in int(inputs[item]):
			units.append({"item": item, "missing": i >= GameState.inventory.count(item)})
	if units.size() > 3:  # muita coisa: um de cada
		var seen: Array[Dictionary] = []
		for unit: Dictionary in units:
			var old := seen.filter(func(other: Dictionary) -> bool: return other.item == unit.item)
			if old.is_empty(): seen.append(unit)
			else: old[0].missing = bool(old[0].missing) or bool(unit.missing)
		units = seen.slice(0, 3)
	var key := selected + str(units)
	if key == _pot_key and from == Vector2.INF:
		return
	_pot_key = key
	_pot.empty()
	var run := _run
	for i in units.size():
		var item := str(units[i].item)
		var ingredient := DishRules.ingredient_of_item(item)
		var art := ingredient_art(item)
		var flying := from != Vector2.INF and not bool(units[i].missing) and not Motion.reduced
		var bite := _pot.add(ingredient if ingredient != "" else item, art, bool(units[i].missing), flying)
		if flying:
			_fx.toss(art, from + Vector2((i - 1) * 12.0, 0), _pot.position + _spot_of(bite, units.size()), {"delay": i * 0.07, "start": 0.7}, func() -> void:
				if run != _run or bite not in _pot.bites:
					return
				_pot.land(bite)
				var at := _pot.position + _pot.bite_point(bite)
				_fx.splash(at, _pot.color(), 7)
				_fx.ring(at + Vector2(0, 8)))
	_pot._tint()


func _spot_of(bite: KitchenPot.Bite, count: int) -> Vector2:
	return _pot._spot(bite.index, count) - Vector2(0, 6)


# --- Faixa do prato ------------------------------------------------------------------------

## {name, sub, icon, poor, stars, have, gold, main: {text, kind, run}, side: {...}}; `main`/`side` ausentes somem.
func _plate_view() -> Dictionary:
	return _invent_view() if invent_mode else _dish_view()


func _dish_view() -> Dictionary:
	var entry := _entry(selected)
	if entry.is_empty():
		return {"name": "Escolha um prato", "sub": "Toque num cartão"}
	var view := {"name": str(entry.name), "gold": not _wanted_by(entry).is_empty()}
	if bool(entry.locked):
		view.merge({"sub": GameState.content_error("recipe", selected, Database.recipes[selected]), "poor": true,
			"main": {"text": "Ver", "kind": "go", "run": func() -> void: TaskHelp.open("recipe", selected)}})
		return view
	var missing := _missing_items(entry)
	if not missing.is_empty():
		var item := missing[0]
		var count := missing.count(item)
		view.merge({"sub": "Falta %d %s%s" % [count, Database.item_name(item).to_lower(), " e mais" if missing.size() > count else ""], "poor": true, "icon": ingredient_art(item),
			"main": {"text": "Ir", "kind": "go", "run": fetch.bind(item)}})
		return view
	var error := str(entry.error)
	var full := error == "Fila cheia"
	view.merge({"sub": "Fogão cheio" if full else (error if error != "" else TimeText.short(int(entry.seconds))), "poor": error != "", "icon": null if error != "" else SeedBox.art("clock"),
		"have": _owned(entry) if error == "" else 0})
	var kind := "off" if error != "" else "claim"
	if together_first():
		view["main"] = {"text": "Junto", "kind": "go", "run": _together_selected, "heart": true, "node": "TogetherButton"}
	else:
		view["main"] = {"text": "Cozinhar", "kind": kind, "run": cook}
		view["side"] = {"kind": "off" if error != "" else "go", "run": _together_selected if error == "" else cook}
	return view


func _invent_view() -> Dictionary:
	var order := order_of(goal)
	if _want_item != "":
		return {"name": str(order.get("text", "")), "gold": true, "sub": "Falta " + Database.item_name(_want_item).to_lower(), "poor": true, "icon": ingredient_art(_want_item),
			"main": {"text": "Ir", "kind": "go", "run": fetch.bind(_want_item)}}
	if picks.is_empty():
		return {"name": str(order.text) if not order.is_empty() else "O que vai na panela?", "gold": not order.is_empty(), "sub": "Toque nos ingredientes",
			"main": {"text": "Ideia!", "kind": "go", "run": idea}}
	var full := GameState.station("stove").queue.size() >= GameState.station_slots("stove")
	var view := {"gold": not order.is_empty()}
	if type_id == "":
		view.merge({"name": "Gororoba", "sub": "Só enche a barriga"})
	elif judge(type_id, picks) == "soon":
		var need := lack(type_id, picks)
		var words := {"legume": ["legume", "legumes"], "grao": ["grão", "grãos"], "fruta": ["fruta", "frutas"], "": ["ingrediente", "ingredientes"]}
		var pair: Array = words.get(str(need[1]), words[""])
		return {"name": str(DishRules.type_def(type_id).name) + "...", "gold": not order.is_empty(), "sub": "Ponha mais %d %s" % [need[0], pair[1 if int(need[0]) > 1 else 0]]}
	else:
		var type_name := str(DishRules.type_def(type_id).name)
		if _known(type_id, picks):
			var info := GameState.dish_preview(type_id, _picked_items())
			view.merge({"name": str(info.name), "sub": "Você já faz", "stars": int(info.stars)})
		else:
			view.merge({"name": "%s %s!" % [type_name, "nova" if type_name.ends_with("a") else "novo"],
				"sub": str(Database.dishes.tastes.get(DishRules.taste(picks), "")), "icon": CookV2.tex("mystery_bowl")})
	if full:
		view.merge({"sub": "Fogão cheio", "poor": true, "icon": null}, true)
		view.erase("stars")
	view["main"] = {"text": "Cozinhar", "kind": "off" if full else "claim", "run": cook}
	if type_id != "":
		view["side"] = {"kind": "off" if full else "go", "run": _together_invented if not full else cook}
	return view


## Os itens da mochila que pagam a panela, um por ingrediente.
func _picked_items() -> Array:
	return GameState._expand_picks(GameState.dish_inputs(picks))


func _refresh_plate(animate: bool = false) -> void:
	var view := _plate_view()
	var key := str([view.get("name"), view.get("sub"), view.get("have"), view.get("stars"), (view.get("main", {}) as Dictionary).get("text"), (view.get("main", {}) as Dictionary).get("kind"), view.has("side"), view.get("gold")])
	_main_run = (view.get("main", {}) as Dictionary).get("run", func() -> void: pass)
	_side_run = (view.get("side", {}) as Dictionary).get("run", func() -> void: pass)
	if key == _plate_key:
		return
	_plate_key = key
	var gold := bool(view.get("gold", false))
	_plate.set_meta("gold", gold)
	var paper := SeedBox._pill(Color("ffe796") if gold else Color("fff6e4"), 20, WOOD, 3)
	paper.shadow_color = Color(0.27, 0.11, 0.02, 0.3)
	paper.shadow_size = 5
	paper.shadow_offset = Vector2(0, 3)
	_plate_art.add_theme_stylebox_override("panel", paper)
	var main: Dictionary = view.get("main", {})
	var side: Dictionary = view.get("side", {})
	_main_button.visible = not main.is_empty()
	_side_button.visible = not side.is_empty()
	var wide := 156.0 if not side.is_empty() else (216.0 if not main.is_empty() else 316.0)
	_main_button.name = "PlateMain"  # os nomes trocam de dono: libera antes
	_side_button.name = "PlateSide"
	if not main.is_empty():
		var box := Rect2(169, 4, 102, 50) if not side.is_empty() else Rect2(236, 4, 104, 50)
		_main_button.name = str(main.get("node", "InvQueueButton" if invent_mode else "QueueButton"))
		_dress_button(_main_button, box, str(main.text), str(main.kind), bool(main.get("heart", false)))
	if not side.is_empty():
		_side_button.name = "InvCookButton" if invent_mode else "TogetherButton"
		_dress_button(_side_button, Rect2(273, 4, 67, 50), "Junto", str(side.kind), true)
	var plan := HomeText.fit(_name, str(view.name), wide, [17, 16, 15, 14, 13, 12] as Array[int], 2)
	var tall := HomeText.height_of(int(plan.lines), int(plan.px))
	var top := (55.0 - tall - 16.0) / 2.0
	_name.position = Vector2(15, top)
	_name.size = Vector2(wide, tall)
	_dress_sub(view, Vector2(15, top + tall), wide)
	if animate and not Motion.reduced:
		_anim.run(&"plate_text", 160, func(p: float) -> void:
			_name.modulate.a = lerpf(0.2, 1.0, p)
			_sub.modulate.a = lerpf(0.2, 1.0, p))


## Linha de baixo da faixa: estrelas ou ícone, o texto e "tem N".
func _dress_sub(view: Dictionary, at: Vector2, wide: float) -> void:
	for old: Node in _sub.get_children():
		_sub.remove_child(old)
		old.queue_free()
	_sub.position = at
	_sub.size = Vector2(wide, 17)
	var x := 0.0
	if view.has("stars"):
		for i in 3:
			SeedBox.pic(_sub, KitchenCard.star(i < int(view.stars)), Rect2(x, 2, 13, 13), "Star_%d" % i)
			x += 14.0
		x += 3.0
	var icon: Texture2D = view.get("icon")
	var poor := bool(view.get("poor", false))
	if icon != null and not poor:
		SeedBox.pic(_sub, icon, Rect2(x, 1, 16, 16), "Icon")
		x += 19.0
	var have := int(view.get("have", 0))
	var tag := "tem %d" % have if have > 0 else ""
	var tag_w := HomeText.width_of(tag, 12) + 14.0 if tag != "" else 0.0
	var room_w := wide - x - (tag_w + 5.0 if tag != "" else 0.0) - (21.0 if icon != null and poor else 0.0)
	var text := HomeUi.text(_sub, "", Rect2(x, -1, room_w, 18), 14, RED if poor else SOFT, BROWN, 0, "Text")
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var fit := HomeText.fit(text, str(view.get("sub", "")), room_w, [14, 13, 12] as Array[int], 1)
	x += minf(room_w, float(fit.width)) + 4.0
	if icon != null and poor:
		var pic := SeedBox.pic(_sub, icon, Rect2(x, -2, 20, 20), "Icon")
		pic.texture_filter = UiKit.filter_for(icon)
	if tag != "":
		var pill := HomeUi.patch(_sub, Rect2(x + 1.0, 0, tag_w, 17), Color("f0d7a8"), 8)
		pill.name = "Have"
		HomeUi.text(pill, tag, Rect2(0, 0, tag_w, 17), 12, BROWN, BROWN, 0, "Text")


func _dress_button(button: Button, box: Rect2, text: String, kind: String, heart: bool) -> void:
	button.position = box.position
	button.size = box.size
	button.pivot_offset = box.size / 2.0
	button.set_meta("locked", kind == "off")
	button.set_meta("caption", text)
	var art := button.get_node("Art") as NinePatchRect
	art.texture = load(HomeUi.DIR + {"claim": "mission_claim", "go": "mission_go", "off": "step_go_locked"}[kind] + ".png") as Texture2D
	var natural := art.texture.get_height()
	for edge: String in ["left", "right"]:
		art.set("patch_margin_" + edge, 60 if kind != "off" else 48)
	art.scale = Vector2.ONE * (box.size.y / natural)
	art.size = Vector2(box.size.x * natural / box.size.y, natural)
	var pic := button.get_node("Heart") as TextureRect
	pic.visible = heart
	pic.texture = QuestArt.icon("heart")
	pic.position = Vector2(box.size.x / 2.0 - 10.5, 5)
	pic.modulate = Color(1, 1, 1, 0.6) if kind == "off" else Color.WHITE
	var label := button.get_node("Text") as Label
	var plan := HomeText.fit(label, text, box.size.x - 10.0, ([14, 13] if heart else [19, 18, 17]) as Array[int], 1)
	label.theme = HomeUi.theme(int(plan.px), Color.WHITE, {"claim": Color("2f6a08"), "go": Color("8a3c02"), "off": Color("6b5f50")}[kind], 5)
	label.position = Vector2(0, 22) if heart else Vector2.ZERO
	label.size = Vector2(box.size.x, 20 if heart else box.size.y - 5.0)


# --- Cozinhar ------------------------------------------------------------------------------

## O botão verde: prato da caixa ou o que está na panela do Inventar. A tampa cai e a panelinha voa para o fogo.
func cook() -> void:
	if _busy:
		return
	if GameState.station("stove").queue.size() >= GameState.station_slots("stove"):
		_full()
		return
	var error := ""
	var fresh := false
	var gororoba := false
	var output := ""
	var ingredients: Array = []
	if invent_mode:
		if picks.is_empty():
			return
		ingredients = picks.duplicate()
		gororoba = type_id == ""
		var type := type_id if not gororoba else _gororoba_type()
		fresh = not gororoba and not _known(type, picks)
		_hold_refresh = true
		error = GameState.cook_invented(GameState.dish_inputs(picks), type)
	else:
		var entry := _entry(selected)
		if entry.is_empty():
			return
		_hold_refresh = true
		error = GameState.cook_many(selected, 1) if str(entry.kind) == "recipe" else GameState.cook_known_dish(str(entry.key))
	_hold_refresh = false
	if error != "":
		Events.toast_requested.emit(error)
		Motion.shake(_main_button)
		return
	output = Database.entry_output(GameState.station("stove").queue.back())
	Haptics.success()
	_play_cook(output, fresh, gororoba, ingredients)


var _hold_refresh := false


func _gororoba_type() -> String:
	for id: String in _types():
		if DishRules.max_count(id, GameState.content_day()) >= picks.size() and int(DishRules.type_def(id).get("min", 1)) <= picks.size():
			return id
	return "petisco"


func _full() -> void:
	_chef.react("oops")
	_say("Fogão cheio!")
	Motion.shake(_main_button)
	for pan: KitchenPan in _pans:
		if pan.visible and pan.info.has("output"):
			pan.hop()


func _wait(seconds: float) -> void:
	if seconds > 0.0 and not Motion.reduced:
		await get_tree().create_timer(seconds).timeout


func _play_cook(output: String, fresh: bool, gororoba: bool, ingredients: Array) -> void:
	_busy = true
	_run += 1
	var run := _run
	_cached.clear()
	_refresh_slots()
	var seat := -1
	for i in 4:
		if _pans[i].visible and str(_pans[i].info.get("output", "")) == output and _seats[i].ends_with("|%.1f" % float(GameState.station("stove").queue.back().ready_at)):
			seat = i
	if seat >= 0:
		_pans[seat].held = true
	_pot.empty()
	_anim.run(&"lid", 260, func(p: float) -> void: _pot.lid_drop = float(HomeAnim.keys([0.0, 0.62, 0.8, 1.0], [0.0, 1.04, 0.94, 1.0], p)), HomeAnim.EASE_IN)
	await _wait(0.17)
	if run != _run or closing: return
	var soup := _pot.position + _pot.soup_point()
	_pot.squash(1.5)
	_fx.puff(soup - Vector2(40, 0), 22.0, -30.0)
	_fx.puff(soup + Vector2(40, 0), 22.0, -30.0)
	_chef.react("oops" if gororoba else "party")
	if fresh or gororoba:
		_pot.shake()
		await _wait(0.62)
	else:
		await _wait(0.15)
	if run != _run or closing: return
	_anim.stop(&"lid")
	_pot.lid_drop = -1.0
	if fresh:
		await _reveal(output, ingredients)
		if run != _run or closing: return
	if gororoba:
		_say("Virou gororoba!")
	if seat >= 0 and not Motion.reduced:
		var pan := _pans[seat]
		_fx.toss(load(KDIR + "pan_%s.png" % COLORS[seat]), soup, pan.food_point() + Vector2(0, 6), {"px": 64.0, "start": 1.9, "end": pan.scale.x, "turn": 0.0, "up": 54.0, "ms": 400.0}, func() -> void:
			if run != _run: return
			pan.held = false
			pan.hop()
			_fx.sparks(pan.food_point() + Vector2(0, 30), 5, 20.0)
			Haptics.tap())
		await _wait(0.42)
		if run != _run or closing: return
	if seat >= 0:
		_pans[seat].held = false
	_busy = false
	if invent_mode:
		picks.clear()
		type_id = ""
		_type_kept = false
		_want_item = ""
	_pot_key = ""
	flush()


## Prato inventado agora: raios, o desenho saltando da panela, a fita e o nome. Toque (ou 2,6 s) segue.
func _reveal(output: String, ingredients: Array) -> void:
	var view := Control.new()
	view.name = "NewDish"
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.size = _v
	_canvas.add_child(view)
	_canvas.move_child(view, _fx.get_index())
	var dim := ColorRect.new()
	dim.color = Color(0.2, 0.07, 0.01, 0.62)
	dim.size = _v
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(dim)
	var special := not DishRules.named(type_id, ingredients).is_empty()
	var center := Vector2(_v.x / 2.0, maxf(180.0, _pot.position.y - 10.0))
	var rays := _pic(view, "res://assets/sprites/ui/missions/rays.png", Rect2(center - Vector2(200, 200), Vector2(400, 400)), "Rays")
	rays.pivot_offset = Vector2(200, 200)
	rays.modulate.a = 0.85
	var dish := SeedBox.pic(view, KitchenOrders.item_icon(output), Rect2(center - Vector2(82, 74), Vector2(164, 140)), "Dish")
	dish.pivot_offset = Vector2(82, 70)
	var ribbon := Control.new()
	ribbon.size = Vector2(190, 75)
	ribbon.position = center + Vector2(-95, 70)
	ribbon.pivot_offset = Vector2(95, 37)
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(ribbon)
	SeedBox.pic(ribbon, CookV2.tex("ribbon_new"), Rect2(0, 0, 190, 75), "Art")
	HomeUi.text(ribbon, "Prato especial!" if special else "Prato novo!", Rect2(0, 0, 190, 46), 21, Color.WHITE, Color("8a1f0a"), 5, "Text")
	var title := HomeUi.text(view, "", Rect2(20, center.y + 142, _v.x - 40.0, 62), 25, Color.WHITE, Color("4a2411"), 8, "NewDishName")
	HomeText.fit(title, Database.item_name(output), _v.x - 44.0, [25, 23, 21, 19] as Array[int], 2)
	title.theme = HomeUi.theme(title.theme.default_font_size, Color.WHITE, Color("4a2411"), 8)
	var words: PackedStringArray = [str(Database.dishes.tastes.get(DishRules.taste(ingredients), ""))]
	for pair: Dictionary in DishRules.duples_of(ingredients).slice(0, 1):
		words.append(str(pair.name))
	var line := HomeUi.text(view, " · ".join(words), Rect2(20, center.y + 206, _v.x - 40.0, 24), 16, Color("ffe796"), Color("4a2411"), 6, "Taste")
	_fx.sparks(Vector2(_v.x / 2.0, center.y), 18, 120.0)
	_chef.react("cheer")
	Haptics.big()
	var done := [false]
	view.gui_input.connect(func(event: InputEvent) -> void:
		var button := event as InputEventMouseButton
		if button != null and button.pressed: done[0] = true)
	if not Motion.reduced:
		var from := _pot.position + _pot.soup_point() - center
		_anim.run(&"new_dish", 560, func(p: float) -> void:
			dish.position = center - Vector2(82, 74) + from * float(HomeAnim.keys([0.0, 0.55, 1.0], [1.0, 0.0, 0.0], p)) - Vector2(0, float(HomeAnim.keys([0.0, 0.55, 0.78, 1.0], [0.0, 16.0, 0.0, 0.0], p)))
			dish.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.55, 0.78, 1.0], [0.2, 1.14, 0.96, 1.0], p))
			dim.modulate.a = minf(1.0, p * 3.0)
			rays.modulate.a = 0.85 * minf(1.0, p * 2.0))
		_anim.run(&"new_ribbon", 420, func(p: float) -> void: ribbon.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.6, 0.82, 1.0], [0.0, 1.2, 0.94, 1.0], p)), HomeAnim.EASE_OUT, 240.0)
		_anim.run(&"new_name", 240, func(p: float) -> void:
			title.modulate.a = p
			line.modulate.a = p, HomeAnim.EASE_OUT, 380.0)
	var time := 0.0
	while not closing and is_inside_tree() and time < 2.8 and not (bool(done[0]) and time > 0.45):
		await get_tree().process_frame
		time += get_process_delta_time()
		rays.rotation += 0.0 if Motion.reduced else get_process_delta_time() * 0.45
	if is_instance_valid(view):
		view.queue_free()


## "Junto" do prato escolhido: o minigame de sempre (os ingredientes só saem no fim).
func _together_selected() -> void:
	var entry := _entry(selected) if selected != "" else {}
	if entry.is_empty() or _busy:
		return
	together_entry(entry, _plate, str(_side_button.name))


## "Junto" do que está na panela do Inventar.
func _together_invented() -> void:
	if picks.is_empty() or type_id == "" or _busy:
		return
	var chosen := GameState.dish_inputs(picks)
	var type := type_id
	var error := GameState.cook_invented_error(chosen, type)
	if error != "":
		Events.toast_requested.emit(error)
		return
	var info := GameState.dish_preview(type, _picked_items())
	start_together({"name": str(info.name), "output": str(info.output), "items": _picked_items(),
		"check": func() -> String: return GameState.cook_invented_error(chosen, type),
		"cook": func(stars: int, together: bool) -> String: return GameState.cook_invented(chosen, type, stars, together),
		"on_done": func() -> void:
			if closing: return
			picks.clear()
			type_id = ""
			_type_kept = false
			_pot.empty(),
		"mastery_key": str(info.get("mastery_key", ""))})


func _shake(_node_name: String, _board: Control = null) -> void:
	Motion.shake(_main_button)


## Ingrediente que falta: vai direto para onde ele nasce (a caixa de sementes já abre nele, se for da horta).
func fetch(item: String) -> void:
	var ingredient := DishRules.ingredient_of_item(item)
	var origin: Dictionary = Database.recipe_book.ingredients.get(ingredient, {})
	if Database.crops.has(item) and GameState.content_error("crop", item, Database.crops[item]) == "":
		Places.go({"world": "farm", "place": "crop:" + item})
	elif not origin.is_empty():
		Places.go(origin.go)
	else:
		TaskHelp.open("item", item)


## Ingrediente que a pessoa não tem: o Tiro diz onde nasce e o botão da faixa leva lá.
func _offer(item: String) -> void:
	_want_item = item
	var origin: Dictionary = Database.recipe_book.ingredients.get(DishRules.ingredient_of_item(item), {})
	_say(str(origin.get("label", "Acabou!")).get_slice(" · ", 0))
	_refresh_plate(true)


# --- Abas ----------------------------------------------------------------------------------

func _on_tab(id: String) -> void:
	if _busy or closing:
		return
	Haptics.tap()
	match id:
		"out": close()
		"book": RecipeBookUi.open()
		"cook": _go_tab(false)
		"invent": _go_tab(true)


## `quiet` = veio de um pedido: quem chamou escolhe o prato.
func _go_tab(invent: bool, quiet: bool = false) -> void:
	if invent == invent_mode:
		return
	invent_mode = invent
	_run += 1
	_want_item = ""
	picks.clear()
	type_id = ""
	_type_kept = false
	_pantry_order.clear()
	_ranks.clear()
	_pot.empty()
	_pot_key = ""
	if not quiet:
		goal = ""
	_mark_tabs()
	var icon := _tabs["invent" if invent else "cook"].icon as Control
	_anim.run(icon, 300, func(p: float) -> void: icon.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.4, 1.0], [0.8, 1.18, 1.0], p)))
	_sync_few()
	_apply_layout()
	_refresh_cards()
	_pager.enter(0.02)
	if invent:
		_pot.set_holes(space())
	elif not quiet:
		var list := _dishes()
		if _entry(selected).is_empty() and not list.is_empty():
			selected = str(list[0].id)
		goal = _goal_for(_entry(selected))
	_refresh_pot(_card_point(selected) if not invent and not quiet else Vector2.INF)
	_refresh_rail(false)
	_refresh_plate(true)
	Events.week_tutorial_changed.emit()


## Aba pedida por fora (a base chama assim).
func _set_mode(on: bool) -> void:
	_go_tab(on)


func _sync_few() -> void:
	var before := _few
	_few = not invent_mode and not GameState.invent_open() and _entries().filter(func(entry: Dictionary) -> bool: return not bool(entry.locked)).size() <= FEW
	if before != _few:
		_chips_key = ""


# --- Fala do Tiro ---------------------------------------------------------------------------

func _say(text: String) -> void:
	_say_box.label.text = text
	_place_say()
	if Motion.reduced:
		_say_box.modulate.a = 1.0
		return
	_anim.run(&"say", 1700, func(p: float) -> void:
		_say_box.modulate.a = float(HomeAnim.keys([0.0, 0.06, 0.88, 1.0], [0.0, 1.0, 1.0, 0.0], p))
		_say_box.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.07, 0.11, 1.0], [0.4, 1.08, 1.0, 1.0], p)), HomeAnim.LINEAR)


func said() -> String:
	return _say_box.label.text


func _place_say() -> void:
	if _say_box.label.text == "":
		return
	var left := _v.x / 2.0 + _chef.size * 0.34
	var plan := HomeText.fit(_say_box.label, _say_box.label.text, _v.x - left - 30.0, [16, 15, 14] as Array[int], 2)
	var box := Vector2(float(plan.width) + 26.0, HomeText.height_of(int(plan.lines), int(plan.px)) + 12.0)
	_say_box.size = box
	_say_box.position = Vector2(minf(left, _v.x - 8.0 - box.x), _edge - _chef.size * 0.46 - box.y / 2.0)
	_say_box.pivot_offset = Vector2(0, box.y * 0.6)
	_say_box.label.position = Vector2(13, 5)
	_say_box.label.size = box - Vector2(26, 12)
	_say_box.queue_redraw()


# --- O que a base desenhava e aqui não existe --------------------------------------------------

func _sync_hud() -> void:
	pass


func _refresh_all() -> void:
	_refresh_everything(false)


func _refresh_list() -> void:
	_refresh_cards()


func _refresh_detail() -> void:
	_refresh_plate()
