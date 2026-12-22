class_name LeashRun
extends LeashWalk
## Passear junto de plataforma (plano "passeio_plataforma", etapa B): a tela do percurso de `LeashCourse`. Reaproveita da
## `LeashWalk` o abrir/fechar, o X com confirmação, a aba que pergunta, a faixa de nível e os botões; o resto é daqui.
## A corrida anda em passo fixo de 1/60 (`LeashCourse.Run`) e o desenho é interpolado entre os dois últimos passos.
## Pular = apertar/soltar (segurar vai mais alto); Agachar = segurar. Nada para o mundo.
## Nós: `LeashSky`, `LeashMid`, `LeashLawn`, `LeashWorld` (`LeashTiro`, `LeashLais`, `LeashLine`, `LeashBubble`, camadas
## `Layer_*`), `LeashStage` (faixa de nível e `LeashSay`), `LeashProgress`, `LeashScore` (`TreatCount`,
## `Bone_0..2`, `Paw_0..2`, `PawBar`, `Power_*`, `ScentPaws`), `LeashCombo`, `LeashHint`, `LeashFinish`, `PadDuck`, `PadJump`,
## `LeashConfirm`. API de teste: `manual`, `tick`, `jump_press`, `jump_release`, `duck_press`, `duck_release`, `run`,
## `world_data()`, `hint_active()`.

const WorldScript := preload("res://scripts/ui/leash_run_world.gd")
const COURSE_DIR := "res://assets/sprites/ui/leash/course/"
const TIRO_AT := 122.0        # u da borda esquerda até o Tiro (a Laís aparece inteira atrás)
const GROUND_ABOVE_PADS := 62.0
const CAM_RISE := 235.0
const CAM_MAX := 90.0
const HINT_SECONDS := 1.3
const HINT_SPEED := 0.35
const ENDING_SECONDS := 1.35
const STEP := 1.0 / 60.0
const HUD_ROW_A := 92.0       # abaixo do topo: patinhas da trilha e bolinhas de poder
const HUD_ROW_B := 122.0      # frase OU dica (uma de cada vez)
const COMBO_COLORS := [Color("8d8378"), Color("e8a21c"), Color("ef7f22"), Color("e8513f"), Color("c74bb8")]

var run: LeashCourse.Run

var _w: Dictionary = {}
var _course: Dictionary = {}
var _par := 1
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
var _badge_shake := 0.0
var _badge_grey := 0.0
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
var _score_back: Panel
var _bar_back: Panel
var _marks: Array[ColorRect] = []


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
	_training = false
	_arrival = false
	for i in _events.size():
		_ev[i] = {"phase": "wait"}
	_best_score = GameState.leash_record(route)
	_par = maxi(1, LeashCourse.par(plan))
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
	_combo.theme = HomeUi.theme(32, Palette.HONEY, Palette.WOOD_INK, 8)
	_combo.hide()
	add_child(_combo)
	_hint = StepCardUi.wood("", 18, Palette.WOOD_CREAM)
	_hint.name = "LeashHint"
	_hint.theme = HomeUi.theme(18, Palette.WOOD_CREAM, Palette.WOOD_INK, 6)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_stylebox_override("normal", _hint_box())
	_hint.hide()
	add_child(_hint)
	_finish = BagUi.plain_button(finish_early)
	_finish.name = "LeashFinish"
	_finish.custom_minimum_size = Vector2(FrameCard.TAP, FrameCard.TAP)
	_finish.size = _finish.custom_minimum_size
	CookV2.contained(_finish, "close", _finish.size / 2.0, 36.0, "Art")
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


## Placar limpo: biscoitos | 3 ossos | 3 patinhas com a barrinha; embaixo, as patinhas da trilha e os poderes.
func _build_score() -> void:
	_score = _node("LeashScore", self)
	_score_back = _panel(_score, "ScoreBack", _box_style(Color(Palette.WOOD_INK, 0.62), 20))
	_picture(_score, "TreatIcon", _course_tex("treat_0"), Vector2(8, 7), 28.0)
	_treat_label = StepCardUi.wood("0", 20, Palette.WOOD_CREAM)
	_treat_label.name = "TreatCount"
	_treat_label.position = Vector2(41, 6)
	_treat_label.size = Vector2(52, 30)
	_treat_label.pivot_offset = Vector2(12, 15)
	_score.add_child(_treat_label)
	_badge = Control.new()
	_badge.name = "ComboBadge"
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.size = Vector2(36, 36)
	_badge.pivot_offset = Vector2(18, 18)
	_badge.draw.connect(_draw_combo_ring)
	_score.add_child(_badge)
	_badge_label = StepCardUi.wood("×1", 17, Palette.WOOD_CREAM)
	_badge_label.name = "ComboValue"
	_badge_label.theme = HomeUi.theme(17, Palette.WOOD_CREAM, Palette.WOOD_INK, 5)
	_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_badge_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_badge.add_child(_badge_label)
	for i in 3:
		_bone_icons.append(_picture(_score, "Bone_%d" % i, _course_tex("bone_slot"), Vector2.ZERO, 32.0))
	for i in 3:
		_paw_icons.append(_picture(_score, "Paw_%d" % i, _leash_tex("paw_empty"), Vector2.ZERO, 26.0))
	_bar_back = _panel(_score, "PawBar", _box_style(Color(1, 1, 1, 0.3), 4, Palette.WOOD_INK, 1))
	_bar_fill = ColorRect.new()
	_bar_fill.color = Palette.HONEY
	_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_back.add_child(_bar_fill)
	for i in 2:
		var mark := ColorRect.new()
		mark.color = Palette.WOOD_CREAM
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bar_back.add_child(mark)
		_marks.append(mark)
	for id: String in ["magnet", "bandana", "turbo"]:
		var icon := _picture(_score, "Power_" + id, _course_tex("power_" + id), Vector2.ZERO, 30.0)
		icon.hide()
		_power_icons[id] = icon
	_scent_row = Control.new()
	_scent_row.name = "ScentPaws"
	_scent_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_score.add_child(_scent_row)
	_panel(_scent_row, "ScentBack", _box_style(Color(Palette.WOOD_INK, 0.62), 12)).size = Vector2(124, 24)
	for i in 5:
		_scent_icons.append(_picture(_scent_row, "Scent_%d" % i, _course_tex("puff"), Vector2(7 + i * 22, 1), 22.0))
	_scent_row.hide()


func _layout() -> void:
	if _world == null:
		return
	var k := _k()
	var top := Hud.ROW1_TOP
	var pad_h := maxf(PAD_H, PAD_H * k)
	var pad_w := (size.x - 24.0 * k - 24.0 * k) * 0.5
	var pad_y := _tab_top() - PAD_GAP - pad_h
	_ground = pad_y - GROUND_ABOVE_PADS * k
	_pad_duck.position = Vector2(12.0 * k, pad_y)
	_pad_duck.size = Vector2(pad_w, pad_h)
	_pad_jump.position = Vector2(size.x - 12.0 * k - pad_w, pad_y)
	_pad_jump.size = Vector2(pad_w, pad_h)
	_track.position = Vector2(12.0 * k, top + 4.0)
	_finish.position = Vector2(size.x - 4.0 * k - _finish.size.x, top - 2.0)
	_track.size = Vector2(_finish.position.x - 8.0 - _track.position.x, 32.0)
	_score.position = Vector2(10.0, top + 44.0)
	var width := size.x - 20.0
	_score.size = Vector2(width, 44.0)
	_score_back.size = Vector2(width, 44.0)
	_badge.position = Vector2(82.0, 4.0)
	# Só os lugares que este passeio tem (o primeiro traz um osso só).
	var slots := clampi((_w.get("bones", []) as Array).size(), 0, 3)
	var bones_x := width * 0.5 - 45.0 + (3 - slots) * 17.5
	for i in 3:
		_bone_icons[i].visible = i < slots
		_bone_icons[i].position = Vector2(bones_x + i * 35.0, 6.0)
	var paws_x := width - 98.0
	for i in 3:
		_paw_icons[i].position = Vector2(paws_x + i * 31.0, 3.0)
	_bar_back.position = Vector2(paws_x, 31.0)
	_bar_back.size = Vector2(88.0, 8.0)
	var thresholds: Array = _course.get("paws", [0.25, 0.5])
	for i in 2:
		_marks[i].position = Vector2(88.0 * _bar_position(float(thresholds[i])) - 1.0, 0.0)
		_marks[i].size = Vector2(2.0, 8.0)
	var n := 0
	for id: String in _power_icons:
		(_power_icons[id] as TextureRect).position = Vector2(6.0 + n * 33.0, HUD_ROW_A - 46.0)
		n += 1
	_scent_row.position = Vector2(width - 130.0, HUD_ROW_A - 43.0)
	_stage.position = Vector2(0.0, top + 100.0)
	_stage.size = Vector2(size.x, maxf(_ground - top - 100.0, 120.0))
	_set_hint(_hint.text)
	_warm_up()
	for layer: Node2D in [_sky, _mid, _lawn]:
		layer.queue_redraw()
	_pad_duck.queue_redraw()
	_pad_jump.queue_redraw()
	_refresh_hud()
	_apply_camera()


## A barrinha vai até um pouco além do limite da 3ª patinha (senão as marcas ficam espremidas no começo).
func _bar_position(fraction: float) -> float:
	var thresholds: Array = _course.get("paws", [0.25, 0.5])
	return clampf(fraction / (float(thresholds[-1]) * 1.25), 0.0, 1.0)


# --- Fundo ---------------------------------------------------------------------------------------------------------

func _sky_scale() -> float:
	return (_ground + 130.0 * _k()) / 1400.0


func _paint_sky(node: Node2D) -> void:
	var texture := _any_tex(COURSE_DIR + "sky.webp")
	var s := _sky_scale()
	var width := size.x + texture.get_width() * s + 8.0
	var height := texture.get_height() * s
	node.draw_texture_rect_region(texture, Rect2(0.0, 0.0, width, height), Rect2(0.0, 2.0, width / s, texture.get_height() - 4.0))
	node.draw_rect(Rect2(0.0, height - 1.0, width, maxf(size.y - height, 0.0) + 1.0), Color("7fae4a"))


func _mid_base() -> float:
	return _ground - 58.0 * _k()


func _paint_mid(node: Node2D) -> void:
	var texture := _any_tex(COURSE_DIR + "mid.webp")
	var s := _k() * 0.5
	var height := texture.get_height() * s
	var width := size.x + texture.get_width() * s + 8.0
	node.draw_texture_rect_region(texture, Rect2(0.0, _mid_base() - height, width, height),
			Rect2(0.0, 3.0, width / s, texture.get_height() - 5.0), Color(1, 1, 1, 0.8))


## Gramado distante em degradê (pedaço do próprio céu): esconde a base reta do fundo do meio sobre o lago e os vãos.
func _paint_lawn(node: Node2D) -> void:
	var texture := _any_tex(COURSE_DIR + "sky.webp")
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
	_mid.position = Vector2(-fposmod(travel * 0.3, 1181.0 * 0.5 * k), _cam_y * k * 0.35)


# --- Entradas ------------------------------------------------------------------------------------------------------

func _pad_released(kind: String) -> void:
	if kind == "duck":
		duck_release()
	elif kind == "jump" and not ("jump" in _pads.values()):
		jump_release()
	_pad_jump.queue_redraw()


func _pad_pressed(kind: String) -> void:
	match kind:
		"jump":
			jump_press()
		"duck":
			duck_press()


func jump_press() -> void:
	if finished or confirming or state != "walk":
		return
	_jump_flash = _time
	run.press_jump()
	_inputs.append({"t": snappedf(run.t, 0.001), "act": "tap"})
	Haptics.tap()
	_pad_jump.queue_redraw()


func jump_release() -> void:
	if run != null and run.jump_held:
		run.release_jump()
		_pad_jump.queue_redraw()


func duck_press() -> void:
	if finished or confirming or state != "walk":
		return
	run.press_duck()
	_inputs.append({"t": snappedf(run.t, 0.001), "act": "duck"})
	Haptics.tap()
	_pad_duck.queue_redraw()


func duck_release() -> void:
	if run != null and run.duck_held:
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
	return false


func _pad_down(kind: String) -> bool:
	for value: Variant in _pads.values():
		if str(value) == kind:
			return true
	if kind == "jump":
		return _time - _jump_flash < 0.12
	return duck_held()


func _pad_glow(_kind: String) -> float:
	return 0.0  # o brilho da dica é o `PadGlow` (só muda a transparência, sem redesenhar o botão)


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
	if state == "ending":
		_ending += delta
		progress = 1.0
		_apply_view(delta)
		PerfRecorder.end("leash_run.tick", started)
		if _ending >= ENDING_SECONDS:
			complete()
		return
	var slow := HINT_SPEED if _hint_left > 0.0 else 1.0
	_acc += minf(delta, 0.2) * slow
	while _acc >= STEP - 0.0001 and not run.done:
		_prev_x = run.x
		_prev_y = run.y
		_prev_t = run.t
		run.step()
		_acc -= STEP
		for ev: Dictionary in run.out:
			_on_event(ev)
	var alpha := clampf(_acc / STEP, 0.0, 1.0)
	_view = Vector3(lerpf(_prev_x, run.x, alpha), lerpf(_prev_y, run.y, alpha), lerpf(_prev_t, run.t, alpha))
	progress = clampf(run.t / float(_w.seconds), 0.0, 1.0)
	_clock = run.t
	_tick_hints(delta)
	_apply_view(delta)
	_refresh_hud()
	if run.done and state == "walk":
		_begin_ending()
	PerfRecorder.end("leash_run.tick", started)


func _apply_view(delta: float) -> void:
	var x := _view.x
	var y := _view.y
	if state == "ending":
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
		"shield":
			_shake = 0.15
			_message(_text("shield"), "ok")
		"splash":
			_shake = 0.2
			Haptics.error()
			_message(_text("splash"), "neutral")
		"launch":
			Haptics.success()
			_message(_text("launch"), "gold")
		"scare_ok":
			_done_event(int(ev.event))
			_message(_text("scare_ok"), "ok")
		"scare_miss":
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
	_say.position = Vector2((size.x - _say.size.x) * 0.5, Hud.ROW1_TOP + HUD_ROW_B - _stage.position.y)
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
	for px_color: Array in [[18, Palette.WOOD_CREAM, 6], [18, CookV2.INK, 0], [17, Palette.WOOD_CREAM, 5], [20, Palette.WOOD_CREAM, 0], [32, Palette.HONEY, 8]]:
		var label := StepCardUi.wood(all, int(px_color[0]), px_color[1])
		label.theme = HomeUi.theme(int(px_color[0]), px_color[1], Palette.WOOD_INK, int(px_color[2]))
		label.modulate.a = 0.004
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.clip_text = true
		label.size = Vector2(size.x, 40)
		add_child(label)
		get_tree().create_timer(0.2).timeout.connect(label.queue_free)


## Anel do combo: quanto falta para o próximo multiplicador.
func _draw_combo_ring() -> void:
	var color: Color = COMBO_COLORS[clampi(_badge_mult - 1, 0, COMBO_COLORS.size() - 1)]
	if _badge_grey > 0.0:
		color = COMBO_COLORS[0]
	var center := Vector2(18, 18)
	_badge.draw_circle(center, 17.0, Palette.WOOD_INK)
	_badge.draw_circle(center, 12.5, color)
	_badge.draw_arc(center, 14.8, 0.0, TAU, 28, Color(1, 1, 1, 0.22), 3.0, true)
	if _badge_frac > 0.0:
		_badge.draw_arc(center, 14.8, -PI * 0.5, -PI * 0.5 + TAU * _badge_frac, 28, Color("ffe36b"), 3.0, true)


func _tick_badge(delta: float) -> void:
	var points: Dictionary = _course.points
	var every := int(points.mult_every)
	var top := int(points.mult_max)
	var mult := mini(top, 1 + run.chain / every)
	if run.chain != _badge_chain or mult != _badge_mult:
		if run.chain < _badge_chain:
			_badge_shake = 0.45
			_badge_grey = 0.8
		var rose := mult > _badge_mult
		_badge_chain = run.chain
		_badge_mult = mult
		_badge_frac = 1.0 if mult >= top else float(run.chain % every) / float(every)
		_badge_label.text = "×%d" % mult
		_badge.scale = Vector2.ONE * (1.0 + 0.05 * float(mult - 1))
		_badge.queue_redraw()
		if rose:
			_combo.text = "×%d" % mult
			_combo.reset_size()
			_combo.pivot_offset = _combo.size * 0.5
			_combo.show()
			_combo_left = 0.85
			_bump(_combo)
	if _badge_grey > 0.0:
		_badge_grey -= delta
		if _badge_grey <= 0.0:
			_badge.queue_redraw()
	if _badge_shake > 0.0:
		_badge_shake -= delta
		_badge.position.x = 82.0 + (sin(_time * 70.0) * 3.0 if _badge_shake > 0.0 and not Motion.reduced else 0.0)


## O osso pego voa até o lugar dele no placar; o lugar acende quando ele chega.
func _fly_bone(x: float, y: float, slot: int) -> void:
	var from := _world.position + Vector2(x, -y) * _k() - Vector2(18, 18)
	var icon := _picture(self, "BoneFly_%d" % slot, _course_tex("bone"), from, 36.0)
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
		var to := _score.position + slot.position - Vector2(2, 2)
		var node: TextureRect = item.node
		var ease_f := f * f * (3.0 - 2.0 * f)
		node.position = (item.from as Vector2).lerp(to, ease_f) + Vector2(0.0, -sin(f * PI) * 40.0)
		node.scale = Vector2.ONE * (1.0 + 0.5 * sin(f * PI))
		if f >= 1.0:
			node.queue_free()
			_flying.remove_at(i)
			_refresh_bones()
			_bump(slot)
			continue
		i += 1


func _refresh_bones() -> void:
	var shown := run.bones - _flying.size()
	if shown == _hud_bones:
		return
	_hud_bones = shown
	for i in 3:
		_bone_icons[i].texture = _course_tex("bone" if i < shown else "bone_slot")
		_bone_icons[i].modulate = Color.WHITE if i < shown else Color(1, 1, 1, 0.85)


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


func _hint_offer(id: String, pad: String) -> bool:
	if _hint_left > 0.0 or _hint_wait > 0.0 or state != "walk" or id in _seen_hints or GameState.leash_hint_seen("course_" + id):
		return false
	_seen_hints.append(id)
	_hint_id = id
	_hint_left = HINT_SECONDS
	_glow_kind = pad
	_set_hint(str(_course.get("texts", {}).get("hints", {}).get(id, "")))
	_say.hide()
	_say_left = 0.0
	if pad != "":
		var target := _pad_jump if pad == "jump" else _pad_duck
		var k := _k()
		_glow.add_theme_stylebox_override("panel", _box_style(Color(0, 0, 0, 0), int(27.0 * k), Color("ffeb73"), int(5.0 * k)))
		_glow.position = target.position - Vector2(3.0, 3.0) * k
		_glow.size = target.size + Vector2(6.0, 0.0) * k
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
		if bool(plat.bounce) and _hint_offer("awning", "jump"):
			return
		if bool(plat.launch) and _hint_offer("seesaw", ""):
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
	_refresh_bones()
	if not _record_done and _best_score > 0 and run.score > _best_score:
		_record_done = true
		_treat_label.add_theme_color_override("font_color", Color("ffd23f"))
		_bump(_treat_label)
		Haptics.success()
		_message(str(_course.get("texts", {}).get("record", "Novo recorde!")), "gold")
	var fraction := clampf(float(run.score) / float(_par), 0.0, 1.0)
	var lit := 1
	for threshold: Variant in _course.get("paws", [0.25, 0.5]):
		if fraction >= float(threshold) - 0.0001:
			lit += 1
	_lit = mini(3, lit)
	if _lit != _hud_paws:
		for i in 3:
			_paw_icons[i].texture = _leash_tex("paw_gold" if i < _lit else "paw_empty")
			if _hud_paws >= 0 and i >= _hud_paws and i < _lit:
				_bump(_paw_icons[i])
		_hud_paws = _lit
	var fill := roundf(_bar_position(fraction) * _bar_back.size.x)
	if fill != _hud_fill:
		_hud_fill = fill
		_bar_fill.size = Vector2(fill, _bar_back.size.y)
	var powers := ("m" if run.magnet_left > 0.0 else "") + ("b" if run.shield else "") + ("t" if run.turbo_left > 0.0 else "")
	if powers != _hud_powers:
		_hud_powers = powers
		(_power_icons.magnet as Control).visible = run.magnet_left > 0.0
		(_power_icons.bandana as Control).visible = run.shield
		(_power_icons.turbo as Control).visible = run.turbo_left > 0.0
	_refresh_trail()
	if absf(progress - _track_at) >= 0.004:
		_track_at = progress
		_track.queue_redraw()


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
	_scent_row.visible = active >= 0
	if active >= 0:
		var got := int(run.puffs_got[active])
		for i in 5:
			_scent_icons[i].modulate = Color.WHITE if i < got else Color(0.45, 0.4, 0.45, 0.7)


# --- Barra do caminho ----------------------------------------------------------------------------------------------

## Trilho, preenchimento, patinha, bandeira e só os três ossos como marcas (cinza até pegar).
func _draw_track() -> void:
	var w := _track.size.x
	var y := _track.size.y * 0.5
	_track.draw_style_box(_rail, Rect2(0.0, y - 6.0, w, 12.0))
	if progress > 0.0:
		_track.draw_style_box(_rail_fill, Rect2(2.0, y - 4.0, maxf(8.0, (w - 4.0) * progress), 8.0))
	for mark: Array in _bone_marks:
		var x := clampf(float(mark[0]) * w, 16.0, w - 30.0)
		var got := _ev.has(int(mark[1])) and str(_ev[int(mark[1])].phase) == "done"
		_track.draw_texture_rect(_course_tex("bone" if got else "bone_slot"), Rect2(x - 11.0, y - 11.0, 22.0, 22.0), false)
	var thumb := Vector2(clampf(progress * w, 12.0, w - 12.0), y)
	_track.draw_texture_rect(_leash_tex("paw_gold"), Rect2(thumb - Vector2(13, 13), Vector2(26, 26)), false)
	_track.draw_texture_rect(_leash_tex("progress_flag"), Rect2(w - 20.0, -4.0, 24.0, 36.0), false)


# --- Fim -----------------------------------------------------------------------------------------------------------

func complete(early: bool = false) -> void:
	if finished:
		return
	if state == "done":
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
