class_name ParkCallout
extends Node2D
## Balãozinho com desenho e nome sobre o que dá para tocar na Praça (fonte, portão e trilha), com a luz no chão embaixo.
## Balança devagar para se notar que é um botão. A origem é o bico do balão.

const HEIGHT := 25.0
const FONT_SIZE := 13
const PAPER := Color("fff6df")
const EDGE := Color("c98f4e")
const INK := Color("6b3f1f")

var action := ""
var glow: Sprite2D
var _icon := ""
var _text := ""
var _half := 30.0
var _phase := 0.0
var _font: Font
var _paper := StyleBoxFlat.new()
var _raised := 0.0


func setup(icon: String, text: String, goes_to: String, phase: float) -> void:
	action = goes_to
	add_to_group("world_callouts")  # some junto com os balões (`RoomView.hush_balloons`)
	_icon = icon
	_text = text
	_phase = phase
	z_index = 4
	_font = load(HomeUi.FONT)
	_half = (_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + 34.0) * 0.5
	_paper.bg_color = PAPER
	_paper.set_corner_radius_all(int(HEIGHT * 0.5))
	_paper.set_border_width_all(2)
	_paper.border_color = EDGE
	_paper.shadow_color = Color(0.3, 0.14, 0.05, 0.28)
	_paper.shadow_size = 3
	_paper.shadow_offset = Vector2(0, 2)


func advance(clock: float) -> void:
	var beat := sin(clock * 2.6 + _phase)
	scale = Vector2(1.0 - beat * 0.012, 1.0 + beat * 0.02)
	position.y += beat * 2.0 - _raised
	_raised = beat * 2.0


func touched(point: Vector2) -> bool:
	return visible and Rect2(-_half - 5.0, -HEIGHT - 14.0, _half * 2.0 + 10.0, HEIGHT + 20.0).has_point(point - position)


## Tocaram na luz do chão que marca o lugar: ela convida tanto quanto o balão.
func lit(point: Vector2) -> bool:
	return visible and glow != null and ((point - glow.position) / (glow.get_rect().size * glow.scale * 0.5)).length() < 1.0


func _draw() -> void:
	draw_style_box(_paper, Rect2(-_half, -HEIGHT - 6.0, _half * 2.0, HEIGHT))
	draw_colored_polygon(PackedVector2Array([Vector2(-6, -8), Vector2(6, -8), Vector2(0, 1)]), EDGE)
	draw_colored_polygon(PackedVector2Array([Vector2(-4.5, -9), Vector2(4.5, -9), Vector2(0, -2)]), PAPER)
	draw_string(_font, Vector2(-_half + 25.0, -HEIGHT * 0.5 - 6.0 + FONT_SIZE * 0.36), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, INK)
	var center := Vector2(-_half + 14.5, -HEIGHT * 0.5 - 6.0)
	match _icon:
		"drop":
			var shape := PackedVector2Array([center + Vector2(0, -7.5)])
			for step: int in 13:
				shape.append(center + Vector2(0, 1.6) + Vector2.from_angle(-0.5 + step * (PI + 1.0) / 12.0) * 5.0)
			draw_colored_polygon(shape, Color("3fa7d6"))
			draw_circle(center + Vector2(-1.8, 2.2), 1.3, Color("bfeaff"), true, -1.0, true)
		"paw":
			draw_set_transform(center + Vector2(0, 2.6), 0.0, Vector2(1.2, 1.0))
			draw_circle(Vector2.ZERO, 3.6, Color("d9743a"), true, -1.0, true)
			draw_set_transform(Vector2.ZERO)
			for toe: Vector2 in [Vector2(-5.2, -1.4), Vector2(-1.9, -4.6), Vector2(1.9, -4.6), Vector2(5.2, -1.4)]:
				draw_circle(center + toe, 1.75, Color("d9743a"), true, -1.0, true)
		"pine":
			draw_rect(Rect2(center + Vector2(-1.2, 4), Vector2(2.4, 3.2)), Color("8a5a33"))
			for floor_index: int in 3:
				var wide := 3.2 + floor_index * 1.3
				var top := -7.5 + floor_index * 3.2
				draw_colored_polygon(PackedVector2Array([center + Vector2(0, top), center + Vector2(wide, top + 5.2), center + Vector2(-wide, top + 5.2)]), Color("4f9a45"))
