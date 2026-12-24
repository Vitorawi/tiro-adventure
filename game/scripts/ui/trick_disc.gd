class_name TrickDisc
extends Node2D
## O disco do gesto: bolha, anel de tempo, trilha grossa na cor do truque com ponta de seta, botão da patinha, a pintura que
## segue o dedo e o brilho que mostra o caminho. Segue EXATAMENTE os pontos do motor (`disc.path * disc.size` em volta de
## `disc.x/y`), então o que se vê é o que vale. Sem regra: a tela chama `sync()` (estado do motor) e `advance()` (animação).
## A trilha é montada uma vez (Line2D); só a pintura e o anel mudam durante a partida. Unidades: u (360 de largura).

const PLAY := "res://assets/sprites/ui/trick/play/"
const BALL := "res://assets/sprites/ui/yard/ball/"
const BONE := "res://assets/sprites/ui/yard/rain/treat_bone.png"
const CAT_HEIGHT := 118.0
const RUN_HEIGHT := 92.0
const HAND_HEIGHT := 104.0
const BUBBLE := 72.0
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
## O dedo está dentro da bolha da escova (a tela avisa), em coordenada do disco.
var finger := Vector2.INF
## Gatinho: atravessando correndo (vira para onde vai).
var moving_right := true

var _need := 1
var _made := 0.0
var _squash := 0.0
var _hand: Node2D
var _dots: Node2D
var _cat: Sprite2D
var _cat_bone: Sprite2D
var _cross := false
var _shadow: Sprite2D
var _bubbles: Array[Node2D] = []
var _rings: Array[Node2D] = []
var _fill: Node2D

var _colors: Array[Color] = []
var _mid := -1
var _k := 1.0           # escala do desenho pelo raio
var _width := TRAIL_W   # largura da trilha (o caracol é mais fino: as voltas não se encostam)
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


## Quadro do gatinho correndo (o do quintal; olha para a direita).
static func cat_run(frame: int) -> Texture2D:
	return _load(BALL + "cat_run_%d.png" % (frame % 6))


static func bone() -> Texture2D:
	return _load(BONE)


static func _load(path: String) -> Texture2D:
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]


static func release() -> void:
	_cache.clear()


## Coraçãozinho (desenhado uma vez: não há imagem própria).
static func heart() -> Texture2D:
	if not _cache.has("_heart"):
		var image := Image.create(48, 48, false, Image.FORMAT_RGBA8)
		for y in 48:
			for x in 48:
				var p := Vector2((x - 23.5) / 19.0, (20.0 - y) / 19.0)
				var f := pow(p.x * p.x + p.y * p.y - 1.0, 3.0) - p.x * p.x * p.y * p.y * p.y
				image.set_pixel(x, y, Color(1, 1, 1, clampf(0.5 - f * 40.0, 0.0, 1.0)))
		image.generate_mipmaps()
		_cache["_heart"] = ImageTexture.create_from_image(image)
	return _cache["_heart"]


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
	if _colors.is_empty():
		_colors = [GOLD]
	_need = maxi(1, int(disc.need))
	_cross = bool(disc.cross)
	_mid = int(disc.mid)
	_k = radius / 112.0
	_width = TRAIL_W * _k * (0.78 if str(disc.gesture).ends_with("_spiral") else 1.0)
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
	match kind:
		"stay":
			_build_stay()
		"tap":
			_build_tap()
		"rub":
			_build_rub()
		"pops":
			_build_pops(disc)
		"cat":
			_build_cat()
		_:
			_build_trail()
	sync(disc)
	advance(0.0, 0.0)


func _picture(texture: Texture2D, height: float, parent: Node, node_name: String = "") -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.scale = Vector2.ONE * height / texture.get_height()
	if node_name != "":
		sprite.name = node_name
	parent.add_child(sprite)
	return sprite


## Mão de luva aberta e as bolinhas de quantos toques.
func _build_tap() -> void:
	_hand = Node2D.new()
	_content.add_child(_hand)
	_picture(tex("palm"), HAND_HEIGHT, _hand, "Palm")
	if _need > 1:
		_dots = Node2D.new()
		_dots.draw.connect(_draw_dots)
		add_child(_dots)


func _draw_dots() -> void:
	for i in _need:
		var at := Vector2((i - (_need - 1) * 0.5) * 24.0, radius * 0.72)
		_dots.draw_circle(at, 9.5, GOLD_DARK, true, -1.0, true)
		_dots.draw_circle(at, 7.5, GOLD if i < int(_made) else CREAM, true, -1.0, true)


func _build_rub() -> void:
	_fill = Node2D.new()
	_fill.draw.connect(_draw_fill)
	_content.add_child(_fill)
	_hand = Node2D.new()
	_hand.name = "Brush"
	_content.add_child(_hand)
	_picture(tex("brush"), HAND_HEIGHT, _hand)


func _draw_fill() -> void:
	var amount := clampf(_made / _need, 0.0, 1.0)
	_fill.draw_texture_rect(soft(), Rect2(-Vector2.ONE * radius * 0.9, Vector2.ONE * radius * 1.8), false,
			Color(1.0, 0.9, 0.45, 0.65 * amount))
	var ring := radius * 0.76
	_fill.draw_arc(Vector2.ZERO, ring, 0.0, TAU, 72, Color(1, 1, 1, 0.55), 12.0, true)
	if amount > 0.01:
		var to := -PI * 0.5 + TAU * amount
		_fill.draw_arc(Vector2.ZERO, ring, -PI * 0.5, to, 72, Color("5cc6e8"), 12.0, true)
		for angle: float in [-PI * 0.5, to]:
			_fill.draw_circle(Vector2(cos(angle), sin(angle)) * ring, 6.0, Color("5cc6e8"), true, -1.0, true)


## Bolhas de sabão soltas, cada uma com o seu anel.
func _build_pops(disc: Dictionary) -> void:
	_bubble.visible = false
	_glow.visible = false
	_ring.visible = false
	for i in (disc.targets as Array).size():
		var bubble := Node2D.new()
		bubble.name = "Bubble_%d" % i
		_content.add_child(bubble)
		var skin := Sprite2D.new()
		skin.texture = tex("disc")
		skin.scale = Vector2.ONE * BUBBLE / 442.0
		skin.modulate = Color(0.75, 0.93, 1.0, 0.95)
		bubble.add_child(skin)
		var shine := Sprite2D.new()
		shine.texture = soft()
		shine.material = add_material()
		shine.position = Vector2(-14, -15)
		shine.scale = Vector2.ONE * 26.0 / 64.0
		shine.modulate = Color(1, 1, 1, 0.9)
		bubble.add_child(shine)
		var ring := Node2D.new()
		ring.draw.connect(_draw_small_ring.bind(ring))
		bubble.add_child(ring)
		_rings.append(ring)
		_bubbles.append(bubble)


func _build_cat() -> void:
	_bubble.visible = false
	_glow.scale = Vector2.ONE * 150.0 / 64.0
	_glow.modulate = Color(1.0, 0.97, 0.8, 0.45)
	_shadow = Sprite2D.new()
	_shadow.texture = soft()
	_shadow.position = Vector2(0, CAT_HEIGHT * 0.44)
	_shadow.scale = Vector2(92.0, 22.0) / 64.0
	_shadow.modulate = Color(0.08, 0.1, 0.0, 0.7)
	_content.add_child(_shadow)
	if _cross:
		# Correndo com o osso na boca.
		_cat = _picture(cat_run(0), RUN_HEIGHT, _content, "Cat")
		_cat_bone = _picture(bone(), 24.0, _content, "Bone")
		_cat_bone.position = Vector2(34, 8)
	else:
		_cat = _picture(tex("cat_steal"), CAT_HEIGHT, _content, "Cat")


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
	var w := _width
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
	var w := _width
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
	if float(disc.made) != _made:
		if float(disc.made) > _made and kind == "tap":
			_squash = 0.18
		_made = float(disc.made)
		if _dots != null:
			_dots.queue_redraw()
		if _fill != null:
			_fill.queue_redraw()
	for i in _bubbles.size():
		var target: Dictionary = disc.targets[i]
		_bubbles[i].position = Vector2(float(target.x) - float(disc.x), float(target.y) - float(disc.y))
		_bubbles[i].visible = not bool(target.popped)
	moving_right = float(disc.vx) >= 0.0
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


## O gatinho apareceu noutro canto: entra de novo com o pulinho elástico.
func restart(pos: Vector2) -> void:
	position = pos
	_age = 0.0


## Onde o dedo deve tocar, a partir do centro (para a mãozinha).
func target_point() -> Vector2:
	for bubble: Node2D in _bubbles:
		if bubble.visible:
			return bubble.position
	return Vector2.ZERO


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
	if gone != "" and kind == "cat":
		# Quem sai correndo é o gatinho da tela (`CatFlee`).
		visible = false
		finished = true
		return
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
	_advance_touch(delta, time)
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
	for ring: Node2D in _rings:
		if absf(float(ring.get_meta("left", -1.0)) - _left) > 0.004 or urgent != bool(ring.get_meta("urgent", false)):
			ring.set_meta("left", _left)
			ring.set_meta("urgent", urgent)
			ring.queue_redraw()
	if kind == "pops":
		return
	var key := int(_left * 240.0) * 4 + int(_hold * 90.0) * 2048
	if urgent and not reduced:
		key += 1 + int(time * 30.0) * 1000000
	if key != _ring_key:
		_ring_key = key
		_ring.set_meta("pulse", 0.5 + 0.5 * sin(time * 14.0) if urgent and not reduced else 0.0)
		_ring.queue_redraw()


## Animações próprias das jogadas de toque.
func _advance_touch(delta: float, time: float) -> void:
	_squash = maxf(0.0, _squash - delta)
	match kind:
		"tap":
			var beat := 0.0 if reduced else sin(time * 6.0) * 0.05
			var press := sin(_squash / 0.18 * PI) * 0.22 if _squash > 0.0 else 0.0
			_hand.scale = Vector2(1.0 + beat + press, 1.0 + beat - press)
			_hand.position = Vector2(0, -6.0 if _need > 1 else 0.0)
		"rub":
			# Sozinha, a escova mostra o movimento; com o dedo na bolha, segue o dedo.
			var to := Vector2(0.0 if reduced else sin(time * 4.2) * 34.0, 0.0)
			if finger != Vector2.INF:
				to = finger.limit_length(radius * 0.3)
			var from := _hand.position
			_hand.position = to if finger != Vector2.INF else from.lerp(to, minf(1.0, delta * 12.0))
			_hand.rotation = 0.0 if reduced else clampf((to.x - from.x) * 0.02, -0.3, 0.3) if finger != Vector2.INF else cos(time * 4.2) * 0.16
		"cat":
			if _cross:
				_cat.texture = cat_run(int(time * 12.0))
				_cat.flip_h = not moving_right
				_cat_bone.position.x = 34.0 if moving_right else -34.0
			elif not reduced:
				var breath := sin(time * 4.0) * 0.025
				var base := CAT_HEIGHT / _cat.texture.get_height()
				_cat.scale = Vector2(1.0 - breath * 0.5, 1.0 + breath) * base
				_cat.rotation = sin(time * 2.6) * 0.04


## Toda a volta do anel: `left` = quanto sobra (0..1).
func _arc_ring(node: CanvasItem, outer: float, width: float, left: float, urgent: bool, grey: bool) -> void:
	var main := CORAL if urgent else (GREY if grey else GOLD)
	var edge := Color("c23b30") if urgent else (Color("7d7970") if grey else GOLD_DARK)
	node.draw_arc(Vector2.ZERO, outer, 0.0, TAU, 96, Color(1.0, 0.97, 0.86, 0.5), width, true)
	if left <= 0.002:
		return
	var from := -PI * 0.5 + TAU * (1.0 - left)
	var to := -PI * 0.5 + TAU
	node.draw_arc(Vector2.ZERO, outer, from, to, 96, edge, width + 3.0, true)
	node.draw_arc(Vector2.ZERO, outer, from, to, 96, main, width - 1.0, true)
	node.draw_arc(Vector2.ZERO, outer - width * 0.18, from, to, 96, Color(1, 1, 1, 0.45), width * 0.2, true)
	for angle: float in [from, to]:
		var cap := Vector2(cos(angle), sin(angle)) * outer
		node.draw_circle(cap, (width + 3.0) * 0.5, edge, true, -1.0, true)
		node.draw_circle(cap, (width - 1.0) * 0.5, main, true, -1.0, true)


func _draw_small_ring(node: Node2D) -> void:
	_arc_ring(node, BUBBLE * 0.5 + 2.0, 6.0, _left if _timed else 1.0, _timed and _left < 0.25, false)


func _draw_ring() -> void:
	# No par os dois discos ficam quase encostados: o anel vai por dentro da bolha.
	var outer := radius + (3.0 if radius >= 100.0 else -2.0)
	var width := (13.0 if kind == "gold" else 10.0) * maxf(_k, 0.85)
	var left := _left if _timed else 1.0
	var urgent := _timed and _left < 0.25
	width *= 1.0 + 0.28 * float(_ring.get_meta("pulse", 0.0))
	_arc_ring(_ring, outer, width, left, urgent, _locked != "")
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
