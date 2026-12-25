class_name AlbumBook
extends Control
## O Álbum: um caderno em tela cheia, sem HUD nem abas (nó raiz `AlbumScreen`, abre por `AlbumScreen.open`).
## A primeira folha é a capa com o índice; depois vêm as páginas abertas e, no fim, a próxima que ainda não abriu.
## A página vira seguindo o dedo. Embaixo, uma faixa diz uma coisa só: foto nova para revelar, caixinha da página
## cheia ou o que fazer pela foto que falta, com um botão. Foto nova e foto grande moram no `AlbumCard`.
##
## "Início" volta de qualquer página para a capa.
##
## A aula (`lais_photo`) é a primeira foto: tocar nela, passar o dedo, espiar as quatro estrelas, melhorar e tentar a
## Sorte de presente (`AlbumCard._teach`) e vê-la colar na página. Até ela terminar nenhuma outra foto se revela (a trava
## é do `GameState.open_photo_card_error`, então vale de qualquer lugar do jogo).

const STRIP_Z := 1
const CLOSE_MS := 140.0
const SAY := {
	"pick": "Tirei fotos dele! Toque nesta.",
	"rub": "Ela está escondida! Passe o dedo na foto.",
	"page": "Encha a página e ganhe a caixinha!",
	"more": "Quer deixar uma foto mais bonita?",
	"index": "Toque numa página para abrir.",
	"done": "Página completa! Ficou linda.",
}

static var _current: AlbumBook

var k := 1.0
var views: Array = []
var cur := 0
var lesson := ""  ## "", "pick", "rub" ou "page"
var card := AlbumCard.new()
var strip := SpeakerStrip.new()
var _left := 0.0
var _main: Node
var _anim := HomeAnim.new()
var _pages := Control.new()
var _leaves: Array[Node2D] = []  ## a folha da vez e, virando, a vizinha
var _dir := 0
var _to := 0
var _turn := 0.0
var _busy := false
var _strip_box := Control.new()
var _prev: Button
var _next: Button
var _start: Button
var _dots := Control.new()
var _close: Button
var _hand := GuideHand.new()
var _party := Control.new()  ## confete e moedas da caixinha, por cima dela
var _box: MissionBox
var _box_page := -1
var _box_open := false
var _act := Callable()
var _chosen: Dictionary = {}  ## página -> foto que falta escolhida
var _press := Vector2.INF
var _dragged := false
var _speed := 0.0
var _last_x := 0.0
var _last_ms := 0
var _dirty := false
var _note: Tween
var _snap := false
var _taken := false
var _closing := false


static func current() -> AlbumBook:
	return _current if is_instance_valid(_current) and not _current.is_queued_for_deletion() and not _current._closing else null


## `target`: "" (a capa), id de página ou id de foto.
static func open(target: String = "") -> AlbumBook:
	var book := current()
	if book == null:
		var tree := Engine.get_main_loop() as SceneTree
		var host := tree.root.get_node_or_null("Main")
		if host == null: host = tree.current_scene if tree.current_scene != null else tree.root
		if host.has_method("close_panels"): host.call("close_panels")
		CookPanel.close_current(true)
		book = AlbumBook.new()
		book._main = host
		_current = book
		host.add_child(book)
	book.go(target)
	return book


func _init() -> void:
	name = "AlbumScreen"
	z_index = 4
	z_as_relative = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_anim)
	var back := ColorRect.new()
	back.name = "Table"
	back.color = Color("a8682f")
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	_pages.name = "Pages"
	_pages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pages.clip_contents = true
	add_child(_pages)
	_dots.name = "PageDots"
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dots)
	_strip_box.name = "AlbumStrip"
	_strip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip_box.add_child(strip)
	strip.action_pressed.connect(func(_kind: String) -> void:
		if not _busy and not card.busy and _act.is_valid(): _act.call())


func _ready() -> void:
	_prev = _arrow(true)
	_next = _arrow(false)
	_start = AlbumCard.tap_button(func() -> void: turn_to(0), "StartPage", Vector2(94, 46))
	add_child(_start)
	_close = AlbumCard.tap_button(close, "CloseAlbum", Vector2.ONE * 48.0)
	add_child(_close)
	add_child(card)
	add_child(_strip_box)
	add_child(_hand)
	_party.name = "Party"
	_party.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_party.z_index = MissionBox.Z + 1
	_party.z_as_relative = false
	add_child(_party)
	_hand.z_index = MissionBox.Z + 1
	_hand.z_as_relative = false
	card.revealed.connect(_paste)
	card.closed.connect(_card_closed)
	card.says.connect(func(words: String) -> void:
		_strip_box.visible = words != ""
		if words != "": _voice("lais", words))
	GameState.note_album_opened()
	_take_screen(true)
	_fit()
	resized.connect(_fit)
	Events.state_changed.connect(_on_state)
	Events.world_requested.connect(func(_world: String, _place: String) -> void: close(true))
	Events.screen_requested.connect(func(_screen: StringName) -> void: close(true))
	if not Motion.reduced:
		modulate.a = 0.0
		_anim.run(&"open", 180, func(p: float) -> void: modulate.a = p)


func _exit_tree() -> void:
	if _current == self: _current = null
	_take_screen(false)


## O caderno cobre tudo: as telas de trás param, e as folhas viram sem o encaixe em pixels inteiros do mundo.
func _take_screen(on: bool) -> void:
	if on == _taken: return  # já devolvida ao fechar: ao sair da árvore não mexe na tela que entrou no lugar
	_taken = on
	if on:
		_snap = get_viewport().snap_2d_transforms_to_pixel
		get_viewport().snap_2d_transforms_to_pixel = false
	else:
		get_viewport().snap_2d_transforms_to_pixel = _snap
	if not is_instance_valid(_main) or not _main.has_method("set_hud_hidden"): return
	_main.call("set_hud_hidden", "album", on)
	_main.call("set_tabs_hidden", "album", on)
	var screens := _main.get_node_or_null("Layout/Screens") as Control
	if screens != null:
		screens.visible = not on
		screens.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


func close(now := false) -> void:
	if _closing or (lesson != "" and not now): return
	_closing = true
	if card.mode != "": card.drop()
	_take_screen(false)
	if now or Motion.reduced:
		queue_free()
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anim.run(&"open", CLOSE_MS, func(p: float) -> void: modulate.a = 1.0 - p, HomeAnim.EASE, 0.0, queue_free)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_LEFT, KEY_RIGHT] and not _closing:
		var sheet := _main.get_node_or_null("Sheet") if is_instance_valid(_main) else null
		if sheet != null and bool(sheet.call("is_open")): return
		get_viewport().set_input_as_handled()
		if event.keycode == KEY_ESCAPE:
			back()
		elif card.mode == "" and lesson == "" and _box == null:
			turn_to(cur + (1 if event.keycode == KEY_RIGHT else -1))


## Voltar: fecha a foto grande; sem ela, o Álbum.
func back() -> void:
	if card.mode != "": card.close()
	elif _box == null: close()


# --- Montagem -----------------------------------------------------------------------------------------

func _arrow(left: bool) -> Button:
	var button := AlbumCard.tap_button(func() -> void: turn_to(cur + (-1 if left else 1)), "PrevPage" if left else "NextPage", Vector2.ONE * 48.0)
	add_child(button)
	return button


func at(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(_left + x * k, y * k, w * k, h * k)


func _fit() -> void:
	if size.x < 1.0: return
	k = minf(size.x / 360.0, size.y / 640.0)
	_left = (size.x - 360.0 * k) / 2.0
	var high := size.y / k
	_pages.position = Vector2(_left, 0)
	_pages.size = Vector2(360.0 * k, size.y)
	_strip_box.position = at(8, high - 122.0, 0, 0).position
	_strip_box.size = Vector2(344.0 * k, 60)
	strip.set_width(344.0 * k)
	for button: Button in [_prev, _next]:
		var spot := at(108 if button == _prev else 268, high - 52.0, 48, 48)
		button.position = spot.position
		button.size = spot.size
		for child in button.get_children(): child.free()
		var art := CookV2.contained(button, "arrow", spot.size / 2.0, 44.0 * k, "Art")
		art.pivot_offset = art.size / 2.0
		if button == _prev: art.scale.x = -1.0
	_draw_start(at(8, high - 51.0, 96, 46))
	var spot := at(308, 4, 48, 48)
	_close.position = spot.position
	_close.size = spot.size
	for child in _close.get_children(): child.free()
	CookV2.contained(_close, "close", spot.size / 2.0, 40.0 * k, "Art")
	_dots.position = at(154, high - 50.0, 0, 0).position
	card.fit(size, k, _left)
	if not views.is_empty(): _draw_page()


## "Início", com a casinha: volta para a capa e o índice.
func _draw_start(spot: Rect2) -> void:
	_start.position = spot.position
	_start.size = spot.size
	for child in _start.get_children(): child.free()
	AlbumPage.panel(_start, Rect2(0, 2 * k, spot.size.x, 42 * k), Color("fff6e4"), 21 * k, Color("6a3214"), 3 * k, "Pill")
	var house := HouseMark.new()
	house.name = "House"
	house.mouse_filter = Control.MOUSE_FILTER_IGNORE
	house.position = Vector2(11, 11) * k
	house.size = Vector2(24, 23) * k
	_start.add_child(house)
	HomeUi.text(_start, "Início", Rect2(36 * k, 2 * k, 52 * k, 41 * k), roundi(16.0 * k), Color("5a2c12"), Color.WHITE, 0, "Caption")


## As folhas de agora: capa (com duas páginas ou mais), as abertas e a próxima fechada.
func _list_views() -> Array:
	var open: Array = []
	for i in GameState.album_pages().size():
		if GameState.album_page_open(i): open.append(i)
	var list: Array = []
	if open.size() > 1 and lesson == "": list.append(AlbumPage.COVER)
	list.append_array(open)
	if AlbumPage.next_closed() >= 0: list.append(AlbumPage.LOCK)
	return list


func view() -> Variant:
	return views[cur] if cur < views.size() else AlbumPage.LOCK


func page() -> AlbumPage:
	return _leaves[0].get_child(0) as AlbumPage if not _leaves.is_empty() else null


func _leaf(index: int) -> Node2D:
	var leaf := Node2D.new()
	leaf.name = "Leaf"
	var what: Variant = views[index]
	leaf.add_child(AlbumPage.make(what, _pages.size, k, str(_chosen.get(what, "")) if what is int else ""))
	return leaf


func _clear_leaves() -> void:
	for leaf in _leaves:
		_pages.remove_child(leaf)
		leaf.queue_free()
	_leaves.clear()
	_dir = 0


## Refaz a folha da vez (o estado mudou) sem sair dela.
func _draw_page() -> void:
	var was: Variant = view() if not views.is_empty() else null
	views = _list_views()
	if was != null and was in views: cur = views.find(was)
	cur = clampi(cur, 0, views.size() - 1)
	_anim.stop(&"turn")
	_clear_leaves()
	var leaf := _leaf(cur)
	_pages.add_child(leaf)
	_leaves.append(leaf)
	_busy = false
	_dirty = false
	_sync_foot()
	_sync_strip()


func _on_state() -> void:
	if _closing: return
	if card.mode == "card":
		_dirty = true
		card.refresh()
	elif card.mode != "" or _busy or _box != null or lesson != "" or _dir != 0:
		_dirty = true
	else:
		_dirty = true
		_redraw_soon.call_deferred()


func _redraw_soon() -> void:
	if _dirty and not _closing and card.mode == "" and not _busy and _box == null and lesson == "" and _dir == 0: _draw_page()


func _sync_foot() -> void:
	var quiet := lesson != "" or card.mode != "" or _box != null
	_start.visible = not quiet and cur > 0 and views[0] is String and views[0] == AlbumPage.COVER
	_prev.visible = not quiet and cur > 0
	_next.visible = not quiet and cur < views.size() - 1
	_close.visible = not quiet
	_dots.visible = not quiet and views.size() > 1
	for child in _dots.get_children():
		_dots.remove_child(child)
		child.queue_free()
	if not _dots.visible: return
	var gap := minf(16.0, 100.0 / views.size())
	var side := minf(10.0, gap * 0.66)
	var x := 58.0 - ((views.size() - 1) * gap + side) / 2.0
	for i in views.size():
		var what: Variant = views[i]
		var color := Color("d9b98a")
		if i == cur: color = Color("7a3d18")
		elif what is int and _hot(int(what)): color = Color("e2503d")
		elif what is int and GameState.album_page_paid(int(what)): color = Color("8cb83e")
		var wide := side * (1.5 if i == cur else 1.0)
		AlbumPage.panel(_dots, Rect2((x + side / 2.0 - wide / 2.0) * k, (22.0 - wide / 2.0) * k, wide * k, wide * k), color, wide * k / 2.0, Color(), 0.0, "Dot_%d" % i)
		x += gap


## A página tem foto para revelar ou caixinha para abrir?
func _hot(index: int) -> bool:
	return _new_on(index).size() > 0 or (GameState.album_page_full(index) and not GameState.album_page_paid(index))


func _new_on(index: int) -> Array[String]:
	var result: Array[String] = []
	for id: Variant in GameState.album_pages()[index].photos:
		if GameState.photo_sealed(str(id)) > 0: result.append(str(id))
	return result


# --- A faixa: uma coisa por vez -----------------------------------------------------------------------

func _say(content: Dictionary, act := Callable()) -> void:
	_act = act
	_strip_box.visible = true
	strip.set_content(content)


func _voice(npc: String, text: String, button := "", act := Callable()) -> void:
	var content := NextStep.speaker(npc)
	content["text"] = text
	if button != "": content.merge({"btn": "go", "btn_text": button})
	_say(content, act)


func _gold(key: String, picture: Texture2D, text: String, button: String, act: Callable) -> void:
	_say({"key": key, "picture": picture, "gold": true, "text": text, "btn": "open", "btn_text": button, "tag": ""}, act)


func _sync_strip() -> void:
	if lesson != "" or card.mode != "" or _box != null: return
	var camera := AlbumPage.art("camera")
	var gift := load("res://assets/sprites/ui/missions/gift.png") as Texture2D
	var here: Variant = view()
	var fresh := -1
	var full := -1
	for i in views.size():
		if i == cur or not views[i] is int: continue
		if fresh < 0 and not _new_on(int(views[i])).is_empty(): fresh = i
		if full < 0 and GameState.album_page_full(int(views[i])) and not GameState.album_page_paid(int(views[i])): full = i
	if here is int:
		var index := int(here)
		var news := _new_on(index)
		if not news.is_empty():
			_gold("photo", camera, "%d fotos novas!" % news.size() if news.size() > 1 else "Foto nova!", "Revelar", _reveal.bind(news[0]))
			return
		if GameState.album_page_full(index) and not GameState.album_page_paid(index):
			_gold("gift", gift, "Página cheia!", "Abrir", _open_box)
			return
		var teach := GameState.album_lesson_photo()
		if GameState.album_stars_pending() and GameState.album_page_of(teach) == index:
			_voice("lais", SAY.more, "Ver", _open_card.bind(teach))
			return
	if fresh >= 0 and (not here is int or _missing(int(here)) == ""):
		_gold("photo", camera, "Tem foto nova!", "Ver", turn_to.bind(fresh))
		return
	if full >= 0 and (not here is int or _missing(int(here)) == ""):
		_gold("gift", gift, "Tem página cheia!", "Ver", turn_to.bind(full))
		return
	if here is String and here == AlbumPage.COVER:
		if GameState.album_stars_pending():
			_voice("lais", SAY.more, "Ver", _open_card.bind(GameState.album_lesson_photo()))
		else:
			_voice("lais", SAY.index)
		return
	if here is String:
		_say_closed()
		return
	var id := _missing(int(here))
	if id == "":
		_voice("lais", SAY.done)
		return
	_chosen[here] = id
	page().choose(id)
	var hint := GameState.photo_hint(id)
	var text := str(hint.text)
	var go: Dictionary = hint.go
	_voice(str(hint.who), text, "Ir" if not go.is_empty() else "", _leave_to.bind(go))
	if int(hint.need) > 1 and int(hint.need) > int(hint.have):
		var content := strip._latest.duplicate()
		content.merge({"need": int(hint.need), "have": int(hint.have)})
		strip.set_content(content)


## O que faz a próxima página abrir.
func _say_closed() -> void:
	var index := AlbumPage.next_closed()
	var needs: Dictionary = GameState.album_pages()[index].get("requirements", {}) if index >= 0 else {}
	if needs.has("growth"): _voice("lais", "Cuide dele para ele crescer!", "Ir", _leave_to.bind({"growth": true}))
	elif needs.has("owned"): _voice("lais", "Compre o sofá para a Casa.", "Ir", _leave_to.bind({"world": "house", "place": "buy:" + str(needs.owned[0])}))
	else: _voice("lais", "A história abre esta página.", "Ir", _leave_to.bind({"screen": "tasks"}))


## A foto que falta da vez nesta página: a que a pessoa tocou ou a primeira.
func _missing(index: int) -> String:
	var chosen := str(_chosen.get(index, ""))
	if chosen != "" and not GameState.album.has_photo(chosen): return chosen
	for id: Variant in GameState.album_pages()[index].photos:
		if not GameState.album.has_photo(str(id)): return str(id)
	return ""


func _leave_to(target: Dictionary) -> void:
	close(true)
	Places.go(target)


## Recado que passa sozinho e devolve a faixa ao que ela dizia.
func _note_then(content: Dictionary, seconds: float) -> void:
	if _note != null: _note.kill()
	_say(content)
	_note = create_tween()
	_note.tween_interval(seconds)
	_note.tween_callback(_sync_strip)


# --- Folhear ------------------------------------------------------------------------------------------

## Abre no lugar pedido: a capa, uma página ou uma foto (que se revela, ou abre grande, ou só é apontada).
func go(target: String = "") -> void:
	if card.mode != "": card.drop()
	if _start_lesson(): return
	views = _list_views()
	var index := -1
	var photo := ""
	for i in GameState.album_pages().size():
		var data: Dictionary = GameState.album_pages()[i]
		if str(data.id) == target: index = i
		elif target != "" and target in data.photos:
			index = i
			photo = target
	cur = 0
	if index in views:
		cur = views.find(index)
	elif target == "" and GameState.album_unlocked():
		# Foto nova esperando: já abre na página da mais nova.
		var newest := -1.0
		for i in views.size():
			if not views[i] is int: continue
			for id: String in _new_on(int(views[i])):
				var taken := float(GameState.album.photos[id].get("sealed_at", 0.0))
				if taken > newest:
					newest = taken
					cur = i
	if photo != "" and not GameState.album.has_photo(photo): _chosen[index] = photo
	_clear_leaves()
	_draw_page()
	if photo == "" or not index in views: return
	if GameState.photo_sealed(photo) > 0 and GameState.open_photo_card_error(photo) == "": _reveal.call_deferred(photo)
	elif GameState.photo_rarity(photo) > 0: _open_card.call_deferred(photo)


func turn_to(index: int) -> void:
	if _busy or _dir != 0 or lesson != "" or card.mode != "" or _box != null or index == cur or index < 0 or index >= views.size(): return
	_begin_turn(index)
	_end_turn(true, 0.0)


func _begin_turn(index: int) -> void:
	_dir = 1 if index > cur else -1
	_to = index
	var other := _leaf(index)
	_pages.add_child(other)
	if _dir > 0: _pages.move_child(other, 0)
	_leaves.append(other)
	_set_turn(0.0)


## A folha de cima gira na lombada (a borda esquerda) e a de baixo recebe a sombra dela.
func _set_turn(p: float) -> void:
	_turn = p
	var now := _leaves[0]
	var other := _leaves[1]
	var top := now if _dir > 0 else other
	var under := other if _dir > 0 else now
	var angle := (p if _dir > 0 else 1.0 - p) * PI / 2.0
	var wide := maxf(0.001, cos(angle))
	var lean := tan(deg_to_rad(-9.0 * sin(angle) * (1.0 - 0.35 * sin(angle))))
	top.transform = Transform2D(Vector2(wide, lean * wide), Vector2(0, 1), Vector2.ZERO)
	(top.get_child(0) as AlbumPage).set_shade(sin(angle) * 0.8)
	(under.get_child(0) as AlbumPage).set_shade(wide * 0.45)


func _end_turn(ok: bool, speed: float) -> void:
	_busy = true
	var from := _turn
	var to := 1.0 if ok else 0.0
	var ms := clampf(absf(to - from) * 430.0 / (1.0 + speed), 140.0, 430.0)
	_anim.run(&"turn", ms, func(p: float) -> void:
		if _dir != 0: _set_turn(lerpf(from, to, 1.0 - pow(1.0 - p, 2.4))), HomeAnim.LINEAR, 0.0, _turned.bind(ok))


func _turned(ok: bool) -> void:
	if _dir == 0: return
	var left := _leaves[1] if ok else _leaves[0]
	var gone := _leaves[0] if ok else _leaves[1]
	_pages.remove_child(gone)
	gone.queue_free()
	left.transform = Transform2D.IDENTITY
	(left.get_child(0) as AlbumPage).set_shade(0.0)
	_leaves = [left]
	_dir = 0
	_busy = false
	if ok:
		cur = _to
		Haptics.tap()
	if _dirty: _draw_page()
	else:
		_sync_foot()
		_sync_strip()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			_press = event.position
			_dragged = false
			_speed = 0.0
			_last_x = event.position.x
			_last_ms = Time.get_ticks_msec()
			return
		if not _press.is_finite(): return
		_press = Vector2.INF
		if _dir != 0 and not _busy: _end_turn(_turn > 0.32 or -_speed * _dir > 0.35, absf(_speed))
		elif not _dragged: tap(event.position)
	elif event is InputEventMouseMotion and _press.is_finite():
		accept_event()
		var away: Vector2 = event.position - _press
		var ms := Time.get_ticks_msec()
		_speed = lerpf(_speed, (event.position.x - _last_x) / k / maxf(1.0, ms - _last_ms), 0.5)
		_last_x = event.position.x
		_last_ms = ms
		if not _dragged and away.length() > 9.0 * k:
			_dragged = true
			var index := cur + (1 if away.x < 0.0 else -1)
			if not _busy and _dir == 0 and lesson == "" and _box == null and absf(away.x) > absf(away.y) and index >= 0 and index < views.size(): _begin_turn(index)
		if _dir != 0 and not _busy: _set_turn(clampf(-away.x * _dir / (250.0 * k), 0.0, 1.0))


## Toque na folha (`point` no Álbum).
func tap(point: Vector2) -> void:
	if _busy or _dir != 0 or _box != null or page() == null: return
	var hit := page().hit(point - _pages.position)
	if lesson != "":
		if lesson == "pick" and str(hit.get("photo", "")) == GameState.album_lesson_photo(): _lesson_rub()
		return
	if hit.has("tab"):
		turn_to(views.find(hit.tab))
	elif hit.has("lock"):
		(hit.lock as Padlock).rattle()
	elif hit.has("gift"):
		_tap_gift()
	elif hit.has("photo"):
		var id := str(hit.photo)
		if GameState.photo_sealed(id) > 0: _reveal(id)
		elif GameState.photo_rarity(id) > 0: _open_card(id)
		else:
			_chosen[view()] = id
			page().choose(id)
			_pop(page().tile(id), 1.05)
			_sync_strip()


func _tap_gift() -> void:
	var index := int(view())
	if GameState.album_page_paid(index): return
	if GameState.album_page_full(index):
		_open_box()
		return
	_pop(page().gift_node(), 1.12)
	var left: int = (GameState.album_pages()[index].photos as Array).size() - GameState.album_page_have(index)
	_note_then({"key": "gift", "picture": load("res://assets/sprites/ui/missions/gift.png"), "tint": NextStep.TIRO_TINT, "tag": "",
		"text": "Faltam %d fotos para abrir!" % left if left > 1 else "Falta 1 foto para abrir!"}, 2.0)


func _pop(node: Control, to: float) -> void:
	if node == null: return
	_anim.run("pop%d" % node.get_instance_id(), 300, func(p: float) -> void:
		if is_instance_valid(node): node.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.4, 0.75, 1.0], [1.0, to, 0.97, 1.0], p)))


# --- Foto grande --------------------------------------------------------------------------------------

## Onde a foto está na página (tela), sem a inclinação.
func _spot(id: String) -> Rect2:
	var found: Variant = page().spots.get(id) if page() != null else null
	if found == null: return Rect2(size / 2.0 - Vector2.ONE * 60.0, Vector2.ONE * 120.0)
	return Rect2((found as Rect2).position + _pages.global_position, (found as Rect2).size)


func _open_card(id: String) -> void:
	if _busy or card.mode != "" or GameState.photo_rarity(id) <= 0: return
	card.open_photo(id, _spot(id), id == GameState.album_lesson_photo() and GameState.album_stars_pending())
	_under_card(true)
	if card.lesson: _strip_box.visible = false


func _reveal(id: String) -> void:
	if _busy or card.mode != "": return
	var error := GameState.open_photo_card_error(id)
	if error != "":
		_voice("lais", error)
		return
	card.reveal(id, _spot(id), lesson != "")
	_under_card(true)


func _under_card(on: bool) -> void:
	_strip_box.visible = lesson != ""
	if on: _hand.rest()
	_sync_foot()


func _card_closed() -> void:
	_strip_box.visible = true
	_draw_page()


## A foto revelada voa da tela para o lugar dela na página e cola com a fita.
func _paste(id: String) -> void:
	var index := GameState.album_page_of(id)
	views = _list_views()
	if index in views: cur = views.find(index)
	_clear_leaves()
	var leaf := _leaf(cur)
	_pages.add_child(leaf)
	_leaves.append(leaf)
	_dirty = false
	var tile := page().tile(id)
	var inside := tile.get_node_or_null("Inside") as Control if tile != null else null
	if tile == null or inside == null:
		card.drop()
		_card_closed()
		return
	var pip := GameState.album_page_have(index) - 1
	page().set_pip(pip, false)
	tile.visible = false
	await card.land(_spot(id), tile.rotation_degrees)
	if _closing: return
	tile.visible = true
	card.drop()
	var tape := inside.get_node_or_null("Tape") as Control
	if tape != null:
		var home := tape.position
		_anim.run(&"tape", 300, func(p: float) -> void:
			if not is_instance_valid(tape): return
			tape.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.7, 1.0], [2.4, 0.92, 1.0], p))
			tape.modulate.a = float(HomeAnim.keys([0.0, 0.7, 1.0], [0.0, 1.0, 1.0], p))
			tape.position.y = home.y + float(HomeAnim.keys([0.0, 0.7, 1.0], [-26.0, 0.0, 0.0], p)) * k, HomeAnim.EASE_IN)
	_pop(inside, 1.04)
	Haptics.tap()
	await card._pause(300.0)
	if _closing or page() == null: return
	page().set_pip(pip, true)
	_pop(page().pip_node(pip), 1.6)
	if lesson != "":
		_lesson_page()
		return
	_sync_foot()
	_strip_box.visible = true
	_sync_strip()


# --- A caixinha da página cheia -------------------------------------------------------------------------

func _open_box() -> void:
	if _busy or _box != null or not view() is int or GameState.claim_album_page_error(int(view())) != "": return
	_box_page = int(view())
	_box_open = false
	_hand.rest()
	var gift := page().gift_node()
	_box = MissionBox.new()
	_box.honey()
	add_child(_box)
	_box.tapped.connect(_box_tapped)
	_strip_box.visible = false
	_sync_foot()
	gift.modulate.a = 0.0
	_box.come(Rect2(gift.global_position, gift.size))
	await card._pause(720.0)
	if _closing or _box == null: return
	_box.wait()
	_hand.tap(_box.centre)


func _box_tapped() -> void:
	if _box_open:
		_box_done()
		return
	_box_open = true
	_hand.rest()
	var coins := int(GameState.album_page_rewards().get("coins", 0))
	_box.open()
	GameState.claim_album_page(_box_page)
	_party.move_to_front()
	AlbumCard.confetti(_party, size, 34, k)
	AlbumCard.loot(_party, coins, Vector2(size.x / 2.0, _box.centre().y - 190.0 * k), k)
	await card._pause(2300.0)
	if not _closing and _box != null and _box_open: _box_done()


func _box_done() -> void:
	var box := _box
	_box = null
	box.leave()
	get_tree().create_timer(0.4).timeout.connect(box.queue_free)
	_strip_box.visible = true
	_draw_page()
	_pop(page().gift_node(), 1.4)


# --- A aula ---------------------------------------------------------------------------------------------

## A primeira foto ainda espera? A Laís mostra. Quem já a revelou e fechou o jogo no meio não repete o gesto: a aula das
## estrelas continua de onde parou, pelo convite da faixa.
func _start_lesson() -> bool:
	var photo := GameState.album_lesson_photo()
	if GameState.album_tutorial_done() or not GameState.album.has_photo(photo): return false
	if GameState.photo_rarity(photo) > 0:
		GameState.finish_album_tutorial()
		return false
	if GameState.open_photo_card_error(photo) != "": return false
	lesson = "pick"
	views = _list_views()
	cur = maxi(0, views.find(GameState.album_page_of(photo)))
	_draw_page()
	_voice("lais", SAY.pick)
	_hand.tap(func() -> Vector2: return _spot(photo).get_center() + Vector2(0, 10.0 * k))
	return true


func _lesson_rub() -> void:
	lesson = "rub"
	_voice("lais", SAY.rub)
	_reveal(GameState.album_lesson_photo())
	_strip_box.visible = true


func _lesson_page() -> void:
	lesson = "page"
	_voice("lais", SAY.page)
	_pop(page().gift_node(), 1.5)
	await card._pause(750.0)
	if _closing: return
	_pop(page().gift_node(), 1.3)
	await card._pause(1900.0)
	if _closing: return
	lesson = ""
	card.lesson = false
	GameState.finish_album_tutorial()
	_draw_page()
	if view() is int and not _new_on(int(view())).is_empty():
		_hand.tap(func() -> Vector2:
			var button := strip.find_child("StepOpen", true, false) as Control
			return button.get_global_rect().get_center() if button != null and button.is_visible_in_tree() else Vector2.INF)


## A casinha do "Início".
class HouseMark extends Control:
	func _draw() -> void:
		var u := size.x / 24.0
		var ink := Color("6a3214")
		var wall := PackedVector2Array([Vector2(4.5, 11) * u, Vector2(12, 4.5) * u, Vector2(19.5, 11) * u, Vector2(19.5, 21.5) * u, Vector2(4.5, 21.5) * u])
		draw_colored_polygon(wall, Color("e88a35"))
		wall.append(wall[0])
		draw_polyline(wall, ink, 2.2 * u, true)
		draw_rect(Rect2(Vector2(9.7, 14.5) * u, Vector2(4.6, 7) * u), Color("fff3dc"))
		var roof := PackedVector2Array([Vector2(1.8, 11.6) * u, Vector2(12, 2.2) * u, Vector2(22.2, 11.6) * u])
		draw_polyline(roof, ink, 3.6 * u, true)
		for point in roof: draw_circle(point, 1.8 * u, ink)
