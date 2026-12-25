class_name MissionRoad
extends Control
## A trilha do capítulo (344×58): o balão da faixa, um ossinho por passo, o Tirinho em cima e a caixinha no fim.
## Capítulo comprido (mais de 9 passos) mostra sete e anda junto.

signal box_tapped
signal arrived  # o Tirinho chegou ao ossinho novo

const SIZE := Vector2(344.0, 58.0)
const DIR := "res://assets/sprites/ui/missions/"
const BONE := preload(DIR + "road_bone.png")
const BONE_OFF := preload(DIR + "road_bone_off.png")
## O Tirinho troca de quadro o tempo todo: os nove ficam na memória.
const FRAMES: Array[Texture2D] = [preload(DIR + "mini_0.png"), preload(DIR + "mini_1.png"), preload(DIR + "mini_2.png"),
	preload(DIR + "mini_3.png"), preload(DIR + "mini_4.png"), preload(DIR + "mini_5.png"), preload(DIR + "mini_6.png"),
	preload(DIR + "mini_7.png"), preload(DIR + "mini_8.png")]
const LINE_COLOR := Color("dcbf92")
const DONE_COLOR := Color("ffb92e")
const LONG := 9
const SEEN := 7
const SPAN := 216.0
const FIRST_X := 32.0
const LANE := Rect2(3.0, 0.0, 276.0, 58.0)
const BONE_Y := 29.0
const MINI := Vector2(50.0, 42.7)
const MINI_Y := -39.0
const GIFT := Rect2(284.5, 8.0, 48.0, 43.4)
const WAG := [0.3, 0.17]  # quadro 0 e quadro 1
const HOP_EVERY := 1.5
const TELL := 1.9
const STEP := 0.082  # um quadro do Tirinho andando (3 a 8)
## As pontas somem (18 px de um lado, 24 do outro), em coordenadas do recorte.
const FADE := "shader_type canvas_item;
uniform float shift = 0.0;
uniform bool fading = false;
varying float lane_x;
void vertex() { lane_x = VERTEX.x + shift; }
void fragment() { if (fading) COLOR.a *= clamp((lane_x - 2.0) / 18.0, 0.0, 1.0) * clamp((262.0 - lane_x) / 24.0, 0.0, 1.0); }"

var _anim := HomeAnim.new()
var _fade := Shader.new()
var _balloon := NinePatchRect.new()
var _lane := Control.new()
var _line := Panel.new()
var _walked := Panel.new()
var _bones: Array[TextureRect] = []
var _mini: TextureRect
var _gift: Button
var _gift_art: Control
var _tag: Panel
var _tag_text: Label
var _state: Array = []  # [capítulo, feitos, total, caixinha]
var _clock := 0.0
var _hop := 0.0
var _wag := 0
var _telling := 0.0
var _mood := "wag"  # "wag" (parado, abanando), "walk" ou "proud" (capítulo completo)
var _landed := Callable()  # o ossinho ainda está no ar


func _init() -> void:
	name = "MissionRoad"
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_fade.code = FADE
	add_child(_anim)
	_balloon.name = "RoadBalloon"
	_balloon.texture = HomeUi.tex("nova_strip")
	for side: String in ["left", "right", "top", "bottom"]:
		_balloon.set("patch_margin_" + side, SpeakerStrip.BALLOON_MARGIN)
	_balloon.scale = Vector2.ONE / 3.0
	_balloon.position = -Vector2.ONE * SpeakerStrip.BALLOON_PAD
	_balloon.size = (SIZE + Vector2.ONE * SpeakerStrip.BALLOON_PAD * 2.0) * 3.0
	_balloon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_balloon)
	_lane.name = "Lane"
	_lane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lane.clip_contents = true
	_lane.position = LANE.position
	_lane.size = LANE.size
	add_child(_lane)
	for panel: Panel in [_line, _walked]:
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_theme_stylebox_override("panel", UiKit.surface(LINE_COLOR if panel == _line else DONE_COLOR, 3))
		panel.material = _material()
		_lane.add_child(panel)
	_mini = _picture(self, "Mini", Rect2(Vector2.ZERO, MINI))
	_mini.texture = FRAMES[0]
	_gift = Button.new()
	_gift.name = "RoadBox"
	_gift.focus_mode = Control.FOCUS_NONE
	_gift.position = Vector2(283.0, -12.0)
	_gift.size = Vector2(52.0, 65.0)
	for style: String in ["normal", "hover", "disabled", "focus", "pressed", "hover_pressed"]:
		_gift.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	_gift.pressed.connect(_on_box)
	add_child(_gift)
	_gift_art = Control.new()
	_gift_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gift_art.position = GIFT.position - _gift.position
	_gift_art.size = GIFT.size
	_gift_art.pivot_offset = Vector2(GIFT.size.x / 2.0, GIFT.size.y * 0.96)
	_gift.add_child(_gift_art)
	var shadow := _picture(_gift_art, "Shadow", Rect2(Vector2(0.0, 3.0), GIFT.size))
	shadow.self_modulate = Color(0.27, 0.11, 0.02, 0.35)
	var art := _picture(_gift_art, "Art", Rect2(Vector2.ZERO, GIFT.size))
	for picture: TextureRect in [shadow, art]:
		picture.texture = load(DIR + "gift.png")
	_tag = HomeUi.patch(self, Rect2(15.0, 48.0, 60.0, 19.0), Palette.WOOD_INK, 10)
	_tag.name = "RoadTag"
	_tag_text = HomeUi.text(_tag, "", Rect2(), 13, Palette.WOOD_CREAM, Palette.WOOD_INK, 0, "RoadName")
	set_process(false)


func _ready() -> void:
	visibility_changed.connect(func() -> void: set_process(is_visible_in_tree() and not Motion.reduced))


func _material() -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = _fade
	return result


func _picture(host: Control, node_name: String, rect: Rect2) -> TextureRect:
	var result := TextureRect.new()
	result.name = node_name
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.position = rect.position
	result.size = rect.size
	host.add_child(result)
	return result


## `chapter` <= 0: a história acabou (todos os ossinhos cheios).
func set_road(chapter: int, have: int, need: int, box: bool) -> void:
	var state := [chapter, have, need, box]
	if state == _state:
		return
	var fresh := _state.is_empty() or int(_state[0]) != chapter
	settle()
	_state = state
	_telling = 0.0
	_mood = "wag"
	_gift_art.visible = true
	_put()
	if fresh and is_visible_in_tree():
		enter()


## O balão pode ser mais largo que a trilha (a faixa cresce com a tela): ela fica no meio dele.
func set_balloon(width: float) -> void:
	var wide := maxf(width, SIZE.x)
	_balloon.position.x = -SpeakerStrip.BALLOON_PAD - (wide - SIZE.x) / 2.0
	_balloon.size.x = (wide + SpeakerStrip.BALLOON_PAD * 2.0) * 3.0


func _put() -> void:
	var need := _need()
	var have := need if int(_state[0]) <= 0 else clampi(int(_state[1]), 0, need)
	var long := need > LONG
	var gap := _gap()
	var px := 33.0 if need < 2 else minf(33.0, gap - 4.0)
	var at := func(i: int) -> float: return _bone_x(i, have)
	while _bones.size() < need:
		var bone := _picture(_lane, "Bone_%d" % _bones.size(), Rect2())
		bone.material = _material()
		_bones.append(bone)
	for i in _bones.size():
		var bone := _bones[i]
		bone.visible = i < need
		if not bone.visible:
			continue
		bone.texture = BONE if i < have else BONE_OFF
		bone.position = Vector2(float(at.call(i)) - px / 2.0, BONE_Y - px / 2.0) - LANE.position
		bone.size = Vector2(px, px)
		bone.pivot_offset = bone.size / 2.0
		bone.scale = Vector2.ONE
		bone.set_meta("done", i < have)
		_shade(bone, long)
	var left: float = at.call(0)
	_line.position = Vector2(left, 26.0) - LANE.position
	_line.size = Vector2(maxf(0.0, float(at.call(need - 1)) - left), 6.0)
	_walked.position = _line.position
	_walked.size = Vector2(maxf(0.0, have - 1) * gap, 6.0)
	_walked.visible = have > 1
	for panel: Panel in [_line, _walked]:
		_shade(panel, long)
	_mini.position = Vector2(_mini_x(have), MINI_Y)
	_name_tag(_chapter_name())


func _need() -> int:
	return maxi(1, int(_state[2]) if int(_state[2]) > 0 else LONG)


func _gap() -> float:
	var seen := mini(_need(), SEEN) if _need() > LONG else _need()
	return 0.0 if seen < 2 else SPAN / (seen - 1)


## Capítulo comprido: quantos ossinhos já saíram pela esquerda.
func _off(have: int) -> int:
	return clampi(have - 4, 0, _need() - SEEN) if _need() > LONG else 0


func _bone_x(index: int, have: int) -> float:
	return 40.0 if _need() < 2 else FIRST_X + _gap() * (index - _off(have))


## Em cima do último ossinho cheio.
func _mini_x(have: int) -> float:
	return maxf(2.0, _bone_x(have - 1, have) - 27.0)


func _shade(node: Control, fading: bool) -> void:
	var paint := node.material as ShaderMaterial
	paint.set_shader_parameter("shift", node.position.x)
	paint.set_shader_parameter("fading", fading)


func _chapter_name() -> String:
	return "História completa" if int(_state[0]) <= 0 else "Capítulo %d" % int(_state[0])


func _name_tag(value: String) -> void:
	_tag_text.text = value
	_tag.size = Vector2(HomeText.width_of(value, 13) + 16.0, 19.0)
	_tag.pivot_offset = _tag.size / 2.0
	_tag_text.size = _tag.size


## Os ossinhos saltam, a caixinha chega e o Tirinho aparece.
func enter() -> void:
	_anim.stop(&"fold")
	for piece: CanvasItem in [_lane, _mini, _gift, _tag]:
		piece.modulate.a = 1.0
	var order := 0
	for bone: TextureRect in _bones:
		if bone.visible:
			_pop(bone, 260.0, order * 32.0)
			order += 1
	_pop(_gift_art, 340.0, 200.0)
	_anim.run(_mini, 200, func(p: float) -> void: _mini.modulate.a = p, HomeAnim.EASE_OUT, 120.0)


# --- O passo -----------------------------------------------------------------------

## O próximo ossinho chega voando e o Tirinho anda até ele. `from` = onde o ossinho está agora, na tela; `own` = é o
## próprio desenho grande que sai do lugar (quem chama esconde o original). Protótipo: `step`.
func step(fx: MissionFx, from: Rect2, own: bool, slow: float = 1.0) -> void:
	settle()
	var index := int(_state[1])
	if index >= _need():
		arrived.emit()
		return
	var bone := _bones[index]
	var place := bone.get_global_rect().get_center()
	_landed = _land.bind(fx, index, place, slow)
	if own:
		fx.launch(BONE, from, place, 600.0 * slow, 40.0, _on_landed)
	else:
		fx.fly(BONE, from.get_center(), place, 40.0, 600.0 * slow, 46.0, _on_landed)


func _on_landed() -> void:
	if not _landed.is_valid():
		return
	var land := _landed
	_landed = Callable()
	land.call()


func _land(fx: MissionFx, index: int, place: Vector2, slow: float) -> void:
	var bone := _bones[index]
	bone.texture = BONE
	bone.set_meta("done", true)
	_anim.run(bone, 360, func(p: float) -> void:
		bone.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.35, 0.7, 1.0], [1.0, 1.22, 0.95, 1.0], p)))
	fx.sparks(place, 7, 40.0)
	Haptics.tap()
	var from := _mini.position.x
	var before := _off(index)
	_state[1] = index + 1
	var to := _mini_x(index + 1)
	# Capítulo comprido: a trilha anda junto.
	var shift := (_off(index + 1) - before) * _gap()
	var moving: Array[Control] = [_line, _walked]
	moving.append_array(_bones)
	var places: Array[float] = []
	for node: Control in moving:
		places.append(node.position.x)
	var reach := _walked.size.x
	_walked.visible = index > 0
	_mood = "walk"
	_wag = 3
	_clock = 0.0
	_mini.texture = FRAMES[_wag]
	_anim.run(&"walk", 720.0 * slow, func(p: float) -> void:
		_mini.position.x = lerpf(from, to, p)
		_walked.size.x = lerpf(reach, index * _gap(), p)
		if shift > 0.0:
			for i in moving.size():
				moving[i].position.x = places[i] - shift * p
				_shade(moving[i], true), HomeAnim.LINEAR, 0.0, _arrive)


func _arrive() -> void:
	_mood = "wag"
	_wag = 0
	_clock = 0.0
	_mini.texture = FRAMES[0]
	_put()
	_anim.run(_mini, 300, func(p: float) -> void:
		_mini.position.y = MINI_Y + float(HomeAnim.keys([0.0, 0.4, 1.0], [0.0, -9.0, 0.0], p)))
	arrived.emit()


## Termina já o passo que estiver no meio, sem festa (a tela mudou).
func settle() -> void:
	if _landed.is_valid():
		_landed = Callable()
		_state[1] = mini(int(_state[1]) + 1, _need())
		_arrive()
	elif _anim.busy(&"walk"):
		_anim.stop(&"walk")
		_arrive()


## As peças somem e o balão fica: a faixa vai falar no lugar da trilha.
func fold() -> void:
	settle()
	_anim.run(&"fold", 150, func(p: float) -> void:
		for piece: CanvasItem in [_lane, _mini, _gift, _tag]:
			piece.modulate.a = 1.0 - p, HomeAnim.EASE_IN)


## Peito estufado: o capítulo está completo.
func proud() -> void:
	_mood = "proud"
	_mini.texture = FRAMES[2]


## A caixinha pula, chamando.
func hop_gift() -> void:
	_anim.run(&"shake", 380, func(p: float) -> void:
		_gift_art.position.y = GIFT.position.y - _gift.position.y + float(HomeAnim.keys([0.0, 0.3, 0.6, 1.0], [0.0, -7.0, 0.0, 0.0], p))
		_gift_art.rotation_degrees = float(HomeAnim.keys([0.0, 0.3, 0.6, 1.0], [0.0, -6.0, 5.0, 0.0], p)))


func gift_rect() -> Rect2:
	return _gift_art.get_global_transform() * Rect2(Vector2.ZERO, GIFT.size)


## A caixinha saiu daqui para o meio da tela.
func hide_gift() -> void:
	_gift_art.visible = false


func _pop(target: Control, ms: float, delay: float) -> void:
	_anim.run(target, ms, func(p: float) -> void:
		target.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.7, 1.0], [0.0, 1.16, 1.0], p)), HomeAnim.EASE_OUT, delay)


func _on_box() -> void:
	_anim.run(&"shake", 320, func(p: float) -> void:
		_gift_art.rotation_degrees = float(HomeAnim.keys([0.0, 0.33, 0.66, 1.0], [0.0, -7.0, 7.0, 0.0], p)))
	if _state.is_empty():
		return
	if bool(_state[3]) or int(_state[0]) <= 0:  # depois do último capítulo ela abre o livro da história
		box_tapped.emit()
		return
	var left := int(_state[2]) - int(_state[1])
	if left <= 0:
		return
	_name_tag("Faltam %d passos" % left if left > 1 else "Falta 1 passo")
	_anim.run(_tag, 260, func(p: float) -> void:
		_tag.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.35, 0.7, 1.0], [1.0, 1.22, 0.95, 1.0], p)))
	_telling = TELL
	set_process(true)


func _process(delta: float) -> void:
	if _telling > 0.0:
		_telling -= delta
		if _telling <= 0.0:
			_name_tag(_chapter_name())
	if Motion.reduced or not is_visible_in_tree():
		set_process(_telling > 0.0)
		return
	_clock += delta
	if _mood == "walk":
		if _clock >= STEP:
			_clock -= STEP
			_wag = 3 if _wag >= 8 else _wag + 1
			_mini.texture = FRAMES[_wag]
	elif _mood == "wag" and _clock >= float(WAG[mini(_wag, 1)]):
		_clock = 0.0
		_wag = 1 - mini(_wag, 1)
		_mini.texture = FRAMES[_wag]
	if _state.size() == 4 and bool(_state[3]):
		_hop += delta
		if _hop >= HOP_EVERY:
			_hop = 0.0
			hop_gift()
