class_name PlaceMark
extends Node2D
## Plaquinha de "aqui dá para tocar", igual em todos os mapas: um disco de papel com o desenho do lugar, que abre e mostra
## o nome quando o lugar entra bem na vista. Mapa afastado ou lugar na beirada: só o disco. Quem monta e decide quando ela
## aparece é o `RoomLife`; a origem é o bico. As medidas são em pontos de tela.

const HEIGHT := 36.0
const LIFT := 7.0  # do bico até a base do papel
const FONT_SIZE := 15
const DISC_R := 16.0
const ART := 24.0  # lado do desenho: até a ponta da cenoura fica dentro do disco (`world_life_test` confere)
const PAPER := Color("fff6df")
const DISC := Color("ffe3a3")
const EDGE := Color("c98f4e")
const INK := Color("6b3f1f")

var action := ""
## Luz no chão embaixo do lugar; acende junto com o nome.
var glow: Sprite2D
## O lugar já serve e nenhum outro balão fala por ele.
var wanted := false
## Lugar que a pessoa ainda não visitou: leva a flor das novidades.
var fresh := false:
	set(value):
		if value != fresh:
			fresh = value
			queue_redraw()
## Bico parado, na sala; `position` balança em volta dele.
var home := Vector2.ZERO
## Quanto ela desce (em pontos da sala) para não ficar embaixo da faixa do alto.
var slide := 0.0

var _picture: Texture2D
var _text := ""
var _wide := HEIGHT
var _phase := 0.0
var _font: Font
var _paper := StyleBoxFlat.new()
var _open := 0.0
var _here := 0.0
var _poke := 0.0


func setup(picture: String, text: String, goes_to: String, tip: Vector2, phase: float) -> void:
	action = goes_to
	home = tip
	position = tip
	_picture = load(picture)
	_text = text
	_phase = phase
	z_index = 4
	visible = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_to_group("world_callouts")  # some junto com os balões (`RoomView.hush_balloons`)
	_font = load(HomeUi.FONT)
	_wide = HEIGHT + _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + 15.0
	_paper.bg_color = PAPER
	_paper.set_corner_radius_all(int(HEIGHT * 0.5))
	_paper.set_border_width_all(2)
	_paper.border_color = EDGE
	_paper.shadow_color = Color(0.3, 0.14, 0.05, 0.28)
	_paper.shadow_size = 3
	_paper.shadow_offset = Vector2(0, 2)
	_paper.anti_aliasing_size = 0.6


## Um passo do tempo. `unit` = quanto vale um ponto de tela na sala; `named` = o lugar está bem na vista.
func advance(step: float, clock: float, unit: float, named: bool) -> void:
	_here = 1.0 if wanted and Motion.reduced else move_toward(_here, 1.0 if wanted else 0.0, step * 4.0)
	visible = _here > 0.0
	if not visible:
		_open = 0.0
		if glow:
			glow.visible = false
		return
	var goal := 1.0 if named else 0.0
	if _open != goal:
		_open = goal if Motion.reduced else move_toward(_open, goal, step * 4.5)
		queue_redraw()
	_poke = maxf(_poke - step * 4.0, 0.0)
	var beat := 0.0 if Motion.reduced else sin(clock * 2.6 + _phase)
	var grown := _back(_here) * (1.0 - 0.14 * sin(_poke * PI))
	scale = Vector2(grown * (1.0 - beat * 0.012), grown * (1.0 + beat * 0.02)) * unit
	position = home + Vector2(0, slide + beat * 2.0 * unit)
	if glow:
		glow.visible = _open > 0.0
		glow.modulate.a = _open


## Afundadinha do toque.
func poke() -> void:
	_poke = 1.0


func touched(point: Vector2) -> bool:
	if not visible or not wanted:
		return false
	var half := maxf(_width() * 0.5 + 5.0, 23.0)
	return Rect2(-half, -HEIGHT - LIFT - 6.0, half * 2.0, HEIGHT + LIFT + 10.0).has_point((point - position) / scale)


## Tocaram na luz do chão: acesa, ela convida tanto quanto a plaquinha.
func lit(point: Vector2) -> bool:
	return visible and wanted and glow.visible and ((point - glow.position) / (glow.get_rect().size * glow.scale * 0.5)).length() < 1.0


## Metade da largura com o nome aberto, em pontos de tela.
func half_open() -> float:
	return _wide * 0.5


func _width() -> float:
	return lerpf(HEIGHT, _wide, _back(_open))


## De 0 a 1 passando um pouquinho e voltando.
static func _back(t: float) -> float:
	var left := t - 1.0
	return 1.0 + 2.2 * left * left * left + 1.2 * left * left


func _draw() -> void:
	var half := _width() * 0.5
	var middle := -LIFT - HEIGHT * 0.5
	draw_style_box(_paper, Rect2(-half, -LIFT - HEIGHT, half * 2.0, HEIGHT))
	draw_colored_polygon(PackedVector2Array([Vector2(-6, -LIFT - 3), Vector2(6, -LIFT - 3), Vector2(0, -1)]), PAPER)
	draw_polyline(PackedVector2Array([Vector2(-7, -LIFT - 1), Vector2(0, 0), Vector2(7, -LIFT - 1)]), EDGE, 2.0, true)
	var center := Vector2(-half + HEIGHT * 0.5, middle)
	draw_circle(center, DISC_R, DISC, true, -1.0, true)
	draw_texture_rect(_picture, UiKit.fit_rect(_picture, center, ART), false)
	if _open > 0.55:
		draw_string(_font, Vector2(-half + HEIGHT + 2.0, middle + FONT_SIZE * 0.36), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color(INK, (_open - 0.55) / 0.45))
	if fresh:
		var bloom := Marks.art("bloom")
		draw_texture_rect(bloom, UiKit.fit_rect(bloom, Vector2(half - 2.0, -LIFT - HEIGHT + 1.0), 20.0), false)
