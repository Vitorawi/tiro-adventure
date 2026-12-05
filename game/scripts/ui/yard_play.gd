class_name YardPlay
extends Control
## Brincadeiras do Sítio. O palco converte o toque em coordenadas relativas para o GameState.

const FARM := preload("res://assets/sprites/areas/farm/figma_cena.webp")
const GRASS := preload("res://assets/sprites/areas/common/grass_ground.png")
const HEN := preload("res://assets/sprites/areas/farm/chicken.png")
const FLOWER := preload("res://assets/sprites/ui/icons/item_wildflower.png")
const RUG := preload("res://assets/sprites/areas/house/paw_rug.png")
const INK := Color("59391e")
const PRESS_RADIUS := 31.0
const YARD_DIR := "res://assets/sprites/ui/yard/"
const TOP_DIR := "res://assets/sprites/ui/cook_together/"
const SOFT := CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
## Altura (px da tela, em 360 de largura) de cada pose do Tiro na Bolinha e para onde a arte olha.
const POSE_H := {"sit": 92.0, "run": 78.0, "jump": 88.0, "carry": 82.0, "bark": 88.0, "mud": 90.0}
const POSE_LEFT := {"run": true, "jump": true}
const POSE_RIGHT := {"carry": true, "bark": true}
static var current: YardPlay

var kind := ""
var round_data: Dictionary
var result: Dictionary = {}
var landing: Dictionary = {}
var _rules: Dictionary
var _stage: Control
var _dog: TextureRect
var _animator: PetAnimator
var _score: Label
var _record: Label
var _hint: Label
var _feedback: Label
var _jump: Button
var _again: Button
var _track: ProgressBar
var _finger := Vector2.ZERO
var _start := Vector2.ZERO
var _dragging := false
var _pointer := -1
var _jump_pose := false
var _dog_at := Vector2(0.70, 0.70)
var _motion: Tween
var _squeaker: AudioStreamPlayer
# Bolinha (arte do Scenario): fundo, placar de madeira, poses do Tiro e cartão do fim.
var _home := Vector2(0.70, 0.70)
var _bg: Control
var _top: Control
var _turn_label: Label
var _feedback_pill: PanelContainer
var _result_card: PanelContainer
var _result_score: Label
var _result_record: Label
var _result_rewards: Label
var _main: Node
var _tex: Dictionary = {}
var _boxes: Dictionary = {}
var _time := 0.0
var _turn := 0
var _pose := "sit"
var _pose_until := 0.0
var _returning := false
var _face_left := false
var _hen_flap_until := 0.0


static func open() -> void:
	Places.open("farm", "week_yard")


static func menu() -> Control:
	var column := UiKit.vbox(8)
	column.set_meta("sheet_wood", true)
	var modes := [
		["ball", "Bolinha no quintal", "YardBall"],
		["rope", "Cabo de guerra", "YardRope"],
		["hide", "Esconde-esconde", "YardHide"],
		["name", "Tiro!", "YardName"],
	]
	for mode: Array in modes:
		var id := str(mode[0])
		var caption := str(mode[1])
		var locked := not GameState.yard_open(id)
		var button := StepCardUi.locked_button(caption) if locked else WelcomeSheet._button(caption, false, 240, str(mode[2]), start.bind(id))
		button.name = str(mode[2])
		button.disabled = locked
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 48.0
		column.add_child(button)
	return column


static func start(mode: String) -> void:
	if is_instance_valid(current): return
	if mode == "hide":
		var hide := HideSeekUi.new()
		hide.name = "YardHideSeek"
		var error := hide.start_yard()
		if error != "":
			hide.free()
			Events.toast_requested.emit(error)
		else:
			Events.sheet_requested.emit("Esconde-esconde", hide)
		return
	var round := GameState.start_yard_round(mode)
	if round.has("error"):
		Events.toast_requested.emit(str(round.error))
		return
	var game := YardPlay.new()
	game.kind = mode
	game.round_data = round
	game.name = "YardPlay"
	current = game
	Events.sheet_close_requested.emit()
	var root := GameState.get_tree().root
	var host := root.get_node_or_null("Main")
	(host if host != null else root).add_child(game)


func _ready() -> void:
	_rules = GameState.yard_rules()
	if kind == "ball":
		_build_ball()
		_begin()
		return
	z_index = 13
	z_as_relative = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = HomeUi.theme(17)
	var background := ColorRect.new()
	background.color = Color("f1e4c8")
	add_child(background)
	StepCardUi.stretch(background)
	BagUi.frame(self, "frame", Vector4(14, 150, 14, 77), "YardFrame")
	var padding := MarginContainer.new()
	add_child(padding)
	StepCardUi.stretch(padding)
	for side: String in ["left", "right", "top", "bottom"]:
		padding.add_theme_constant_override("margin_" + side, 24)
	var column := UiKit.vbox(8)
	padding.add_child(column)
	var header := UiKit.hbox(8)
	column.add_child(header)
	var title := StepCardUi.wood(str({"ball": "Bolinha no quintal", "rope": "Cabo de guerra", "name": "Tiro!"}[kind]), 24)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(WelcomeSheet._button("Sair", false, 57.0, "YardExit", _close))
	var scoreboard := UiKit.hbox(6)
	column.add_child(scoreboard)
	var score_inset := Control.new()
	score_inset.custom_minimum_size.x = 10.0
	scoreboard.add_child(score_inset)
	_score = StepCardUi.wood("", 18)
	_score.name = "YardScore"
	_score.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scoreboard.add_child(_score)
	_record = StepCardUi.wood("", 17)
	_record.name = "YardRecord"
	_record.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	scoreboard.add_child(_record)
	scoreboard.visible = kind != "name"
	_stage = Control.new()
	_stage.name = "YardStage"
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage.clip_contents = true
	_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_stage.draw.connect(_draw_stage)
	_stage.resized.connect(_stage.queue_redraw)
	_stage.gui_input.connect(_stage_input)
	column.add_child(_stage)
	_dog = UiKit.icon(null, 154)
	_dog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_dog)
	_animator = PetAnimator.new()
	add_child(_animator)
	_animator.setup(_dog)
	if kind == "ball":
		_squeaker = AudioStreamPlayer.new()
		_squeaker.stream = _squeak_sound()
		add_child(_squeaker)
	_track = ProgressBar.new()
	_track.max_value = 1.0
	_track.show_percentage = false
	_track.custom_minimum_size.y = 12
	_track.add_theme_stylebox_override("background", UiKit.surface(Color("dfc59a"), 5))
	_track.add_theme_stylebox_override("fill", UiKit.surface(Color("a86c38"), 5))
	_track.visible = kind == "rope"
	column.add_child(_track)
	_hint = _centered_copy(column, "YardHint", 16, 42)
	_feedback = _centered_copy(column, "YardFeedback", 17, 48)
	var actions := Control.new()
	actions.custom_minimum_size.y = 55
	column.add_child(actions)
	_jump = StepCardUi.go_button("Pula!", _jump_now)
	_jump.name = "YardJump"
	_again = StepCardUi.go_button("Jogar de novo", _restart)
	_again.name = "YardAgain"
	for button: Button in [_jump, _again]:
		actions.add_child(button)
		StepCardUi.stretch(button)
		button.hide()
	_begin()


func _centered_copy(parent: Control, node_name: String, font_size: int, height: int) -> Label:
	var copy := StepCardUi.wood("", font_size)
	copy.name = node_name
	copy.custom_minimum_size.y = height
	copy.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	copy.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(copy)
	return copy


func _begin() -> void:
	result.clear()
	landing.clear()
	_feedback.text = ""
	_again.hide()
	_track.visible = kind == "rope"
	_track.value = 0.0
	_dog_at = _home if kind == "ball" else Vector2(0.50, 0.39)
	match kind:
		"ball":
			_pose = "sit"
			_pose_until = 0.0
			_returning = false
			_hint.text = _aim_hint()
			_feedback.text = "A bolinha quica na ponte!" if round_data.variant.lake else ("A bolinha que apita vai mais longe!" if round_data.variant.squeak else "")
			if _result_card != null: _result_card.hide()
		"rope":
			_hint.text = "Segure a cordinha. Solte quando a barra ficar verde!"
		"name":
			_hint.text = "Tiro ouviu você!"
			_animator.play_lesson_pose(&"head_tilt")
			_move_dog(Vector2(0.50, 0.75), 0.75)
	_sync_score(0, 0)
	_stage.queue_redraw()


func _squeak_sound() -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 16000
	var samples := PackedByteArray()
	var length := 2240
	samples.resize(length * 2)
	var phase := 0.0
	for i in length:
		var t := float(i) / length
		phase += TAU * lerpf(1550.0, 680.0, t) / stream.mix_rate
		var envelope := sin(PI * t) * (1.0 - t)
		samples.encode_s16(i * 2, roundi((sin(phase) + 0.3 * sin(phase * 2.0)) * envelope * 7200))
	stream.data = samples
	return stream


func _sync_score(turn: int, points: int) -> void:
	if kind == "ball":
		_turn = turn
		var throws := int(_rules.throws)
		_score.text = "%d pts" % points
		_turn_label.text = "%d/%d" % [mini(turn + 1, throws) if not result.get("done", false) else throws, throws]
		_record.text = str(GameState.yard_record())
		if _top != null: _top.queue_redraw()
	elif kind == "rope":
		_score.text = "Puxões  %d/%d" % [turn, int(_rules.pulls)]
		_record.text = "%d no ritmo" % points


func _origin() -> Vector2:
	return _point(_rules.launch.origin) * _stage.size


func _point(pair: Array) -> Vector2:
	return Vector2(float(pair[0]), float(pair[1]))


func _process(_delta: float) -> void:
	var perf := PerfRecorder.begin()
	_process_inner(_delta)
	PerfRecorder.end("yard.process", perf)


func _process_inner(_delta: float) -> void:
	if kind == "ball":
		_ball_tick(_delta)
	_dog.position = _dog_at * _stage.size - _dog.size * Vector2(0.5, 0.84)
	if _dragging or not landing.is_empty(): _stage.queue_redraw()
	if result.get("done", false): return
	match kind:
		"ball":
			if landing.is_empty(): return
			var elapsed := GameState.yard_jump_elapsed(int(round_data.id))
			var jumping := bool(round_data.variant.fetch) and elapsed >= float(_rules.jump.opens) and elapsed <= float(_rules.jump.closes)
			_jump.visible = jumping
			if jumping and not _jump_pose:
				_jump_pose = true
				_animator.play_lesson_pose(&"happy_jump")
				_hop()
			if elapsed >= float(_rules.jump.closes if round_data.variant.fetch else _rules.jump.opens):
				_accept_throw(GameState.yard_finish_throw(int(round_data.id), false))
		"rope":
			var elapsed := GameState.yard_rope_elapsed(int(round_data.id))
			if elapsed < 0.0: return
			var timing: Dictionary = _rules.rope
			_track.value = elapsed / float(timing.max_hold)
			var on_time := elapsed >= float(timing.opens) and elapsed <= float(timing.closes)
			_track.modulate = Color("9be797") if on_time else Color.WHITE
			_hint.text = "Solte agora!" if on_time else ("Solte para o próximo puxão." if elapsed > float(timing.closes) else "Segure…")
		"name":
			var answer := GameState.yard_answer_name(int(round_data.id))
			if not answer.is_empty():
				result = answer
				_hint.text = "Ele veio quando você chamou!"
				_animator.play_lesson_pose(&"pet_head")
				_again.text = "Chamar de novo"
				_again.show()


func _move_dog(destination: Vector2, seconds: float, delay: float = 0.0) -> void:
	if _motion and _motion.is_valid(): _motion.kill()
	if Motion.reduced:
		_dog_at = destination
		return
	_motion = create_tween()
	if delay > 0.0: _motion.tween_interval(delay)
	_motion.tween_property(self, "_dog_at", destination, seconds).set_trans(Tween.TRANS_SINE)


func _hop() -> void:
	if Motion.reduced: return
	var ground := _dog_at
	_move_dog(ground - Vector2(0, 0.085), 0.23)
	_motion.tween_property(self, "_dog_at", ground, 0.35).set_trans(Tween.TRANS_SINE)


func _stage_input(event: InputEvent) -> void:
	if result.get("done", false) or kind == "name" or not landing.is_empty(): return
	if event is InputEventScreenTouch:
		if event.pressed: _press(event.position, event.index)
		elif _dragging and event.index == _pointer: _release(event.position, event.canceled)
	elif event is InputEventScreenDrag and _dragging and event.index == _pointer:
		_finger = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed: _press(event.position, -1)
		elif _dragging and _pointer == -1: _release(event.position, false)
	elif event is InputEventMouseMotion and _dragging and _pointer == -1:
		_finger = event.position
	_stage.accept_event()


func _press(point: Vector2, pointer: int) -> void:
	if _dragging: return
	if kind == "ball" and point.distance_to(_origin()) > maxf(PRESS_RADIUS, 40.0 * _k()): return
	if kind == "rope":
		if point.distance_to(_stage.size * Vector2(0.5, 0.68)) > 72.0: return
		if not GameState.yard_rope_hold(int(round_data.id)): return
	_dragging = true
	_pointer = pointer
	_start = point
	_finger = point


func _release(point: Vector2, canceled: bool) -> void:
	_dragging = false
	_stage.queue_redraw()
	if kind == "rope":
		var pull := GameState.yard_rope_release(int(round_data.id), canceled)
		_hint.text = "Segure a cordinha. Solte no verde!"
		if pull.is_empty(): return
		_track.value = 1.0
		_track.modulate = Color("9be797") if pull.hit else Color.WHITE
		_feedback.text = "No ritmo!" if pull.hit else "Tiro puxou primeiro!"
		_animator.play_lesson_pose(&"lick_paw" if pull.hit else &"head_tilt")
		_sync_score(int(pull.turn), int(pull.score))
		if pull.get("done", false): _finish(pull)
	elif not canceled:
		landing = GameState.yard_throw(int(round_data.id), (_start - point) / _stage.size)
		if landing.is_empty(): return
		_jump_pose = false
		if round_data.variant.squeak: _squeaker.play()
		if not round_data.variant.fetch: _animator.react(&"play")
		_hint.text = "Toque em Pula! quando ele saltar" if round_data.variant.fetch else "Tiro foi buscar!"
		var target: Vector2 = landing.end
		_returning = false
		_move_dog(target + Vector2(0.06, 0.09), float(_rules.jump.opens))


func _jump_now() -> void:
	_accept_throw(GameState.yard_finish_throw(int(round_data.id), true))


func _accept_throw(outcome: Dictionary) -> void:
	if outcome.is_empty(): return
	landing.clear()
	_stage.queue_redraw()
	_jump.hide()
	_feedback.text = str(outcome.label)
	if outcome.jump: _feedback.text = "Pegou no ar! ×2 · +%d pts" % int(outcome.points)
	elif int(outcome.points) > 0: _feedback.text += " · +%d pts" % int(outcome.points)
	match str(outcome.hit):
		"mud": _animator.play_lesson_pose(&"shake_off")
		"hen": _animator.play_lesson_pose(&"bark")
		"pot": _animator.play_lesson_pose(&"look_around")
	var stay := 0.0
	match str(outcome.hit):
		"mud": stay = 1.4
		"hen":
			stay = 1.1
			_hen_flap_until = _time + 1.2
	_pose = {"mud": "mud", "hen": "bark"}.get(str(outcome.hit), "carry")
	for target: Dictionary in _rules.targets:
		if str(target.id) == str(outcome.hit): _face_left = float(target.at[0]) < _dog_at.x
	_pose_until = _time + stay
	_returning = true
	_move_dog(_home, 0.7, stay)
	_hint.text = _aim_hint()
	_sync_score(int(outcome.turn), int(outcome.score))
	if outcome.get("done", false): _finish(outcome)


func _finish(outcome: Dictionary) -> void:
	result = outcome
	var rewards := PackedStringArray()
	if int(outcome.happiness) > 0: rewards.append("+%d Felicidade" % int(outcome.happiness))
	if int(outcome.smart) > 0: rewards.append("Momento de Esperteza")
	if int(outcome.coins) > 0: rewards.append("+%d moedas pelo recorde" % int(outcome.coins))
	_hint.text = "Só por diversão neste período." if not outcome.rewarded else " · ".join(rewards)
	if _hint.text == "": _hint.text = "Contou para crescer!"
	_feedback.text = "Fim da partida!" if kind == "ball" else "Três puxões!"
	_track.hide()
	_animator.play_lesson_pose(&"belly_enter")
	_again.show()
	if kind == "ball": _show_ball_result(outcome)


func _restart() -> void:
	var new_round := GameState.start_yard_round(kind)
	if new_round.has("error"):
		Events.toast_requested.emit(str(new_round.error))
		return
	round_data = new_round
	_begin()


func _close() -> void:
	GameState.cancel_yard_round(int(round_data.id))
	_release_host()
	current = null
	hide()
	queue_free()


func _exit_tree() -> void:
	GameState.cancel_yard_round(int(round_data.id))
	_release_host()
	if current == self: current = null


## Sair pela aba, pelo Esc ou pelo voltar do celular: igual ao botão Sair (nada se perde).
func cancel() -> void:
	_close()


func _release_host() -> void:
	if is_instance_valid(_main) and _main.has_method("set_row2_blocker"):
		_main.call("set_row2_blocker", "yard_play", false)
	_main = null


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_ESCAPE and kind == "ball":
		_close()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and kind == "ball" and is_inside_tree():
		_close()


func _draw_stage() -> void:
	var perf := PerfRecorder.begin()
	_draw_stage_inner()
	PerfRecorder.end("yard.draw_stage", perf)


func _draw_stage_inner() -> void:
	if kind == "ball":
		_draw_yard()
		return
	var extent := _stage.size
	var horizon := extent.y * 0.23
	_stage.draw_texture_rect(GRASS, Rect2(Vector2.ZERO, extent), true, Color("dce1a5"))
	var farm_crop := Rect2(478, 697, 630, 630 * horizon / maxf(extent.x, 1))
	_stage.draw_texture_rect_region(FARM, Rect2(0, 0, extent.x, horizon), farm_crop)
	_stage.draw_line(Vector2(0, horizon), Vector2(extent.x, horizon), Color("704d2f"), 3)
	match kind:
		"ball": _draw_ball_field(extent)
		"rope":
			var center := extent * Vector2(0.50, 0.68)
			var upper := extent * Vector2(0.5, 0.42)
			if _dragging: center.y += 20
			_stage.draw_line(upper, center, INK, 16.0, true)
			_stage.draw_line(upper, center, Color("d6a454"), 10.0, true)
			for i: int in 12:
				var mark := upper.lerp(center, float(i) / 11.0)
				_stage.draw_line(mark + Vector2(-5, -2), mark + Vector2(5, 2), Color("9f653a"), 2.0, true)
			_stage.draw_circle(center, 23, INK, false, 5, true)
			_stage.draw_circle(center, 23, Color("d6a454"), false, 3, true)
		"name":
			var rug := Rect2(extent * Vector2(0.5, 0.80) - Vector2(53, 24), Vector2(106, 48))
			_stage.draw_texture_rect(RUG, rug, false)


func _draw_ball_field(extent: Vector2) -> void:
	if bool(round_data.variant.lake):
		_stage.draw_texture_rect_region(FARM, Rect2(extent * Vector2(0.30, 0.20), extent * Vector2(0.37, 0.23)), Rect2(245, 1050, 385, 300))
		var b: Array = _rules.bridge
		var bridge := Rect2(Vector2(b[0], b[1]) * extent, Vector2(b[2], b[3]) * extent)
		_stage.draw_rect(bridge, INK)
		for i: int in 7:
			var width := bridge.size.x / 7.0
			_stage.draw_rect(Rect2(bridge.position + Vector2(i * width + 1, 2), Vector2(width - 2, bridge.size.y - 4)), Color("d29b53"))
	if round_data.variant.fetch:
		for band: float in _rules.bands:
			_stage.draw_dashed_line(Vector2(0, band * extent.y), Vector2(extent.x, band * extent.y), Color("f9eec5b0"), 2, 8, true, true)
		for target: Dictionary in _rules.targets:
			_draw_target(str(target.id), _point(target.at) * extent)
	if result.get("done", false): return
	var ball_at := _origin()
	if not landing.is_empty():
		var elapsed := GameState.yard_jump_elapsed(int(round_data.id))
		var path_time := clampf(elapsed / float(_rules.jump.opens), 0.0, 1.0)
		var target: Vector2 = landing.end
		if landing.bounce:
			var bridge: Vector2 = landing.bridge
			ball_at = _origin().lerp(bridge * extent, path_time * 2) if path_time < 0.5 else (bridge * extent).lerp(target * extent, path_time * 2 - 1)
		else:
			ball_at = _origin().lerp(target * extent, path_time)
		if not Motion.reduced: ball_at.y -= sin(path_time * PI) * 51.0
	elif _dragging:
		var flight := GameState.yard_flight(int(round_data.id), (_start - _finger) / extent)
		if not flight.is_empty():
			var target: Vector2 = flight.end
			var first := flight.get("bridge", target) as Vector2
			_stage.draw_dashed_line(ball_at, first * extent, Color("fff5d8"), 4, 8, true, true)
			if flight.bounce: _stage.draw_dashed_line(first * extent, target * extent, Color("f5d470"), 4, 8, true, true)
			ball_at += (_finger - _start).limit_length(42)
	var color := Color("efa84a") if round_data.variant.squeak else Color("be553e")
	_stage.draw_circle(ball_at + Vector2(0, 4), 17, Color("633c2855"), true, -1, true)
	_stage.draw_circle(ball_at, 16, INK, true, -1, true)
	_stage.draw_circle(ball_at, 13, color, true, -1, true)
	_stage.draw_arc(ball_at + Vector2(-3, 0), 8, -1.2, 1.1, 9, Color("ffdda4"), 2, true)


func _draw_target(id: String, at: Vector2) -> void:
	match id:
		"arch":
			_stage.draw_arc(at, 22, PI, TAU, 20, Color("49643b"), 7, true)
			for offset: Vector2 in [Vector2(-20, -10), Vector2(0, -22), Vector2(20, -10)]:
				_stage.draw_texture_rect(FLOWER, Rect2(at + offset - Vector2(11, 11), Vector2(22, 22)), false)
			_draw_points(at, "3")
		"bucket":
			_stage.draw_colored_polygon(PackedVector2Array([at + Vector2(-20, -10), at + Vector2(20, -10), at + Vector2(14, 17), at + Vector2(-14, 17)]), Color("b9d3d5"))
			_stage.draw_line(at + Vector2(-20, -10), at + Vector2(20, -10), Color("46676b"), 5, true)
			_draw_points(at, "2")
		"mud":
			_stage.draw_set_transform(at, 0, Vector2(1.6, 0.58))
			_stage.draw_circle(Vector2.ZERO, 19, Color("8a6240"), true, -1, true)
			_stage.draw_set_transform(Vector2.ZERO)
		"hen":
			_stage.draw_texture_rect(HEN, Rect2(at - Vector2(21, 23), Vector2(42, 42)), false)
		"pot":
			_stage.draw_colored_polygon(PackedVector2Array([at + Vector2(-16, -9), at + Vector2(16, -9), at + Vector2(10, 16), at + Vector2(-10, 16)]), Color("aa5635"))
			_stage.draw_texture_rect(FLOWER, Rect2(at - Vector2(15, 30), Vector2(30, 30)), false)


func _draw_points(at: Vector2, caption: String) -> void:
	_stage.draw_circle(at + Vector2(0, 11), 10, INK, true, -1, true)
	_stage.draw_string(ThemeDB.fallback_font, at + Vector2(-4, 16), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("fff4dc"))


func tutorial_rect() -> Rect2:
	if kind == "ball" and not landing.is_empty():
		return Rect2()
	var at := _stage.get_global_rect()
	var point := at.position + _origin()
	return Rect2(point - Vector2(40, 56), Vector2(84, 100)) if kind == "ball" else at


# --- Bolinha no quintal: arte do Scenario (tools/bolinha_art.py) --------------------------------------------------
## Mesma casca do "Cozinhar junto": abaixo do HUD e da barra de abas (z 4), a linha 2 do HUD some e tocar numa aba sai.
## Fundo do quintal cobrindo a tela, placar de madeira sob o HUD, fita com a dica e o palco (YardStage) entre a fita e a
## cerquinha de baixo, onde ficam Sair e Pula!. As regras não mudaram: o palco continua mandando coordenadas relativas.
func _build_ball() -> void:
	z_index = 4
	z_as_relative = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_home = Vector2(0.30, 0.84)  # sentadinho ao lado do tapete, fora do caminho da bolinha
	_bg = Control.new()
	_bg.name = "YardField"
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.texture_filter = SOFT
	_bg.draw.connect(_draw_field)
	add_child(_bg)
	StepCardUi.stretch(_bg)
	_stage = Control.new()
	_stage.name = "YardStage"
	_stage.texture_filter = SOFT
	_stage.draw.connect(_draw_stage)
	_stage.resized.connect(_stage.queue_redraw)
	_stage.gui_input.connect(_stage_input)
	add_child(_stage)
	_top = Control.new()
	_top.name = "YardBoard"
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.texture_filter = SOFT
	_top.draw.connect(_draw_board)
	add_child(_top)
	StepCardUi.stretch(_top)
	_turn_label = _board_label("YardTurn", 20)
	_score = _board_label("YardScore", 22)
	_record = _board_label("YardRecord", 20)
	_hint = _board_label("YardHint", 16)
	for caption: Array in [["YardTurnCaption", "Arremesso"], ["YardRecordCaption", "Recorde"]]:
		_board_label(str(caption[0]), 13).text = str(caption[1])
	_feedback_pill = FrameCard.pill("", null, "gold", "YardFeedbackPill", Callable(), 16)
	_feedback_pill.custom_minimum_size.y = 36.0
	add_child(_feedback_pill)
	_feedback = _feedback_pill.find_child("Text", true, false) as Label
	_feedback.name = "YardFeedback"
	# Peças que as outras brincadeiras usam (aqui ficam escondidas).
	_dog = UiKit.icon(null, 154)
	_dog.hide()
	_stage.add_child(_dog)
	_animator = PetAnimator.new()
	add_child(_animator)
	_animator.setup(_dog)
	_track = ProgressBar.new()
	_track.hide()
	add_child(_track)
	_squeaker = AudioStreamPlayer.new()
	_squeaker.stream = _squeak_sound()
	add_child(_squeaker)
	add_child(FrameCard.button("Sair", "yellow", 96.0, "YardExit", _close))
	_jump = FrameCard.button("Pula!", "green", 132.0, "YardJump", _jump_now)
	_jump.custom_minimum_size.y = 52.0
	_jump.theme = HomeUi.theme(24, CookV2.WHITE, CookV2.GREEN_OUTLINE, 3)
	add_child(_jump)
	_jump.hide()
	_build_result_card()
	resized.connect(_layout_ball)
	_layout_ball()
	var host := get_parent()
	if host != null and host.has_method("set_row2_blocker"):
		_main = host
		host.call("set_row2_blocker", "yard_play", true)
	set_process_unhandled_key_input(true)


func _board_label(node_name: String, px: int) -> Label:
	var label := StepCardUi.wood("", px)
	label.name = node_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.clip_text = false
	_top.add_child(label)
	return label


func _build_result_card() -> void:
	_result_card = FrameCard.card("YardResult", false, 18.0, 14.0)
	_result_card.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_result_card)
	var column := UiKit.vbox(6)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	_result_card.add_child(column)
	var title := StepCardUi.wood("Fim da partida!", 22)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var row := UiKit.hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(row)
	var trophy := TextureRect.new()
	trophy.texture = _yard_tex("trophy")
	trophy.texture_filter = SOFT
	trophy.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	trophy.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	trophy.custom_minimum_size = Vector2(44, 44)
	row.add_child(trophy)
	_result_score = StepCardUi.wood("", 32)
	_result_score.name = "YardResultScore"
	row.add_child(_result_score)
	_result_record = StepCardUi.wood("", 16)
	_result_record.name = "YardResultRecord"
	_result_record.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_result_record)
	_result_rewards = StepCardUi.wood("", 15)
	_result_rewards.name = "YardResultRewards"
	_result_rewards.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_rewards.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_rewards.custom_minimum_size.x = 236.0
	column.add_child(_result_rewards)
	_again = FrameCard.button("Jogar de novo", "green", 200.0, "YardAgain", _restart)
	_again.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(_again)
	_result_card.hide()


func _show_ball_result(outcome: Dictionary) -> void:
	_hint.text = "Fim da partida!"
	_feedback.text = ""
	var record := int(outcome.get("record", GameState.yard_record()))
	_result_score.text = "%d pts" % int(outcome.score)
	_result_record.text = ("Novo recorde!" if int(outcome.score) >= record and int(outcome.score) > 0 and int(outcome.coins) > 0 else "Recorde: %d" % record)
	var rewards := PackedStringArray()
	if int(outcome.happiness) > 0: rewards.append("+%d Felicidade" % int(outcome.happiness))
	if int(outcome.smart) > 0: rewards.append("Momento de Esperteza")
	if int(outcome.coins) > 0: rewards.append("+%d moedas" % int(outcome.coins))
	_result_rewards.text = "\n".join(rewards) if outcome.rewarded else "Só por diversão neste período."
	if outcome.rewarded and rewards.is_empty(): _result_rewards.text = "Contou para crescer!"
	_sync_score(int(outcome.turn), int(outcome.score))
	_result_card.show()
	_layout_ball()
	if not Motion.reduced: Motion.pop_in(_result_card)


func _aim_hint() -> String:
	return "Puxe a bolinha e solte" if round_data.variant.fetch else "Toque ou puxe a bolinha"


## Escala da tela (360 de largura = 1) e linhas fixas: placar sob o HUD, palco até a cerquinha, barra de abas embaixo.
func _k() -> float:
	return maxf(size.x, 1.0) / 360.0


func _tab_top() -> float:
	return size.y - roundf(maxf(size.x, 1.0) * 311.0 / 1080.0)


func _board_rect() -> Rect2:
	var k := _k()
	return Rect2(6.0 * k, Hud.ROW1_TOP + Hud.AVATAR_SIZE.y + 4.0, size.x - 12.0 * k, 62.0 * k)


func _ribbon_rect() -> Rect2:
	var k := _k()
	var board := _board_rect()
	return Rect2(28.0 * k, board.end.y + 2.0 * k, size.x - 56.0 * k, 36.0 * k)


func _layout_ball() -> void:
	if _stage == null: return
	var k := _k()
	var ribbon := _ribbon_rect()
	var top := ribbon.end.y + 4.0 * k
	var bottom := _tab_top() - 62.0 * k
	_stage.position = Vector2(0.0, top)
	_stage.size = Vector2(size.x, maxf(bottom - top, 100.0))
	var board := _board_rect()
	var h := board.size.y
	var left := Rect2(board.position.x + 8.0 * k, board.position.y + 6.0 * k, 104.0 * k, h - 12.0 * k)
	var right := Rect2(board.end.x - 112.0 * k, left.position.y, 104.0 * k, left.size.y)
	var mid := Rect2(board.get_center().x - 58.0 * k, board.position.y + 10.0 * k, 116.0 * k, h - 20.0 * k)
	var text_x := 34.0 * k
	_place_label("YardTurnCaption", Rect2(left.position.x + text_x, left.position.y + 3.0 * k, left.size.x - text_x - 4.0 * k, 16.0 * k))
	_place_label("YardTurn", Rect2(left.position.x + text_x, left.position.y + 18.0 * k, left.size.x - text_x - 4.0 * k, 24.0 * k))
	_place_label("YardRecordCaption", Rect2(right.position.x + text_x, right.position.y + 3.0 * k, right.size.x - text_x - 4.0 * k, 16.0 * k))
	_place_label("YardRecord", Rect2(right.position.x + text_x, right.position.y + 18.0 * k, right.size.x - text_x - 4.0 * k, 24.0 * k))
	_place_label("YardScore", mid)
	_place_label("YardHint", Rect2(ribbon.position.x + 34.0 * k, ribbon.position.y, ribbon.size.x - 68.0 * k, ribbon.size.y - 4.0 * k))
	_fit(_hint, ribbon.size.x - 72.0 * k, 16, 12)
	_feedback_pill.reset_size()
	_feedback_pill.position = Vector2((size.x - _feedback_pill.size.x) * 0.5, top + 8.0 * k)
	var exit := find_child("YardExit", false, false) as Control
	exit.reset_size()
	exit.position = Vector2(12.0 * k, _tab_top() - 56.0 * k)
	_jump.reset_size()
	_jump.position = Vector2(size.x - _jump.size.x - 12.0 * k, _tab_top() - 62.0 * k)
	_result_card.reset_size()
	_result_card.position = Vector2((size.x - _result_card.size.x) * 0.5, top + _stage.size.y * 0.30)
	_bg.queue_redraw()
	_top.queue_redraw()
	_stage.queue_redraw()


func _place_label(node_name: String, rect: Rect2) -> void:
	var label := _top.find_child(node_name, false, false) as Label
	if label == null: return
	label.position = rect.position
	label.size = rect.size


## Fonte da madeira do maior tamanho (até `min_px`) que cabe em `width`.
func _fit(label: Label, width: float, max_px: int, min_px: int) -> void:
	var font := HomeUi.theme(max_px).default_font
	var px := max_px
	while px > min_px and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	label.add_theme_font_size_override("font_size", px)


func _ball_tick(delta: float) -> void:
	_time += delta
	if _hint != null and _ribbon_rect().size.x > 0.0:
		_fit(_hint, _ribbon_rect().size.x - 72.0 * _k(), 16, 12)
	_feedback_pill.visible = _feedback.text != "" and not result.get("done", false)
	if _feedback_pill.visible:
		_feedback_pill.reset_size()
		_feedback_pill.position.x = (size.x - _feedback_pill.size.x) * 0.5
	if not landing.is_empty():
		var target: Vector2 = landing.end
		_face_left = target.x < _dog_at.x
		_pose = "jump" if _jump_pose else "run"
	elif _time >= _pose_until:
		var moving := _motion != null and _motion.is_valid() and _motion.is_running()
		if _returning and moving:
			_pose = "carry"
			_face_left = _home.x < _dog_at.x
		else:
			_returning = false
			_pose = "sit"
	_stage.queue_redraw()


func _yard_tex(file: String) -> Texture2D:
	if not _tex.has(file):
		_tex[file] = load(YARD_DIR + file + ".png")
	return _tex[file]


func _draw_field() -> void:
	var tex := _yard_tex("yard_field")
	var tall := _tab_top() + 30.0 * _k()
	var k := maxf(size.x / tex.get_width(), tall / tex.get_height())
	var dest := tex.get_size() * k
	_bg.draw_rect(Rect2(Vector2.ZERO, size), Color("6e9a3c"))
	_bg.draw_texture_rect(tex, Rect2(Vector2((size.x - dest.x) * 0.5, tall - dest.y), dest), false)


## NinePatch da pasta `dir` desenhada em escala uniforme `s` (só o miolo liso estica).
func _nine(c: CanvasItem, path: String, margins: Vector4, rect: Rect2, s: float) -> void:
	var key := path + str(margins)
	if not _boxes.has(key):
		var box := StyleBoxTexture.new()
		box.texture = load(path) as Texture2D
		box.texture_margin_left = margins.x
		box.texture_margin_top = margins.y
		box.texture_margin_right = margins.z
		box.texture_margin_bottom = margins.w
		_boxes[key] = box
	c.draw_set_transform(rect.position, 0.0, Vector2(s, s))
	c.draw_style_box(_boxes[key], Rect2(Vector2.ZERO, rect.size / s))
	c.draw_set_transform(Vector2.ZERO)


func _draw_board() -> void:
	var k := _k()
	var board := _board_rect()
	_nine(_top, TOP_DIR + "top_plank.png", Vector4(100, 0, 100, 0), board, board.size.y / 245.0)
	var h := board.size.y
	var left := Rect2(board.position.x + 8.0 * k, board.position.y + 6.0 * k, 104.0 * k, h - 12.0 * k)
	var right := Rect2(board.end.x - 112.0 * k, left.position.y, 104.0 * k, left.size.y)
	var mid := Rect2(board.get_center().x - 58.0 * k, board.position.y + 10.0 * k, 116.0 * k, h - 20.0 * k)
	for card: Rect2 in [left, right, mid]:
		_nine(_top, HomeUi.DIR + "item_pill.png", Vector4(32, 43, 28, 43), card, 0.28 * k)
	var ball := _yard_tex("ball_squeak" if not round_data.is_empty() and round_data.variant.squeak else "ball_red")
	_top.draw_texture_rect(ball, Rect2(left.position + Vector2(5.0, (left.size.y - 28.0 * k) * 0.5 + 0.0), Vector2(28, 28) * k), false)
	var trophy := _yard_tex("trophy")
	_top.draw_texture_rect(trophy, Rect2(right.position + Vector2(4.0, (right.size.y - 28.0 * k) * 0.5), Vector2(30, 28) * k), false)
	var ribbon := _ribbon_rect()
	_nine(_top, TOP_DIR + "top_ribbon.png", Vector4(193, 0, 193, 0), ribbon, ribbon.size.y / 221.0)


## O quintal: alvos, lagoa, galinha, tapete, Tiro e a bolinha, de trás para a frente pela linha do chão.
func _draw_yard() -> void:
	var extent := _stage.size
	var k := _k()
	var fetch := bool(round_data.variant.fetch)
	if bool(round_data.variant.lake):
		var b: Array = _rules.bridge
		var bridge := Rect2(Vector2(b[0], b[1]) * extent, Vector2(b[2], b[3]) * extent)
		var pond := _yard_tex("pond")
		var w := bridge.size.x * 1.55
		var dest := Vector2(w, w * pond.get_height() / pond.get_width())
		_stage.draw_texture_rect(pond, Rect2(bridge.get_center() - dest * 0.5, dest), false)
	if fetch:
		for band: float in _rules.bands:
			_stage.draw_dashed_line(Vector2(12.0 * k, band * extent.y), Vector2(extent.x - 12.0 * k, band * extent.y), Color(1, 1, 1, 0.28), 2.0, 10.0, true, true)
	var mat := _yard_tex("mat")
	var mat_size := Vector2(96.0, 96.0 * mat.get_height() / mat.get_width()) * k
	_stage.draw_texture_rect(mat, Rect2(_origin() + Vector2(0, 10.0 * k) - mat_size * 0.5, mat_size), false)
	# Fila de desenho: [linha do chão, Callable].
	var items: Array = []
	if fetch:
		for target: Dictionary in _rules.targets:
			var at := _point(target.at) * extent
			items.append([at.y + 20.0 * k, _draw_prop.bind(str(target.id), at)])
	items.append([_dog_at.y * extent.y, _draw_tiro])
	items.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for entry: Array in items:
		(entry[1] as Callable).call()
	_draw_ball(extent, k)
	_draw_hand(k)


func _draw_sprite(file: String, base: Vector2, width: float, flip: bool = false) -> void:
	var tex := _yard_tex(file)
	var dest := Vector2(width, width * tex.get_height() / tex.get_width())
	var rect := Rect2(base - Vector2(dest.x * 0.5, dest.y), dest)
	if flip:
		_stage.draw_set_transform(Vector2(rect.get_center().x * 2.0, 0.0), 0.0, Vector2(-1, 1))
		_stage.draw_texture_rect(tex, rect, false)
		_stage.draw_set_transform(Vector2.ZERO)
	else:
		_stage.draw_texture_rect(tex, rect, false)


func _shadow(at: Vector2, width: float) -> void:
	_stage.draw_set_transform(at, 0.0, Vector2(1.0, 0.32))
	_stage.draw_circle(Vector2.ZERO, width * 0.5, Color(0.16, 0.24, 0.05, 0.28), true, -1, true)
	_stage.draw_set_transform(Vector2.ZERO)


func _draw_prop(id: String, at: Vector2) -> void:
	var k := _k()
	match id:
		"arch":
			_shadow(at + Vector2(0, 40.0 * k), 96.0 * k)
			_draw_sprite("arch", at + Vector2(0, 42.0 * k), 104.0 * k)
			_draw_tag(at + Vector2(0, -2.0 * k), "3", k)
		"bucket":
			_shadow(at + Vector2(0, 24.0 * k), 56.0 * k)
			_draw_sprite("bucket", at + Vector2(0, 26.0 * k), 62.0 * k)
			_draw_tag(at + Vector2(16.0 * k, 22.0 * k), "2", k)
		"pot":
			_shadow(at + Vector2(0, 26.0 * k), 50.0 * k)
			_draw_sprite("pot", at + Vector2(0, 28.0 * k), 54.0 * k)
		"mud":
			var mud := _yard_tex("mud")
			var dest := Vector2(108.0, 108.0 * mud.get_height() / mud.get_width()) * k
			_stage.draw_texture_rect(mud, Rect2(at - dest * 0.5, dest), false)
		"hen":
			_shadow(at + Vector2(0, 24.0 * k), 48.0 * k)
			var flap := _time < _hen_flap_until
			_draw_sprite("hen_flap" if flap else "hen", at + Vector2(0, 26.0 * k + (sin(_time * 18.0) * 3.0 * k if flap else 0.0)), (56.0 if flap else 60.0) * k, true)


## Plaquinha de madeira com o número de pontos (a fonte da madeira, creme com contorno).
func _draw_tag(center: Vector2, caption: String, k: float) -> void:
	var tex := _yard_tex("tag")
	var w := 30.0 * k
	var dest := Vector2(w, w * tex.get_height() / tex.get_width())
	var rect := Rect2(center - Vector2(dest.x * 0.5, dest.y * 0.32), dest)
	_stage.draw_texture_rect(tex, rect, false)
	var font := HomeUi.theme(18).default_font
	var px := int(round(17.0 * k))
	var at := Vector2(rect.position.x, rect.position.y + dest.y * 0.30 + px * 0.36)
	_stage.draw_string_outline(font, at, caption, HORIZONTAL_ALIGNMENT_CENTER, dest.x, px, 4, Palette.WOOD_INK)
	_stage.draw_string(font, at, caption, HORIZONTAL_ALIGNMENT_CENTER, dest.x, px, Palette.WOOD_CREAM)


func _draw_tiro() -> void:
	var k := _k()
	var base := _dog_at * _stage.size
	var pose := _pose
	var height := float(POSE_H.get(pose, 90.0)) * k
	var tex := _yard_tex("tiro_" + pose)
	var width := height * tex.get_width() / tex.get_height()
	var flip := (POSE_LEFT.has(pose) and not _face_left) or (POSE_RIGHT.has(pose) and _face_left)
	var bob := 0.0
	if not Motion.reduced:
		match pose:
			"sit": bob = sin(_time * 2.2) * 1.2 * k
			"run", "carry": bob = -absf(sin(_time * 12.0)) * 4.0 * k
	if pose != "jump":
		_shadow(base + Vector2(0, -2.0 * k), width * 0.7)
	_draw_sprite("tiro_" + pose, base + Vector2(0, bob), width, flip)


func _draw_ball(extent: Vector2, k: float) -> void:
	if result.get("done", false): return
	var ball_at := _origin()
	var ground := ball_at
	if not landing.is_empty():
		var elapsed := GameState.yard_jump_elapsed(int(round_data.id))
		var path_time := clampf(elapsed / float(_rules.jump.opens), 0.0, 1.0)
		var target: Vector2 = landing.end
		if landing.bounce:
			var bridge: Vector2 = landing.bridge
			ball_at = _origin().lerp(bridge * extent, path_time * 2) if path_time < 0.5 else (bridge * extent).lerp(target * extent, path_time * 2 - 1)
		else:
			ball_at = _origin().lerp(target * extent, path_time)
		ground = ball_at
		if not Motion.reduced: ball_at.y -= sin(path_time * PI) * 60.0 * k
		if path_time >= 1.0: return  # o Tiro já está com ela
	elif _dragging:
		var flight := GameState.yard_flight(int(round_data.id), (_start - _finger) / extent)
		if not flight.is_empty():
			var target: Vector2 = flight.end
			var first := flight.get("bridge", target) as Vector2
			_dots(ball_at, first * extent, 44.0 * k, k)
			if flight.bounce: _dots(first * extent, target * extent, 22.0 * k, k)
			_aim_ring(target * extent, k)
		ball_at += (_finger - _start).limit_length(42.0 * k)
		ground = ball_at
	var d := 32.0 * k
	_shadow(ground + Vector2(0, d * 0.42), d * (0.9 if ground == ball_at else 0.6))
	var tex := _yard_tex("ball_squeak" if round_data.variant.squeak else "ball_red")
	_stage.draw_texture_rect(tex, Rect2(ball_at - Vector2(d, d) * 0.5, Vector2(d, d)), false)


## Trilha de bolinhas douradas num arco de `lift` px entre dois pontos.
func _dots(from: Vector2, to: Vector2, lift: float, k: float) -> void:
	var steps := maxi(int(from.distance_to(to) / (15.0 * k)), 2)
	for i in range(1, steps + 1):
		var t := float(i) / float(steps)
		var p := from.lerp(to, t) - Vector2(0, sin(t * PI) * lift)
		var r := lerpf(5.0, 3.6, t) * k
		_stage.draw_circle(p, r + 1.4 * k, Color("a86a1a"), true, -1, true)
		_stage.draw_circle(p, r, Color("ffd34d"), true, -1, true)


func _aim_ring(at: Vector2, k: float) -> void:
	_stage.draw_set_transform(at, 0.0, Vector2(1.0, 0.45))
	_stage.draw_circle(Vector2.ZERO, 16.0 * k, Color(1.0, 0.9, 0.4, 0.9), false, 3.0 * k, true)
	_stage.draw_set_transform(Vector2.ZERO)


## Mãozinha de dica: só antes do primeiro arremesso da partida, puxando a bolinha para trás.
func _draw_hand(k: float) -> void:
	if _dragging or not landing.is_empty() or result.get("done", false) or _turn > 0: return
	var cycle := fmod(_time, 1.6) / 1.6
	var pull := 0.0 if Motion.reduced else smoothstep(0.15, 0.7, cycle) * 38.0 * k
	var tex := _yard_tex("hand")
	var dest := Vector2(46.0, 46.0 * tex.get_height() / tex.get_width()) * k
	var tip := _origin() + Vector2(4.0 * k, 4.0 * k + pull)
	if pull > 6.0 * k:
		var start := _origin() + Vector2(0, 20.0 * k)
		var stop := _origin() + Vector2(0, 20.0 * k + pull)
		_stage.draw_line(start, stop, Color(1, 1, 1, 0.85), 4.0 * k, true)
		_stage.draw_colored_polygon(PackedVector2Array([stop + Vector2(-8, -2) * k, stop + Vector2(8, -2) * k, stop + Vector2(0, 9) * k]), Color(1, 1, 1, 0.85))
	_stage.draw_texture_rect(tex, Rect2(tip - Vector2(dest.x * 0.24, dest.y * 0.04), dest), false)
