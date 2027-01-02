class_name PlayCard
extends Button
## Um cartão do menu de truques (`PlayBox`): uma foto viva em moldura branca (o Tiro faz o truque em laço, `PlayActs`),
## o adesivo do gesto preso no canto e a legenda embaixo, sempre fora da cena: nome, nível e o que falta para subir.
## O do Show é largo, com a vovó e a Laís batendo palma e a legenda ao lado.
## Trancado: a foto fica quase só papel, com o cadeado e o que falta (`Hint`). Tocado, cresce até cobrir a tela (`grow`).

const FRAME := 6.0            # a moldura branca em volta da foto
const MARK := 19.0            # raio do adesivo do gesto
const QUIET := Color("7a5a3c")
const GOLD := Color("ffc93c")
const CROWD := ["bloblo", "lais"]

var data: Dictionary = {}      # id, node, name, edge, from, still, bg, stars, note
var reason := ""               # "" = aberta
var clock := 0.0               # tempo da cena
var turn := 0                  # lugar na caixa: os cartões não balançam juntos
var ready_to_show := false     # os desenhos já carregaram
var _full := Vector2.ZERO      # o cartão inteiro
var _photo := Rect2()          # a foto dentro dele
var _wide := false
var _acts := PlayActs.new()
var _back: Control
var _paint: TextureRect
var _actor: Control
var _front: ColorRect
var _mark: Control
var _words: Control            # tudo que é texto: some ao crescer
var _lock: Padlock
var _hint: Label
var _asked: Panel
var _grown := 0.0
var _shake: Tween


## `wide` = o cartão do Show: a foto à esquerda e a legenda à direita. `high` = altura da foto.
func setup(info: Dictionary, lock_reason: String, order: int, area: Vector2, high: float, wide: bool = false) -> void:
	data = info
	reason = lock_reason
	turn = order
	_wide = wide
	_full = area
	_photo = Rect2(FRAME, FRAME, area.x - FRAME * 2.0, high) if not wide else Rect2(FRAME, FRAME, area.x - 112.0, high)
	name = str(data.node)
	size = area
	pivot_offset = area / 2.0
	focus_mode = Control.FOCUS_NONE
	set_meta("id", str(data.id))
	if reason != "":
		set_meta("reason", reason)
	for phase: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(phase, StyleBoxEmpty.new())
	var closed := reason != ""
	_back = _layer(_draw_back)
	_paint = TextureRect.new()
	_paint.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_paint.stretch_mode = TextureRect.STRETCH_SCALE
	_paint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paint.material = _material("play_card")
	add_child(_paint)
	_actor = _layer(_draw_actor)
	_actor.material = _material("play_actor")
	_front = ColorRect.new()
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.material = _material("play_card")
	_shade(_front, "front", true)
	add_child(_front)
	for layer: CanvasItem in [_paint, _actor]:
		_shade(layer, "locked", 1.0 if closed else 0.0)
	if not wide and not closed:
		_mark = _layer(_draw_mark)
	_words = _layer(Callable())
	_write()
	if closed:
		_lock = Padlock.put(self, _photo.get_center(), 38.0)
		_lock.alive = true
	if bool(data.get("asked", false)):
		_make_asked()
	clock = float(data.from)
	_lay()


func _layer(paint: Callable) -> Control:
	var result := Control.new()
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if paint.is_valid():
		result.draw.connect(paint)
	add_child(result)
	return result


# --- A legenda ----------------------------------------------------------------------

func _write() -> void:
	var left := _photo.end.x + 2.0 if _wide else 2.0
	var wide := _full.x - left - (4.0 if _wide else 2.0)
	var y := 15.0 if _wide else _photo.end.y + 3.0
	var ink := SeedBox.INK if reason == "" else QUIET
	var title := HomeUi.text(_words, str(data.name), Rect2(left, y, wide, 23), 17, ink, ink, 0, "CardName")
	if _wide:
		title.text = str(data.name).replace(" do ", " do\n")
		title.add_theme_constant_override("line_spacing", -4)
		title.size.y = 42.0
		y += 24.0
	y += 24.0
	if reason != "":
		_hint = HomeUi.text(_words, "", Rect2(left + 2.0, y, wide - 4.0, 36), 13, QUIET, QUIET, 0, "Hint")
		_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_hint.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		_hint.add_theme_constant_override("line_spacing", -3)
		_hint.size = Vector2(wide - 4.0, 36)
		_hint.text = reason
		_hint.pivot_offset = _hint.size / 2.0
	elif data.has("stars"):
		_write_level(Rect2(left, y, wide, 20))
	elif str(data.get("note", "")) != "":
		var fresh := str(data.note) == "Novo!"
		_tag(str(data.note), Rect2(left + (wide - 62.0) / 2.0, y, 62, 20), fresh, "Note")


func _tag(value: String, rect: Rect2, gold: bool, node_name: String) -> Panel:
	var tag := HomeUi.patch(_words, rect, Color("ffe08a") if gold else Color("f4e8cf"), 10)
	tag.name = node_name
	HomeUi.text(tag, value, Rect2(0, 0, rect.size.x, rect.size.y - 1.0), 13, SeedBox.INK, SeedBox.INK, 0, "LevelName")
	return tag


## O nível do truque e, embaixo, a barrinha de estrelas até o próximo. O nível do Show só tem a plaquinha.
func _write_level(row: Rect2) -> void:
	var level := int(data.stars)
	var group := Control.new()
	group.name = "Stars"
	group.set_meta("stars", level)
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.add_child(group)
	var top := bool(data.get("top", false))
	var fresh := level == 0
	var plate := _tag("Nível %d" % level if level > 0 else "Novo!", Rect2(row.get_center().x - 32.0, row.position.y, 64, 20), fresh or top, "LevelPlate")
	plate.reparent(group)
	if not data.has("need") or fresh and int(data.have) == 0:
		return
	var bar := HomeUi.patch(group, Rect2(row.position.x + 7.0, row.end.y + 5.0, row.size.x - 12.0, 18), Color("eadbbd"), 9)
	var full := bar.size.x
	var part := 1.0 if top else clampf(float(data.have) / maxf(1.0, float(data.need)), 0.0, 1.0)
	HomeUi.patch(bar, Rect2(0, 0, maxf(20.0, full * part), 18), GOLD, 9)
	HomeUi.text(bar, "Completo!" if top else "%d de %d" % [int(data.have), int(data.need)], Rect2(14, 0, full - 16.0, 17), 12, SeedBox.INK, SeedBox.INK, 0, "LevelCount")
	SeedBox.pic(bar, load("res://assets/sprites/ui/horta/star.png") as Texture2D, Rect2(-6, -3, 23, 23), "LevelStar")


## A missão da vez pede este cartão: contorno dourado e a etiqueta no canto, com um pulinho de vez em quando.
func _make_asked() -> void:
	_asked = Panel.new()
	_asked.name = "Asked"
	_asked.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_asked.add_theme_stylebox_override("panel", SeedBox._pill(GOLD, 12, Color.WHITE, 2))
	_asked.size = Vector2(62, 24)
	_asked.position = Vector2(_full.x - 58.0, -9)
	_asked.pivot_offset = _asked.size / 2.0
	add_child(_asked)
	HomeUi.text(_asked, "Missão", Rect2(0, 0, 62, 23), 14, SeedBox.INK)


# --- Os desenhos --------------------------------------------------------------------

func _material(file: String) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = load("res://assets/shaders/%s.gdshader" % file)
	return result


func _shade(layer: CanvasItem, key: String, value: Variant) -> void:
	(layer.material as ShaderMaterial).set_shader_parameter(key, value)


func _backdrop() -> String:
	return PlayActs.DIR + "bg_%s.webp" % data.get("bg", data.id)


static func _clap(who: String, frame: int) -> String:
	return PlayActs.DIR + "crowd_%s_%d.webp" % [who, frame]


## Desenhos que o cartão usa, o fundo primeiro.
func art_paths() -> PackedStringArray:
	var result := PackedStringArray([_backdrop()]) + PlayActs.paths(str(data.id))
	if _wide:
		for who: String in CROWD:
			result.append_array([_clap(who, 0), _clap(who, 1)])
	return result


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
	var glint := fposmod(clock - turn * 0.6, 4.6) / 0.7
	_shade(_front, "glint", glint if moving and glint < 1.0 and _grown == 0.0 else -1.0)
	var place := get_global_transform()
	_shade(_actor, "origin", place * _inner().position)
	_shade(_actor, "zoom", maxf(place.get_scale().x, 0.001))
	_actor.queue_redraw()
	if _mark != null:
		_mark.queue_redraw()


## Onde a foto está agora: no cartão ou, crescendo, quase a tela.
func _inner() -> Rect2:
	var p := minf(1.0, _grown * 2.5)   # a foto toma o lugar da moldura branca logo no começo
	return Rect2(_photo.position.lerp(Vector2.ZERO, p), _photo.size.lerp(size, p))


func _lay() -> void:
	var inner := _inner()
	_back.size = size
	_back.modulate.a = 1.0 - minf(1.0, _grown * 2.5)
	_back.queue_redraw()
	for layer: Control in [_paint, _front]:
		layer.position = inner.position
		layer.size = inner.size
	for layer: CanvasItem in [_paint, _actor, _front]:
		_shade(layer, "area", inner.size)
		_shade(layer, "radius", 9.0 * (1.0 - _grown) + 0.01)


func _draw_back() -> void:
	if _grown >= 1.0:
		return
	var whole := Rect2(Vector2.ZERO, size)
	var asked := _asked != null
	_plate(whole.grow_individual(0, -6, 0, 5), Color(0.42, 0.24, 0.08, 0.20), 15)
	_plate(whole.grow_individual(0, 0, 0, 2), Color("d99a1f") if asked else Color("e3cfa6"), 14)
	_plate(whole, GOLD if asked else (Color("fffdf7") if reason == "" else Color("fbf3e1")), 14)
	if asked:
		_plate(whole.grow(-3.0), Color("fffdf7"), 11)


func _plate(rect: Rect2, color: Color, radius: int) -> void:
	_back.draw_style_box(SeedBox._pill(color, int(radius * (1.0 - _grown)), color, 0), rect)


## Pontos da cena (160 x 124 de `PlayActs`) para dentro da foto: o pé dele no meio, perto da borda de baixo.
func _base(inner: Rect2, middle: float) -> Transform2D:
	var fit := inner.size.y / (94.0 if _wide else 104.0)
	if _grown > 0.0:
		fit = lerpf(fit, minf(inner.size.x / 160.0, inner.size.y / 124.0) * 1.02, _grown)
	var foot := Vector2(inner.get_center().x, inner.end.y - 11.0 * fit - _grown * inner.size.y * 0.24)
	return Transform2D(0.0, Vector2(fit, fit), 0.0, foot - Vector2(middle, PlayActs.G) * fit)


func _time() -> float:
	return float(data.still) if reason != "" or Motion.reduced else clock


func _draw_actor() -> void:
	if not ready_to_show:
		return
	var inner := _inner()
	var base := _base(inner, 80.0 if _wide else 102.0)
	if _wide and _grown < 1.0:
		_draw_crowd(inner)
	_acts.sparks_from = base.affine_inverse() * (_mark_at() if _mark != null and _grown == 0.0 else Vector2.INF)
	_acts.draw(_actor, str(data.id), _time(), base, false)


## A vovó de um lado e a Laís do outro: batem palma enquanto ele faz o truque e balançam no resto do tempo.
func _draw_crowd(inner: Rect2) -> void:
	var u := fposmod(_time(), PlayActs.CYCLE)
	var clapping := u > 1.5 and u < 3.3
	for i in 2:
		var frame := int(u * 7.0 + i) % 2 if clapping else 0
		var texture := PlayActs.fetch(_clap(CROWD[i], frame))
		if texture == null:
			continue
		var high := inner.size.y * 0.80
		var area := Vector2(high * texture.get_width() / texture.get_height(), high)
		var foot := Vector2(inner.position.x + inner.size.x * (0.15 if i == 0 else 0.85), inner.end.y + 5.0)
		var lean := sin(_time() * 2.2 + i * 2.0) * 0.02
		_actor.draw_set_transform(foot, lean, Vector2(1.0, 1.0 + sin(_time() * 2.8 + i) * 0.01))
		_actor.draw_texture_rect(texture, Rect2(-area * Vector2(0.5, 1.0), area), false, Color(1, 1, 1, 1.0 - _grown))
	_actor.draw_set_transform_matrix(Transform2D.IDENTITY)


func _mark_at() -> Vector2:
	return Vector2(MARK + 1.0, MARK + 1.0)


func _draw_mark() -> void:
	if ready_to_show:
		_acts.gesture(_mark, str(data.id), _time(), _mark_at(), MARK)


# --- O toque ------------------------------------------------------------------------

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
		_hint.scale = Vector2.ONE * (1.0 + sin(p * PI) * 0.08), 0.0, 1.0, 0.4)


## Cresce de onde está até cobrir `screen` (tamanho da casca), levando a cena junto.
func grow(screen: Vector2, seconds: float) -> Tween:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var from := position
	scale = Vector2.ONE
	for piece: Control in [_words, _asked, _mark]:
		if piece != null:
			piece.visible = false
	var tween := create_tween()
	tween.tween_method(func(p: float) -> void:
		_grown = p
		position = from.lerp(Vector2.ZERO, p)
		size = _full.lerp(screen, p)
		_lay()
		_tick(), 0.0, 1.0, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	return tween
