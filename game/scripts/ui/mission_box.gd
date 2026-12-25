class_name MissionBox
extends Control
## A caixinha do capítulo, grande, no meio da tela: chega voando da trilha, balança até o toque e abre com a tampa
## voando. Só o desenho e o toque; quem paga e quem chama cada passo é a `MissionDance`. As artes entram quando precisa e
## saem no fim. Medidas e tempos do protótipo aprovado (`#gift` e `openGift`), numa coluna de 360 centrada.

signal tapped

const Z := 7  # acima das abas, abaixo da faixa (a faixa fala enquanto ela espera)
const DIR := "res://assets/sprites/ui/missions/"
const SIZE := Vector2(280.0, 285.0)
const ART := Rect2(28.0, 0.0, 227.0, 284.0)  # o que aparece da caixa dentro do quadro dela
const FOOT := Vector2(140.0, 273.6)
const BASE_UP := 190.0  # do pé da caixa ao pé da tela
const RAYS := 760.0
const SHAKE_EVERY := 1.5
const CALM := 600
const LID := [0.2, 0.7, 0.6, 1.0]
const COME := [0.4, 0.1, 0.3, 1.0]
const DIM_CODE := "shader_type canvas_item;
uniform vec2 area = vec2(360.0, 780.0);
uniform vec2 light = vec2(180.0, 530.0);
uniform float strength = 0.0;
uniform vec3 near_tone = vec3(0.204, 0.071, 0.031);
uniform vec3 far_tone = vec3(0.204, 0.071, 0.031);
uniform vec2 cover = vec2(0.42, 0.86);
void fragment() {
	float far = clamp((distance(UV * area, light) - 60.0) / 300.0, 0.0, 1.0);
	COLOR = vec4(mix(near_tone, far_tone, far), mix(cover.x, cover.y, far) * strength);
}"

var _anim := HomeAnim.new()
var _dim := ColorRect.new()
var _paint := ShaderMaterial.new()
var _rays := TextureRect.new()
var _shadow := TextureRect.new()
var _box := Control.new()
var _bottom := TextureRect.new()
var _lid := TextureRect.new()
var _home := Vector2.ZERO
var _waiting := false
var _opened := 0  # o toque duplo de quem abriu não fecha o que acabou de sair
var _shake := 0.0


func _init() -> void:
	name = "MissionBox"
	z_index = Z
	z_as_relative = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_anim)
	var shader := Shader.new()
	shader.code = DIM_CODE
	_paint.shader = shader
	_dim.name = "Dim"
	_dim.material = _paint
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)
	_dress(_rays, self, "BoxRays", Vector2.ONE * RAYS)
	_dress(_shadow, self, "BoxShadow", Vector2(260.0, 36.0))
	_shadow.stretch_mode = TextureRect.STRETCH_SCALE
	_box.name = "Box"
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.size = SIZE
	_box.pivot_offset = FOOT
	add_child(_box)
	_dress(_bottom, _box, "BoxOpen", SIZE)
	_dress(_lid, _box, "BoxLid", SIZE)
	_lid.pivot_offset = Vector2(SIZE.x / 2.0, SIZE.y * 0.6)
	visible = false
	set_process(false)


## No Álbum o fundo é cor de mel, como o da foto que se revela, em vez do escuro.
func honey() -> void:
	_paint.set_shader_parameter("near_tone", Vector3(1.0, 0.91, 0.69))
	_paint.set_shader_parameter("far_tone", Vector3(0.94, 0.66, 0.32))
	_paint.set_shader_parameter("cover", Vector2(0.97, 0.97))


static func _dress(node: TextureRect, host: Control, node_name: String, area: Vector2) -> void:
	node.name = node_name
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.size = area
	node.pivot_offset = area / 2.0
	host.add_child(node)


## O meio da caixa: de onde os prêmios saem.
func centre() -> Vector2:
	return global_position + _home + Vector2(SIZE.x / 2.0, 190.0)


func _load() -> void:
	_bottom.texture = load(DIR + "box_open.png")
	_lid.texture = load(DIR + "box_lid.png")
	_rays.texture = load("res://assets/sprites/ui/intro/arrival_rays.png")
	var fade := Gradient.new()
	fade.set_color(0, Color(0.157, 0.055, 0.008, 0.6))
	fade.set_color(1, Color(0.157, 0.055, 0.008, 0.0))
	var spot := GradientTexture2D.new()
	spot.gradient = fade
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(0.5, 0.5)
	spot.fill_to = Vector2(1.0, 0.5)
	_shadow.texture = spot


func _place() -> void:
	var left := (size.x - 360.0) / 2.0
	var base := size.y - BASE_UP
	_home = Vector2(left + 40.0, base - 282.0)
	_box.position = _home
	_shadow.position = Vector2(left + 50.0, base - 22.0)
	_rays.position = Vector2(left + 180.0, base - 205.0) - _rays.size / 2.0
	_paint.set_shader_parameter("area", size)
	_paint.set_shader_parameter("light", Vector2(left + 180.0, base - 60.0))


## A caixa sai do lugarzinho dela (na trilha ou na faixa), escurece em volta e assenta no meio: 720 ms.
func come(from: Rect2) -> void:
	_load()
	_place()
	_waiting = false
	_lid.position = Vector2.ZERO
	_lid.rotation = 0.0
	_lid.modulate.a = 1.0
	_box.rotation = 0.0
	_box.modulate.a = 1.0
	_rays.modulate.a = 0.0
	visible = true
	var small := maxf(0.05, from.size.x / ART.size.x)
	# O pé da caixinha no lugar em que o desenho dela cobre o pequeno.
	var foot := from.get_center() - global_position - (ART.get_center() - FOOT) * small
	var start := foot - FOOT - _home
	_anim.run(&"dim", 400, func(p: float) -> void:
		_paint.set_shader_parameter("strength", p)
		_shadow.modulate.a = p, HomeAnim.EASE)
	_anim.run(&"box", 720, func(p: float) -> void:
		var at := [0.0, 0.5, 0.82, 1.0]
		_box.position = _home + (HomeAnim.keys(at, [start, Vector2(20.0, -60.0), Vector2.ZERO, Vector2.ZERO], p) as Vector2)
		_box.scale = HomeAnim.keys(at, [Vector2.ONE * small, Vector2.ONE * 0.8, Vector2(1.06, 0.94), Vector2.ONE], p), COME)


## Fechada, ela chama: um balanço a cada 1,5 s até o toque, em qualquer lugar da tela.
func wait() -> void:
	_waiting = true
	_shake = 0.0
	set_process(not Motion.reduced)


func _process(delta: float) -> void:
	_shake += delta
	if _shake < SHAKE_EVERY:
		return
	_shake = 0.0
	_anim.run(&"box", 420, func(p: float) -> void:
		var at := [0.0, 0.25, 0.5, 0.75, 1.0]
		_box.position.x = _home.x + float(HomeAnim.keys(at, [0.0, -4.0, 4.0, -3.0, 0.0], p))
		_box.rotation_degrees = float(HomeAnim.keys(at, [0.0, -2.2, 2.0, -1.6, 0.0], p)))


## A tampa voa, os raios giram e a caixa amassa e volta.
func open() -> void:
	_waiting = false
	_opened = Time.get_ticks_msec()
	set_process(false)
	Haptics.success()
	_box.position = _home
	_box.rotation = 0.0
	_anim.run(&"rays", 14000, func(p: float) -> void:
		var at := [0.0, 0.12, 1.0]
		_rays.modulate.a = float(HomeAnim.keys(at, [0.0, 1.0, 0.85], p))
		_rays.scale = Vector2.ONE * float(HomeAnim.keys(at, [0.2, 1.05, 1.0], p))
		_rays.rotation_degrees = float(HomeAnim.keys(at, [0.0, 24.0, 150.0], p)), HomeAnim.LINEAR)
	_anim.run(&"lid", 900, func(p: float) -> void:
		var at := [0.0, 0.38, 0.66, 1.0]
		_lid.position = HomeAnim.keys(at, [Vector2.ZERO, Vector2(34.0, -170.0), Vector2(150.0, -150.0), Vector2(300.0, 40.0)], p)
		_lid.rotation_degrees = float(HomeAnim.keys(at, [0.0, 22.0, 64.0, 130.0], p))
		_lid.modulate.a = float(HomeAnim.keys(at, [1.0, 1.0, 1.0, 0.0], p)), LID)
	_anim.run(&"box", 380, func(p: float) -> void:
		_box.scale = HomeAnim.keys([0.0, 0.3, 0.65, 1.0], [Vector2.ONE, Vector2(1.05, 0.93), Vector2(0.98, 1.04), Vector2.ONE], p))


## Some com o escuro; solta as artes.
func leave() -> void:
	_waiting = false
	set_process(false)
	var strength := float(_paint.get_shader_parameter("strength"))
	var light := _rays.modulate.a
	_anim.stop(&"rays")
	_anim.run(&"dim", 220, func(p: float) -> void:
		_paint.set_shader_parameter("strength", strength * (1.0 - p))
		_shadow.modulate.a = 1.0 - p
		_box.modulate.a = 1.0 - p
		_rays.modulate.a = light * (1.0 - p), HomeAnim.EASE, 0.0, drop)


## Corta tudo já (a tela mudou no meio).
func drop() -> void:
	for key: StringName in [&"dim", &"box", &"rays", &"lid"]:
		_anim.stop(key)
	_waiting = false
	set_process(false)
	visible = false
	for node: TextureRect in [_bottom, _lid, _rays, _shadow]:
		node.texture = null


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if _waiting or Time.get_ticks_msec() - _opened > CALM:
			tapped.emit()
