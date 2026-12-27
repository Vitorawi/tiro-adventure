class_name NotebookScreen
extends Control
## O Caderno do Tiro, em tela cheia: o cantinho de leitura, o Tiro lendo em cima do livro redondo aberto na mesa, a caixa de
## cartões e a barra Mundo, Tiro, Ajuda e Sair. Uma regra só: colorido = já conhece, a lápis = ainda não. Tocar numa coisa abre
## a folha dela; coisa nova entra a lápis e a tinta chega na frente da pessoa. Plano em docs/plans/codex/README.md.

const WIDE := 360.0
const MIN_TALL := 560.0
const BAR := 74.0
const KEY := "notebook"
const TABS := [["mundo", "Mundo", "part_book.png"], ["tiro", "Tiro", "part_tiro.png"], ["ajuda", "Ajuda", "part_help.png"], ["sair", "Sair", ""]]
const GROUPS: Array[String] = ["truques", "roupas", "medalhas", "diario"]
const FLY_MAX := 3  # novidades que chegam voando, uma a uma; o resto já espera na bolinha

static var _current: NotebookScreen
static var _last_place := "horta"
static var _told: Dictionary = {}  # novidades que já chegaram voando desde que o jogo abriu

var closing := false
var tab := "mundo"
var place := "horta"
var group := "truques"
var view: Dictionary = {}
var room: NotebookRoom
var book: NotebookBook
var reader: NotebookReader
var tray: NotebookTray
var balloon: NotebookBalloon
var _main: Node
var _bar_seen := true  # a pílula do mundo estava à vista
var _zoom := 1.0
var _v := Vector2(360, 780)  # a tela na régua de 360
var _built := Vector2.ZERO
var _canvas: Control
var _stage: Control
var _desk: Control  # mesa, livro e Tiro andam juntos ao abrir
var _table: Control
var _bar: Control
var _air: KitchenFx
var _anim: HomeAnim
var _busy := false  # abrindo ou fechando: nada responde
var _side := 124.0  # largura do Tiro
var _book_y := 134.0
var _tray_y := 361.0
var _far := 0.0  # quanto a mesa desce com o livro fechado
var _tight := false  # o balão precisa do lugar dos bilhetes
var _dirty := false
var _check := 0.0
var _seen_sum := 0
var _serial := 0


# --- Abrir e fechar por fora ----------------------------------------------------------------------

## `where`: "" (a última folha), "place:<lugar>", "item:<id>", "tiro:<truques|roupas|medalhas|diario>[:<id>]" ou "help[:<ajuda>]".
static func open(where: String = "") -> void:
	if is_instance_valid(_current) and not _current.closing:
		_current.go(where)
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var host := tree.root.find_child("Main", true, false)
	if host != null and host.has_method("close_panels"):
		host.call("close_panels")
	CookPanel.close_current(true)
	Events.sheet_close_requested.emit()
	var fresh := NotebookModel.fresh()
	NotebookModel.note_opened()
	var screen := NotebookScreen.new()
	screen._main = host
	screen._aim(where, fresh)
	_current = screen
	(host if host != null else tree.current_scene).add_child(screen)


static func current() -> NotebookScreen:
	return _current if is_instance_valid(_current) and not _current.closing else null


static func close_current(immediate: bool = false) -> void:
	if is_instance_valid(_current):
		_current.close(immediate)


## Para onde ir quando ninguém pediu um lugar: a primeira folha com coisa nova, senão a última aberta.
func _aim(where: String, fresh: Array[String]) -> void:
	var parts := where.split(":", true, 2)
	tab = "mundo"
	match parts[0]:
		"place":
			place = parts[1]
		"item":
			if NotebookModel.place_of(parts[1]) != "":
				place = NotebookModel.place_of(parts[1])
				view = {"t": "item", "id": parts[1]}
		"tiro":
			tab = "tiro"
			group = parts[1] if parts.size() > 1 and parts[1] in GROUPS else "truques"
			view = _first_of(group)
			if parts.size() > 2:
				view.id = "#" + parts[2].trim_prefix("#") if group == "roupas" else parts[2]
		"help":
			tab = "ajuda"
			view = {"t": "demo", "id": parts[1] if parts.size() > 1 else str(Database.codex.helps[0].id)}
		_:
			place = _last_place
			var first := fresh.filter(func(id: String) -> bool: return NotebookModel.is_new(id))
			if not first.is_empty():
				place = NotebookModel.place_of(first[0])
	if NotebookModel.place(place).is_empty():
		place = "horta"
	if view.is_empty():
		view = {"t": "place", "id": place}


## Já aberto, outra porta pediu uma folha: vira até ela.
func go(where: String) -> void:
	if where == "" or _busy:
		return
	view = {}
	var before := tab
	_aim(where, [])
	_sync_tray(true)
	_mark_tab(before != tab)
	book.turn_to(view, 1)


func _first_of(which: String) -> Dictionary:
	match which:
		"roupas":
			return {"t": "wear", "id": NotebookTray.clothes()[0]}
		"medalhas":
			for row: Dictionary in NotebookModel.medals():
				if not row.done and not row.locked:
					return {"t": "medal", "id": str(row.id)}
			return {"t": "medal", "id": str(NotebookModel.medals()[0].id)}
		"diario":
			return {"t": "day", "id": "0"}
	return {"t": "trick", "id": NotebookTray.tricks()[0]}


# --- A casca ---------------------------------------------------------------------------------------

func _init() -> void:
	name = "NotebookScreen"
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents = true
	z_as_relative = false
	z_index = 7


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_anim = HomeAnim.new()
	add_child(_anim)
	_take_shell()
	_layout()
	resized.connect(_layout)
	Events.state_changed.connect(_on_state)
	Events.world_requested.connect(_on_world)
	Events.screen_requested.connect(_on_screen)
	Events.sheet_requested.connect(_on_sheet)
	_enter()


func _links() -> Array:
	return [[Events.state_changed, _on_state], [Events.world_requested, _on_world], [Events.screen_requested, _on_screen], [Events.sheet_requested, _on_sheet]]


func _take_shell() -> void:
	if _main == null:
		return
	if _main.has_method("set_row2_blocker"): _main.call("set_row2_blocker", KEY, true)
	if _main.has_method("set_tabs_down"): _main.call("set_tabs_down", true)
	if _main.has_method("set_hud_hidden"): _main.call("set_hud_hidden", KEY, true)
	var pill := _main.find_child("WorldBar", true, false) as CanvasItem
	if pill != null:
		_bar_seen = pill.visible
		pill.hide()


func _release_shell(immediate: bool, leaving: bool = false) -> void:
	for link: Array in _links():
		if (link[0] as Signal).is_connected(link[1]):
			(link[0] as Signal).disconnect(link[1])
	NotebookBook.dragging = false
	if not is_instance_valid(_main) or _main.is_queued_for_deletion():
		return
	_pause_screens(false, leaving)
	if _main.has_method("set_row2_blocker"): _main.call("set_row2_blocker", KEY, false)
	if _main.has_method("set_tabs_down"): _main.call("set_tabs_down", false, immediate)
	if _main.has_method("set_hud_hidden"): _main.call("set_hud_hidden", KEY, false)
	var pill := _main.find_child("WorldBar", true, false) as CanvasItem
	if pill != null:
		pill.visible = _bar_seen


## Com o caderno cobrindo tudo, as telas de trás não desenham nem andam.
func _pause_screens(on: bool, later: bool = false) -> void:
	var screens := _main.get_node_or_null("Layout/Screens") as Control if is_instance_valid(_main) else null
	if screens == null:
		return
	if later:
		screens.set_deferred("visible", not on)
		screens.set_deferred("process_mode", Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT)
	else:
		screens.visible = not on
		screens.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


func _on_world(_world: String, _place_id: String) -> void:
	close(true)


func _on_screen(_screen: StringName) -> void:
	close(true)


func _on_sheet(_title: String, _content: Control) -> void:
	close(true)


func _on_state() -> void:
	_dirty = true


func _exit_tree() -> void:
	if not closing:
		closing = true
		_release_shell(true, true)
	if _current == self:
		_current = null


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not closing and FishAlmanac.current() == null:
		get_viewport().set_input_as_handled()
		close()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not closing and FishAlmanac.current() == null:
		close()


# --- As peças ---------------------------------------------------------------------------------------

func _layout() -> void:
	if size.x < 10.0 or size.y < 10.0:
		return
	_zoom = minf(size.x / WIDE, size.y / MIN_TALL)
	_v = size / _zoom
	if _built.is_equal_approx(_v) and _canvas != null:
		_canvas.scale = Vector2.ONE * _zoom
		return
	var again := _canvas != null
	if again:
		_anim.clear()
		_canvas.queue_free()
		_canvas.name = "Leaving"
	_built = _v
	_canvas = NotebookKit.group(self, "Canvas", Rect2(Vector2.ZERO, _v))
	_canvas.pivot_offset = Vector2.ZERO  # amplia a partir do canto: pelo meio, a tela saía do lugar e sobrava uma faixa
	_canvas.scale = Vector2.ONE * _zoom
	_build()
	if again:
		_busy = false
		_pause_screens(true)
		_pose_open(1.0)
		book.show_now(view)


func _build() -> void:
	var tall := _v.y
	var rows := 3 if tall >= 752.0 else 2
	var card := 66.0 if tall < 600.0 else (71.0 if tall < 630.0 else 76.0)
	var tray_tall := NotebookTray.height_for(rows, card)
	_tray_y = tall - BAR - tray_tall + 3.0
	_side = minf(124.0, 100.0 + maxf(0.0, tall - MIN_TALL) * 0.2)
	var book_tall := clampf(_tray_y - _side * 0.73 + 5.0, 170.0, 228.0)
	_book_y = _tray_y - book_tall + 1.0
	var table_y := _book_y + minf(46.0, book_tall * 0.22)
	_far = maxf(0.0, minf(322.0 - table_y, (tall - book_tall - _side * 0.73 - 70.0) / 2.0))

	room = NotebookRoom.new()
	_canvas.add_child(room)
	room.layout(_v.x, table_y + _far + 14.0)
	_stage = NotebookKit.group(_canvas, "Stage", Rect2((_v.x - WIDE) / 2.0, 0, WIDE, tall))
	_desk = NotebookKit.group(_stage, "Desk", Rect2(0, 0, WIDE, tall))
	_build_table(table_y)
	book = NotebookBook.new()
	_desk.add_child(book)
	book.position = Vector2(1, _book_y)
	book.build(book_tall)
	book.beside = _beside
	book.acted.connect(_on_act)
	book.settled.connect(_on_settled)
	reader = NotebookReader.new()
	_desk.add_child(reader)
	reader.place(Rect2(6, _book_y + 9.0 - _side * NotebookReader.RATIO, _side, _side * NotebookReader.RATIO))
	reader.dress()
	tray = NotebookTray.new()
	_stage.add_child(tray)
	tray.position = Vector2(4, _tray_y)
	tray.build(rows, card)
	tray.placed.connect(_open_place)
	tray.grouped.connect(_open_group)
	tray.tapped.connect(_on_card)
	tray.helped.connect(_open_help)
	tray.doing.connect(_do_help)
	_sync_tray(false)
	balloon = NotebookBalloon.new()
	_stage.add_child(balloon)
	balloon.position = Vector2(11.0 + _side, _book_y - 46.0)
	balloon.room = WIDE - balloon.position.x - 8.0
	balloon.gone.connect(func() -> void: room.hush_notes(false))
	var note := minf(56.0, 46.0 + (tall - MIN_TALL) * 0.1)
	_tight = _book_y - 50.0 < 14.0 + note * 1.42
	room.fill_notes(NotebookModel.wanted(), note)
	room.noted.connect(_open_note)
	_build_reader_tap()
	_build_bar(tall)
	_air = KitchenFx.new()
	_air.name = "Air"
	_air.size = Vector2(WIDE, tall)
	_stage.add_child(_air)
	_seen_sum = _sum()


func _build_table(y: float) -> void:
	var over := (_v.x - WIDE) / 2.0
	_table = NotebookKit.group(_desk, "Table", Rect2(-over, y, _v.x, _v.y))
	var shade := NotebookKit.panel(_table, Rect2(0, 0, _v.x, 40), NotebookKit.paper(Color.TRANSPARENT, 0), "TableShade")
	var soft := shade.get_theme_stylebox("panel") as StyleBoxFlat
	soft.shadow_color = Color8(70, 30, 8, 115)
	soft.shadow_size = 12
	soft.shadow_offset = Vector2(0, -6)
	_planks(_table, Vector2.ZERO, "TableWood")
	# com a caixa no lugar, só estes três pedaços da mesa aparecem: em volta do livro e nas duas beiradas da caixa
	var edges := NotebookKit.group(_table, "TableEdges")
	var low := _tray_y + 34.0 - y
	var side := over + 28.0
	for box: Rect2 in [Rect2(0, 0, _v.x, low), Rect2(0, low, side, _v.y - low), Rect2(_v.x - side, low, side, _v.y - low)]:
		var cut := NotebookKit.group(edges, "Edge", box)
		cut.clip_contents = true
		_planks(cut, -box.position, "Wood")
	var lip := NotebookKit.fill(_table, NotebookKit.fade("lip", [Color(1.0, 0.79, 0.54, 0.75), Color(1.0, 0.79, 0.54, 0.0)] as Array[Color], [0.0, 1.0] as Array[float], Vector2(0, 0), Vector2(0, 1)), Rect2(0, 0, _v.x, 7), "TableLip")
	lip.stretch_mode = TextureRect.STRETCH_SCALE


## As tábuas da mesa, emendadas até embaixo.
func _planks(host: Node, at: Vector2, node_name: String) -> void:
	var wood := NotebookKit.fill(host, NotebookKit.art("table.webp"), Rect2(at, Vector2.ZERO), node_name)
	var k := _v.x / 800.0
	wood.stretch_mode = TextureRect.STRETCH_TILE
	wood.size = Vector2(800, (_v.y + 40.0) / k)
	wood.scale = Vector2.ONE * k


## O toque no Tiro. O pedaço de cima, à direita, é do primeiro bilhete pendurado: ele fica na frente.
func _build_reader_tap() -> void:
	var area := Rect2(10, reader.position.y + 4.0, _side - 8.0, _side * NotebookReader.RATIO - 12.0)
	if room.notes.is_empty():
		NotebookKit.tap(_desk, "ReaderTap", area, _poke_reader)
		return
	var note := room.notes[0]
	var cut := note.position.x - 2.0
	var low := maxf(area.position.y, note.position.y + note.size.y + 4.0)
	NotebookKit.tap(_desk, "ReaderTap", Rect2(area.position, Vector2(cut - area.position.x, area.size.y)), _poke_reader)
	if low < area.end.y:
		NotebookKit.tap(_desk, "ReaderTapSide", Rect2(cut, low, area.end.x - cut, area.end.y - low), _poke_reader)


func _build_bar(tall: float) -> void:
	_bar = NotebookKit.group(_canvas, "Bar", Rect2(0, tall - BAR, _v.x, BAR))
	var wood := NotebookKit.fill(_bar, HomeUi.tex("tabbar"), Rect2(-3, -4, _v.x + 6.0, 112), "Board")
	wood.stretch_mode = TextureRect.STRETCH_SCALE
	var step := (minf(_v.x, 420.0) - 16.0) / 4.0
	var from := (_v.x - step * 4.0) / 2.0
	for i in 4:
		var id := str(TABS[i][0])
		var button := NotebookKit.tap(_bar, "Tab_" + id, Rect2(from + i * step + (step - 78.0) / 2.0, 0, 78, BAR), _on_tab.bind(id))
		button.mouse_filter = Control.MOUSE_FILTER_STOP
		var disc := NotebookKit.group(button, "Disc", Rect2(12, -6, 54, 54))
		disc.pivot_offset = Vector2(27, 27)
		NotebookKit.fill(disc, _disc_art(false), Rect2(0, 0, 54, 54), "Off")
		NotebookKit.fill(disc, _disc_art(true), Rect2(-6.5, -5.5, 67, 66), "On")
		var icon := KitchenFx.art("res://assets/sprites/ui/kitchen/tab_out.png") if id == "sair" else NotebookKit.art(str(TABS[i][2]))
		NotebookKit.pic(disc, icon, Rect2(7.5, 7.5, 39, 39), "Icon")
		HomeUi.text(button, str(TABS[i][1]), Rect2(-8, 46, 94, 18), 14, NotebookKit.CREAM, Color("2c0f02"), 5, "Caption")
	_mark_tab(false)


static func _disc_art(on: bool) -> Texture2D:
	return KitchenFx.art("res://assets/sprites/ui/recipe_book/rb_tab%s.png" % ("_on" if on else ""))


func _mark_tab(animate: bool) -> void:
	for row: Array in TABS:
		var disc := _bar.get_node("Tab_%s/Disc" % row[0]) as Control
		var on := str(row[0]) == tab
		(disc.get_node("On") as Control).visible = on
		(disc.get_node("Off") as Control).visible = not on
		var big := Vector2.ONE * (1.1 if on else 1.0)
		var y := -8.0 if on else -6.0
		if animate and not Motion.reduced:
			NotebookKit.ease_to(disc, "scale", big, 0.32, NotebookKit.SPRING)
			NotebookKit.ease_to(disc, "position:y", y, 0.32, NotebookKit.SPRING)
		else:
			disc.scale = big
			disc.position.y = y


func _sync_tray(animate: bool) -> void:
	match tab:
		"mundo":
			tray.show_world(place, str(view.id) if view.t == "item" else "", animate)
		"tiro":
			tray.show_tiro(group, str(view.id), animate)
		"ajuda":
			tray.show_help(_help_index(), animate)


# --- Abrir e fechar -------------------------------------------------------------------------------

func _pose_open(p: float) -> void:
	_desk.position.y = _far * (1.0 - p)
	book.position.x = 1.0 - 89.5 * (1.0 - p)
	reader.position.x = 6.0 + (180.0 - 6.0 - _side / 2.0) * (1.0 - p)
	book.set_open(p)
	# com o livro aberto e a caixa no lugar, a mesa atrás dela e a parede atrás do livro não aparecem: não são pintadas
	var still := p >= 1.0
	_table.get_node("TableWood").visible = not still
	_table.get_node("TableEdges").visible = still
	room.trim(_table.position.y + 12.0 if still else 0.0)


func _enter() -> void:
	reader.rest("look")
	if Motion.reduced or DisplayServer.get_name() == "headless" and not has_meta("film"):
		_pause_screens(true)
		_pose_open(1.0)
		book.show_now(view)
		book.page.enter(book.anim)
		_after(view)
		_news()
		return
	_busy = true
	book.show_now(view)
	_pose_open(0.0)
	tray.position.y = _v.y + 40.0
	_bar.position.y = _v.y + 40.0
	room.hush_notes(true, 1.0)
	_canvas.modulate.a = 0.0
	_anim.run("fade", 200, func(p: float) -> void: _canvas.modulate.a = p, HomeAnim.EASE_OUT, 0, func() -> void: _pause_screens(true))
	_later(520, _unfold)


func _unfold() -> void:
	reader.react("wow", 900)
	_anim.run("open", 860, func(p: float) -> void: _pose_open(2.0 * p * p if p < 0.5 else 1.0 - pow(-2.0 * p + 2.0, 2.0) / 2.0), HomeAnim.LINEAR, 0, func() -> void:
		_pose_open(1.0)
		_busy = false
		book.page.enter(book.anim)
		reader.react("happy", 1200, false)
		_after(view)
		_later(420, _news))
	_slide(tray, _v.y + 40.0, _tray_y, 520, [0.25, 1.25, 0.45, 1.0], 380)
	_slide(_bar, _v.y + 40.0, _v.y - BAR, 460, NotebookKit.RISE, 460)
	_later(200, func() -> void:
		room.hush_notes(false, 1.0)
		room.drop_notes(200))


func _slide(node: Control, from: float, to: float, ms: float, curve: Array, delay_ms: float = 0.0) -> void:
	_anim.run("slide_" + node.name, ms, func(p: float) -> void: node.position.y = lerpf(from, to, p), curve, delay_ms)


func close(immediate: bool = false) -> void:
	if closing:
		return
	closing = true
	_last_place = place
	if _current == self:
		_current = null
	_release_shell(immediate)
	if immediate or Motion.reduced or not is_inside_tree() or _busy:
		if is_inside_tree():
			get_parent().remove_child(self)
		queue_free()
		return
	_leave_stage()
	book.finish_turn()
	balloon.hush()
	_busy = true
	room.hush_notes(true, 320)
	reader.rest("look")
	reader.react("blink", 900, false)
	_slide(tray, _tray_y, _v.y + 40.0, 320, NotebookKit.AWAY)
	_slide(_bar, _v.y - BAR, _v.y + 40.0, 260, NotebookKit.AWAY)
	_anim.run("open", 560, func(p: float) -> void:
		var q := 1.0 - p
		_pose_open(2.0 * q * q if q < 0.5 else 1.0 - pow(-2.0 * q + 2.0, 2.0) / 2.0), HomeAnim.LINEAR, 60)
	_anim.run("fade", 220, func(p: float) -> void: modulate.a = 1.0 - p, HomeAnim.EASE_IN, 560, queue_free)


## Vai embora sem segurar o dedo de ninguém: o jogo de trás já responde.
func _leave_stage() -> void:
	name = "NotebookLeaving"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mute(self)


func _mute(node: Node) -> void:
	for child: Node in node.get_children():
		if child is Control:
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_mute(child)


## Fecha rápido e leva ao lugar.
func _depart(target: Dictionary) -> void:
	if _busy or closing or target.is_empty():
		return
	var page := PetNotebook.where(str(target.get("notebook", "")))
	if page != "":
		go(page)
		return
	var to := TrickUi.lesson_target() if target.has("tricks") else target
	closing = true
	_last_place = place
	if _current == self:
		_current = null
	_release_shell(true)
	_leave_stage()
	Places.go(to)
	if Motion.reduced or not is_inside_tree():
		queue_free()
		return
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "modulate:a", 0.0, 0.24)
	tween.tween_property(_canvas, "position:y", 60.0, 0.24).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.chain().tween_callback(queue_free)


# --- Ajudantes -------------------------------------------------------------------------------------

func _later(ms: float, action: Callable) -> void:
	_serial += 1
	_anim.run("later_%d" % _serial, ms, func(_p: float) -> void: pass, HomeAnim.LINEAR, 0, func() -> void:
		if not closing:
			action.call())


func _say(words: String, ms: float = 2600.0) -> void:
	if words == "" or closing:
		return
	balloon.say(words, ms)
	if _tight:
		room.hush_notes(true)


func _line(key: String) -> String:
	return NotebookModel.line(key)


## Onde está uma peça, na régua do palco.
func _where(node: Control) -> Vector2:
	return _stage.get_global_transform().affine_inverse() * (node.get_global_transform() * (node.size / 2.0))


func _spot() -> Vector2:
	return book.position + book.spot()


func _sum() -> int:
	var total := 0
	for id: String in NotebookModel.all():
		total += (2 if NotebookModel.known(id) else 0) + (1 if GameState.notebook.shown.has(id) else 0)
	return total


func _process(delta: float) -> void:
	_check -= delta
	if not _dirty or _check > 0.0 or _busy or closing or book == null or book.turning():
		return
	_check = 0.5
	_dirty = false
	var now := _sum()
	if now != _seen_sum:
		_seen_sum = now
		tray.refresh()


# --- Virar as folhas ------------------------------------------------------------------------------

## Um número para cada folha: quem vem antes e quem vem depois.
func _rank(which: Dictionary) -> int:
	match str(which.get("t", "")):
		"place":
			return NotebookModel.places().find(NotebookModel.place(which.id)) * 200
		"item":
			var home := NotebookModel.place(NotebookModel.place_of(which.id))
			return NotebookModel.places().find(home) * 200 + 1 + (home.get("items", []) as Array).find(which.id)
		"trick":
			return 9000 + NotebookTray.tricks().find(str(which.id))
		"wear":
			return 9200 + NotebookTray.clothes().find(str(which.id))
		"day":
			return 9500 + int(str(which.id))
	return 9800 + _index_of(str(which.get("id", "")))


## A folha vizinha, para passar com o dedo: cada lugar e, em seguida, as coisas dele. No Tiro, as do grupo aberto.
func _beside(dir: int) -> Dictionary:
	if _busy or closing:
		return {}
	match str(view.t):
		"place", "item":
			var places := NotebookModel.places()
			var at := places.find(NotebookModel.place(place))
			var items: Array = places[at].items
			var i: int = (items.find(view.id) if view.t == "item" else -1) + dir
			if i >= 0 and i < items.size():
				return {"t": "item", "id": items[i]}
			if i == -1:
				return {"t": "place", "id": place}
			at += dir
			if at < 0 or at >= places.size():
				return {}
			return {"t": "place", "id": places[at].id} if dir > 0 else {"t": "item", "id": (places[at].items as Array).back()}
		"trick":
			return _step(NotebookTray.tricks(), dir)
		"wear":
			return _step(NotebookTray.clothes(), dir)
		"day":
			var next := int(str(view.id)) + dir
			return {"t": "day", "id": str(next)} if next >= 0 and next < NotebookTray.diary().size() else {}
		"demo":
			var k := _index_of(str(view.id)) + dir
			return {"t": "demo", "id": str(Database.codex.helps[k].id)} if k >= 0 and k < (Database.codex.helps as Array).size() else {}
	return {}


func _step(list: Array[String], dir: int) -> Dictionary:
	var i := list.find(str(view.id)) + dir
	return {"t": view.t, "id": list[i]} if i >= 0 and i < list.size() else {}


## Abre uma folha. A mesma de novo só dá um pulinho.
func _show(next: Dictionary) -> bool:
	if NotebookPage.same(next, view):
		if book.page != null and book.page.figure != null:
			_poke(_spot())
		return false
	var dir := 1 if _rank(next) >= _rank(view) else -1
	view = next
	book.turn_to(next, dir)
	return true


func _on_settled(which: Dictionary, by_finger: bool) -> void:
	view = which
	if by_finger:
		match str(which.t):
			"place":
				place = str(which.id)
				_say(_line("page") % str(NotebookModel.place(place).get("of", "")))
				reader.react("happy", 1300)
			"item":
				place = NotebookModel.place_of(str(which.id))
				_say(_phrase(str(which.id)), 3000)
				reader.react("wow" if NotebookModel.is_new(str(which.id)) else ("happy" if NotebookModel.known(str(which.id)) else "think"), 1500)
			"demo":
				_say(str(Database.codex.helps[_index_of(str(which.id))].say), 6000)
			_:
				reader.react("happy", 1300)
		_sync_tray(true)
	_after(which)


## Folha à vista: se a coisa é nova, a tinta chega agora.
func _after(which: Dictionary) -> void:
	if which.t not in ["item", "wear"]:
		return
	var id := str(which.id)
	if not NotebookModel.is_new(id):
		return
	var page := book.page
	page.paint(book.anim, func() -> void:
		if closing or not is_instance_valid(page):
			return
		_air.splash(_spot(), NotebookKit.GOLD, 9)
		_air.sparks(_spot(), 9, 62.0)
		_coloured(id))


## A tinta secou: a flor cai, o cartão ganha cor e o anel do lugar cresce.
func _coloured(id: String) -> void:
	NotebookModel.mark_shown([id])
	_seen_sum = _sum()
	tray.refresh()
	var home := NotebookModel.place_of(id)
	var have := NotebookModel.count(home)
	reader.react("laugh", 1900)
	_say(_line("place_done") if have.x == have.y else "Agora são %d de %d!" % [have.x, have.y])


func _phrase(id: String) -> String:
	var known := NotebookModel.known(id)
	if NotebookModel.is_new(id):
		return _line("new")
	match id[0]:
		"@": return _line("person" if known else "stranger")
		"#": return _line("mine" if known else "want")
	var ways := NotebookModel.origins(id)
	var words := str(ways[0].say) if not ways.is_empty() else ""
	return words if words != "" else _line("any")


# --- Tocar -----------------------------------------------------------------------------------------

func _on_card(id: String) -> void:
	if _busy or closing:
		return
	if tab == "mundo":
		_open_item(id, tray.card(id))
		return
	match group:
		"truques":
			tray.mark(id)
			var ok := GameState.trick_level(id) > 0 or GameState.progress.tricks.has(id)
			reader.react("happy" if ok else "think", 1700)
			_say(_line("trick") if ok else _line("trick_yard" if GameState.trick_is_lesson(id) else "trick_later"))
			_show({"t": "trick", "id": id})
		"roupas":
			_open_item(id, tray.card(id), "wear")
		"medalhas":
			tray.mark(id)
			var won := bool(NotebookModel.medal(id).get("done", false))
			reader.react("happy" if won else "think", 1700)
			_say(_line("medal" if won else "medal_later"))
			_show({"t": "medal", "id": id})
		"diario":
			tray.mark(id)
			reader.react("laugh", 1600)
			_say(_line("diary"))
			_show({"t": "day", "id": id})


func _open_item(id: String, from: Control = null, kind: String = "item") -> void:
	if _busy or closing:
		return
	if kind == "item" and NotebookModel.place_of(id) == "":
		return
	var next := {"t": kind, "id": id}
	var known := NotebookModel.known(id)
	var fresh := NotebookModel.is_new(id)
	if NotebookPage.same(next, view) or (view.t == kind and str(view.id) == id):
		_poke(_spot())
		return
	var start := _where(from) if from != null else Vector2.INF
	if kind == "item":
		var moved := tab != "mundo"
		tab = "mundo"
		place = NotebookModel.place_of(id)
		tray.show_world(place, id)
		if moved:
			_mark_tab(true)
	else:
		tray.mark(id)
	_say(_phrase(id), 3000)
	if fresh:
		reader.react("wow", 2400)
	else:
		reader.react("read", 640, false)
		_later(660, func() -> void: reader.react("happy" if known else "think", 1500))
	_show(next)
	if start != Vector2.INF and known and not fresh and not Motion.reduced and book.page.figure != null:
		_fly_in(id, start)


## O desenho sai do cartão e cai na folha enquanto ela vira.
func _fly_in(id: String, from: Vector2) -> void:
	var page := book.page
	var figure := page.figure.get_parent() as Control
	figure.modulate.a = 0.0
	_air.toss(NotebookModel.picture(id), from, _spot(), {"ms": 520.0, "px": page.wide, "start": 0.42, "end": 1.0, "up": 54.0, "turn": 14.0}, func() -> void:
		if not is_instance_valid(figure) or closing:
			return
		figure.modulate.a = 1.0
		NotebookKit.squash(figure)
		_air.sparks(_spot(), 7, 50.0))


func _open_place(id: String) -> void:
	if _busy or closing:
		return
	var again: bool = place == id and str(view.t) == "place"
	place = id
	tray.show_world(id, "")
	var have := NotebookModel.count(id)
	reader.react("happy" if have.x > 0 else "think", 1400)
	_say(_place_line(id, have))
	if again:
		book.page.enter(book.anim)
	else:
		_show({"t": "place", "id": id})


func _place_line(id: String, have: Vector2i) -> String:
	if NotebookModel.place_fresh(id): return _line("place_new")
	if have.x >= have.y: return _line("place_done")
	if have.x == 0: return _line("place_never")
	return _line("place_last") if have.y - have.x == 1 else _line("place_left") % (have.y - have.x)


func _open_group(id: String) -> void:
	if _busy or closing:
		return
	group = id
	var first := _first_of(id)
	reader.react("happy", 1400)
	_say(_line({"truques": "tricks", "roupas": "clothes", "medalhas": "medals", "diario": "diary"}[id]))
	tray.show_tiro(id, str(first.id))
	_show(first)


func _on_tab(id: String) -> void:
	if _busy or closing:
		return
	if id == "sair":
		NotebookKit.squash(_bar.get_node("Tab_sair/Disc") as Control)
		close()
		return
	if id == tab and id == "mundo":
		_open_place(place)
		return
	if id == tab:
		return
	tab = id
	_mark_tab(true)
	match id:
		"mundo":
			reader.react("happy", 1200)
			balloon.hush()
			tray.show_world(place, "")
			_show({"t": "place", "id": place})
		"tiro":
			_open_group(group)
			reader.react("laugh", 1500)
		"ajuda":
			_open_help(0)


func _help_index() -> int:
	return maxi(0, _index_of(str(view.get("id", "")))) if view.get("t") == "demo" else 0


func _index_of(help_id: String) -> int:
	var helps: Array = Database.codex.helps
	for i in helps.size():
		if str(helps[i].id) == help_id:
			return i
	return -1


func _open_help(index: int) -> void:
	if _busy or closing:
		return
	var data: Dictionary = Database.codex.helps[index]
	tray.show_help(index)
	reader.react("happy", 1500)
	_say(str(data.say), 6000)
	if not _show({"t": "demo", "id": str(data.id)}) and book.page.stage != null:
		book.page.stage.play()


func _do_help() -> void:
	var to: Dictionary = Database.codex.helps[_help_index()].to
	var shut := NotebookModel.closed(TrickUi.lesson_target() if to.has("tricks") else to)
	if shut != "":
		reader.react("think", 2200)
		_say(shut, 3200)
		return
	_depart(to)


func _open_note(id: String) -> void:
	if _busy or closing:
		return
	var ask: Dictionary = NotebookModel.wanted().get(id, {})
	_open_item(id, room.get_node("Notes/Note_" + id) as Control)
	if not ask.is_empty():
		_say("Eu quero muito isso!" if str(ask.npc) == "tiro" else "%s pediu isso!" % BagModel.who(str(ask.npc)), 3200)


func _poke(at: Vector2) -> void:
	if book.page != null and book.page.figure != null:
		NotebookKit.squash(book.page.figure.get_parent() as Control)
	_air.sparks(at, 7, 48.0)
	reader.react("laugh", 1200)


func _poke_reader() -> void:
	if _busy or closing:
		return
	reader.react(["laugh", "happy", "blink"][randi() % 3], 1300)
	_air.sparks(Vector2(6.0 + _side * 0.5, _book_y - _side * 0.45), 7, 54.0)
	var lines: Array = Database.codex.say.tap
	_say(str(lines[randi() % lines.size()]), 1800)


func _on_act(kind: String, value: Variant) -> void:
	if _busy or closing:
		return
	match kind:
		"go":
			_depart(value)
		"say":
			reader.react("point", 1900)
			_say(str(value), 3000)
		"item":
			_open_item(str(value))
		"use":
			_use(str(value))
		"way", "uses":
			var slot := "m" if kind == "way" else "g"
			var next := view.duplicate()
			next[slot] = int(view.get(slot, 0)) + 1
			view = next
			book.show_now(next)
		"wear":
			_wear(str(value))
		"trick":
			reader.react("laugh", 1500)
			if book.page.dog != null: book.page.dog.perform()
		"poke":
			_poke(_spot())
		"claim":
			_claim(str(value))
		"almanac":
			FishAlmanac.open(_main, str(value))


func _use(id: String) -> void:
	match id:
		"*tiro":
			reader.react("laugh", 1700)
			_say("Eu como tudinho!")
		"*cozinhar":
			_depart({"world": "house", "place": "stove"})
		_:
			_open_item(id)


## Veste ou tira: a roupa voa da folha até ele.
func _wear(id: String) -> void:
	var slot := str(Database.collections[id].slot)
	if str(GameState.progress.equipped.get(slot, "")) == id:
		GameState.unequip(slot)
		reader.dress()
		reader.react("blink", 1200)
		_say(_line("undressed"))
		_after_dress()
		return
	var problem := GameState.equip(id)
	if problem != "":
		reader.react("think", 1500)
		_say(problem)
		return
	reader.dress(id)
	reader.react("wow", 700, false)
	var piece := reader.piece_of(id)
	var land := func() -> void:
		if closing:
			return
		if is_instance_valid(piece):
			piece.show()
			_air.sparks(_where(piece), 9, 50.0)
		reader.react("happy", 1900)
		_say(_line("dressed"))
		_after_dress()
	if piece == null or Motion.reduced:
		land.call()
		return
	_air.toss(NotebookModel.picture("#" + id), _spot(), _where(piece), {"ms": 560.0, "px": piece.size.x, "start": 1.8, "end": 1.0, "up": 80.0, "turn": 20.0}, land)


func _after_dress() -> void:
	if not book.turning():
		book.show_now(view)
	tray.refresh()


func _claim(set_id: String) -> void:
	var problem := GameState.claim_find_set(set_id)
	if problem != "":
		reader.react("think", 1700)
		_say(problem)
		return
	Haptics.success()
	reader.react("laugh", 2000)
	_say("Oba, prêmio!")
	_air.sparks(book.position + Vector2(258, book.tall * 0.8), 12, 70.0)
	book.show_now(view)
	tray.refresh()


# --- Coisa nova chegando ---------------------------------------------------------------------------

## O que ele achou desde a última vez salta do livro e vai para a bolinha do lugar.
func _news() -> void:
	if closing or tab != "mundo":
		return
	var list := NotebookModel.fresh().filter(func(id: String) -> bool: return not _told.has(id))
	var first := GameState.notebook.opened <= 1
	for id: String in list:
		_told[id] = true
	if list.is_empty() or Motion.reduced:
		if first:
			_later(500, _teach)
		return
	reader.react("wow", 2300)
	_say(_line("found"))
	list = list.slice(0, FLY_MAX)
	for i in list.size():
		var id := str(list[i])
		var home := NotebookModel.place_of(id)
		var disc := tray.strip.disc(home)
		if disc == null:
			continue
		disc.mark(false, false)
		_later(420 + i * 330, _arrive.bind(id, home, i))
	if first:
		_later(2600 + list.size() * 330, _teach)


func _arrive(id: String, home: String, index: int) -> void:
	var picture := NotebookModel.picture(id)
	var out := Vector2(160 + index * 34, _book_y + book.size.y * 0.4)
	var pause := Vector2(150 + index * 74, _book_y + (book.tall + 33.0) * 0.45)
	_air.toss(picture, out, pause, {"ms": 420.0, "px": 66.0, "start": 0.3, "end": 1.0, "up": 46.0, "turn": 0.0}, func() -> void:
		if closing:
			return
		var still := NotebookKit.pic(_stage, picture, Rect2(pause - Vector2(33, 33), Vector2(66, 66)), "Arriving")
		_stage.move_child(still, _air.get_index())
		NotebookKit.squash(still, 1.22)
		_air.sparks(pause, 8, 50.0)
		_later(620, func() -> void:
			still.queue_free()
			_air.toss(picture, pause, tray.position + tray.disc_spot(home), {"ms": 480.0, "px": 66.0, "start": 1.0, "end": 0.5, "up": 30.0, "turn": 10.0}, func() -> void:
				var disc := tray.strip.disc(home) if tab == "mundo" and not closing else null
				if disc != null:
					NotebookKit.squash(disc)
					disc.mark(true, true)
				Haptics.tap())))


func _teach() -> void:
	if tab == "mundo" and not balloon.speaking():
		reader.react("happy", 2600)
		_say(_line("pencil"), 4200)
