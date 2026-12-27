class_name RecipeBookPanel
extends Control
## Livro de receitas (refeito em 27/12/2026, docs/plans/livro_receitas/README.md): a mesma cozinha, a mesma barra de baixo e, no lugar
## do Tiro e da panela, um livro aberto. Cada tipo de prato é um caminho de cinco títulos, de Aprendiz a Mestre.
##
## De cima para baixo: o livro (`BookPages`, com o que está escrito em `BookSpread`), a prateleira dos tipos (`BookTypes`), a caixa dos
## ingredientes (`BookGoods`) e a barra da cozinha. Os dados vêm do `BookModel`; nenhuma regra mora aqui.
## Prato feito desde a última visita entra com festa: ganha cor, cai no tubo de caldo e o título muda na frente da pessoa.
## Aberto pela cozinha, ela fica por baixo, parada; aberto pela Mochila ou pelo caderno, "Sair" devolve para lá.
##
## Nós para teste: `RecipeBookScreen` (esta), `RecipeBook` (livro), `BookType_<tipo>`, `BookIng_<ingrediente>`, `Title_<1 a 5>`,
## `TotalMade`, `Best_<n>`, `BookSeeAll`, `BookNext`, `BookPrev`, `BookBack`, `BookDish_<tipo>_<ingredientes>` (metas `known`, `dish`),
## `BookDishBowl`, `BookDishName`, `BookNeed_<item>`, `BookQueue`, `BookCookTogether`, `BookFetch`, `BookInvent`, `BookClueGo`, `BookSay`.

const KEY := "recipe_book"
const WIDE := 360.0
const MIN_TALL := 737.0
const RACK_H := 90.0
const CRATE_H := 194.0
const BOTTOM := 276.0  # prateleira e caixa, até a barra
const RISE := [0.25, 1.14, 0.45, 1.0]
const AWAY := [0.5, 0.0, 0.8, 0.6]
const UI := "res://assets/sprites/ui/"
const WOOD := Color("6a3214")

static var _current: RecipeBookPanel
static var _last := "papinha"  # o tipo em que a pessoa parou

var kind := "papinha"
var items: Array = []  # ingredientes escolhidos na caixa
var at := 0  # folha dupla
var dish_id := ""  # receita aberta
var closing := false
var pages: BookPages
var celebrating := false

var _main: Control
var _over_kitchen := false
var _arrived := false
var _bar_seen := false
var _dirty := false
var _run := 0
var _time := 0.0
var _v := Vector2(WIDE, 780)
var _box_y := 426.0
var _pending: Dictionary = {}  # tipo -> quantos pratos o Livro já tinha mostrado
var _fresh: Dictionary = {}  # pratos novos desta visita (com a flor)

var _anim := HomeAnim.new()
var _canvas := Control.new()
var _rack := Control.new()
var _types := CardPager.new()
var _crate := Control.new()
var _goods := CardPager.new()
var _bar := Control.new()
var _tabs: Dictionary = {}
var _fx := KitchenFx.new()
var _say_box: Panel
var _say_text: Label
var _veil := Control.new()  # no meio da festa, um toque em qualquer lugar pula para o fim
var _prev: Button
var _next: Button
var _all: Button
var _back: Button


# --- Abrir e fechar -------------------------------------------------------------------------------

## `focus`: "" (a abertura), "secrets" (a receita secreta com pista), um tipo ("sopinha"), "list" (todas as receitas) ou o id de um
## prato ("papinha:cenoura+batata"). Devolve a tela, ou null sem a casca do jogo.
static func open(focus: String = "") -> RecipeBookPanel:
	var tree := Engine.get_main_loop() as SceneTree
	var main := tree.root.find_child("Main", true, false) as Control
	if main == null:
		return null
	if is_instance_valid(_current):
		_current.close(true)
	if not (CookPanel.current() is KitchenPanel):
		CookPanel.close_current(true)
	NotebookScreen.close_current(true)
	FramePanel.close_current(true)
	ActionTray.close_current(true)
	Events.sheet_close_requested.emit()
	var panel := RecipeBookPanel.new()
	panel.name = "RecipeBookScreen"
	_current = panel
	panel._build(main, focus)
	return panel


static func current() -> RecipeBookPanel:
	return _current if is_instance_valid(_current) and not _current.closing else null


static func close_current(immediate: bool = false) -> void:
	var panel := current()
	if panel != null:
		panel.close(immediate)


## Já cobriu a cozinha (ela para de desenhar e de andar até o livro fechar).
static func covering() -> bool:
	return current() != null and _current._arrived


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
	name = "RecipeBookClosing"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	_veil.show()
	_anim.run(&"away", 230, func(p: float) -> void:
		pages.position.y = _book_y() - 40.0 * p
		_rack.position.y = _box_y + 240.0 * p
		_crate.position.y = _box_y + RACK_H + 6.0 + 240.0 * p
		modulate.a = 1.0 - p * p, AWAY, 0.0, queue_free)


func _links() -> Array:
	return [[Events.state_changed, _on_state], [Events.sheet_requested, _on_sheet], [Events.world_requested, _on_world], [Events.screen_requested, _on_screen]]


func _hold_shell() -> void:
	for link: Array in _links():
		(link[0] as Signal).connect(link[1])
	_main.call("set_row2_blocker", KEY, true)
	_main.call("set_tabs_down", true)
	_main.call("set_hud_hidden", KEY, true)
	var pill := _main.find_child("WorldBar", true, false) as CanvasItem
	if pill != null:
		_bar_seen = pill.visible
		pill.hide()


func _release_shell(immediate: bool, leaving: bool = false) -> void:
	for link: Array in _links():
		if (link[0] as Signal).is_connected(link[1]):
			(link[0] as Signal).disconnect(link[1])
	BookDish.release()
	if not is_instance_valid(_main) or _main.is_queued_for_deletion():
		return
	var kitchen := CookPanel.current() is KitchenPanel
	_main.call("set_row2_blocker", KEY, false)
	_main.call("set_hud_hidden", KEY, false)
	if kitchen:
		return  # quem devolve a casca é a cozinha, quando fechar
	_pause_screens(false, leaving)
	_main.call("set_tabs_down", false, immediate)
	var pill := _main.find_child("WorldBar", true, false) as CanvasItem
	if pill != null and _bar_seen:
		pill.show()


## Com o livro cobrindo tudo, as telas de trás não desenham nem andam.
func _pause_screens(on: bool, later: bool = false) -> void:
	var screens := _main.get_node_or_null("Layout/Screens") as Control if is_instance_valid(_main) else null
	if screens == null or screens.visible != on:
		return
	var mode := Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	if later:
		screens.set_deferred("visible", not on)
		screens.set_deferred("process_mode", mode)
	else:
		screens.visible = not on
		screens.process_mode = mode


func _exit_tree() -> void:
	if not closing:
		closing = true
		_release_shell(true, true)
	if _current == self:
		_current = null


func _on_world(_world: String, _place: String) -> void:
	close(true)


func _on_screen(_screen: StringName) -> void:
	close(true)


func _on_sheet(_title: String, _content: Control) -> void:
	close(true)


func _on_state() -> void:
	_dirty = true


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not closing:
		get_viewport().set_input_as_handled()
		back()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not closing and is_inside_tree():
		back()


## Voltar: da receita para a folha dela; do filtro para a abertura; da abertura, sai do livro.
func back() -> void:
	if celebrating:
		_skip()
	elif dish_id != "" or not items.is_empty():
		_step_back()
	else:
		close()


# --- Montagem -------------------------------------------------------------------------------------

func _build(main: Control, focus: String) -> void:
	_main = main
	_over_kitchen = CookPanel.current() is KitchenPanel
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents = true
	z_as_relative = false
	z_index = 7
	add_child(_anim)
	add_child(_canvas)
	_canvas.name = "Canvas"
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	GameState.sync_recipe_titles()
	_find_news()
	_seed(focus)
	main.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hold_shell()
	_main.call("recipe_book_opened")
	GameState.note_screen_opened("recipes")  # conta `open:recipes` (passo do capítulo 8)
	_dirty = false
	_layout()
	resized.connect(_layout)
	_enter()


## Compara com a última visita: o que foi feito desde então entra com festa.
func _find_news() -> void:
	for type_id: String in BookModel.types():
		var count := BookModel.count(type_id)
		var shown := GameState.recipe_shown(type_id)
		if shown < 0 or shown > count:
			GameState.mark_recipe_shown(type_id, count)
		elif shown < count:
			_pending[type_id] = shown
			for dish: Dictionary in (BookModel.shelf(type_id).made as Array).slice(0, count - shown):
				_fresh[str(dish.id)] = true


func _seed(focus: String) -> void:
	var open_types := BookModel.types()
	kind = _last if _last in open_types else open_types[0]
	if focus == "secrets":
		var secret := BookModel.secret_now()
		if secret != "" and secret.get_slice(":", 0) in open_types:
			focus = secret
	if focus in open_types:
		kind = focus
	elif focus.contains(":") and not BookModel.find(focus).is_empty():
		kind = focus.get_slice(":", 0)
		dish_id = focus
	elif focus in ["list", "can", "new"]:
		at = 1
	elif not _pending.is_empty():
		var newest := -1
		for type_id: String in _pending:
			var order := int(BookModel.shelf(type_id).made[0].order)
			if order > newest:
				newest = order
				kind = type_id


## Refaz a tela no tamanho de agora (poucas vezes: ao abrir e se a janela mudar).
func _layout() -> void:
	if closing or size.x < 1.0 or size.y < 1.0:
		return
	var again := pages != null
	_run += 1
	celebrating = false
	_anim.clear()
	for node: Node in _canvas.get_children():
		_canvas.remove_child(node)
		if node not in [_rack, _types, _crate, _goods, _bar, _fx, _veil]:
			node.queue_free()
	var zoom := minf(size.x / WIDE, size.y / MIN_TALL)
	_v = size / zoom
	_canvas.scale = Vector2.ONE * zoom
	_canvas.size = _v
	_box_y = _v.y - 78.0 - BOTTOM
	_make_place()
	if not again:
		_make_rack()
		_make_crate()
		_make_bar()
	for part: Control in [_rack, _crate]:
		_canvas.add_child(part)
	_make_book()  # por cima da sombra da prateleira
	_canvas.add_child(_bar)
	_place_parts()
	_fx.name = "Air"
	_fx.size = _v
	_canvas.add_child(_fx)
	_make_say()
	_veil.name = "Veil"
	_veil.size = _v
	if not _veil.gui_input.is_connected(_on_veil):
		_veil.gui_input.connect(_on_veil)
	_canvas.add_child(_veil)
	_veil.hide()
	pages.show_now(_spread())
	_fill_types()
	_fill_goods(true)
	_sync_arrows()


func _make_place() -> void:
	var place := SeedBox.pic(_canvas, load(UI + "cook_together/v3/kitchen.png") as Texture2D, Rect2(), "Backdrop")
	place.stretch_mode = TextureRect.STRETCH_SCALE
	var tall := place.texture.get_height() / float(place.texture.get_width())
	var wide := maxf(_v.x, _v.y / tall)
	place.size = Vector2(wide, wide * tall)
	place.position = Vector2((_v.x - wide) / 2.0, minf(0.0, _box_y - 84.0 - 334.0 * wide / WIDE))
	NotebookKit.fill(_canvas, NotebookKit.fade("recipe_dim", [Color(0.27, 0.12, 0.04, 0.44), Color(0.27, 0.12, 0.04, 0.22), Color(0.23, 0.09, 0.02, 0.44)], [0.0, 0.4, 1.0], Vector2(0.5, 0), Vector2(0.5, 1)),
		Rect2(0, 0, _v.x, _box_y + 8.0), "Dim")


func _book_y() -> float:
	return 22.0 if _v.y > 740.0 else 12.0


func _make_book() -> void:
	pages = BookPages.new()
	pages.position = Vector2(_v.x / 2.0 - BookPages.SPINE, _book_y())
	_canvas.add_child(pages)
	pages.build(_anim, _box_y - _book_y() + 8.0)
	pages.swiped.connect(func(dir: int) -> void: step(dir))
	var bottom := pages.size.y
	_prev = _round("BookPrev", Rect2(2, bottom - 45.0, 46, 46), -1, func() -> void: step(-1))
	_all = _button("BookSeeAll", Rect2(136, bottom - 42.0, 218, 41), func() -> void: step(1))
	var plate := KitchenRecipe.Plate.new()
	_all.add_child(plate)
	plate.dress(KitchenFx.art(HomeUi.DIR + "mission_go.png"), _all.size)
	NotebookKit.text(_all, "Ver todas as receitas", Rect2(8, -2, 172, 41), [16, 15, 14], Color("fffbe9"), "Caption", 1, 0, Color("8a3c02"), 5)
	_next = _round("BookNext", Rect2(314, bottom - 45.0, 46, 46), 1, func() -> void: step(1))
	_back = _round("BookBack", Rect2(0, 8, 48, 48), -1, _step_back)


func _button(node_name: String, box: Rect2, action: Callable) -> Button:
	var button := NotebookKit.tap(pages, node_name, box, Callable())
	button.pressed.connect(func() -> void:
		if not pages.dragged and not pages.busy() and not celebrating:
			Haptics.tap()
			action.call())
	return button


## Botão redondo com a setinha.
func _round(node_name: String, box: Rect2, dir: int, action: Callable) -> Button:
	var button := _button(node_name, box, action)
	NotebookKit.pic(button, KitchenFx.art(UI + "recipe_book/rb_tab.png"), Rect2(3, 3, box.size.x - 6.0, box.size.y - 6.0), "Disc")
	var line := Line2D.new()
	var c := box.size / 2.0 + Vector2(dir, -1)
	line.points = PackedVector2Array([c + Vector2(-4 * dir, -8), c + Vector2(4 * dir, 0), c + Vector2(-4 * dir, 8)])
	line.width = 4.4
	line.default_color = WOOD
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.antialiased = true
	button.add_child(line)
	return button


func _make_rack() -> void:
	_rack.name = "BookTypes"
	_rack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	NotebookKit.fill(_rack, NotebookKit.fade("recipe_rack", [Color(0.22, 0.08, 0.02, 0.0), Color(0.22, 0.08, 0.02, 0.62), Color(0.19, 0.07, 0.01, 0.8)], [0.0, 0.45, 1.0], Vector2(0.5, 0), Vector2(0.5, 1)),
		Rect2(-6, -34, 10, 78), "Shade")
	var wood := NotebookKit.pic(_rack, KitchenFx.art(UI + "recipe_book/rack.png"), Rect2(-6, 38, 10, 50), "Wood")
	wood.stretch_mode = TextureRect.STRETCH_TILE
	wood.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_types.cols = 5
	_types.rows = 1
	_types.gap = 0.0
	_types.prefix = "BookType_"
	_types.maker = func() -> PageCard: return BookCards.Bowl.new(_types.card_size)
	_types.tapped.connect(func(id: String) -> void: open_type(id))
	_rack.add_child(_types)


func _make_crate() -> void:
	_crate.name = "BookGoods"
	_crate.mouse_filter = Control.MOUSE_FILTER_STOP
	_crate.size = Vector2(356, CRATE_H)
	var wood := SeedBox.pic(_crate, SeedBox.art("box2"), Rect2(0, 0, 356, CRATE_H), "Wood")
	wood.stretch_mode = TextureRect.STRETCH_SCALE
	_goods.cols = 5
	_goods.rows = 3
	_goods.gap = 2.6
	_goods.centered = true
	_goods.card_size = Vector2(63.5, 47)
	_goods.prefix = "BookIng_"
	_goods.maker = func() -> PageCard: return BookCards.Good.new(_goods.card_size)
	_goods.tapped.connect(pick)
	_goods.dots_y = 140.0
	_crate.add_child(_goods)


func _make_bar() -> void:
	_bar.name = "KitchenTabs"
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art := SeedBox.pic(_bar, HomeUi.tex("tabbar"), Rect2(), "Board")
	art.stretch_mode = TextureRect.STRETCH_SCALE
	for data: Dictionary in KitchenPanel.kitchen_tabs():
		var id := str(data.id)
		var button := NotebookKit.tap(_bar, str(data.node), Rect2(0, 3, 70, 74), _on_tab.bind(id))
		_tabs[id] = KitchenPanel.tab_face(button, data)
		(_tabs[id].on as Control).visible = id == "book"
		(_tabs[id].off as Control).visible = id != "book"
		button.set_meta("selected", id == "book")
	if _tabs.has("skills"):
		_tabs.skills.seal.call("show_fresh", KitchenSkills.unseen() != "")


func _place_parts() -> void:
	_rack.position = Vector2(0, _box_y)
	_rack.size = Vector2(_v.x, RACK_H)
	(_rack.get_node("Shade") as Control).size.x = _v.x + 12.0
	(_rack.get_node("Wood") as Control).size.x = _v.x + 12.0
	_types.card_size = Vector2((_v.x - 12.0) / 5.0, RACK_H - 2.0)
	_types.position = Vector2(0, -CardPager.TOP)
	_types.size = Vector2(_v.x, RACK_H + CardPager.TOP)
	_types.dots_y = RACK_H - 14.0
	(_types.get_node("View") as Control).clip_contents = false  # o brilho do escolhido passa da prateleira
	_types.layout()
	_crate.position = Vector2(_v.x / 2.0 - 178.0, _box_y + RACK_H + 6.0)
	_bar.position = Vector2(0, _v.y - 78.0)
	(_bar.get_node("Board") as Control).size = Vector2(_v.x, 112)
	var gap := minf(104.0, (_v.x - 8.0) / _tabs.size())
	var i := 0
	for id: String in _tabs:
		var button := _tabs[id].button as Button
		button.size.x = minf(KitchenPanel.TAB_W, gap)
		button.pivot_offset = button.size / 2.0
		button.position.x = _v.x / 2.0 + (i - (_tabs.size() - 1) / 2.0) * gap - button.size.x / 2.0
		(_tabs[id].face as Control).position.x = (button.size.x - KitchenPanel.TAB_W) / 2.0
		i += 1


func _make_say() -> void:
	_say_box = NotebookKit.panel(_canvas, Rect2(0, 0, 200, 36), NotebookKit.paper(Color("fff7e8"), 18, WOOD, 3), "BookSay")
	_say_text = NotebookKit.text(_say_box, "", Rect2(0, 0, 200, 34), [16, 15, 14], Color("5a2c12"), "BookSayText")
	_say_box.modulate.a = 0.0


# --- Chegada --------------------------------------------------------------------------------------

func _enter() -> void:
	if Motion.reduced:
		_settle()
		return
	var top := _book_y()
	_anim.run(&"come", 180, func(p: float) -> void: modulate.a = p, HomeAnim.EASE_OUT)
	_anim.run(&"book", 480, func(p: float) -> void:
		pages.position.y = top + 80.0 * (1.0 - p)
		pages.scale = Vector2.ONE * (0.86 + 0.14 * p), RISE, 40.0)
	_anim.run(&"rack", 420, func(p: float) -> void: _rack.position.y = _box_y + 220.0 * (1.0 - p), RISE, 40.0)
	_anim.run(&"crate", 440, func(p: float) -> void: _crate.position.y = _box_y + RACK_H + 6.0 + 220.0 * (1.0 - p), RISE, 0.0)
	if not _over_kitchen:
		_anim.run(&"bar", 400, func(p: float) -> void: _bar.position.y = _v.y - 78.0 + 130.0 * (1.0 - p), RISE, 60.0)
	_types.enter(0.16)
	_goods.enter(0.12)
	_pour_in(0.5)
	_anim.run(&"settled", 640, func(_p: float) -> void: pass, HomeAnim.LINEAR, 0.0, _settle)


func _settle() -> void:
	_arrived = true
	_pause_screens(true)
	_look_ahead()
	if _pending.has(kind) and dish_id == "" and at == 0:
		_celebrate()


## O caldo sobe até o título de agora cada vez que a abertura aparece.
func _pour_in(delay: float = 0.0) -> void:
	var tube := pages.spread.tube
	if tube == null or Motion.reduced:
		return
	var goal := tube.fill
	move(&"pour", 800, tube, func(node: BookSpread.Tube, p: float) -> void: node.fill = goal * p, HomeAnim.EASE_IN_OUT, delay * 1000.0)


# --- O que mostra ---------------------------------------------------------------------------------

## Quantos pratos do tipo já estão no livro (os novos só contam depois da festa).
func _count(type_id: String) -> int:
	return int(_pending.get(type_id, BookModel.count(type_id)))


func _per_spread() -> int:
	return BookSpread.rows_in(pages.tall) * BookSpread.COLS * 2


## Os pratos das folhas: os feitos (o mais novo antes) e, no que sobra da última folha, os que faltam, a lápis.
func dishes() -> Array:
	var data := BookModel.shelf(kind)
	var list := BookModel.with(data.made, items)
	var per := _per_spread()
	return list + BookModel.with(data.ideas, items).slice(0, per - list.size() % per)


func _first_list() -> int:
	return 0 if not items.is_empty() else 1  # com ingrediente escolhido não há abertura


func spreads() -> int:
	return _first_list() + maxi(1, ceili(dishes().size() / float(_per_spread())))


func _spread() -> BookSpread:
	var view := {"type": kind, "items": items, "fresh": _fresh, "count": _count(kind)}
	if dish_id != "":
		var dish := BookModel.find(dish_id)
		view.merge({"kind": "dish", "dish": dish, "clue_text": _clue(str(dish.get("clue", ""))).get("text", "")})
	elif at < _first_list():
		var gifts := {}
		for title in range(1, 6):
			var gift := GameState._named_book_recipe(RecipeTitles.gift(kind, title))
			if not gift.is_empty():
				var record := GameState.dish_record(GameState.dish_key(kind, gift.ingredients))
				gifts[title] = record.is_empty() or str(record.get("source", "")) == "title"
		var best := BookModel.best(kind)
		view.merge({"kind": "home", "gifts": gifts, "total": BookModel.total(kind) - _news_made(), "favorite": BookModel.favorite(kind),
			"best": best + (BookModel.shelf(kind).ideas as Array).slice(0, 5 - best.size())})
	else:
		var per := _per_spread()
		view.merge({"kind": "list", "dishes": dishes().slice((at - _first_list()) * per, (at - _first_list() + 1) * per)})
		if not items.is_empty():
			view.count = BookModel.with(BookModel.shelf(kind).made, items).size()
	var spread := BookSpread.new(view, pages)
	spread.acted.connect(_on_act)
	return spread


func _news_made() -> int:
	var sum := 0
	if _pending.has(kind):
		for dish: Dictionary in (BookModel.shelf(kind).made as Array).slice(0, BookModel.count(kind) - int(_pending[kind])):
			sum += int(dish.made)
	return sum


func _fill_types() -> void:
	var list: Array[Dictionary] = []
	for type_id: String in BookModel.types():
		var count := _count(type_id)
		list.append({"id": type_id, "name": str(RecipeTitles.of(type_id).name), "title": RecipeTitles.level(type_id, count), "count": count,
			"selected": type_id == kind, "fresh": _pending.has(type_id) and type_id != kind})
	_types.fill(list)
	_types.show_id(kind)


func _fill_goods(fresh: bool = false) -> void:
	var list: Array[Dictionary] = []
	var data := BookModel.shelf(kind)
	var all: Array = (data.made as Array) + (data.ideas as Array)
	for ingredient: String in BookModel.pantry(kind):
		var on := ingredient in items
		list.append({"id": ingredient, "name": str(DishRules.ingredient(ingredient).name), "part": BookModel.painted(kind, ingredient), "selected": on,
			"faded": not on and not items.is_empty() and BookModel.with(all, items + [ingredient]).is_empty()})
	var rows := ceili(minf(list.size(), 15.0) / 5.0)
	_goods.position = Vector2(4, 9.0 + (3 - rows) * 24.0)
	_goods.size = Vector2(348, 168)
	_goods.fill(list, fresh)
	_goods.layout()


## Só aparece a seta de quem tem para onde ir.
func _sync_arrows() -> void:
	var here := at
	var last := spreads() - 1
	if dish_id != "":
		var ids := dishes().map(func(dish: Dictionary) -> String: return str(dish.id))
		here = ids.find(dish_id)
		last = ids.size() - 1 if here >= 0 else -1
	for pair: Array in [[_prev, here > 0], [_next, here < last], [_all, dish_id == "" and items.is_empty() and at == 0], [_back, dish_id != "" or not items.is_empty()]]:
		var button: Button = pair[0]
		var on: bool = pair[1] and not celebrating
		button.mouse_filter = Control.MOUSE_FILTER_PASS if on else Control.MOUSE_FILTER_IGNORE
		button.set_meta("on", on)
		if not is_inside_tree() or not _arrived or Motion.reduced:
			button.modulate.a = 1.0 if on else 0.0
		else:
			_anim.to(button, ^"modulate:a", 1.0 if on else 0.0, 180.0)


## Deixa prontos os desenhos das folhas vizinhas.
func _look_ahead() -> void:
	var list := dishes()
	var per := _per_spread()
	var ahead: Array = []
	if dish_id == "":
		var now := at - _first_list()
		for sheet: int in [now + 1, now, now - 1]:
			if sheet >= 0:
				ahead.append_array(list.slice(sheet * per, (sheet + 1) * per))
	BookDish.prepare(ahead, items)


# --- Andar pelo livro -------------------------------------------------------------------------------

## Animação de uma peça que pode sair no meio (a folha virou): `step(peça, p)` só roda enquanto ela existe.
func move(key: Variant, ms: float, piece: Object, step_to: Callable, curve: Array = HomeAnim.EASE_OUT, delay: float = 0.0) -> void:
	var id := piece.get_instance_id()
	_anim.run(key, ms, func(p: float) -> void:
		var alive := instance_from_id(id)
		if alive != null: step_to.call(alive, p), curve, delay)


func _free() -> bool:
	return not closing and not celebrating and not pages.busy()


func _go(dir: int, done: Callable = Callable()) -> void:
	_last = kind
	pages.turn(_spread(), dir, func() -> void:
		_look_ahead()
		if done.is_valid(): done.call())
	if dish_id == "" and at < _first_list():
		_pour_in(0.16)
	_sync_arrows()


## Tocar numa tigela da prateleira: a abertura daquele tipo.
func open_type(id: String) -> void:
	if not _free():
		return
	Haptics.tap()
	var card := _types.card(id)
	if card != null:
		card.squash()
	var same := id == kind
	if same and items.is_empty() and at == 0 and dish_id == "":
		return
	var order := BookModel.types()
	var dir := (1 if order.find(id) > order.find(kind) else -1) if not same else -1
	kind = id
	items = []
	at = 0
	dish_id = ""
	_fill_types()
	_fill_goods(not same)
	if not same:
		_goods.enter(0.02)
	_go(dir, func() -> void:
		if _pending.has(kind) and not closing:
			_celebrate())


func open_dish(id: String) -> void:
	if _free() and id != dish_id:
		Haptics.tap()
		dish_id = id
		_go(1)


## Vira a folha (ou passa para a receita vizinha).
func step(dir: int) -> void:
	if not _free():
		return
	if dish_id != "":
		var ids := dishes().map(func(dish: Dictionary) -> String: return str(dish.id))
		var next := ids.find(dish_id) + dir
		if dish_id in ids and next >= 0 and next < ids.size():
			dish_id = ids[next]
			_go(dir)
			return
	elif at + dir >= 0 and at + dir < spreads():
		at += dir
		_go(dir)
		return
	Motion.shake(pages)


func _step_back() -> void:
	if not _free():
		return
	if dish_id == "":
		items = []
		at = 0
	else:
		var ids := dishes().map(func(dish: Dictionary) -> String: return str(dish.id))
		if at > 0 or not items.is_empty():
			at = _first_list() + maxi(0, ids.find(dish_id)) / _per_spread()
		dish_id = ""
	_fill_goods()
	_go(-1)


## Escolher um ingrediente na caixa deixa no livro só os pratos que levam ele.
func pick(id: String) -> void:
	if not _free():
		return
	var card := _goods.card(id)
	var on := id in items
	var next := items.filter(func(other: String) -> bool: return other != id) if on else items + [id]
	var data := BookModel.shelf(kind)
	if not on and BookModel.with((data.made as Array) + (data.ideas as Array), next).is_empty():
		Haptics.error()
		card.wiggle()
		return
	Haptics.tap()
	card.squash()
	items = next
	at = 0
	dish_id = ""
	_fill_goods()
	pages.show_now(_spread())
	_pop_cells()
	_sync_arrows()
	_look_ahead()
	_pour_in()


func _pop_cells() -> void:
	if Motion.reduced:
		return
	var i := 0
	for id: String in pages.spread.cells:
		var button: Button = pages.spread.cells[id]
		move([button.get_instance_id(), "pop"], 260, button, func(node: Button, p: float) -> void: node.scale = Vector2.ONE * (0.5 + 0.5 * p), RISE, i * 16.0)
		i += 1


func _on_tab(id: String) -> void:
	if closing:
		return
	if celebrating:
		_skip()
	Haptics.tap()
	match id:
		"book":
			open_type(kind)
		"out":
			var kitchen := CookPanel.current() as KitchenPanel
			if kitchen != null:
				kitchen.visible = true
				kitchen.close(true)
			close()
		"cook": _to_kitchen("")
		"invent": _to_kitchen("invent")
		"skills": _to_kitchen("skills")


## Volta à cozinha que está por baixo, ou abre a da Casa.
func _to_kitchen(focus: String) -> void:
	var kitchen := CookPanel.current() as KitchenPanel
	if kitchen == null:
		RecipeBookUi.open_kitchen(focus)
		return
	close(focus.begins_with("together:"))
	kitchen.go_focus(focus)


# --- Uma receita ------------------------------------------------------------------------------------

func _on_act(what: String, value: Variant) -> void:
	if not _free():
		return
	match what:
		"dish": open_dish(str(value))
		"title":
			Haptics.tap()
			NotebookKit.squash(pages.spread.rows[int(value)].bowl, 1.12)
		"cook": _cook()
		"together": _to_kitchen("together:" + str(BookModel.find(dish_id).key))
		"invent":
			var known := pages.spread.art.shown
			_to_kitchen("invent" if known.is_empty() else "invent:" + DishRules.key_of(kind, known))
		"fetch": KitchenPanel.go_fetch(str(value))
		"clue": Places.go(_clue(str(BookModel.find(dish_id).clue)).go)


## O próximo pedaço de uma receita secreta: onde ele está e o caminho até lá.
func _clue(id: String) -> Dictionary:
	if id == "":
		return {}
	var secret := GameState.recipe_secret(id)
	if (secret.next as Dictionary).is_empty():
		return {"text": str(secret.hint.label), "go": secret.hint.go}
	return {"text": str(secret.next.label), "go": secret.next.go}


func _cook() -> void:
	var dish := BookModel.find(dish_id)
	var error: String = GameState.cook(str(dish.recipe)) if str(dish.recipe) != "" else GameState.cook_known_dish(str(dish.key))
	if error != "":
		Haptics.error()
		say(error)
		Motion.shake(pages.spread.go)
		return
	Haptics.success()
	var icon := _tabs.cook.icon as Control
	_fx.toss(BookDish.plate(dish), _middle(pages.spread.art), _tab_point("cook"), {"px": 74.0, "end": 0.6, "turn": 0.0, "up": 110.0, "ms": 620.0}, func() -> void:
		if closing: return
		_anim.run(&"tab_pop", 300, func(p: float) -> void: icon.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.4, 1.0], [0.8, 1.3, 1.0], p)))
		_fx.sparks(_tab_point("cook"), 7, 30.0))
	say("Foi para o fogão!")


func _tab_point(id: String) -> Vector2:
	return _middle(_tabs[id].icon)


## Meio de uma peça, na conta da tela de 360.
func _middle(node: Control) -> Vector2:
	return _canvas.get_global_transform().affine_inverse() * (node.get_global_transform() * (node.size / 2.0))


func say(text: String) -> void:
	var plan := HomeText.fit(_say_text, text, 300.0, [16, 15, 14] as Array[int], 1)
	var wide := float(plan.width) + 36.0
	_say_box.size = Vector2(wide, 36)
	_say_text.size = Vector2(wide, 34)
	_say_box.position = Vector2((_v.x - wide) / 2.0, _box_y - 26.0)
	if Motion.reduced:
		_say_box.modulate.a = 1.0
		return
	_anim.run(&"say", 1800, func(p: float) -> void:
		_say_box.modulate.a = float(HomeAnim.keys([0.0, 0.08, 0.86, 1.0], [0.0, 1.0, 1.0, 0.0], p))
		_say_box.position.y = _box_y - 26.0 + 14.0 * maxf(0.0, 1.0 - p * 9.0), HomeAnim.LINEAR)


func notice_line() -> float:
	return (_canvas.get_global_transform() * Vector2(0, _box_y - 8.0)).y


# --- A cada quadro ----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if closing:
		return
	if CookTogether.current() != null:
		close(true)
		return
	if not pages.busy():
		BookDish.step()
	if _dirty and _free():
		_refresh()
	if Motion.reduced:
		return
	_time += minf(delta, 0.05)
	pages.spread.alive(_time)
	# Uma onda passa pelas tigelas e pelos ingredientes: um balança de cada vez, os outros descansam.
	var k := 0
	for pager: CardPager in [_types, _goods]:
		for id: String in pager.ids():
			var card := pager.card(id)
			var art: Control = card.get("bowl") if pager == _types else card.get("art")
			if art != null:
				var u := fposmod(_time * 0.15 - k * 0.06, 1.0) / 0.3
				art.rotation = sin(u * TAU) * pow(sin(u * PI), 2.0) * 0.09 if u < 1.0 else 0.0
			k += 1
	if bool(_next.get_meta("on", false)) and not _next.button_pressed:
		(_next.get_child(1) as Node2D).position.x = maxf(0.0, sin(_time * 3.0)) * 2.5
	var go := pages.spread.go
	if go != null and not go.button_pressed:
		go.scale = Vector2.ONE * (1.0 + maxf(0.0, sin(_time * 2.6)) * 0.022)


## Algo mudou no jogo com o livro aberto (um prato foi para o fogão, chegou um ingrediente).
func _refresh() -> void:
	_dirty = false
	GameState.sync_recipe_titles()
	_find_news()
	if dish_id != "" and BookModel.find(dish_id).is_empty():
		dish_id = ""
	if _pending.has(kind):
		_celebrate()
		return
	pages.show_now(_spread())
	_fill_types()
	_fill_goods()
	_sync_arrows()


# --- Prato novo -------------------------------------------------------------------------------------

func _on_veil(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and celebrating:
		_skip()


## Pula a festa: tudo já no estado certo.
func _skip() -> void:
	_run += 1
	celebrating = false
	_anim.clear()
	_fx.clear()
	_clear_ribbon()
	_pending.erase(kind)
	items = []
	at = 0
	dish_id = ""
	pages.finish()
	pages.scale = Vector2.ONE
	pages.position.y = _book_y()
	_say_box.modulate.a = 0.0
	pages.show_now(_spread())
	_end_party()


func _end_party() -> void:
	celebrating = false
	_veil.hide()
	_fill_types()
	_fill_goods()
	_sync_arrows()
	_look_ahead()


func _wait(seconds: float) -> void:
	if not Motion.reduced:
		await get_tree().create_timer(seconds).timeout


## O prato novo ganha cor na folha dele, a folha volta para a abertura e a conta anda.
func _celebrate() -> void:
	var was := int(_pending[kind])
	var dish: Dictionary = BookModel.shelf(kind).made[0]
	GameState.mark_recipe_shown(kind, BookModel.count(kind))
	_dirty = false
	if Motion.reduced:
		_pending.erase(kind)
		at = 0
		dish_id = ""
		items = []
		pages.show_now(_spread())
		_end_party()
		return
	_run += 1
	var run := _run
	celebrating = true
	_veil.show()
	_sync_arrows()
	items = []
	_fill_goods()
	BookDish.plate(dish)  # pronto antes da folha virar
	var turning := dish_id != str(dish.id)
	dish_id = str(dish.id)
	if turning:
		pages.turn(_spread(), 1)
		pages.spread.art.part = 0.0
		await _wait(0.5)
	else:
		pages.show_now(_spread())
		pages.spread.art.part = 0.0
	if run != _run or closing: return
	var spread := pages.spread
	spread.sides[1].modulate.a = 0.0
	spread.paint(self)
	await _wait(1.15)
	if run != _run or closing: return
	var middle := _middle(spread.art)
	Haptics.big()
	NotebookKit.squash(spread.art, 1.18)
	_fx.ring(middle, 70.0)
	_fx.sparks(middle, 18, 95.0)
	_ribbon(Vector2(_middle(spread.sides[0]).x, middle.y - 92.0), str(DishRules.type_def(kind).name) + (" nova!" if BookModel.feminine(kind) else " novo!"))
	move(&"receipt", 260, spread.sides[1], func(node: Control, p: float) -> void: node.modulate.a = p, HomeAnim.EASE_OUT, 200.0)
	await _wait(1.7)
	if run != _run or closing: return
	_clear_ribbon()
	at = 0
	dish_id = ""
	pages.turn(_spread(), -1)
	await _wait(0.55)
	if run != _run or closing: return
	_grow(run, was, dish)


## O prato cai no tubo, o caldo sobe, e os ingredientes dele ganham mais cor.
func _grow(run: int, was: int, dish: Dictionary) -> void:
	var spread := pages.spread
	var now := BookModel.count(kind)
	var level := RecipeTitles.level(kind, was)
	var up := RecipeTitles.level(kind, now) > level
	var tip := _canvas.get_global_transform().affine_inverse() * (spread.sides[0].get_global_transform() * spread.tube_tip(was))
	_fx.toss(BookDish.plate(dish), _middle(spread.sides[1]), tip, {"px": 104.0, "end": 0.22, "turn": 40.0, "up": 90.0, "ms": 700.0, "delay": 0.1})
	for id: String in dish.items:
		var card := _goods.card(id)
		if card != null:
			card.squash()
	await _wait(0.8)
	if run != _run or closing: return
	_pending.erase(kind)
	Haptics.success()
	_fx.sparks(tip, 10, 40.0)
	spread.sum.text = str(BookModel.total(kind))
	NotebookKit.squash(spread.sum, 1.5)
	_fill_types()
	_types.card(kind).squash()
	var from := spread.height_of(was)
	var to := spread.height_of(now)
	var next := RecipeTitles.level(kind, now)
	move(&"pour", 700.0 if up else 900.0, spread.tube, func(node: BookSpread.Tube, p: float) -> void: node.fill = lerpf(from, to, p), HomeAnim.EASE_IN_OUT if up else RISE)
	if next < 5:
		var bowl := spread.rows[next].bowl
		var painted := bowl.part
		var goal := RecipeTitles.to_next(kind, now)
		move(&"bowl", 700, bowl, func(node: InkPic, p: float) -> void: node.part = lerpf(painted, goal, p))
	if not up:
		spread.say_title(level, now)
		if level > 0: spread.say_title(level - 1, now)
		if next < 5: NotebookKit.squash(spread.rows[next].line, 1.3)
		await _wait(1.0)
		if run == _run and not closing: _end_party()
		return
	await _wait(0.7)
	if run != _run or closing: return
	_evolve(run, level, next, now)


## Título novo: a estrela acende, o cartão dourado sobe até ele e a tigela ganha cor.
func _evolve(run: int, before: int, level: int, now: int) -> void:
	var spread := pages.spread
	var row := spread.rows[level - 1]
	for i in range(before, level):
		spread.rows[i].light(true)
		var bowl := spread.rows[i].bowl
		var painted := bowl.part
		move([bowl.get_instance_id(), "ink"], 620, bowl, func(node: InkPic, p: float) -> void: node.part = lerpf(painted, 1.0, p), HomeAnim.EASE_IN_OUT)
	spread.spot.visible = true
	move(&"seat", 460, spread.spot, func(_node: Panel, p: float) -> void: spread.seat(lerpf(maxi(0, before - 1), level - 1, p)), RISE)
	await _wait(0.5)
	if run != _run or closing: return
	for i in 5:
		spread.say_title(i, now)
	var middle := _middle(row.bowl)
	Haptics.big()
	NotebookKit.squash(row.stop, 1.7)
	row.box.z_index = 1
	move(&"bowl_big", 900, row.bowl, func(node: InkPic, p: float) -> void: node.scale = Vector2.ONE * (1.0 + sin(p * PI) * 0.6), HomeAnim.LINEAR)
	_fx.ring(middle, 80.0)
	_fx.sparks(middle, 24, 110.0)
	_fx.sparks(_middle(_types.card(kind)), 14, 56.0)
	_types.card(kind).squash()
	_ribbon(Vector2(_v.x / 2.0, middle.y + (30.0 if middle.y < pages.position.y + 200.0 else -78.0)), "%s %s!" % [RecipeTitles.names()[level - 1], RecipeTitles.of(kind).of])
	var gifts := range(before + 1, level + 1).filter(func(title: int) -> bool: return bool(spread.view.gifts.get(title, false)))
	if gifts.is_empty():
		await _wait(1.7)
	else:
		await _wait(1.5)
		if run != _run or closing: return
		for i in range(before, level):
			if spread.rows[i].note != null: spread.rows[i].note.hide()
		_sync_all_button()
		_fx.toss(KitchenFx.art(UI + "missions/note.png"), middle, _middle(_all), {"px": 48.0, "turn": 0.0, "up": 70.0, "ms": 780.0})
		await _wait(0.8)
		if run != _run or closing: return
		NotebookKit.squash(_all, 1.12)
		_fx.sparks(_middle(_all), 14, 70.0)
		Haptics.success()
		say("Ganhou uma receita secreta!")
		await _wait(0.9)
	if run != _run or closing: return
	_clear_ribbon()
	_end_party()


func _sync_all_button() -> void:
	_anim.to(_all, ^"modulate:a", 1.0, 180.0)
	_anim.to(_next, ^"modulate:a", 1.0, 180.0)


func _ribbon(middle: Vector2, text: String) -> void:
	_clear_ribbon()
	var wide := NotebookKit.wide(text, 19) + 70.0
	var ribbon := NotebookKit.group(_canvas, "Ribbon", Rect2(clampf(middle.x - wide / 2.0, 4.0, _v.x - wide - 4.0), middle.y, wide, 52))
	_canvas.move_child(ribbon, _fx.get_index() + 1)
	NotebookKit.fill(ribbon, CookV2.tex("ribbon_new"), Rect2(0, 0, wide, 52), "Art")
	NotebookKit.text(ribbon, text, Rect2(16, 0, wide - 32.0, 33), [19, 18, 17, 16], Color.WHITE, "Text", 1, 0, Color("8a1f0a"), 5)
	move(&"ribbon", 420, ribbon, func(node: Control, p: float) -> void: node.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.6, 0.82, 1.0], [0.0, 1.2, 0.94, 1.0], p)))


func _clear_ribbon() -> void:
	var ribbon := _canvas.get_node_or_null("Ribbon")
	if ribbon != null:
		ribbon.name = "Leaving"
		ribbon.queue_free()
