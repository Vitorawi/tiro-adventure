class_name TrickDisc
extends Node2D
## O disco do gesto: bolha, anel de tempo, trilha grossa na cor do truque com ponta de seta, botão da patinha, a pintura que
## segue o dedo e o brilho que mostra o caminho. Segue EXATAMENTE os pontos do motor (`disc.path * disc.size` em volta de
## `disc.x/y`), então o que se vê é o que vale. Sem regra: a tela chama `sync()` (estado do motor) e `advance()` (animação).
## A trilha é montada uma vez (Line2D); só a pintura e o anel mudam durante a partida. Unidades: u (360 de largura).

const PLAY := "res://assets/sprites/ui/trick/play/"
const CREAM := Color("fff6df")
const GOLD := Color("ffc92e")
const GOLD_DARK := Color("e0941a")
const CORAL := Color("ff6353")
const GREY := Color("a9a49b")
const TRAIL_W := 36.0
const EDGE_W := 5.0

static var _cache: Dictionary = {}

var disc_id := 0
var kind := "trick"
var radius := 112.0
var reduced := false
## 0..1 da trilha que o motor diz que já foi pintada.
var progress := 0.0
var trail := PackedVector2Array()
var gone := ""   # "", "done", "missed", "out"
var finished := false

var _colors: Array[Color] = []
var _mid := -1
var _k := 1.0           # escala do desenho pelo raio
var _bubble: Sprite2D
var _glow: Sprite2D
var _ring: Node2D
var _content: Node2D
var _paints: Array[Line2D] = []
var _cores: Array[Line2D] = []
var _halo: Line2D
var _shine: Sprite2D
var _start_button: Node2D
var _mid_button: Node2D
var _paint_arrow: Node2D
var _lock: Node2D
var _lines: Array[Line2D] = []      # trilha apagável (memória) e cinza (travado)
var _arrows: Array[Node2D] = []
var _locked := ""
var _left := 1.0
var _timed := true
var _hidden := false
var _hold := 0.0
var _half := false
var _age := 0.0
var _gone_t := 0.0
var _shake := 0.0
var _paint_index := -1
var _ring_key := -1
var _memory_alpha := 1.0


static func tex(name: String) -> Texture2D:
	if not _cache.has(name):
		_cache[name] = load(PLAY + name + ".png")
	return _cache[name]


static func release() -> void:
	_cache.clear()


## Brilho redondo suave (compartilhado).
static func soft() -> Texture2D:
	if not _cache.has("_soft"):
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1, 1, 1, 1))
		gradient.set_color(1, Color(1, 1, 1, 0))
		gradient.add_point(0.5, Color(1, 1, 1, 0.45))
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.width = 64
		texture.height = 64
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		_cache["_soft"] = texture
	return _cache["_soft"]


static func add_material() -> CanvasItemMaterial:
	if not _cache.has("_add"):
		var material := CanvasItemMaterial.new()
		material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_cache["_add"] = material
	return _cache["_add"]


## `disc` = dicionário do motor; `colors` = cor de cada truque do disco (duas na dobradinha).
func setup(disc: Dictionary, colors: Array[Color]) -> void:
	disc_id = int(disc.id)
	kind = str(disc.kind)
	radius = float(disc.r)
	_colors = colors
	_mid = int(disc.mid)
	_k = radius / 112.0
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var size := float(disc.size)
	trail = PackedVector2Array()
	for p: Vector2 in disc.path:
		trail.append(p * size)

	_glow = Sprite2D.new()
	_glow.texture = soft()
	_glow.scale = Vector2.ONE * radius * 2.9 / 64.0
	_glow.modulate = Color(1.0, 0.86, 0.35, 0.75) if kind == "gold" else Color(1.0, 0.97, 0.8, 0.35)
	add_child(_glow)
	_bubble = Sprite2D.new()
	_bubble.texture = tex("disc")
	_bubble.scale = Vector2.ONE * radius / 221.0
	_bubble.modulate = Color(1.0, 0.92, 0.55, 0.95) if kind == "gold" else Color(1, 1, 1, 0.9)
	add_child(_bubble)
	_ring = Node2D.new()
	_ring.draw.connect(_draw_ring)
	add_child(_ring)
	_content = Node2D.new()
	add_child(_content)
	if kind == "stay":
		_build_stay()
	else:
		_build_trail()
	sync(disc)
	advance(0.0, 0.0)


func _line(points: PackedVector2Array, width: float, color: Color, parent: Node) -> Line2D:
	var line := Line2D.new()
	line.points = points
	line.width = width
	line.default_color = color
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.antialiased = true
	line.round_precision = 12
	parent.add_child(line)
	return line


## Ponta de seta arredondada no fim da trilha (borda creme + miolo na cor).
func _arrow(color: Color, edge: bool) -> Node2D:
	var node := Node2D.new()
	var end := trail[trail.size() - 1]
	var direction := (end - trail[maxi(0, trail.size() - 6)]).normalized()
	var side := direction.orthogonal()
	var w := TRAIL_W * _k
	var tip := end + direction * w * 0.25
	var back := end - direction * w * 0.8
	var shape := PackedVector2Array([tip, back + side * w * 0.78, back + direction * w * 0.14, back - side * w * 0.78])
	var closed := shape.duplicate()
	closed.append(shape[0])
	closed.append(shape[1])
	_line(closed, (12.0 + 2.0 * EDGE_W if edge else 7.0) * _k, color, node)
	var fill := Polygon2D.new()
	fill.polygon = shape
	fill.color = color
	node.add_child(fill)
	return node


func _build_trail() -> void:
	var w := TRAIL_W * _k
	var count := trail.size()
	# A linha para um pouco antes do fim: a seta cobre.
	var cut := count - 1
	while cut > 2 and trail[cut].distance_to(trail[count - 1]) < w * 0.55:
		cut -= 1
	var body := trail.slice(0, cut + 1)
	var end_color: Color = _colors[-1]
	_halo = _line(body, w + 24.0 * _k, Color(_colors[0], 0.0), _content)
	_lines.append(_line(body, w + 2.0 * EDGE_W * _k, CREAM, _content))
	_arrows.append(_arrow(CREAM, true))
	_content.add_child(_arrows[0])
	var line := _line(body, w, Color.WHITE, _content)
	var gradient := Gradient.new()
	if _colors.size() > 1 and _mid > 0:
		var at := _length(trail.slice(0, _mid + 1)) / maxf(1.0, _length(body))
		gradient.offsets = PackedFloat32Array([0.0, clampf(at - 0.04, 0.01, 0.95), clampf(at + 0.04, 0.02, 0.97), 1.0])
		gradient.colors = PackedColorArray([_pale(_colors[0]), _pale(_colors[0]), _pale(_colors[1]), _pale(_colors[1])])
	else:
		gradient.offsets = PackedFloat32Array([0.0, 1.0])
		gradient.colors = PackedColorArray([_colors[0].lerp(CREAM, 0.12), _colors[0].lerp(CREAM, 0.55)])
	line.gradient = gradient
	_lines.append(line)
	_arrows.append(_arrow(_colors[0].lerp(CREAM, 0.55) if _colors.size() == 1 else _pale(end_color), false))
	_content.add_child(_arrows[1])
	# Pintura: cor cheia com um miolo claro (uma por cor).
	for color in _colors:
		var paint := _line(PackedVector2Array(), w, color.darkened(0.04), _content)
		paint.visible = false
		_paints.append(paint)
		var core := _line(PackedVector2Array(), w * 0.26, Color(1, 1, 1, 0.5), _content)
		core.visible = false
		_cores.append(core)
	_paint_arrow = _arrow(end_color.darkened(0.04), false)
	_paint_arrow.visible = false
	_content.add_child(_paint_arrow)
	_shine = Sprite2D.new()
	_shine.texture = soft()
	_shine.material = add_material()
	_shine.scale = Vector2.ONE * w * 1.2 / 64.0
	_shine.modulate = Color(1, 1, 1, 0.75)
	_content.add_child(_shine)
	if _colors.size() > 1 and _mid > 0:
		_mid_button = _paw_button(_colors[1], w * 1.28)
		_mid_button.position = trail[_mid]
		add_child(_mid_button)
	_start_button = _paw_button(_colors[0], w * 1.42)
	_start_button.position = trail[0]
	add_child(_start_button)


func _pale(color: Color) -> Color:
	return color.lerp(CREAM, 0.34)


func _build_stay() -> void:
	_start_button = _paw_button(_colors[0], radius * 0.98)
	add_child(_start_button)


func _paw_button(color: Color, diameter: float) -> Node2D:
	var node := Node2D.new()
	var glow := Sprite2D.new()
	glow.texture = soft()
	glow.scale = Vector2.ONE * diameter * 1.6 / 64.0
	glow.modulate = Color(1.0, 0.96, 0.7, 0.8)
	node.add_child(glow)
	var k := diameter / 200.0
	var base := Sprite2D.new()
	base.texture = tex("paw_button_base")
	base.scale = Vector2.ONE * k
	base.modulate = color
	node.add_child(base)
	var top := Sprite2D.new()
	top.texture = tex("paw_button_top")
	top.scale = Vector2.ONE * k
	node.add_child(top)
	return node


static func _length(points: PackedVector2Array) -> float:
	var sum := 0.0
	for i in range(1, points.size()):
		sum += points[i - 1].distance_to(points[i])
	return sum


## Ponto da trilha na fração `t` (por índice, como o motor).
func point_at(t: float) -> Vector2:
	var at := clampf(t, 0.0, 1.0) * (trail.size() - 1)
	var i := mini(int(at), trail.size() - 2)
	return trail[i].lerp(trail[i + 1], at - i)


## Lê o estado do motor (não anima).
func sync(disc: Dictionary) -> void:
	progress = float(disc.progress)
	_left = float(disc.left)
	_timed = bool(disc.timed)
	_hidden = bool(disc.hidden)
	_hold = float(disc.hold)
	_half = bool(disc.half)
	if str(disc.locked) != _locked:
		_locked = str(disc.locked)
		_apply_lock()
	if _lines.size() > 0:
		_paint()


func _apply_lock() -> void:
	var grey := _locked != ""
	_content.modulate = Color(0.62, 0.62, 0.6) if grey else Color.WHITE
	_bubble.modulate = Color(0.75, 0.75, 0.72, 0.85) if grey else (Color(1.0, 0.92, 0.55, 0.95) if kind == "gold" else Color(1, 1, 1, 0.9))
	# Cinza de verdade: troca as cores (modulate sozinho não tira a saturação).
	for i in _lines.size():
		_lines[i].self_modulate = Color.WHITE
	_content.material = _grey_material() if grey else null
	for child in _content.get_children():
		_grey(child, grey)
	if _start_button != null:
		_start_button.modulate = Color(0.65, 0.65, 0.65) if grey else Color.WHITE
		(_start_button.get_child(1) as Sprite2D).modulate = GREY if grey else _colors[0]
	if _locked == "butterfly" and _lock == null:
		_lock = Node2D.new()
		_lock.position = Vector2(radius * 0.68, -radius * 0.68)
		_lock.draw.connect(_draw_lock)
		add_child(_lock)
	elif _lock != null:
		_lock.visible = _locked == "butterfly"
	_ring_key = -1
	_ring.queue_redraw()


static func _grey_material() -> ShaderMaterial:
	if not _cache.has("_grey"):
		var shader := Shader.new()
		shader.code = "shader_type canvas_item;\nvoid fragment() {\n\tfloat g = dot(COLOR.rgb, vec3(0.3, 0.55, 0.15));\n\tCOLOR.rgb = mix(COLOR.rgb, vec3(g * 0.9 + 0.12), 0.92);\n}\n"
		var material := ShaderMaterial.new()
		material.shader = shader
		_cache["_grey"] = material
	return _cache["_grey"]


func _grey(node: Node, on: bool) -> void:
	if node is CanvasItem and node != _shine:
		(node as CanvasItem).use_parent_material = on
	for child in node.get_children():
		_grey(child, on)


func _paint() -> void:
	var last := trail.size() - 1
	var index := clampi(int(round(progress * last)), 0, last)
	if index == _paint_index:
		return
	_paint_index = index
	var split := _mid if _paints.size() > 1 else last
	for i in _paints.size():
		var from := 0 if i == 0 else split
		var to := mini(index, split if i == 0 else last)
		var show := to - from >= 1
		_paints[i].visible = show
		_cores[i].visible = show
		if show:
			var points := trail.slice(from, to + 1)
			_paints[i].points = points
			_cores[i].points = points
	_halo.points = trail.slice(0, maxi(index + 1, 2))
	_halo.default_color = Color(_colors[0], 0.32 if index >= 1 else 0.0)
	_paint_arrow.visible = index >= int(last * 0.93)


## Até onde o desenho do gesto vai, a partir do centro (trilha, seta e patinhas; sem brilhos). Tem de caber no anel.
func extent() -> float:
	var far := 0.0
	var nodes: Array[Node] = [_content]
	while not nodes.is_empty():
		var node: Node = nodes.pop_back()
		nodes.append_array(node.get_children())
		if node is Line2D and node != _halo:
			for p: Vector2 in (node as Line2D).points:
				far = maxf(far, p.length() + (node as Line2D).width * 0.5)
	if _start_button != null and kind != "stay":
		far = maxf(far, trail[0].length() + TRAIL_W * _k * 1.42 * 0.5)
	return far


## Raio livre por dentro do anel de tempo.
func inner_radius() -> float:
	var outer := radius + (3.0 if radius >= 100.0 else -2.0)
	return outer - (10.0 * maxf(_k, 0.85) + 3.0) * 0.5


## Ponta da pintura (coordenada do pai), para as faíscas.
func tip_point() -> Vector2:
	return position + point_at(progress) * scale


func shake() -> void:
	_shake = 0.35


## Encerra com a animação do fim: "done" (estoura), "missed" (murcha) ou "out" (some).
func finish(how: String) -> void:
	if gone != "":
		return
	gone = how
	_gone_t = 0.0
	if how == "done":
		progress = 1.0
		if _lines.size() > 0:
			_paint()


func advance(delta: float, time: float) -> void:
	_age += delta
	if _memory_alpha > (0.0 if _hidden else 1.0):
		_memory_alpha = maxf(0.0, _memory_alpha - delta * 3.0)
		for node: CanvasItem in _lines:
			node.modulate.a = _memory_alpha
		for node: CanvasItem in _arrows:
			node.modulate.a = _memory_alpha
		if _shine != null:
			_shine.visible = _memory_alpha > 0.5
	var pop := 1.0
	if _age < 0.18 and not reduced:
		var t := _age / 0.18 - 1.0
		pop = 0.55 + 0.45 * (1.0 + 2.70158 * t * t * t + 1.70158 * t * t)
	var alpha := clampf(_age / 0.1, 0.25, 1.0) if not reduced else 1.0
	var offset := 0.0
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta)
		offset = sin(_shake * 60.0) * 11.0 * (_shake / 0.35)
	if gone == "done":
		_gone_t += delta
		pop = 1.0 + 0.3 * clampf(_gone_t / 0.14, 0.0, 1.0)
		alpha = 1.0 - clampf((_gone_t - 0.02) / 0.14, 0.0, 1.0)
		finished = _gone_t >= 0.18
	elif gone == "missed":
		_gone_t += delta
		var t := clampf(_gone_t / 0.38, 0.0, 1.0)
		pop = 1.0 - 0.45 * t * t
		alpha = 1.0 - t
		modulate = Color(1.0 - 0.25 * t, 1.0 - 0.35 * t, 1.0 - 0.35 * t, modulate.a)
		finished = t >= 1.0
	elif gone == "out":
		_gone_t += delta
		pop = 1.0 - 0.3 * clampf(_gone_t / 0.16, 0.0, 1.0)
		alpha = 1.0 - clampf(_gone_t / 0.16, 0.0, 1.0)
		finished = _gone_t >= 0.16
	scale = Vector2.ONE * pop
	modulate.a = alpha
	_content.position.x = offset
	if _start_button != null:
		var beat := 1.0 if reduced or progress > 0.02 else 1.0 + 0.07 * sin(time * 6.5)
		if kind == "stay":
			beat = 1.0 + 0.1 * _hold + (0.02 * sin(time * 30.0) * _hold if not reduced else 0.0)
			if _hold <= 0.0 and not reduced:
				beat = 1.0 + 0.06 * sin(time * 5.0)
		_start_button.scale = Vector2.ONE * beat
		_start_button.position.x = (trail[0].x if kind != "stay" else 0.0) + offset
	if _shine != null:
		var along := fposmod(time * 0.8, 1.35)
		_shine.visible = along <= 1.0 and _memory_alpha > 0.5 and _locked == "" and not reduced
		_shine.position = point_at(along)
		_shine.modulate.a = 0.75 * sin(clampf(along, 0.0, 1.0) * PI)
	if _glow != null and kind == "gold" and not reduced:
		_glow.modulate.a = 0.65 + 0.2 * sin(time * 7.0)
	# O anel só é redesenhado quando muda.
	var urgent := _timed and _left < 0.25 and gone == ""
	var key := int(_left * 240.0) * 4 + int(_hold * 90.0) * 2048
	if urgent and not reduced:
		key += 1 + int(time * 30.0) * 1000000
	if key != _ring_key:
		_ring_key = key
		_ring.set_meta("pulse", 0.5 + 0.5 * sin(time * 14.0) if urgent and not reduced else 0.0)
		_ring.queue_redraw()


func _draw_ring() -> void:
	# No par os dois discos ficam quase encostados: o anel vai por dentro da bolha.
	var outer := radius + (3.0 if radius >= 100.0 else -2.0)
	var width := (13.0 if kind == "gold" else 10.0) * maxf(_k, 0.85)
	var left := _left if _timed else 1.0
	var urgent := _timed and _left < 0.25
	var main := CORAL if urgent else (GOLD if _locked == "" else GREY)
	var edge := Color("c23b30") if urgent else (GOLD_DARK if _locked == "" else Color("7d7970"))
	width *= 1.0 + 0.28 * float(_ring.get_meta("pulse", 0.0))
	_ring.draw_arc(Vector2.ZERO, outer, 0.0, TAU, 96, Color(1.0, 0.97, 0.86, 0.5), width, true)
	if left > 0.002:
		var from := -PI * 0.5 + TAU * (1.0 - left)
		var to := -PI * 0.5 + TAU
		_ring.draw_arc(Vector2.ZERO, outer, from, to, 96, edge, width + 3.0, true)
		_ring.draw_arc(Vector2.ZERO, outer, from, to, 96, main, width - 1.0, true)
		_ring.draw_arc(Vector2.ZERO, outer - width * 0.18, from, to, 96, Color(1, 1, 1, 0.45), width * 0.2, true)
		for angle: float in [from, to]:
			var cap := Vector2(cos(angle), sin(angle)) * outer
			_ring.draw_circle(cap, (width + 3.0) * 0.5, edge, true, -1.0, true)
			_ring.draw_circle(cap, (width - 1.0) * 0.5, main, true, -1.0, true)
	if kind == "stay":
		var ring := radius * 0.62
		_ring.draw_arc(Vector2.ZERO, ring, 0.0, TAU, 72, Color(1, 1, 1, 0.6), 13.0 * _k, true)
		if _hold > 0.0:
			var to := -PI * 0.5 + TAU * _hold
			_ring.draw_arc(Vector2.ZERO, ring, -PI * 0.5, to, 72, _colors[0], 13.0 * _k, true)
			for angle: float in [-PI * 0.5, to]:
				_ring.draw_circle(Vector2(cos(angle), sin(angle)) * ring, 6.5 * _k, _colors[0], true, -1.0, true)


## Cadeadinho de borboleta: toque nela para soltar.
func _draw_lock() -> void:
	_lock.draw_circle(Vector2.ZERO, 22.0, Color("8a5a2c"), true, -1.0, true)
	_lock.draw_circle(Vector2.ZERO, 19.5, CREAM, true, -1.0, true)
	_lock.draw_arc(Vector2(0, -3), 7.0, PI, TAU, 16, Color("6d6458"), 3.5, true)
	_lock.draw_line(Vector2(-7, -3), Vector2(-7, 2), Color("6d6458"), 3.5, true)
	_lock.draw_line(Vector2(7, -3), Vector2(7, 2), Color("6d6458"), 3.5, true)
	var box := StyleBoxFlat.new()
	box.bg_color = GOLD
	box.border_color = Color("8a5a2c")
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	_lock.draw_style_box(box, Rect2(-10, 0, 20, 14))
	_lock.draw_circle(Vector2(0, 6), 2.6, Color("6b3a12"), true, -1.0, true)
