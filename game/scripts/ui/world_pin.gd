class_name WorldPin
extends Node2D
## "É aqui": o alfinete azul que quica no lugar para onde o jogo leva a pessoa. A ponta fica na origem (a âncora);
## `ground_offset` leva a sombra e as argolas de luz para o chão de verdade daquela coisa.
## Mesma família da flor de novidade e do montinho (`Marks`).

const HEIGHT := 92.0  # na tela, da ponta ao alto
const ART := Vector2(209.0, 246.0)
const TIP := Vector2(104.5, 238.0)  # a ponta azul no desenho
const WINDOW := Vector2(104.5, 103.0)  # o meio da janela creme
const ICON := 31.0
const BEAT := 1.15
const JUMP := 17.0
const RING := 40.0

var texture: Texture2D:
	set(value):
		texture = value
		if _body != null: _body.queue_redraw()
var ground_offset := Vector2.ZERO:
	set(value):
		if value == ground_offset: return
		ground_offset = value
		if _pulse != null: _pulse.queue_redraw()
var _elapsed := 0.0
var _body := Node2D.new()
var _pulse := Node2D.new()


## O alfinete é desenhado uma vez; quicar só move e amassa o `_body`. Quem redesenha é o chão (`_pulse`).
func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_body.draw.connect(_draw_body)
	_pulse.draw.connect(_draw_pulse)
	add_child(_pulse)
	add_child(_body)
	set_process(not Motion.reduced)
	if not Motion.reduced:
		_pose(0.0)


func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	_elapsed += delta
	_pose(_elapsed)
	_pulse.queue_redraw()


## Chega caindo do alto, bate no chão e segue quicando.
func _pose(time: float) -> void:
	const DROP := 0.32
	var lift := 0.0
	var squash := 0.0
	if time < DROP:
		var fall := time / DROP
		lift = 90.0 * (1.0 - fall * fall)
		squash = -0.14
		_body.modulate.a = minf(fall * 3.0, 1.0)
	else:
		_body.modulate.a = 1.0
		var u := fmod(time - DROP, BEAT) / BEAT
		if u < 0.16:
			squash = 0.2 * sin(u / 0.16 * PI)
		elif u < 0.86:
			var air := (u - 0.16) / 0.7
			lift = JUMP * 4.0 * air * (1.0 - air)
			squash = -0.07 * sin(air * PI)
	_body.position.y = -lift
	_body.scale = Vector2(1.0 + squash, 1.0 - squash)


func _draw_pulse() -> void:
	var near := clampf(1.0 + _body.position.y / 90.0, 0.35, 1.0)
	_pulse.draw_set_transform(ground_offset, 0.0, Vector2(1.0, 0.4))
	_pulse.draw_circle(Vector2.ZERO, 17.0 * near, Color(0.16, 0.08, 0.02, 0.3 * near))
	_pulse.draw_set_transform(Vector2.ZERO)
	if Motion.reduced:
		Marks.ripple(_pulse, ground_offset, RING * 0.75, Color(1, 1, 1, 0.9), 4.0)
		return
	if _elapsed < 0.32:
		return
	for i in 2:
		var u := fmod(_elapsed - 0.32 + i * 0.22, BEAT) / BEAT
		var open := 1.0 - pow(1.0 - u, 2.2)
		var color := Color("16b4de") if i == 1 else Color.WHITE
		Marks.ripple(_pulse, ground_offset, lerpf(12.0, RING, open), Color(color, 1.0 - u * u), lerpf(6.0, 2.0, u))


func _draw_body() -> void:
	var factor := HEIGHT / ART.y
	_body.draw_texture_rect(Marks.art("pin_blue"), Rect2(-TIP * factor, ART * factor), false)
	if texture:
		_body.draw_texture_rect(texture, UiKit.fit_rect(texture, (WINDOW - TIP) * factor, ICON), false)


static func destination_icon(world: String, action: String) -> Texture2D:
	if action.begins_with("npc:"):
		return ProgressionUi.npc_portrait(action.trim_prefix("npc:"))
	if action.begins_with("buy:"):
		return UiKit.ui_icon(str(Database.progression.upgrades.get(action.trim_prefix("buy:"), {}).get("icon", "")))
	if action == "plot" or action.begins_with("plot:"):
		return UiKit.ui_icon("action_water")
	if action == "find": return Marks.art("paw")
	return UiKit.ui_icon(str(Database.worlds.get(world, {}).get("places", {}).get(action.trim_prefix("place:"), {}).get("icon", "tab_map")))
