class_name NotebookTray
extends Control
## A caixa de madeira do Caderno: em cima as bolinhas (os lugares, ou os três grupos do Tiro), embaixo os cartões em
## páginas, iguais aos da caixa de sementes. Na aba Ajuda, seis cenas e o botão "Quero fazer!".

signal placed(id: String)
signal grouped(id: String)
signal tapped(id: String)
signal helped(index: int)
signal doing

const WIDE := 352.0
const GAP := 7.0
const SIDE := 16.0  # dos cartões até a beirada da caixa: a mesma sobra dos dois lados, sem subir na moldura
const ROOM := WIDE - 2.0 * SIDE
const GROUPS := [["truques", "Truques", "part_tiro.png"], ["roupas", "Roupas", "wear_yellow_bow.png"], ["medalhas", "Medalhas", ""], ["diario", "Diário", "part_book.png"]]
const DAYS := {"photo": "Foto nova", "taste": "Provou!", "grew": "Cresceu!", "walk": "Passeio", "rare": "Achado raro", "silk": "Pelagem", "spot": "Carinho"}
const ARROW := "res://assets/sprites/ui/cook_v2/cv_arrow.png"

var lines := 2  # fileiras de cartões que cabem
var tall := 66.0  # altura de um cartão com a caixa cheia
var strip: NotebookStrip
var pager: CardPager
var mode := ""  # mundo, tiro ou ajuda
var place_id := ""
var group_id := ""
var chosen := ""
var help := 0

var _wood: Control
var _prev: Button
var _next: Button
var _scenes: Array[Button] = []
var _go: Button
var _idle := 1.4


func _init() -> void:
	name = "NotebookTray"
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


static func height_for(row_count: int, card_tall: float) -> float:
	return 76.0 + row_count * card_tall + (row_count - 1) * GAP + 30.0


func build(row_count: int, card_tall: float) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_scenes.clear()
	_go = null
	lines = row_count
	tall = card_tall
	size = Vector2(WIDE, height_for(lines, tall))
	pivot_offset = size / 2.0
	_wood = NotebookKit.group(self, "Wood", Rect2(Vector2.ZERO, size))
	PlayBox.wood(_wood)
	strip = NotebookStrip.new()
	strip.position = Vector2(11, 4)
	strip.size = Vector2(WIDE - 22.0, 72)
	strip.picked.connect(_on_disc)
	add_child(strip)
	pager = CardPager.new()
	pager.name = "Cards"
	pager.prefix = "Card_"
	pager.position = Vector2(SIDE - GAP, 67)
	pager.size = Vector2(ROOM + 2.0 * GAP, size.y - 67.0)
	pager.dots_y = size.y - 21.5 - 24.0 - 67.0
	pager.maker = func() -> PageCard: return NotebookCard.new(pager.card_size)
	add_child(pager)
	pager.tapped.connect(func(id: String) -> void: tapped.emit(id))
	pager.turned.connect(func(_page: int) -> void: _sync_arrows())
	_prev = _arrow("PagePrev", 22.0, -1)
	_next = _arrow("PageNext", 276.0, 1)
	mode = ""


func _arrow(node_name: String, x: float, dir: int) -> Button:
	var button := NotebookKit.tap(self, node_name, Rect2(x, size.y - 44.0, 54, 44), func() -> void:
		var to := clampi(pager.page + dir, 0, pager.pages() - 1)
		if to != pager.page:
			pager.turn(to))
	var pic := NotebookKit.pic(button, KitchenFx.art(ARROW), Rect2(12, 9, 30, 30), "Arrow")
	pic.flip_h = dir < 0
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	return button


func _sync_arrows() -> void:
	var many := pager.visible and pager.pages() > 1
	_prev.visible = many
	_next.visible = many
	_prev.modulate.a = 1.0 if pager.page > 0 else 0.22
	_next.modulate.a = 1.0 if pager.page < pager.pages() - 1 else 0.22


func _on_disc(id: String) -> void:
	if mode == "mundo":
		placed.emit(id)
	else:
		grouped.emit(id)


# --- O que está na caixa ---------------------------------------------------------------------------

func show_world(place: String, sel: String, animate: bool = true) -> void:
	var before := mode
	mode = "mundo"
	chosen = sel
	_world_or_tiro(true)
	if before != mode:
		strip.fill(_discs(), place, animate)
	elif place != place_id:
		strip.choose(place)
	var other := before != mode or place != place_id
	place_id = place
	_deal(4, _world_cards(), other, animate)


func show_tiro(group: String, sel: String, animate: bool = true) -> void:
	var before := mode
	mode = "tiro"
	chosen = sel
	_world_or_tiro(true)
	if before != mode:
		strip.fill(_discs(), group, animate)
	elif group != group_id:
		strip.choose(group)
	var other := before != mode or group != group_id
	group_id = group
	_deal(4 if group == "roupas" else 3, _tiro_cards(), other, animate)


func show_help(index: int, animate: bool = true) -> void:
	var before := mode
	mode = "ajuda"
	help = index
	_world_or_tiro(false)
	if _scenes.is_empty():
		_build_help()
	for i in _scenes.size():
		_scenes[i].visible = true
		_choose_scene(i, i == index)
		if before != mode and animate and not Motion.reduced and is_inside_tree():
			_pop(_scenes[i], 0.03 + (i % 3) * 0.05 + (i / 3) * 0.06)
	_go.visible = true


func _world_or_tiro(on: bool) -> void:
	strip.visible = on
	pager.visible = on
	if on:
		for scene: Button in _scenes:
			scene.hide()
		if _go != null:
			_go.hide()
	_sync_arrows()


## Uma lista nova na caixa. Os cartões ficam mais altos quando sobra fileira.
func _deal(cols: int, list: Array[Dictionary], other: bool, animate: bool) -> void:
	if other:
		var rows := lines if list.size() > cols * lines else clampi(maxi(2, ceili(float(list.size()) / cols)), 1, lines)
		pager.cols = cols
		pager.rows = rows
		pager.card_size = Vector2((ROOM - (cols - 1) * GAP) / cols, minf(108.0, (lines * tall + (lines - 1) * GAP - (rows - 1) * GAP) / rows))
	pager.fill(list, other)
	pager.layout()
	if other:
		if chosen != "" and pager.page_of(chosen) > 0:
			pager.turn(pager.page_of(chosen), false)
		if animate and not Motion.reduced:
			pager.enter(0.03)
	elif chosen != "" and pager.page_of(chosen) != pager.page:
		pager.show_id(chosen, animate)
	_sync_arrows()


## Mudou o que se sabe (coisa nova entrou, roupa vestida): os mesmos cartões e bolinhas, com o dado de agora.
func refresh() -> void:
	if mode == "ajuda" or mode == "":
		return
	strip.refresh(_discs())
	pager.fill(_world_cards() if mode == "mundo" else _tiro_cards(), false)


func mark(sel: String) -> void:
	chosen = sel
	refresh()
	if sel != "" and pager.page_of(sel) != pager.page:
		pager.show_id(sel, true)


func card(id: String) -> NotebookCard:
	return pager.card(id) as NotebookCard


## Onde fica a bolinha de um lugar, na caixa.
func disc_spot(id: String) -> Vector2:
	var at := strip.middle_of(id)
	return strip.position + Vector2(clampf(at.x, 20.0, strip.size.x - 20.0), at.y)


func _discs() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if mode == "mundo":
		for place: Dictionary in NotebookModel.places():
			var have := NotebookModel.count(place.id)
			list.append({"id": place.id, "name": place.name, "icon": NotebookModel.icon(place.icon),
				"share": float(have.x) / maxi(1, have.y), "fresh": NotebookModel.place_fresh(place.id)})
		return list
	for group: Array in GROUPS:
		list.append({"id": group[0], "name": group[1], "icon": NotebookKit.art(group[2]) if group[2] != "" else NotebookModel.icon("mission:trophy"),
			"fresh": group[0] == "roupas" and NotebookModel.fresh().any(func(id: String) -> bool: return id[0] == "#")})
	return list


func _world_cards() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for id: String in NotebookModel.place(place_id).items:
		list.append(_thing(id))
	return list


func _thing(id: String) -> Dictionary:
	var fresh := NotebookModel.is_new(id)
	return {"id": id, "name": str(Database.codex.short.get(id, NotebookModel.title(id))), "texture": NotebookModel.picture(id), "selected": id == chosen,
		"part": 1.0 if NotebookModel.known(id) and not fresh else 0.0, "fresh": fresh}


## As roupas que ele tem vêm primeiro; na mesma ordem do jogo.
static func clothes() -> Array[String]:
	var mine: Array[String] = []
	var later: Array[String] = []
	for id: String in Database.collections:
		if NotebookModel.known("#" + id): mine.append("#" + id)
		elif GameState.has_overlay(id): later.append("#" + id)  # sem desenho no Tiro ainda não existe no jogo
	mine.append_array(later)
	return mine


static func tricks() -> Array[String]:
	var list: Array[String] = []
	for id: String in Database.progression.tricks:
		list.append(id)
	return list


func _tiro_cards() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	match group_id:
		"truques":
			for id: String in tricks():
				var frame := AtlasTexture.new()
				frame.atlas = NotebookKit.art("trick_%s.png" % id)
				var w := frame.atlas.get_width() / 6.0
				frame.region = Rect2(w * 5.0, 0, w, frame.atlas.get_height())
				var ok := GameState.trick_level(id) > 0 or GameState.progress.tricks.has(id)
				list.append({"id": id, "name": str(Database.progression.tricks[id].name), "texture": frame, "cols": 6, "dog": true,
					"part": 1.0 if ok else 0.0, "selected": id == chosen})
		"roupas":
			for id: String in clothes():
				list.append(_thing(id))
		"medalhas":
			for row: Dictionary in NotebookModel.medals():
				list.append({"id": str(row.id), "name": str(row.name), "texture": NotebookModel.icon(str(Database.codex.medals.get(row.id, "mission:star"))),
					"part": 1.0 if row.done else 0.0, "selected": str(row.id) == chosen})
		"diario":
			var entries := diary()
			for i in entries.size():
				list.append({"id": str(i), "name": str(DAYS.get(str(entries[i].get("kind", "")), "Lembrança")),
					"texture": NotebookPage.day_picture(entries[i]), "part": 1.0, "selected": str(i) == chosen})
	return list


## As lembranças, da mais nova para a mais antiga.
static func diary() -> Array:
	var list := GameState.growth.diary.duplicate()
	list.reverse()
	return list


# --- Ajuda ------------------------------------------------------------------------------------------

func _build_help() -> void:
	var w := (ROOM - 2.0 * GAP) / 3.0
	var h := (size.y - 13.0 - 14.0 - 54.0 - GAP) / 2.0
	var helps: Array = Database.codex.helps
	for i in helps.size():
		var button := NotebookKit.tap(self, "Help_" + str(helps[i].id), Rect2(SIDE + (i % 3) * (w + GAP), 13 + (i / 3) * (h + GAP), w, h), func() -> void: helped.emit(i))
		button.mouse_filter = Control.MOUSE_FILTER_STOP
		var paper := NinePatchRect.new()
		paper.name = "Art"
		paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for side: Side in [SIDE_LEFT, SIDE_RIGHT]:
			paper.set_patch_margin(side, 100)
		for side: Side in [SIDE_TOP, SIDE_BOTTOM]:
			paper.set_patch_margin(side, 110)
		paper.scale = Vector2.ONE / 3.0
		paper.position = Vector2(-8, -8)
		paper.size = Vector2(w + 16.0, h + 16.0) * 3.0
		button.add_child(paper)
		var frame := Control.new()
		frame.name = "Scene"
		frame.clip_contents = true
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.position = Vector2(6, 6)
		frame.size = Vector2(w - 12.0, h - 32.0)
		button.add_child(frame)
		var scene := NotebookKit.pic(frame, NotebookModel.scene(str(helps[i].scene)), Rect2(Vector2.ZERO, frame.size), "Picture")
		scene.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		NotebookKit.text(button, str(helps[i].name), Rect2(4, h - 26.0, w - 8.0, 21), [15, 14, 13], NotebookKit.INK, "Caption")
		_scenes.append(button)
	_go = NotebookKit.go(self, "Quero fazer!", Rect2(88, size.y - 62.0, 176, 48), func() -> void: doing.emit(), "DoIt")
	_go.mouse_filter = Control.MOUSE_FILTER_STOP


func _choose_scene(index: int, yes: bool) -> void:
	_scenes[index].set_meta("selected", yes)
	(_scenes[index].get_node("Art") as NinePatchRect).texture = SeedBox.art("card_want" if yes else "card")


static func _pop(node: Control, delay: float) -> void:
	node.pivot_offset = node.size / 2.0
	node.scale = Vector2.ONE * 0.01
	var tween := node.create_tween()
	tween.tween_interval(delay)
	tween.tween_method(func(p: float) -> void: node.scale = Vector2.ONE * HomeAnim.bezier(NotebookKit.SPRING, p), 0.01, 1.0, 0.33)


## De vez em quando um cartão já colorido dá um pulinho.
func _process(delta: float) -> void:
	_idle -= delta
	if _idle > 0.0 or Motion.reduced or mode in ["", "ajuda"] or pager.busy():
		return
	_idle = 1.7
	var here: Array[NotebookCard] = []
	var ids := pager.ids()
	for i in range(pager.page * pager.per_page(), mini(ids.size(), (pager.page + 1) * pager.per_page())):
		var one := card(ids[i])
		if one != null and float(one.get_meta("part", 0.0)) >= 1.0 and not bool(one.get_meta("selected", false)):
			here.append(one)
	if not here.is_empty():
		here.pick_random().hop()
