class_name BuyMark
extends WorldBalloon
## O balãozinho de compra do mapa. Enquanto falta moeda ou material, o cadeado fica pendurado nele, vivo; quando já dá para
## comprar, o cadeado se abre e cai, e o balão vira verde com um "+" (é o "+" que as falas citam). Embaixo, o preço.

const PIN := preload("res://assets/sprites/ui/home/buy_pin.png")
const PIN_GO := preload("res://assets/sprites/ui/home/buy_pin_go.png")
const PIN_UP := preload("res://assets/sprites/ui/home/buy_pin_up.png")
const COIN := preload("res://assets/sprites/ui/home/step_coin.png")
const FONT := preload("res://assets/fonts/font_wood.tres")
const SIZE := Vector2(56.0, 66.0)
const MIDDLE := Vector2(28.0, 28.0)   # o meio da bola, que fica na âncora
const TIP := Vector2(0.0, 34.0)
const HOP := 3.2                      # segundos entre um pulinho e outro do "+"

const UP_SIZE := 0.8

var price := 0
## Marca de ampliar: a seta verde em cima de um depósito cujo próximo nível já dá para pagar. Sem preço; o toque abre a compra.
var up := false:
	set(value):
		up = value
		caption = "" if up else "preço"
		can_buy = up
var can_buy := false:
	set(value):
		if can_buy == value: return
		can_buy = value
		_turn_over()
var _lock := Padlock.make(29.0, "MarkLock")
var _open := false      # já mostra o "+"
var _hop := 0.0         # 0..1 no pulinho
var _pop := 1.0         # tamanho do balão ao virar verde
var _move: Tween
var _beat: Tween
static var _tag: StyleBoxFlat


func _init() -> void:
	state = "buy"
	show_caption = true
	caption = "preço"  # não é escrito: faz o toque (`hit_rect`) valer também na etiqueta do preço


func _ready() -> void:
	super()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_lock)
	visibility_changed.connect(_rest)
	_open = can_buy
	_rest()


func refresh() -> void:
	super()
	_lock.position = anchor + draw_offset - _lock.size / 2.0 + Vector2(0.0, -1.0)


## Parado no que ele é agora: cadeado vivo ou "+" que dá um pulinho de vez em quando.
func _rest() -> void:
	if not is_inside_tree(): return
	if _beat != null: _beat.kill()
	if not is_visible_in_tree():
		_open = can_buy  # o que mudou longe dos olhos já aparece pronto
	_lock.visible = not _open
	_lock.self_modulate.a = 1.0
	_lock.alive = not _open
	queue_redraw()
	if not _open or Motion.reduced or not is_visible_in_tree(): return
	_beat = create_tween().set_loops()
	_beat.tween_interval(0.6 + fposmod(global_position.x, 7.0) * 0.15)  # dois lado a lado não pulam juntos
	_beat.tween_method(_hop_at, 0.0, 1.0, 0.55)
	_beat.tween_interval(HOP)


func _hop_at(p: float) -> void:
	_hop = p
	queue_redraw()


func _turn_over() -> void:
	if not is_inside_tree(): return
	if _move != null: _move.kill()
	_pop = 1.0
	if not can_buy or _open or not is_visible_in_tree() or Motion.reduced:
		_open = can_buy
		_rest()
		return
	_lock.open()
	_move = create_tween()
	_move.tween_interval(0.36)
	_move.tween_callback(func() -> void:
		_open = true
		queue_redraw())
	_move.tween_method(func(p: float) -> void:
		_pop = 1.0 + 0.32 * sin(p * PI) * (1.0 - p * 0.5)
		queue_redraw(), 0.0, 1.0, 0.42)
	_move.tween_callback(_rest)


## O toque responde antes de a compra abrir.
func touched() -> void:
	if not _open: _lock.rattle()


func _draw_balloon() -> void:
	var center := anchor + draw_offset + _bob.position
	var tip := center + TIP
	var up_by := sin(_hop * PI) if _hop < 1.0 else 0.0
	var press := sin(clampf(_hop * 4.0, 0.0, 1.0) * PI) if _hop < 0.25 else 0.0
	draw_set_transform(tip - Vector2(0.0, 7.0 * up_by), 0.0, Vector2(1.0 + 0.08 * press, 1.0 - 0.1 * press) * _pop * (UP_SIZE if up else 1.0))
	var pin := Rect2(-TIP - MIDDLE, SIZE)
	draw_texture_rect(PIN, Rect2(pin.position + Vector2(0.0, 2.0), SIZE), false, Padlock.SHADE)
	draw_texture_rect(PIN_UP if up else (PIN_GO if _open else PIN), pin, false)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if up:
		return
	var text := str(price) if price > 0 else "Grátis"
	var coin := 17.0 if price > 0 else 0.0
	var width := ceilf(FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x)
	if _tag == null:
		_tag = StyleBoxFlat.new()
		_tag.bg_color = Color("#fff6df")
		_tag.border_color = Palette.WOOD_INK
		_tag.set_border_width_all(2)
		_tag.set_corner_radius_all(12)
	var tag := Rect2(center + Vector2(-(width + coin + 18.0) / 2.0, 34.0), Vector2(width + coin + 18.0, 24.0))
	draw_style_box(_tag, tag)
	if price > 0:
		draw_texture_rect(COIN, Rect2(tag.position + Vector2(5.0, 3.0), Vector2(18.0, 18.0)), false)
	draw_string(FONT, tag.position + Vector2(9.0 + coin, 17.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.WOOD_INK)
