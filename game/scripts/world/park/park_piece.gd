class_name ParkPiece
extends Node2D
## Um recorte do atlas da Praça, com a origem no pé (para entrar na ordem de quem está na frente). Todas as peças usam
## o mesmo material, então o que muda de uma para outra viaja na cor: ver `park_plant.gdshader`.

var tilt := 0.0  # quanto a ponta anda com o vento, em unidades de sala
var _atlas: Texture2D
var _source := Rect2()
var _target := Rect2()
var _light := 1.0
var _pivot := 0.0
var _shake := 0.0
var _shaking := 9.0


func setup(atlas: Texture2D, source: Rect2, target: Rect2, light: float, sway: float, hangs: bool, flip: bool) -> void:
	_atlas = atlas
	_source = source
	_target = target
	if flip:
		_target.size.x *= -1.0
	_light = light
	tilt = sway
	_pivot = target.position.y if hangs else target.end.y
	self_modulate.b = 0.5
	set_process(false)


func _draw() -> void:
	draw_texture_rect_region(_atlas, _target, _source, Color(_light, tilt / 20.0, 1.0, _pivot / 300.0 + 0.5))


## O dedo ou o Tiro encostou: balança e vai parando sozinha.
func shake(strength: float) -> void:
	if tilt < 0.5:
		return
	_shake = strength
	_shaking = 0.0
	set_process(true)


func is_shaking() -> bool:
	return _shaking < 1.2


func _process(delta: float) -> void:
	_shaking += delta
	var push := _shake * exp(-_shaking * 2.3) * sin(_shaking * 10.5 + 0.4)
	if _shaking > 2.4:
		push = 0.0
		set_process(false)
	self_modulate.b = 0.5 + clampf(push, -1.0, 1.0) * 0.5


func touched(point: Vector2) -> bool:
	return Rect2(_target.position, Vector2(absf(_target.size.x), _target.size.y)).grow(4.0).has_point(point - position)
