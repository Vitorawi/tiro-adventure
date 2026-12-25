class_name BuyGhost
extends Node2D
## A coisa à venda, no lugar dela no mundo, enquanto o balão de compra (`BuyBalloon`) está aberto: aparece no lugar do "+"
## ou da placa, flutua clarinha e, comprada, cai de verdade, com poeira. Numa ampliação, quem faz isso é a construção que
## já está ali: ela só se anima e cresce. Só mostra: não cobra nem muda o estado.
## Mora na mesma camada do objeto, então o Tiro e as pessoas continuam passando na frente.

const FLOAT_PX := 5.0      # quanto sobe e desce, em px de tela
const FLOAT_TIME := 2.4
const SHINE_TIME := 2.8
const PUFFS := 9
const RING := preload("res://assets/sprites/ui/missions/ui_wave.png")
const PAINT := preload("res://assets/shaders/buy_ghost.gdshader")
const DUST := Color("fff1d8")
const DROP := [0.55, 0.0, 0.9, 0.45]

var room: RoomView
var sprite: Sprite2D
var owned := false          # ampliação: a construção já é sua
var landed := false
var _anim := HomeAnim.new()
var _art := Sprite2D.new()
var _ring := Sprite2D.new()
var _shade := Sprite2D.new()
var _puffs: Array[Sprite2D] = []
var _paint := ShaderMaterial.new()
var _hidden: Array[Sprite2D] = []
var _size := Vector2.ZERO
var _rest := Vector2.ZERO   # escala do desenho parado
var _clock := 0.0
var _lift := 0.0            # altura extra do salto, em unidades da sala
var _floating := false


static func make(host: RoomView, target: Sprite2D, already: bool, hide: Array[Sprite2D]) -> BuyGhost:
	var ghost := BuyGhost.new()
	ghost.name = "BuyGhost"
	ghost.add_to_group("buy_ghosts")
	ghost.room = host
	ghost.sprite = target
	ghost.owned = already
	ghost._hidden = hide
	target.get_parent().add_child(ghost)
	return ghost


func _ready() -> void:
	add_child(_anim)
	var shift := float(sprite.get_meta("sort_shift", 0.0))
	position = sprite.position
	z_index = sprite.z_index
	_rest = sprite.scale.abs()
	_size = sprite.texture.get_size() * _rest
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if not UiKit.is_pixel(sprite.texture) else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	var base := Vector2(0.0, shift)
	_shade.texture = RoomView._soft_circle()
	_shade.modulate = Color(0.2, 0.09, 0.03, 0.0)
	_shade.position = base - Vector2(0.0, _size.x * 0.1)
	add_child(_shade)
	_ring.texture = RING
	_ring.position = _shade.position
	_ring.modulate.a = 0.0
	add_child(_ring)
	_art.texture = sprite.texture
	_art.centered = false
	_art.offset = Vector2(-sprite.texture.get_width() / 2.0, -sprite.texture.get_height())
	_art.position = base
	_art.scale = _rest
	_paint.shader = PAINT
	_paint.set_shader_parameter("ghost", 0.0 if owned else 1.0)
	_paint.set_shader_parameter("edge", clampf(3.0 / (_rest.x * room.zoom()), 1.0, 14.0))
	_paint.set_shader_parameter("sweep", -1.0)
	_art.material = _paint
	add_child(_art)
	_hide_real(true)
	_process(0.0)
	set_process(not Motion.reduced)


func _exit_tree() -> void:
	_hide_real(false)


## O desenho de verdade (com o "+" dele), a placa e a peça antiga saem da vista sem mexer no que a sala controla.
func _hide_real(on: bool) -> void:
	for node: Sprite2D in _hidden + ([sprite] as Array[Sprite2D]):
		if is_instance_valid(node):
			node.visibility_layer = 0 if on else 1


## Retângulo do desenho parado, em coordenadas da sala.
static func bounds_of(target: Sprite2D) -> Rect2:
	var size := target.texture.get_size() * target.scale.abs()
	var foot := target.position + Vector2(0.0, float(target.get_meta("sort_shift", 0.0)))
	return Rect2(foot - Vector2(size.x / 2.0, size.y), size)


func bounds() -> Rect2:
	return bounds_of(sprite)


# --- Movimento ------------------------------------------------------------------------------------------

## Aparece: salta do chão (a coisa nova) ou dá um pulinho (a que já é sua).
func arrive(delay: float = 0.0) -> void:
	if owned:
		hop(delay)
	else:
		_anim.run(&"size", 380.0, func(p: float) -> void:
			var at := [0.0, 0.55, 0.8, 1.0]
			_stretch(float(HomeAnim.keys(at, [0.1, 1.1, 0.96, 1.0], p)), float(HomeAnim.keys(at, [0.1, 1.16, 0.94, 1.0], p)))
			_art.modulate.a = minf(1.0, p * 2.5), HomeAnim.EASE_OUT, delay)
	_anim.run(&"floor", 320.0, func(p: float) -> void:
		_ring.modulate.a = 0.85 * p
		_shade.modulate.a = 0.26 * p, HomeAnim.EASE, delay)
	_floating = true


func _stretch(x: float, y: float) -> void:
	_art.scale = _rest * Vector2(x, y)


func hop(delay: float = 0.0) -> void:
	_anim.run(&"size", 420.0, func(p: float) -> void:
		var at := [0.0, 0.2, 0.5, 0.78, 1.0]
		_stretch(float(HomeAnim.keys(at, [1.0, 1.08, 0.94, 1.06, 1.0], p)), float(HomeAnim.keys(at, [1.0, 0.88, 1.1, 0.93, 1.0], p)))
		_lift = _size.y * 0.1 * float(HomeAnim.keys(at, [0.0, 0.0, 1.0, 0.0, 0.0], p)), HomeAnim.EASE_OUT, delay)


## Uma moeda (ou tábua) bateu nela.
func hit() -> void:
	if landed:
		return
	_anim.run(&"size", 150.0, func(p: float) -> void:
		var push := sin(p * PI)
		_stretch(1.0 + 0.07 * push, 1.0 - 0.07 * push), HomeAnim.LINEAR)


## Pago: ela sobe, bate no chão, vira de verdade e levanta poeira.
func drop(done: Callable) -> void:
	_floating = false
	var from := _lift
	var high := maxf(_size.y * 0.32, 34.0 / room.zoom())
	_anim.run(&"size", 190.0, func(p: float) -> void:
		_lift = lerpf(from, high, p)
		_stretch(lerpf(1.0, 0.94, p), lerpf(1.0, 1.08, p)), HomeAnim.EASE_OUT, 0.0, func() -> void:
		_anim.run(&"size", 150.0, func(p: float) -> void:
			_lift = high * (1.0 - p)
			_paint.set_shader_parameter("ghost", (0.0 if owned else 1.0) * (1.0 - p)), DROP, 0.0, func() -> void:
			landed = true
			_lift = 0.0
			_paint.set_shader_parameter("ghost", 0.0)
			_process(0.0)  # já no chão neste quadro, junto com a poeira
			_dust()
			_squash()
			done.call()))
	_anim.run(&"floor", 260.0, func(p: float) -> void: _ring.modulate.a = 0.85 * (1.0 - p), HomeAnim.EASE)


func _squash() -> void:
	var grow := 1.12 if owned else 1.0
	_anim.run(&"size", 520.0, func(p: float) -> void:
		var at := [0.0, 0.16, 0.4, 0.64, 1.0]
		_stretch(float(HomeAnim.keys(at, [1.0, 1.2 * grow, 0.93 * grow, 1.04, 1.0], p)), float(HomeAnim.keys(at, [1.0, 0.76 * grow, 1.1 * grow, 0.97, 1.0], p)))
		_shade.modulate.a = 0.26 * (1.0 - p), HomeAnim.EASE_OUT)


## Nuvenzinhas que saem do pé, para os lados.
func _dust() -> void:
	if Motion.reduced:
		return
	var texture := RoomView._soft_circle()
	var px := clampf(_size.x * 0.44, 20.0 / room.zoom(), 76.0 / room.zoom())
	for i in PUFFS:
		var puff := Sprite2D.new()
		puff.texture = texture
		puff.modulate = DUST
		add_child(puff)
		_puffs.append(puff)
		var side := lerpf(-1.0, 1.0, i / float(PUFFS - 1))
		var from := _art.position + Vector2(side * _size.x * 0.34, -_size.x * 0.04 * (1.0 - absf(side)))
		var way := Vector2(side * _size.x * 0.5, -_size.x * (0.14 + 0.2 * (1.0 - absf(side))))
		var big := px / texture.get_width() * (1.0 if i % 2 == 0 else 0.72)
		_anim.run(puff, 560.0 + 60.0 * (i % 3), func(p: float) -> void:
			puff.position = from + way * p
			puff.scale = Vector2.ONE * big * lerpf(0.55, 1.35, p)
			puff.modulate.a = 0.9 * (1.0 - p) * (1.0 - p), HomeAnim.EASE_OUT)


## Desistiu: volta para o "+" de onde saiu.
func leave(done: Callable) -> void:
	_floating = false
	if owned:
		_anim.run(&"floor", 160.0, func(p: float) -> void: _fade_floor(1.0 - p), HomeAnim.EASE, 0.0, done)
		return
	_anim.run(&"size", 200.0, func(p: float) -> void:
		_stretch(lerpf(1.0, 0.1, p), lerpf(1.0, 0.1, p))
		_art.modulate.a = 1.0 - p * p
		_fade_floor(1.0 - p), HomeAnim.EASE_IN, 0.0, done)


func _fade_floor(amount: float) -> void:
	_ring.modulate.a = minf(_ring.modulate.a, 0.85 * amount)
	_shade.modulate.a = minf(_shade.modulate.a, 0.26 * amount)


func _process(delta: float) -> void:
	_clock += delta
	var wave := 0.5 - 0.5 * cos(_clock * TAU / FLOAT_TIME)
	var up := _lift
	if _floating and not owned:
		up += FLOAT_PX * (0.6 + wave) / room.zoom()
	_art.position.y = float(sprite.get_meta("sort_shift", 0.0)) - up
	# No chão, a sombra encolhe quando ela sobe e o anel chama.
	var wide := _size.x * lerpf(0.98, 0.86, wave)
	_shade.scale = Vector2(wide, wide * 0.42) / _shade.texture.get_width()
	var ring := _size.x * (lerpf(0.86, 0.98, wave) if sprite.has_meta("sort_shift") else lerpf(1.0, 1.16, wave))
	_ring.scale = Vector2(ring, ring * 0.46) / RING.get_width()
	_paint.set_shader_parameter("glow", lerpf(0.55, 1.0, wave))
	_paint.set_shader_parameter("sweep", fmod(_clock, SHINE_TIME) / 0.9 * 2.0 - 0.4 if not landed else -1.0)
