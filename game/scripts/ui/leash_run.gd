class_name LeashRun
extends LeashWalk
## Passear junto de plataforma (plano "passeio_plataforma", etapa B): a tela do percurso de `LeashCourse`. Reaproveita da
## `LeashWalk` o abrir/fechar, o X com confirmação, a aba que pergunta, a faixa de nível e os botões; o resto é daqui.
## A corrida anda em passo fixo de 1/60 (`LeashCourse.Run`) e o desenho é interpolado entre os dois últimos passos.
## Pular = apertar/soltar (segurar vai mais alto); Agachar = segurar. Nada para o mundo.
## Nós: `LeashSky`, `LeashMid`, `LeashLawn`, `LeashWorld` (`LeashTiro`, `LeashLais`, `LeashLine`, `LeashBubble`, camadas
## `Layer_*`), `LeashStage` (faixa de nível e `LeashSay`), `LeashProgress`, `LeashScore` (`TreatCount`,
## `Bone_0..2`, `Paw_0..2` (medalhas que enchem), `PawBar` (só dado), `Power_*`, `ScentPaws`), `LeashCombo`, `LeashHint`, `LeashFinish`, `PadDuck`, `PadJump`,
## `LeashConfirm`. API de teste: `manual`, `tick`, `jump_press`, `jump_release`, `duck_press`, `duck_release`, `run`,
## `world_data()`, `hint_active()`.

const WorldScript := preload("res://scripts/ui/leash_run_world.gd")
const TutorialScript := preload("res://scripts/ui/leash_run_tutorial.gd")
const COURSE_DIR := "res://assets/sprites/ui/leash/course/"
const TIRO_AT := 122.0        # u da borda esquerda até o Tiro (a Laís aparece inteira atrás)
const GROUND_ABOVE_PADS := 14.0
## Interface (05_INTERFACE.md): medidas na tela 360, multiplicadas por `_ui_k()` (até 1,25).
const HUD_DIR := "res://assets/sprites/ui/leash/hud/"
const MARGIN := 12.0
const PAD_SIDE := 112.0
const PAD_CENTER := 74.0      # da borda lateral ao centro do botão
const PAD_BOTTOM := 20.0      # folga sob os botões (barrinha do celular)
const TOUCH_ABOVE := 24.0
const HEAD_CROP := Rect2(162.0, 44.0, 128.0, 128.0)  # cabeça dentro de tiro_run_0
const PLATE_H := 36.0
const CREAM := Color("fcefd6")
const CREAM_EDGE := Color("8a4a12")
const INTRO_SECONDS := 0.3
const CAM_RISE := 235.0
const CAM_MAX := 90.0
const HINT_SECONDS := 1.3
const HINT_SPEED := 0.35
const ENDING_SECONDS := 1.35
const STEP := 1.0 / 60.0
## Mecânicas novas sem frase em `leash_course.json → texts.hints`.
const EXTRA_HINTS := {"bee": "Abelhão! Veja a altura dele!", "cracked": "Tábua rachada! Não pare nela!"}
const HUD_ROW_B := 134.0      # frase OU dica (uma de cada vez), abaixo das três linhas do placar

var run: LeashCourse.Run

var _tut: Control              # o treino (`leash_run_tutorial.gd`); nulo no passeio de verdade
var _w: Dictionary = {}
var _course: Dictionary = {}
var _par := 1
var _cuts: Array = [0.25, 0.5]   # frações do par para a 2ª e a 3ª patinha neste nível
var _acc := 0.0
var _prev_x := 0.0
var _prev_y := 0.0
var _prev_t := 0.0
var _cam_y := 0.0
var _cam_x := -TIRO_AT
var _view := Vector3.ZERO    # x, y, t interpolados do último quadro
var _ground := 534.0
var _hint_left := 0.0
var _hint_wait := 0.0
var _say_left := 0.0
var _combo_left := 0.0
var _shake := 0.0
var _ending := 0.0
var _hud_treats := -1
var _hud_bones := -1
var _hud_paws := -1
var _hud_fill := -1.0
var _hud_powers := ""
var _hud_trail := -1
var _track_at := -1.0
var _bone_marks: Array = []   # [fração do caminho, índice do acontecimento]
var _rail: StyleBoxFlat
var _rail_fill: StyleBoxFlat
var _glow_kind := ""
var _trail_puffs: Dictionary = {}  # trilha -> x da primeira patinha e do montinho

var _sky: Node2D
var _mid: Node2D
var _lawn: Node2D
var _world: Node2D
var _glow: Panel
var _combo: Label
var _badge: Control
var _badge_label: Label
var _badge_mult := 1
var _badge_frac := 0.0
var _badge_chain := 0
var _flying: Array[Dictionary] = []   # ossos a caminho do placar
var _pending: Array = []              # frase que espera a dica sair
var _record_done := false
var _seen_hints: Array[String] = []  # gravadas só no fim: gravar no meio da corrida travava um quadro
var _say_tween: Tween
var _treat_label: Label
var _bone_icons: Array[TextureRect] = []
var _paw_icons: Array[TextureRect] = []
var _power_icons: Dictionary = {}
var _scent_row: Control
var _scent_icons: Array[TextureRect] = []
var _bar_fill: ColorRect
var _bar_back: Panel
var _dog: Control            # rosto do Tiro no aro, sobre o trilho
var _head_tex: Texture2D
var _head_src := Rect2()
var _finish_art: TextureRect
var _medal_fill: Control     # a próxima medalha enchendo de baixo para cima
var _medal_fill_art: TextureRect
var _plates: Array[Rect2] = []  # plaquinhas creme (coordenadas do `LeashScore`)
var _line3 := Rect2()
var _pad_state: Dictionary = {}  # botão -> código do desenho atual (só redesenha quando muda)
var _scaring := false
var _scare_t0 := 0.0
var _scare_t1 := 1.0
var _scare_from := -1.0      # quando o Agachar foi apertado durante o susto


func _ready() -> void:
	_rules = Database.leash
	_course = Database.leash_course
	_game = _rules.get("game", {})
	_texts = _rules.get("texts", {})
	_block = GameState.walk_def(route).get("leash", {})
	_events = plan.get("events", [])
	_w = LeashCourse.world(plan)
	run = LeashCourse.new_run(plan, _w)
	_prev_y = run.y
	_duration = float(_w.seconds)
	_training = bool(plan.get("training", false))
	_arrival = _training and not GameState.leash_training_done()
	_tutorial = false
	for i in _events.size():
		_ev[i] = {"phase": "wait"}
	_best_score = 0 if _training else GameState.leash_record(route)
	_par = maxi(1, LeashCourse.par(plan))
	_cuts = LeashCourse.paw_thresholds(plan)
	for puff: Dictionary in _w.puffs:
		if not _trail_puffs.has(int(puff.trail)):
			_trail_puffs[int(puff.trail)] = [float(puff.x), 0.0]
	for dig: Dictionary in _w.digs:
		if _trail_puffs.has(int(dig.trail)):
			_trail_puffs[int(dig.trail)][1] = float(dig.x)
	_live = {"score": 0, "max_score": _par, "max_combo": 0}
	_view = Vector3(run.x, run.y, 0.0)
	_cam_x = run.x - TIRO_AT
	for bone: Dictionary in _w.bones:
		for chunk: Dictionary in _w.chunks:
			if float(bone.x) >= float(chunk.x0) and float(bone.x) < float(chunk.x1):
				var at := lerpf(float(chunk.t0), float(chunk.t1), (float(bone.x) - float(chunk.x0)) / (float(chunk.x1) - float(chunk.x0)))
				_bone_marks.append([at / _duration, int(bone.event)])
	_rail = _box_style(Palette.WOOD_CREAM, 6, Palette.WOOD_INK, 2)
	_rail_fill = _box_style(Palette.HONEY, 4)
	_build()
	if _training:
		_build_training()
	set_process(not manual)
	set_process_input(true)
	set_process_unhandled_key_input(true)
	_layout()
	_apply_view(0.0)
	_clear_notice.call_deferred()
	_level_banner.call_deferred()


func world_data() -> Dictionary:
	return _w


# --- Montagem ------------------------------------------------------------------------------------------------------

func _build() -> void:
	z_index = 4
	z_as_relative = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	texture_filter = SOFT
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sky = _layer("LeashSky", _paint_sky)
	_mid = _layer("LeashMid", _paint_mid)
	_lawn = _layer("LeashLawn", _paint_lawn)
	_world = WorldScript.new()
	_world.name = "LeashWorld"
	add_child(_world)
	_world.set("reduced", Motion.reduced)
	_world.call("setup", run, _w, plan)
	_stage = _node("LeashStage", self)
	_say = FrameCard.pill(" ", null, "neutral", "LeashSay", Callable(), 18)
	_say.hide()
	_stage.add_child(_say)
	_track = _node("LeashProgress", self)
	_track.draw.connect(_draw_track)
	_build_score()
	_combo = StepCardUi.wood("", 32, Palette.HONEY)
	_combo.name = "LeashCombo"
	_combo.theme = HomeUi.theme(28, CREAM_EDGE)
	_combo.add_theme_font_size_override("font_size", 28)
	_combo.add_theme_stylebox_override("normal", _cream_box(20, 14.0, 0.0))
	_combo.hide()
	add_child(_combo)
	_hint = StepCardUi.wood("", 18, Palette.WOOD_INK)
	_hint.name = "LeashHint"
	_hint.theme = HomeUi.theme(18, Palette.WOOD_INK)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_stylebox_override("normal", _cream_box(18, 18.0, 5.0))
	_hint.hide()
	add_child(_hint)
	_finish = BagUi.plain_button(finish_early)
	_finish.name = "LeashFinish"
	_finish.custom_minimum_size = Vector2(FrameCard.TAP, FrameCard.TAP)
	_finish.size = _finish.custom_minimum_size
	_finish_art = _picture(_finish, "Art", _hud_tex("close"), Vector2(2, 2), 40.0)
	add_child(_finish)
	_pad_duck = _node("PadDuck", self)
	_pad_duck.draw.connect(_draw_pad.bind(_pad_duck, "duck"))
	_pad_jump = _node("PadJump", self)
	_pad_jump.draw.connect(_draw_pad.bind(_pad_jump, "jump"))
	_glow = Panel.new()
	_glow.name = "PadGlow"
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.hide()
	add_child(_glow)
	resized.connect(_layout)
	var host := get_parent()
	if host != null and host.has_method("set_row2_blocker"):
		_main = host
		host.call("set_row2_blocker", "leash_walk", true)
		if host.has_method("set_hud_hidden"):
			host.call("set_hud_hidden", "leash_walk", true)
		if host.has_method("set_tabs_hidden"):
			host.call("set_tabs_hidden", "leash_run", true)
	_intro()


## Treino: o véu fica entre o mundo e os textos; o placar do passeio dá lugar às bolinhas das lições.
func _build_training() -> void:
	_tut = TutorialScript.new()
	_tut.call("setup", self)
	add_child(_tut)
	move_child(_tut, _stage.get_index())
	_tut.call("build")
	for child: Node in _score.get_children():
		if child != _scent_row:
			(child as CanvasItem).visible = false
	_score.queue_redraw()


func _layer(node_name: String, painter: Callable) -> Node2D:
	var node := Node2D.new()
	node.name = node_name
	node.texture_filter = SOFT
	node.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	node.draw.connect(painter.bind(node))
	add_child(node)
	return node


func _picture(parent: Control, node_name: String, texture: Texture2D, at: Vector2, side: float) -> TextureRect:
	var rect := TextureRect.new()
	rect.name = node_name
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = SOFT
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.position = at
	rect.size = Vector2(side, side)
	rect.pivot_offset = rect.size * 0.5
	parent.add_child(rect)
	return rect


func _box_style(color: Color, radius: int, border: Color = Color(0, 0, 0, 0), width: int = 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.border_color = border
	box.set_border_width_all(width)
	return box


func _panel(parent: Control, node_name: String, style: StyleBox) -> Panel:
	var panel := Panel.new()
	panel.name = node_name
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	return panel


func _course_tex(name: String) -> Texture2D:
	return _any_tex(COURSE_DIR + name + ".png")


## Placar em plaquinhas creme: biscoitos | ossos do caminho | medalhas; embaixo, as patinhas da trilha e os poderes.
func _build_score() -> void:
	_track.clip_contents = false
	# A cabeça do mesmo Tiro que corre aqui, recortada do quadro da corrida.
	_head_tex = _any_tex(DogArt.walk_path("tiro_run_0"))
	var crop: Array = DogArt.walk_data().get("head", [])
	_head_src = HEAD_CROP if crop.is_empty() else Rect2(float(crop[0]), float(crop[1]), float(crop[2]), float(crop[3]))
	_dog = _node("LeashDog", _track)
	var ring := _picture(_dog, "Ring", _hud_tex("ring"), Vector2.ZERO, 40.0)
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var head := _node("Head", _dog)
	head.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	head.draw.connect(_draw_head.bind(head))
	_score = _node("LeashScore", self)
	_score.draw.connect(_draw_plates)
	_picture(_score, "TreatIcon", _course_tex("treat_0"), Vector2.ZERO, 28.0)
	_treat_label = StepCardUi.wood("0", 20, Palette.WOOD_INK)
	_treat_label.name = "TreatCount"
	_treat_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_score.add_child(_treat_label)
	# O combo aparece junto do Tiro (`LeashCombo`); este nó só guarda o estado.
	_badge = Control.new()
	_badge.name = "ComboBadge"
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.hide()
	_score.add_child(_badge)
	_badge_label = StepCardUi.wood("×1", 17, Palette.WOOD_INK)
	_badge_label.name = "ComboValue"
	_badge.add_child(_badge_label)
	for i in 3:
		_bone_icons.append(_picture(_score, "Bone_%d" % i, _hud_tex("bone_off"), Vector2.ZERO, 30.0))
	for i in 3:
		_paw_icons.append(_picture(_score, "Paw_%d" % i, _hud_tex("medal_off"), Vector2.ZERO, 28.0))
	_medal_fill = _node("MedalFill", _score)
	_medal_fill.clip_contents = true
	_medal_fill_art = _picture(_medal_fill, "Gold", _hud_tex("medal"), Vector2.ZERO, 28.0)
	_bar_back = _panel(_score, "PawBar", _box_style(Color(1, 1, 1, 0.3), 4))
	_bar_back.hide()
	_bar_fill = ColorRect.new()
	_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_back.add_child(_bar_fill)
	for id: String in ["magnet", "bandana", "turbo"]:
		var icon := _picture(_score, "Power_" + id, _course_tex("power_" + id), Vector2.ZERO, 26.0)
		icon.hide()
		_power_icons[id] = icon
	_scent_row = Control.new()
	_scent_row.name = "ScentPaws"
	_scent_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_score.add_child(_scent_row)
	for i in 5:
		_scent_icons.append(_picture(_scent_row, "Scent_%d" % i, _hud_tex("paw_off"), Vector2(i * 23, 4), 22.0))
	_scent_row.hide()


func _hud_tex(name: String) -> Texture2D:
	return _any_tex(HUD_DIR + name + ".png")


func _ui_k() -> float:
	return minf(_k(), 1.25)


## Creme com contorno marrom: o acabamento das plaquinhas, balões, dicas e faixa do nível.
func _cream_box(radius: int, side: float, vertical: float) -> StyleBoxFlat:
	var box := _box_style(CREAM, radius, CREAM_EDGE, 2)
	box.content_margin_left = side
	box.content_margin_right = side
	box.content_margin_top = vertical
	box.content_margin_bottom = vertical
	box.shadow_color = Color(0.2, 0.1, 0.0, 0.22)
	box.shadow_size = 3
	box.shadow_offset = Vector2(0, 2)
	return box


## Peça em 3 partes (pontas redondas inteiras, só o miolo estica).
func _three(canvas: CanvasItem, texture: Texture2D, rect: Rect2) -> void:
	var tw := float(texture.get_width())
	var th := float(texture.get_height())
	var cap := minf(rect.size.y * 0.5, rect.size.x * 0.5)
	var src := th * 0.5 * (cap / (rect.size.y * 0.5))
	canvas.draw_texture_rect_region(texture, Rect2(rect.position, Vector2(cap, rect.size.y)), Rect2(0, 0, src, th))
	canvas.draw_texture_rect_region(texture, Rect2(rect.position + Vector2(rect.size.x - cap, 0), Vector2(cap, rect.size.y)), Rect2(tw - src, 0, src, th))
	if rect.size.x > cap * 2.0:
		canvas.draw_texture_rect_region(texture, Rect2(rect.position + Vector2(cap, 0), Vector2(rect.size.x - cap * 2.0, rect.size.y)),
				Rect2(tw * 0.5 - 2.0, 0, 4.0, th))


func _draw_plates() -> void:
	var texture := _hud_tex("pill")
	for plate in _plates:
		if not _training:
			_three(_score, texture, plate)
	if _line3.size.x > 0.0:
		_three(_score, texture, _line3)


func _draw_head(head: Control) -> void:
	if _head_tex == null:
		return
	var center := head.size * 0.5
	var radius := head.size.x * 0.39
	head.draw_circle(center, radius, CREAM, true, -1.0, true)
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var full := _head_tex.get_size()
	for i in 24:
		var dir := Vector2.from_angle(TAU * float(i) / 24.0)
		points.append(center + dir * radius)
		uvs.append((_head_src.get_center() + dir * _head_src.size * 0.5) / full)
	head.draw_colored_polygon(points, Color.WHITE, uvs, _head_tex)


## Largura da plaquinha dos biscoitos pelo número atual.
func _place_treats() -> void:
	var k := _ui_k()
	var font := HomeUi.theme(20).default_font
	var px := int(20.0 * k)
	_treat_label.add_theme_font_size_override("font_size", px)
	var text := font.get_string_size(_treat_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var width := maxf(88.0 * k, 46.0 * k + text + 14.0 * k)
	var icon := _score.get_node("TreatIcon") as TextureRect
	icon.position = Vector2(MARGIN + 5.0 * k, 4.0 * k)
	icon.size = Vector2(28.0, 28.0) * k
	_treat_label.position = Vector2(MARGIN + 39.0 * k, 0.0)
	_treat_label.size = Vector2(width - 46.0 * k, PLATE_H * k)
	_treat_label.pivot_offset = _treat_label.size * 0.5
	if _plates.size() > 0 and not is_equal_approx(_plates[0].size.x, width):
		_plates[0].size.x = width
		_score.queue_redraw()
	_place_bones()


## A plaquinha dos ossos fica no meio do vão entre as outras duas (os dois vãos iguais).
func _place_bones() -> void:
	if _plates.size() < 3:
		return
	var k := _ui_k()
	var x := roundf((_plates[0].end.x + _plates[2].position.x - _plates[1].size.x) * 0.5)
	if not is_equal_approx(_plates[1].position.x, x):
		_plates[1].position.x = x
		_score.queue_redraw()
	for i in 3:
		_bone_icons[i].position = Vector2(x + (10.0 + 32.0 * i) * k, 3.0 * k)


## Linha 3 (só quando existe): patinhas rosa da trilha e poderes, numa plaquinha centrada.
func _place_line3() -> void:
	var k := _ui_k()
	var shown: Array[Control] = []
	for id: String in _power_icons:
		if (_power_icons[id] as Control).visible:
			shown.append(_power_icons[id])
	var scent_w := 114.0 * k if _scent_row.visible else 0.0
	var width := scent_w + 30.0 * k * shown.size() + (10.0 * k if _scent_row.visible and not shown.is_empty() else 0.0)
	var y := (PLATE_H + 8.0) * k
	if _training:
		y = 62.0 * k
	_line3 = Rect2()
	if width > 0.0:
		_line3 = Rect2((_score.size.x - width - 24.0 * k) * 0.5, y, width + 24.0 * k, 30.0 * k)
	var x := _line3.position.x + 12.0 * k
	if _scent_row.visible:
		_scent_row.position = Vector2(x, y)
		_scent_row.scale = Vector2.ONE * k
		x += scent_w + 10.0 * k
	for icon in shown:
		icon.position = Vector2(x + 2.0 * k, y + 2.0 * k)
		icon.size = Vector2(26.0, 26.0) * k
		x += 30.0 * k
	_score.queue_redraw()


func _layout() -> void:
	if _world == null:
		return
	var k := _ui_k()
	var top := Hud.ROW1_TOP
	var side := PAD_SIDE * k
	var pad_y := size.y - PAD_BOTTOM * k - side
	_ground = pad_y - GROUND_ABOVE_PADS * k
	_pad_duck.position = Vector2(PAD_CENTER * k - side * 0.5, pad_y)
	_pad_jump.position = Vector2(size.x - PAD_CENTER * k - side * 0.5, pad_y)
	for pad: Control in [_pad_duck, _pad_jump]:
		pad.size = Vector2(side, side)
		pad.pivot_offset = Vector2(side * 0.5, side)
	# Linha 1: trilho da margem até o X (alvo 48, desenho 40).
	var line := top + 22.0
	_finish.custom_minimum_size = Vector2(48.0, 48.0)
	_finish.size = _finish.custom_minimum_size
	_finish.position = Vector2(size.x - MARGIN - 44.0, line - 24.0)
	_finish_art.position = Vector2(24.0 - 20.0, 24.0 - 20.0)
	_finish_art.size = Vector2(40.0, 40.0)
	_track.position = Vector2(MARGIN, line - 17.0)
	_track.size = Vector2(_finish.position.x + 4.0 - 12.0 - MARGIN, 34.0)
	_dog.size = Vector2(40.0, 40.0)
	_place_dog()
	# Linha 2: três plaquinhas.
	_score.position = Vector2(0.0, line + 17.0 + 10.0)
	_score.size = Vector2(size.x, PLATE_H * k)
	var slots := clampi((_w.get("bones", []) as Array).size(), 0, 3)
	var bones_w := (20.0 + 30.0 * slots + 2.0 * maxi(0, slots - 1)) * k
	var medals_w := 104.0 * k
	_plates = [Rect2(MARGIN, 0.0, 88.0 * k, PLATE_H * k), Rect2((size.x - bones_w) * 0.5, 0.0, bones_w, PLATE_H * k),
			Rect2(size.x - MARGIN - medals_w, 0.0, medals_w, PLATE_H * k)]
	if slots == 0:
		_plates.remove_at(1)
	for i in 3:
		_bone_icons[i].visible = i < slots and not _training
		_bone_icons[i].size = Vector2(30.0, 30.0) * k
		_bone_icons[i].pivot_offset = _bone_icons[i].size * 0.5
		_paw_icons[i].position = Vector2(size.x - MARGIN - medals_w + (8.0 + 30.0 * i) * k, 4.0 * k)
		_paw_icons[i].size = Vector2(28.0, 28.0) * k
		_paw_icons[i].pivot_offset = _paw_icons[i].size * 0.5
	_medal_fill_art.size = Vector2(28.0, 28.0) * k
	_hud_fill = -1.0
	_bar_back.size = Vector2(88.0, 8.0)
	_place_treats()
	_place_line3()
	_stage.position = Vector2(0.0, top + HUD_ROW_B)
	_stage.size = Vector2(size.x, maxf(_ground - _stage.position.y, 120.0))
	_set_hint(_hint.text)
	if _tut != null:
		_tut.call("layout")
	_warm_up()
	for layer: Node2D in [_sky, _mid, _lawn]:
		layer.queue_redraw()
	_pad_duck.queue_redraw()
	_pad_jump.queue_redraw()
	_track.queue_redraw()
	_refresh_hud()
	_apply_camera()


## Entrada de 0,3 s: o topo desce e os botões sobem (não nos testes nem com "Menos animação").
func _intro() -> void:
	if manual or Motion.reduced:
		return
	await get_tree().process_frame
	if not is_inside_tree() or finished:
		return
	for node: Control in [_track, _score, _finish]:
		_slide(node, -90.0)
	for node: Control in [_pad_duck, _pad_jump]:
		_slide(node, 160.0 * _ui_k())


func _slide(node: Control, from: float) -> void:
	var home := node.position.y
	node.position.y = home + from
	node.create_tween().tween_property(node, "position:y", home, INTRO_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A barrinha de baixo não existe mais: a barra escondida guarda só o dado (0..1 até um pouco além da 3ª patinha).
func _place_dog() -> void:
	var x := clampf(progress * _track.size.x, 20.0, _track.size.x - 20.0)
	_dog.position = Vector2(x - 20.0, -3.0)


## O topo da barra de abas não existe aqui: os botões vão até o fim da tela.
func _tab_top() -> float:
	return size.y


## Cada botão responde em metade da tela, de um pouco acima do desenho até o fim.
func pad_zone(kind: String) -> Rect2:
	var pad := (_pad_jump if kind == "jump" else _pad_duck).get_global_rect()
	var half := size.x * 0.5
	var y0 := pad.position.y - TOUCH_ABOVE * _ui_k()
	return Rect2(global_position.x + (half if kind == "jump" else 0.0), y0, half, global_position.y + size.y - y0)


## A barrinha vai até um pouco além do limite da 3ª patinha (senão as marcas ficam espremidas no começo).
func _bar_position(fraction: float) -> float:
	var thresholds: Array = _cuts
	return clampf(fraction / (float(thresholds[-1]) * 1.25), 0.0, 1.0)


# --- Fundo ---------------------------------------------------------------------------------------------------------

func _sky_scale() -> float:
	return (_ground + 130.0 * _k()) / 1400.0


func _paint_sky(node: Node2D) -> void:
	var texture := _course_bg("sky")
	var s := _sky_scale()
	var width := size.x + texture.get_width() * s + 8.0
	var height := texture.get_height() * s
	node.draw_texture_rect_region(texture, Rect2(0.0, 0.0, width, height), Rect2(0.0, 2.0, width / s, texture.get_height() - 4.0))
	node.draw_rect(Rect2(0.0, height - 1.0, width, maxf(size.y - height, 0.0) + 1.0), Color("7fae4a"))


## A faixa de nível conta a novidade do percurso ("Novo: abelhões!"), no alto, fora da pista.
func _level_news(lvl: int) -> String:
	return str(LeashCourse.level_cfg(lvl, _course, route).get("text", ""))


func _banner_y() -> float:
	return 4.0 * _k()


func _level_banner() -> void:
	super._level_banner()
	var card := _stage.get_node_or_null("LevelBanner") as Control
	if card != null:
		card.add_theme_stylebox_override("panel", _cream_box(18, 14.0, 8.0))
		card.reset_size()
		card.position.x = (_stage.size.x - card.size.x) * 0.5


## Céu e fundo do meio do tema do caminho.
func _course_bg(name: String) -> Texture2D:
	var folder: String = COURSE_DIR + WorldScript.theme_folder(str(_w.get("theme", "")))
	return _any_tex(folder + name + ".webp")


func _mid_base() -> float:
	return _ground - 58.0 * _k()


func _paint_mid(node: Node2D) -> void:
	var texture := _course_bg("mid")
	var s := _k() * 0.5
	var height := texture.get_height() * s
	var width := size.x + texture.get_width() * s + 8.0
	node.draw_texture_rect_region(texture, Rect2(0.0, _mid_base() - height, width, height),
			Rect2(0.0, 3.0, width / s, texture.get_height() - 5.0), Color(1, 1, 1, 0.8))


## Gramado distante em degradê (pedaço do próprio céu): esconde a base reta do fundo do meio sobre o lago e os vãos.
func _paint_lawn(node: Node2D) -> void:
	var texture := _course_bg("sky")
	var s := _sky_scale()
	var k := _k()
	var width := size.x + texture.get_width() * s + 8.0
	var base := _mid_base()
	var u := width / (texture.get_width() * s)
	var rows := [[base - 20.0 * k, 0.695, Color(1, 1, 1, 0.0)], [base - 1.0, 0.715, Color(1, 1, 1, 1.0)],
			[base + 70.0 * k, 0.80, Color(0.97, 0.99, 0.95)], [size.y, 0.845, Color(0.82, 0.9, 0.78)]]
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		node.draw_polygon(PackedVector2Array([Vector2(0, a[0]), Vector2(width, a[0]), Vector2(width, b[0]), Vector2(0, b[0])]),
				PackedColorArray([a[2], a[2], b[2], b[2]]), PackedVector2Array([Vector2(0, a[1]), Vector2(u, a[1]), Vector2(u, b[1]), Vector2(0, b[1])]), texture)


func _apply_camera() -> void:
	var k := _k()
	var jitter := Vector2.ZERO
	if _shake > 0.0 and not Motion.reduced:
		jitter = Vector2(sin(_time * 71.0), cos(_time * 89.0)) * 4.0 * k * (_shake / 0.25)
	_world.scale = Vector2(k, k)
	_world.position = Vector2(-_cam_x * k, _ground + _cam_y * k) + jitter
	var s := _sky_scale()
	var sky_period := 1587.0 * s
	var travel := maxf(_cam_x + TIRO_AT, 0.0) * k
	_sky.position = Vector2(-fposmod(travel * 0.05, sky_period), 0.0)
	_lawn.position = Vector2(-fposmod(travel * 0.3, sky_period), _cam_y * k * 0.35)
	_mid.position = Vector2(-fposmod(travel * 0.3, float(_course_bg("mid").get_width()) * 0.5 * k), _cam_y * k * 0.35)


# --- Entradas ------------------------------------------------------------------------------------------------------

func _pad_released(kind: String) -> void:
	if kind == "duck":
		duck_release()
	elif kind == "jump" and not ("jump" in _pads.values()):
		jump_release()
	_pad_jump.queue_redraw()


func _pad_pressed(kind: String) -> void:
	# Na parada "toque para seguir" vale tocar em qualquer lugar (a mãozinha toca no balão).
	if kind == "free" and _tut != null and state == "tutorial" and _tut_wait == "tap":
		_tut.call("take_press", "jump")
		return
	match kind:
		"jump":
			jump_press()
		"duck":
			duck_press()


func jump_press() -> void:
	if finished or confirming:
		return
	if _tut != null and state in ["walk", "tutorial"] and bool(_tut.call("take_press", "jump")):
		_jump_flash = _time
		_pad_jump.queue_redraw()
		return
	if state != "walk":
		return
	_jump_flash = _time
	run.press_jump()
	_inputs.append({"t": snappedf(run.t, 0.001), "act": "tap"})
	Haptics.tap()
	_pad_jump.queue_redraw()


func jump_release() -> void:
	if run != null and run.jump_held and not (_tut != null and bool(_tut.call("keeps_held", "jump"))):
		run.release_jump()
		_pad_jump.queue_redraw()


func duck_press() -> void:
	if finished or confirming:
		return
	if _tut != null and state in ["walk", "tutorial"] and bool(_tut.call("take_press", "duck")):
		_pad_duck.queue_redraw()
		return
	if state != "walk":
		return
	run.press_duck()
	_inputs.append({"t": snappedf(run.t, 0.001), "act": "duck"})
	Haptics.tap()
	_pad_duck.queue_redraw()


func duck_release() -> void:
	if run != null and run.duck_held and not (_tut != null and bool(_tut.call("keeps_held", "duck"))):
		run.release_duck()
		_inputs.append({"t": snappedf(run.t, 0.001), "act": "up"})
		_pad_duck.queue_redraw()


func press() -> void:
	jump_press()


func release() -> void:
	jump_release()


func duck_held() -> bool:
	return run != null and run.duck_held


func ducking() -> bool:
	return run != null and run.ducking


## Altura atual do Tiro em "pulos" (1,0 = o pico do pulo segurado, 100 u).
func height() -> float:
	return run.y / 100.0 if run != null else 0.0


func tiro_rect() -> Rect2:
	var foot: Vector2 = _world.get_global_transform() * (_world.call("tiro_position") as Vector2)
	var k := _k()
	return Rect2(foot - Vector2(46.0, 60.0) * k, Vector2(92.0, 60.0) * k)


func _scare_open() -> bool:
	return _scaring


func _pad_down(kind: String) -> bool:
	for value: Variant in _pads.values():
		if str(value) == kind:
			return true
	if kind == "jump":
		return _time - _jump_flash < 0.12
	return duck_held()


## Botão redondo: a peça (apertada ou não), o ícone branco e o nome numa etiqueta creme. Só redesenha quando muda.
func _draw_pad(node: Control, kind: String) -> void:
	var k := _ui_k()
	var d := node.size.x
	var scare := kind == "duck" and _scaring
	var down := _pad_down(kind)
	var color := "green" if kind == "jump" else ("red" if scare else "orange")
	node.draw_texture_rect(_hud_tex("btn_%s%s" % [color, "_down" if down else ""]), Rect2(0.0, 0.0, d, d), false)
	var sink := 4.0 * k if down else 0.0
	var center := Vector2(d * 0.5, d * 0.37 + sink)
	if scare:
		var icon := _hud_tex("ico_leash")
		var leash := Vector2(48.0, 34.0) * k
		node.draw_texture_rect(icon, Rect2(center - leash * 0.5, leash), false)
	elif kind == "duck":
		var chevron := Vector2(46.0, 29.0) * k
		node.draw_texture_rect(_hud_tex("ico_down"), Rect2(center - chevron * 0.5 + Vector2(0, 2.0 * k), chevron), false)
	else:
		var box := Vector2(42.0, 45.0) * k
		var at := Rect2(center - box * 0.5, box)
		node.draw_texture_rect(_hud_tex("ico_up_1"), at, false)
		var second := _double_state()
		if second == 2:
			node.draw_texture_rect(_hud_tex("ico_up_2"), at.grow(2.5 * k), false, Color(1.0, 0.95, 0.35, 0.85))
		node.draw_texture_rect(_hud_tex("ico_up_2"), at, false, Color(1, 1, 1, [0.45, 0.8, 1.0][second]))
	var names: Dictionary = _texts.get("buttons", {})
	var label := str(names.get("hold" if scare else kind, ""))
	var font := HomeUi.theme(15).default_font
	var px := int(15.0 * k)
	var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var tag := Vector2(maxf(72.0 * k, width + 18.0 * k), 24.0 * k)
	var tag_at := Vector2((d - tag.x) * 0.5, d * 0.69 + sink - tag.y * 0.5)
	_three(node, _hud_tex("pill"), Rect2(tag_at, tag))
	node.draw_string(font, Vector2((d - width) * 0.5, tag_at.y + tag.y * 0.5 + float(px) * 0.35), label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, px, Palette.WOOD_INK)
	var middle := Vector2(d, d) * 0.5
	if _pad_glow(kind) > 0.0:
		node.draw_arc(middle, d * 0.5 + 3.0 * k, 0.0, TAU, 48, Color(1.0, 0.9, 0.35), 5.0 * k, true)
	if scare:
		node.draw_arc(middle, d * 0.5 + 6.0 * k, 0.0, TAU, 48, Color(1, 1, 1, 0.55), 6.0 * k, true)
		if _scare_from >= 0.0:
			var held := clampf((run.t - _scare_from) / maxf(_scare_t1 - _scare_from, 0.05), 0.0, 1.0)
			node.draw_arc(middle, d * 0.5 + 6.0 * k, -PI * 0.5, -PI * 0.5 + TAU * held, 48, Color("ffd83d"), 6.0 * k, true)


## Segunda seta do Pular: 0 = pulo duplo já usado no ar, 1 = no chão, 2 = disponível agora.
func _double_state() -> int:
	if run == null or run.grounded:
		return 1
	return 2 if run.air_jumps > 0 else 0


## A cada passo: redesenha o botão que mudou, faz a mola ao soltar e o pulsar do susto.
func _tick_pads() -> void:
	var pads := [[_pad_jump, "jump"], [_pad_duck, "duck"]]
	for pair: Array in pads:
		var node: Control = pair[0]
		var kind: String = pair[1]
		var down := _pad_down(kind)
		var code := int(down) + 2 * int(_pad_glow(kind) > 0.0)
		code += 4 * (_double_state() if kind == "jump" else int(_scaring))
		var old := int(_pad_state.get(kind, -1))
		if code != old:
			_pad_state[kind] = code
			node.queue_redraw()
			if old >= 0 and old % 2 == 1 and not down and not Motion.reduced and not manual:
				node.scale = Vector2(0.94, 0.94)
				node.create_tween().tween_property(node, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _scaring:
		if run.duck_held and _scare_from < 0.0:
			_scare_from = run.t
		elif not run.duck_held:
			_scare_from = -1.0
		_pad_duck.queue_redraw()
		if not Motion.reduced:
			_pad_duck.scale = Vector2.ONE * (1.0 + 0.03 * sin(_time * 5.0))


func _scare_end() -> void:
	_scaring = false
	_scare_from = -1.0
	_pad_duck.scale = Vector2.ONE
	_pad_duck.queue_redraw()


## No treino parado o botão certo acende; fora dele o brilho da dica é o `PadGlow` (só muda a transparência).
func _pad_glow(kind: String) -> float:
	if _tut != null and state == "tutorial":
		return 1.0 if _tut_wait != "tap" and (kind == "duck") == (_tut_wait == "duck") else 0.0
	return 0.0


func _open_confirm() -> void:
	jump_release()
	super._open_confirm()


# --- Passo do jogo -------------------------------------------------------------------------------------------------

func tick(delta: float) -> void:
	if finished or confirming:
		return
	if _resume_left > 0.0:
		_resume_left -= delta
		return
	var started := PerfRecorder.begin()
	_time += delta
	_elapsed += delta
	if state == "tutorial" or state == "training_done":
		# Parada do treino: o mundo congela (só a mão, o anel e o balão se mexem). No fim, os confetes terminam de cair.
		_apply_view(0.0 if state == "tutorial" else delta)
		_tick_pads()
		if _tut != null:
			_tut.call("tick", delta)
		PerfRecorder.end("leash_run.tick", started)
		return
	if state == "ending":
		_ending += delta
		progress = 1.0
		_apply_view(delta)
		PerfRecorder.end("leash_run.tick", started)
		if _ending >= ENDING_SECONDS:
			complete()
		return
	var slow := HINT_SPEED if _hint_left > 0.0 else 1.0
	if _tut != null:
		slow = float(_tut.call("slow_factor"))
	_acc += minf(delta, 0.2) * slow
	# O toque responde no mesmo quadro: se ele ainda não foi processado, um passo fixo anda já.
	if int(run.get("_jumps")) > 0:
		_acc = maxf(_acc, STEP)
	while _acc >= STEP - 0.0001 and not run.done:
		if _tut != null and bool(_tut.call("before_step")):
			_acc = 0.0
			_prev_x = run.x
			_prev_y = run.y
			_prev_t = run.t
			break
		_prev_x = run.x
		_prev_y = run.y
		_prev_t = run.t
		run.step()
		_acc -= STEP
		for ev: Dictionary in run.out:
			_on_event(ev)
		if _tut != null:
			_tut.call("after_step")
	var alpha := clampf(_acc / STEP, 0.0, 1.0)
	_view = Vector3(lerpf(_prev_x, run.x, alpha), lerpf(_prev_y, run.y, alpha), lerpf(_prev_t, run.t, alpha))
	progress = clampf(run.t / float(_w.seconds), 0.0, 1.0)
	_clock = run.t
	_tick_hints(delta)
	_apply_view(delta)
	_refresh_hud()
	_tick_pads()
	if _tut != null:
		_tut.call("tick", delta)
	if run.done and state == "walk":
		_begin_ending()
	PerfRecorder.end("leash_run.tick", started)


func _apply_view(delta: float) -> void:
	var x := _view.x
	var y := _view.y
	if state == "ending" or state == "training_done":
		# Passa da bandeira e vai parando.
		var f := minf(_ending / 1.0, 1.0)
		x += float((_w.chunks[-1] as Dictionary).speed) * 0.42 * (1.0 - (1.0 - f) * (1.0 - f))
		y = maxf(float(_world.call("ground_at", x)), 0.0)
		_cam_x = _view.x - TIRO_AT + (x - _view.x) * 0.5
	else:
		_cam_x = x - TIRO_AT
	var target := clampf(y - CAM_RISE, 0.0, CAM_MAX)
	_cam_y += (target - _cam_y) * (1.0 - exp(-delta * 5.0))
	_shake = maxf(0.0, _shake - delta)
	var started := PerfRecorder.begin()
	_world.call("sync", x, y, run.vy, _view.z, _cam_x, delta, _ending)
	PerfRecorder.end("leash_run.draw", started)
	_apply_camera()
	_tick_overlays(delta)


func _begin_ending() -> void:
	state = "ending"
	_ending = 0.001
	jump_release()
	duck_release()
	_hint_left = 0.0
	_set_hint("")
	_pending = []
	_glow.hide()
	_scare_end()
	if not manual and not Motion.reduced:
		for node: Control in [_pad_duck, _pad_jump]:
			node.create_tween().tween_property(node, "position:y", size.y + 20.0, INTRO_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_world.call("confetti", Vector2(run.x + 40.0, -run.y - 110.0))
	Haptics.success()


# --- Acontecimentos ------------------------------------------------------------------------------------------------

func _text(key: String) -> String:
	return str(_course.get("texts", {}).get(key, ""))


func _done_event(index: int) -> void:
	if _ev.has(index):
		_ev[index].phase = "done"
		_track.queue_redraw()


func _on_event(ev: Dictionary) -> void:
	_world.call("on_event", ev)
	match str(ev.kind):
		"treat":
			_bump(_treat_label)
		"bone":
			_done_event(int(ev.event))
			Haptics.success()
			var all := run.bones >= (_w.bones as Array).size() and run.bones >= 3
			_message(_text("all_bones") if all else _text("bone"), "gold")
			if run.bones >= 1 and run.bones <= 3:
				_fly_bone(float(ev.x), float(ev.y), run.bones - 1)
		"trail":
			_done_event(int(ev.event))
			Haptics.success()
			_message(_text("trail"), "gold")
		"hurt":
			_shake = 0.25
			Haptics.error()
			if _training:
				_message("Quase!", "neutral")
		"shield":
			_shake = 0.15
			_message(_text("shield"), "ok")
		"splash":
			_shake = 0.2
			Haptics.error()
			_message("Quase!" if _training else _text("splash"), "neutral")
		"launch":
			Haptics.success()
			_message(_text("launch"), "gold")
		"scare_ok":
			_scare_end()
			_done_event(int(ev.event))
			_message(_text("scare_ok"), "ok")
		"scare_miss":
			_scare_end()
			_done_event(int(ev.event))
			_message(_text("scare_miss"), "neutral")
		"friend":
			_done_event(int(ev.event))
			var id := str(ev.id)
			if id not in _greeted:
				_greeted.append(id)
			_message(_friend_name(id) + "!", "ok")
		"power":
			_message(_text(str(ev.id)), "gold")
		"warn":
			for hazard: Dictionary in _w.hazards:
				if int(hazard.i) == int(ev.i):
					_scaring = true
					_scare_t0 = float(hazard.t_start)
					_scare_t1 = float(hazard.t_col)
					_scare_from = -1.0
			_hint_offer("scare", "duck")


func _bump(node: Control) -> void:
	if Motion.reduced or not is_instance_valid(node):
		return
	node.scale = Vector2(1.35, 1.35)
	var tween := node.create_tween()
	tween.tween_property(node, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## UM aviso por vez, na fileira de baixo do placar; durante uma dica a frase espera a dica sair.
func _message(text: String, kind: String) -> void:
	if text == "":
		return
	if _hint_left > 0.0:
		_pending = [text, kind]
		return
	var banner := _stage.get_node_or_null("LevelBanner")
	if banner != null:
		banner.hide()  # uma frase por vez: a faixa do nível sai antes
		banner.queue_free()
	var label := _say.find_child("Text", true, false) as Label
	label.text = text
	label.add_theme_color_override("font_color", CookV2.WHITE if kind == "ok" or kind == "missing" else CookV2.INK)
	FrameCard.apply_pill(_say, kind)
	_say.show()
	_say.reset_size()
	_say.position = Vector2((size.x - _say.size.x) * 0.5, (24.0 if _training else 0.0))
	_say.pivot_offset = _say.size * 0.5
	_say.modulate.a = 1.0
	_say_left = 1.3
	if not Motion.reduced:
		_say.scale = Vector2(0.7, 0.7)
		if _say_tween != null:
			_say_tween.kill()
		_say_tween = _say.create_tween()
		_say_tween.tween_property(_say, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _set_hint(message: String) -> void:
	super._set_hint(message)
	_hint.position.y = Hud.ROW1_TOP + HUD_ROW_B


## Desenha uma vez, invisíveis, todas as frases e números: nenhuma letra é rasterizada no meio da corrida.
func _warm_up() -> void:
	if _say.has_meta("warm"):
		return
	_say.set_meta("warm", true)
	for kind: String in ["ok", "neutral", "gold"]:
		FrameCard.apply_pill(_say, kind)  # carrega as peças das pílulas agora
	var all := "0123456789×!?."
	var texts: Dictionary = _course.get("texts", {})
	for value: Variant in texts.values() + (texts.get("hints", {}) as Dictionary).values():
		if value is String:
			all += str(value)
	for px_color: Array in [[18, Palette.WOOD_INK, 0], [18, CookV2.INK, 0], [15, Palette.WOOD_INK, 0], [int(20.0 * _ui_k()), Palette.WOOD_INK, 0], [28, CREAM_EDGE, 0]]:
		var label := StepCardUi.wood(all, int(px_color[0]), px_color[1])
		label.theme = HomeUi.theme(int(px_color[0]), px_color[1], Palette.WOOD_INK, int(px_color[2]))
		label.modulate.a = 0.004
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.clip_text = true
		label.size = Vector2(size.x, 40)
		add_child(label)
		get_tree().create_timer(0.2).timeout.connect(label.queue_free)


func _tick_badge(delta: float) -> void:
	var points: Dictionary = _course.points
	var every := int(points.mult_every)
	var top := int(points.mult_max)
	var mult := mini(top, 1 + run.chain / every)
	if run.chain != _badge_chain or mult != _badge_mult:
		var rose := mult > _badge_mult
		_badge_chain = run.chain
		_badge_mult = mult
		_badge_frac = 1.0 if mult >= top else float(run.chain % every) / float(every)
		_badge_label.text = "×%d" % mult

		if rose and not _training:
			_combo.text = "×%d" % mult
			_combo.reset_size()
			_combo.pivot_offset = _combo.size * 0.5
			_combo.show()
			_combo_left = 0.85
			_bump(_combo)


## O osso pego voa até o lugar dele no placar; o lugar acende quando ele chega.
func _fly_bone(x: float, y: float, slot: int) -> void:
	var from := _world.position + Vector2(x, -y) * _k() - Vector2(18, 18)
	var icon := _picture(self, "BoneFly_%d" % slot, _hud_tex("bone"), from, 36.0)
	# Embaixo das frases: o osso nunca tapa o texto.
	move_child(icon, _stage.get_index())
	_flying.append({"node": icon, "from": from, "slot": slot, "t": 0.0})


func _tick_flying(delta: float) -> void:
	var i := 0
	while i < _flying.size():
		var item := _flying[i]
		item.t = float(item.t) + delta
		var f := clampf(float(item.t) / 0.5, 0.0, 1.0)
		var slot := _bone_icons[int(item.slot)]
		var to := (_tut.call("bone_spot") as Vector2) - Vector2(18, 18) if _tut != null else _score.position + slot.position + slot.size * 0.5 - Vector2(18, 18)
		var node: TextureRect = item.node
		var ease_f := f * f * (3.0 - 2.0 * f)
		node.position = (item.from as Vector2).lerp(to, ease_f) + Vector2(0.0, -sin(f * PI) * 40.0)
		node.scale = Vector2.ONE * (1.0 + 0.5 * sin(f * PI))
		if f >= 1.0:
			node.queue_free()
			_flying.remove_at(i)
			_refresh_bones()
			if _tut != null:
				_tut.call("light", "bone")
			else:
				_bump(slot)
			continue
		i += 1


func _refresh_bones() -> void:
	var shown := run.bones - _flying.size()
	if shown == _hud_bones:
		return
	_hud_bones = shown
	for i in 3:
		_bone_icons[i].texture = _hud_tex("bone" if i < shown else "bone_off")


func _tick_overlays(delta: float) -> void:
	if _say_left > 0.0:
		_say_left -= delta
		_say.modulate.a = clampf(_say_left / 0.25, 0.0, 1.0)
		if _say_left <= 0.0:
			_say.hide()
	_tick_badge(delta)
	_tick_flying(delta)
	if _combo_left > 0.0:
		_combo_left -= delta
		var k := _k()
		var head: Vector2 = _world.position + (_world.call("tiro_position") as Vector2) * k
		_combo.position = Vector2(head.x + 26.0 * k, head.y - 96.0 * k)
		_combo.modulate.a = clampf(_combo_left / 0.25, 0.0, 1.0)
		if _combo_left <= 0.0:
			_combo.hide()


# --- Dicas de primeira vez (sem parar) -----------------------------------------------------------------------------

func hint_active() -> String:
	return _hint_id if _hint_left > 0.0 else ""


## A frase do tema do caminho ganha da frase geral (o girassol da rua é um cogumelo na trilha).
func _hint_text(id: String) -> String:
	var themed: Dictionary = _course.get("themes", {}).get(str(_w.get("theme", "")), {}).get("hints", {})
	var general: Dictionary = _course.get("texts", {}).get("hints", {})
	return str(themed.get(id, general.get(id, EXTRA_HINTS.get(id, ""))))


func _hint_offer(id: String, pad: String) -> bool:
	if _training or _hint_left > 0.0 or _hint_wait > 0.0 or state != "walk" or id in _seen_hints or GameState.leash_hint_seen("course_" + id):
		return false
	_seen_hints.append(id)
	_hint_id = id
	_hint_left = HINT_SECONDS
	_glow_kind = pad
	var banner := _stage.get_node_or_null("LevelBanner")
	if banner != null:
		banner.hide()
		banner.queue_free()
	_set_hint(_hint_text(id))
	_say.hide()
	_say_left = 0.0
	if pad != "":
		var target := _pad_jump if pad == "jump" else _pad_duck
		var k := _k()
		_glow.add_theme_stylebox_override("panel", _box_style(Color(0, 0, 0, 0), int(target.size.x * 0.5 + 4.0 * k), Color("ffeb73"), int(5.0 * k)))
		_glow.position = target.position - Vector2(4.0, 4.0) * k
		_glow.size = target.size + Vector2(8.0, 8.0) * k
		_glow.show()
	return true


func _tick_hints(delta: float) -> void:
	if _hint_left > 0.0:
		_hint_left -= delta
		_glow.modulate.a = 0.65 + 0.35 * sin(_time * 9.0) if not Motion.reduced else 1.0
		if _hint_left <= 0.0:
			_set_hint("")
			_glow.hide()
			_glow_kind = ""
			_hint_wait = 0.8
			if not _pending.is_empty():
				var waiting := _pending
				_pending = []
				_message(str(waiting[0]), str(waiting[1]))
		return
	if _hint_wait > 0.0:
		_hint_wait -= delta
		return
	var speed := float((_w.chunks[0] as Dictionary).speed)
	var near := run.x + speed * 0.55
	var far := run.x + speed * 0.85
	for plat: Dictionary in _w.plats:
		var x := float(plat.x0)
		if x < near or x > far:
			continue
		if bool(plat.bounce) and _hint_offer("spring" if str(plat.kind) == "flower" else "awning", "jump"):
			return
		if bool(plat.drop) and _hint_offer("cracked", ""):
			return
		if bool(plat.launch) and _hint_offer("seesaw", ""):
			return
	for wind: Dictionary in _w.winds:
		if float(wind.x0) >= near and float(wind.x0) <= far + 80.0 and _hint_offer("wind", "jump"):
			return
	for hazard: Dictionary in _w.hazards:
		if str(hazard.kind) == "bee" and float(hazard.x) >= near and float(hazard.x) <= far + 60.0 and _hint_offer("bee", ""):
			return
	for puff: Dictionary in _w.puffs:
		if float(puff.x) >= near and float(puff.x) <= far and _hint_offer("scent", ""):
			return
	for bone: Dictionary in _w.bones:
		if float(bone.x) >= near and float(bone.x) <= far + 60.0 and _hint_offer("bone", "jump"):
			return
	var blocks: Array = _w.blocks
	for i in range(1, blocks.size()):
		var x := float(blocks[i].x0)
		if x < near or x > far:
			continue
		if float(blocks[i].top) > float(blocks[i - 1].top) + 20.0 and _hint_offer("hold", "jump"):
			return


## Marca como vistas as dicas que apareceram (ao terminar ou sair).
func _keep_hints() -> void:
	for id in _seen_hints:
		if not GameState.leash_hint_seen("course_" + id):
			GameState.see_leash_hint("course_" + id)


func _release_host() -> void:
	_keep_hints.call_deferred()
	if is_instance_valid(_main) and _main.has_method("set_tabs_hidden"):
		_main.call("set_tabs_hidden", "leash_run", false)
	super._release_host()


# --- Placar --------------------------------------------------------------------------------------------------------

func _refresh_hud() -> void:
	if run == null or _treat_label == null:
		return
	_live.score = run.score
	_live.max_combo = run.max_chain
	_mult = run.mult
	if run.treats != _hud_treats:
		_hud_treats = run.treats
		_treat_label.text = str(run.treats)
		_place_treats()
	_refresh_bones()
	if not _record_done and _best_score > 0 and run.score > _best_score:
		_record_done = true
		_treat_label.add_theme_color_override("font_color", Color("c9640a"))
		_bump(_treat_label)
		Haptics.success()
		_message(str(_course.get("texts", {}).get("record", "Novo recorde!")), "gold")
	var fraction := clampf(float(run.score) / float(_par), 0.0, 1.0)
	var lit := 1
	for threshold: Variant in _cuts:
		if fraction >= float(threshold) - 0.0001:
			lit += 1
	_lit = mini(3, lit)
	if _lit != _hud_paws:
		for i in 3:
			_paw_icons[i].texture = _hud_tex("medal" if i < _lit else "medal_off")
			if _hud_paws >= 0 and i >= _hud_paws and i < _lit:
				_bump(_paw_icons[i])
				_shine(_paw_icons[i])
				Haptics.success()
		_hud_paws = _lit
		_hud_fill = -1.0
	_refresh_medal(fraction)
	var powers := ("m" if run.magnet_left > 0.0 else "") + ("b" if run.shield else "") + ("t" if run.turbo_left > 0.0 else "")
	if powers != _hud_powers:
		_hud_powers = powers
		(_power_icons.magnet as Control).visible = run.magnet_left > 0.0
		(_power_icons.bandana as Control).visible = run.shield
		(_power_icons.turbo as Control).visible = run.turbo_left > 0.0
		_place_line3()
	_refresh_trail()
	if absf(progress - _track_at) >= 0.002:
		_track_at = progress
		_track.queue_redraw()
		_place_dog()


## A próxima medalha enche de ouro de baixo para cima.
func _refresh_medal(fraction: float) -> void:
	_medal_fill.visible = _lit < 3 and not _training
	if not _medal_fill.visible:
		return
	var low := 0.0 if _lit < 2 else float(_cuts[_lit - 2])
	var high := float(_cuts[_lit - 1])
	var side := _paw_icons[_lit].size.x
	var fill := roundf(clampf((fraction - low) / maxf(high - low, 0.001), 0.0, 1.0) * side)
	if fill == _hud_fill:
		return
	_hud_fill = fill
	_medal_fill.position = _paw_icons[_lit].position + Vector2(0.0, side - fill)
	_medal_fill.size = Vector2(side, fill)
	_medal_fill_art.position = Vector2(0.0, fill - side)
	_bar_fill.size = Vector2(_bar_position(fraction) * _bar_back.size.x, 8.0)


func _shine(node: Control) -> void:
	if Motion.reduced or manual:
		return
	node.self_modulate = Color(1.8, 1.7, 1.3)
	node.create_tween().tween_property(node, "self_modulate", Color.WHITE, 0.5)


## As cinco patinhas da trilha em curso (acendem a cada uma pega).
func _refresh_trail() -> void:
	var active := -1
	for trail: int in _trail_puffs:
		var span: Array = _trail_puffs[trail]
		if run.x >= float(span[0]) - 150.0 and run.x <= float(span[1]):
			active = trail
	var code := -1 if active < 0 else active * 10 + int(run.puffs_got[active])
	if code == _hud_trail:
		return
	_hud_trail = code
	if _scent_row.visible != (active >= 0):
		_scent_row.visible = active >= 0
		_place_line3()
	if active >= 0:
		var got := int(run.puffs_got[active])
		for i in 5:
			_scent_icons[i].texture = _hud_tex("paw" if i < got else "paw_off")


# --- Barra do caminho ----------------------------------------------------------------------------------------------

## Trilho, preenchimento, patinha, bandeira e só os três ossos como marcas (cinza até pegar).
func _draw_track() -> void:
	var w := _track.size.x
	var y := _track.size.y * 0.5
	_three(_track, _hud_tex("track"), Rect2(0.0, y - 12.0, w, 24.0))
	if progress > 0.0:
		_three(_track, _hud_tex("fill"), Rect2(5.0, y - 7.0, clampf(progress * w - 5.0, 14.0, w - 10.0), 14.0))
	_track.draw_texture_rect(_hud_tex("flag"), Rect2(w - 30.0, y - 19.0, 28.0, 30.0), false)
	# Uma marca por osso do passeio, no máximo três: os já pegos e o próximo; as coladas se afastam.
	var marks: Array = []
	var ahead := false
	for mark: Array in _bone_marks:
		var got := _ev.has(int(mark[1])) and str(_ev[int(mark[1])].phase) == "done"
		if _bone_marks.size() > 3 and not got:
			if ahead or float(mark[0]) < progress:
				continue
			ahead = true
		if marks.size() < 3:
			marks.append([float(mark[0]), got])
	var last := -100.0
	for i in marks.size():
		var room := w - 44.0 - 16.0 * float(marks.size() - 1 - i)
		var x := minf(maxf(clampf(float(marks[i][0]) * w, 14.0, room), last + 16.0), room)
		last = x
		_track.draw_texture_rect(_hud_tex("bone" if marks[i][1] else "bone_off"), Rect2(x - 8.0, y - 7.0, 16.0, 14.0), false,
				Color.WHITE if marks[i][1] else Color(1, 1, 1, 0.9))


# --- Fim -----------------------------------------------------------------------------------------------------------

## Fim do treino: nada de relatório. "Chegamos na Praça!" (a 1ª vez) ou "Pronto!"; o botão verde é a única saída.
func _train_done() -> void:
	state = "training_done"
	var cfg: Dictionary = _rules.get("training", {})
	_finish.hide()
	_set_hint("")
	_tut.call("show_done", str(cfg.get("arrival_title" if _arrival else "done_title", "Pronto!")),
			str(cfg.get("arrival_text" if _arrival else "done_text", "")), str(cfg.get("go" if _arrival else "back", "Ir")))
	Haptics.success()


## O botão do cartão final: as dicas que o treino ensinou ficam vistas; o resto é o da `LeashWalk`.
func _train_finish() -> void:
	if finished:
		return
	for id: String in ["hold", "awning", "bone", "scent"]:
		GameState.see_leash_hint("course_" + id)
	super._train_finish()

func complete(early: bool = false) -> void:
	if finished:
		return
	if state == "done":
		return
	if _training:
		_train_done()
		return
	report = LeashCourse.report_of(plan, run, _elapsed, clampf(progress, 0.0, 1.0) if early else -1.0)
	state = "done"
	outcome = GameState.leash_walk_finish(str(plan.id), report)
	if outcome.has("error"):
		Events.toast_requested.emit(str(outcome.error))
		_close()
		return
	finished = true
	state = "done"
	_release_host()
	current = null
	hide()
	queue_free()
