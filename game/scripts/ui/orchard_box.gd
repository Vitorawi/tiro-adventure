class_name OrchardBox
extends PlayBox
## O pomar: uma caixa de madeira sobe por cima do Sítio com as árvores de fruta. Colorida = pegue; verdinha = crescendo,
## com o tempo embaixo. O alto do jogo (Tiro, moedas, pedido) e a barra de abas continuam à vista e funcionando.
## Abre por `PlayBox.open("orchard")` (`RoomView.open_orchard_tray`). Regras no `GameState` (`harvest_orchard`): aqui só
## mostra e pede. Uma árvore por fruta de `config.json → farm.orchard_fruit`. Ver docs/plans/pomar/README.md.

const ART := "res://assets/sprites/ui/orchard/"
const WIDE := 344.0
const TALL := 304.0
const EDGE := 13.0                # madeira em volta do gramado
const TOP := 172.0                # abaixo da faixa do pedido
const ROUND := 17.0
const TREE := 150.0               # largura da árvore
const FOOT_Y := 210.0             # pé das árvores, dentro da caixa
const WOOD := Color("6a3214")
const PILL := Color("55321b")
const DONE := Color("7c9c2c")
## Onde cada fruta fica na copa (fração do desenho) e o tamanho dela.
const TREES := {
	"apple": {"at": [Vector2(0.30, 0.42), Vector2(0.68, 0.50), Vector2(0.52, 0.24)], "px": 41.0},
	"banana": {"at": [Vector2(0.34, 0.53), Vector2(0.67, 0.52), Vector2(0.50, 0.36)], "px": 48.0},
}

var _trees: Array[Tree2] = []
var _all: Button
var _leaves: Array[Dictionary] = []
var _air: Control
var _hand: GuideHand
var _time := 0.0
var _idle := 0.0
var _settled := false


## Desenhos da caixa: as `FarmHands` carregam antes, para abrir sem pausa.
static func art_paths() -> PackedStringArray:
	var result := PackedStringArray([ART + "lawn.png", SeedBox.DIR + "box3.png"])
	for item: String in Database.farm.orchard_fruit:
		for part: String in ["tree_", "ripe_", "green_"]:
			result.append(ART + part + item + ".png")
	result.append("res://assets/sprites/ui/path/btn_green.png")
	return result


static func _tex(file: String) -> Texture2D:
	return load(ART + file + ".png") as Texture2D


func _build(shell: Control) -> void:
	var perf := PerfRecorder.begin()
	_host = shell
	name = "PlayBox"
	z_index = 7
	z_as_relative = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_STOP
	_host.add_child(self)
	size = _host.size
	_box = Control.new()
	_box.name = "OrchardBox"
	_box.size = Vector2(WIDE, TALL)
	_box.pivot_offset = Vector2(WIDE / 2.0, TALL)
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_box)
	_place()
	_make_wood()
	var fruits: Array = Database.farm.orchard_fruit.keys()
	for i in fruits.size():
		var tree := Tree2.new()
		tree.setup(self, str(fruits[i]), i)
		var wide := (WIDE - 2.0 * EDGE) / fruits.size()
		tree.position = Vector2(EDGE + wide * (i + 0.5) + (i - (fruits.size() - 1) / 2.0) * -6.0, FOOT_Y)
		_box.add_child(tree)
		_trees.append(tree)
	_air = Control.new()
	_air.name = "Leaves"
	_air.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_air.position = Vector2(EDGE, EDGE)
	_air.size = Vector2(WIDE, TALL) - Vector2.ONE * 2.0 * EDGE
	_air.clip_contents = true
	_air.draw.connect(_draw_leaves)
	_box.add_child(_air)
	_all = green(_box, "PickAll", "Pegar tudo", Vector2(WIDE / 2.0, TALL - 4.0), Vector2(164, 46), 21)
	_all.pressed.connect(pick_all)
	_make_close()
	(_box.get_node("CloseBox") as Control).position = Vector2(WIDE - 40.0, -12.0)
	_main = _host if _host.has_method("set_row2_blocker") else null
	_look(true)
	_host.resized.connect(_on_resized)
	Events.sheet_requested.connect(_on_sheet)
	Events.sheet_close_requested.connect(close)
	Events.world_requested.connect(_on_world)
	_sync(true)
	if not Motion.reduced:
		_box.scale = Vector2(0.86, 0.8)
		_box.modulate.a = 0.0
		var tween := create_tween().set_parallel()
		tween.tween_property(_box, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(_box, "modulate:a", 1.0, 0.14)
	_settled = true
	PerfRecorder.end("farm.orchard_open", perf)


func _place() -> void:
	# Entre a faixa do pedido e as abas, com mais folga embaixo (o "Pegar tudo" e os avisos moram ali).
	var free := _tabs_top() - TOP - TALL
	_rest_y = TOP + 8.0 + maxf(0.0, free - 30.0) * 0.4
	_box.position = Vector2(roundf((_host.size.x - WIDE) / 2.0), _rest_y)


func _tabs_top() -> float:
	var art := _host.find_child("TabBarArt", true, false) as Control
	return art.global_position.y - _host.global_position.y if art != null and art.is_visible_in_tree() else _host.size.y - 110.0


## Sem mexer na câmera: o mapa fica onde a pessoa o deixou, só se calam os balões e a barra do mundo.
func _look(on: bool) -> void:
	if not is_instance_valid(_room):
		return
	_room.hush_balloons(on)
	if on:
		_bar = _host.find_child("WorldBar", true, false) as CanvasItem
		if _bar != null:
			_bar_was = _bar.visible
			_bar.visible = false
	elif is_instance_valid(_bar) and _bar_was:
		_bar.visible = true


## Só a faixa entre o pedido e as abas é desta tela: o alto do jogo e a barra continuam recebendo o dedo.
func _has_point(point: Vector2) -> bool:
	return point.y > TOP - 4.0 and point.y < _tabs_top() - 14.0


## O aviso (sem espaço, por exemplo) fica embaixo da caixa.
func notice_line() -> float:
	return _host.global_position.y + _tabs_top() - 18.0


func _make_wood() -> void:
	var shadow := Panel.new()
	var style := SeedBox._pill(WOOD, 24, WOOD, 0)
	style.shadow_color = Color(0.2, 0.1, 0.02, 0.45)
	style.shadow_size = 14
	style.shadow_offset = Vector2(0, 6)
	shadow.add_theme_stylebox_override("panel", style)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.position = Vector2(3, 3)
	shadow.size = _box.size - Vector2(6, 6)
	_box.add_child(shadow)
	var planks := NinePatchRect.new()
	planks.name = "Wood"
	planks.texture = SeedBox.art("box3")
	for side: String in ["left", "top", "right", "bottom"]:
		planks.set("patch_margin_" + side, 84)
	planks.size = _box.size * 3.0
	planks.scale = Vector2.ONE / 3.0
	planks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(planks)
	var lawn := Control.new()
	lawn.name = "Lawn"
	lawn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lawn.position = Vector2(EDGE, EDGE)
	lawn.size = _box.size - Vector2.ONE * 2.0 * EDGE
	var texture := _tex("lawn")
	lawn.draw.connect(func() -> void:
		var points := PackedVector2Array()
		var uvs := PackedVector2Array()
		var s := lawn.size
		for corner in 4:
			var center := Vector2(ROUND if corner in [0, 3] else s.x - ROUND, ROUND if corner < 2 else s.y - ROUND)
			for step in 9:
				var p := center + Vector2.from_angle(PI + corner * PI / 2.0 + step * PI / 16.0) * ROUND
				points.append(p)
				uvs.append(Vector2(p.x / s.x, p.y / s.x * texture.get_width() / texture.get_height()))
		lawn.draw_colored_polygon(points, Color.WHITE, uvs, texture)
		var rim := SeedBox._pill(Color.TRANSPARENT, int(ROUND) + 1, WOOD, 3)
		rim.draw_center = false
		lawn.draw_style_box(rim, Rect2(Vector2.ONE * -1.0, s + Vector2.ONE * 2.0)))
	_box.add_child(lawn)


## Botão verde pintado, centrado em `at`, que afunda com o dedo.
static func green(parent: Control, node_name: String, caption: String, at: Vector2, area: Vector2, px: int) -> Button:
	var button := Button.new()
	button.name = node_name
	button.focus_mode = Control.FOCUS_NONE
	for phase: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(phase, StyleBoxEmpty.new())
	button.size = area
	button.position = at - area / 2.0
	button.pivot_offset = area / 2.0
	YardPath._plank(button, "btn_green", Rect2(Vector2.ZERO, area))
	HomeUi.text(button, caption, Rect2(0, 0, area.x, area.y - 3.0), px, Color.WHITE, Color("2f6a08"), 5, "Text")
	button.button_down.connect(func() -> void: button.scale = Vector2.ONE * 0.93)
	button.button_up.connect(func() -> void: button.scale = Vector2.ONE)
	parent.add_child(button)
	return button


# --- Pegar --------------------------------------------------------------------------

func ripe() -> Array[Tree2]:
	return _trees.filter(func(tree: Tree2) -> bool: return tree.mature)


func pick(item: String) -> void:
	if closing or _moved:
		return
	for tree in _trees:
		if tree.item == item:
			_take(tree, 0.0)


func pick_all() -> void:
	if closing or _moved:
		return
	var wait := 0.0
	for tree in ripe():
		_take(tree, wait)
		wait += 130.0


func _take(tree: Tree2, wait: float) -> void:
	tree.sway()
	_idle = 0.0
	if not tree.mature:
		return
	var had := GameState.orchard_amount(tree.item)
	var spots := tree.fruit_points()
	# Os voos são desta tela (as frutas saem da árvore): o `CollectFx` fica quieto.
	CollectFx.quiet = true
	var error := GameState.harvest_orchard(tree.item, tree.get_global_rect().position)
	CollectFx.quiet = false
	if error != "":
		Events.notice_requested.emit("error", error, "")
		return
	var still := GameState.orchard_remaining(tree.item) <= 0
	var got := had - (GameState.orchard_amount(tree.item) if still else 0)
	Haptics.success()
	_drop_leaves(tree)
	_fly(tree, spots, got, wait)
	_sync()


## Cada fruta voa para quem pediu (a primeira, se a faixa a quer) ou para a Mochila, que solta o "+N".
func _fly(tree: Tree2, spots: Array[Vector2], got: int, wait: float) -> void:
	if Motion.reduced or not is_inside_tree():
		return
	var fx := MissionFx.of(self)
	var texture := _tex("ripe_" + tree.item)
	var hud := _host.get_node_or_null("TopBar") as Hud
	var bag := _bag_point()
	var to_bag := got
	for i in mini(got, spots.size()):
		var goal := Vector2.INF
		if i == 0 and hud != null and hud.next_step != null:
			goal = hud.next_step.wants(tree.item)
		if goal.is_finite():
			hud.next_step.expect(1.4)
			to_bag -= 1
			fx._arc(fx._take(texture, spots[i], tree.px), spots[i], goal, 620.0, [0.0, 0.4, 1.0], Vector2(0.4, 0.4), 30.0, [1.0, 1.15, 0.5], hud.next_step.caught, wait)
		elif bag.is_finite():
			var last := i == mini(got, spots.size()) - 1
			var count := to_bag
			fx._arc(fx._take(texture, spots[i], tree.px), spots[i], bag, 680.0, [0.0, 0.35, 1.0], Vector2(0.3, 0.0), 54.0, [1.0, 1.2, 0.5],
				_landed.bind(_host, bag, count if last else 0), wait + i * 90.0)


func _bag_point() -> Vector2:
	var bag := _host.find_child("BagTab", true, false) as Control
	var faces: Variant = _host.get("_faces")
	if bag == null or not bag.is_visible_in_tree() or not faces is Dictionary or not (faces as Dictionary).has(&"bag"):
		return Vector2.INF
	return bag.global_position + ((faces as Dictionary)[&"bag"] as NavTab).icon_center()


## Estática: a caixa pode ter fechado no meio do voo.
static func _landed(host: Variant, at: Vector2, count: int) -> void:
	if not is_instance_valid(host):
		return
	var faces: Variant = (host as Control).get("_faces")
	if faces is Dictionary and (faces as Dictionary).has(&"bag"):
		((faces as Dictionary)[&"bag"] as NavTab).reward_arrived()
	if count <= 0:
		return
	var layer := MissionFx.of(host as Control)
	var old := layer.get_node_or_null("BagCount")
	if old != null:
		count += int(old.get_meta("count"))
		layer.remove_child(old)
		old.queue_free()
	var badge := Panel.new()
	badge.name = "BagCount"
	badge.set_meta("count", count)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_stylebox_override("panel", SeedBox._pill(Color("63b021"), 16, SeedBox.CREAM, 3))
	badge.size = Vector2(38, 32)
	badge.pivot_offset = badge.size / 2.0
	badge.position = at + Vector2(-19, -62)
	layer.add_child(badge)
	HomeUi.text(badge, "+%d" % count, Rect2(0, 0, 38, 31), 17, Color.WHITE)
	badge.scale = Vector2.ZERO
	var tween := badge.create_tween()
	tween.tween_property(badge, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.9)
	tween.tween_property(badge, "scale", Vector2.ZERO, 0.16)
	tween.tween_callback(badge.queue_free)


# --- Folhas -------------------------------------------------------------------------

func _drop_leaves(tree: Tree2) -> void:
	if Motion.reduced:
		return
	for i in 9:
		_leaves.append({"tex": FarmFx.tex("leaf%d" % (1 + i % 3)), "p": tree.position - _air.position + Vector2(randf_range(-0.4, 0.4), randf_range(-0.9, -0.4)) * TREE,
			"v": Vector2(randf_range(-25, 25), randf_range(15, 55)), "r": randf() * TAU, "w": randf_range(-2.5, 2.5), "px": randf_range(8, 14), "t": 0.0})


func _draw_leaves() -> void:
	for leaf in _leaves:
		_air.draw_set_transform(leaf.p, leaf.r)
		var px: float = leaf.px
		_air.draw_texture_rect(leaf.tex, Rect2(-px / 2.0, -px / 2.0, px, px), false, Color(1, 1, 1, clampf((1.3 - float(leaf.t)) * 3.0, 0.0, 1.0)))


# --- Um quadro ----------------------------------------------------------------------

## Lê o `GameState`: o que amadureceu salta e ganha o botão.
func _sync(first: bool = false) -> void:
	for tree in _trees:
		tree.sync(first)
	var show := ripe().size() > 1
	if show and not _all.visible and not first:
		tree_pop(_all)
	_all.visible = show


static func tree_pop(node: Control) -> void:
	if Motion.reduced:
		return
	node.scale = Vector2.ONE * 0.3
	node.create_tween().tween_property(node, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	super(delta)
	if closing:
		return
	_time += delta
	_idle += delta
	_sync()
	for tree in _trees:
		tree.step(_time, delta)
	if not _leaves.is_empty():
		for leaf in _leaves:
			leaf.t += delta
			leaf.v.y += 50.0 * delta
			leaf.p += leaf.v * delta
			leaf.r += leaf.w * delta
		_leaves = _leaves.filter(func(leaf: Dictionary) -> bool: return leaf.t < 1.3)
		_air.queue_redraw()
	_sync_hand()


## Cinco segundos parado com fruta pronta: a mãozinha mostra onde tocar (a do guia tem a vez).
func _sync_hand() -> void:
	var list := ripe()
	var wanted := _idle > 5.0 and not list.is_empty() and not Motion.reduced
	if wanted and _hand == null and not GuideHand.pointing(get_tree()):
		_hand = GuideHand.new()
		_hand.name = "OrchardHand"
		add_child(_hand)
		var target: Control = _all if _all.visible else list[0].button
		_hand.tap(target.get_global_rect().get_center(), 0.0)
	elif not wanted and _hand != null:
		_hand.queue_free()
		_hand = null


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		_idle = 0.0
	super(event)


func close(immediate: bool = false) -> void:
	if closing:
		return
	immediate = immediate or Motion.reduced or not is_inside_tree()
	_leave(immediate)
	if immediate:
		queue_free()
		return
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for button: Node in _box.find_children("*", "Button", true, false):
		(button as Button).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tween := create_tween().set_parallel()
	tween.tween_property(_box, "scale", Vector2(0.88, 0.84), 0.16)
	tween.tween_property(_box, "modulate:a", 0.0, 0.16)
	tween.chain().tween_callback(queue_free)


## Uma árvore: desenho com vento, frutas no estado de agora e, embaixo, "Pegar" ou o tempo que falta.
## A origem é o pé dela; a área toda é botão (tocar antes da hora só balança).
class Tree2 extends Button:
	var item := ""
	var px := 40.0
	var mature := false
	var button: Button
	var _art: Control
	var _clock: Control
	var _clock_text: Label
	var _tree: Texture2D
	var _ripe: Texture2D
	var _green: Texture2D
	var _spark: Texture2D
	var _spots: Array = []
	var _index := 0
	var _t := 0.0
	var _since := 9.0        # desde que amadureceu ou brotou
	var _shake := 9.0
	var _left := 0.0
	var _high := 0.0
	var _shown := ""

	func setup(box: OrchardBox, id: String, index: int) -> void:
		item = id
		name = "Tree_" + id
		_index = index
		_tree = OrchardBox._tex("tree_" + id)
		_ripe = OrchardBox._tex("ripe_" + id)
		_green = OrchardBox._tex("green_" + id)
		_spark = FarmFx.tex("spark")
		_spots = TREES[id].at
		px = TREES[id].px
		_high = TREE * _tree.get_height() / _tree.get_width()
		focus_mode = Control.FOCUS_NONE
		for phase: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			add_theme_stylebox_override(phase, StyleBoxEmpty.new())
		_art = Control.new()
		_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_art.draw.connect(_draw_tree)
		add_child(_art)
		_clock = Control.new()
		_clock.name = "Time_" + id
		_clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_clock.size = Vector2(96, 32)
		_clock.position = Vector2(-48, 8)
		_clock.pivot_offset = _clock.size / 2.0
		_clock.draw.connect(_draw_clock)
		add_child(_clock)
		_clock_text = HomeUi.text(_clock, "", Rect2(28, 0, 64, 31), 16, Color("fff6e2"), Color("fff6e2"), 0, "Left")
		button = OrchardBox.green(self, "Pick_" + id, "Pegar", Vector2(0, 24), Vector2(108, 44), 19)
		button.pressed.connect(func() -> void: box.pick(item))
		pressed.connect(func() -> void: box.pick(item))

	## O toque vale na copa e no tronco (a origem do nó é o pé).
	func _has_point(point: Vector2) -> bool:
		return Rect2(-TREE * 0.5, -_high, TREE, _high).has_point(point)

	func sway() -> void:
		_shake = 0.0
		if not mature:
			OrchardBox.tree_pop(_clock)

	func amount() -> int:
		return mini(GameState.orchard_amount(item), _spots.size())

	func fruit_points() -> Array[Vector2]:
		var result: Array[Vector2] = []
		for i in amount():
			result.append(_art.get_global_transform_with_canvas() * (_spot(i) + Vector2(0, px * 0.42)))
		return result

	func _spot(i: int) -> Vector2:
		var at: Vector2 = _spots[i]
		return Vector2((at.x - 0.5) * TREE, -_high * (1.0 - at.y))

	func sync(first: bool) -> void:
		_left = maxf(0.0, float(GameState.week.orchard_ready.get(item, 0.0)) - GameState.now())
		var now := _left <= 0.0
		if now != mature or first:
			mature = now
			_since = 0.0
			button.visible = mature
			_clock.visible = not mature
			if not first:
				OrchardBox.tree_pop(button if mature else _clock)
		var text := OrchardBox.time_text(ceili(_left))
		if text != _shown:
			_shown = text
			_clock_text.text = text
			_clock.queue_redraw()
		if Motion.reduced:
			_since = 9.0
			_shake = 9.0
			_art.queue_redraw()

	func step(time: float, delta: float) -> void:
		if Motion.reduced:
			return
		_t = time
		_since += delta
		_shake += delta
		if mature and not button.button_pressed and _since > 0.5:
			button.scale = Vector2.ONE * (1.0 + 0.022 * sin(time * 3.4 + _index))
		_art.queue_redraw()

	func _draw_tree() -> void:
		var hit := sin(_shake * 34.0) * (1.0 - _shake / 0.6) * 0.07 if _shake < 0.6 else 0.0
		var lean := sin(_t * 1.1 + _index * 1.9) * 0.014 + hit
		_art.draw_set_transform(Vector2(0, -3), 0.0, Vector2(1.0, 0.21))
		_art.draw_circle(Vector2.ZERO, TREE * 0.36, Color(0.2, 0.25, 0.0, 0.24), true, -1.0, true)
		var breath := 1.0 + sin(_t * 1.7 + _index) * 0.006
		_art.draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-lean, breath), Vector2.ZERO))
		_art.draw_texture_rect(_tree, Rect2(-TREE / 2.0, -_high, TREE, _high), false)
		var grown := 1.0 - clampf(_left / maxf(1.0, float(Database.farm.orchard_seconds)), 0.0, 1.0)
		var texture := _ripe if mature else _green
		for i in amount():
			var at := _spot(i)
			at.x -= at.y * lean
			var born := OrchardBox.back(_since * 2.2 - i * 0.15)
			var zoom := 0.55 + 0.45 * born if mature else lerpf(0.56, 0.84, grown) * born
			var turn := sin(_t * 2.1 + i * 2.0 + _index) * 0.05 + hit * 1.6
			var wiggle := fmod(_t * 0.5 + i * 0.5 + _index * 0.25, 1.0)
			if mature and wiggle > 0.8:
				turn += sin((wiggle - 0.8) * 31.4) * 0.12
			_art.draw_set_transform(at, turn, Vector2.ONE * zoom)
			var tall := px * texture.get_height() / texture.get_width()
			_art.draw_texture_rect(texture, Rect2(-px / 2.0, -tall * 0.08, px, tall), false)
			var glint := fmod(_t * 0.42 + i * 0.5 + _index * 0.3, 1.0)
			if mature and glint < 0.35:
				var side := 18.0 * sin(glint / 0.35 * PI)
				_art.draw_set_transform(at + Vector2(px * 0.3, px * 0.05), glint * 3.0)
				_art.draw_texture_rect(_spark, Rect2(-side / 2.0, -side / 2.0, side, side), false)
		_art.draw_set_transform_matrix(Transform2D.IDENTITY)

	## Pílula do tempo: o verde enche da esquerda para a direita enquanto a fruta cresce.
	func _draw_clock() -> void:
		var area := Rect2(Vector2.ZERO, _clock.size)
		_clock.draw_style_box(SeedBox._pill(PILL, 16, PILL, 0), area)
		var grown := 1.0 - clampf(_left / maxf(1.0, float(Database.farm.orchard_seconds)), 0.0, 1.0)
		var wide := area.size.x - 6.0
		_clock.draw_style_box(SeedBox._pill(DONE, 13, DONE, 0), Rect2(3, 3, maxf(26.0, wide * grown), 26))
		_clock.draw_texture_rect(FarmFx.tex("clock"), Rect2(6, 6, 20, 20), false)


static func back(t: float) -> float:
	var p := clampf(t, 0.0, 1.0) - 1.0
	return maxf(0.0, 1.0 + 2.7 * p * p * p + 1.7 * p * p)


## Minutos redondos ("45 min", "1h 20"); só o último minuto conta em segundos.
static func time_text(seconds: int) -> String:
	return TimeText.short(seconds) if seconds < 60 else TimeText.short(ceili(seconds / 60.0) * 60)
