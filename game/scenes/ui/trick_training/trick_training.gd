class_name TrickTraining
extends VBoxContainer
## Treino com a Nina, sem custo: três cartões do truque correm até o anel e o jogador desenha o gesto de cada um. Os
## três precisam sair certos (Boa ou Perfeito); errou, tenta de novo quantas vezes quiser. O estado persistente só muda
## ao aprender (`GameState.learn_trick`).

var trick_id: String = "talk"
var hits: int = 0
var _done: bool = false
var _round_over: bool = false
var _pad: Control
var _track: GestureTrack
var _feedback: Label
var _hint: Label
var _points: HBoxContainer
var _button: Button
var _animator: PetAnimator


## Folha em madeira ilustrada (a `Sheet` lê a meta ao abrir o conteúdo).
func _init() -> void:
	set_meta("sheet_wood", true)


func _ready() -> void:
	_hint = StepCardUi.wood("", 16)
	_hint.name = "TrickHint"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_hint)
	_pad = Control.new()
	_pad.name = "TrickPad"
	_pad.custom_minimum_size = Vector2(0, 330)
	_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_pad)
	var dog := UiKit.icon(null, 170)
	dog.name = "TrickDog"
	dog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dog.custom_minimum_size = Vector2(170, 170)
	_pad.add_child(dog)
	dog.anchor_left = 0.5
	dog.anchor_right = 0.5
	dog.anchor_top = 1.0
	dog.anchor_bottom = 1.0
	dog.offset_left = -85.0
	dog.offset_right = 85.0
	dog.offset_top = -180.0
	dog.offset_bottom = -10.0
	_animator = PetAnimator.new()
	add_child(_animator)
	_animator.setup(dog)
	_track = GestureTrack.new()
	_track.name = "TrickTrack"
	_track.strip_top = 6.0
	_track.strip_height = 84.0
	# Quadro "Desenhe aqui" com o Tiro dentro: mostra onde fazer o gesto.
	_track.show_box = true
	_track.box_gesture = str(Database.progression.tricks[trick_id].gesture)
	_pad.add_child(_track)
	StepCardUi.stretch(_track)
	_track.card_resolved.connect(_on_card)
	_track.finished.connect(_on_finished)
	_track.stroke_ignored.connect(_on_ignored)
	_points = UiKit.hbox(12)
	_points.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_points)
	for i in int(Database.progression.trick_settings.hits):
		_points.add_child(UiKit.icon(UiKit.ui_icon("rare_star"), 32))
	_feedback = StepCardUi.wood("Sem pressa!", 18)
	_feedback.name = "TrickFeedback"
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_feedback)
	_button = StepCardUi.go_button("Tentar de novo", attempt)
	_button.name = "TrickAttempt"
	_button.custom_minimum_size.y = 52
	_button.hide()
	add_child(_button)
	var back := WelcomeSheet._button("Voltar ao treino", false, 220.0, "TrickBack", func() -> void:
		Events.sheet_requested.emit("Treino", TrickUi.panel(true)))
	add_child(back)
	Events.state_changed.connect(_validate)
	_hint.text = "Quando o cartão chegar ao anel, desenhe o %s no quadrado" % _gesture_name()
	_refresh_points()
	var main := get_tree().root.get_node_or_null("Main")
	if main != null and main.has_method("set_hud_hidden"):
		main.call("set_hud_hidden", "trick_lesson", true)
	_begin_round.call_deferred()


func _exit_tree() -> void:
	var main := get_tree().root.get_node_or_null("Main") if get_tree() != null else null
	if main != null and main.has_method("set_hud_hidden"):
		main.call("set_hud_hidden", "trick_lesson", false)


func _gesture_name() -> String:
	return str(GestureRules.NAMES[str(Database.progression.tricks[trick_id].gesture)]).to_lower()


func _begin_round() -> void:
	if not is_inside_tree() or _done:
		return
	if _track.size.x < 100.0:
		await get_tree().process_frame
		if not is_inside_tree():
			return
	var error := GameState.learn_trick_error(trick_id)
	if error != "":
		_feedback.text = error
		return
	hits = 0
	_round_over = false
	_button.hide()
	_refresh_points()
	_feedback.text = "Sem pressa!"
	var ids: Array = []
	for i in int(Database.progression.trick_settings.hits):
		ids.append(trick_id)
	_track.begin(ids, {"speed": 92.0, "gap": 1.9, "ramp": 0.2})


func _refresh_points() -> void:
	for i in _points.get_child_count():
		_points.get_child(i).modulate = Color.WHITE if i < hits else Color(1, 1, 1, 0.3)


func _validate() -> void:
	if _done:
		return
	var error := GameState.learn_trick_error(trick_id)
	if error != "":
		_feedback.text = error
		_track.stop()
	_animator.set_sleeping(GameState.dog.sleeping)


func _on_ignored(reason: String) -> void:
	if reason == "far":
		_feedback.text = "Espere o cartão chegar ao anel."
	elif reason == "unknown":
		_feedback.text = "Quase! Desenhe de novo."


func _on_card(_index: int, result: int, _id: String) -> void:
	if _done:
		return
	if result > 0:
		hits += 1
		_feedback.text = "Perfeito!" if result == 2 else "Isso!"
		_animator.react(StringName(Database.progression.tricks[trick_id].animation))
		Haptics.tap()
	else:
		_feedback.text = "Quase! Tente de novo"
		_animator.play_lesson_pose(&"head_tilt")
	_refresh_points()


func _on_finished(_results: Array) -> void:
	if _done or _round_over:
		return
	_round_over = true
	if hits >= int(Database.progression.trick_settings.hits):
		attempt()
	else:
		_feedback.text = "Quase! Acertou %d de %d." % [hits, int(Database.progression.trick_settings.hits)]
		_button.show()


## Depois dos três acertos, aprende (uma vez só); numa rodada que falhou, recomeça.
func attempt() -> void:
	if _done:
		return
	if hits < int(Database.progression.trick_settings.hits):
		_begin_round()
		return
	var error := GameState.learn_trick_error(trick_id)
	if error == "":
		error = GameState.learn_trick(trick_id)
	_done = true
	_track.stop()
	_feedback.text = "Aprendeu!" if error == "" else error
	_button.hide()
