class_name TrickTraining
extends VBoxContainer
## Treino com a Nina, sem custo: três cartões do truque correm até o anel e o jogador desenha o gesto de cada um. Os
## três precisam sair certos (Boa ou Perfeito); errou, tenta de novo quantas vezes quiser. O estado persistente só muda
## ao aprender (`GameState.learn_trick`). Na primeira vez o 1º cartão para no anel e uma mãozinha desenha o gesto até o
## jogador acertar; os outros cartões correm sem dica.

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
var _figure: TiroFigure   # fase com joguinhos desenhados: o mesmo Tiro do palco, quadro a quadro
var _move: Array[String] = []
var _move_at := 0.0
var _move_fps := 12.0
var _guided_done := false
## Como a mãozinha fala de cada gesto.
const GESTURE_SAY := {
	"up": "um traço para cima", "down": "um traço para baixo", "hook": "um gancho", "cw": "uma roda",
	"ccw": "uma roda ao contrário", "double_up": "dois traços para cima", "zigzag": "um zigue-zague",
}


## Folha em madeira ilustrada (a `Sheet` lê a meta ao abrir o conteúdo).
func _init() -> void:
	set_meta("sheet_wood", true)
	set_meta("sheet_back", func() -> void:
		Events.sheet_close_requested.emit()
		TrickUi.open_nina())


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
	if not DogArt.home_clips().is_empty():
		dog.self_modulate.a = 0.0
		for layer: Node in dog.get_children(): (layer as CanvasItem).modulate.a = 0.0
		_figure = TiroFigure.new()
		_figure.name = "TrickFigure"
		_figure.unit = 158.0 * float(TiroFigure.art().px_per_unit) / DogArt.UNIT_PX
		_figure.refresh()
		_figure.position = Vector2(85, 168)
		dog.add_child(_figure)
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
	_track.hold_started.connect(_on_hold)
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
	Events.state_changed.connect(_validate)
	_hint.text = "Quando o cartão chegar ao anel, desenhe o %s no quadrado" % _gesture_name()
	_refresh_points()
	_begin_round.call_deferred()


## O truque (ou a cabecinha de lado, quando erra) no Tiro da fase.
func _perform(clip: String, legacy: Callable) -> void:
	if _figure == null:
		legacy.call()
		return
	_move = TiroFigure.clip(clip)
	_move_fps = float(TiroFigure.CLIPS[clip][1])
	_move_at = 0.0


func _process(delta: float) -> void:
	if _figure == null or _move.is_empty():
		return
	_move_at += delta * _move_fps
	if int(_move_at) >= _move.size():
		_move.clear()
		_figure.set_pose(TiroFigure.REST)
		return
	_figure.set_pose(_move[int(_move_at)])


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
	GameState.note_play("open", "treino_nina:" + trick_id)
	hits = 0
	_round_over = false
	_button.hide()
	_refresh_points()
	_feedback.text = "Sem pressa!"
	var ids: Array = []
	for i in int(Database.progression.trick_settings.hits):
		ids.append(trick_id)
	_track.hold_first = not _guided_done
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


func _on_hold() -> void:
	var say := str(GESTURE_SAY.get(str(Database.progression.tricks[trick_id].gesture), "assim"))
	_hint.text = "Desenhe assim: %s!" % say
	_feedback.text = "Sem pressa, a mãozinha mostra."


func _on_ignored(reason: String) -> void:
	if _track.held and reason in ["wrong", "unknown"]:
		_feedback.text = "Quase! Faça como a mãozinha."
	elif reason == "far":
		_feedback.text = "Espere o cartão chegar ao anel."
	elif reason == "unknown":
		_feedback.text = "Quase! Desenhe de novo."


func _on_card(index: int, result: int, _id: String) -> void:
	if _done:
		return
	if index == 0 and not _guided_done:
		_guided_done = true
		_hint.text = "Quando o cartão chegar ao anel, desenhe o %s no quadrado" % _gesture_name()
	if result > 0:
		hits += 1
		_feedback.text = "Perfeito!" if result == 2 else "Isso!"
		_perform(str(TiroFigure.TRICKS[trick_id]), func() -> void: _animator.react(StringName(Database.progression.tricks[trick_id].animation)))
		Haptics.tap()
	else:
		_feedback.text = "Quase! Tente de novo"
		_perform("look", func() -> void: _animator.play_lesson_pose(&"head_tilt"))
	_refresh_points()


func _on_finished(_results: Array) -> void:
	if _done or _round_over:
		return
	_round_over = true
	GameState.note_play("end", "treino_nina:" + trick_id, {"estrelas": int(hits >= int(Database.progression.trick_settings.hits)), "acertos": hits})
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
	_button.hide()
	if error != "":
		_feedback.text = error
		return
	var name := str(Database.progression.tricks[trick_id].name)
	_feedback.text = "Aprendeu! Agora o Tiro sabe %s." % name
	_hint.text = "Muito bem!"
	_track.show_box = false  # já aprendeu: o "Desenhe aqui" sai, fica só o Tiro mostrando o truque
	_track.queue_redraw()
	_perform(str(TiroFigure.TRICKS[trick_id]), func() -> void: _animator.react(StringName(Database.progression.tricks[trick_id].animation)))
	var done := StepCardUi.go_button("Pronto!", func() -> void: Events.sheet_close_requested.emit())
	done.name = "TrickDone"
	done.custom_minimum_size.y = 52
	add_child(done)
