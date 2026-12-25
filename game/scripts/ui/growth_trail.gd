class_name GrowthTrail
extends Control
## A trilha do crescer: a cena é a interface. No alto, numa nuvem, está o próximo Tiro inteiro; cada pedido é uma
## pedra do caminho até ele (dourada = feita, com o anel = em andamento, acesa = a da vez); o Tiro de hoje pula de
## pedra em pedra. Embaixo, um balão com o pedido escolhido e UM botão. Só mostra: quem decide é a `GrowthPage`.
##
## `setup({phase, next, next_name, prize, steps: [{id, icon, title, text, have, need, done, button, green, callback}]})`

signal acted(id: String)
signal grow
signal closed
signal history

const DIR := "res://assets/sprites/ui/growth/"
const MISSIONS := "res://assets/sprites/ui/missions/"
const ART := Vector2(864.0, 1536.0)
## O meio do caminho pintado no fundo (medidas do desenho): começa embaixo, à esquerda, e sobe até a nuvem.
const ROAD: Array[Vector2] = [Vector2(40, 1156), Vector2(150, 1150), Vector2(320, 1136), Vector2(500, 1112), Vector2(645, 1068), Vector2(722, 985),
	Vector2(655, 902), Vector2(500, 862), Vector2(330, 842), Vector2(210, 800), Vector2(168, 725), Vector2(235, 655),
	Vector2(400, 625), Vector2(560, 600), Vector2(672, 555), Vector2(676, 500), Vector2(600, 450), Vector2(500, 405), Vector2(440, 368)]
const FIRST_X := 118.0     # a primeira pedra (medida do desenho)
const BALLOON_H := 104.0
const BALLOON_GAP := 8.0
const CLOUD := Vector2(252.0, 167.0)
const CLOUD_Y := 4.0
const NEXT_Y := 19.0
const STONE := 78.0        # desenho da pedra na frente; lá em cima fica com 70%
const DOG := 78.0
const HOP_MS := 330.0
const GOLD := Color("ffcf6b")

var data: Dictionary = {}
var selected := ""

var _anim := HomeAnim.new()
var _world := Control.new()
var _back := TextureRect.new()
var _ground := Control.new()   # pedras e o Tiro, na ordem de quem está mais perto
var _sky := Control.new()
var _air := Control.new()
var _stones: Dictionary = {}   # id -> Stone
var _order: Array[String] = []
var _curve := Curve2D.new()    # o caminho na tela
var _spots: Array[float] = []  # distância de cada pedra no caminho
var _dog: Node2D
var _dog_at := Vector2.ZERO
var _dog_yaw := Vector2.RIGHT
var _dog_run := 0.0
var _dog_stone := -1           # pedra em que ele está (-1 = antes da primeira)
var _cloud: Control
var _next: Control
var _gift: TextureRect         # ao lado dele na nuvem: o que ganha quando crescer
var _rays: TextureRect
var _tag: Control
var _balloon: Control
var _inside: Control
var _tail: TextureRect
var _butterflies: Array[Dictionary] = []
var _clock := 0.0
var _ready_now := false
var _k := 1.0
var _shift := Vector2.ZERO


## Uma pedra do caminho.
class Stone:
	extends Button
	var step: Dictionary
	var span := 60.0
	var art := TextureRect.new()
	var figure := TextureRect.new()
	var check := TextureRect.new()
	var state := ""
	var chosen := false
	var filled := 0.0
	var body := Control.new()
	var icon_y := 0.0
	var covered := false
	var mossy := false  # uma sim, uma não: as que faltam não ficam todas iguais

	func build(from: Dictionary, wide: float, moss: bool) -> void:
		step = from
		mossy = moss
		span = wide
		name = "GrowthReq_" + str(step.id)
		focus_mode = Control.FOCUS_NONE
		for style: String in ["normal", "hover", "disabled", "focus", "pressed", "hover_pressed"]:
			add_theme_stylebox_override(style, StyleBoxEmpty.new())
		size = Vector2(maxf(46.0, wide), maxf(46.0, wide * 0.95))
		body.name = "Body"
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.size = Vector2(wide, wide * 250.0 / 384.0)
		body.position = Vector2((size.x - wide) / 2.0, size.y / 2.0 - body.size.y * 0.44)
		body.pivot_offset = Vector2(wide / 2.0, body.size.y * 0.6)
		body.draw.connect(_ring)
		add_child(body)
		for part: Array in [[art, Rect2(Vector2.ZERO, body.size)], [figure, Rect2(wide * 0.215, wide * -0.235, wide * 0.57, wide * 0.57)], [check, Rect2(wide * 0.63, wide * 0.24, wide * 0.36, wide * 0.36)]]:
			var picture: TextureRect = part[0]
			picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
			picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			picture.position = part[1].position
			picture.size = part[1].size
			picture.pivot_offset = part[1].size / 2.0
			body.add_child(picture)
		art.show_behind_parent = true
		icon_y = figure.position.y
		figure.pivot_offset = Vector2(figure.size.x / 2.0, figure.size.y)
		figure.texture = step.icon
		figure.texture_filter = UiKit.filter_for(step.icon)
		check.texture = load("res://assets/sprites/ui/home/step_done.png")
		put("done" if step.done else "todo")

	func put(next: String) -> void:
		state = next
		art.texture = load(GrowthTrail.DIR + {"done": "stone_gold", "now": "stone_now", "todo": "stone_moss" if mossy else "stone"}[next] + ".png")
		check.visible = next == "done"
		filled = 0.0 if next == "done" or int(step.need) <= 1 else clampf(float(step.have) / float(step.need), 0.0, 1.0)
		body.queue_redraw()

	## O anel do que já foi feito e o contorno claro da escolhida, na borda de cima da pedra.
	func _ring() -> void:
		var middle := Vector2(span * 190.0 / 384.0, span * 95.0 / 384.0)
		var reach := Vector2(span * 163.0 / 384.0, span * 81.0 / 384.0)
		if chosen:
			_arc(middle, reach * 1.03, 0.0, 1.0, Color.WHITE, 3.0)
		if filled > 0.0:
			_arc(middle, reach * 0.86, 0.0, 1.0, Color(0.55, 0.33, 0.10, 0.28), span * 0.072)
			_arc(middle, reach * 0.86, 0.0, filled, Color("63b52c"), span * 0.072)

	func _arc(middle: Vector2, reach: Vector2, from: float, to: float, color: Color, wide: float) -> void:
		var points := PackedVector2Array()
		var count := maxi(4, int(48.0 * (to - from)))
		for i in count + 1:
			var angle := -PI / 2.0 + TAU * lerpf(from, to, float(i) / count)
			points.append(middle + Vector2(cos(angle), sin(angle)) * reach)
		body.draw_polyline(points, color, wide, true)


func _init() -> void:
	name = "GrowthTrail"
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_anim)
	for layer: Control in [_world, _ground, _sky, _air]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_world)
	_back.name = "Back"
	_back.texture = load(DIR + "trail.webp")
	_back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_back.stretch_mode = TextureRect.STRETCH_SCALE
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world.add_child(_back)
	_world.add_child(_sky)
	_world.add_child(_ground)
	_world.add_child(_air)


func setup(from: Dictionary) -> void:
	data = from
	var done: Array[String] = []
	var rest: Array[String] = []
	for step: Dictionary in data.steps:
		(done if step.done else rest).append(str(step.id))
	var now := str(data.get("now", ""))
	if rest.has(now):
		rest.erase(now)
		rest.push_front(now)
	_order = done + rest
	selected = rest[0] if not rest.is_empty() else ""
	_dog_stone = done.size() - 1


func step_of(id: String) -> Dictionary:
	for step: Dictionary in data.steps:
		if str(step.id) == id: return step
	return {}


# --- Montagem ------------------------------------------------------------------------------------------------

func place(area: Vector2) -> void:
	size = area
	_k = maxf(area.x / ART.x, area.y / ART.y)
	_shift = Vector2((area.x - ART.x * _k) / 2.0, clampf(area.y - BALLOON_H - BALLOON_GAP - 20.0 - 1250.0 * _k, area.y - ART.y * _k, 0.0))
	for layer: Control in [_world, _ground, _sky, _air]:
		layer.size = area
	_world.pivot_offset = Vector2(area.x / 2.0, area.y * 0.25)
	_back.position = _shift
	_back.size = ART * _k
	_trace()
	_build_cloud()
	_build_stones()
	_build_dog()
	_build_buttons()
	_build_butterflies()
	_build_balloon()


func _on_screen(point: Vector2) -> Vector2:
	return _shift + point * _k


## Tamanho das coisas conforme a distância: 1 embaixo, 0,7 lá em cima.
func _far(y: float) -> float:
	return clampf(remap(y, _on_screen(Vector2(0, 440)).y, _on_screen(Vector2(0, 1150)).y, 0.70, 1.0), 0.66, 1.04)


## O caminho na tela e a distância de cada pedra: o vão encolhe com a distância, mas menos que as pedras.
func _trace() -> void:
	_curve = Curve2D.new()
	_curve.bake_interval = 2.0
	for i in ROAD.size():
		var before := ROAD[maxi(0, i - 1)]
		var after := ROAD[mini(ROAD.size() - 1, i + 1)]
		var bend := (after - before) * _k / 6.0
		_curve.add_point(_on_screen(ROAD[i]), -bend, bend)
	var first := _on_screen(Vector2(FIRST_X, 0.0)).x
	var stop := CLOUD_Y + CLOUD.y + 34.0
	var weights: Array[float] = []
	var marks: Array[float] = []
	var total := 0.0
	var at := 0.0
	var started := false
	while at <= _curve.get_baked_length():
		var spot := _curve.sample_baked(at)
		if not started and spot.x >= maxf(first, 40.0): started = true
		if started:
			if spot.y < stop: break
			marks.append(at)
			weights.append(total)
			total += 2.0 / pow(_far(spot.y), 0.45)
		at += 2.0
	_spots.clear()
	var count := _order.size()
	for i in count:
		var goal := total * (float(i) + (0.5 if count < 8 else 0.0)) / (float(count) if count < 8 else float(maxi(1, count - 1)))
		var j := 0
		while j < weights.size() - 1 and weights[j] < goal: j += 1
		_spots.append(marks[j])


func stone_at(index: int) -> Vector2:
	if index < 0: return _curve.sample_baked(maxf(0.0, _spots[0] - 62.0))
	return _curve.sample_baked(_spots[index])


func _build_stones() -> void:
	var big := 1.0 if _order.size() > 9 else 1.18
	for i in range(_order.size() - 1, -1, -1):  # as de cima primeiro: quem está perto fica na frente
		var at := stone_at(i)
		var stone := Stone.new()
		stone.build(step_of(_order[i]), STONE * big * _far(at.y), i % 2 == 1)
		stone.position = at - stone.size / 2.0
		stone.pivot_offset = stone.size / 2.0
		stone.set_meta("y", at.y)
		var id := _order[i]
		stone.pressed.connect(func() -> void: choose(id))
		_ground.add_child(stone)
		_stones[id] = stone
	_light()


func _light() -> void:
	for id: String in _order:
		var stone: Stone = _stones[id]
		var now := id == _current()
		var state := "done" if step_of(id).done else ("now" if now else "todo")
		if stone.state != state: stone.put(state)
		if stone.chosen != (id == selected):
			stone.chosen = id == selected
			stone.body.queue_redraw()


## O pedido da vez: o primeiro que falta na ordem do caminho.
func _current() -> String:
	for id: String in _order:
		if not step_of(id).done: return id
	return ""


func _build_dog() -> void:
	var figure: Dictionary = DogLook.figure(str(data.phase))
	_dog = IsoPet.new() if IsoPet.has_pet(figure.body) else IsoFigure.new()
	_ground.add_child(_dog)
	_dog.call("setup", figure.body, 3)
	_put_dog(_rest_spot(_dog_stone))
	_dog.call("stand", &"se")


## Onde ele espera: na última pedra feita ou, quando taparia as que faltam, na grama ao lado dela.
func _rest_spot(index: int) -> Vector2:
	var at := stone_at(index) + Vector2(0, 3)
	if index < 0: return at
	var tall := DOG * _far(at.y)
	var best := at
	var least := INF
	for step: Vector2 in ([Vector2.ZERO, Vector2(-0.62, 0.10), Vector2(0.62, 0.10), Vector2(-0.8, -0.2), Vector2(0.8, -0.2), Vector2(0.0, 0.42)] as Array[Vector2]):
		var feet := at + step * tall
		if feet.x < tall * 0.45 or feet.x > size.x - tall * 0.45: continue
		var area := Rect2(feet.x - tall * 0.42, feet.y - tall * 0.95, tall * 0.84, tall * 1.0)
		var cost := step.length() * 60.0
		for i in _order.size():
			if i == index: continue
			var wide: float = (_stones[_order[i]] as Stone).span
			var hit := area.intersection(Rect2(stone_at(i) - Vector2(wide, wide * 0.9) / 2.0, Vector2(wide, wide * 0.9))).get_area()
			cost += hit * (4.0 if _order[i] == _current() else (0.6 if step_of(_order[i]).done else 1.6))
		if cost < least:
			least = cost
			best = feet
	return best


## Com ele em cima, o desenho e o visto da pedra somem (senão ficam aparecendo por trás dele); voltam quando ele sai.
func _cover_stone() -> void:
	for i in _order.size():
		var stone: Stone = _stones[_order[i]]
		var off := _dog_at - stone_at(i)
		var under := absf(off.x) < stone.span * 0.4 and off.y > -10.0 and off.y < stone.span * 0.55
		if stone.covered == under: continue
		stone.covered = under
		var quick := 1.0 if Motion.reduced else 170.0
		_anim.to(stone.figure, ^"scale", Vector2.ZERO if under else Vector2.ONE, quick, HomeAnim.EASE_IN_OUT)
		_anim.to(stone.check, ^"modulate:a", 0.0 if under else 1.0, quick, HomeAnim.EASE_IN_OUT)


func _put_dog(at: Vector2, lift: float = 0.0) -> void:
	_dog_at = at
	_dog.position = at - Vector2(0, lift)
	_dog.call("set_height", DOG * _far(at.y) * (1.0 if _order.size() > 9 else 1.12))
	var index := 0
	for child: Node in _ground.get_children():
		if child != _dog and float(child.get_meta("y", 0.0)) <= at.y + 1.0: index += 1
	if _dog.get_index() != index: _ground.move_child(_dog, index)
	_cover_stone()


func _picture(host: Control, texture: Texture2D, rect: Rect2, node_name: String) -> TextureRect:
	return GrowthPage.art(host, texture, rect, node_name)


func _build_cloud() -> void:
	_cloud = Control.new()
	_cloud.name = "NextCloud"
	_cloud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cloud.size = CLOUD
	_cloud.position = Vector2((size.x - CLOUD.x) / 2.0, CLOUD_Y)
	_cloud.pivot_offset = CLOUD / 2.0
	_sky.add_child(_cloud)
	_rays = _picture(_cloud, load(MISSIONS + "rays.png"), Rect2(CLOUD / 2.0 - Vector2(210, 210), Vector2(420, 420)), "Rays")
	_rays.pivot_offset = _rays.size / 2.0
	_rays.modulate = Color(1.0, 0.93, 0.55, 0.0)
	_picture(_cloud, load(DIR + "cloud.png"), Rect2(Vector2.ZERO, CLOUD), "CloudArt")
	_next = Control.new()
	_next.name = "NextTiro"
	_next.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_next.size = Vector2(82, 118)
	_next.position = Vector2(CLOUD.x / 2.0 - 41.0, NEXT_Y)
	_next.pivot_offset = Vector2(41, 116)
	_cloud.add_child(_next)
	var body := str(DogLook.figure(str(data.next)).body)
	_picture(_next, load(DIR + ("next_young" if body == "young" else "next_adult") + ".png"), Rect2(0, 0, 82, 118), "Picture")
	_gift = _picture(_cloud, load(MISSIONS + "gift.png"), Rect2(CLOUD.x / 2.0 + 47.0, 92.0, 40.0, 40.0), "NextGift")
	_gift.pivot_offset = Vector2(20, 38)
	_tag = Control.new()
	_tag.name = "NextTag"
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cloud.add_child(_tag)
	_write_tag()
	var tap := GrowthPage._bare_button()
	tap.name = "NextTap"
	tap.position = Vector2(20, 8)
	tap.size = CLOUD - Vector2(40, 8)
	tap.pressed.connect(func() -> void: choose("next"))
	_cloud.add_child(tap)


## Etiqueta da nuvem: o nome dele crescido e quanto já foi.
func _write_tag() -> void:
	for old: Node in _tag.get_children(): old.free()
	var ready := 0
	for step: Dictionary in data.steps: ready += 1 if step.done else 0
	var words := str(data.next_name)
	var count := "%d/%d" % [ready, data.steps.size()]
	var one := HomeText.width_of(words, 18)
	var two := HomeText.width_of(count, 18)
	var wide := one + two + 34.0
	_tag.size = Vector2(wide, 29.0)
	_tag.position = Vector2((CLOUD.x - wide) / 2.0, CLOUD.y - 30.0)
	_tag.pivot_offset = _tag.size / 2.0
	HomeUi.patch(_tag, Rect2(Vector2.ZERO, _tag.size), Palette.WOOD_INK, 14)
	HomeUi.text(_tag, words, Rect2(12.0, 0.0, one + 2.0, 28.0), 18, Palette.WOOD_CREAM, Palette.WOOD_INK, 0, "NextName")
	HomeUi.text(_tag, count, Rect2(20.0 + one, 0.0, two + 4.0, 28.0), 18, GOLD, Palette.WOOD_INK, 0, "NextCount")


func _build_buttons() -> void:
	var close := GrowthPage.round_button(self, "CloseButton", "close", Vector2(size.x - 29.0, 32.0))
	close.pressed.connect(func() -> void: closed.emit())
	var book := GrowthPage.round_button(self, "GrowthHistoryButton", "book", Vector2(29.0, 32.0))
	book.pressed.connect(func() -> void: history.emit())


func _build_butterflies() -> void:
	for i in 2:
		var wing := _picture(_sky, load(DIR + "butterfly_0.png"), Rect2(0, 0, 22, 20), "Butterfly_%d" % i)
		wing.pivot_offset = Vector2(11, 10)
		if i == 1: wing.modulate = Color(1.0, 0.86, 0.55)
		_butterflies.append({"node": wing, "seed": i * 37.0, "home": _on_screen(Vector2(330, 780) if i == 0 else Vector2(300, 540))})


# --- O balão do pedido ---------------------------------------------------------------------------------------

func _balloon_rect() -> Rect2:
	var wide := minf(size.x - 14.0, 400.0)
	return Rect2((size.x - wide) / 2.0, size.y - BALLOON_H - BALLOON_GAP, wide, BALLOON_H)


func _build_balloon() -> void:
	var rect := _balloon_rect()
	_balloon = GrowthPage.box(self, rect, "GrowthNextCard")
	_balloon.pivot_offset = Vector2(rect.size.x / 2.0, 0.0)
	_tail = _picture(_balloon, load(MISSIONS + "ui_tail.png"), Rect2(0, -13.0, 32.0, 18.0), "Tail")
	_inside = Control.new()
	_inside.name = "Inside"
	_inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inside.size = rect.size
	_inside.pivot_offset = rect.size / 2.0
	_balloon.add_child(_inside)
	_fill()
	_tail.position.x = _tail_x()


func _tail_x() -> float:
	var x := size.x / 2.0
	if _stones.has(selected): x = (_stones[selected] as Stone).position.x + (_stones[selected] as Stone).size.x / 2.0
	return clampf(x - _balloon.position.x - 16.0, 22.0, _balloon.size.x - 54.0)


func _fill() -> void:
	for old: Node in _inside.get_children():
		_inside.remove_child(old)
		old.queue_free()
	var wide := _inside.size.x
	if _current() == "":
		_fill_grow()
		return
	if selected == "next":
		_fill_next()
		return
	var step := step_of(selected)
	if step.is_empty(): return
	var counted := not bool(step.done) and int(step.need) > 1
	_name_tag(str(step.title), "%d/%d" % [step.have, step.need] if counted else "")
	var disc := HomeUi.pic(_inside, "nova_disc", Rect2(12.0, 21.0, 68.0, 68.0), "StepDisc")
	_picture(disc, step.icon, Rect2(11.0, 10.0, 46.0, 46.0), "StepIcon")
	if counted:
		var part := float(step.have) / float(step.need)
		disc.draw.connect(func() -> void:
			disc.draw_arc(Vector2(34, 34), 31.0, 0.0, TAU, 48, Color(0.55, 0.33, 0.10, 0.25), 5.0, true)
			if part > 0.0: disc.draw_arc(Vector2(34, 34), 31.0, -PI / 2.0, -PI / 2.0 + TAU * part, 48, Color("63b52c"), 5.0, true))
	var action := not bool(step.done)
	var room := wide - 90.0 - (112.0 if action else 16.0)
	var line := HomeUi.text(_inside, "", Rect2(88.0, 17.0, room, 74.0), 18, Palette.WOOD_INK, Palette.WOOD_INK, 0, "GrowthHint_" + str(step.id))
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	HomeText.fit(line, "Feito! Isso já ajudou ele a crescer." if step.done else str(step.text), room, [18, 17, 16, 15] as Array[int], 3)
	if step.done:
		_picture(_inside, GrowthPage.CHECK, Rect2(58.0, 66.0, 26.0, 26.0), "StepDone")
	if not action: return
	var button := GrowthPage.go_button(_inside, Rect2(wide - 110.0, 29.0, 100.0, 50.0), str(step.button), bool(step.get("green", false)), 21)
	button.name = "GrowthNextAction"
	var id := str(step.id)
	button.pressed.connect(func() -> void: acted.emit(id))


## A etiqueta escura do nome, por cima da borda do balão (igual à das Missões).
func _name_tag(words: String, count: String = "") -> void:
	var one := HomeText.width_of(words, 16)
	var two := HomeText.width_of(count, 16) if count != "" else 0.0
	var wide := one + 22.0 + (two + 7.0 if count != "" else 0.0)
	var back := HomeUi.patch(_inside, Rect2(16.0, -13.0, wide, 26.0), Palette.WOOD_INK, 13)
	back.name = "StepTag"
	HomeUi.text(back, words, Rect2(10.0, 0.0, one + 2.0, 25.0), 16, Palette.WOOD_CREAM, Palette.WOOD_INK, 0, "StepTitle")
	if count != "": HomeUi.text(back, count, Rect2(16.0 + one, 0.0, two + 4.0, 25.0), 16, GOLD, Palette.WOOD_INK, 0, "StepCount")


## Tocaram na nuvem: o que ele ganha quando crescer.
func _fill_next() -> void:
	_name_tag("Quando ele crescer")
	_picture(_inside, load(MISSIONS + "gift.png"), Rect2(20.0, 24.0, 58.0, 58.0), "UnlocksIcon")
	var room := _inside.size.x - 108.0
	var line := HomeUi.text(_inside, "", Rect2(94.0, 16.0, room, 74.0), 20, Palette.WOOD_INK, Palette.WOOD_INK, 0, "UnlocksText")
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	HomeText.fit(line, str(data.prize), room, [20, 19, 18, 17] as Array[int], 2)


func _fill_grow() -> void:
	var wide := 266.0
	var button := GrowthPage.go_button(_inside, Rect2((_inside.size.x - wide) / 2.0, 22.0, wide, 64.0), "Crescer!", true, 30)
	button.name = "GrowButton"
	button.pressed.connect(func() -> void: grow.emit())


# --- Movimento -----------------------------------------------------------------------------------------------

## A chegada: a câmera assenta, a nuvem e as pedras aparecem, ele vem pulando pelas pedras feitas até a dele.
func intro() -> void:
	var from := maxi(-1, _dog_stone - 3)
	_anim.run(&"camera", 900.0, func(p: float) -> void: _world.scale = Vector2.ONE * lerpf(1.10, 1.0, p), [0.2, 0.7, 0.2, 1.0])
	_anim.run(&"cloud", 520.0, func(p: float) -> void:
		_cloud.scale = Vector2.ONE * HomeAnim.keys([0.0, 0.6, 0.8, 1.0], [0.0, 1.10, 0.97, 1.0], p)
		_cloud.modulate.a = minf(1.0, p * 3.0), HomeAnim.LINEAR, 180.0)
	for i in _order.size():
		var stone: Stone = _stones[_order[i]]
		_anim.run([&"stone", i], 300.0, func(p: float) -> void:
			stone.body.scale = Vector2.ONE * HomeAnim.keys([0.0, 0.6, 0.8, 1.0], [0.0, 1.16, 0.95, 1.0], p), HomeAnim.LINEAR, 260.0 + 45.0 * i)
	_balloon.scale = Vector2.ONE
	var home := _balloon.position.y
	_anim.run(&"balloon", 420.0, func(p: float) -> void:
		_balloon.position.y = home + HomeAnim.keys([0.0, 0.7, 1.0], [150.0, -7.0, 0.0], p), HomeAnim.EASE_OUT, 820.0)
	if _dog_stone >= 0 and not Motion.reduced:
		_put_dog(_rest_spot(from) if from < 0 else stone_at(from))
		_dog.modulate.a = 0.0
		_anim.run(&"dog_in", 160.0, func(p: float) -> void: _dog.modulate.a = p, HomeAnim.LINEAR, 520.0)
		_anim.run(&"wait", 640.0, func(_p: float) -> void: pass, HomeAnim.LINEAR, 0.0, func() -> void: _hop_to(from + 1, _dog_stone))


## Pula de pedra em pedra até `goal`; em cada uma ela afunda um pouco e solta estrelinhas.
func _hop_to(index: int, goal: int, done := Callable()) -> void:
	if index > goal:
		if done.is_valid(): done.call()
		return
	var last := index == goal
	var from := _dog_at
	var to := _rest_spot(goal) if last else stone_at(index) + Vector2(0, 2)
	var way := (to - from).normalized() if to.distance_to(from) > 1.0 else _dog_yaw
	_dog_yaw = way
	var high := 17.0 + from.distance_to(to) * 0.10
	var was := [0.0]
	_anim.run(&"hop", HOP_MS + (60.0 if last else 0.0), func(p: float) -> void:
		var flight := clampf(remap(p, 0.10, 0.90, 0.0, 1.0), 0.0, 1.0)
		_dog_run += (flight - was[0]) * 26.0
		was[0] = flight
		_dog.call("walk", &"se", way, _dog_run, 1.0)
		_put_dog(from.lerp(to, flight), sin(flight * PI) * high)
		var squash: float = HomeAnim.keys([0.0, 0.10, 0.30, 0.78, 0.92, 1.0], [1.0, 0.88, 1.08, 1.05, 0.88, 1.0], p)
		_dog.scale = Vector2(2.0 - squash, squash), HomeAnim.LINEAR, 0.0, func() -> void:
		_dog_stone = index
		_press_stone(index)
		if last:
			var ahead := _current()
			_dog.call("stand", &"se" if ahead == "" or (_stones[ahead] as Stone).position.x > _dog_at.x - 20.0 else &"sw")
		_hop_to(index + 1, goal, done))


func _press_stone(index: int) -> void:
	if index < 0 or index >= _order.size(): return
	var stone: Stone = _stones[_order[index]]
	_anim.run([&"press", index], 320.0, func(p: float) -> void:
		var low: float = HomeAnim.keys([0.0, 0.25, 0.65, 1.0], [0.90, 0.86, 1.05, 1.0], p)
		stone.body.scale = Vector2(2.0 - low, low), HomeAnim.LINEAR)
	burst(stone_at(index) + Vector2(0, -6), 5, 30.0)


func choose(id: String) -> void:
	if id == selected: return
	selected = id
	_light()
	Haptics.tap()
	if _stones.has(id):
		var stone: Stone = _stones[id]
		_anim.run([&"pick", id], 340.0, func(p: float) -> void:
			stone.body.scale = Vector2.ONE * HomeAnim.keys([0.0, 0.3, 0.6, 1.0], [1.0, 1.20, 0.96, 1.0], p), HomeAnim.LINEAR)
		_dog.call("stand", &"se" if stone.position.x + stone.size.x / 2.0 > _dog_at.x else &"sw")
	else:
		_cheer_next()
	_swap()


## O balão troca de assunto: o de dentro sai encolhendo, o rabinho corre até a pedra, o novo entra com um pulinho.
func _swap() -> void:
	_tail.visible = _stones.has(selected)  # a nuvem não fica embaixo do balão: sem rabinho
	_anim.to(_tail, ^"position:x", _tail_x(), 260.0, HomeAnim.EASE_IN_OUT)
	_anim.run(&"swap", 90.0, func(p: float) -> void:
		_inside.modulate.a = 1.0 - p
		_inside.scale = Vector2.ONE * lerpf(1.0, 0.94, p), HomeAnim.EASE_IN, 0.0, func() -> void:
		_fill()
		_anim.run(&"swap", 230.0, func(p: float) -> void:
			_inside.modulate.a = minf(1.0, p * 2.2)
			_inside.scale = Vector2.ONE * HomeAnim.keys([0.0, 0.6, 1.0], [0.94, 1.02, 1.0], p), HomeAnim.LINEAR))


func _cheer_next() -> void:
	_anim.run(&"cheer", 620.0, func(p: float) -> void:
		var jump := absf(sin(p * TAU)) * (1.0 - p * 0.5)
		_next.position.y = NEXT_Y - 10.0 * jump
		_gift.rotation = sin(p * TAU * 2.0) * 0.16 * (1.0 - p)
		_gift.scale = Vector2.ONE * HomeAnim.keys([0.0, 0.3, 0.7, 1.0], [1.0, 1.22, 0.97, 1.0], p), HomeAnim.LINEAR)


## Um pedido acabou de ser cumprido: a pedra vira ouro, o de cima comemora, ele pula até ela e a próxima acende.
func complete(id: String) -> void:
	var step := step_of(id)
	step.done = true
	step.have = step.need
	var index := _order.find(id)
	var stone: Stone = _stones[id]
	_anim.run([&"gold", id], 240.0, func(p: float) -> void:
		stone.body.scale = Vector2(cos(p * PI / 2.0), 1.0 + 0.12 * p), HomeAnim.EASE_IN, 0.0, func() -> void:
		stone.put("done")
		burst(stone_at(index) + Vector2(0, -8), 14, 62.0)
		Haptics.success()
		_anim.run([&"gold", id], 420.0, func(p: float) -> void:
			var wide: float = HomeAnim.keys([0.0, 0.35, 0.6, 0.8, 1.0], [0.0, 1.22, 0.94, 1.03, 1.0], p)
			stone.body.scale = Vector2(wide, HomeAnim.keys([0.0, 0.35, 0.7, 1.0], [1.12, 1.18, 0.97, 1.0], p)), HomeAnim.LINEAR)
		stone.check.pivot_offset = stone.check.size / 2.0
		_anim.run([&"check", id], 380.0, func(p: float) -> void:
			stone.check.scale = Vector2.ONE * HomeAnim.keys([0.0, 0.6, 1.0], [0.0, 1.35, 1.0], p), HomeAnim.LINEAR, 200.0)
		_write_tag()
		_anim.run(&"tag", 420.0, func(p: float) -> void:
			_tag.scale = Vector2.ONE * HomeAnim.keys([0.0, 0.4, 0.7, 1.0], [1.0, 1.22, 0.96, 1.0], p), HomeAnim.LINEAR)
		_cheer_next()
		_hop_to(_dog_stone + 1, index, func() -> void:
			selected = _current()
			_light()
			_swap()
			if selected == "":
				_all_ready()
			else:
				var next: Stone = _stones[selected]
				_anim.run([&"pick", selected], 420.0, func(p: float) -> void:
					next.body.scale = Vector2.ONE * HomeAnim.keys([0.0, 0.35, 0.65, 1.0], [1.0, 1.24, 0.95, 1.0], p), HomeAnim.LINEAR)))


## Tudo dourado: a nuvem brilha e o botão de crescer toma o lugar do pedido.
func _all_ready() -> void:
	_ready_now = true
	_tail.visible = false
	(_balloon.get_node("Box") as CanvasItem).visible = false
	_anim.run(&"rays", 500.0, func(p: float) -> void: _rays.modulate.a = p * 0.95, HomeAnim.EASE_OUT)
	burst(_cloud.position + CLOUD / 2.0, 22, 130.0)
	_world.pivot_offset = Vector2(size.x / 2.0, 0.0)
	_anim.run(&"near", 900.0, func(p: float) -> void: _world.scale = Vector2.ONE * lerpf(1.0, 1.05, p), HomeAnim.EASE_IN_OUT)
	_dog.call("react", "bark")


## Estrelinhas que se abrem a partir de um ponto e caem um pouco.
func burst(at: Vector2, count: int, reach: float) -> void:
	if Motion.reduced: return
	for i in count:
		var star := _picture(_air, load(DIR + "star.png"), Rect2(at - Vector2(8, 9), Vector2(16, 18)), "Star")
		star.pivot_offset = Vector2(8, 9)
		var way := Vector2.from_angle(TAU * i / count + randf_range(-0.3, 0.3)) * reach * randf_range(0.6, 1.0)
		var spin := randf_range(-1.6, 1.6)
		var top := randf_range(0.7, 1.35)
		_anim.run([&"star", star.get_instance_id()], randf_range(480.0, 760.0), func(p: float) -> void:
			star.position = at - Vector2(8, 9) + way * (1.0 - pow(1.0 - p, 2.4)) * Vector2(1.0, 0.75) + Vector2(0, 26.0 * p * p)
			star.rotation = spin * p
			star.scale = Vector2.ONE * HomeAnim.keys([0.0, 0.25, 0.7, 1.0], [0.0, top, top * 0.8, 0.0], p), HomeAnim.LINEAR, 0.0, star.queue_free)


func _process(delta: float) -> void:
	if Motion.reduced or _cloud == null: return
	_clock += delta
	if not _anim.busy(&"cloud"): _cloud.position.y = CLOUD_Y + sin(_clock * 1.5) * 2.4
	if not _anim.busy(&"cheer"):
		var breath := sin(_clock * 2.6)
		_next.scale = Vector2(1.0 - breath * 0.006, 1.0 + breath * 0.012)
		_next.position.y = NEXT_Y
		var shake := fmod(_clock, 4.6)  # o presente se mexe de vez em quando: dá para tocar na nuvem
		_gift.rotation = sin(shake * 26.0) * 0.10 * (1.0 - shake / 0.5) if shake < 0.5 else 0.0
	if _ready_now:
		_rays.rotation += delta * 0.35
		var hop := fmod(_clock, 1.5)
		_next.position.y = NEXT_Y - (absf(sin(hop / 0.7 * PI)) * 9.0 if hop < 0.7 else 0.0)
	for fly: Dictionary in _butterflies:
		var t := _clock * 0.55 + float(fly.seed)
		var wing: TextureRect = fly.node
		var to: Vector2 = fly.home + Vector2(sin(t) * 40.0 + sin(t * 2.3) * 14.0, sin(t * 1.7) * 13.0 + cos(t * 3.1) * 5.0)
		wing.flip_h = to.x < wing.position.x
		wing.position = to
		wing.scale.x = 0.35 + 0.65 * absf(sin(_clock * 13.0 + float(fly.seed)))
	# A pedra da vez dá um pulinho de vez em quando: é para ela que se vai.
	var now := _current()
	if now != "" and not _anim.busy():
		var stone: Stone = _stones[now]
		var beat := fmod(_clock, 2.8)
		stone.figure.position.y = stone.icon_y - (sin(beat / 0.42 * PI) * 5.0 if beat < 0.42 else 0.0)
