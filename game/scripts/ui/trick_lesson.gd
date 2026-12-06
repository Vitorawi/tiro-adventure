class_name TrickLesson
extends Control
## A Aula do Tiro, o show de truques e o truque pedido na hora da comida: cartões de gesto correm num trilho de madeira
## até o anel e o jogador desenha cada gesto em qualquer lugar da tela (`GestureTrack`). Acertou: o Tiro faz o truque e
## ganha o biscoitinho sozinho. O GameState recebe cada cartão (`trick_lesson_card`, `trick_show_card`) e fecha a aula.
## Mesma casca das brincadeiras do quintal: acima das telas, HUD e barra de abas visíveis, tocar numa aba (ou Esc) sai sem gastar nada.

const RUG := preload("res://assets/sprites/ui/yard/mat.png")
const FIELD := preload("res://assets/sprites/ui/yard/catch_field.png")
const PLANK := preload("res://assets/sprites/ui/cook_together/top_plank.png")
const BOWL := preload("res://assets/sprites/ui/home/bowl_empty.png")  ## a comida do prato vai desenhada em cima
const SPARK := preload("res://assets/sprites/ui/trick/sparkle.png")
const SOFT := CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
const TRICK_DIR := "res://assets/sprites/ui/trick/"
const STRIP_TOP := 66.0
## Filhote: cada truque tem 6 quadros ilustrados (`tools/tiro_anim_art.py` → `ui/trick/anim/<truque>_0..5`; o Pula usa os do
## Pega no ar!). TRICK_SIT = quanto da altura do quadro um Tiro SENTADO ocuparia naquela folha (mesmo tamanho em todas).
const TRICK_ANIM := "res://assets/sprites/ui/trick/anim/"
const TRICK_SIT := {"sit": 0.963, "paw": 0.967, "lie_down": 0.987, "roll": 1.31, "spin": 1.0, "talk": 0.97, "jump": 0.72}
const TRICK_FPS := 10.0
const TRICK_HOLD := 0.45
## Truques que terminam deitados: depois de segurar, voltam a sentar tocando os quadros ao contrário.
const TRICK_RETURN := ["lie_down"]
const STRIP_HEIGHT := 92.0
static var _current: TrickLesson

var trick_id: String
var result: Dictionary = {}
var elapsed := 0.0
var _meal: Dictionary = {}
var _serve: Callable
var _sequence: Array = []
var _offset := 0
var _cards: Array = []
var _asking := false
var _serving := false
var _meal_buttons: HBoxContainer
var _meal_ask: Control
var _meal_request: Button
var _def: Dictionary
## Quadros ilustrados do filhote: truque tocando (ou ""), tempo desde o começo e "cabeça de lado" depois de um erro.
var _illus := false
var _clip := ""
var _card_id := ""
var _clip_t := 0.0
var _puzzled_until := -1.0
var _clock := 0.0
var _anim_tex: Dictionary = {}
var _rules: Dictionary
var _stage: Control
var _track: GestureTrack
var _title: Label
var _count: Label
var _combo: Label
var _hint: Label
var _feedback: Label
var _dots: HBoxContainer
var _timing: ProgressBar
var _exit: Button
var _audience_card: Control
var _crowd: Array = []
var _cheer := 0.0
var _animator: PetAnimator
var _tiro: TextureRect
var _cookie: Texture2D
var _main: Node
var _closing := false


static func current() -> TrickLesson:
	return _current if is_instance_valid(_current) and not _current._closing else null


static func open(host: Node, id: String) -> void:
	var error := GameState.start_trick_lesson(id)
	if error != "":
		Events.toast_requested.emit(error)
		return
	var lesson := TrickLesson.new()
	lesson.name = "TrickLesson"
	lesson.trick_id = id
	lesson._offset = GameState.trick_lesson_position()
	lesson._cards = GameState.trick_lesson_sequence(id).slice(lesson._offset)
	lesson._present(host)


static func offer_meal(host: Node, offer: Dictionary, serve: Callable) -> void:
	var lesson := TrickLesson.new()
	lesson.name = "CartTrick" if offer.has("order") else "MealTrick"
	lesson.trick_id = str(offer.id)
	lesson._meal = offer
	lesson._serve = serve
	lesson._asking = true
	lesson._cards = [str(offer.id)]
	lesson._present(host)


static func open_show(host: Node, length: int) -> void:
	var offer := GameState.start_trick_show(length)
	if offer.has("error"):
		Events.toast_requested.emit(str(offer.error))
		return
	var lesson := TrickLesson.new()
	lesson.name = "TrickShow"
	lesson._sequence = offer.sequence
	lesson._cards = offer.sequence.duplicate()
	lesson.trick_id = str(offer.sequence[0])
	lesson._present(host)


func _present(host: Node) -> void:
	_current = self
	Events.sheet_close_requested.emit()
	host.add_child(self)


func _is_lesson() -> bool:
	return _meal.is_empty() and _sequence.is_empty()


func _ready() -> void:
	_def = Database.progression.tricks[trick_id]
	_rules = Database.progression.trick_settings.lesson
	_cookie = Database.item_icon(str(_rules.cookie_icon))
	z_index = 4
	z_as_relative = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = HomeUi.theme(17)
	texture_filter = SOFT

	# Quintal de fundo (mesma arte das brincadeiras) e a tábua do placar no topo.
	var background := Control.new()
	background.name = "LessonBackground"
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.texture_filter = SOFT
	background.draw.connect(_draw_background.bind(background))
	background.resized.connect(background.queue_redraw)
	add_child(background)
	StepCardUi.stretch(background)
	_stage = Control.new()
	_stage.name = "LessonStage"
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.draw.connect(_draw_stage)
	add_child(_stage)
	_tiro = TextureRect.new()
	_tiro.name = "LessonTiro"
	_tiro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tiro.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tiro.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_stage.add_child(_tiro)
	_illus = GameState.dog_look().body == "puppy" and ResourceLoader.exists(TRICK_ANIM + "paw_0.png")
	_animator = PetAnimator.new()
	_animator.allow_illustrated_puppy = true
	add_child(_animator)
	if _illus:
		_tiro.texture_filter = SOFT
		_tiro.stretch_mode = TextureRect.STRETCH_SCALE
		_tiro.pivot_offset = Vector2.ZERO
	else:
		_animator.setup(_tiro)

	_track = GestureTrack.new()
	_track.name = "LessonTrack"
	_track.strip_top = STRIP_TOP
	_track.strip_height = STRIP_HEIGHT
	_track.card_resolved.connect(_on_card)
	_track.finished.connect(_on_finished)
	_track.stroke_ignored.connect(_on_ignored)
	add_child(_track)

	var title := "Aula do Tiro"
	if not _sequence.is_empty():
		title = "O show do Tiro"
	elif _meal.has("order"):
		title = "Truque para o cliente"
	elif not _meal.is_empty():
		title = MealUi.period_name(str(_meal.period))
	_title = _text("LessonTitle", 24)
	_title.text = title
	_count = _text("LessonCount", 17)
	_combo = _text("LessonCombo", 17)
	for on_plank: Label in [_title, _count, _combo]:
		on_plank.theme = HomeUi.theme(on_plank.get_theme_font_size("font_size"), Palette.WOOD_CREAM, Palette.WOOD_INK, 4)
	_dots = UiKit.hbox(4)
	_dots.name = "LessonDots"
	_dots.alignment = BoxContainer.ALIGNMENT_CENTER
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dots)
	for i in _offset + _cards.size():
		var star := UiKit.icon(UiKit.ui_icon("rare_star"), 22)
		star.modulate = Color(0.85, 0.95, 0.65, 0.9) if i < _offset else Color(1, 1, 1, 0.3)
		_dots.add_child(star)
	_dots.visible = _meal.is_empty()
	_hint = _text("LessonHint", 18)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback = _text("LessonFeedback", 17)
	_timing = ProgressBar.new()
	_timing.name = "LessonTiming"
	_timing.show_percentage = false
	_timing.custom_minimum_size.y = 12
	_timing.value = 100
	_timing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timing.add_theme_stylebox_override("background", UiKit.surface(Color("deca9e"), 6))
	_timing.add_theme_stylebox_override("fill", UiKit.surface(Color("608c45"), 6))
	_timing.visible = _asking
	add_child(_timing)
	if not _sequence.is_empty():
		_audience()
	if not _meal.is_empty():
		_build_meal_ask()
	if _meal.is_empty():
		_exit = WelcomeSheet._button("Sair", false, 96.0, "LessonExit", _back)
		add_child(_exit)
	resized.connect(_layout)
	var host := get_parent()
	if host != null and host.has_method("set_row2_blocker"):
		_main = host
		host.call("set_row2_blocker", "trick_lesson", true)
		if host.has_method("set_hud_hidden"):
			host.call("set_hud_hidden", "trick_lesson", true)
	set_process_unhandled_key_input(true)
	_layout()
	if not _asking:
		_start_round.call_deferred()
	else:
		_refresh_hint()


func _text(node_name: String, px: int) -> Label:
	var label := StepCardUi.wood("", px)
	label.name = node_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label


## Plateia do show: a vovó e a Laís em pé no quintal, uma de cada lado do tapete, torcendo (pulam a cada acerto).
func _audience() -> void:
	_crowd = [load(TRICK_DIR + "audience_bloblo.png"), load(TRICK_DIR + "audience_lais.png")]


func _cheer_now() -> void:
	if _crowd.is_empty() or Motion.reduced: return
	var tween := create_tween()
	tween.tween_method(func(v: float) -> void:
		_cheer = v
		_stage.queue_redraw(), 1.0, 0.0, 0.55)


func _build_meal_ask() -> void:
	var holder := StepCardUi.inner_card(self, "MealTrickOffer", Vector4i(12, 9, 12, 9))
	_meal_ask = find_child("MealTrickOffer", false, false) as Control
	var prompt := StepCardUi.wood("Um truque pela gorjeta?" if _meal.has("order") else "Pedir um truque antes?", 21)
	prompt.name = "MealTrickPrompt"
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	holder.add_child(prompt)
	_meal_buttons = UiKit.hbox(8)
	_meal_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	holder.add_child(_meal_buttons)
	_meal_request = StepCardUi.go_button(str(_def.name) + "!", _start_meal_gesture)
	_meal_request.name = "MealTrickAsk"
	_meal_buttons.add_child(_meal_request)
	_meal_buttons.add_child(WelcomeSheet._button("Só entregar" if _meal.has("order") else "Só dar", false, 120.0 if _meal.has("order") else 80.0, "MealTrickSkip", _serve_meal.bind(false)))


# --- Posição das peças -------------------------------------------------------------------------------------------

func _tab_top() -> float:
	return size.y - roundf(maxf(size.x, 1.0) * 311.0 / 1080.0)


func _layout() -> void:
	if _track == null:
		return
	var top := Hud.ROW1_TOP
	var bottom := _tab_top() - 4.0
	var w := size.x
	_track.position = Vector2(0.0, top)
	_track.size = Vector2(w, maxf(bottom - top, 200.0))
	_title.position = Vector2(0.0, top)
	_title.size = Vector2(w, 34.0)
	_count.position = Vector2(14.0, top + 36.0)
	_count.size = Vector2(80.0, 26.0)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_combo.position = Vector2(w - 134.0, top + 36.0)
	_combo.size = Vector2(120.0, 26.0)
	_combo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_dots.position = Vector2(90.0, top + 36.0)
	_dots.size = Vector2(w - 180.0, 26.0)
	var below := top + STRIP_TOP + STRIP_HEIGHT + 8.0
	_hint.position = Vector2(16.0, below)
	_hint.size = Vector2(w - 32.0, 46.0)
	_feedback.position = Vector2(16.0, below + 46.0)
	_feedback.size = Vector2(w - 32.0, 26.0)
	_timing.position = Vector2(30.0, below + 4.0)
	_timing.size = Vector2(w - 60.0, 12.0)
	if _audience_card != null:
		_audience_card.reset_size()
		_audience_card.position = Vector2((w - _audience_card.size.x) * 0.5, below + 74.0)
	if _meal_ask != null:
		_meal_ask.custom_minimum_size.x = w - 40.0
		_meal_ask.reset_size()
		_meal_ask.position = Vector2((w - _meal_ask.size.x) * 0.5, below + 18.0)
	var stage_top := below + 76.0
	if _audience_card != null:
		stage_top = _audience_card.position.y + _audience_card.size.y + 8.0
	var stage_bottom := bottom - 54.0
	_stage.position = Vector2(14.0, stage_top)
	_stage.size = Vector2(w - 28.0, maxf(stage_bottom - stage_top, 120.0))
	var side := minf(_stage.size.y - 20.0, 290.0)
	side = maxf(side, 90.0)
	_tiro.position = Vector2((_stage.size.x - side) * 0.5, maxf(4.0, _stage.size.y - side - 10.0))
	_tiro.size = Vector2(side, side)
	if _exit != null:
		_exit.reset_size()
		_exit.position = Vector2(12.0, bottom - 48.0)
	_stage.queue_redraw()
	var background := get_node_or_null("LessonBackground") as Control
	if background != null: background.queue_redraw()


func _draw_background(c: Control) -> void:
	var tall := _tab_top() + 30.0
	var k := maxf(c.size.x / FIELD.get_width(), tall / FIELD.get_height())
	var dest := FIELD.get_size() * k
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("6e9a3c"))
	c.draw_texture_rect(FIELD, Rect2(Vector2((c.size.x - dest.x) * 0.5, tall - dest.y), dest), false)
	# Tábua atrás do título, da contagem e das estrelas.
	var plank := Rect2(6.0, Hud.ROW1_TOP - 4.0, c.size.x - 12.0, 70.0)
	var box := StyleBoxTexture.new()
	box.texture = PLANK
	box.texture_margin_left = 100
	box.texture_margin_right = 100
	var s := plank.size.y / PLANK.get_height()
	c.draw_set_transform(plank.position, 0.0, Vector2(s, s))
	c.draw_style_box(box, Rect2(Vector2.ZERO, plank.size / s))
	c.draw_set_transform(Vector2.ZERO)
	# Faixa creme atrás da dica e do retorno, para ler sobre a grama.
	if _hint != null:
		var band := Rect2(10.0, _hint.position.y - 4.0, c.size.x - 20.0, 80.0)
		c.draw_style_box(UiKit.surface(Color(1.0, 0.96, 0.86, 0.88), 16), band)


func _draw_stage() -> void:
	if _meal.is_empty() or _meal.has("order"):
		var rug_width := minf(_stage.size.x * 0.78, 290.0)
		var rug_h := rug_width * RUG.get_height() / RUG.get_width()
		_stage.draw_texture_rect(RUG, Rect2((_stage.size.x - rug_width) * 0.5, _stage.size.y - rug_h - 4.0, rug_width, rug_h), false)
		_draw_crowd()
	else:
		# Tigela ilustrada (quadrada, a tigela ocupa a parte de baixo) com o prato por cima.
		var bowl_rect := Rect2((_stage.size.x - 120) * 0.5, _stage.size.y - 124, 120, 120)
		_stage.draw_texture_rect(BOWL, bowl_rect, false)
		var icon := Database.item_icon(str(_meal.item))
		if icon:
			_stage.draw_texture_rect(icon, Rect2(bowl_rect.get_center() + Vector2(-23, -16), Vector2(46, 46)), false)


## Vovó à esquerda e Laís à direita, com os pés no chão do palco, atrás do Tiro.
func _draw_crowd() -> void:
	if _crowd.is_empty(): return
	var height := minf(_stage.size.y * 0.62, 200.0)
	var ground := _stage.size.y - 6.0
	for i in _crowd.size():
		var tex := _crowd[i] as Texture2D
		var dest := Vector2(height * tex.get_width() / tex.get_height(), height)
		var hop := sin(_cheer * PI) * 14.0 * (1.0 if i == 0 else 0.8)
		var x := -dest.x * 0.12 if i == 0 else _stage.size.x - dest.x * 0.88
		var shadow := Vector2(x + dest.x * 0.5, ground)
		_stage.draw_set_transform(shadow, 0.0, Vector2(1.0, 0.3))
		_stage.draw_circle(Vector2.ZERO, dest.x * 0.38, Color(0.16, 0.24, 0.05, 0.28), true, -1, true)
		_stage.draw_set_transform(Vector2.ZERO)
		_stage.draw_texture_rect(tex, Rect2(Vector2(x, ground - dest.y - hop), dest), false)


# --- A rodada -----------------------------------------------------------------------------------------------------

func _start_round() -> void:
	if _closing:
		return
	var options := {"speed": 100.0, "gap": 1.7, "ramp": 0.5}
	if not _sequence.is_empty():
		options = {"speed": 128.0, "gap": 1.3, "ramp": 0.4}
	elif not _meal.is_empty():
		options = {"speed": 110.0, "gap": 1.5, "ramp": 0.0}
	_track.begin(_cards, options)
	_refresh_hint()


func _gesture_text(id: String) -> String:
	var def: Dictionary = Database.progression.tricks[id]
	return str(def.name) + ": " + str(def.get("lesson", {}).get("hint", str(GestureRules.NAMES[str(def.gesture)])))


func _refresh_hint() -> void:
	var index := _track.current_index() if _track.running else (0 if _asking else -1)
	if index < 0 or index >= _cards.size():
		_hint.text = ""
		_count.text = ""
	else:
		_hint.text = _gesture_text(str(_cards[index]))
		_count.text = "%d/%d" % [_offset + index + 1, _offset + _cards.size()] if _meal.is_empty() else ""
	if _asking:
		_hint.text = "Acertou? +%d moedas" % int(_meal.tip) if _meal.has("order") else "Acertou? Mais Felicidade e +1 Esperteza"
	_combo.text = ""


func _start_meal_gesture() -> void:
	_asking = false
	_timing.hide()
	_meal_request.hide()
	_feedback.text = ""
	_start_round()


func _on_ignored(reason: String) -> void:
	match reason:
		"far":
			_feedback.text = "Espere o cartão chegar ao anel."
		"unknown":
			_feedback.text = "Quase! Tente desenhar de novo."


func _on_card(index: int, res: int, id: String) -> void:
	_def = Database.progression.tricks[id]
	_card_id = id
	var dot := _offset + index
	if dot < _dots.get_child_count() and _dots.visible:
		var star := _dots.get_child(dot) as Control
		star.modulate = [Color(0.8, 0.35, 0.3, 0.9), Color(0.7, 0.9, 0.5), Color.WHITE][res]
		if res == 2 and not Motion.reduced:
			Motion.pop_in(star)
	_feedback.text = ["Ops! Vamos de novo no próximo.", "Boa!", "Perfeito!"][res]
	if _track.combo >= 2:
		_feedback.text += "  Combo x%d" % _track.combo
	if res > 0:
		if res == 2:
			Haptics.success()
		else:
			Haptics.tap()
		_play_pose()
		_fly_treat()
		_cheer_now()
	elif _illus:
		_clip = ""
		_puzzled_until = _clock + 0.8
	else:
		_animator.play_lesson_pose(&"head_tilt")
	_refresh_hint()
	if _is_lesson():
		var outcome := GameState.trick_lesson_card(trick_id, res)
		if outcome.has("error"):
			_back()
			Events.toast_requested.emit(str(outcome.error))
			return
		if outcome.has("stars"):
			result = outcome
	elif not _meal.is_empty():
		_finish_meal_gesture(res)
	else:
		trick_id = str(_cards[index + 1]) if index + 1 < _cards.size() else id
		var outcome := GameState.trick_show_card(id, res)
		if outcome.has("error"):
			_back()
			Events.toast_requested.emit(str(outcome.error))
			return
		if outcome.has("coins"):
			result = outcome


func _on_finished(_results: Array) -> void:
	if _closing:
		return
	if _is_lesson() and not result.is_empty():
		_show_result()
	elif not _sequence.is_empty() and not result.is_empty():
		_show_applause()


func _play_pose() -> void:
	if _illus:
		_clip = _card_id if _card_id != "" else trick_id
		_clip_t = 0.0
		_puzzled_until = -1.0
		return
	var clip := StringName(_def.get("lesson", {}).get("puppy_clip", _def.animation) if GameState.dog_look().body == "puppy" else _def.animation)
	_animator.play_lesson_pose(clip)


## O biscoitinho voa do anel até o Tiro e solta faíscas: o prêmio é automático.
func _fly_treat() -> void:
	if _closing or not is_inside_tree():
		return
	var start := _track.position + _track.ring_center()
	var target := _stage.position + _tiro.position + _tiro.size * Vector2(0.5, 0.3)
	var treat := TextureRect.new()
	treat.name = "LessonTreat"
	treat.texture = _cookie
	treat.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	treat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	treat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	treat.size = Vector2(40, 40)
	treat.pivot_offset = treat.size * 0.5
	treat.position = start - treat.size * 0.5
	add_child(treat)
	if Motion.reduced:
		treat.position = target - treat.size * 0.5
		_sparkle(target)
		get_tree().create_timer(0.5).timeout.connect(treat.queue_free)
		return
	var tween := treat.create_tween()
	tween.tween_property(treat, "position", target - treat.size * 0.5, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(treat, "rotation", TAU, 0.45)
	tween.tween_callback(_sparkle.bind(target))
	tween.tween_property(treat, "modulate:a", 0.0, 0.15)
	tween.tween_callback(treat.queue_free)


func _sparkle(at: Vector2) -> void:
	if _closing:
		return
	for i in 4:
		var spark := TextureRect.new()
		spark.name = "LessonSpark"
		spark.texture = SPARK
		spark.texture_filter = SOFT
		spark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		spark.size = Vector2(30, 30)
		spark.pivot_offset = spark.size * 0.5
		var angle := TAU * float(i) / 4.0 + 0.4
		spark.position = at - spark.size * 0.5
		add_child(spark)
		if Motion.reduced:
			get_tree().create_timer(0.5).timeout.connect(spark.queue_free)
			continue
		var tween := spark.create_tween().set_parallel(true)
		tween.tween_property(spark, "position", spark.position + Vector2(cos(angle), sin(angle)) * 46.0, 0.5)
		tween.tween_property(spark, "scale", Vector2(1.5, 1.5), 0.5)
		tween.tween_property(spark, "modulate:a", 0.0, 0.5)
		tween.chain().tween_callback(spark.queue_free)


func _process(delta: float) -> void:
	_clock += delta
	if _illus and not _closing:
		_tick_tiro(delta)
	if _closing or not _asking:
		return
	elapsed += delta
	var limit := float(Database.progression.trick_settings.meal.offer_seconds)
	_timing.value = 100.0 * (1.0 - elapsed / limit)
	if elapsed >= limit:
		_serve_meal(false)


# --- Tiro ilustrado (filhote) -----------------------------------------------------------------------------------------

func _trick_frame(clip: String, index: int) -> Texture2D:
	var path := ("res://assets/sprites/ui/yard/anim/jump_%d.png" if clip == "jump" else TRICK_ANIM + clip + "_%d.png") % clampi(index, 0, 5)
	if not _anim_tex.has(path):
		_anim_tex[path] = load(path) if ResourceLoader.exists(path) else load(TRICK_ANIM + "paw_0.png")
	return _anim_tex[path]


## Parado: sentadinho respirando. Acertou: os 6 quadros do truque e segura o último um instante. Errou: cabeça de lado.
func _tick_tiro(delta: float) -> void:
	var clip := "paw"
	var index := 0
	var lift := 0.0
	var squash := Vector2.ONE
	if _clip != "":
		_clip_t += delta
		var length := 6.0 / TRICK_FPS
		if Motion.reduced:
			index = 5
			if _clip_t > length + TRICK_HOLD: _clip = ""
		else:
			index = mini(int(_clip_t * TRICK_FPS), 5)
			var back := _clip in TRICK_RETURN
			var after := _clip_t - length - TRICK_HOLD
			if back and after > 0.0:
				index = 5 - mini(int(after * TRICK_FPS * 1.3), 5)  # levanta devagar, quadros ao contrário
			if after > (length / 1.3 if back else 0.0): _clip = ""
		if _clip != "":
			clip = _clip
			if clip == "jump" and not Motion.reduced:
				lift = sin(clampf((_clip_t - 0.15) / 0.5, 0.0, 1.0) * PI) * 46.0
		else:
			index = 0
	elif _clock < _puzzled_until:
		clip = "sit"
		index = 5
	if clip == "paw" and index == 0 and not Motion.reduced:
		var breath := sin(_clock * 3.2) * 0.022
		squash = Vector2(1.0 - breath * 0.5, 1.0 + breath)
	var tex := _trick_frame(clip, index)
	_tiro.texture = tex
	var side := minf(_stage.size.y - 20.0, 290.0)
	side = maxf(side, 90.0)
	var height := side * 0.78 / float(TRICK_SIT.get(clip, 0.97))
	var size_now := Vector2(height * tex.get_width() / tex.get_height(), height) * squash
	_tiro.size = size_now
	_tiro.position = Vector2((_stage.size.x - size_now.x) * 0.5, _stage.size.y - 10.0 - size_now.y - lift)


# --- Refeição e gorjeta ---------------------------------------------------------------------------------------------

func _finish_meal_gesture(res: int) -> void:
	_serving = true
	_meal_buttons.hide()
	_feedback.text = ("Muito bem!" if res > 0 else ("Quase! Vamos entregar." if _meal.has("order") else "Quase! Vamos comer."))
	await get_tree().create_timer(0.75).timeout
	var given := _meal
	if res == 2 and not _meal.has("order"):
		given = _meal.merged({"quality": "perfect"})
	_serve_meal(res > 0, given)


func _serve_meal(success: bool, given: Dictionary = {}) -> void:
	if _closing:
		return
	_close()
	if WeekTutorial.enrolled() and not _meal.has("order") and not _asking:
		WeekTutorial.finish("meal_trick")
	_serve.call((given if not given.is_empty() else _meal) if success else {})


# --- Fim ----------------------------------------------------------------------------------------------------------

func _show_applause() -> void:
	var host := Control.new()
	host.name = "ShowResult"
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(host)
	StepCardUi.stretch(host)
	var card := ModalCard.open(host, {"title": "Aplausos para o Tiro!", "icon": UiKit.ui_icon("trick_paw"),
		"haptic": "success", "confetti": true})
	card.add_text("A vovó e a Laís adoraram o show!")
	card.add_text("+%d moedas" % int(result.coins), &"TitleLabel")
	if int(result.biscuits) > 0:
		card.add_text("Show sem erros · +%d biscoitos" % int(result.biscuits))
	if bool(result.photo):
		card.add_text("Nova foto no Álbum · O show do Tiro")
	card.add_primary("Voltar ao tapete", _back).name = "ShowDone"


func _show_result() -> void:
	var host := Control.new()
	host.name = "LessonResult"
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(host)
	StepCardUi.stretch(host)
	var stars := int(result.stars)
	var card := ModalCard.open(host, {
		"title": "Aula concluída!",
		"icon": UiKit.ui_icon(str(_def.icon)),
		"haptic": "success",
		"confetti": stars == 3,
	})
	card.add_text(str(Database.progression.tricks[trick_id].name), &"TitleLabel")
	var art := UiKit.icon(CookPanel.stars_texture(stars, true), 48)
	art.name = "LessonStars"
	art.custom_minimum_size.x = 150
	card.add(art)
	card.add_text("+%d %s" % [stars, "acerto" if stars == 1 else "acertos"], &"TitleLabel")
	card.add_text(TrickUi.level_name(trick_id) + " · " + TrickUi.level_progress(trick_id))
	card.add_text("Gastou 1 biscoito", &"SmallLabel")
	card.add_primary("Voltar ao caderno", _back).name = "LessonDone"


## Sair pelo botão, pela aba, pelo Esc ou pelo voltar do celular: nada se perde (o biscoito só sai ao fim da aula).
func cancel() -> void:
	_back()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_ESCAPE and not _closing:
		_back()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree() and not _closing:
		_back()


func _back() -> void:
	if _closing:
		return
	if _meal.has("order"):
		_serve_meal(false)
		return
	if not _meal.is_empty() and not _serving:
		_serve_meal(false)
		return
	_close()
	if _is_lesson():
		if GameState.week.tutorial.erase("lesson"):
			Events.week_tutorial_changed.emit()
		GameState.cancel_trick_lesson(trick_id)
		TrickUi.open_lessons()
	elif not _sequence.is_empty():
		GameState.cancel_trick_show()
		TrickUi.open_show_panel()


func _release_host() -> void:
	if is_instance_valid(_main) and _main.has_method("set_row2_blocker"):
		_main.call("set_row2_blocker", "trick_lesson", false)
		if _main.has_method("set_hud_hidden"):
			_main.call("set_hud_hidden", "trick_lesson", false)
	_main = null


func _close() -> void:
	_closing = true
	_track.stop()
	_release_host()
	hide()
	queue_free()


func _exit_tree() -> void:
	_release_host()
	if _current == self:
		_current = null
		if _is_lesson():
			GameState.cancel_trick_lesson(trick_id)
		elif not _sequence.is_empty():
			GameState.cancel_trick_show()


## Retângulo (tela) que a mão do tutorial aponta: a área onde se desenha o gesto.
func tutorial_rect(id: String) -> Rect2:
	if not result.is_empty() or _closing:
		return Rect2()
	match id:
		"meal_gesture":
			return _stage.get_global_rect() if name == "MealTrick" and not _asking and not _serving else Rect2()
		"show":
			return _stage.get_global_rect() if name == "TrickShow" else Rect2()
	if _is_lesson() and id == "lesson_gesture_%s" % trick_id:
		return _stage.get_global_rect()
	return Rect2()
