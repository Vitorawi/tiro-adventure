class_name BagTiro
extends Control
## O Tiro que vem correndo ver a coisa escolhida na Mochila: corre, senta, dá um pulinho, estende a pata, mastiga e volta
## correndo. A origem é o chão entre as patas. O pensamento ao lado mostra o que a comida dá.

const RUN := "res://assets/sprites/ui/yard/anim/run_%d.png"
const JUMP := "res://assets/sprites/ui/yard/anim/jump_%d.png"
const SIT := "res://assets/sprites/ui/trick/anim/paw_%d.png"
const HEIGHT := 92.0
const AWAY := -56.0
const HOME := 76.0
const FRAME := 0.062
const PAW: Array[int] = [1, 2, 3, 4, 5, 5, 5, 3, 1, 0]
const JUMPS: Array[int] = [0, 1, 2, 3, 4, 5, 0]

static var _frames: Dictionary = {}

var here := false
var away := AWAY    # de onde ele entra (fora da tela, também nas largas)
var _anim := HomeAnim.new()
var _body := Control.new()
var _art := TextureRect.new()
var _think := Panel.new()
var _thoughts := HBoxContainer.new()
var _mode := ""      # "", "run", "jump", "paw"
var _step := 0
var _time := 0.0


func _init() -> void:
	name = "BagTiro"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visible = false
	add_child(_anim)
	_body.name = "TiroBody"
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)
	MissionBalloon._picture(_art, _body, "TiroArt")
	_art.stretch_mode = TextureRect.STRETCH_SCALE
	var cloud := UiKit.surface(Color.WHITE, 21)
	cloud.border_color = Color("6a3214")
	cloud.set_border_width_all(2)
	cloud.shadow_color = Color(0.27, 0.11, 0.02, 0.3)
	cloud.shadow_size = 4
	cloud.shadow_offset = Vector2(0.0, 3.0)
	_think.name = "TiroThought"
	_think.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_think.add_theme_stylebox_override("panel", cloud)
	_think.visible = false
	add_child(_think)
	_thoughts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_thoughts.add_theme_constant_override("separation", 3)
	_think.add_child(_thoughts)
	set_process(false)


static func frame(pattern: String, index: int) -> Texture2D:
	var path := pattern % index
	if not _frames.has(path):
		_frames[path] = load(path)
	return _frames[path]


## Traz um quadro que ainda falta. Falso = estão todos.
static func warm() -> bool:
	for path: String in paths():
		if not _frames.has(path):
			_frames[path] = load(path)
			return true
	return false


static func paths() -> Array[String]:
	var result: Array[String] = []
	for pattern: String in [RUN, SIT, JUMP]:
		for i in 6:
			result.append(pattern % i)
	return result


static func release() -> void:
	_frames.clear()


func _put(pattern: String, index: int) -> void:
	var texture := frame(pattern, index)
	var tall := HEIGHT if pattern == SIT else HEIGHT * 0.92
	var wide := texture.get_width() * tall / texture.get_height()
	_art.texture = texture
	_art.size = Vector2(wide, tall)
	_art.position = Vector2(-wide / 2.0, -tall)


func come(done := Callable()) -> void:
	here = true
	visible = true
	_body.scale = Vector2.ONE
	_play("run")
	_anim.run(&"way", 430.0, func(p: float) -> void: _body.position = Vector2(lerpf(away, HOME, p), 0.0), HomeAnim.EASE_OUT, 90.0, func() -> void:
		_rest()
		_squash(320.0)
		if done.is_valid():
			done.call())


func leave() -> void:
	if not here:
		return
	here = false
	think([])
	_play("run")
	_body.scale = Vector2(-1.0, 1.0)
	var from := _body.position.x
	_anim.run(&"way", 260.0, func(p: float) -> void: _body.position = Vector2(lerpf(from, away, p), 0.0), HomeAnim.EASE_IN, 0.0, gone)


func gone() -> void:
	_anim.stop(&"way")
	_mode = ""
	here = false
	visible = false
	_think.visible = false
	set_process(false)


func hop() -> void:
	if here and _mode != "run":
		_play("jump")


func paw() -> void:
	if here and _mode != "run":
		_play("paw")


func chew() -> void:
	_rest()
	_anim.run(&"squash", 640.0, func(p: float) -> void:
		_body.scale = HomeAnim.keys([0.0, 0.2, 0.4, 0.6, 0.8, 1.0], [Vector2.ONE, Vector2(1.09, 0.92), Vector2(0.95, 1.05), Vector2(1.09, 0.92), Vector2(0.95, 1.05), Vector2.ONE], p))


## A boca, na tela: para onde a comida voa.
func mouth() -> Vector2:
	return get_global_transform() * (_body.position + Vector2(8.0, -HEIGHT * 0.62))


func _squash(ms: float) -> void:
	_anim.run(&"squash", ms, func(p: float) -> void: _body.scale = BagCell.squash(p))


func _play(mode: String) -> void:
	if Motion.reduced and mode != "run":
		_rest()
		return
	_mode = mode
	_step = 0
	_time = 0.0
	_put({"run": RUN, "jump": JUMP, "paw": SIT}[mode], 0 if mode != "paw" else PAW[0])
	set_process(true)


func _rest() -> void:
	_mode = ""
	_body.position.y = 0.0
	_put(SIT, 0)
	set_process(false)


func _process(delta: float) -> void:
	_time += delta
	while _time >= FRAME and _mode != "":
		_time -= FRAME
		_step += 1
		match _mode:
			"run":
				_put(RUN, _step % 6)
			"jump":
				if _step >= JUMPS.size() - 1:
					_rest()
				else:
					_put(JUMP, JUMPS[_step])
			"paw":
				if _step >= PAW.size():
					_rest()
				else:
					_put(SIT, PAW[_step])
	if _mode == "jump":
		_body.position.y = -26.0 * sin(PI * clampf((_step + _time / FRAME) / (JUMPS.size() - 1), 0.0, 1.0))


## O que a comida dá, num pensamento: [[ícone, "+40"]]. Vazio = nada.
func think(effects: Array) -> void:
	if effects.is_empty():
		if _think.visible:
			_anim.run(&"think", 140.0, func(p: float) -> void: _think.modulate.a = 1.0 - p, HomeAnim.EASE, 0.0, func() -> void: _think.visible = false)
		return
	for child: Node in _thoughts.get_children():
		_thoughts.remove_child(child)
		child.queue_free()
	var wide := 16.0
	for pair: Array in effects:
		var icon := UiKit.icon(pair[0], 26)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_thoughts.add_child(icon)
		var label := HomeUi.text(_thoughts, str(pair[1]), Rect2(), 16)
		label.custom_minimum_size.x = ceilf(HomeText.width_of(label.text, 16)) + 2.0
		wide += 26.0 + label.custom_minimum_size.x + 6.0
	_thoughts.position = Vector2(9.0, 0.0)
	_thoughts.size = Vector2(wide - 16.0, 42.0)
	_think.size = Vector2(wide, 42.0)
	_think.position = Vector2(12.0, -HEIGHT - 52.0)
	_think.pivot_offset = Vector2(wide * 0.45, 56.0)
	_think.visible = true
	_anim.run(&"think", 300.0, func(p: float) -> void:
		_think.modulate.a = minf(1.0, p * 2.0)
		_think.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.65, 1.0], [0.3, 1.08, 1.0], p)), HomeAnim.EASE_OUT)
