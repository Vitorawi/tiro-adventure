class_name GrowthPlaces
extends Control
## Os pedidos do crescer, todos à vista ao mesmo tempo e separados pelo lugar em que se faz (cozinha, quintal, Praça...).
## Cada lugar é um quadrinho ilustrado: fundo macio, chão nítido e as coisas em pé nele, com a plaquinha do nome e de
## quanto já foi. Não há ordem: nada é "o próximo". Só mostra; quem decide é a `GrowthPage`.
## Lugar, nome curto e origem de cada pedido: `data/growth_places.json`. Arte: `tools/crescer_lugares_art.py`.

signal picked(id: String)

const DIR := "res://assets/sprites/ui/growth/"
const MISSIONS := "res://assets/sprites/ui/missions/"
const PLACE_SHADER := preload("res://assets/shaders/growth_place.gdshader")
const FRAME := 4.0      # moldura creme
const RADIUS := 24.0
const HEAD := 14.0      # folga no alto de cada lugar: a etiqueta fica metade para fora
const FOOT := 7.0
const GAP := 15.0       # entre fileiras de lugares (cabe a metade da etiqueta)
const SIDE := 8.0       # entre dois lugares da mesma fileira
const PLATE_H := 37.0
const CELL_MIN := 72.0
const CELL_MAX := 132.0
const CREAM := Color("fffaf0")
const GOLD := Color("ffe493")
const GOLD_EDGE := Color("f2b930")
const GREEN := Color("dcf5b8")
const GREEN_EDGE := Color("7dbb3c")
const INK := Color("5a3214")
const SOFT := Color("8f6a45")
const TRACK := Color("ead9bb")
const FILL := Color("6cc02e")
const HOP_EVERY := 1.15

var things: Dictionary = {}  # id -> Thing
var _anim := HomeAnim.new()
var _sparks := Control.new()  # estrelinhas, por cima de tudo
var _panels: Array[Control] = []
var _clock := 0.0
var _next_hop := 1.6
var _last_hop := ""
var _movers: Array[Callable] = []  # sol, lua, vapor: recebem o relógio


## Um pedido em pé no chão do lugar.
class Thing:
	extends Button
	var view: Dictionary
	var body := Control.new()   # o que pula: desenho e visto
	var picture := TextureRect.new()
	var check: TextureRect
	var plate: Panel
	var finished := false
	var gift := false
	var tall := 60.0

	func _draw() -> void:
		var wide := picture.size.x * 0.34
		var up := clampf(-body.position.y / 14.0, 0.0, 1.0)
		draw_set_transform(Vector2(size.x / 2.0, tall - 1.0), 0.0, Vector2(1.0, 0.2))
		draw_circle(Vector2.ZERO, wide * (1.0 - up * 0.25), Color(0.25, 0.11, 0.02, 0.26 - up * 0.1))
		draw_circle(Vector2.ZERO, wide * 0.68 * (1.0 - up * 0.25), Color(0.25, 0.11, 0.02, 0.18))

	## `p` de 0 a 1: junta, sobe esticado e pousa.
	func hop(p: float, high: float) -> void:
		body.position.y = -sin(clampf((p - 0.18) / 0.6, 0.0, 1.0) * PI) * high
		body.scale = Vector2(float(HomeAnim.keys([0.0, 0.16, 0.45, 0.8, 0.9, 1.0], [1.0, 1.10, 0.95, 1.0, 1.08, 1.0], p)),
			float(HomeAnim.keys([0.0, 0.16, 0.45, 0.8, 0.9, 1.0], [1.0, 0.88, 1.06, 1.0, 0.92, 1.0], p)))
		queue_redraw()


func _init() -> void:
	name = "GrowthSteps"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sparks.name = "Sparks"
	_sparks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sparks)
	add_child(_anim)


# --- Quem vai em que lugar -------------------------------------------------------------------------------------

## O que a tabela diz deste pedido nesta fase: {place, name, from}.
static func entry(id: String, phase: String) -> Dictionary:
	var table: Dictionary = Database.growth_places.get("steps", {})
	var found: Dictionary = table.get(phase, {}).get(id, {})
	return found if not found.is_empty() else table.get("*", {}).get(id, {"place": "casa", "name": ""})


## As fileiras de lugares: [[{place, ids, cols, lines}, ...], ...]. Três pedidos ou mais ocupam a largura toda; os
## menores se juntam de dois em dois, com a largura de cada um conforme quantas coisas tem.
static func plan(ids: Array, phase: String) -> Array:
	var groups: Dictionary = {}
	for id: String in ids:
		var place := str(entry(id, phase).place)
		if not groups.has(place): groups[place] = []
		(groups[place] as Array).append(id)
	var wide: Array = []
	var small: Array = []
	for place: String in Database.growth_places.get("order", []):
		if not groups.has(place): continue
		var count := (groups[place] as Array).size()
		var lines := 2 if count > 4 else 1
		(wide if count > 2 else small).append({"place": place, "ids": groups[place], "cols": ceili(float(count) / lines), "lines": lines})
	var rows: Array = wide.map(func(one: Dictionary) -> Array: return [one])
	# Um de dois com um de um, sempre que der: a fileira fica com três coisas em vez de quatro apertadas ou duas largas.
	var pairs := small.filter(func(one: Dictionary) -> bool: return int(one.cols) == 2)
	var singles := small.filter(func(one: Dictionary) -> bool: return int(one.cols) == 1)
	while not pairs.is_empty() and not singles.is_empty() and singles.size() != pairs.size() + 1:
		rows.append([pairs.pop_front(), singles.pop_front()])
	while pairs.size() >= 2: rows.append([pairs.pop_front(), pairs.pop_front()])
	while singles.size() >= 2: rows.append([singles.pop_front(), singles.pop_front()])
	var rest := pairs + singles
	if not rest.is_empty(): rows.append(rest)
	return rows


static func lines_of(rows: Array) -> int:
	var total := 0
	for row: Array in rows: total += int(row[0].lines)
	return total


## Altura dos quadrinhos para uma altura de célula, e a célula que cabe numa altura.
static func tall_for(rows: Array, cell: float) -> float:
	return lines_of(rows) * cell + rows.size() * (HEAD + FOOT + FRAME * 2.0) + (rows.size() - 1) * GAP


static func cell_for(rows: Array, tall: float) -> float:
	return clampf((tall - tall_for(rows, 0.0)) / maxi(1, lines_of(rows)), CELL_MIN, CELL_MAX)


# --- Montagem --------------------------------------------------------------------------------------------------

## `views`: id -> {icon, need, have, done, gift}; `prefix`: nome dos botões (GrowthReq_ ou SilkReq_).
func build(rows: Array, views: Dictionary, phase: String, wide: float, cell: float, prefix: String) -> void:
	_anim.clear()
	for old: Control in _panels + _sparks.get_children():
		old.get_parent().remove_child(old)
		old.queue_free()
	_panels.clear()
	_movers.clear()
	things.clear()
	var y := 0.0
	for row: Array in rows:
		var tall := int(row[0].lines) * cell + HEAD + FOOT + FRAME * 2.0
		var cols := 0
		for one: Dictionary in row: cols += int(one.cols)
		var free := wide - SIDE * (row.size() - 1)
		var x := 0.0
		for one: Dictionary in row:
			var share := free * (float(one.cols) + 0.35) / (cols + 0.35 * row.size())
			_panel(one, Rect2(x, y, share, tall), cell, views, phase, prefix)
			x += share + SIDE
		y += tall + GAP
	size = Vector2(wide, y - GAP)
	move_child(_sparks, -1)


func _panel(one: Dictionary, rect: Rect2, cell: float, views: Dictionary, phase: String, prefix: String) -> void:
	var look: Dictionary = Database.growth_places.places[str(one.place)]
	var panel := Control.new()
	panel.name = "Place_" + str(one.place)
	panel.position = rect.position
	panel.size = rect.size
	panel.pivot_offset = rect.size / 2.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	_panels.append(panel)
	_plate(panel, Rect2(Vector2.ZERO, rect.size), CREAM, int(RADIUS), Color(0.30, 0.20, 0.02, 0.26), 6)
	var inside := Control.new()
	inside.name = "Inside"
	inside.position = Vector2.ONE * FRAME
	inside.size = rect.size - Vector2.ONE * FRAME * 2.0
	inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(inside)
	_cover(inside, str(look.back), Rect2(Vector2.ZERO, inside.size), 0.006)
	_far_things(inside, str(one.place), cell)
	var object_tall := cell - PLATE_H - 3.0
	for line in int(one.lines):
		var floor_y := HEAD + line * cell + object_tall
		if look.get("shelf", false):
			_strip(inside, str(look.ground), floor_y - 7.0, 20.0)
		elif line == int(one.lines) - 1:
			_strip(inside, str(look.ground), floor_y - 12.0, inside.size.y - floor_y + 12.0)
	_near_things(inside, str(one.place), HEAD + object_tall)
	var margin := 5.0
	var cell_wide := (inside.size.x - margin * 2.0) / int(one.cols)
	for i in (one.ids as Array).size():
		var id := str(one.ids[i])
		var line := i / int(one.cols)
		var in_line := mini(int(one.cols), (one.ids as Array).size() - line * int(one.cols))
		var shift := (inside.size.x - in_line * cell_wide) / 2.0
		var thing := _thing(id, views[id], entry(id, phase), Vector2(cell_wide, cell - 3.0), object_tall)
		thing.name = prefix + id
		thing.position = Vector2(shift + (i % int(one.cols)) * cell_wide, HEAD + line * cell)
		inside.add_child(thing)
		things[id] = thing
	# Etiqueta do lugar, metade para fora.
	var words := str(look.name)
	var tag_wide := HomeText.width_of(words, 15) + 24.0
	var tag := _plate(panel, Rect2(16.0, -12.0, tag_wide, 27.0), Color(str(look.color)), 14, Color(0.30, 0.16, 0.02, 0.25), 3)
	tag.name = "PlaceTag"
	(tag.get_theme_stylebox("panel") as StyleBoxFlat).border_color = CREAM
	(tag.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(3)
	HomeUi.text(tag, words, Rect2(0, -1, tag_wide, 27), 15, Color.WHITE, Color.WHITE, 0, "PlaceName")


static func _plate(host: Control, rect: Rect2, color: Color, radius: int, shade: Color, spread: int) -> Panel:
	var plate := HomeUi.patch(host, rect, color, radius)
	var style := plate.get_theme_stylebox("panel") as StyleBoxFlat
	style.shadow_color = shade
	style.shadow_size = spread
	style.shadow_offset = Vector2(0, spread * 0.5)
	style.anti_aliasing_size = 0.6
	return plate


## Peça recortada pelos cantos redondos do quadrinho. `move`: quanto passeia (fundo) ou balança (pano).
func _cut(host: Control, file: String, rect: Rect2, zoom: Vector2, focus: Vector2, drift := 0.0, sway := 0.0) -> TextureRect:
	var texture := load(DIR + file) as Texture2D
	var picture := TextureRect.new()
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.position = rect.position
	picture.size = rect.size
	var paint := ShaderMaterial.new()
	paint.shader = PLACE_SHADER
	paint.set_shader_parameter("panel", host.size)
	paint.set_shader_parameter("spot", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
	paint.set_shader_parameter("radius", RADIUS - FRAME)
	paint.set_shader_parameter("zoom", zoom)
	paint.set_shader_parameter("focus", focus)
	paint.set_shader_parameter("drift", 0.0 if Motion.reduced else drift)
	paint.set_shader_parameter("sway", 0.0 if Motion.reduced else sway)
	picture.material = paint
	host.add_child(picture)
	return picture


func _cover(host: Control, file: String, rect: Rect2, drift: float) -> void:
	var texture := load(DIR + file) as Texture2D
	var shape := rect.size.x / rect.size.y / (float(texture.get_width()) / texture.get_height())
	var zoom := Vector2(1.0, 1.0 / shape) if shape > 1.0 else Vector2(shape, 1.0)
	_cut(host, file, rect, zoom * 0.96, Vector2(0.5, 0.5), drift)


## Chão de um lado a outro, sem esticar: usa só a parte que cabe.
func _strip(host: Control, file: String, y: float, tall: float) -> void:
	var texture := load(DIR + file) as Texture2D
	var part := Vector2(minf(1.0, host.size.x * 2.2 / texture.get_width()), 1.0)
	_cut(host, file, Rect2(0.0, y, host.size.x, tall), part, Vector2(0.5, 0.0)).name = "Ground"


func _deco(host: Control, path: String, rect: Rect2) -> TextureRect:
	return GrowthPage.art(host, load(path), rect, "Deco")


## O que fica atrás das coisas: sol e lua, chafariz, bandeirinhas.
func _far_things(host: Control, place: String, cell: float) -> void:
	match place:
		"dia":
			var sun := _deco(host, "res://assets/sprites/ui/day/sun.png", Rect2(9.0, 19.0, 38.0, 38.0))
			var moon := _deco(host, "res://assets/sprites/ui/day/moon.png", Rect2(host.size.x - 45.0, 17.0, 34.0, 34.0))
			for one: TextureRect in [sun, moon]: one.pivot_offset = one.size / 2.0
			_movers.append(func(t: float) -> void:
				sun.rotation = sin(t * 0.7) * 0.16
				sun.scale = Vector2.ONE * (1.0 + sin(t * 1.6) * 0.03)
				moon.rotation = sin(t * 0.8 + 1.4) * 0.11
				moon.position.y = 17.0 + sin(t * 0.9) * 1.6)
		"praca":
			var floor_y := HEAD + cell - PLATE_H - 14.0
			var lamp := _deco(host, DIR + "deco_lamp.png", Rect2(host.size.x - 17.0, floor_y - 56.0, 12.0, 62.0))
			lamp.modulate = Color(1, 1, 1, 0.92)


## O que fica na frente do chão e em cima do quadrinho: cortininha e flores.
func _near_things(host: Control, place: String, floor_y: float) -> void:
	match place:
		"cozinha":
			var tall := host.size.x * 84.0 / 900.0 * 1.0
			tall = clampf(tall, 24.0, 32.0)
			_cut(host, "deco_curtain.png", Rect2(0.0, 0.0, host.size.x, tall), Vector2(minf(1.0, host.size.x / 900.0 * 84.0 / tall), 1.0), Vector2(0.5, 0.0), 0.0, 0.004).name = "Curtain"
		"quintal", "praca":
			var flowers := _deco(host, DIR + "deco_flowers.png", Rect2(-3.0, floor_y - 13.0, 25.0, 18.0))
			flowers.pivot_offset = Vector2(flowers.size.x / 2.0, flowers.size.y)
			_movers.append(func(t: float) -> void: flowers.rotation = sin(t * 1.3) * 0.05)


func _thing(id: String, view: Dictionary, about: Dictionary, cell: Vector2, object_tall: float) -> Thing:
	var thing := Thing.new()
	thing.view = view
	thing.finished = bool(view.done)
	thing.gift = bool(view.gift)
	thing.set_meta("done", thing.finished)
	thing.focus_mode = Control.FOCUS_NONE
	thing.size = cell
	thing.tall = object_tall
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		thing.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var side := clampf(minf(cell.x - 16.0, object_tall + 7.0), 34.0, 88.0)
	thing.body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thing.body.size = Vector2(cell.x, object_tall)
	thing.body.pivot_offset = Vector2(cell.x / 2.0, object_tall)
	thing.add_child(thing.body)
	var icon := thing.picture
	icon.name = "StepIcon"
	icon.texture = view.icon
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture_filter = UiKit.filter_for(view.icon)
	icon.position = Vector2((cell.x - side) / 2.0, object_tall - side + 2.0)
	icon.size = Vector2(side, side)
	thing.body.add_child(icon)
	_write(thing, id, about)
	thing.pressed.connect(func() -> void: picked.emit(id))
	return thing


## A plaquinha: o nome e, embaixo, quanto já foi, de onde vem ou "Feito!".
func _write(thing: Thing, id: String, about: Dictionary) -> void:
	var view := thing.view
	var rect := Rect2(3.0, thing.size.y - PLATE_H, thing.size.x - 6.0, PLATE_H)
	var back := GOLD if thing.finished else (GREEN if thing.gift else CREAM)
	thing.plate = _plate(thing, rect, back, 12, Color(0.30, 0.14, 0.02, 0.24), 3)
	thing.plate.name = "StepPlate"
	thing.plate.pivot_offset = rect.size / 2.0
	if thing.finished or thing.gift:
		var style := thing.plate.get_theme_stylebox("panel") as StyleBoxFlat
		style.border_color = GOLD_EDGE if thing.finished else GREEN_EDGE
		style.set_border_width_all(2)
	var wide := rect.size.x
	var title := HomeUi.text(thing.plate, "", Rect2(3.0, 1.0, wide - 6.0, 20.0), 15, INK, INK, 0, "StepName")
	HomeText.fit(title, str(about.get("name", "")) if str(about.get("name", "")) != "" else str(view.short), wide - 8.0, [16, 15, 14, 13, 12] as Array[int], 1)
	var line := Rect2(3.0, 18.0, wide - 6.0, 16.0)
	if thing.finished:
		HomeUi.text(thing.plate, "Feito!", line, 13, Color("3d8a14"), INK, 0, "StepNote")
		var medal := 25.0
		thing.check = GrowthPage.art(thing.body, GrowthPage.CHECK, Rect2(minf(thing.picture.position.x + thing.picture.size.x - medal * 0.62, thing.size.x - medal), maxf(thing.picture.position.y - 5.0, -8.0), medal, medal), "StepCheck")
		thing.check.pivot_offset = thing.check.size / 2.0
	elif thing.gift:
		HomeUi.text(thing.plate, "Pode dar!", line, 13, Color("3d8a14"), INK, 0, "StepNote")
	elif int(view.need) > 1:
		var words := "%d de %d" % [int(view.have), int(view.need)]
		# Placa estreita com número grande ("12 de 15"): letra um ponto menor, para não encostar na borda.
		var words_size := 13 if HomeText.width_of(words, 13) + 36.0 <= wide else 12
		var words_wide := HomeText.width_of(words, words_size)
		var bar_wide := clampf(wide - words_wide - 24.0, 12.0, 74.0)
		var left := (wide - bar_wide - words_wide - 6.0) / 2.0
		var track := HomeUi.patch(thing.plate, Rect2(left, 22.5, bar_wide, 8.0), TRACK, 4)
		track.name = "StepBar"
		var part := clampf(float(view.have) / float(view.need), 0.0, 1.0)
		if part > 0.0:
			HomeUi.patch(track, Rect2(0.0, 0.0, maxf(8.0, bar_wide * part), 8.0), FILL, 4)
		var count := HomeUi.text(thing.plate, words, Rect2(left + bar_wide + 6.0, 18.0, words_wide + 4.0, 16.0), words_size, Color("c26a10"), INK, 0, "StepCount")
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	else:
		var note := HomeUi.text(thing.plate, "", line, 13, SOFT, INK, 0, "StepNote")
		HomeText.fit(note, str(about.get("from", "")), wide - 6.0, [13, 12] as Array[int], 1)


# --- Movimento -------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if Motion.reduced or not is_visible_in_tree(): return
	_clock += delta
	for move: Callable in _movers: move.call(_clock)
	if _clock >= _next_hop:
		_next_hop = _clock + HOP_EVERY
		_hop_someone()


## De tempo em tempo uma coisa que ainda falta dá um pulinho (uma por vez, em qualquer ordem). A que já dá para
## entregar pula mais.
func _hop_someone() -> void:
	var waiting: Array = things.keys().filter(func(id: String) -> bool: return not (things[id] as Thing).finished and id != _last_hop)
	var gifts := waiting.filter(func(id: String) -> bool: return (things[id] as Thing).gift)
	if waiting.is_empty(): waiting = things.keys()
	if waiting.is_empty(): return
	_last_hop = gifts.pick_random() if not gifts.is_empty() and randf() < 0.5 else waiting.pick_random()
	hop(_last_hop, 9.0)


func hop(id: String, high: float) -> void:
	var thing := things.get(id) as Thing
	if thing == null or _anim.busy([&"in", id]): return
	_anim.run([&"hop", id], 620, func(p: float) -> void:
		if is_instance_valid(thing): thing.hop(p, high), HomeAnim.LINEAR)


## Os lugares chegam um atrás do outro e as coisas pulam para dentro deles.
func enter(delay: float) -> void:
	if Motion.reduced: return
	for i in _panels.size():
		var panel := _panels[i]
		_anim.run([&"panel", i], 340, func(p: float) -> void:
			if not is_instance_valid(panel): return
			panel.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.62, 1.0], [0.82, 1.025, 1.0], p))
			panel.modulate.a = minf(1.0, p * 2.2), HomeAnim.EASE_OUT, delay + i * 75.0)
		var order := 0
		for id: String in things:
			var thing := things[id] as Thing
			if not panel.is_ancestor_of(thing): continue
			_anim.run([&"in", id], 420, func(p: float) -> void:
				if not is_instance_valid(thing): return
				thing.body.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.5, 0.78, 1.0], [0.0, 1.16, 0.95, 1.0], p))
				thing.plate.modulate.a = clampf(p * 2.0 - 0.3, 0.0, 1.0), HomeAnim.EASE_OUT, delay + 170.0 + i * 75.0 + order * 55.0)
			order += 1
	_next_hop = _clock + (delay + 1500.0) / 1000.0


## O pedido acabou de ficar pronto: a coisa pula, o visto bate e saem estrelinhas.
func celebrate(id: String) -> void:
	var thing := things.get(id) as Thing
	if thing == null: return
	hop(id, 18.0)
	_anim.run([&"stamp", id], 460, func(p: float) -> void:
		if not is_instance_valid(thing): return
		thing.plate.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.3, 0.7, 1.0], [0.9, 1.12, 0.98, 1.0], p))
		if thing.check != null:
			thing.check.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.45, 0.75, 1.0], [2.8, 0.82, 1.12, 1.0], p))
			thing.check.modulate.a = minf(1.0, p * 3.0))
	burst(_sparks, _anim, middle(id), 9, 52.0)


## O pedido que a pessoa está olhando ganha a moldura dourada.
func mark(id: String) -> void:
	for other: String in things:
		var thing := things[other] as Thing
		var style := thing.plate.get_theme_stylebox("panel") as StyleBoxFlat
		var chosen := other == id
		style.border_color = GOLD_EDGE if chosen or thing.finished else GREEN_EDGE
		style.set_border_width_all(3 if chosen else (2 if thing.finished or thing.gift else 0))


## Meio do desenho do pedido, nas medidas deste nó.
func middle(id: String) -> Vector2:
	var thing := things.get(id) as Thing
	if thing == null: return size / 2.0
	return get_global_transform().affine_inverse() * (thing.get_global_transform() * Vector2(thing.size.x / 2.0, thing.tall * 0.55))


## Estrelinhas que saem de um ponto e somem.
static func burst(host: Control, anim: HomeAnim, at: Vector2, count: int, reach: float) -> void:
	if Motion.reduced: return
	for i in count:
		var angle := TAU * (i + randf() * 0.6) / count
		var side := randf_range(13.0, 21.0)
		var star := GrowthPage.art(host, load(DIR + "star.png"), Rect2(at - Vector2.ONE * side / 2.0, Vector2.ONE * side), "Star")
		star.pivot_offset = star.size / 2.0
		var far := Vector2(cos(angle), sin(angle)) * reach * randf_range(0.7, 1.15)
		var spin := randf_range(-2.0, 2.0)
		anim.run([&"star", star.get_instance_id()], 620, func(p: float) -> void:
			if not is_instance_valid(star): return
			star.position = at - star.size / 2.0 + far * p + Vector2(0.0, 26.0 * p * p)
			star.rotation = spin * p
			star.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.3, 1.0], [0.3, 1.1, 0.0], p)), HomeAnim.EASE_OUT, 0.0, func() -> void:
				if is_instance_valid(star): star.queue_free())
