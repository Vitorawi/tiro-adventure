class_name CareTile
extends Button
## Um botão da fileira de cuidados (64×65): o próprio botão é o medidor. Camadas: brilho do pedido, tanque com a
## água e a ondinha, moldura de madeira, desenho. Dentro de `_drop` (entrada, queda da noite) fica `_inner`
## (pulinho do pedido e aperto do dedo); o botão em si só muda de lugar na fileira.

const SIZE := Vector2(64, 65)
const TANK := Vector2(50, 51)
const HOP := [0.42, 0.0, 0.58, 1.0]
const SHOW := [0.0, 0.0, 0.58, 1.0]
const LEVEL := [0.3, 1.25, 0.5, 1.0]

var color: Color
var level := -1.0
var hot := false
var down := false
var _anim: HomeAnim
var _drop: Control
var _inner: Control
var _halo: TextureRect
var _fill: Control
var _wave: Control
var _clock := 0.0


static func make(anim: HomeAnim, tint: Color, picture: Texture2D, pixel: bool = false) -> CareTile:
	var tile := CareTile.new()
	tile._anim = anim
	tile.color = tint
	tile._build(picture, pixel)
	return tile


func _build(picture: Texture2D, pixel: bool) -> void:
	custom_minimum_size = SIZE
	size = SIZE
	focus_mode = Control.FOCUS_NONE
	button_mask = 0  # o toque é do `gui_input` (tocar ou arrastar); `pressed` fica para teclado e testes
	for style: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())
	_drop = _box(self, Rect2(Vector2.ZERO, SIZE))
	_drop.pivot_offset = SIZE / 2.0
	_inner = _box(_drop, Rect2(Vector2.ZERO, SIZE))
	_inner.name = "Inner"
	_inner.pivot_offset = SIZE / 2.0
	_halo = HomeUi.pic(_inner, "nova_care_halo", Rect2(-9, -9, 82, 83), "Halo")
	_halo.modulate.a = 0.0
	HomeUi.pic(_inner, "nova_care_tank", Rect2(Vector2(7, 7), TANK), "TankArt")
	var tank := _box(_inner, Rect2(Vector2(7, 7), TANK))
	tank.name = "Tank"
	tank.clip_contents = true
	_fill = _box(tank, Rect2(Vector2(0, TANK.y), TANK))
	_fill.name = "Fill"
	var body := ColorRect.new()
	body.color = color
	body.size = TANK
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill.add_child(body)
	_wave = _box(_fill, Rect2(0, -5, 200, 7))
	for k in 2:
		var piece := HomeUi.pic(_wave, "nova_care_wave", Rect2(k * 100, 0, 100, 7))
		piece.stretch_mode = TextureRect.STRETCH_SCALE
		piece.modulate = color
	HomeUi.pic(_fill, "nova_care_sheen", Rect2(Vector2.ZERO, TANK)).stretch_mode = TextureRect.STRETCH_SCALE
	HomeUi.pic(_inner, "nova_care_frame", Rect2(-10, -10, 84, 85), "Frame")
	var icon := TextureRect.new()
	icon.name = "CareIcon"
	icon.texture = picture
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if pixel else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.position = Vector2(11, 12)
	icon.size = Vector2(42, 41)
	_inner.add_child(icon)


static func _box(host: Control, rect: Rect2) -> Control:
	var result := Control.new()
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.position = rect.position
	result.size = rect.size
	host.add_child(result)
	return result


## Onde os selos (tigela guardada, sol/lua) são pendurados: andam junto com o pulinho.
func badge_host() -> Control:
	return _inner


## Nível de 0 a 100. A primeira vez (e sem animação) vai direto.
func set_level(value: float) -> void:
	var next := clampf(value, 0.0, 100.0)
	if absf(next - level) < 0.5:
		return
	var first := level < 0.0
	level = next
	var y := TANK.y * (1.0 - next / 100.0)
	if first:
		_anim.stop([_fill.get_instance_id(), ^"position:y"])
		_fill.position.y = y
	else:
		_anim.to(_fill, ^"position:y", y, 1300, LEVEL)


## Só o botão do pedido atual pulsa.
func set_hot(value: bool) -> void:
	hot = value
	if not hot:
		_halo.modulate.a = 0.0
		if not down:
			_rest()


func set_down(value: bool) -> void:
	down = value
	_inner.position.y = 0.0
	_anim.to(_inner, ^"scale", Vector2.ONE * (0.9 if down else 1.0), 120)


func _rest() -> void:
	_inner.position.y = 0.0
	_inner.scale = Vector2.ONE


## Botão liberado pela história: entra pulando.
func pop_show() -> void:
	_drop.modulate.a = 1.0  # quem tinha caído de noite volta a aparecer
	_anim.run(_drop, 560, func(p: float) -> void:
		_drop.position.y = float(HomeAnim.keys([0.0, 0.6, 1.0], [90.0, -14.0, 0.0], p))
		_drop.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.6, 1.0], [0.2, 1.15, 1.0], p)), SHOW)


## Noite: o botão cai; de manhã sobe de volta.
func fall(delay_ms: float) -> void:
	_anim.run(_drop, 300, func(p: float) -> void:
		_drop.position.y = 110.0 * p
		_drop.scale = Vector2.ONE
		_drop.modulate.a = 1.0 - p, HomeAnim.EASE_IN, delay_ms)


func rise(delay_ms: float) -> void:
	_anim.run(_drop, 420, func(p: float) -> void:
		_drop.position.y = float(HomeAnim.keys([0.0, 0.7, 1.0], [110.0, -8.0, 0.0], p))
		_drop.modulate.a = float(HomeAnim.keys([0.0, 0.7, 1.0], [0.0, 1.0, 1.0], p)), HomeAnim.EASE_OUT, delay_ms)


## Já no chão (a tela abriu com ele dormindo).
func set_fallen() -> void:
	_anim.stop(_drop)
	_drop.position.y = 110.0
	_drop.modulate.a = 0.0


func settle() -> void:
	_anim.stop(_drop)
	_drop.position.y = 0.0
	_drop.scale = Vector2.ONE
	_drop.modulate.a = 1.0


## Tamanho na tela do desenho (o alvo de toque é o botão inteiro).
func center() -> Vector2:
	return global_position + size / 2.0


func _process(delta: float) -> void:
	if not is_visible_in_tree() or Motion.reduced:
		if hot and Motion.reduced:
			_halo.modulate.a = 0.7
		return
	_clock += delta
	_wave.position.x = -100.0 * fmod(_clock, 2.8) / 2.8
	if not hot:
		return
	var p := fmod(_clock, 1.1) / 1.1
	_halo.modulate.a = float(HomeAnim.keys([0.0, 0.5, 1.0], [0.25, 1.0, 0.25], p, HOP))
	if not down:
		_inner.position.y = float(HomeAnim.keys([0.0, 0.3, 0.6, 1.0], [0.0, -5.0, 0.0, 0.0], p, HOP))
		_inner.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.3, 0.6, 1.0], [1.0, 1.06, 1.0, 1.0], p, HOP))
