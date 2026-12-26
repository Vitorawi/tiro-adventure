class_name Marks
extends RefCounted
## As marcas do jogo inteiro, numa família só (borda branca de adesivo, contorno marrom, desenho do Scenario):
##   • Novidade ("coisa nova") = a flor que abre: `Marks.novelty(px)`. Nos botões, abas e cartões ela é calma
##     (só gira devagar); no mapa, `lively = true` dá pulinhos, brilhos e pétalas.
##   • É aqui = o alfinete azul (`WorldPin`), que quica no lugar para onde o jogo leva a pessoa.
##   • Farejar = o montinho do Tiro (`DigSite`) e, num móvel, o focinho que cheira (`Marks.sniff`).
## Os outros avisos seguem com o dono deles: verde = pronto para pegar, rosto dourado com "!" = alguém chama,
## vermelho com "!" = precisa de atenção.
## Arte em ui/marks/ (`tools/marcas_art.py`). Com "Menos animação" (`Motion.reduced`) tudo fica parado.

const DIR := "res://assets/sprites/ui/marks/"
const OUTLINE := Color("4a2412")
const SCENT_IN := Color("ffe0a8")
const SCENT_TIP := Color("ff9db0")
const LIGHT := Color("ffe9a8")

static var _art: Dictionary = {}


## Desenho da família (guardado: pode ser usado dentro de `_draw`).
static func art(piece: String) -> Texture2D:
	if not _art.has(piece):
		_art[piece] = load(DIR + piece + ".png") as Texture2D
	return _art[piece]


## Selo de coisa nova com `px` de largura. `node_name` segue "NewBadge" para telas e testes acharem.
static func novelty(px: float = 24.0, node_name: String = "NewBadge", lively: bool = false) -> Novelty:
	var mark := Novelty.new()
	mark.name = node_name
	mark.setup(px, lively)
	return mark


## O selo já preso num canto: `center` no espaço do pai (que não pode ser container).
static func pin_novelty(parent: Node, center: Vector2, px: float = 22.0, node_name: String = "NewBadge") -> Novelty:
	var mark := novelty(px, node_name)
	parent.add_child(mark)
	mark.position = center - Vector2.ONE * px / 2.0
	return mark


## Tem alguma coisa para farejar aqui: o focinho do Tiro numa bolinha creme, com o cheiro subindo.
static func sniff(px: float, node_name: String) -> Sniff:
	var mark := Sniff.new()
	mark.name = node_name
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.custom_minimum_size = Vector2.ONE * px
	mark.size = mark.custom_minimum_size
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return mark


## Brilho de quatro pontas, desenhado na hora.
static func glint(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	if radius < 0.4 or color.a <= 0.01:
		return
	var points := PackedVector2Array()
	for i in 8:
		var reach := radius if i % 2 == 0 else radius * 0.3
		points.append(center + Vector2.from_angle(TAU * i / 8.0 - PI / 2.0) * reach)
	canvas.draw_colored_polygon(points, color)


## Luz macia no chão ou atrás de alguma coisa (sem textura: anéis que somam).
static func glow(canvas: CanvasItem, center: Vector2, radius: Vector2, color: Color) -> void:
	if color.a <= 0.01:
		return
	canvas.draw_set_transform(center, 0.0, Vector2(1.0, radius.y / maxf(radius.x, 0.01)))
	for i in 5:
		canvas.draw_circle(Vector2.ZERO, radius.x * (1.0 - i * 0.17), Color(color, color.a * 0.3))
	canvas.draw_set_transform(Vector2.ZERO)


## Argola deitada no chão, que abre e some.
static func ripple(canvas: CanvasItem, center: Vector2, radius: float, color: Color, width: float = 3.0, squash: float = 0.4) -> void:
	if color.a <= 0.01:
		return
	canvas.draw_set_transform(center, 0.0, Vector2(1.0, squash))
	canvas.draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, color, width, true)
	canvas.draw_set_transform(Vector2.ZERO)


## Fita de cheiro que sobe de `from`, ondula e se enrola na ponta. `age` 0..1 = vida dela; `side` = lado da ponta.
static func scent(canvas: CanvasItem, from: Vector2, length: float, width: float, age: float, time: float, side: float) -> void:
	var alpha := smoothstep(0.0, 0.22, age) * (1.0 - smoothstep(0.62, 1.0, age))
	if alpha <= 0.01:
		return
	const STEPS := 26
	var grown := length * lerpf(0.55, 1.0, minf(age * 1.8, 1.0))
	var spine := PackedVector2Array()
	var at := from + Vector2(0.0, -length * 0.45 * age)
	var step := grown / STEPS
	for i in STEPS + 1:
		var u := float(i) / STEPS
		spine.append(at)
		var heading := -PI / 2.0 + sin(u * 6.2 - time * 2.6) * 0.75 * side
		if u > 0.6:
			heading += side * (u - 0.6) / 0.4 * 4.6
		at += Vector2.from_angle(heading) * step * (1.0 if u < 0.6 else 1.15)
	_ribbon(canvas, spine, width + 2.6, Color("e07a6a"), Color("e8708c"), alpha * 0.55)
	_ribbon(canvas, spine, width, SCENT_IN, SCENT_TIP, alpha * 0.95)


static func _ribbon(canvas: CanvasItem, spine: PackedVector2Array, width: float, low: Color, high: Color, alpha: float) -> void:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var last := spine.size() - 1
	for i in spine.size():
		var u := float(i) / last
		var along := (spine[mini(i + 1, last)] - spine[maxi(i - 1, 0)]).normalized()
		var half := width * 0.5 * pow(sin(PI * clampf(u * 0.96 + 0.02, 0.0, 1.0)), 0.7)
		var normal := along.orthogonal() * half
		points.append(spine[i] + normal)
		points.append(spine[i] - normal)
		var color := Color(low.lerp(high, u), alpha)
		colors.append(color)
		colors.append(color)
		if i < last:
			var k := i * 2
			indices.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2])
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), indices, points, colors)


## A flor da novidade: pétalas que giram devagar e um botão dourado com a estrela sempre em pé.
class Novelty extends Control:
	const BEAT := 2.9  # de um pulinho ao outro
	const HOP := 0.62
	const TURN := 0.32  # radianos por segundo
	const PETALS := 5

	var px := 24.0
	var lively := false
	var _body := Control.new()
	var _bud: TextureRect
	var _petals: TextureRect
	var _button: TextureRect
	var _front: Control
	var _time := 0.0
	var _bloom := 1.0  # 0 = botão fechado, 1 = aberta
	var _burst := -1.0  # pétalas que se soltam quando ela abre
	var _was_visible := false

	func setup(width: float, with_life: bool) -> void:
		px = width
		lively = with_life
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2.ONE * px
		size = custom_minimum_size
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_time = randf() * BEAT
		_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_body.size = size
		_body.pivot_offset = Vector2(px / 2.0, px)
		add_child(_body)
		_petals = _piece("bloom", px)
		_button = _piece("button", px * 0.46)
		if lively:
			_bud = _piece("bud", px * 0.86)
			_bud.hide()
			_front = Control.new()
			_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_front.draw.connect(_draw_front)
			add_child(_front)

	func _piece(piece: String, width: float) -> TextureRect:
		var rect := TextureRect.new()
		var texture := Marks.art(piece)
		rect.texture = texture
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.size = Vector2.ONE * width
		rect.position = Vector2.ONE * (px - width) / 2.0
		rect.pivot_offset = rect.size / 2.0
		_body.add_child(rect)
		return rect

	func _ready() -> void:
		set_process(not Motion.reduced)

	## Nasce do botão: abre com pétalas soltas (no mapa, toda vez que volta a aparecer).
	func bloom() -> void:
		if Motion.reduced:
			return
		_bloom = 0.0
		_time = BEAT - 0.2

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			_was_visible = false
			return
		if not _was_visible:
			_was_visible = true
			if lively:
				bloom()
		_time += delta
		if _bloom < 1.0:
			_open(delta)
		_petals.rotation = _time * TURN + (_bloom - 1.0) * 2.4
		var beat := fmod(_time, BEAT)
		var lift := 0.0
		var squash := 0.0
		if beat < HOP and _bloom >= 1.0:
			var u := beat / HOP
			if u < 0.2:
				squash = sin(u / 0.2 * PI) * 0.16
			elif u < 0.8:
				var air := (u - 0.2) / 0.6
				lift = 4.0 * air * (1.0 - air)
				squash = -0.08 * lift
			else:
				squash = sin((u - 0.8) / 0.2 * PI) * 0.12
		var reach := px * (0.24 if lively else 0.1)
		_body.position.y = -lift * reach
		_body.scale = Vector2(1.0 + squash, 1.0 - squash)
		var breath := 1.0 + 0.05 * sin(_time * 3.1)
		_button.scale = Vector2.ONE * breath * minf(_bloom * 1.6, 1.0)
		if lively:
			if _burst >= 0.0:
				_burst += delta
				if _burst > 1.1:
					_burst = -1.0
			_front.queue_redraw()

	func _open(delta: float) -> void:
		var before := _bloom
		_bloom = minf(_bloom + delta / 0.75, 1.0)
		var closed := _bloom < 0.42
		if _bud != null:
			_bud.visible = closed
			var grow := clampf(_bloom / 0.3, 0.0, 1.0)
			_bud.scale = Vector2.ONE * (grow * (1.0 + 0.25 * sin(grow * PI)))
			_bud.rotation = sin(_bloom * 40.0) * 0.12
		_petals.visible = not closed
		_button.visible = not closed
		var opened := clampf((_bloom - 0.42) / 0.58, 0.0, 1.0)
		_petals.scale = Vector2.ONE * (1.0 - pow(1.0 - opened, 3.0) * 0.7 + 0.2 * sin(opened * PI))
		if before < 0.42 and not closed and lively:
			_burst = 0.0
		if _bloom >= 1.0:
			_petals.scale = Vector2.ONE

	func _draw_front() -> void:
		var middle := Vector2.ONE * px / 2.0 + _body.position
		if _burst >= 0.0:
			var texture := Marks.art("petal")
			var u := _burst / 1.1
			for i in PETALS:
				var angle := TAU * i / PETALS + 0.4
				var way := Vector2.from_angle(angle)
				var at := middle + way * px * (0.35 + 0.85 * (1.0 - pow(1.0 - u, 2.5))) + Vector2(sin(u * 7.0 + i) * 4.0, u * u * px * 0.7)
				var side := px * 0.24
				_front.draw_set_transform(at, angle + u * 3.0, Vector2.ONE)
				_front.draw_texture_rect(texture, Rect2(-Vector2.ONE * side / 2.0, Vector2.ONE * side), false, Color(1, 1, 1, 1.0 - u * u))
			_front.draw_set_transform(Vector2.ZERO)
		if _bloom < 1.0:
			return
		for i in 3:
			var turn := fmod(_time * 0.55 + i * 0.37, 1.0)
			var shine := sin(clampf(turn * 2.2, 0.0, 1.0) * PI)
			var spot := middle + Vector2.from_angle(-2.4 + i * 1.55) * px * 0.56
			Marks.glint(_front, spot, px * 0.15 * shine, Color(1, 1, 1, shine))


## O focinho que cheira: dá duas fungadinhas de tempo em tempo e o cheiro sobe em fita.
class Sniff extends Control:
	const BEAT := 2.6

	var _time := 0.0

	func _ready() -> void:
		set_process(not Motion.reduced)

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_time += delta
		queue_redraw()

	func _draw() -> void:
		var middle := size / 2.0
		var radius := size.x / 2.0
		for i in 2:
			var age := fmod(_time * 0.42 + i * 0.5, 1.0) if not Motion.reduced else 0.4
			Marks.scent(self, middle + Vector2((i * 2 - 1) * radius * 0.5, -radius * 0.7), radius * 1.5, radius * 0.24, age, _time, i * 2.0 - 1.0)
		draw_circle(middle, radius, Color.WHITE, true, -1.0, true)
		draw_circle(middle, radius - 2.0, Marks.OUTLINE, true, -1.0, true)
		draw_circle(middle, radius - 3.6, Color("fff0cf"), true, -1.0, true)
		var beat := fmod(_time, BEAT)
		var puff := absf(sin(beat / 0.22 * PI)) if beat < 0.44 and not Motion.reduced else 0.0
		var texture := Marks.art("nose")
		var width := size.x * (0.78 + 0.07 * puff)
		var box := Vector2(width, width * texture.get_height() / texture.get_width() * (1.0 - 0.06 * puff))
		draw_texture_rect(texture, Rect2(middle - box / 2.0 + Vector2(0.0, 1.0 - puff), box), false)
