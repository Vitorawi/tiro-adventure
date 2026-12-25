class_name Padlock
extends TextureRect
## O cadeado do jogo (arte de `tools/cadeado_art.py`). Parado é a imagem inteira; quando se mexe, desenha corpo e argola
## separados, para a argola subir e abrir de verdade.
##   `rattle()`  tocaram e ainda está trancado: balança pendurado e a argola tenta abrir;
##   `open()`    foi liberado: a argola estala, ele pula e cai;
##   `alive`     de vez em quando dá um balancinho com um brilho (só onde é a estrela da tela, não em lista comprida).
## Cadeados que são só uma imagem em outra tela balançam por `Padlock.swing(nó)`; `Motion.shake` já faz isso sozinho.

const WHOLE := preload("res://assets/sprites/ui/home/farm_lock.png")
const BODY := preload("res://assets/sprites/ui/home/lock_body.png")
const BOW := preload("res://assets/sprites/ui/home/lock_bow.png")
const GLINT := preload("res://assets/sprites/ui/home/lock_glint.png")
const SHEET := Vector2(168.0, 216.0)
const TOP := Vector2(84.0, 8.0)       # por onde ele fica pendurado
const FOOT := Vector2(84.0, 208.0)
const HINGE := Vector2(126.0, 95.0)   # a perna que fica presa no corpo
const SHINE := Vector2(139.0, 104.0)  # o canto do corpo onde o brilho passa
const SHADE := Color(0.2863, 0.1098, 0.0275, 0.28)
const REST := 3.4                     # segundos entre um balancinho e outro

var alive := false:
	set(value):
		if alive == value: return
		alive = value
		_wait()
var shaded := false                   # sombra embaixo, como os desenhos do balão das Missões
var _angle := 0.0
var _lift := 0.0
var _turn := 0.0
var _squash := Vector2.ONE
var _drop := Vector2.ZERO
var _glint := 0.0
var _tween: Tween
var _idle: Tween


## Um cadeado de `px` de largura, para pôr numa linha.
static func make(px: float, node_name: String = "LockIcon") -> Padlock:
	var lock := Padlock.new()
	lock.name = node_name
	lock.custom_minimum_size = Vector2(px, ceilf(px * SHEET.y / SHEET.x))
	lock.size = lock.custom_minimum_size
	return lock


## O mesmo, centrado num ponto de `parent`.
static func put(parent: Node, center: Vector2, px: float, node_name: String = "LockIcon") -> Padlock:
	var lock := make(px, node_name)
	lock.position = center - lock.size / 2.0
	parent.add_child(lock)
	return lock


## Balança qualquer cadeado da interface, mesmo os que são só uma imagem.
static func swing(node: Control) -> void:
	if node is Padlock:
		(node as Padlock).rattle()
		return
	if Motion.reduced or not node.is_inside_tree():
		return
	node.pivot_offset = Vector2(node.size.x / 2.0, node.size.y * 0.06)
	var tween := node.create_tween()
	tween.tween_method(func(p: float) -> void: node.rotation = _sway(p), 0.0, 1.0, 0.5)


## Balança os cadeados que estiverem dentro de um botão ou cartão tocado.
static func swing_inside(node: Node) -> void:
	for lock: Node in node.find_children("*Lock*", "TextureRect", true, false):
		if not str(lock.name).contains("Requirement") and (lock as Control).is_visible_in_tree():
			swing(lock as Control)


static func _sway(p: float) -> float:
	return 0.34 * sin(p * TAU * 2.0) * pow(1.0 - p, 1.3)


func _init() -> void:
	texture = WHOLE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_wait()


func _wait() -> void:
	if _idle != null:
		_idle.kill()
		_idle = null
	if not alive or not is_inside_tree() or Motion.reduced:
		return
	_idle = create_tween().set_loops()
	_idle.tween_interval(1.1)
	_idle.tween_callback(_plim)
	_idle.tween_interval(REST - 1.1)


func rattle() -> void:
	_play(0.5, func(p: float) -> void:
		_angle = _sway(p)
		_lift = 9.0 * absf(sin(p * TAU * 2.0)) * (1.0 - p))


## O balancinho de quem está vivo, com o brilho no canto.
func _plim() -> void:
	if not is_visible_in_tree() or _tween != null and _tween.is_running():
		return
	_play(0.95, func(p: float) -> void:
		_angle = 0.17 * sin(p * TAU * 2.0) * (1.0 - p)
		_glint = sin(clampf((p - 0.2) / 0.6, 0.0, 1.0) * PI))


## Encolhe, a argola estala para cima e gira; ele pula e cai rodando. `done` ao sumir.
func open(done: Callable = Callable()) -> void:
	alive = false
	_play(0.72, func(p: float) -> void:
		var press := sin(clampf(p / 0.2, 0.0, 1.0) * PI)
		var pop := ease(clampf((p - 0.16) / 0.2, 0.0, 1.0), 0.3)
		var over := 1.0 + 0.3 * sin(clampf((p - 0.3) / 0.25, 0.0, 1.0) * PI)
		var fall := clampf((p - 0.5) / 0.5, 0.0, 1.0)
		_squash = Vector2(1.0 + 0.16 * press, 1.0 - 0.16 * press)
		_lift = 26.0 * pop * over
		_turn = 0.42 * pop * over
		_drop = Vector2(26.0 * fall, -56.0 * sin(clampf((p - 0.2) / 0.55, 0.0, 1.0) * PI) + 170.0 * fall * fall)
		_angle = 0.75 * fall
		_glint = sin(clampf((p - 0.18) / 0.3, 0.0, 1.0) * PI)
		self_modulate.a = 1.0 - clampf((p - 0.72) / 0.28, 0.0, 1.0),
		func() -> void:
			hide()
			if done.is_valid(): done.call())


func _play(seconds: float, step: Callable, done: Callable = Callable()) -> void:
	if _tween != null:
		_tween.kill()
	_settle()
	if Motion.reduced or not is_inside_tree():
		if done.is_valid(): done.call()
		return
	texture = null
	_tween = create_tween()
	_tween.tween_method(func(p: float) -> void:
		step.call(p)
		queue_redraw(), 0.0, 1.0, seconds)
	_tween.tween_callback(func() -> void:
		if done.is_valid(): done.call()
		else: _settle())


func _settle() -> void:
	texture = WHOLE
	_angle = 0.0
	_lift = 0.0
	_turn = 0.0
	_squash = Vector2.ONE
	_drop = Vector2.ZERO
	_glint = 0.0
	self_modulate.a = 1.0
	queue_redraw()


func _draw() -> void:
	if texture != null:
		return
	var k := minf(size.x / SHEET.x, size.y / SHEET.y)
	var sheet := Transform2D(0.0, Vector2(k, k), 0.0, (size - SHEET * k) / 2.0)
	var pose := sheet * Transform2D(0.0, FOOT + _drop) * Transform2D(0.0, _squash, 0.0, Vector2.ZERO) \
			* Transform2D(0.0, TOP - FOOT) * Transform2D(_angle, Vector2.ZERO) * Transform2D(0.0, -TOP)
	var bow := pose * Transform2D(_turn, HINGE - Vector2(0.0, _lift)) * Transform2D(0.0, -HINGE)
	if shaded:
		var down := Transform2D(0.0, Vector2(0.0, 2.0))
		draw_set_transform_matrix(down * bow)
		draw_texture(BOW, Vector2.ZERO, SHADE)
		draw_set_transform_matrix(down * pose)
		draw_texture(BODY, Vector2.ZERO, SHADE)
	draw_set_transform_matrix(bow)
	draw_texture(BOW, Vector2.ZERO)
	draw_set_transform_matrix(pose)
	draw_texture(BODY, Vector2.ZERO)
	if _glint > 0.01:
		draw_set_transform_matrix(pose * Transform2D(0.5 * _glint, Vector2.ONE * _glint, 0.0, SHINE))
		draw_texture(GLINT, -GLINT.get_size() / 2.0)
	draw_set_transform_matrix(Transform2D.IDENTITY)
