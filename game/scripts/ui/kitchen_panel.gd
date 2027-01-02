class_name KitchenPanel
extends CookPanel
## A cozinha do fogão em tela cheia (docs/plans/cozinha/COZINHA_NOVA.md): a mesma cozinha do Cozinhar junto. No alto o varal
## com quem está pedindo comida (`KitchenOrders`); no meio o Tiro atrás da panela e, ao lado, o cartão da receita
## (`KitchenRecipe`: cada ingrediente com "tem 7" ou "falta 1" e UMA ação clara); logo abaixo a fila numerada do fogão
## (`KitchenQueue`) e a caixa de cartões em páginas; na barra, Cozinhar · Inventar · Livro · Habilidades · Sair.
##
## Cozinhar: tocar num prato joga os ingredientes na panela; o que falta vira sombra com "?" e o botão diz aonde ir.
## Inventar: tocar (ou puxar) um ingrediente joga ele na panela; os tipos que podem sair acendem.
## Só mostra e chama o `GameState` (`cook_many`, `cook_known_dish`, `cook_invented`, `collect`): nenhuma regra nova. O que é
## dado (entradas, fila, Cozinhar junto) vem do `CookPanel`, que continua sendo o painel das estações de fazer coisas.
##
## Tudo é desenhado numa tela de 360 de largura (`_canvas`) ampliada para o aparelho, acima da barra de abas e sem o HUD.
## Nós para teste: `Order_<id>`, `Slot_<i>` (meta `state`), `Dish_<id>`, `InvCell_<item>`, `Cat_<tipo>`/`InvType_<tipo>`,
## `Pot`, `DetailName`, `DetailTime`, `Ingredient_<item>` (meta `ok`), `QueueButton`/`TogetherButton` (Inventar:
## `InvQueueButton`/`InvCookButton`), `DishesHalf`, `InventHalf`, `BookTab`, `CloseButton`, `NewDish` (a revelação).

const WIDE := 360.0
const MIN_TALL := 763.0
const COOK_TALL := 780.0  # a menor tela do jogo, sem ampliar: varal, cartão da receita, fila e caixa sem nada em cima de nada
const CORNER := 82.0  # o botão Habilidades, no canto de cima à direita
const KDIR := "res://assets/sprites/ui/kitchen/"
const V3 := "res://assets/sprites/ui/cook_together/v3/"
const BROWN := Color("5a2c12")
const CREAM := Color("fff3dc")
const WOOD := Color("6a3214")
const RISE := [0.25, 1.14, 0.45, 1.0]
const AWAY := [0.5, 0.0, 0.8, 0.6]
const COLORS: Array[String] = ["r", "b", "g", "y"]
const FEW := 3  # até tantos pratos: uma fileira só, sem tipos nem páginas
const WHOM := {"merchant": "o Feirante", "bloblo": "a vovó", "lais": "a Laís", "nina": "a Nina", "guide": "o Guia", "artisan": "a Artesã"}
const TYPE_ORDER: Array[String] = ["papinha", "petisco", "sopinha", "biscoito", "mingau"]

var goal := ""  # id do pedido escolhido no varal
var orders: Array[Dictionary] = []
var picks: Array[String] = []  # ingredientes na panela (Inventar)
var type_id := ""
var from_box := false  # veio da caixa do Feirante: Sair (ou "Levar") devolve a pessoa para ela
var skills_mode := false  # a tela das habilidades no lugar dos pratos

var _type_kept := false
## O tipo que a pessoa escolheu (ou que o pedido manda): fica fixo, e a caixa só mostra o que serve para ele. "" = livre.
var chosen_type := ""
var _next_memo := {}
var _few := false
var _v := Vector2(WIDE, 780)
var _edge := 210.0  # beirada da mesa
var _queue_y := 290.0
var _base := 284.0  # pé da panela e do cartão
var _cx := 88.0  # meio do Tiro e da panela
var _box_y := 420.0
var _bar_y := 704.0
var _busy := false
var _arrived := false
var _dirty := false
var _cached: Array[Dictionary] = []
var _ranks: Dictionary = {}
var _ranks_key := ""
var _pot_key := ""
var _rail_wait := 0
var _last_idea := ""
var _run := 0

var _anim := HomeAnim.new()
var _canvas := Control.new()
var _place := Control.new()
var _bg: TextureRect
var _bg_under: TextureRect  # a mesa continua embaixo: em celular baixo o desenho acabava antes da barra
var _shade := TextureRect.new()
var _chef: CookChef
var _chef_hit := Control.new()
var _queue := KitchenQueue.new()
var _card := KitchenRecipe.new()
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
var _bar_box := Control.new()
var _bar_art: TextureRect
var _tabs: Dictionary = {}
var _hat: Button  # Habilidades, no canto de cima
var _seal: SkillsSeal
var _skills_back: Button
var _fx := KitchenFx.new()
var _ghost: TextureRect
var _skills := KitchenSkills.new()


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
		var x := clampf(size.x * 0.45, 20.0, size.x - 20.0)
		var tail := PackedVector2Array([Vector2(x - 9.0, size.y - 3.0), Vector2(x + 1.0, size.y + 9.0), Vector2(x + 9.0, size.y - 3.0)])
		draw_style_box(SeedBox._pill(Color8(255, 250, 240), 15, WOOD, 3), Rect2(Vector2.ZERO, size))
		draw_colored_polygon(tail, Color8(255, 250, 240))
		draw_polyline(tail, WOOD, 2.6, true)


## O selo "!" do botão Habilidades, com raios atrás: há uma nova que a pessoa ainda não viu. Sem nada novo, some
## (um número ali parecia aviso).
class SkillsSeal:
	extends Control
	var rays: TextureRect  # atrás do disco do botão
	var t := 0.0

	func _init() -> void:
		name = "Seal"
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_fresh(on: bool) -> void:
		visible = on
		rays.visible = on

	func _process(delta: float) -> void:
		if not Motion.reduced and is_visible_in_tree():
			t += delta
			rays.rotation = t * 0.5
			rays.scale = Vector2.ONE * (1.0 + 0.06 * sin(t * 5.0))

	func _draw() -> void:
		var at := size / 2.0
		draw_circle(at, 11.0, Color("fffdf4"), true, -1.0, true)
		draw_circle(at, 9.4, Color("e0671c"), true, -1.0, true)
		var wide := HomeText.width_of("!", 14)
		draw_string(HomeText.font(), at + Vector2(-wide / 2.0, 5.0), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("fffdf4"))


# --- Abrir e fechar -----------------------------------------------------------------------

func _build(focus: String) -> void:
	_focus = focus
	_blocked_main = _find_main()
	_host = room.get_tree().root.find_child("WorldsScreen", true, false) as Control
	var shell: Node = _blocked_main if _blocked_main is Control else (_host if _host != null else room.get_parent())
	ActionTray.close_current(true)
	if SeedBox.current() != null:
		SeedBox.current().close(true)
	PlayBox.close_current(true)
	WalkBox.close_current(true)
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
	_sync_few()
	_mark_tabs()
	_apply_layout()
	_refresh_everything(false)
	if skills_mode:
		_show_cooking(false)
		_enter_skills()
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
		_queue.position.y = _queue_y + (_v.y - _box_y + 40.0) * p, AWAY)
	_anim.run(&"card", 220, func(p: float) -> void: _card.position.x = _card_x() + 200.0 * p, AWAY)
	_anim.run(&"rail", 220, func(p: float) -> void: _rail.position.y = -130.0 * p, AWAY)
	_anim.run(&"leave", 240, func(p: float) -> void: modulate.a = 1.0 - p, HomeAnim.EASE_IN, 90.0, queue_free)


func _mute(node: Node) -> void:
	for child: Node in node.get_children():
		if child is Control:
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_mute(child)


func _release_shell(immediate: bool, leaving: bool = false) -> void:
	for pair: Array in [[Events.state_changed, _on_state_changed], [Events.world_requested, _on_leave], [Events.screen_requested, _on_screen]]:
		if (pair[0] as Signal).is_connected(pair[1]):
			(pair[0] as Signal).disconnect(pair[1])
	if CookTogether.current() == null:
		_pause_screens(false, leaving)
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
		if is_instance_valid(_blocked_main) and _blocked_main.is_queued_for_deletion():
			_blocked_main = null  # o jogo inteiro está saindo: não há casca para devolver
		_release_shell(true, true)
	if _current == self:
		_current = null
	# Só quando ela sai mesmo: soltar antes deixava um quadrado branco no lugar do Tiro enquanto a cozinha se desfaz.
	if CookTogether.current() == null and not is_instance_valid(CookPanel.current()):
		CookChef.release()
		KitchenFx.release()


## A cozinha está aberta por cima das telas (a sala some, mas ninguém saiu dela)?
static func covering() -> bool:
	return CookPanel.current() is KitchenPanel


## A tampa caiu e o prato está a caminho da fila (ou sendo mostrado, se for novo).
func cooking() -> bool:
	return _busy


## A cozinha cobre a tela toda: o mundo de trás não desenha nem anda enquanto ela está aberta.
## `later`: a cozinha está saindo da árvore, e mostrar as telas agora faria a casca criar nós no meio disso.
func _pause_screens(on: bool, later: bool = false) -> void:
	var screens := _blocked_main.get_node_or_null("Layout/Screens") as Control if is_instance_valid(_blocked_main) else null
	if screens != null and screens.visible == on:
		var mode := Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
		if later:
			screens.set_deferred("visible", not on)
			screens.set_deferred("process_mode", mode)
			return
		screens.visible = not on
		screens.process_mode = mode


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_ESCAPE and visible:
		get_viewport().set_input_as_handled()
		_back()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not closing and visible and is_inside_tree():
		_back()


## Voltar: das habilidades para os pratos; dos pratos, sai da cozinha.
func _back() -> void:
	if skills_mode and not _busy:
		go_skills(false)
	else:
		close()


## "Ir" de uma missão, do Livro ou de um amigo: `recipe:<id>`, `dish:<tipo>:<ingredientes>`, `invent`, `invent:<tipo>:<ingredientes>`
## ou `together:<...>` (abre o Cozinhar junto direto). Sem foco, o primeiro pedido que dá para atender já vem escolhido.
func _open_focus(focus: String) -> void:
	if focus == "skills":
		skills_mode = true
		focus = ""
	var want := focus.trim_prefix("together:")
	if Database.recipes.has(want):
		want = "recipe:" + want
	if want.begins_with("box:") and GameState.invent_open():  # a caixa do Feirante só abre o Inventar de sempre, no tipo certo
		from_box = true
		invent_mode = true
		if order_of(want).is_empty() or not _needs(order_of(want)):
			want = _next_box()
		goal = want
		type_id = str(order_of(want).get("type", ""))
		_type_kept = type_id != ""
		chosen_type = type_id
		return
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


## O mesmo pedido com a cozinha já aberta (o Livro devolve a pessoa para cá). "" = os pratos.
func go_focus(focus: String) -> void:
	visible = true
	if focus == "skills":
		go_skills(true)
		return
	_go_tab(focus.trim_prefix("together:").begins_with("invent"), focus != "")
	if focus != "":
		_open_focus(focus)
	_refresh_everything(true)
	if not invent_mode:
		_pager.show_id(selected, false)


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
	_bg_under = _pic(_place, V3 + "kitchen.png", Rect2(), "BackdropUnder")
	_bg_under.stretch_mode = TextureRect.STRETCH_SCALE
	_bg_under.flip_v = true
	_chef = CookChef.new()
	_chef.name = "Chef"
	_canvas.add_child(_chef)
	_group(_chef_hit, _canvas, "ChefHit")
	_chef_hit.mouse_filter = Control.MOUSE_FILTER_STOP
	UiKit.on_tap(_chef_hit, func() -> void:
		_chef.react(["laugh", "shy", "wave"].pick_random())
		_say(["Au au!", "Cheirinho bom!", "Tô com fome!"].pick_random()))
	_pot.name = "Pot"
	_canvas.add_child(_pot)
	_group(_pot_hit, _canvas, "PotHit")
	_pot_hit.mouse_filter = Control.MOUSE_FILTER_STOP
	_pot_hit.gui_input.connect(_on_pot_input)
	_group(_rail, _canvas, "Orders")
	_rail.picked.connect(pick_order)
	_rail.tip_asked.connect(ask_box_tip)
	_say_box = Balloon.new()
	_shade.name = "Shade"
	_shade.texture = _fade()
	_shade.stretch_mode = TextureRect.STRETCH_SCALE
	_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_shade)
	_make_box()
	_queue.name = "Queue"
	_queue.pressed.connect(_tap_slot)
	_canvas.add_child(_queue)
	_card.name = "Recipe"
	_card.unit_pressed.connect(_tap_unit)
	_canvas.add_child(_card)
	_canvas.add_child(_skills)
	_skills.setup(self, _anim, _fx)
	_skills.earn.connect(_on_earn)
	_skills.chosen.connect(func(id: String, got: bool) -> void:
		_chef.react("happy" if got else "lick")
		_say(["Essa eu já sei!", "Eu sei fazer!"].pick_random() if got else ["Quero aprender!", "Essa eu quero!"].pick_random()))
	_make_bar()
	_make_skills_button()
	_canvas.add_child(_say_box)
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
	_pager.maker = func() -> PageCard: return KitchenCard.new(Vector2(75, 100) if invent_mode else KitchenCard.BOX)
	_pager.tapped.connect(_on_card)
	_pager.can_lift = func(id: String) -> bool: return invent_mode and not _busy and left_of(_ingredient_of(id)) > 0
	_pager.lifted.connect(_on_lift)
	_pager.lift_moved.connect(_on_lift)
	_pager.lift_ended.connect(_on_drop)
	_box.add_child(_pager)
	_empty_text = HomeUi.text(_box, "", Rect2(), 16, CREAM, BROWN, 4, "ListEmpty")


func _make_bar() -> void:
	_group(_bar_box, _canvas, "KitchenTabs")
	_bar_art = SeedBox.pic(_bar_box, HomeUi.tex("tabbar"), Rect2(), "Board")
	_bar_art.stretch_mode = TextureRect.STRETCH_SCALE
	_make_tabs()


func _tab_list() -> Array[Dictionary]:
	return kitchen_tabs()


## Os botões da barra de baixo (o Livro de receitas usa a mesma barra).
static func kitchen_tabs() -> Array[Dictionary]:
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
		var button := _button(_bar_box, str(data.node), Rect2(0, 0, 84, 100), _on_tab.bind(str(data.id)))
		_tabs[str(data.id)] = tab_face(button, data)
	_mark_tabs()


## Um botão da barra: {button, tab (`ScreenTab`), icon}.
static func tab_face(button: Button, data: Dictionary) -> Dictionary:
	var tab := ScreenBar.tab(button, str(data.text), load(str(data.icon)) as Texture2D)
	return {"button": button, "tab": tab, "icon": tab.icon}


## Habilidades: o chapéu no canto de cima à direita. Lá dentro, a seta no canto de cima à esquerda volta aos pratos.
func _make_skills_button() -> void:
	_hat = _button(_canvas, "SkillsButton", Rect2(0, 0, CORNER, 64), _on_tab.bind("skills"))
	var rays := SeedBox.pic(_hat, load("res://assets/sprites/ui/missions/rays.png") as Texture2D, Rect2(CORNER / 2.0 - 42.0, -17, 84, 84), "Rays")
	rays.pivot_offset = Vector2(42, 42)
	rays.modulate = Color(1.0, 0.86, 0.4, 0.9)
	SeedBox.pic(_hat, CookV2.tex("chef_badge"), Rect2(CORNER / 2.0 - 24.0, 1, 48, 48), "Hat")
	var plate := HomeUi.patch(_hat, Rect2(1, 43, CORNER - 2.0, 19), Color.WHITE, 9)
	plate.name = "Plate"
	plate.add_theme_stylebox_override("panel", SeedBox._pill(Color("fff3dc"), 9, BROWN, 2))
	HomeUi.text(plate, "Habilidades", Rect2(0, 0, CORNER - 2.0, 18), 12, BROWN, BROWN, 0, "Text")
	_seal = SkillsSeal.new()
	_seal.rays = rays
	_seal.position = Vector2(CORNER / 2.0 + 10.0, 0)
	_seal.size = Vector2(22, 22)
	_hat.add_child(_seal)
	_skills_back = BackArrow.make(_canvas, "SkillsBack", go_skills.bind(false))


func _place_corner() -> void:
	_hat.visible = not skills_mode and _has_skills()
	_hat.position = Vector2(_v.x - CORNER - 4.0, 3)
	_skills_back.visible = skills_mode
	_rail.corner = CORNER + 4.0 if _has_skills() else 0.0


## A oficina usa a mesma casca, sem habilidades.
func _has_skills() -> bool:
	return skills_open()


func _mark_tabs() -> void:
	for id: String in _tabs:
		var chosen := id == ("invent" if invent_mode else "cook")
		(_tabs[id].tab as ScreenTab).set_on(chosen, true)


# --- Medidas ------------------------------------------------------------------------------

func _apply_layout() -> void:
	if closing or _bg == null or size.x < 1.0 or size.y < 1.0:
		return
	var zoom := minf(size.x / WIDE, size.y / COOK_TALL)
	_v = size / zoom
	_canvas.scale = Vector2.ONE * zoom
	_canvas.size = _v
	var cx := _v.x / 2.0
	var tabs := 0.0 if _few else 56.0
	var rows := 1 if _few else 2
	var box_h := 9.0 + tabs + rows * 107.0 + CardPager.TOP + (14.0 if _few else 22.0)
	_bar_y = _v.y - ScreenBar.tall(_v.x)
	_box_y = _bar_y - box_h
	_queue_y = _box_y - 65.0
	_base = _queue_y - 6.0
	var more := _base - 280.0  # altura que sobra além do celular menor
	_cx = cx - 92.0
	var pot_w := clampf(140.0 + more * 0.28, 136.0, 166.0)
	_pot.size = Vector2(pot_w, pot_w * KitchenPot.RATIO)
	_pot.position = Vector2(_cx - pot_w / 2.0, _base - _pot.size.y + 3.0)
	# O chapéu começa embaixo dos bilhetes do varal: o Tiro só cresce até onde não encosta neles.
	var room := _pot.position.y + 9.0 - (KitchenRail.FLOOR + 1.0)
	_chef.size = minf(clampf(124.0 + more * 0.45, 120.0, 176.0), maxf(96.0, room / 0.8))
	var chef_top := _pot.position.y + 9.0 - _chef.size * 0.8
	_edge = chef_top + _chef.size - 17.0
	_place.size = _v
	var tall := _bg.texture.get_height() / float(_bg.texture.get_width())
	var wide := maxf(_v.x, _v.y / tall)
	_bg.size = Vector2(wide, wide * tall)
	_bg.position = Vector2((_v.x - wide) / 2.0, _edge - 334.0 * wide / WIDE)
	_bg_under.size = _bg.size
	_bg_under.position = _bg.position + Vector2(0, _bg.size.y - 1.0)
	_shade.position = Vector2(0, _queue_y - 70.0)
	_shade.size = Vector2(_v.x, 130)
	_chef.position = Vector2(_cx, chef_top + _chef.size * 440.0 / 460.0)
	_chef_hit.position = Vector2(_cx - _chef.size * 0.3, chef_top + _chef.size * 0.1)
	_chef_hit.size = Vector2(_chef.size * 0.6, _chef.size * 0.66)
	_pot_hit.position = _pot.position + Vector2(12, 0)
	_pot_hit.size = _pot.size - Vector2(24, 6)
	_queue.position = Vector2(cx - 172.0, _queue_y)
	_card.position = Vector2(_card_x(), _base - KitchenRecipe.BOX.y)
	_place_corner()
	_rail.size = Vector2(_v.x, KitchenRail.FLOOR)
	_rail.queue_redraw()
	_place_box(box_h, tabs)
	_skills.place(_v, _card.position, _queue.position, Rect2(_box.position, _box.size))
	_bar_box.position = Vector2(0, _bar_y)
	_bar_art.size = Vector2(_v.x, ScreenBar.tall(_v.x))
	ScreenBar.place(_tabs.values().map(func(one: Dictionary) -> ScreenTab: return one.tab), _v.x)
	_fx.size = _v
	_place_say()


func _card_x() -> float:
	return _v.x / 2.0 - 9.0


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
	_pager.card_size = Vector2(75, 100) if invent_mode else KitchenCard.BOX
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
	var down := _v.y - _queue_y + 60.0
	_anim.run(&"arrive", 520, func(_p: float) -> void: pass, HomeAnim.LINEAR, 0.0, func() -> void:
		_arrived = true
		_pause_screens(true))
	_anim.run(&"place", 300, func(p: float) -> void:
		modulate.a = minf(1.0, p * 1.5)
		_place.pivot_offset = Vector2(_v.x / 2.0, _edge)
		_place.scale = Vector2.ONE * lerpf(1.12, 1.0, p), [0.2, 0.8, 0.3, 1.0])
	_anim.run(&"box", 420, func(p: float) -> void: _box.position.y = _box_y + down * (1.0 - p), RISE)
	_anim.run(&"queue", 420, func(p: float) -> void: _queue.position.y = _queue_y + down * (1.0 - p), RISE, 40.0)
	_anim.run(&"card", 380, func(p: float) -> void: _card.position.x = _card_x() + 200.0 * (1.0 - p), RISE, 120.0)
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


## O próximo pedido da caixa que ainda não tem prato ("" = nenhum).
func _next_box() -> String:
	for order: Dictionary in orders:
		if order.food.has("box") and _needs(order) and not GameState.box_made().has(str(order.type)):
			return str(order.id)
	return ""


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
		var order := _wanted_by(entry)
		var asked := not order.is_empty()
		# Trancada só entra se é ELA que estão pedindo ("com ovo" aceita outro prato que já dá para fazer).
		if bool(entry.locked) and id != selected and not (asked and (order.food.has("items") or order.food.has("dish"))):
			continue
		if category != "all" and (str(entry.type) if str(entry.type) != "" else "other") != category:
			continue
		if not _ranks.has(id):
			_ranks[id] = (0 if asked else 1000) + (0 if _missing_items(entry).is_empty() else 500) + (2000 if bool(entry.locked) else 0) + index
		var twin := result.filter(func(other: Dictionary) -> bool: return other.output == entry.output)
		if not twin.is_empty():  # o mesmo ensopado com outro peixe: um cartão só, o que dá para fazer
			var old: Dictionary = twin[0]
			if str(old.id) == selected or (id != selected and _missing_items(old).size() <= _missing_items(entry).size()):
				continue
			result.erase(old)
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
		goal = _next_box() if goal.begins_with("box:") else ""
	_refresh_everything(true)


func _refresh_everything(animate: bool) -> void:
	if _tabs.size() != _tab_list().size():
		_make_tabs()
		_apply_layout()
	_refresh_slots()
	_refresh_rail(animate)
	_refresh_cards()
	_refresh_pot()
	_refresh_card(animate)
	_sync_skills(animate)


func _refresh_rail(animate: bool) -> void:
	if _rail_wait > 0:
		return  # um prato ainda está voando até o bilhete
	var hot := {}
	for order: Dictionary in orders:
		if KitchenOrders.cooking(order) > 0:
			hot[str(order.id)] = true
	_rail.pot = picks if invent_mode else []
	_rail.pot_type = type_id if invent_mode else ""
	_rail.fill(orders, goal, hot, animate)


## Mexeu na panela: o bilhete da caixa conta junto o que ainda dá para usar.
func _refresh_box_note() -> void:
	_rail.pot = picks if invent_mode else []
	_rail.pot_type = type_id if invent_mode else ""
	_rail.recount(goal)


func _process(delta: float) -> void:
	if closing:
		return
	var away := CookTogether.current() != null or RecipeBookPanel.covering()
	if visible == away:
		visible = not away
		_dirty = _dirty or visible
	if away:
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
	for i in _queue.slots.size():
		if _queue.slots[i].state() == "busy" and _queue.slots[i].remaining() <= 0.0:
			_refresh_slots()
			_refresh_rail(true)
			_refresh_card(true)
			if not skills_mode:
				_fx.sparks(_queue.point(i), 8, 30.0)
			break
	if randf() < 0.32:
		_steam()


func _steam() -> void:
	if not _pot.bites.is_empty() and not _busy and _pot.bites.any(func(bite: KitchenPot.Bite) -> bool: return not bite.missing and not bite.hidden):
		_fx.puff(_pot.position + _pot.soup_point() + Vector2(randf_range(-30, 30), -14), randf_range(18, 28), -24.0)
	for i in _queue.slots.size():
		if not skills_mode and _queue.slots[i].state() == "busy" and randf() < 0.5:
			_fx.puff(_queue.point(i) + Vector2(randf_range(-6, 6), -14), 14.0, -20.0)


# --- Fila do fogão --------------------------------------------------------------------------

func _refresh_slots() -> void:
	var shown: Array[Dictionary] = []
	for info: Dictionary in _slot_states():
		if str(info.state) != "locked":
			shown.append(info)
		elif _upgrade_open(str(info.upgrade)):  # só a próxima vaga, e só quando já dá para comprar
			info["price"] = int(Database.progression.upgrades[info.upgrade].get("cost", 0))
			shown.append(info)
			break
		else:
			break
	# Alguém está sempre no fogo: o primeiro que ainda não ficou pronto.
	if not shown.any(func(info: Dictionary) -> bool: return str(info.state) == "busy"):
		for info: Dictionary in shown:
			if str(info.state) == "queued":
				info["state"] = "busy"
				break
	_queue.fill(shown)


func _upgrade_open(id: String) -> bool:
	return GameState.requirement_error(Database.progression.upgrades[id].get("requirements", {})) == ""


func _is_full() -> bool:
	return GameState.station("stove").queue.size() >= GameState.station_slots("stove")


func _has_ready() -> bool:
	return _queue.slots.any(func(slot: KitchenQueue.Slot) -> bool: return slot.state() == "ready")


func _tap_slot(index: int) -> void:
	if _busy:
		return
	var slot := _queue.slots[index]
	if slot.state() != "free":
		slot.hop()
		Haptics.tap()
	match slot.state():
		"locked":
			_open_upgrade(str(slot.info.upgrade), slot)
		"busy":
			_say("Falta %s!" % TimeText.short(ceili(slot.remaining())))
		"queued":
			_say("Espera a vez!")
		"ready":
			_collect()
		"free":
			_say("Cabe mais um!")


## Recolhe tudo o que está pronto: cada prato voa até quem pediu, ou para a caixa; os outros andam para a frente.
func _collect() -> void:
	var done: Array[Dictionary] = []
	for i in _queue.slots.size():
		if _queue.slots[i].state() != "ready":
			continue
		var item := str(_queue.slots[i].info.output)
		var target := ""
		for order: Dictionary in orders:
			if str(order.done) != "" and _specific(order) and int(order.have) < int(order.need) and KitchenOrders.serves(order, item, true):
				target = str(order.id)
				break
		done.append({"item": item, "from": _queue.point(i), "order": target})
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
		_fx.puff(info.from, 28.0, -34.0)
		if str(info.order) != "":
			_rail_wait += 1
			_fx.toss(icon, info.from, _rail.dish_point(str(info.order)), {"px": 50.0, "turn": 0.0, "end": 0.8, "up": 30.0, "ms": 430.0, "delay": i * 0.08}, func() -> void:
				_rail_wait -= 1
				if run == _run:
					_refresh_rail(true)
					_fx.sparks(_rail.dish_point(str(info.order)), 8, 30.0))
		else:
			_fx.toss(icon, info.from, Vector2(_v.x / 2.0, _box_y + 50.0), {"px": 50.0, "turn": 0.0, "end": 0.7, "up": 44.0, "ms": 400.0, "delay": i * 0.08})
	var asked := done.any(func(info: Dictionary) -> bool: return str(info.order) != "")
	_chef.react("happy" if asked else "sniff_1")
	_say("Prontinho!" if asked else "Guardei na Mochila!")
	flush()


# --- Varal --------------------------------------------------------------------------------

## Tocou num bilhete: pronto = leva; cozinhando = mostra onde; senão escolhe o prato certo (ou abre o Inventar com o que ele pede).
## A lâmpada do bilhete da caixa: o Feirante conta um ingrediente do prato da vez, sem sair do Inventar.
func ask_box_tip(type: String) -> void:
	if _busy or closing:
		return
	Haptics.tap()
	var ticket := _rail.box_ticket()
	var tip := GameState.box_tip_cooking(type, picks if type_id in ["", type] else [])
	if tip.has("redo"):
		_say("Tire %s da caixa!" % BoxBoard.the(str(tip.redo), "type"))
		return
	if not tip.has("i"):
		_say("Já contei tudo!")
		return
	_say("Leva %s!" % BoxBoard.the(str(tip.i)).substr(2))
	_chef.react("point")
	if ticket == null or not is_instance_valid(ticket) or Motion.reduced:
		return
	var home := ticket.position + Vector2(_rail._x, 0) + _rail.position
	var to := home + ticket.good_point(str(tip.i))
	_fx.toss(BoxBoard.art("lamp.png"), home + ticket.lamp.position + ticket.lamp.size / 2.0, to,
		{"px": 32.0, "turn": 0.0, "end": 0.9, "up": 18.0, "ms": 420.0}, func() -> void: _fx.sparks(to, 7, 34.0))


func pick_order(id: String) -> void:
	if _busy:
		return
	var order := order_of(id)
	if order.is_empty():
		return
	Haptics.tap()
	if KitchenOrders.ready(order):
		if from_box and order.food.has("box"):
			close()  # a caixa está logo atrás
			return
		Places.go(order.go)
		close(true)
		return
	if not _needs(order):
		for slot: KitchenQueue.Slot in _queue.slots:
			if slot.info.has("output") and KitchenOrders.serves(order, str(slot.info.output), true):
				slot.hop()
		_say("Tá na fila!")
		return
	goal = id
	var found: Array[Dictionary] = []
	for entry: Dictionary in _entries():
		if not order.food.has("box") and not bool(entry.locked) and KitchenOrders.serves(order, str(entry.output)):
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
		chosen_type = type_id
		_want_item = ""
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
		_refresh_card(true)
	else:
		goal = ""
		_say("Ainda vou aprender!")
	_refresh_rail(false)


func _for_whom(order: Dictionary) -> String:
	var who := KitchenOrders.who_name(str(order.who))
	if str(order.done) == "give" or who == "Tiro":
		return "É para mim!"
	return "Para %s!" % str(WHOM.get(str(order.who), who))


# --- Caixa: cartões -----------------------------------------------------------------------

func _refresh_cards() -> void:
	_refresh_chips()
	var list: Array[Dictionary] = []
	if invent_mode:
		var hint := _hints()
		for ingredient: String in _shown():
			var item := DishRules.main_item(ingredient)
			var count := left_of(ingredient)
			list.append({"id": item, "icon": ingredient_art(item), "name": str(DishRules.ingredient(ingredient).name), "count": count, "faded": count <= 0 or not _fits(ingredient),
				"want": ingredient in hint.want, "good": count > 0 and ingredient in hint.good, "tint": _tint_of([ingredient])})
	else:
		for entry: Dictionary in _dishes():
			var missing: Array = []
			for item: String in _missing_items(entry):
				if missing.size() < 2:
					missing.append(ingredient_art(item))
			var asked := _wanted_by(entry)
			list.append({"id": str(entry.id), "icon": KitchenOrders.item_icon(str(entry.output)), "name": str(entry.name), "stars": int(entry.stars),
				"taste": BookModel.taste_words(GameState.dish_taste(str(entry.output)))[0],
				"faded": not missing.is_empty() or bool(entry.locked), "missing": missing, "selected": str(entry.id) == selected,
				"face": KitchenOrders.face(str(asked.who)) if not asked.is_empty() else null, "tint": _tint_of(KitchenOrders.dish_of(str(entry.output)).get("ingredients", []))})
	_pager.fill(list, _pager_key != _list_key_now())
	_pager_key = _list_key_now()
	_empty_text.text = "Nenhum prato aqui ainda" if list.is_empty() else ""


var _pager_key := ""


func _list_key_now() -> String:
	return "invent:" + chosen_type if invent_mode else "cook:" + category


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
	_refresh_card(true)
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
		# Cada bolinha ocupa o que o nome pede, com a mesma folga entre todas (nomes compridos não encostam).
		var names: Array[String] = []
		var widths: Array[float] = []
		var total := 0.0
		for id: String in ids:
			names.append("Todos" if id == "all" else ("Outros" if id == "other" else str(DishRules.type_def(id).name)))
			widths.append(maxf(40.0, HomeText.width_of(names.back(), 12)))
			total += widths.back()
		var gap := minf(26.0, (340.0 - total) / ids.size())
		var left := (340.0 - total - gap * ids.size()) / 2.0
		for i in ids.size():
			var id := ids[i]
			var text := names[i]
			var wide := widths[i] + gap
			var icon: Texture2D = load(KDIR + "basket.png") if id == "all" else (_other_icon() if id == "other" else CookV2.bowl_texture(id))
			var chip := KitchenChip.new(("InvType_" if invent_mode else "Cat_") + id, text, icon, wide, _on_chip.bind(id))
			chip.position = Vector2(left, 0)
			left += wide
			_chips.add_child(chip)
			_chip_nodes[id] = chip
	for id: String in _chip_nodes:
		var chip: KitchenChip = _chip_nodes[id]
		if not invent_mode:
			chip.dress(id == category, "")
			continue
		var mark := ""
		if not picks.is_empty() and chosen_type in ["", id]:
			match judge(id, picks):
				"now": mark = "old" if _known(id, picks) else "new"
				"no": mark = "dark"
		if chip.dress(id == type_id and mark != "dark", mark):
			Haptics.tap()


func _other_icon() -> Texture2D:
	for entry: Dictionary in _entries():
		if str(entry.type) == "" and not bool(entry.locked):
			return KitchenOrders.item_icon(str(entry.output))
	return null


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
	_choose("" if chosen_type == id else id)
	_refresh_cards()
	_pager.enter()
	_pot.set_holes(space())
	_refresh_card(true)
	Events.week_tutorial_changed.emit()


## Fixa o tipo do prato ("" = solta). O que já estava na panela e não serve para ele volta para a caixa.
func _choose(id: String) -> void:
	chosen_type = id
	_want_item = ""
	_type_kept = id != ""
	if id != "":
		type_id = id
		var keep: Array = []
		var out: Array = []
		for bite: KitchenPot.Bite in _pot.bites:
			if judge(id, keep + [bite.id]) != "no":
				keep.append(bite.id)
			else:
				out.append(bite)
		for bite: KitchenPot.Bite in out:
			_return(bite)
	else:
		type_id = _best_type() if not picks.is_empty() else ""


## Depois de cozinhar: a caixa do Feirante (ou o pedido) ainda manda no tipo; sem pedido, fica livre de novo.
func _reset_choice() -> void:
	picks.clear()
	_type_kept = false
	var order := order_of(goal)
	chosen_type = str(order.get("type", "")) if not order.is_empty() and _needs(order) else ""
	type_id = chosen_type


## Os ingredientes da caixa: todos, ou só os que servem para o tipo escolhido.
func _shown() -> Array[String]:
	return _pantry().filter(func(id: String) -> bool: return chosen_type == "" or id in picks or judge_allows(chosen_type, id))


static func judge_allows(type: String, ingredient: String) -> bool:
	return (DishRules.type_def(type).get("allow", []) as Array).any(func(rule: Dictionary) -> bool: return DishRules._matches(rule, ingredient))


## Com o que já está na panela, este ingrediente ainda deixa sair o prato escolhido?
func _fits(ingredient: String) -> bool:
	return chosen_type == "" or picks.size() >= space() or judge(chosen_type, picks + [ingredient]) != "no"


## Os tipos que valem agora: só o escolhido, ou todos os abertos.
func _live_types() -> Array[String]:
	return [chosen_type] if chosen_type != "" else _types()


# --- Inventar ------------------------------------------------------------------------------

## Ingredientes que a pessoa já conhece; os que ela tem na frente (ordem parada enquanto mexe).
func _pantry() -> Array[String]:
	if _pantry_order.is_empty():
		var have: Array[String] = []
		var none: Array[String] = []
		var asked: Array[String] = []
		for id: String in DishRules.available(GameState.content_day()):
			if stock_of(id) <= 0:
				none.append(id)
			elif orders.any(func(order: Dictionary) -> bool: return _needs(order) and _asked_ingredient(order, id)):
				asked.append(id)
			else:
				have.append(id)
		_pantry_order.append_array(asked)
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


## Lugares da panela: o máximo que o tipo escolhido (ou algum tipo aberto) aceita.
func space() -> int:
	var most := 1
	for id: String in _live_types():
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
		if not judge_allows(type, ingredient):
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
			if DishRules.is_meal(id) and ((order.food.get("pool", []) as Array).is_empty() or id in order.food.pool): result.append(id)
	return result


## O tipo que a panela mostra: sempre o escolhido; sem escolha, o que o pedido quer, a ideia do Tiro, um prato novo, um já conhecido ou o que falta pouco.
func _best_type() -> String:
	if chosen_type != "":
		return chosen_type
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
	if not order.is_empty() and not order.food.has("box") and picks.size() < space():  # as dicas da caixa moram no bilhete dela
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
		var fits := GameState.box_left(goal.trim_prefix("box:")) if goal.begins_with("box:") else {}
		for ingredient: String in _pantry():
			if ingredient in picks or left_of(ingredient) <= 0 or (goal.begins_with("box:") and not fits.has(ingredient)):
				continue
			var more: Array = picks + [ingredient]
			if DishRules.duples_of(more).size() > before and _live_types().any(func(type: String) -> bool: return judge(type, more) != "no"):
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
	if not _fits(ingredient):
		if card != null: card.wiggle()
		_chef.react("oops")
		var need := str(lack(chosen_type, picks)[1])
		_say("Falta %s!" % str(WORDS[need][0]) if need != "" and WORDS.has(need) else "Aqui não vai!")
		return
	_want_item = ""
	var pairs := DishRules.duples_of(picks).size()
	picks.append(ingredient)
	var bite := _pot.add(ingredient, ingredient_art(item), false, true)
	type_id = _best_type()
	if card != null: card.squash()
	_refresh_cards()
	_refresh_card(true)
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
	if _busy or not _return(bite):
		return
	type_id = _best_type()
	Haptics.tap()
	_refresh_cards()
	_refresh_card(true)


## Da panela de volta para a caixa.
func _return(bite: KitchenPot.Bite) -> bool:
	var index := _pot.bites.find(bite)
	if index < 0 or index >= picks.size():
		return false
	var at := _pot.position + _pot.bite_point(bite)
	picks.remove_at(index)
	_pot.take(bite)
	_fx.splash(at, _pot.color(), 5)
	_fx.toss(bite.image, at, _card_point(DishRules.main_item(bite.id)) - Vector2(0, 14), {"ms": 330.0, "end": 0.9})
	return true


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


func _on_drop(id: String, point: Vector2) -> void:
	var at := _canvas.get_global_transform().affine_inverse() * point
	_ghost.visible = false
	_pot.glow = false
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
	chosen_type = type_id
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
			for type: String in _live_types():
				if judge(type, list) != "now" or (_for_box(type) and not _box_takes(type, list)) or (_known(type, list) and not _for_box(type)):
					continue
				if not order.is_empty() and chosen_type in [""] + _goal_types():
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
	var best: Array = found[randi() % mini(5, found.size())]
	_last_idea = DishRules.key_of(best[1], best[2])
	type_id = best[1]
	_type_kept = true
	_chef.react("party")
	_say("Já sei!")
	_throw(best[2])


## O Tiro põe o que falta para o prato sair (do que a pessoa tem; de preferência um que ela ainda não fez).
func complete() -> void:
	if _busy or type_id == "":
		return
	var own: Array = _pantry().filter(func(id: String) -> bool: return left_of(id) > 0)
	var found: Array = []
	for a in own.size():
		var lists: Array = [[own[a]]] if int(lack(type_id, picks)[0]) < 2 else own.slice(a + 1).map(func(other: String) -> Array: return [own[a], other])
		for more: Array in lists:
			var all: Array = picks + more
			if judge(type_id, all) == "now" and (not _for_box(type_id) or _box_takes(type_id, all)):
				found.append([(5.0 if not _known(type_id, all) else 0.0) + DishRules.duples_of(all).size() * 3.0 + randf() * 4.0, more])
	if found.is_empty():
		_chef.react("shy")
		_say("Não tenho!")
		return
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	_type_kept = true
	_chef.react("party")
	_say("Já sei!")
	_throw(found[0][1])


## A ideia do Tiro serve ao pedido da caixa (tipo escolhido) e cabe nela.
func _for_box(type: String) -> bool:
	return goal == "box:" + type


func _box_takes(type: String, list: Array) -> bool:
	var fit := GameState.box_fit(type, list)
	return bool(fit.fits) and not bool(fit.old) and str(fit.why) not in ["jam", "again"]


func _throw(list: Array) -> void:
	var run := _run
	for i in list.size():
		var ingredient: String = list[i]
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


# --- Cartão da receita -----------------------------------------------------------------------

const PLACES := {"plots": ["na horta", "à horta"], "chicken_coop": ["no galinheiro", "ao galinheiro"], "cow_barn": ["no curral", "ao curral"], "fishing": ["na lagoa", "à lagoa"],
	"orchard": ["no pomar", "ao pomar"], "early_market": ["na banca", "à banca"]}
const WORDS := {"legume": ["legume", "legumes"], "grao": ["grão", "grãos"], "fruta": ["fruta", "frutas"], "": ["mais um", "ingredientes"]}


## Onde o ingrediente nasce: ["no pomar", "ao pomar"], ou vazio quando é melhor explicar no "Como fazer".
func _where(item: String) -> Array:
	var origin: Dictionary = Database.recipe_book.ingredients.get(DishRules.ingredient_of_item(item), {})
	if not origin.is_empty():
		return PLACES.get(str(origin.go.get("place", "")), [])
	return PLACES.plots if Database.crops.has(item) and GameState.content_error("crop", item, Database.crops[item]) == "" else []


func _card_view() -> Dictionary:
	var view := _invent_view() if invent_mode else _dish_view()
	var asked := order_of(goal) if invent_mode else _wanted_by(_entry(selected))
	view["gold"] = not asked.is_empty()
	view["face"] = KitchenOrders.face(str(asked.who)) if not asked.is_empty() else null
	return view


## Fila cheia: pegar o que está pronto é a ação; sem nada pronto, esperar.
func _when_full() -> Dictionary:
	if _has_ready():
		return {"sub": "Fila cheia: pegue o pronto", "red": true, "main": {"text": "Pegar", "kind": "claim", "run": _collect, "node": "CollectButton"}}
	return {"sub": "Espere abrir um lugar", "red": true, "main": {"text": "Fila cheia", "kind": "off", "run": _full}}


func _dish_view() -> Dictionary:
	var entry := _entry(selected)
	if entry.is_empty():
		return {"name": "Escolha um prato", "sub": "Toque num cartão"}
	var view := {"name": str(entry.name), "units": _units(entry), "taste": BookModel.taste_words(GameState.dish_taste(str(entry.output)))}
	if bool(entry.locked):
		view.merge({"sub": GameState.content_error("recipe", selected, Database.recipes[selected]), "red": true,
			"main": {"text": "Ver", "kind": "go", "run": func() -> void: TaskHelp.open("recipe", selected)}})
		return view
	var missing := _missing_items(entry)
	if not missing.is_empty():
		var item := missing[0]
		var where := _where(item)
		view.merge({"sub": "%s: tem %s" % [Database.item_name(item), where[0]] if not where.is_empty() else "Falta " + Database.item_name(item).to_lower(), "red": true,
			"main": {"text": "Ir " + where[1] if not where.is_empty() else "Como conseguir", "kind": "go", "run": fetch.bind(item)}})
		return view
	var error := str(entry.error)
	if error == "Fila cheia" or _is_full():
		view.merge(_when_full())
		return view
	if error != "":
		view.merge({"sub": error, "red": true, "main": {"text": "Cozinhar", "kind": "off", "run": cook}})
		return view
	var have := _owned(entry)
	view.merge({"sub": TimeText.short(int(entry.seconds)) if float(entry.seconds) > 0.0 else "Na hora", "icon": SeedBox.art("clock"), "have": have, "stars": int(entry.stars) if have == 0 else -1})
	if together_first():
		view["main"] = {"text": "Junto", "kind": "go", "run": _together_selected, "heart": true, "node": "TogetherButton"}
	else:
		view["main"] = {"text": "Cozinhar", "kind": "claim", "run": cook}
		view["side"] = {"kind": "go", "run": _together_selected}
	return view


## Um quadradinho por ingrediente: quantos precisa e quantos a pessoa tem.
func _units(entry: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var inputs: Dictionary = entry.get("inputs", {})
	for item: String in inputs:
		var need := int(inputs[item])
		var have := GameState.inventory.count(item)
		result.append({"id": item, "icon": ingredient_art(item), "need": need, "state": "ok" if have >= need else "miss",
			"label": "tem %d" % have if have >= need else "falta %d" % (need - have)})
	return result


## Os que já estão na panela do Inventar e os lugares que ainda faltam.
func _pot_units() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for ingredient: String in picks:
		var item := DishRules.main_item(ingredient)
		var old := result.filter(func(unit: Dictionary) -> bool: return unit.id == item)
		if not old.is_empty():
			old[0].need += 1
			continue
		result.append({"id": item, "icon": ingredient_art(item), "need": 1, "state": "ok", "mark": false, "label": str(DishRules.ingredient(ingredient).name)})
	if _want_item != "":
		result.append({"id": _want_item, "icon": ingredient_art(_want_item), "need": 1, "state": "miss", "label": "falta 1"})
		return result
	var order := order_of(goal)
	if not order.is_empty() and str(order.ingredient) != "" and not picks.any(func(id: String) -> bool: return _asked_ingredient(order, id)):
		for ingredient: String in _pantry():
			if _asked_ingredient(order, ingredient):
				result.append({"id": "", "icon": ingredient_art(DishRules.main_item(ingredient)), "need": 1, "state": "hole", "label": "ponha"})
				return result
	if picks.is_empty():
		for i in 2:
			result.append({"id": "", "need": 1, "state": "hole", "label": ""})
	elif type_id != "" and judge(type_id, picks) == "soon":
		var need := lack(type_id, picks)
		for i in int(need[0]):
			result.append({"id": "", "need": 1, "state": "hole", "label": str(WORDS.get(str(need[1]), WORDS[""])[0])})
	return result


func _invite() -> String:
	var type_name := str(DishRules.type_def(chosen_type).name).to_lower() if chosen_type != "" else "prato"
	return "Invente %s %s!" % ["uma" if type_name.ends_with("a") else "um", type_name]


func _invent_view() -> Dictionary:
	var order := order_of(goal)
	var view := {"units": _pot_units()}
	if _want_item != "":
		var where := _where(_want_item)
		view.merge({"name": str(order.get("text", Database.item_name(_want_item))), "sub": "%s: tem %s" % [Database.item_name(_want_item), where[0]] if not where.is_empty() else "Falta " + Database.item_name(_want_item).to_lower(),
			"red": true, "main": {"text": "Ir " + where[1] if not where.is_empty() else "Como conseguir", "kind": "go", "run": fetch.bind(_want_item)}})
		return view
	if picks.is_empty():
		view.merge({"name": str(order.text) if not order.is_empty() else _invite(), "sub": _guided if _guided != "" else "Jogue %s na panela" % ("2 ou 3" if space() > 2 else "2"),
			"main": {"text": "Me dá uma ideia!", "kind": "go", "run": idea, "node": "IdeaButton"}})
		return view
	if type_id == "":
		view.merge({"name": "Gororoba", "sub": "Só enche a barriga"})
	elif judge(type_id, picks) == "soon":
		var need := lack(type_id, picks)
		var pair: Array = ["ingrediente", "ingredientes"] if str(need[1]) == "" else WORDS.get(str(need[1]), ["ingrediente", "ingredientes"])
		view.merge({"name": str(DishRules.type_def(type_id).name) + "...", "sub": "Ponha mais %d %s" % [need[0], pair[1 if int(need[0]) > 1 else 0]],
			"main": {"text": "Completa, Tiro!", "kind": "go", "run": complete, "node": "IdeaButton"}})
		return view
	else:
		var type_name := str(DishRules.type_def(type_id).name)
		if _known(type_id, picks):
			var info := GameState.dish_preview(type_id, _picked_items())
			view.merge({"name": str(info.name), "sub": "Já sabe", "stars": int(info.stars)})
		else:
			var pairs := DishRules.duples_of(picks)
			view.merge({"name": "%s %s!" % [type_name, "nova" if type_name.ends_with("a") else "novo"], "icon": CookV2.tex("mystery_bowl"),
				"sub": str(pairs[0].name) if not pairs.is_empty() else str(Database.dishes.tastes.get(DishRules.taste(picks), ""))})
	if _is_full():
		view.erase("stars")
		view.erase("icon")
		view.merge(_when_full(), true)
		return view
	view["main"] = {"text": "Cozinhar", "kind": "claim", "run": cook, "node": "InvQueueButton"}
	view["side"] = {"kind": "go", "run": _together_invented, "node": "InvCookButton"}
	return view


## Os itens da mochila que pagam a panela, um por ingrediente.
func _picked_items() -> Array:
	return GameState._expand_picks(GameState.dish_inputs(picks))


## A frase da lição vai no próprio cartão da receita, enquanto a panela está vazia; depois o cartão já diz o que falta.
func can_guide() -> bool:
	return true


func guide_say(text: String) -> void:
	if text == _guided:
		return
	_guided = text
	if invent_mode and picks.is_empty() and not _busy:
		_refresh_card()


func _refresh_card(animate: bool = false) -> void:
	_refresh_box_note()
	_card.dress(_card_view(), animate)


## Tocar num ingrediente do cartão: o que falta leva aonde ele nasce; no Inventar, o que está na panela sai.
func _tap_unit(item: String) -> void:
	if _busy or item == "":
		return
	Haptics.tap()
	if invent_mode and item != _want_item:
		for bite: KitchenPot.Bite in _pot.bites:
			if DishRules.main_item(bite.id) == item:
				take_out(bite)
				return
	elif invent_mode or item in _missing_items(_entry(selected)):
		fetch(item)
	else:
		_say(Database.item_name(item) + "!")
		_pot.squash(0.6)


# --- Cozinhar ------------------------------------------------------------------------------

## O botão verde: prato da caixa ou o que está na panela do Inventar. A tampa cai e a panelinha voa para o fogo.
func cook() -> void:
	if _busy:
		return
	if _is_full():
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
		_card.shake()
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
	_say("Fila cheia!")
	_card.shake()
	for slot: KitchenQueue.Slot in _queue.slots:
		if slot.info.has("output"):
			slot.hop()


func _wait(seconds: float) -> void:
	if seconds > 0.0 and not Motion.reduced:
		await get_tree().create_timer(seconds).timeout


func _play_cook(output: String, fresh: bool, gororoba: bool, ingredients: Array) -> void:
	_busy = true
	_run += 1
	var run := _run
	_cached.clear()
	_refresh_slots()
	var batch: Dictionary = GameState.station("stove").queue.back()
	var seat := _queue.index_of("%s|%.1f" % [output, batch.ready_at])
	if seat >= 0:
		_queue.slots[seat].held = true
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
		var slot := _queue.slots[seat]
		_fx.toss(load(KDIR + "pan_%s.png" % COLORS[randi() % 4]), soup, _queue.point(seat), {"px": 64.0, "start": 1.8, "end": 0.7, "turn": 0.0, "up": 54.0, "ms": 420.0}, func() -> void:
			if run != _run: return
			slot.held = false
			slot.hop()
			_fx.sparks(_queue.point(seat), 6, 26.0)
			Haptics.tap())
		await _wait(0.44)
		if run != _run or closing: return
	if seat >= 0:
		_queue.slots[seat].held = false
	_busy = false
	if invent_mode:
		_reset_choice()
		_want_item = ""
	_pot_key = ""
	flush()
	if not invent_mode:
		_next_order()


## O pedido foi para o fogo: a cozinha já mostra o próximo que dá para fazer.
func _next_order() -> void:
	if goal != "" and _missing_items(_entry(selected)).is_empty():
		return
	for entry: Dictionary in _dishes():
		if not bool(entry.locked) and not _wanted_by(entry).is_empty() and _missing_items(entry).is_empty():
			_select(str(entry.id))
			_pager.show_id(str(entry.id))
			return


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
	var center := Vector2(_v.x / 2.0, maxf(200.0, _pot.position.y + 10.0))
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
## Ela volta no mesmo quadro em que o minigame sai; senão o Sítio piscava no meio.
func start_together(spec: Dictionary) -> CookTogether:
	var game := super.start_together(spec)
	if game != null:
		game.tree_exiting.connect(_back_from_together)
	return game


func _back_from_together() -> void:
	if closing or not is_inside_tree() or CookTogether.current() != null or RecipeBookPanel.covering():
		return
	visible = true
	_dirty = true
	if _arrived:
		_pause_screens(true)


func _together_selected() -> void:
	var entry := _entry(selected) if selected != "" else {}
	if entry.is_empty() or _busy:
		return
	together_entry(entry, _card, "TogetherButton")


## "Junto" do que está na panela do Inventar.
func _together_invented() -> void:
	if picks.is_empty() or _busy:
		return
	var chosen := GameState.dish_inputs(picks)
	var type := type_id if type_id != "" else _gororoba_type()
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
			_reset_choice()
			_pot.empty(),
		"mastery_key": str(info.get("mastery_key", ""))})


func _shake(_node_name: String, _board: Control = null) -> void:
	_card.shake()


## Ingrediente que falta: vai direto para onde ele nasce (a caixa de sementes já abre nele, se for da horta).
func fetch(item: String) -> void:
	go_fetch(item)


static func go_fetch(item: String) -> void:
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
	_refresh_card(true)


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
		"skills": go_skills(true)


## `quiet` = veio de um pedido: quem chamou escolhe o prato.
func _go_tab(invent: bool, quiet: bool = false) -> void:
	if skills_mode:
		go_skills(false)
	if invent == invent_mode or (invent and not _tabs.has("invent")):
		return  # o Inventar ainda não abriu na história
	invent_mode = invent
	_run += 1
	_want_item = ""
	picks.clear()
	type_id = ""
	_type_kept = false
	chosen_type = ""
	_pantry_order.clear()
	_ranks.clear()
	_pot.empty()
	_pot_key = ""
	if not quiet:
		goal = ""
	_mark_tabs()
	_pop_tab("invent" if invent else "cook")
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
	_refresh_card(true)
	Events.week_tutorial_changed.emit()


func _pop_tab(id: String) -> void:
	if not _tabs.has(id):
		return
	var icon := _tabs[id].icon as Control
	_anim.run(icon, 300, func(p: float) -> void: icon.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.4, 1.0], [0.8, 1.18, 1.0], p)))


## Aba pedida por fora (a base chama assim).
func _set_mode(on: bool) -> void:
	_go_tab(on)


func _sync_few() -> void:
	var before := _few
	_few = not skills_mode and not invent_mode and not GameState.invent_open() and _entries().filter(func(entry: Dictionary) -> bool: return not bool(entry.locked)).size() <= FEW
	if before != _few:
		_chips_key = ""


# --- Habilidades ----------------------------------------------------------------------------

## O botão só aparece quando já há o que mostrar: a primeira habilidade nova ou o Livro aberto.
static func skills_open() -> bool:
	return int(GameState.chef_info().level) > 0 or GameState.recipe_book_open()


## Troca os pratos pelas habilidades (e volta), sem sair do lugar: o Tiro, a panela e as abas ficam.
func go_skills(on: bool) -> void:
	if on == skills_mode or closing:
		return
	skills_mode = on
	_run += 1
	_mark_tabs()
	_sync_few()
	if on:
		# o chapéu do botão vai para o cabeçalho
		_fx.toss(CookV2.tex("chef_badge"), _hat.position + Vector2(CORNER / 2.0, 25.0), _skills.hat_point(), {"px": 44.0, "end": 1.4, "up": 26.0, "turn": 360.0, "ms": 300.0})
		_leave_cooking()
		_apply_layout()
		_enter_skills()
	else:
		_skills.settle()
		_skills.leave()
		_apply_layout()
		_show_cooking(true)
		_refresh_cards()
		_return_cooking()
	_sync_skills(false)
	Events.week_tutorial_changed.emit()


func _tab_point(id: String) -> Vector2:
	if not _tabs.has(id):
		return Vector2(_v.x / 2.0, _bar_y)
	var button := _tabs[id].button as Control
	return _bar_box.position + button.position + Vector2(button.size.x / 2.0, 27.0)


func _enter_skills() -> void:
	var fresh := KitchenSkills.unseen()
	_skills.selected = ""
	_skills.enter()
	_pot_hit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if fresh == "":
		_chef.react("wave")
		return
	_skills.party(fresh)
	GameState.mark_seen(["ui:chef_skill:" + fresh] as Array[String])
	_chef.react("party")
	_say("Aprendi!")


func _show_cooking(on: bool) -> void:
	for part: Control in [_rail, _card, _queue, _box]:
		part.visible = on
	_pot_hit.mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE


func _leave_cooking() -> void:
	if Motion.reduced:
		_show_cooking(false)
		return
	var from := [_rail.position, _card.position, _queue.position, _box.position]
	var down := _v.y - _queue_y + 60.0
	for key: StringName in [&"rail", &"card", &"queue", &"box"]:
		_anim.stop(key)
	_anim.run(&"cooking", 230, func(p: float) -> void:
		_rail.position.y = -130.0 * p
		_card.position.x = (from[1] as Vector2).x + 200.0 * p
		_queue.position.y = (from[2] as Vector2).y + down * p
		_box.position.y = (from[3] as Vector2).y + down * p, AWAY, 0.0, func() -> void:
			_show_cooking(false)
			_rail.position.y = 0.0)


func _return_cooking() -> void:
	if Motion.reduced:
		return
	var down := _v.y - _queue_y + 60.0
	_anim.run(&"cooking", 400, func(p: float) -> void:
		_rail.position.y = -130.0 * (1.0 - p)
		_card.position.x = _card_x() + 200.0 * (1.0 - p)
		_queue.position.y = _queue_y + down * (1.0 - p)
		_box.position.y = _box_y + down * (1.0 - p), RISE, 60.0)
	_pager.enter(0.12)


func _on_earn(id: String) -> void:
	if _busy or closing:
		return
	Haptics.tap()
	_go_tab(id == "new" and _tabs.has("invent"))


func _sync_skills(animate: bool) -> void:
	_place_corner()
	_seal.show_fresh(not skills_mode and KitchenSkills.unseen() != "")
	if skills_mode:
		_skills.refresh(animate)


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
	var plan := HomeText.fit(_say_box.label, _say_box.label.text, 138.0, [16, 15, 14] as Array[int], 2)
	var box := Vector2(float(plan.width) + 26.0, HomeText.height_of(int(plan.lines), int(plan.px)) + 12.0)
	_say_box.size = box
	_say_box.position = Vector2(clampf(_cx + 6.0 - box.x * 0.45, _v.x / 2.0 - 176.0, _cx + 84.0 - box.x), maxf(100.0, _chef.position.y - _chef.size * 0.86 - box.y * 0.5))
	_say_box.pivot_offset = Vector2(box.x * 0.45, box.y + 8.0)
	_say_box.label.position = Vector2(13, 5)
	_say_box.label.size = box - Vector2(26, 12)
	_say_box.queue_redraw()


# --- Para o guia e os avisos ------------------------------------------------------------------

## Onde a lição aponta: "inv_slot" (o primeiro ingrediente), "inv_milk", "inv_picker" (mais um que combina), "inv_cook" (Junto).
func tutorial_rect(id: String) -> Rect2:
	if id == "inv_back":  # voltar para a caixa: o "Levar" do bilhete, só com os três prontos
		if not from_box or _busy or closing or skills_mode:
			return Rect2()
		return _rail.take_rect()
	if id in ["inv_take", "inv_fire"]:
		return _box_fire(id)
	if not invent_mode or skills_mode or _busy or closing:
		return Rect2()
	var state := judge(type_id, picks) if type_id != "" and not picks.is_empty() else ""
	if id == "inv_cook":
		return _card.side_button.get_global_rect() if state == "now" and _card.side_button.visible else Rect2()
	var wanted: Array = []
	var hint := _hints()
	match id:
		"inv_types", "inv_goods":  # as duas linhas do bilhete: os pratos que faltam e o que se pode usar
			var note := _rail.box_rect() if picks.is_empty() and _next_box() != "" else Rect2()
			var half := note.size * Vector2(0.5, 0.45)
			return Rect2(note.position + (Vector2(half.x, 0) if id == "inv_types" else Vector2(half.x * 0.4, note.size.y * 0.5)), half)
		"inv_next":
			var next := _plan_next()
			if next == "":
				return Rect2()
			_pager.show_id(DishRules.main_item(next))
			return _pager.card(DishRules.main_item(next)).get_global_rect()
		"inv_lamp", "inv_tip":  # pedir a dica no bilhete e, depois, o ingrediente que ela acendeu
			var ticket := _rail.box_ticket()
			if ticket == null or not picks.is_empty() or ticket.now_type == "" or (id == "inv_tip" and ticket.tips.is_empty()):
				return Rect2()
			var piece: Control = ticket.lamp if id == "inv_lamp" else ticket.goods[str(ticket.tips[0])].seat
			return piece.get_global_rect()
		"inv_lit":  # o cartão do ingrediente que a dica contou
			var ticket := _rail.box_ticket()
			for told: Variant in (ticket.tips if ticket != null else []):
				if str(told) not in picks and left_of(str(told)) > 0 and _pager.card(DishRules.main_item(str(told))) != null:
					_pager.show_id(DishRules.main_item(str(told)))
					return _pager.card(DishRules.main_item(str(told))).get_global_rect()
		"inv_order":
			return _rail.box_rect() if picks.is_empty() and _next_box() != "" else Rect2()
		"inv_slot":
			if picks.is_empty(): wanted = hint.want + _pantry()
		"inv_milk":
			if "leite" not in picks: wanted = ["leite"]
		"inv_picker":
			if not picks.is_empty() and state != "now": wanted = hint.want + hint.good + _pantry()
	for ingredient: String in wanted:
		var item := DishRules.main_item(ingredient)
		if left_of(ingredient) <= 0 or _pager.page_of(item) != _pager.page:
			continue
		var more: Array = picks + [ingredient]
		if _live_types().any(func(type: String) -> bool: return judge(type, more) != "no"):
			return _pager.card(item).get_global_rect()
	return Rect2()


## Primeira caixa: o próximo ingrediente de um prato que fecha com os outros ("" = a pessoa foi por outro caminho, e tudo bem).
func _plan_next() -> String:
	if not goal.begins_with("box:") or picks.size() >= space():
		return ""
	var made := GameState.box_made()
	var key := hash([goal, picks, made, GameState.week.box.tips, GameState.inventory.counts])
	if _next_memo.get("key", 0) == key:
		return _next_memo.next
	_next_memo = {"key": key, "next": ""}
	var inside := {}
	for type: String in made: inside[type] = made[type].it
	var order := GameState._box_order()
	var plan: Variant = BoxRules.plan(order, inside, GameState.week.box.tips, GameState.week.box.get("seen", {}), int(order.day))
	for dish: Dictionary in (plan if plan is Array else []):
		if str(dish.t) != goal.trim_prefix("box:"):
			continue
		var rest: Array = (dish.it as Array).duplicate()
		for id: String in picks:
			if id not in rest:
				return ""
			rest.erase(id)
		for id: String in rest:
			if left_of(id) > 0 and _pager.card(DishRules.main_item(id)) != null:
				_next_memo.next = id
				break
	return _next_memo.next


## O prato da caixa na fila: pronto para pegar ("inv_take") ou ainda no fogo, com a fila cheia ("inv_fire").
func _box_fire(id: String) -> Rect2:
	if _busy or closing or skills_mode or not _queue.visible or (id == "inv_fire" and (not _is_full() or _has_ready())):
		return Rect2()
	var made := GameState.box_made()
	for slot: KitchenQueue.Slot in _queue.slots:
		if slot.state() == ("ready" if id == "inv_take" else "busy") \
				and made.values().any(func(dish: Dictionary) -> bool: return str(dish.where) == "stove" and str(dish.item) == str(slot.info.output)):
			return slot.get_global_rect()
	return Rect2()


## Onde os avisos terminam (y na tela): sobre a fileira de tipos.
func notice_line() -> float:
	return (_canvas.get_global_transform() * Vector2(0, _box_y + 58.0)).y


# --- O que a base desenhava e aqui não existe --------------------------------------------------

func _sync_hud() -> void:
	pass


func _refresh_all() -> void:
	_refresh_everything(false)


## Escolher por fora (o nome da base).
func _select_dish(id: String) -> void:
	_go_tab(false, true)
	_select(id)
	_pager.show_id(id)


func _select_category(id: String) -> void:
	_on_chip(id)


func _refresh_list() -> void:
	_refresh_cards()


func _refresh_detail() -> void:
	_refresh_card()
