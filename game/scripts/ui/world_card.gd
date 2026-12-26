class_name WorldCard
extends Button
## Um lugar no mapa vivo: o desenho que se mexe, o nome embaixo e, trancado, as nuvens com o cadeado.
## O ponto de apoio é o pé do desenho (`MapArt.base`); quem põe no lugar é o `WorldSelector`.

signal locked_pressed(world_id: String)

const PALE := preload("res://assets/shaders/map_pale.gdshader")
## Nuvens em volta de um lugar trancado: x, y, largura, desenho, 1 = na frente.
const CLOUDS: Array[Array] = [[-52, -58, 92, 3, 0], [50, -66, 88, 1, 0], [-60, 12, 98, 0, 1], [60, 10, 96, 4, 1],
	[2, 27, 104, 2, 1], [-34, -22, 58, 5, 1], [38, -26, 54, 6, 1]]
const OPENING := 2.1  # quanto dura o lugar se abrir
const PEEK := 2.6

var world_id := ""
var here := false
var clock := 0.0        # o relógio do mapa
var _ambient := 0.0     # o mesmo, parado com "Menos animação"
var _touched := -9.0
var _peeked := -9.0
var _opened := -9.0
var _box := Vector2.ZERO
var _photo: TextureRect
var _paint: ShaderMaterial
var _body: Node2D
var _life: MapLife
var _behind: Puffs
var _front: Puffs
var _shade: Shade
var _lock: Padlock
var _tag: Tag
var _born := 0.0        # 0 = ainda não brotou, 1 = no lugar


func setup(id: String) -> void:
	world_id = id
	name = "WorldCard_" + id
	_box = MapArt.size_of(id)
	custom_minimum_size = _box
	size = _box
	flat = true
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_PASS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state: String in ["normal", "hover", "disabled", "focus", "pressed", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var foot := Vector2(_box.x / 2.0, _box.y)
	_shade = Shade.new()
	_shade.card = self
	_shade.position = foot
	add_child(_shade)
	_behind = Puffs.new()
	_behind.setup(self, false, foot)
	add_child(_behind)
	_body = Node2D.new()
	_body.position = foot
	add_child(_body)
	_photo = TextureRect.new()
	_photo.name = "WorldPhoto"
	_photo.texture = MapArt.tex("lugar_" + id)
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.size = _box
	_photo.position = -foot
	_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paint = ShaderMaterial.new()
	_paint.shader = PALE
	_body.add_child(_photo)
	_life = MapLife.new()
	_life.id = id
	_body.add_child(_life)
	_tag = Tag.new()
	_tag.name = "WorldName"
	_tag.text = place_name(id)
	_tag.position = foot + Vector2(0.0, 5.0)
	add_child(_tag)
	_front = Puffs.new()
	_front.setup(self, true, foot)
	add_child(_front)
	_lock = Padlock.put(self, foot + Vector2(0.0, -34.0), 41.0, "WorldLock")
	_lock.alive = true
	refresh("")


## O nome curto do lugar, o mesmo do botão do mapa.
static func place_name(id: String) -> String:
	return str(Database.worlds[id].get("map_name", Database.worlds[id].name))


func refresh(current: String) -> void:
	disabled = Places.world_error(world_id) != ""
	var route := Places.world_leash_route(world_id)
	set_meta("guide_ok", disabled and route != "" and Places.leash_route_error(route) == "")
	here = not disabled and current == world_id
	_tag.golden = here
	_tag.queue_redraw()
	if not is_opening():
		_lock.visible = disabled
		_set_pale(1.0 if disabled else 0.0)


func is_opening() -> bool:
	return clock - _opened < OPENING


## O pé do desenho, na folha do mapa.
func foot_at() -> Vector2:
	return position + Vector2(_box.x / 2.0, _box.y)


## Quicadinha do toque.
func bounce() -> void:
	_touched = clock
	_life.touched = _ambient


## Tocaram no lugar trancado: as nuvens se afastam para espiar e o cadeado balança.
func peek() -> void:
	bounce()
	_peeked = clock
	_lock.rattle()


## Acabou de abrir, mas a pessoa ainda não viu: continua trancado até a festa.
func hold_closed() -> void:
	_opened = clock + 60.0
	_lock.visible = true
	_set_pale(1.0)


## O lugar se abre: o cadeado cai, as nuvens fogem e a cor volta.
func play_opening() -> void:
	_opened = clock
	_lock.visible = true
	_set_pale(1.0)
	get_tree().create_timer(0.42).timeout.connect(func() -> void:
		if is_inside_tree() and is_opening(): _lock.open(func() -> void: _lock.hide()))


## Chamado a cada quadro pelo mapa. `born`: quanto o lugar já brotou.
func advance(now: float, ambient: float, born: float) -> void:
	clock = now
	_ambient = ambient
	_born = born
	var opening := clock - _opened
	if opening < OPENING + 0.2:
		_set_pale(1.0 - MapArt.part(opening, 1.0, 1.35))
		if opening >= OPENING:
			_lock.hide()
	var stretch := Vector2.ONE
	var lift := 0.0
	for since: float in [clock - _touched, clock - _opened - 1.0]:
		var u := since / 0.5
		if u > 0.0 and u < 1.0:
			var q := MapArt.hill(u) * (1.0 - u)
			stretch *= Vector2(1.0 + 0.1 * q * 2.0, 1.0 - 0.13 * q * 2.0 + 0.1 * MapArt.hill(MapArt.part(since, 0.15, 0.5)))
			lift -= 9.0 * MapArt.hill(MapArt.part(since, 0.1, 0.42))
	if here:
		stretch.y *= 1.0 + 0.008 * sin(_ambient * 2.3)
	_body.scale = stretch * maxf(born, 0.001)
	_body.position.y = _box.y + lift
	_tag.scale = Vector2.ONE * maxf(born, 0.001)
	_life.time = _ambient
	_life.queue_redraw()
	_shade.modulate.a = clampf(born, 0.0, 1.0)
	var veiled := disabled or is_opening()
	_behind.visible = veiled
	_front.visible = veiled
	if veiled:
		_behind.queue_redraw()
		_front.queue_redraw()
		_shade.queue_redraw()
		if opening > OPENING:
			_lock.position.y = _box.y - 34.0 - _lock.size.y / 2.0 + sin(_ambient * 1.4 + position.x) * 1.6
			_lock.scale = Vector2.ONE * maxf(born, 0.001)


## Quanto as nuvens estão afastadas: x = espiando, y = fugindo.
func parted() -> Vector2:
	var peek_time := clock - _peeked
	var look := MapArt.leave(MapArt.part(peek_time, 0.0, 0.35)) * (1.0 - MapArt.travel(MapArt.part(peek_time, 1.9, PEEK))) if peek_time < PEEK else 0.0
	return Vector2(look, MapArt.part(clock - _opened, 0.72, 1.5) if is_opening() else 0.0)


func ambient() -> float:
	return _ambient


func _set_pale(amount: float) -> void:
	_photo.material = _paint if amount > 0.0 else null
	_paint.set_shader_parameter("pale", amount)
	_life.modulate.a = 1.0 - amount * 0.85


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if disabled and click != null and click.button_index == MOUSE_BUTTON_LEFT and not click.pressed and Rect2(Vector2.ZERO, size).has_point(click.position):
		locked_pressed.emit(world_id)


## A sombra no chão e, trancado, a névoa clara em volta.
class Shade extends Node2D:
	var card: WorldCard

	func _draw() -> void:
		MapArt.shadow(self, Vector2(0.0, -21.0), Vector2(0.53 * card.size.x, 25.0), 0.3)
		if card.disabled or card.is_opening():
			var gone := card.parted().y
			MapArt.glow(self, Vector2(0.0, -41.0), Vector2(104, 74), Color(0.98, 0.94, 0.95, 0.62 * (1.0 - gone)))


## As nuvens que escondem o lugar trancado.
class Puffs extends Node2D:
	var card: WorldCard
	var _forward := false

	func setup(owner_card: WorldCard, forward: bool, at: Vector2) -> void:
		card = owner_card
		_forward = forward
		position = at
		visible = false

	func _draw() -> void:
		var t := card.ambient()
		var apart := card.parted()
		var fade := 1.0 - MapArt.part(apart.y, 0.55, 1.0)
		for i in CLOUDS.size():
			var row: Array = CLOUDS[i]
			if (int(row[4]) == 1) != _forward:
				continue
			var at := Vector2(row[0], row[1])
			var away := Vector2(at.x, at.y + 20.0).normalized()
			at += away * (21.0 * apart.x + 190.0 * MapArt.leave(apart.y)) - Vector2(0.0, 36.0 * apart.y)
			at += Vector2(sin(t * 0.7 + i * 1.9 + card.position.x) * 3.4, -33.0)
			MapArt.stamp(self, "nuvem_%d" % int(row[3]), at, float(row[2]) * (1.0 + 0.06 * sin(t * 0.9 + i)) * card._born, Color(1, 1, 1, fade))


## A plaquinha com o nome; dourada onde o Tiro está.
class Tag extends Node2D:
	const PX := 15

	var text := ""
	var golden := false

	func _draw() -> void:
		MapArt.tag(self, text, Vector2.ZERO, PX, golden)
