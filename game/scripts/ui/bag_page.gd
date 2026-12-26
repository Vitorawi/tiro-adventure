class_name BagPage
extends Control
## A Mochila: cada lugar é o próprio objeto aberto (geladeira, silo, armazém, baú, mochila de couro) com as coisas nas
## prateleiras. Rola para os lados com mola; tocar numa coisa a traz para a frente, o Tiro vem ver e o balão mostra o que dá
## para fazer com ela. A faixa do alto diz quanto espaço falta e os cartões de baixo enchem junto.
## Os nós nascem uma vez; o conteúdo só troca quando muda; escondida, não trabalha. Nenhuma regra mora aqui.
##
## Na aba é a `BagScreen` que a guarda. No mapa (tocar no silo, na geladeira...) e em qualquer "ver esta coisa" ela abre por
## cima (`BagPage.open_content`), com um lugar só e o X embaixo.

const WIDTH := 360.0
const PITCH := 404.0        # de uma página à outra
const TOP := 160.0          # o vão das prateleiras, abaixo da faixa
const BOTTOM_UP := 214.0    # e acima dos cartões (medidas do pé da tela para cima)
const CARDS_UP := 190.0
const DOTS_UP := 207.0
const BALLOON_UP := 396.0
const FEET_UP := 424.0
const CLOSE_UP := 158.0
const TABS_UP := 104.0  # o topo da barra de abas
const SPACE_AT := Vector2(8.0, 86.0)
const BOOK_AT := Vector2(34.0, 40.0)  # o canto livre do alto
const HERO_X := 200.0
const HERO_W := 176.0
const TOUCH := Vector2(150.0, 196.0)   # o que não é da estante: acima da faixa e dos cartões para baixo
const FLICK := 0.22          # px por ms
const FAR := 0.28            # ou tanto da página
const SPRING := Vector2(230.0, 26.0)
const LEAN := Vector2(170.0, 11.0)
const LEAN_MAX := 13.0
const HOP_EVERY := 2.6
const WARM_EVERY := 0.12
const IO := [0.65, 0.0, 0.35, 1.0]
const BACK := [0.3, 1.5, 0.5, 1.0]
const ART := "res://assets/sprites/ui/missions/"

static var _overlay: BagPage

var solo := ""      # por cima do mapa: só este lugar
var only_item := "" # por cima do mapa: só esta coisa
var _anim := HomeAnim.new()
var _home := TextureRect.new()
var _soft := TextureRect.new()
var _stage := Control.new()   # a coluna de 360, centrada
var _track := Control.new()
var _rays := TextureRect.new()
var _tiro := BagTiro.new()
var _hero := Control.new()
var _hero_bob := Control.new()
var _hero_jelly := Control.new()
var _hero_art := TextureRect.new()
var _hero_shadow := TextureRect.new()
var _space := BagSpace.new()
var _cards := BagCards.new()
var _dots := Control.new()
var _balloon := BagBalloon.new()
var _book: Button
var _leave: Button
var _confetti: CPUParticles2D
var _hopper := Timer.new()
var _warmer := Timer.new()
var _next_step: Control

var _base := 0.0          # o pé da tela (sem o que a barra cresce em telas largas)
var _feet := 356.0
var _built_for := Vector2.ZERO
var _shelves: Array[BagShelf] = []
var _key := ""
var _pos := 0.0
var _goal := 0.0
var _vel := 0.0
var _tilt := 0.0
var _tilt_v := 0.0
var _moving := false
var _page := 0
var _at := ""             # o lugar da frente
var _sel := ""            # a coisa na frente
var _buying := ""         # a ampliação na frente
var _busy := false
var _dirty := false
var _asks: Dictionary = {}
var _fresh: Dictionary = {}
var _gifts := {"total": 0, "fits": false, "blocked": "", "items": {}}
var _hero_size := Vector2(150.0, 150.0)
var _clock := 0.0
var _shown := false
var _queued := false
var _want_depot := ""
var _want_item := ""
var _drag: Dictionary = {}
var _finger := 0
var _blocked_main: Node
var _world_bar: CanvasItem


func _init() -> void:
	name = "BagPage"
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents = true
	add_child(_anim)
	for pair: Array in [[_home, HomeUi.DIR + "home_room.png", "Home"], [_soft, ART + "room_soft.png", "Soft"]]:
		var back := MissionBalloon._picture(pair[0], self, pair[2])
		back.stretch_mode = TextureRect.STRETCH_SCALE
		back.texture = load(pair[1])
	_stage.name = "Stage"
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_track.name = "Track"
	_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_track)
	MissionBalloon._picture(_rays, _stage, "Rays")
	_rays.texture = load(ART + "rays.png")
	_rays.size = Vector2(440.0, 440.0)
	_rays.pivot_offset = _rays.size / 2.0
	_rays.visible = false
	_stage.add_child(_tiro)
	MissionBalloon._picture(_hero_shadow, _stage, "HeroShadow")
	_hero_shadow.texture = BagCell.blot(false)
	_hero_shadow.stretch_mode = TextureRect.STRETCH_SCALE
	_hero_shadow.visible = false
	for pair: Array in [[_hero, _stage, "Hero"], [_hero_bob, _hero, "Bob"], [_hero_jelly, _hero_bob, "Jelly"]]:
		(pair[0] as Control).name = pair[2]
		(pair[0] as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		(pair[1] as Control).add_child(pair[0])
	MissionBalloon._picture(_hero_art, _hero_jelly, "HeroArt")
	_hero.visible = false
	_dots.name = "PageDots"
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots.draw.connect(_draw_dots)
	_stage.add_child(_dots)
	_stage.add_child(_cards)
	_cards.picked.connect(_on_card)
	_stage.add_child(_space)
	_space.bigger.connect(_grow)
	_space.store.connect(_store)
	_stage.add_child(_balloon)
	_balloon.action.connect(_on_action)
	_balloon.chosen.connect(_on_chosen)
	_balloon.turned.connect(_turn)
	_balloon.closed.connect(func() -> void: _shut())
	_hopper.wait_time = HOP_EVERY
	_hopper.timeout.connect(_hop_one)
	add_child(_hopper)
	_warmer.wait_time = WARM_EVERY
	_warmer.timeout.connect(_warm_one)
	add_child(_warmer)
	set_process(false)


func _ready() -> void:
	resized.connect(_place)
	resized.connect(_on_visibility)
	visibility_changed.connect(_on_visibility)
	Events.state_changed.connect(_queue)
	_place()
	_on_visibility()


# --- Quem vem de fora --------------------------------------------------------------------------------------------

## Vai até um lugar ("fridge", "silo", "warehouse", "chest" ou "special").
func show_depot(depot: String) -> void:
	if not _shown:
		_want_depot = depot
		return
	if _sel != "" or _buying != "":
		_shut()
	var at := _first_page(depot)
	if at >= 0:
		_go_to(at)


## Traz uma coisa para a frente, como se tocassem nela.
func show_item(id: String) -> void:
	if not _shown or _busy:
		_want_item = id
		return
	if _sel == id:
		return
	if _sel != "" or _buying != "":
		_settle()
	var at := _page_of(id)
	if at < 0:
		return
	_jump(at)
	_pick(id)


func selected() -> String:
	return _sel


func depot() -> String:
	return _at


## Nada voando nem rolando (os testes esperam por isso).
func quiet() -> bool:
	return not _busy and not _moving and not _anim.busy() and not _queued


# --- Por cima do mapa --------------------------------------------------------------------------------------------

## O conteúdo que a `Sheet` reconhece: {depot} ou {item}.
static func content(what: Dictionary) -> Control:
	var node := Control.new()
	node.name = "BagContent"
	node.set_meta("bag_page", what)
	return node


## Abre por cima da tela. Sem a casca (teste isolado) não há onde: devolve false.
static func open_content(node: Control) -> bool:
	var what: Dictionary = node.get_meta("bag_page")
	var host := (Engine.get_main_loop() as SceneTree).root.find_child("Main", true, false) as Control
	if host == null:
		return false
	node.queue_free()
	var item := str(what.get("item", ""))
	var place := str(what.get("depot", ""))
	# Já na Mochila: a própria tela vai até lá.
	var bag := host.find_child("BagScreen", true, false) as Control
	if bag != null and bag.is_visible_in_tree() and (item == "" or GameState.inventory.count(item) > 0):
		if item != "":
			bag.call("show_item", item)
		elif place != "":
			bag.call("show_depot", place)
		return true
	close_overlay(true)
	CookPanel.close_current(true)
	RecipeBookPanel.close_current(true)
	NotebookScreen.close_current(true)
	FramePanel.close_current(true)
	ActionTray.close_current(true)
	Events.sheet_close_requested.emit()
	var page := BagPage.new()
	page.name = "BagOverlay"
	page.solo = place if place != "" else BagModel.depot_of(item)
	page.only_item = item
	page.z_index = 4
	page.z_as_relative = false
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay = page
	host.add_child(page)
	page._float(host)
	return true


static func overlay() -> BagPage:
	return _overlay if is_instance_valid(_overlay) and not _overlay.is_queued_for_deletion() else null


static func close_overlay(immediate: bool = false) -> void:
	var page := overlay()
	if page != null:
		page._sink(immediate)


func _float(host: Control) -> void:
	Events.sheet_requested.connect(_on_sheet)
	Events.sheet_close_requested.connect(_on_leave)
	Events.world_requested.connect(_on_world)
	_leave = BagBalloon._button("CloseButton", Rect2(0.0, 0.0, 60.0, 60.0), _stage)
	var cross := MissionBalloon._picture(TextureRect.new(), _leave, "Art")
	cross.texture = CookV2.file_texture("res://assets/sprites/ui/cook_v2/cv_close.png")
	cross.position = Vector2(3.0, 3.0)
	cross.size = Vector2(54.0, 54.0)
	_leave.pressed.connect(func() -> void: _sink(false))
	_leave.visible = only_item == ""
	_place()
	if host.has_method("set_row2_blocker"):
		_blocked_main = host
		host.call("set_row2_blocker", "bag_page", true)
	var bar := host.find_child("WorldBar", true, false) as CanvasItem
	if bar != null and bar.visible:
		_world_bar = bar
		bar.visible = false
	_anim.run(&"float", 220.0, func(p: float) -> void: modulate.a = p, HomeAnim.EASE)


func _sink(immediate: bool) -> void:
	if _overlay == self:
		_overlay = null
	elif not is_inside_tree():
		return
	for pair: Array in [[Events.sheet_requested, _on_sheet], [Events.sheet_close_requested, _on_leave], [Events.world_requested, _on_world]]:
		if (pair[0] as Signal).is_connected(pair[1]):
			(pair[0] as Signal).disconnect(pair[1])
	if is_instance_valid(_blocked_main):
		_blocked_main.call("set_row2_blocker", "bag_page", false)
	_blocked_main = null
	if is_instance_valid(_world_bar):
		_world_bar.visible = true
	_world_bar = null
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = true
	if immediate or Motion.reduced or not is_inside_tree():
		if get_parent() != null:
			get_parent().remove_child(self)
		queue_free()
		return
	_anim.run(&"float", 170.0, func(p: float) -> void: modulate.a = 1.0 - p, HomeAnim.EASE, 0.0, queue_free)


func _exit_tree() -> void:
	if _overlay == self:
		_overlay = null


func _on_sheet(_title: String, node: Control) -> void:
	if not node.has_meta("bag_page"):
		_sink(true)


func _on_leave() -> void:
	_sink(true)


func _on_world(_world: String, _place_id: String) -> void:
	_sink(true)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.keycode != KEY_ESCAPE or not _shown:
		return
	if _sel != "" or _buying != "":
		_shut()
	elif overlay() == self:
		_sink(false)
	else:
		return
	get_viewport().set_input_as_handled()


# --- Abrir e fechar ------------------------------------------------------------------------------------------------

func _on_visibility() -> void:
	var now := is_visible_in_tree() and size.x > 0.0 and size.y > 0.0
	if now == _shown:
		return
	_shown = now
	if now:
		_open()
	else:
		_close()


func _open() -> void:
	get_viewport().snap_2d_transforms_to_pixel = false
	_watch_next_step()
	_settle()
	_note_fresh()
	_read()
	_key = ""
	_rebuild()
	var start := maxi(0, _first_page(_at))
	if _want_depot != "":
		start = maxi(0, _first_page(_want_depot))
	elif bool(_gifts.total > 0) and str(_gifts.blocked) != "" and not bool(_gifts.fits):
		start = maxi(0, _first_page(str(_gifts.blocked)))
	elif not _fresh.is_empty() and _want_item == "":
		for i in _shelves.size():
			if _shelves[i].ids.any(func(id: String) -> bool: return _fresh.has(id)):
				start = i
				break
	_want_depot = ""
	_jump(start)
	_sync(false)
	_space.set_gifts(int(_gifts.total) if bool(_gifts.fits) else 0, true)
	_anim.run(&"soft", 350.0, func(p: float) -> void: _soft.modulate.a = p, HomeAnim.EASE)
	if only_item != "":
		_open_only()
		return
	_shelves[_page].enter(_anim)
	_cards.enter()
	_hopper.start()
	_wake()
	if _want_item != "":
		var wanted := _want_item
		_want_item = ""
		_anim.run(&"want", 420.0, func(_p: float) -> void: pass, HomeAnim.LINEAR, 0.0, show_item.bind(wanted))


func _close() -> void:
	_hopper.stop()
	_warmer.stop()
	_drag = {}
	_settle()
	set_process(false)


## Tudo que estava no meio do caminho vai para o lugar final: nada na frente, estante arrumada.
func _settle() -> void:
	_busy = false
	_moving = false
	_vel = 0.0
	_tilt = 0.0
	_tilt_v = 0.0
	_pos = _goal
	for key: StringName in [&"hero", &"talk", &"pay", &"want", &"jelly", &"wait"]:
		_anim.stop(key)
	_sel = ""
	_buying = ""
	_hero.visible = false
	_hero_shadow.visible = false
	_rays.visible = false
	_balloon.visible = false
	_tiro.gone()
	_dots.visible = true
	for shelf: BagShelf in _shelves:
		shelf.unfocus(_anim, 0.0)
		shelf.tilt(0.0)
	_put_track()


func _watch_next_step() -> void:
	if _next_step != null and is_instance_valid(_next_step):
		return
	_next_step = get_tree().root.find_child("NextStep", true, false) as Control
	if _next_step != null:
		_next_step.visibility_changed.connect(_sync_strip)
	_sync_strip()


## Uma lição falando na faixa do HUD toma o lugar da nossa: nunca as duas.
func _sync_strip() -> void:
	_space.visible = _next_step == null or not is_instance_valid(_next_step) or not _next_step.is_visible_in_tree()


## O que chegou desde a última visita leva a estrela, só nesta abertura.
func _note_fresh() -> void:
	_fresh.clear()
	var keys: Array[String] = []
	for id: String in GameState.inventory.counts:
		if GameState.inventory.count(id) > 0 and not GameState.progress.seen.has("ui:bag:" + id):
			_fresh[id] = true
			keys.append("ui:bag:" + id)
	if not keys.is_empty():
		GameState.mark_seen(keys)


func _queue() -> void:
	if _shown and not _queued:
		_queued = true
		_flush.call_deferred()


func _flush() -> void:
	_queued = false
	if not _shown:
		return
	if _busy:
		_dirty = true
		return
	_refresh()


func _free_hands() -> void:
	_busy = false
	if _dirty:
		_dirty = false
		_refresh()


# --- Conteúdo --------------------------------------------------------------------------------------------------------

func _read() -> void:
	_asks = BagModel.asks()
	_gifts = BagModel.waiting() if solo == "" else {"total": 0, "fits": false, "blocked": "", "items": {}}


func _places() -> Array[String]:
	if solo != "":
		return [solo]
	return BagModel.depots()


## Páginas de todos os lugares. Só remonta quando a lista de coisas muda; senão só conta de novo. Devolve true se remontou.
func _rebuild() -> bool:
	var plan: Array[Array] = []
	var key := str(size)
	for place: String in _places():
		var ids := BagModel.items(place)
		var count := maxi(1, ceili(ids.size() / float(BagModel.PER_PAGE)))
		for part in count:
			var some: Array[String] = ids.slice(part * BagModel.PER_PAGE, (part + 1) * BagModel.PER_PAGE)
			plan.append([place, some, part, count])
			key += "|%s:%s" % [place, ",".join(some)]
	if key == _key:
		for shelf: BagShelf in _shelves:
			_mark(shelf, true)
		return false
	_key = key
	for shelf: BagShelf in _shelves:
		_track.remove_child(shelf)
		shelf.queue_free()
	_shelves.clear()
	for entry: Array in plan:
		var ids: Array[String] = entry[1]
		var shelf := BagShelf.make(entry[0], ids, entry[2], entry[3], TOP, _base - BOTTOM_UP)
		shelf.position.x = _shelves.size() * PITCH
		_track.add_child(shelf)
		_shelves.append(shelf)
	_page = clampi(_page, 0, _shelves.size() - 1)
	_goal = clampf(_goal, 0.0, _shelves.size() - 1.0)
	_pos = clampf(_pos, 0.0, _shelves.size() - 1.0)
	_put_track()
	return true


## Quantidades, estrelas e quem pediu, no lugar.
func _mark(shelf: BagShelf, animate: bool) -> void:
	for cell: BagCell in shelf.cells:
		if cell.recount() and animate:
			cell.pop_count(_anim)
		cell.set_fresh(_fresh.has(cell.id))
		cell.set_asked(str(_asks.get(cell.id, {}).get("npc", "")))


func _refresh() -> void:
	_read()
	if _sel != "" or _buying != "":
		_refresh_open()
		return
	var place := _at
	var part := _shelves[_page].part if _page < _shelves.size() else 0
	if _rebuild():
		var first := _first_page(place)
		_jump(clampi(first + part, 0, _shelves.size() - 1) if first >= 0 else _page)
	_sync(true)
	_space.set_gifts(int(_gifts.total) if bool(_gifts.fits) else 0)
	_wake()


## O jogo mudou com o balão aberto: a coisa pode ter acabado, ou o que dá para fazer com ela mudou.
func _refresh_open() -> void:
	if _buying != "":
		if GameState.has_upgrade(_buying):
			_shut()
		else:
			_balloon.set_content(_grow_content(_buying))
		_sync_space(true)
		return
	if GameState.inventory.count(_sel) <= 0 and only_item == "":
		_shut()
		return
	var next := _item_content(_sel)
	if _faces_of(next) != _faces_of(_balloon.content):
		var kept := _balloon.current
		_balloon.set_content(next)
		if kept < (next.acts as Array).size() and kept > 0:
			_balloon.choose(kept, false)
	elif int(next.count) != int(_balloon.content.get("count", 0)):
		_balloon.recount(int(next.count))
	_cards.refresh()
	_sync_space(true)


static func _faces_of(content_now: Dictionary) -> String:
	return ",".join((content_now.get("acts", []) as Array).map(func(act: Dictionary) -> String:
		return str(act.node) + str(act.text) + str(act.pill)))


# --- As páginas ---------------------------------------------------------------------------------------------------------

func _first_page(place: String) -> int:
	for i in _shelves.size():
		if _shelves[i].depot == place:
			return i
	return -1


func _page_of(id: String) -> int:
	for i in _shelves.size():
		if id in _shelves[i].ids:
			return i
	return -1


func _go_to(at: int) -> void:
	_goal = clampf(at, 0.0, _shelves.size() - 1.0)
	if Motion.reduced:
		_jump(int(_goal))
		return
	_moving = true
	_wake()


## Já na página, sem rolar.
func _jump(at: int) -> void:
	_page = clampi(at, 0, _shelves.size() - 1)
	_goal = _page
	_pos = _page
	_vel = 0.0
	_moving = false
	_put_track()
	_arrived(false)


func _put_track() -> void:
	_track.position.x = -_pos * PITCH
	# Só a página à vista carrega na hora; as vizinhas vêm depois, um desenho por vez (`_warm_one`). Tela larga já vê a beirada delas.
	var seen := 1.02 if size.x > 395.0 else 0.98
	for i in _shelves.size():
		var far := absf(i - _pos)
		_shelves[i].visible = far <= 1.02
		if far <= seen and not _shelves[i].filled():
			_shelves[i].fill()
			_mark(_shelves[i], false)


## Com a tela parada, traz as vizinhas e os quadros do Tiro, um desenho por vez.
func _warm_one() -> void:
	if _busy or _moving or not _drag.is_empty() or _anim.busy(&"soft") or _anim.busy(&"want"):
		return
	for i: int in [_page + 1, _page - 1]:
		if i >= 0 and i < _shelves.size() and _shelves[i].warm():
			if _shelves[i].filled():
				_mark(_shelves[i], false)
			return
	if not BagTiro.warm() and not BagModel.warm():
		_warmer.stop()


## Outra página na frente: a faixa, os cartões e as bolinhas acompanham.
func _arrived(animate: bool) -> void:
	if _shelves.is_empty():
		return
	var place := _shelves[_page].depot
	if place != _at:
		_at = place
		_sync(animate)
	_dots.queue_redraw()
	if _shown:
		_warmer.start()


func _sync(animate: bool) -> void:
	_sync_space(animate)
	_cards.visible = solo == ""
	if solo == "":
		_cards.set_depots(BagModel.depots(), _at)
		_cards.refresh(animate)
	if _book != null:
		_book.visible = GameState.has_upgrade("stove") and GameState.recipe_book_open()


func _sync_space(animate: bool) -> void:
	var limited := BagModel.limited(_at)
	var things: Array = []
	for id: String in BagModel.items(_at):
		things.append([id, GameState.inventory.count(id)])
	var bigger := BagModel.bigger(_at)
	var waiting := int(_gifts.total) if str(_gifts.blocked) == _at and not bool(_gifts.fits) else 0
	_space.set_space({"depot": _at, "used": GameState.storage_used(_at) if limited else 0,
		"places": GameState.storage_capacity(_at) if limited else 0, "items": things, "picked": _sel,
		"can_grow": bigger != "" and _buying == "",
		"built": not limited or GameState.has_upgrade(str(Database.progression.storage[_at].building)), "waiting": waiting}, animate)


func _on_card(place: String) -> void:
	if _busy:
		return
	if _sel != "" or _buying != "":
		_shut()
	var at := _first_page(place)
	if at >= 0 and place != _at:
		_go_to(at)
	elif at >= 0 and _page != at:
		_go_to(at)


func _draw_dots() -> void:
	if _shelves.is_empty() or _shelves[_page].parts < 2:
		return
	var shelf := _shelves[_page]
	for i in shelf.parts:
		var at := Vector2(180.0 + (i - (shelf.parts - 1) / 2.0) * 15.0, 5.0)
		_dots.draw_circle(at, 5.5, Color("6a3214"), true, -1.0, true)
		_dots.draw_circle(at, 4.0, Color("ffd23f") if i == shelf.part else Color("f6e6c8"), true, -1.0, true)


## A mola: a estante chega na página e as coisas balançam com a velocidade.
func _spring(delta: float) -> void:
	var whole := minf(0.12, delta)
	var times := maxi(1, ceili(whole / 0.016))
	var step := whole / times
	var before := _pos
	if not bool(_drag.get("on", false)):
		for i in times:
			_vel += ((_goal - _pos) * SPRING.x - _vel * SPRING.y) * step
			_pos += _vel * step
		if absf(_goal - _pos) < 0.0006 and absf(_vel) < 0.006:
			_pos = _goal
			_vel = 0.0
	var speed := (_pos - before) / maxf(whole, 0.001)
	var want := clampf(-speed * 3.6, -LEAN_MAX, LEAN_MAX)
	for i in times:
		_tilt_v += ((want - _tilt) * LEAN.x - _tilt_v * LEAN.y) * step
		_tilt += _tilt_v * step
	_put_track()
	for shelf: BagShelf in _shelves:
		if shelf.visible:
			shelf.tilt(_tilt)
	var now := clampi(roundi(_pos), 0, _shelves.size() - 1)
	if now != _page:
		_page = now
		_arrived(true)
	if not bool(_drag.get("on", false)) and _pos == _goal and absf(_tilt) < 0.05 and absf(_tilt_v) < 0.4:
		_moving = false
		_tilt = 0.0
		_tilt_v = 0.0
		for shelf: BagShelf in _shelves:
			shelf.tilt(0.0)


# --- Uma coisa na frente ---------------------------------------------------------------------------------------------------

func _dress_hero(texture: Texture2D) -> void:
	_hero_size = BagModel.fit(texture, Vector2(HERO_W, clampf((_feet - 150.0) * 0.84, 118.0, 168.0)))
	_hero_art.texture = texture
	_hero_art.texture_filter = UiKit.filter_for(texture)
	_hero_art.size = _hero_size
	_hero_art.position = Vector2(-_hero_size.x / 2.0, -_hero_size.y)
	_hero_jelly.scale = Vector2.ONE
	_hero_bob.position = Vector2.ZERO
	_hero_bob.rotation = 0.0
	_hero.visible = true
	_hero_shadow.visible = true


func _put_hero(at: Vector2, zoom: float, turn: float = 0.0, alpha: float = 1.0) -> void:
	_hero.position = at
	_hero.scale = Vector2.ONE * zoom
	_hero.rotation_degrees = turn
	_hero.modulate.a = alpha
	# A sombra fica no chão da prateleira e encolhe com a altura.
	var high := clampf(absf(_feet - at.y) / 90.0, 0.0, 1.0)
	var wide := _hero_size.x * 0.92 * zoom * (1.0 - high * 0.5)
	_hero_shadow.size = Vector2(wide, 17.0)
	_hero_shadow.position = Vector2(at.x - wide / 2.0, _feet - 8.0)
	_hero_shadow.modulate.a = alpha * (1.0 - high)


func _hide_hero() -> void:
	_hero.visible = false
	_hero_shadow.visible = false


func _hero_rect() -> Rect2:
	return _hero_art.get_global_rect()


func _jelly_hero(ms: float = 460.0, at: Array = [], values: Array = []) -> void:
	_anim.run(&"jelly", ms, func(p: float) -> void:
		_hero_jelly.scale = BagCell.squash(p) if at.is_empty() else HomeAnim.keys(at, values, p))


func _landed() -> void:
	_put_hero(Vector2(HERO_X, _feet), 1.0)
	_jelly_hero()
	MissionFx.of(self).sparks(_stage.global_position + Vector2(HERO_X, _feet - 6.0), 5, 46.0)
	_clock = 0.0
	_wake()


func _show_rays(on: bool) -> void:
	if on:
		_rays.visible = true
		_anim.run(&"rays", 320.0, func(p: float) -> void: _rays.modulate.a = 0.85 * p, HomeAnim.EASE)
	elif _rays.visible:
		var from := _rays.modulate.a
		_anim.run(&"rays", 180.0, func(p: float) -> void: _rays.modulate.a = from * (1.0 - p), HomeAnim.EASE, 0.0, func() -> void: _rays.visible = false)


func _tiro_near() -> bool:
	return not GameState.walking() and not GameState.dog.sleeping


## A coisa salta da prateleira para a frente.
func _pick(id: String) -> void:
	if _busy or _sel != "" or _buying != "":
		return
	var shelf := _shelves[_page]
	var cell := shelf.cell_of(id)
	if cell == null:
		return
	_busy = true
	_sel = id
	_fresh.erase(id)
	cell.set_fresh(false)
	Haptics.tap()
	var from := cell.foot() - _stage.global_position
	_dress_hero(BagModel.picture(id))
	var small := cell.art_width() / maxf(1.0, _hero_size.x)
	cell.swing.rotation = 0.0
	shelf.focus(shelf.row_of(id), _feet, _anim)
	cell.set_away(true)
	_enter_front()
	_anim.run(&"hero", 430.0, func(raw: float) -> void:
		var p := HomeAnim.bezier(IO, raw)
		_put_hero(Vector2(lerpf(from.x, HERO_X, p), lerpf(from.y, _feet, p) - sin(PI * raw) * 34.0), lerpf(small, 1.0, p),
			sin(PI * raw) * (-9.0 if from.x > HERO_X else 9.0)), HomeAnim.LINEAR, 0.0, func() -> void:
		_landed()
		_free_hands())


## O que muda na tela quando algo vem para a frente: brilho, Tiro e balão.
func _enter_front() -> void:
	_dots.visible = false
	if _leave != null:
		_leave.visible = false  # um X por vez: o do balão
	_show_rays(true)
	_sync_space(true)
	var id := _sel
	if _tiro_near():
		_tiro.come(func() -> void: _react(id))
	_anim.run(&"talk", 1.0, func(_p: float) -> void: pass, HomeAnim.LINEAR, 130.0, func() -> void:
		if _sel != "":
			_balloon.set_content(_item_content(_sel))
		elif _buying != "":
			_balloon.set_content(_grow_content(_buying)))


func _react(id: String) -> void:
	if id == "" or Database.items.get(id, {}).has("feed"):
		_tiro.hop()
	else:
		_tiro.paw()


func _item_content(id: String) -> Dictionary:
	var row := BagModel.items(BagModel.depot_of(id))
	var ask: Dictionary = _asks.get(id, {})
	var acts := BagModel.acts(id, ask)
	return {"name": Database.item_name(id), "count": GameState.inventory.count(id), "acts": acts, "start": BagModel.start(acts, ask),
		"note": BagModel.note(id), "arrows": only_item == "" and row.size() > 1}


## Só uma coisa, por cima do mapa: ela sobe na prateleira do meio (pode nem estar guardada).
func _open_only() -> void:
	_busy = true
	_sel = only_item
	var shelf := _shelves[_page]
	shelf.focus(1, _feet, _anim, 0.0)
	_dress_hero(BagModel.picture(_sel))
	_enter_front()
	_rise()


func _rise() -> void:
	_anim.run(&"hero", 420.0, func(p: float) -> void:
		_put_hero(Vector2(HERO_X, _feet + 60.0 * (1.0 - p)), lerpf(0.4, 1.0, p)), BACK, 0.0, func() -> void:
		_landed()
		_free_hands())


## Guarda de volta. `quiet_end`: a coisa já foi embora voando.
func _shut(quiet_end: bool = false) -> void:
	if _sel == "" and _buying == "":
		return
	if _busy and not quiet_end:
		return
	if only_item != "" and overlay() == self:
		_sink(false)
		return
	var id := _sel
	_busy = true
	_sel = ""
	_buying = ""
	_anim.stop(&"talk")
	_balloon.leave()
	_show_rays(false)
	_tiro.leave()
	var remade := _remake_front()
	_dots.visible = true
	if _leave != null:
		_leave.visible = true
	_sync(true)
	var at := _page_of(id) if id != "" else -1
	var cell: BagCell = _shelves[at].cell_of(id) if at >= 0 else null
	if quiet_end or cell == null or at != _page:
		if cell != null and quiet_end and not remade:
			cell.fall(_anim, 60.0)
		var here := _hero.position
		var was := _hero.scale.x
		var alpha := _hero.modulate.a if _hero.visible else 0.0
		_anim.run(&"hero", 180.0, func(p: float) -> void:
			_put_hero(here, was * (1.0 - p * 0.3), 0.0, alpha * (1.0 - p)), HomeAnim.EASE, 0.0, func() -> void:
			_hide_hero()
			_free_hands())
		return
	cell.set_away(true)
	var shelf := _shelves[at]
	var from := _hero.position
	var zoom := _hero.scale.x
	var small := cell.art_width() / maxf(1.0, _hero_size.x)
	var to := Vector2(cell.position.x + BagCell.W / 2.0, shelf.rest_y(shelf.row_of(id)) + float(shelf.skin.foot))
	_hero_bob.position = Vector2.ZERO
	_hero_bob.rotation = 0.0
	_anim.run(&"hero", 340.0, func(raw: float) -> void:
		var p := HomeAnim.bezier(IO, raw)
		_put_hero(from.lerp(to, p) - Vector2(0.0, sin(PI * raw) * 26.0), lerpf(zoom, small, p))
		_hero_shadow.modulate.a = 1.0 - p, HomeAnim.LINEAR, 0.0, func() -> void:
		_hide_hero()
		if is_instance_valid(cell):
			cell.set_away(false)
			cell.jelly(_anim)
		_free_hands())


## A estante volta: se a lista mudou (acabou uma coisa), ela é remontada já com a prateleira aberta, para a volta não saltar.
func _remake_front() -> bool:
	var place := _at
	var part := _shelves[_page].part
	_read()
	var remade := _rebuild()
	if remade:
		var first := _first_page(place)
		_jump(clampi(first + part, first, first + _shelves[first].parts - 1) if first >= 0 else _page)
		_shelves[_page].focus(1, _feet, _anim, 0.0)
	_shelves[_page].unfocus(_anim)
	return remade


## A vizinha rola para o lugar desta.
func _turn(direction: int) -> void:
	if _busy or _sel == "":
		return
	var row := BagModel.items(BagModel.depot_of(_sel))
	if row.size() < 2 or only_item != "":
		return
	_busy = true
	var old := _sel
	var id := row[posmod(row.find(old) + direction, row.size())]
	_sel = id
	_fresh.erase(id)
	Haptics.tap()
	_balloon.set_content(_item_content(id), direction)
	_anim.run(&"hero", 150.0, func(p: float) -> void:
		_put_hero(Vector2(HERO_X - direction * 230.0 * p, _feet), 1.0, -direction * 70.0 * p, 1.0 - p * 0.4), HomeAnim.EASE_IN, 0.0, func() -> void:
		_swap_shelf(old, id)
		_sync_space(true)
		_dress_hero(BagModel.picture(id))
		_anim.run(&"hero", 330.0, func(p: float) -> void:
			_put_hero(Vector2(HERO_X + direction * 230.0 * (1.0 - p), _feet), 1.0, direction * 80.0 * (1.0 - p), minf(1.0, 0.4 + p)), HomeAnim.EASE_OUT, 0.0, func() -> void:
			_landed()
			_react(id)
			_free_hands()))


func _swap_shelf(old: String, id: String) -> void:
	var at := _page_of(id)
	var shelf := _shelves[at]
	if at != _page:
		_shelves[_page].unfocus(_anim, 0.0)
		_jump(at)
		_dots.visible = false
	elif shelf.row_of(old) != shelf.row_of(id):
		shelf.unfocus(_anim, 0.0)
	if at != _page or shelf.rows[shelf.row_of(id)].modulate.a < 1.0 or shelf.row_of(old) != shelf.row_of(id):
		shelf.focus(shelf.row_of(id), _feet, _anim, 0.0)
	for cell: BagCell in shelf.cells:
		cell.set_away(cell.id == id)
		if cell.id == id:
			cell.set_fresh(false)


# --- Fazer ------------------------------------------------------------------------------------------------------------------

func _on_chosen(index: int) -> void:
	var acts: Array = _balloon.content.get("acts", [])
	if index >= acts.size():
		return
	var act: Dictionary = acts[index]
	if _buying != "":
		if bool(act.get("short", false)):
			TaskHelp.open("item", str(act.item), int(act.need))
		return
	_tiro.think(BagModel.effects(_sel) if str(act.kind) == "feed" and _tiro.here else [])


func _on_action(index: int) -> void:
	if _busy:
		return
	if _buying != "":
		_pay()
		return
	var acts: Array = _balloon.content.get("acts", [])
	if _sel == "" or index >= acts.size():
		return
	var act: Dictionary = acts[index]
	Haptics.tap()
	match str(act.kind):
		"go":
			_leave_for(act)
		"feed":
			SheetBuilder.request_food(_sel, _gave.bind(_sel))
		"growth":
			var had := GameState.inventory.count(_sel)
			var id := _sel
			_busy = true
			GrowthUi.give(id, _hero_rect().get_center())
			if GameState.inventory.count(id) < had:
				_gave(id)
			else:
				_free_hands()
		"toy":
			var toy := _sel
			_busy = true
			var error := GameState.give_toy(toy)
			if error != "":
				Events.toast_requested.emit(error)
				_free_hands()
				return
			Events.toast_requested.emit("Foi para o cesto de brinquedos")
			_gave(toy)
		"quest":
			_give_quest(_asks.get(_sel, {}).get("entry", {}))


## "Ir": a coisa voa para a aba do Mapa e a tela troca por baixo dela.
func _leave_for(act: Dictionary) -> void:
	var run: Callable = act.run
	if Motion.reduced:
		run.call()
		_after_leaving()
		return
	_busy = true
	_balloon.leave()
	_tiro.think([])
	var tab := get_tree().root.find_child("MapTab", true, false) as Control
	var to := tab.get_global_rect().get_center() if tab != null and tab.is_visible_in_tree() else Vector2(size.x / 2.0, size.y)
	MissionFx.of(self).launch(_hero_art.texture, _hero_rect(), to, 430.0, 34.0)
	_hide_hero()
	_anim.run(&"wait", 1.0, func(_p: float) -> void: pass, HomeAnim.LINEAR, 250.0, func() -> void:
		run.call()
		_after_leaving())


## O lugar pode ser aqui mesmo (uma ajuda, um aviso): a coisa volta para a prateleira.
func _after_leaving() -> void:
	if overlay() == self:
		_sink(true)
	elif _shown and _sel != "":
		_busy = false
		_shut(true)


## Ele ganhou: a coisa pula na boca, corações, e a estante volta.
func _gave(id: String) -> void:
	if not _shown or _sel != id:
		_free_hands()
		return
	_busy = true
	_balloon.leave()
	_tiro.think([])
	var from := _hero.position
	var mouth := _tiro.mouth() - _stage.global_position if _tiro.here else Vector2(HERO_X, _feet - 120.0)
	_tiro.hop()
	_anim.run(&"hero", 360.0, func(raw: float) -> void:
		var p := HomeAnim.bezier(HomeAnim.EASE_IN, raw)
		_put_hero(from.lerp(mouth, p) - Vector2(0.0, sin(PI * raw) * 60.0), lerpf(1.0, 0.16, p), -160.0 * p), HomeAnim.LINEAR, 0.0, func() -> void:
		_hide_hero()
		Haptics.success()
		MissionFx.of(self).hearts(5, _stage.global_position + mouth - Vector2(0.0, 24.0), 60.0)
		if _tiro.here:
			_tiro.chew()
		_wait(620.0, func() -> void: _shut(true)))


func _give_quest(entry: Dictionary) -> void:
	if entry.is_empty():
		return
	_busy = true
	_balloon.leave()
	_tiro.think([])
	var from := _hero.position
	var up := Vector2(180.0, SPACE_AT.y + 30.0)
	_anim.run(&"hero", 420.0, func(raw: float) -> void:
		var p := HomeAnim.bezier(IO, raw)
		_put_hero(from.lerp(up, p), lerpf(1.0, 0.3, p), 0.0, minf(1.0, (1.0 - raw) * 5.0)), HomeAnim.LINEAR, 0.0, func() -> void:
		_hide_hero()
		MissionFx.of(self).sparks(_stage.global_position + up, 8, 64.0)
		QuestActions.give(entry, _stage.global_position + up)
		_wait(320.0, func() -> void: _shut(true)))


func _wait(ms: float, then: Callable) -> void:
	_anim.run(&"wait", 1.0, func(_p: float) -> void: pass, HomeAnim.LINEAR, ms, func() -> void:
		if _shown:
			then.call())


# --- Ampliar ------------------------------------------------------------------------------------------------------------------

func _grow() -> void:
	var id := BagModel.bigger(_at)
	if _busy or id == "" or _sel != "" or _buying != "":
		return
	_busy = true
	_buying = id
	Haptics.tap()
	_shelves[_page].focus(1, _feet, _anim)
	_dress_hero(BagModel.depot_icon(_at))
	_enter_front()
	_rise()


## O balão da ampliação: quantos lugares passam a caber, o que falta e o preço no botão.
func _grow_content(id: String) -> Dictionary:
	var upgrade: Dictionary = Database.progression.upgrades[id]
	var preview := GameState.storage_upgrade_preview(id)
	var built := GameState.has_upgrade(str(Database.progression.storage[_at].building))
	var title := BagModel.depot_name(_at) + " maior" if built else str(upgrade.name)
	var acts: Array[Dictionary] = []
	for item: String in upgrade.get("materials", {}):
		var need := int(upgrade.materials[item])
		var have := GameState.inventory.count(item)
		acts.append({"node": "Need_" + item, "kind": "need", "icon": BagModel.picture(item), "text": Database.item_name(item), "btn": "",
			"green": true, "pill": "%d/%d" % [mini(have, need), need], "short": have < need, "item": item, "need": need})
	var closed := GameState.requirement_error(upgrade.get("requirements", {}))
	var result := {"name": title, "count": 0, "acts": acts, "fixed": true, "arrows": false, "green": true,
		"note": closed if closed != "" else "De %d para %d lugares" % [int(preview.get("from", 0)), int(preview.get("to", 0))]}
	if closed == "":
		result["coin"] = int(upgrade.get("cost", 0))
		if int(result.coin) <= 0:
			result["coin"] = -1
			result["btn"] = "Construir" if not built else "Ampliar"
	if acts.is_empty() and closed == "":
		result["bar"] = [int(preview.get("from", 0)), int(preview.get("to", 1)), BagModel.skin(_at).low]
	return result


func _pay() -> void:
	var id := _buying
	var error := GameState.upgrade_error(id)
	if error != "":
		_balloon.refuse()
		Haptics.error()
		Events.toast_requested.emit(error)
		return
	_busy = true
	var cost := int(Database.progression.upgrades[id].get("cost", 0))
	GameState.buy_upgrade(id)
	var hud := get_tree().root.find_child("TopBar", true, false) as Hud
	var chest := _stage.global_position + Vector2(HERO_X, _feet - 80.0)
	if cost > 0 and hud != null and not Motion.reduced:
		MissionFx.of(self).coins(cost, hud.coins_target(), chest, 0.6, func(_part: int) -> void:
			_jelly_hero(140.0, [0.0, 0.5, 1.0], [Vector2.ONE, Vector2(1.07, 0.95), Vector2.ONE]))
	_wait(900.0 if cost > 0 else 60.0, func() -> void:
		Haptics.big()
		_party()
		MissionFx.of(self).sparks(chest, 10, 90.0)
		_jelly_hero(560.0, [0.0, 0.2, 0.45, 1.0], [Vector2.ONE, Vector2(0.86, 1.2), Vector2(1.28, 1.18), Vector2.ONE])
		_tiro.hop()
		_wait(680.0, func() -> void:
			_shut(true)
			_space.cheer()))


func _party() -> void:
	if Motion.reduced:
		return
	if _confetti == null:
		_confetti = CPUParticles2D.new()
		_confetti.name = "Confetti"
		_confetti.texture = ModalCard._confetti_tex()
		_confetti.amount = 40
		_confetti.lifetime = 1.5
		_confetti.one_shot = true
		_confetti.emitting = false
		_confetti.explosiveness = 0.95
		_confetti.direction = Vector2(0.0, -1.0)
		_confetti.spread = 75.0
		_confetti.gravity = Vector2(0.0, 420.0)
		_confetti.initial_velocity_min = 160.0
		_confetti.initial_velocity_max = 330.0
		_confetti.angle_max = 360.0
		_confetti.angular_velocity_min = -360.0
		_confetti.angular_velocity_max = 360.0
		var tones := Gradient.new()
		tones.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
		tones.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8])
		tones.colors = PackedColorArray([Color("ff7b54"), Color("ffd23f"), Color("7bc950"), Color("5bb8f0"), Color("c88bf0")])
		_confetti.color_initial_ramp = tones
		_stage.add_child(_confetti)
	_confetti.position = Vector2(HERO_X, _feet - 80.0)
	_confetti.restart()


# --- Guardar o que chegou --------------------------------------------------------------------------------------------------------

## Cada coisa voa da faixa para o cartão do lugar dela; as que chegam com a página à vista caem na prateleira.
func _store() -> void:
	if _busy or _sel != "" or _buying != "":
		return
	_busy = true
	CollectFx.quiet = true
	var stored := BagModel.store_waiting()
	CollectFx.quiet = false
	if stored.is_empty():
		_free_hands()
		return
	Haptics.success()
	_space.gift_jump()
	var fx := MissionFx.of(self)
	var from := _space.gift_point()
	var order := stored.keys()
	for i in order.size():
		var id := str(order[i])
		var place := BagModel.depot_of(id)
		_fresh[id] = true
		if i < 10:
			fx.fly(BagModel.picture(id), from, _cards.point(place), 70.0, 620.0, 46.0, func() -> void:
				if _shown:
					_cards.gulp(place)
					_cards.refresh()
					Haptics.tap(), i * 210.0)
	var keys: Array[String] = []
	keys.assign(order.map(func(id: String) -> String: return "ui:bag:" + id))
	GameState.mark_seen(keys)
	_wait(mini(order.size(), 10) * 210.0 + 460.0, func() -> void:
		_space.set_gifts(0)
		_wait(260.0, func() -> void:
			_dirty = false
			_busy = false
			_refresh()
			for id: Variant in order:
				var cell := _shelves[_page].cell_of(str(id))
				if cell != null:
					cell.fall(_anim, 0.0)))


# --- Toque ------------------------------------------------------------------------------------------------------------------------

## Por cima do mapa a barra de abas continua à vista, e o toque ali é dela.
func _has_point(point: Vector2) -> bool:
	return _leave == null or point.y < _base - TABS_UP


## O dedo é lido direto (e o mouse que o Godot imita dele, ignorado): no iPhone um dedo pode sair com outro número, e aí o
## mouse imitado para de vir.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_finger = event.index
			_press(event.position)
		elif event.index == _finger and not _drag.is_empty():
			_let_go(event.position)
	elif event is InputEventScreenDrag:
		if event.index == _finger and not _drag.is_empty():
			_move(event.position)
	elif event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN or event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if event.pressed and not _busy and _sel == "" and _buying == "":
				_go_to(clampi(roundi(_goal) + (1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1), 0, _shelves.size() - 1))
			return
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		if event.pressed:
			_press(event.position)
		elif not _drag.is_empty():
			_let_go(event.position)
	elif event is InputEventMouseMotion and not _drag.is_empty():
		_move(event.position)


func _press(at: Vector2) -> void:
	_unpress()
	_drag = {}
	if _busy:
		return
	if _sel != "" or _buying != "":
		_drag = {"from": at, "front": true, "card": _balloon.visible and Rect2(_balloon.global_position - global_position, BagBalloon.SIZE).has_point(at)}
		return
	if at.y < TOUCH.x or at.y > _base - TOUCH.y or _shelves.is_empty():
		return
	var cell := _shelves[_page].cell_at(at - _stage.position - Vector2(_page * PITCH + _track.position.x, 0.0))
	_drag = {"from": at, "pos": _pos, "on": false, "cell": cell, "trail": [[Time.get_ticks_msec(), at.x]]}
	if cell != null:
		cell.press(_anim, true)


func _move(at: Vector2) -> void:
	if bool(_drag.get("front", false)):
		return
	var moved: Vector2 = at - (_drag.from as Vector2)
	if not bool(_drag.on) and absf(moved.x) > 7.0 and absf(moved.x) > absf(moved.y) * 0.8:
		_drag.on = true
		_drag["start"] = at.x
		_unpress()
		_moving = true
		_wake()
	if not bool(_drag.on):
		return
	var last := _shelves.size() - 1.0
	var to := float(_drag.pos) - (at.x - float(_drag.start)) / PITCH
	if to < 0.0:
		to *= 0.32
	elif to > last:
		to = last + (to - last) * 0.32
	_pos = to
	var trail: Array = _drag.trail
	trail.append([Time.get_ticks_msec(), at.x])
	if trail.size() > 6:
		trail.pop_front()


func _let_go(at: Vector2) -> void:
	var was := _drag
	_unpress()
	_drag = {}
	var moved: Vector2 = at - (was.from as Vector2)
	if bool(was.get("front", false)):
		if _sel != "" and absf(moved.x) > 34.0:
			_turn(1 if moved.x < 0.0 else -1)
		elif moved.length() < 14.0 and not bool(was.card):
			if _hero_rect().grow(8.0).has_point(at + global_position):
				_poke()
			else:
				_shut()
		return
	if bool(was.on):
		var trail: Array = was.trail
		var speed := (float(trail[-1][1]) - float(trail[0][1])) / maxf(16.0, float(trail[-1][0]) - float(trail[0][0]))
		# O dedo parou antes de soltar: não é um puxão.
		if Time.get_ticks_msec() - int(trail[-1][0]) > 90:
			speed = 0.0
		var start := roundi(float(was.pos))
		var way := _pos - float(was.pos)
		_vel = clampf(-speed * 1000.0 / PITCH, -7.0, 7.0)
		_go_to(start + (1 if speed < 0.0 else -1) if absf(speed) > FLICK else (start + signi(int(signf(way))) if absf(way) > FAR else start))
		return
	var cell: BagCell = was.cell
	if cell != null and is_instance_valid(cell) and moved.length() < 10.0 and cell.id in _shelves[_page].ids:
		_pick(cell.id)


func _unpress() -> void:
	var cell: Variant = _drag.get("cell")
	if cell != null and is_instance_valid(cell):
		(cell as BagCell).press(_anim, false)


## Tocar na coisa que está na frente: ela pula e o Tiro responde.
func _poke() -> void:
	if _busy:
		return
	Haptics.tap()
	_jelly_hero(430.0)
	MissionFx.of(self).sparks(_hero_rect().get_center(), 7, 58.0)
	_react(_sel)


func _hop_one() -> void:
	if not _shown or _busy or _moving or _sel != "" or _buying != "" or Motion.reduced or _shelves.is_empty() or not _drag.is_empty():
		return
	var cells := _shelves[_page].cells
	if not cells.is_empty():
		cells[randi() % cells.size()].hop(_anim)


# --- Quadro a quadro ------------------------------------------------------------------------------------------------------------------

func _wake() -> void:
	set_process(_shown and (_moving or (not Motion.reduced and (_hero.visible or _rays.visible or _lively()))))


func _lively() -> bool:
	return _page < _shelves.size() and _shelves[_page].cells.any(func(cell: BagCell) -> bool: return cell.lively())


func _process(delta: float) -> void:
	_clock += delta
	if _moving:
		_spring(delta)
	if Motion.reduced:
		_wake()
		return
	if _hero.visible and not _anim.busy(&"hero"):
		var turn := _clock * TAU / 2.8
		_hero_bob.position.y = -3.0 + 3.0 * cos(turn)
		_hero_bob.rotation_degrees = 1.4 * sin(turn)
	if _rays.visible:
		_rays.rotation = fmod(_clock / 26.0, 1.0) * TAU
	if _sel == "" and _buying == "" and _page < _shelves.size():
		for cell: BagCell in _shelves[_page].cells:
			cell.breathe(_clock)
	_wake()


func _place() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var x0 := roundf((size.x - WIDTH) / 2.0)
	_base = size.y - PetBackdrop.tab_extra(size.x)
	_feet = _base - FEET_UP
	_stage.position = Vector2(x0, 0.0)
	_stage.size = Vector2(WIDTH, size.y)
	for back: TextureRect in [_home, _soft]:
		var native := back.texture.get_size()
		var whole := native * maxf(size.x / native.x, size.y / native.y)
		back.position = (size - whole) / 2.0
		back.size = whole
	_rays.position = Vector2(HERO_X, _feet - 72.0) - _rays.size / 2.0
	_tiro.position = Vector2(0.0, _feet + 4.0)
	_tiro.away = BagTiro.AWAY - x0
	_space.position = SPACE_AT
	_cards.position = Vector2(0.0, _base - CARDS_UP)
	_dots.position = Vector2(0.0, _base - DOTS_UP)
	_balloon.position = Vector2(10.0, _base - BALLOON_UP)
	if _leave != null:
		_leave.position = Vector2(150.0, _base - CLOSE_UP)
	if _book == null and solo == "":
		_book = CookV2.header_button(_stage, "BagRecipeBook", "book", BOOK_AT, PetNotebook.open.bind("recipes"))
		_book.visible = false
	if _shown and size != _built_for:
		_settle()
		_key = ""
		_rebuild()
		_jump(_page)
		_sync(false)
	_built_for = size


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if not _drag.is_empty():
			var dragged := bool(_drag.get("on", false))
			_unpress()
			_drag = {}
			if dragged:
				_go_to(roundi(_pos))
