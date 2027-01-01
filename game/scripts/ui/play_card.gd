class_name PlayCard
extends Button
## Um cartão do menu rápido (`PlayBox`): o fundo pintado, o Tiro jogando aquilo (ou fazendo o truque) em laço
## (`PlayActs`) e o nome. Truque da vovó mostra as estrelas (`data.stars`); recado curto numa etiqueta (`data.note`).
## Trancado: parado, apagado, com o cadeado e o que falta (`Hint`). Tocado, cresce até cobrir a tela (`grow`).

const SIZE := Vector2(160.0, 124.0)
const EDGE := 3.0
const LOCK_INK := Color("43364a")

var data: Dictionary = {}      # id, node, name, color, edge, from, still, slide, bg, stars, note
var reason := ""               # "" = aberta
var clock := 0.0               # tempo da cena
var turn := 0                  # lugar na caixa: os cartões não balançam juntos
var ready_to_show := false     # os desenhos já carregaram
var _acts := PlayActs.new()
var _back: Control
var _paint: TextureRect
var _actor: Control
var _front: ColorRect
var _name: Label
var _lock: Padlock
var _hint: Label
var _corner: Control
var _asked: Panel
var _area := SIZE
var _grown := 0.0
var _shake: Tween


func setup(info: Dictionary, lock_reason: String, order: int) -> void:
	data = info
	reason = lock_reason
	turn = order
	name = str(data.node)
	size = SIZE
	pivot_offset = SIZE / 2.0
	focus_mode = Control.FOCUS_NONE
	set_meta("id", str(data.id))
	if reason != "":
		set_meta("reason", reason)
	for phase: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(phase, StyleBoxEmpty.new())
	var closed := reason != ""
	_back = Control.new()
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.draw.connect(_draw_back)
	add_child(_back)
	_paint = TextureRect.new()
	_paint.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_paint.stretch_mode = TextureRect.STRETCH_SCALE
	_paint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paint.material = _material("play_card")
	add_child(_paint)
	_actor = Control.new()
	_actor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_actor.material = _material("play_actor")
	_actor.draw.connect(_draw_actor)
	add_child(_actor)
	_front = ColorRect.new()
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.material = _material("play_card")
	_shade(_front, "front", true)
	_shade(_front, "tint", data.color)
	_shade(_front, "strength", 0.0 if closed else 1.0)
	add_child(_front)
	for layer: CanvasItem in [_paint, _actor, _front]:
		_shade(layer, "locked", 1.0 if closed else 0.0)
	var long := str(data.name).length() > 13
	var px := 18 if closed else (17 if long else 20)
	_name = HomeUi.text(self, str(data.name), Rect2(0, SIZE.y - (45.0 if closed else 29.0), SIZE.x, 26), px, Color.WHITE, LOCK_INK if closed else data.edge, 10, "CardName")
	_hint = HomeUi.text(self, reason, Rect2(0, SIZE.y - 24.0, SIZE.x, 20), 13, Color.WHITE, LOCK_INK, 7, "Hint")
	_hint.visible = closed
	if closed:
		_lock = Padlock.put(self, Vector2(SIZE.x / 2.0, SIZE.y * 0.36), 40.0)
		_lock.alive = true
	else:
		if data.has("stars"):
			_make_level(data)
		if str(data.get("note", "")) != "":
			_make_note(str(data.note))
	if bool(data.get("asked", false)):
		_make_asked()
	clock = float(data.from)
	_lay()


## O nível do truque embaixo do disco do gesto, com a barrinha do que falta para subir (`data.left`: estrelas da aula).
func _make_level(about: Dictionary) -> void:
	var level := int(about.stars)
	_corner = Control.new()
	_corner.name = "Stars"
	_corner.set_meta("stars", level)
	_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_corner)
	var plate := HomeUi.patch(_corner, Rect2(4, 50, 64, 22), Color("ffd84a") if bool(about.get("top", false)) else Color("fff9ea"), 11)
	plate.name = "LevelPlate"
	HomeUi.text(plate, "Nível %d" % level if level > 0 else "Novo!", Rect2(0, 0, 64, 21), 14, SeedBox.INK, SeedBox.INK, 0, "LevelName")
	if level == 0 and int(about.get("have", 0)) == 0 or bool(about.get("top", false)): return
	var star := load("res://assets/sprites/ui/horta/star.png") as Texture2D
	var count := HomeUi.patch(_corner, Rect2(4, 74, 64, 20), Color("4a2f1ccc"), 10)
	SeedBox.pic(count, star, Rect2(3, 1, 18, 18), "LevelStar")
	HomeUi.text(count, "%d de %d" % [int(about.have), int(about.need)], Rect2(20, 0, 43, 19), 12, Color.WHITE, SeedBox.INK, 0, "LevelCount")


## Etiqueta embaixo do disco ("Novo!", "Já sabe").
func _make_note(value: String) -> void:
	var fresh := value == "Novo!"
	var width := 56.0 if fresh else 60.0
	_corner = Panel.new()
	_corner.name = "Note"
	_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_corner.add_theme_stylebox_override("panel", SeedBox._pill(Color("ffd84a") if fresh else Color("fff9ea"), 12, SeedBox.INK, 2))
	_corner.size = Vector2(width, 22)
	_corner.position = Vector2(4, 51)
	_corner.pivot_offset = _corner.size / 2.0
	add_child(_corner)
	HomeUi.text(_corner, value, Rect2(0, 0, width, 21), 13, SeedBox.INK)


## A missão da vez pede este cartão: etiqueta dourada no canto, com um pulinho de vez em quando.
func _make_asked() -> void:
	_asked = Panel.new()
	_asked.name = "Asked"
	_asked.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_asked.add_theme_stylebox_override("panel", SeedBox._pill(Color("ffd84a"), 13, SeedBox.INK, 2))
	_asked.size = Vector2(66, 25)
	_asked.position = Vector2(SIZE.x - 71.0, 5)
	_asked.pivot_offset = _asked.size / 2.0
	add_child(_asked)
	HomeUi.text(_asked, "Missão", Rect2(0, 0, 66, 24), 14, SeedBox.INK)


func _material(file: String) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = load("res://assets/shaders/%s.gdshader" % file)
	return result


func _shade(layer: CanvasItem, key: String, value: Variant) -> void:
	(layer.material as ShaderMaterial).set_shader_parameter(key, value)


func _backdrop() -> String:
	return PlayActs.DIR + "bg_%s.webp" % data.get("bg", data.id)


## Desenhos que o cartão usa, o fundo primeiro.
func art_paths() -> PackedStringArray:
	return PackedStringArray([_backdrop()]) + PlayActs.paths(str(data.id))


func show_art() -> void:
	_paint.texture = PlayActs.fetch(_backdrop())
	_shade(_paint, "picture", _paint.texture.get_size())
	ready_to_show = true
	_tick()


func _process(delta: float) -> void:
	if ready_to_show and is_visible_in_tree():
		if reason == "" and not Motion.reduced:
			clock += delta
		_tick()


func _tick() -> void:
	var moving := reason == "" and not Motion.reduced
	if _asked != null and moving:
		var hop := fposmod(clock, 2.4)
		_asked.scale = Vector2.ONE * (1.0 + (0.14 * sin(hop / 0.5 * PI) if hop < 0.5 else 0.0))
	_shade(_paint, "closeness", (1.05 + (0.03 * sin(clock * 0.5 + turn) if moving else 0.0)))
	_shade(_paint, "shift", sin(clock * 0.6 + turn) * 2.0 if moving else 0.0)
	_shade(_paint, "slide", clock * 95.0 if bool(data.get("slide", false)) and moving else -1.0)
	var glint := fposmod(clock - turn * 0.6, 4.6) / 0.7
	_shade(_front, "glint", glint if moving and glint < 1.0 and _grown == 0.0 else -1.0)
	var place := get_global_transform()
	var zoom := place.get_scale().x
	_shade(_actor, "origin", place * _inner().position)
	_shade(_actor, "zoom", maxf(zoom, 0.001))
	_actor.queue_redraw()


func _inner() -> Rect2:
	return Rect2(Vector2.ZERO, _area).grow(-EDGE * (1.0 - _grown))


## Põe as camadas no tamanho de agora (o cartão ou, crescendo, quase a tela).
func _lay() -> void:
	var inner := _inner()
	_back.size = _area
	_back.queue_redraw()
	for layer: Control in [_paint, _front]:
		layer.position = inner.position
		layer.size = inner.size
	for layer: CanvasItem in [_paint, _actor, _front]:
		_shade(layer, "area", inner.size)
		_shade(layer, "radius", 17.0 * (1.0 - _grown) + 0.01)
	_shade(_front, "fade", 46.0 * inner.size.y / 118.0)


func _draw_back() -> void:
	if _grown >= 1.0:
		return
	var closed := reason != ""
	var whole := Rect2(Vector2.ZERO, _area)
	_plate(whole.grow_individual(1, -5, 1, 8), Color(0.235, 0.11, 0.03, 0.35), 21)
	_plate(Rect2(0, 4, _area.x, _area.y), Color("5d4f63") if closed else data.edge, 20)
	_plate(whole, Color("b9aebd") if closed else Color.WHITE, 20)


func _plate(rect: Rect2, color: Color, radius: int) -> void:
	_back.draw_style_box(SeedBox._pill(color, int(radius * (1.0 - _grown)), color, 0), rect)


func _draw_actor() -> void:
	if not ready_to_show:
		return
	var inner := _inner()
	var fit := minf(inner.size.x / SIZE.x, inner.size.y / SIZE.y * 1.02)
	var foot := Vector2(inner.get_center().x, inner.end.y - (SIZE.y - PlayActs.G) * fit - _grown * inner.size.y * 0.24)
	var base := Transform2D(0.0, Vector2(fit, fit), 0.0, foot - Vector2(SIZE.x / 2.0, PlayActs.G) * fit)
	_acts.draw(_actor, str(data.id), float(data.still) if reason != "" or Motion.reduced else clock, base, _grown == 0.0)


## Tocaram e segue trancado: treme, o cadeado balança e o motivo dá um pulinho.
func refuse() -> void:
	Haptics.error()
	if _lock != null:
		_lock.rattle()
	if Motion.reduced:
		return
	if _shake != null:
		_shake.kill()
	var home: Vector2 = get_meta("home", position)
	_shake = create_tween()
	_shake.tween_method(func(p: float) -> void:
		position.x = home.x + sin(p * 20.0) * 5.0 * (1.0 - p)
		_hint.scale = Vector2.ONE * (1.0 + sin(p * PI) * 0.12), 0.0, 1.0, 0.4)
	_hint.pivot_offset = _hint.size / 2.0


## Cresce de onde está até cobrir `screen` (tamanho da casca), levando a cena junto.
func grow(screen: Vector2, seconds: float) -> Tween:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var from := position
	scale = Vector2.ONE
	_name.visible = false
	if _asked != null:
		_asked.visible = false
	if _corner != null:
		_corner.visible = false
	var tween := create_tween()
	tween.tween_method(func(p: float) -> void:
		_grown = p
		position = from.lerp(Vector2.ZERO, p)
		_area = SIZE.lerp(screen, p)
		size = _area
		_lay()
		_tick(), 0.0, 1.0, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	return tween
