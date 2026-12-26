class_name NotebookDemo
extends Panel
## A Ajuda do caderno: a mãozinha mostra o gesto em cima da cena, sem texto, e recomeça. Fica por cima da folha dupla.

signal _step

const W := 320.0
const WALK := "res://assets/sprites/ui/leash/tiro_walk_%d.png"

var id := "plantar"
var anim: HomeAnim
var _room: Control
var _tall := 180.0
var _hand: TextureRect
var _press := 1.0
var _fx: KitchenFx
var _run := 0
var _line: Line2D


static func hand_art() -> Texture2D:
	return KitchenFx.art("res://assets/sprites/ui/cook_together/hand.png")


func _init(which: String = "plantar", box: Vector2 = Vector2(308, 180)) -> void:
	id = which
	size = box
	add_theme_stylebox_override("panel", NotebookKit.paper(Color.WHITE, 9))
	clip_children = CanvasItem.CLIP_CHILDREN_ONLY  # os cantos redondos da folha
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_tall = (box.y - 4.0) / (304.0 / W)
	anim = HomeAnim.new()
	add_child(anim)


## Uma vez só por folha: quem espera a vez é sempre a mesma demonstração (duas juntas misturariam os passos).
func play() -> void:
	if _run > 0:
		return
	_run += 1
	var mine := _run
	while mine == _run and is_inside_tree():
		_clear()
		match id:
			"plantar": await _plant()
			"cozinhar": await _cook()
			"pescar": await _fish()
			"farejar": await _sniff()
			"passear": await _walk()
			"truques": await _trick()
		if Motion.reduced:
			return
		await _wait(800)


func stop() -> void:
	_run += 1
	anim.clear()


func _clear() -> void:
	if _room != null:
		_room.queue_free()
	_room = NotebookKit.group(self, "Room", Rect2(2, 2, W, _tall))
	_room.pivot_offset = Vector2.ZERO
	_room.scale = Vector2.ONE * 304.0 / W
	_fx = KitchenFx.new()
	_fx.size = _room.size
	_fx.z_index = 1
	_room.add_child(_fx)
	_press = 1.0


# --- Peças --------------------------------------------------------------------------------------

func _pic(texture: Texture2D, x: float, y: float, side: float, part: float = 1.0) -> InkPic:
	var node := InkPic.new(_room, texture, Rect2(x - side / 2.0, y - side / 2.0, side, side), part)
	_room.move_child(_fx, -1)
	if _hand != null and is_instance_valid(_hand) and _hand.get_parent() == _room:
		_room.move_child(_hand, -1)
	return node


func _art(id_or_mission: String) -> Texture2D:
	return NotebookModel.icon(id_or_mission) if ":" in id_or_mission else NotebookModel.picture(id_or_mission)


func _put_hand(x: float, y: float) -> void:
	_hand = NotebookKit.fill(_room, hand_art(), Rect2(0, 0, 40, 70), "Hand")
	_hand.pivot_offset = Vector2(20, 5)
	_hand.position = Vector2(x, y) - _hand.pivot_offset


func _move(node: Control, to: Vector2, ms: float, curve: Variant = HomeAnim.EASE_IN_OUT) -> void:
	var from := node.position + node.pivot_offset
	anim.run("move_%d" % node.get_instance_id(), ms, func(p: float) -> void: node.position = from.lerp(to, p) - node.pivot_offset, curve)


func _to(x: float, y: float, ms: float = 500.0) -> void:
	_move(_hand, Vector2(x, y), ms)
	await _wait(ms)


func _touch(k: float) -> void:
	var from := _hand.scale.x
	anim.run("press", 160, func(p: float) -> void: _hand.scale = Vector2.ONE * lerpf(from, k, p))
	await _wait(160)


func _wait(ms: float) -> void:
	if Motion.reduced:
		return
	anim.run("wait", ms, func(_p: float) -> void: pass, HomeAnim.LINEAR, 0, func() -> void: _step.emit())
	await _step


func _pop(node: Control, ms: float = 380.0) -> void:
	anim.run("pop_%d" % node.get_instance_id(), ms, func(p: float) -> void: node.scale = Vector2.ONE * p, NotebookKit.SPRING)


func _splash(x: float, y: float, color: Color = Color8(243, 179, 53)) -> void:
	_fx.splash(Vector2(x, y), color, 7)
	_fx.sparks(Vector2(x, y), 5, 34)


# --- As seis ------------------------------------------------------------------------------------

func _plant() -> void:
	var y := _tall * 0.68
	var xs: Array[float] = [84.0, 160.0, 236.0]
	var spots: Array[InkPic] = []
	for x: float in xs:
		spots.append(_pic(_art("mission:sprout"), x, y, 66, 0.0))
	var seed_bag := _pic(_art("carrot_seed"), 52, _tall * 0.24, 54)
	_put_hand(200, _tall * 0.4)
	await _to(52, _tall * 0.26)
	await _touch(0.85)
	for i in 3:
		_move(seed_bag, Vector2(xs[i], y - 26.0), 420)
		await _to(xs[i], y - 22.0, 420)
		var plant := spots[i]
		anim.run("ink_%d" % i, 360, func(p: float) -> void: plant.part = p)
		NotebookKit.squash(plant, 1.24)
		_splash(xs[i], y)
	await _touch(1.0)


func _cook() -> void:
	var pot := _pic(_art("mission:stove"), 160, _tall * 0.62, 92)
	var foods: Array[InkPic] = [_pic(_art("carrot"), 62, _tall * 0.26, 54), _pic(_art("potato"), 258, _tall * 0.26, 54)]
	_put_hand(160, _tall * 0.85)
	for food: InkPic in foods:
		var x := food.position.x + 27.0
		await _to(x, _tall * 0.3, 380)
		await _touch(0.85)
		_touch(1.0)
		var from := Vector2(x, _tall * 0.26)
		anim.run("toss", 460, func(p: float) -> void:
			food.position = from.lerp(Vector2(160, _tall * 0.5), p) + Vector2(0, -46.0 * sin(p * PI)) - food.pivot_offset
			food.scale = Vector2.ONE * lerpf(1.1, 0.3, p)
			food.modulate.a = 1.0 if p < 0.8 else (1.0 - p) * 5.0)
		await _wait(460)
		food.hide()
		NotebookKit.squash(pot, 1.12)
	await _to(262, _tall * 0.82, 300)
	_splash(160, _tall * 0.4)
	_pop(_pic(Database.item_icon("vegetable_soup"), 160, _tall * 0.32, 74), 460)
	await _wait(960)


func _fish() -> void:
	NotebookKit.fill(_room, NotebookKit.fade("water", [Color(0.376, 0.714, 0.871, 0.5), Color(0.157, 0.47, 0.706, 0.6)], [0.0, 1.0], Vector2(0.5, 0), Vector2(0.5, 1)), Rect2(0, _tall * 0.2, W, _tall * 0.8), "Water")
	var fish := _pic(_art("fish_tilapia"), 236, _tall * 0.66, 74)
	var bait := _pic(_art("bait_worm"), 70, _tall * 0.3, 38)
	_put_hand(70, _tall * 0.4)
	await _touch(0.85)
	_move(bait, Vector2(188, _tall * 0.64), 1100)
	await _to(188, _tall * 0.74, 1100)
	bait.hide()
	_splash(206, _tall * 0.64, Color8(74, 163, 216))
	var ring := NotebookKit.panel(_room, Rect2(236 - 50, _tall * 0.66 - 50, 100, 100), NotebookKit.paper(Color.TRANSPARENT, 50, NotebookKit.GOLD, 7), "Ring")
	ring.pivot_offset = Vector2(50, 50)
	_pop(ring)
	NotebookKit.squash(fish, 1.2)
	await _to(262, _tall * 0.82, 340)
	await _to(212, _tall * 0.84, 340)
	await _to(240, _tall * 0.76, 300)
	await _wait(300)


func _runner(x: float, feet: float, height: float) -> TextureRect:
	var art := KitchenFx.art(WALK % 0)
	var w := height * art.get_width() / art.get_height()
	var node := NotebookKit.fill(_room, art, Rect2(x - w / 2.0, feet - height, w, height), "Runner")
	_room.move_child(_fx, -1)
	return node


func _run_to(dog: TextureRect, x: float, ms: float) -> void:
	var from := dog.position.x + dog.size.x / 2.0
	anim.run("run", ms, func(p: float) -> void:
		dog.position.x = lerpf(from, x, p) - dog.size.x / 2.0
		dog.texture = KitchenFx.art(WALK % (int(p * ms / 90.0) % 6)), HomeAnim.LINEAR)
	await _wait(ms)


func _sniff() -> void:
	var mound := _pic(_art("mission:mound"), 200, _tall * 0.62, 92)
	var dog := _runner(24, _tall * 0.62 + 34.0, 72)
	_put_hand(284, _tall * 0.9)
	await _to(208, _tall * 0.66)
	await _touch(0.82)
	await _touch(1.0)
	_move(_hand, Vector2(292, _tall * 0.84), 400)
	await _run_to(dog, 122, 800)
	for i in 3:
		_fx.splash(Vector2(190, _tall * 0.62), Color8(150, 96, 52), 8)
		NotebookKit.squash(mound, 1.1)
		await _wait(230)
	mound.modulate.a = 0.35
	_splash(200, _tall * 0.4)
	_pop(_pic(_art("old_coin"), 200, _tall * 0.34, 62), 500)
	await _wait(1000)


func _walk() -> void:
	var ground := _tall * 0.8
	NotebookKit.panel(_room, Rect2(-6, ground, W + 12, _tall), NotebookKit.paper(Color8(169, 207, 114), 0, Color8(127, 174, 76), 4), "Ground")
	_pic(_art("stone"), 156, ground - 10.0, 40)
	var dog := _runner(-20, ground + 3.0, 66)
	_put_hand(268, _tall * 0.5)
	await _run_to(dog, 96, 900)
	_touch(0.82)
	var y := dog.position.y
	anim.run("jump", 720, func(p: float) -> void:
		dog.position = Vector2(lerpf(96, 218, p) - dog.size.x / 2.0, y - _tall * 0.42 * sin(p * PI))
		dog.texture = KitchenFx.art(WALK % (2 if p < 0.5 else 4)), HomeAnim.LINEAR)
	await _wait(720)
	_touch(1.0)
	await _run_to(dog, 350, 800)


func _trick() -> void:
	var dog := NotebookTrick.new(_room, "sit", true, Vector2(92, _tall * 0.93), _tall * 0.76)
	_line = Line2D.new()
	_line.width = 13.0
	_line.default_color = NotebookKit.GOLD
	_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	_line.antialiased = true
	_room.add_child(_line)
	_put_hand(240, _tall * 0.74)
	_room.move_child(_fx, -1)
	await _touch(0.85)
	var stroke := _line
	anim.run("stroke", 620, func(p: float) -> void: stroke.points = PackedVector2Array([Vector2(240, _tall * 0.74), Vector2(240, lerpf(_tall * 0.73, _tall * 0.2, p))]), HomeAnim.EASE_IN_OUT)
	await _to(240, _tall * 0.2, 620)
	await _touch(1.0)
	_splash(240, _tall * 0.4)
	anim.run("fade", 300, func(p: float) -> void: stroke.modulate.a = 1.0 - p)
	dog.perform("sit")
	await _wait(1500)
