class_name TrickGame
extends Control
## Jogo de truques "Passe o dedo e ele faz" (docs/plans/truques): Aula, Show, truque da refeição e gorjeta em tela cheia,
## sem HUD nem abas. A regra é do motor `TrickPlay` (passo fixo); o mundo é o `trick_game_stage.gd`, desenhado com
## interpolação. Aqui ficam a entrada do dedo, as plaquinhas, a confirmação de saída e o fim (o `GameState` confere o
## relatório; os cartões são do `TrickGameUi`). Aberto pela fachada `TrickLesson`.

const STAGE := preload("res://scripts/ui/trick_game_stage.gd")
const END_UI := "res://scripts/ui/trick_game_ui.gd"
const HUD_DIR := "res://assets/sprites/ui/leash/hud/"
const STAR := "res://assets/sprites/ui/yard/ball/star.png"
const CLOCK := "res://assets/sprites/ui/home/station_clock.png"
const CREAM := Color("fff3d6")
const CREAM_EDGE := Color("8a5a2c")
const SOFT := CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
const PILL_H := 40.0
const BANNER_TIME := 1.4
const LOAD_BUDGET_MS := 16.0
const MOUSE_ID := -2
const HAND_IDLE := 4.0
const END_WAIT := {"lesson": 1.9, "show": 2.0, "meal": 1.2}
const TEACH := {"butterfly": "Toque na borboleta!", "pair": "A %s pediu este!", "stay": "Segure!",
		"double": "Um atrás do outro!", "hen": "Toque na galinha!", "memory": "Desenhe de memória!",
		"tap": "Toca aqui!", "cat": "Pega o gatinho!", "rub": "Escova!", "pops": "Estoura!"}

static var current: TrickGame

## "lesson", "show" ou "meal".
var mode := "lesson"
var trick_id := ""
var meal: Dictionary = {}
var serve: Callable
## Testes e capturas: não anda sozinho; chame `advance(segundos)`.
var manual := false
## Testes, capturas e medida: quando válida, é chamada antes de cada passo (mexe o dedo do motor direto).
var robot: Callable

var run: TrickPlay.Run
## "loading", "banner", "play", "ending", "done".
var state := "loading"
var confirming := false
var serving := false
var result: Dictionary = {}

var _plan: Dictionary = {}
var _stage: Node2D
var _hud: Control
var _plates_node: Control
var _plates: Array[Rect2] = []
var _dots: Control
var _clock_icon: TextureRect
var _clock_label: Label
var _score_icon: TextureRect
var _score_label: Label
var _medals: Array[TextureRect] = []
var _medal_fill: Control
var _medal_art: TextureRect
var _exit: Button
var _skip: Button
var _message: Label
var _message_left := 0.0
var _banner: PanelContainer
var _banner_left := 0.0
var _confirm: Control
var _cover: Control
var _end_layer: Control

var _k := 1.0
var _extra := 0.0
var _acc := 0.0
var _time := 0.0
var _idle := 0.0
var _freeze := 0.0
var _shake := 0.0
var _ending_left := 0.0
var _shown_score := 0.0
var _score_bump := 0.0
var _hud_clock := -1
var _hud_paws := -1
var _hud_fill := -1.0
var _hud_dots := ""
var _pending_input := false
var _finger_id := -1
var _touched := false
var _attempted := false
var _closing := false
var _released := false
var _start_panel: YardStart    # a escolha da fantasia antes do primeiro show
var _lift := 0.0               # quanto o palco sobe enquanto ela está aberta
var _asked := false
var _accumulated := true
var _main: Node
var _paths: Array[String] = []
var _keep: Array[Resource] = []


func _ready() -> void:
	current = self
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	z_index = 4
	z_as_relative = false
	texture_filter = SOFT
	var host := get_parent()
	if host != null and host.has_method("set_row2_blocker"):
		_main = host
		host.call("set_row2_blocker", "trick_lesson", true)
		if host.has_method("set_hud_hidden"):
			host.call("set_hud_hidden", "trick_lesson", true)
		if host.has_method("set_tabs_hidden"):
			host.call("set_tabs_hidden", "trick_lesson", true)
		_pause_screens(true)
	_accumulated = Input.use_accumulated_input
	Input.use_accumulated_input = false
	resized.connect(_on_resized)
	_build_cover()
	var hat := GameState.show_hat()
	var cats := mode == "show" or (mode == "lesson" and not bool(_plan.get("first_ever", false)))
	_paths = STAGE.art_paths(mode == "show", hat, cats)
	for piece: String in ["disc", "paw_button_base", "paw_button_top", "spark", "flower"]:
		var path := STAGE.PLAY + piece + ".png"
		if not _paths.has(path):
			_paths.append(path)
	set_process(true)
	set_process_input(true)
	set_process_unhandled_key_input(true)


## O plano da partida (de `GameState` ou, na refeição, feito aqui). Chame antes de entrar na árvore.
func setup(plan: Dictionary) -> void:
	_plan = plan


func _build_cover() -> void:
	_cover = Control.new()
	_cover.name = "TrickLoading"
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_cover)
	var sky := Color("ab81cf") if mode == "show" else Color("6bc3fd")
	var grass := Color("7f9c2e") if mode == "show" else Color("a9d94a")
	for part: Array in [[sky, 0.0, 0.42], [grass, 0.42, 1.0]]:
		var rect := ColorRect.new()
		rect.color = part[0]
		rect.anchor_right = 1.0
		rect.anchor_top = part[1]
		rect.anchor_bottom = part[2]
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cover.add_child(rect)
	# A fantasia do Tiro balança enquanto as imagens entram (sem fantasia, a patinha).
	var box := size if size.x > 1.0 else get_viewport_rect().size
	var hat := GameState.show_hat()
	var art := _picture(_cover, "LoadingHat", load(STAGE.PLAY + ("paw_button_top" if hat == "none" else "hat_" + hat) + ".png") as Texture2D)
	art.size = Vector2.ONE * box.x * 0.3
	art.position = (box - art.size) * 0.5
	art.pivot_offset = art.size * 0.5
	if not Motion.reduced:
		var rock := art.create_tween().set_loops()
		rock.tween_property(art, "rotation", 0.22, 0.35).set_trans(Tween.TRANS_SINE)
		rock.tween_property(art, "rotation", -0.22, 0.35).set_trans(Tween.TRANS_SINE)
	if mode == "meal":
		return
	var out := BagUi.plain_button(cancel)
	out.name = "LoadingExit"
	_picture(out, "Art", _hud_tex("close")).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	out.custom_minimum_size = Vector2(48, 48)
	out.size = out.custom_minimum_size
	out.position = Vector2(box.x - 54.0, Hud.ROW1_TOP)
	_cover.add_child(out)


func _load_step(all: bool) -> void:
	var from := Time.get_ticks_usec()
	while not _paths.is_empty():
		_keep.append(load(_paths.pop_back()))
		if not all and (Time.get_ticks_usec() - from) / 1000.0 >= LOAD_BUDGET_MS:
			return
	_build_hud()
	_start_run()
	var cover := _cover
	_cover = null
	if not is_instance_valid(cover):
		return
	if manual or Motion.reduced:
		cover.queue_free()
		return
	move_child(cover, -1)
	for button: Node in cover.find_children("LoadingExit", "", false, false):
		button.queue_free()
	var fade := cover.create_tween()
	fade.tween_property(cover, "modulate:a", 0.0, 0.15)
	fade.tween_callback(cover.queue_free)


## Testes e capturas: termina a carga de uma vez.
func finish_load() -> void:
	if state == "loading" and not _closing:
		_load_step(true)


func _measure() -> void:
	var box := size if size.x > 1.0 else get_viewport_rect().size
	_k = box.x / 360.0
	_extra = box.y / _k - 780.0


## Partida nova: motor, mundo e placar do zero.
func _start_run() -> void:
	run = TrickPlay.new_run(_plan)
	_acc = 0.0
	_idle = 0.0
	_freeze = 0.0
	_shake = 0.0
	_ending_left = 0.0
	_shown_score = 0.0
	_score_bump = 0.0
	_hud_clock = -1
	_hud_paws = -1
	_hud_fill = -1.0
	_hud_dots = ""
	_touched = false
	_attempted = false
	_pending_input = false
	_finger_id = -1
	result = {}
	serving = false
	_message.hide()
	_message_left = 0.0
	_build_stage()
	_layout()
	_exit.visible = mode != "meal"
	if mode == "show":
		if _asked or manual:
			state = "banner"
			_show_banner()
		else:
			open_start()
	else:
		state = "play"
		_banner.hide()
	_refresh_hud()


## A escolha da fantasia: o palco espera, com o Tiro à vista acima da caixa.
func open_start() -> void:
	_asked = true
	state = "ready"
	_banner.hide()
	YardStart.quiet(_hud, _exit, true)
	_start_panel = YardStart.make("show")
	_start_panel.z_index = 5
	add_child(_start_panel)
	if is_instance_valid(_cover):
		move_child(_start_panel, _cover.get_index())
	_start_panel.picked.connect(func(id: String) -> void: _stage.call("set_hat", id))
	_start_panel.play.connect(_leave_start)
	_set_lift(_start_panel.lift_for((float(_stage.get("feet_y")) + 26.0) * _k, size.y))


func _leave_start() -> void:
	_start_panel = null
	if Motion.reduced or manual:
		_set_lift(0.0)
		_after_start()
		return
	var tween := create_tween()
	tween.tween_method(_set_lift, _lift, 0.0, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(_after_start)


## Direto para o show, sem a escolha (testes e capturas).
func skip_start() -> void:
	if _start_panel == null:
		return
	_start_panel.leave()
	_start_panel = null
	_set_lift(0.0)
	_after_start()


func _after_start() -> void:
	if state != "ready" or _closing:
		return
	YardStart.quiet(_hud, _exit, false)
	state = "banner"
	_show_banner()


func _set_lift(px: float) -> void:
	_lift = px
	_stage.position.y = -px


func _build_stage() -> void:
	if is_instance_valid(_stage):
		_stage.name = "OldStage"
		_stage.queue_free()
	_measure()
	_stage = STAGE.new()
	_stage.name = "TrickStage"
	_stage.scale = Vector2.ONE * _k
	add_child(_stage)
	move_child(_stage, 0)
	_stage.set("reduced", Motion.reduced)
	var item: Texture2D = null
	if mode == "meal" and not meal.has("order"):
		item = Database.item_icon(str(meal.item))
	_stage.call("setup", run, _extra, GameState.show_hat(), item)


func _on_resized() -> void:
	if run == null or state == "loading":
		return
	var old_k := _k
	var old_extra := _extra
	_measure()
	if absf(old_k - _k) > 0.001 or absf(old_extra - _extra) > 0.5:
		_build_stage()
		_stage.position.y = -_lift
		# Os discos que já existiam voltam a ser desenhados.
		for disc: Dictionary in run.discs:
			_stage.call("on_event", {"type": "spawn", "disc": disc.id})
	_layout()


# --- Placar ----------------------------------------------------------------------------------------------------------

func _picture(parent: Control, node_name: String, texture: Texture2D) -> TextureRect:
	var rect := TextureRect.new()
	rect.name = node_name
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = SOFT
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	return rect


func _cream_box(radius: int, side: float, vertical: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = CREAM
	box.border_color = CREAM_EDGE
	box.set_border_width_all(2)
	box.set_corner_radius_all(radius)
	box.content_margin_left = side
	box.content_margin_right = side
	box.content_margin_top = vertical
	box.content_margin_bottom = vertical
	box.shadow_color = Color(0.2, 0.1, 0.0, 0.22)
	box.shadow_size = 3
	box.shadow_offset = Vector2(0, 2)
	return box


func _text(node_name: String, px: int) -> Label:
	var label := StepCardUi.wood("", px, Palette.WOOD_INK)
	label.name = node_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _hud_tex(file: String) -> Texture2D:
	return load(HUD_DIR + file + ".png") as Texture2D


func _layer(node_name: String, painter: Callable) -> Control:
	var node := Control.new()
	node.name = node_name
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.draw.connect(painter)
	_hud.add_child(node)
	return node


func _build_hud() -> void:
	if _hud != null:
		return
	_hud = Control.new()
	_hud.name = "TrickHud"
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_hud)
	_plates_node = _layer("TrickPlates", _draw_plates)
	_dots = _layer("LessonDots", _draw_dots)
	_clock_icon = _picture(_hud, "ClockIcon", load(CLOCK) as Texture2D)
	_clock_label = _text("TrickClock", 20)
	_hud.add_child(_clock_label)
	_score_icon = _picture(_hud, "ScoreIcon", load(STAR) as Texture2D)
	_score_label = _text("TrickScore", 20)
	_hud.add_child(_score_label)
	for i in 3:
		_medals.append(_picture(_hud, "Paw_%d" % i, _hud_tex("medal_off")))
	_medal_fill = Control.new()
	_medal_fill.name = "MedalFill"
	_medal_fill.clip_contents = true
	_medal_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_medal_fill)
	_medal_art = _picture(_medal_fill, "Gold", _hud_tex("medal"))
	_exit = BagUi.plain_button(_ask_exit)
	_exit.name = "LessonExit"
	var art := _picture(_exit, "Art", _hud_tex("close"))
	art.position = Vector2(2, 2)
	art.size = Vector2(44, 44)
	_hud.add_child(_exit)
	if mode == "meal":
		var order := meal.has("order")
		_skip = FrameCard.button("Só entregar" if order else "Só dar", "yellow", 148.0 if order else 124.0, "MealTrickSkip", _skip_meal)
		_hud.add_child(_skip)
	_message = _text("LessonFeedback", 19)
	_message.add_theme_stylebox_override("normal", _cream_box(18, 14.0, 4.0))
	_message.hide()
	_hud.add_child(_message)
	_banner = PanelContainer.new()
	_banner.name = "TrickBanner"
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_theme_stylebox_override("panel", _cream_box(20, 20.0, 8.0))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	_banner.add_child(column)
	column.add_child(_text("BannerLevel", 28))
	column.add_child(_text("BannerNews", 18))
	_banner.hide()
	_hud.add_child(_banner)


func _draw_plates() -> void:
	for plate: Rect2 in _plates:
		var box := _cream_box(int(plate.size.y * 0.5), 0.0, 0.0)
		box.set_border_width_all(3)
		_plates_node.draw_style_box(box, plate)


## As 10 bolinhas da aula.
func _draw_dots() -> void:
	if mode != "lesson" or run == null or _plates.is_empty():
		return
	var plate := _plates[0]
	var count := run.results.size()
	var step := (plate.size.x - 20.0) / count
	var radius := minf(step * 0.4, plate.size.y * 0.28)
	for i in count:
		var center := Vector2(plate.position.x + 10.0 + step * (i + 0.5), plate.get_center().y)
		var value := int(run.results[i])
		var now := i == run.card and not run.done and value < 0
		var fill := Color("ffc92e") if value > 0 else (Color("e8a08a") if value == 0 else Color("e6d5b0"))
		var edge := Color("c98a12") if value > 0 else (Color("b86a52") if value == 0 else Color("c3a672"))
		if now:
			_dots.draw_circle(center, radius * 1.3, Color("ffe38a"), true, -1.0, true)
			edge = Color("e0941a")
		_dots.draw_circle(center, radius, edge, true, -1.0, true)
		_dots.draw_circle(center, radius - 1.6, fill, true, -1.0, true)
		_dots.draw_circle(center + Vector2(-radius, -radius) * 0.28, radius * 0.25, Color(1, 1, 1, 0.65), true, -1.0, true)


func _layout() -> void:
	if _hud == null or run == null:
		return
	var k := minf(_k, 1.25)
	var top := Hud.ROW1_TOP + 2.0
	var h := PILL_H * k
	var side := 10.0 * k
	_exit.custom_minimum_size = Vector2(48, 48)
	_exit.size = _exit.custom_minimum_size
	_exit.position = Vector2(size.x - side - 46.0, top + h * 0.5 - 24.0)
	var room := _exit.position.x - side - 4.0
	_plates.clear()
	var show := mode == "show"
	for node: CanvasItem in [_clock_icon, _clock_label, _score_icon, _score_label, _medals[0], _medals[1], _medals[2], _medal_fill]:
		node.visible = show
	if mode == "lesson":
		var wide := minf(260.0 * k, room - side)
		_plates.append(Rect2(side + (room - side - wide) * 0.5, top, wide, h * 0.9))
		_plates[0].position.y = top + h * 0.05
	elif show:
		var widths := [86.0 * k, 88.0 * k, 100.0 * k]
		var gap := 6.0 * k
		var total: float = widths[0] + widths[1] + widths[2] + gap * 2.0
		var x := side + maxf(0.0, room - side - total) * 0.5
		var clock := Rect2(x, top, widths[0], h)
		var score := Rect2(clock.end.x + gap, top, widths[1], h)
		var paws := Rect2(score.end.x + gap, top, widths[2], h)
		_plates.assign([clock, score, paws])
		var icon := 28.0 * k
		_clock_icon.position = clock.position + Vector2(6.0 * k, (h - icon) * 0.5)
		_clock_icon.size = Vector2(icon, icon)
		_clock_label.position = clock.position + Vector2(34.0 * k, 0)
		_clock_label.size = Vector2(clock.size.x - 38.0 * k, h)
		_score_icon.position = score.position + Vector2(5.0 * k, (h - icon) * 0.5)
		_score_icon.size = Vector2(icon, icon)
		_score_label.position = score.position + Vector2(32.0 * k, 0)
		_score_label.size = Vector2(score.size.x - 36.0 * k, h)
		for label: Label in [_clock_label, _score_label]:
			label.theme = HomeUi.theme(int(19.0 * k))
		var medal := 28.0 * k
		for i in 3:
			_medals[i].position = Vector2(paws.get_center().x - medal * 1.5 - 3.0 * k + (medal + 3.0 * k) * i, paws.get_center().y - medal * 0.5)
			_medals[i].size = Vector2(medal, medal)
			_medals[i].pivot_offset = _medals[i].size * 0.5
		_medal_art.size = Vector2(medal, medal)
		_hud_fill = -1.0
		_hud_paws = -1
	for layer: Control in [_plates_node, _dots]:
		layer.queue_redraw()
	if _skip != null:
		_skip.reset_size()
		_skip.position = Vector2((size.x - _skip.size.x) * 0.5, minf(size.y - 62.0, (722.0 + _extra) * _k))
	_refresh_hud()


func _show_banner() -> void:
	(_banner.find_child("BannerLevel", true, false) as Label).text = "Nível %d" % run.level
	(_banner.find_child("BannerNews", true, false) as Label).text = str(TrickPlay.level_cfg(run.level).text)
	_banner.modulate.a = 1.0
	_banner.show()
	_banner.reset_size()
	_banner.position = Vector2(roundf((size.x - _banner.size.x) * 0.5), roundf((455.0 + _extra) * _k))
	_banner.pivot_offset = _banner.size * 0.5
	_banner_left = BANNER_TIME
	if not Motion.reduced and not manual:
		_banner.scale = Vector2(0.7, 0.7)
		_banner.create_tween().tween_property(_banner, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Frase curta entre o Tiro e o disco.
func say(text: String, seconds: float = 1.4) -> void:
	_message.text = text
	_message.reset_size()
	_message.position = Vector2(roundf((size.x - _message.size.x) * 0.5), roundf(((506.0 if mode == "meal" else 440.0) + _extra) * _k))
	_message.pivot_offset = _message.size * 0.5
	_message.modulate.a = 1.0
	_message.show()
	_message_left = seconds
	if not Motion.reduced and not manual:
		Motion.pulse(_message)


func _refresh_hud() -> void:
	if run == null:
		return
	if mode == "lesson":
		var key := "%s %d %s" % [str(run.results), run.card, str(run.done)]
		if key != _hud_dots:
			_hud_dots = key
			_dots.queue_redraw()
		return
	if mode != "show":
		return
	var seconds := ceili(run.time_left)
	if seconds != _hud_clock:
		_hud_clock = seconds
		_clock_label.text = "0:%02d" % seconds
	var cuts: Array = TrickPlay.level_cfg(run.level).paws
	var lit := 0
	for cut: Variant in cuts:
		lit += 1 if roundi(_shown_score) >= int(cut) else 0
	if lit != _hud_paws:
		for i in 3:
			_medals[i].texture = _hud_tex("medal" if i < lit else "medal_off")
			if _hud_paws >= 0 and i >= _hud_paws and i < lit and not manual:
				Motion.pulse(_medals[i])
				Haptics.success()
		_hud_paws = lit
		_hud_fill = -1.0
	_medal_fill.visible = lit < 3
	if lit < 3:
		var low := 0.0 if lit == 0 else float(cuts[lit - 1])
		var high := float(cuts[lit])
		var side := _medals[lit].size.x
		# Quase cheia para em 80%: só fica inteira quando a patinha é ganha.
		var fill := roundf(clampf((_shown_score - low) / maxf(1.0, high - low), 0.0, 1.0) * 0.8 * side)
		if fill != _hud_fill:
			_hud_fill = fill
			_medal_fill.position = _medals[lit].position + Vector2(0, side - fill)
			_medal_fill.size = Vector2(side, fill)
			_medal_art.position = Vector2(0, fill - side)


# --- Quadro ----------------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _closing:
		return
	if state == "loading":
		if not manual:
			_load_step(false)
		return
	if manual:
		return
	var perf := PerfRecorder.begin()
	_tick(minf(delta, 0.1))
	PerfRecorder.end("trick.process", perf)


## Testes e capturas: avança o tempo em passos de 1/60 (com `manual`).
func advance(seconds: float) -> void:
	finish_load()
	for i in roundi(seconds / TrickPlay.STEP):
		if _closing:
			return
		_tick(TrickPlay.STEP)


func _tick(delta: float) -> void:
	if run == null or confirming:
		return
	_time += delta
	if _message_left > 0.0:
		_message_left -= delta
		_message.modulate.a = clampf(_message_left * 4.0, 0.0, 1.0)
		if _message_left <= 0.0:
			_message.hide()
	if state == "banner":
		_banner_left -= delta
		_banner.modulate.a = clampf(_banner_left * 4.0, 0.0, 1.0)
		if _banner_left <= 0.0:
			_banner.hide()
			state = "play"
	var alpha := 1.0
	if state == "play":
		if _finger_id == -1:
			_idle += delta
		_step_run(delta)
		if _closing:
			return
		if not manual:
			alpha = clampf(_acc / TrickPlay.STEP, 0.0, 1.0)
	var hand := false
	if state == "play" and mode != "show" and _finger_id == -1:
		hand = _idle >= HAND_IDLE or (mode == "lesson" and bool(run.plan.fresh) and run.card == 0 and not _touched)
	_stage.set("hand_wanted", hand)
	_step_shake(delta)
	_stage.call("render", alpha, delta)
	if mode == "show":
		var goal := float(run.score)
		if goal > _shown_score + 0.5 and _score_bump <= 0.0:
			_score_bump = 0.25
		_shown_score = goal if Motion.reduced or manual else move_toward(_shown_score, goal, maxf(120.0, (goal - _shown_score) * 8.0) * delta)
		_score_label.text = str(roundi(_shown_score))
		_score_bump = maxf(0.0, _score_bump - delta)
		_score_label.pivot_offset = _score_label.size * 0.5
		_score_label.scale = Vector2.ONE * (1.0 + (0.0 if Motion.reduced else 0.25 * sin(_score_bump / 0.25 * PI)))
	_refresh_hud()
	if state == "ending":
		_ending_left -= delta
		if _ending_left <= 0.0:
			_finish()


func _step_run(delta: float) -> void:
	if _freeze > 0.0:
		_freeze -= delta
		return
	_acc += delta
	var stepped := false
	# O que o dedo fez neste quadro já vale neste quadro, mesmo que o acumulador ainda não tenha chegado no passo.
	while _acc >= TrickPlay.STEP - 0.00001 or (_pending_input and not stepped):
		_acc -= TrickPlay.STEP
		stepped = true
		_pending_input = false
		if run.done:
			break
		if robot.is_valid():
			robot.call(run)
		_stage.call("snapshot")
		run.step()
		_handle(run.events)
		run.events.clear()
		if _freeze > 0.0:
			_acc = 0.0
			break
	_acc = maxf(_acc, -TrickPlay.STEP)
	if run.done and state == "play":
		_begin_ending()


func _step_shake(delta: float) -> void:
	if _shake <= 0.0:
		_stage.position = Vector2.ZERO
		return
	_shake = maxf(0.0, _shake - delta)
	_stage.position = Vector2(sin(_time * 75.0) * 20.0, cos(_time * 61.0) * 11.0) * _shake * _k


func _handle(events: Array[Dictionary]) -> void:
	for event: Dictionary in events:
		_stage.call("on_event", event)
		match str(event.type):
			"hit":
				_idle = 0.0
				if int(event.result) == 2 or bool(event.gold):
					Haptics.success()
				else:
					Haptics.tap()
				var strong := bool(event.gold)
				for disc: Dictionary in run.discs:
					if int(disc.id) == int(event.disc) and str(disc.kind) == "double":
						strong = true
				if strong and not Motion.reduced:
					_freeze = 0.04
					_shake = 0.22
			"wrong", "stay_eat":
				Haptics.error()
			"stay_done", "crowd":
				Haptics.success()
			"tap", "pop_one", "cat_hop":
				Haptics.tap()
			"cat_escape":
				Haptics.error()
			"spawn":
				# Na aula não há lista `teach`: o gatinho diz o que fazer.
				if mode == "lesson" and str(event.kind) == "cat":
					say("Pega o gatinho!", 1.8)
			"shoo", "half", "stay_start":
				Haptics.tap()
				if str(event.type) == "shoo" and _message.text.begins_with("Toque na"):
					_message_left = minf(_message_left, 0.15)
			"teach":
				var text := str(TEACH.get(str(event.kind), ""))
				if str(event.kind) == "pair":
					text = text % ("Laís" if str(run.wish.get("who", "")) == "lais" else "vovó")
				say(text, 1.6)
			"butterfly_land":
				if mode == "lesson":
					say("Toque na borboleta!", 1.8)
			"finale":
				Haptics.big()
				say("Grande final!" if mode == "show" else "Vale por dois!", 1.6)
			"attempt":
				match str(event.quality):
					"almost":
						say("Quase!", 1.0)
					"good":
						say("Isso!", 1.0)


func _begin_ending() -> void:
	state = "ending"
	_finger_id = -1
	_banner.hide()
	if mode == "meal":
		var res := int(run.results[0])
		serving = res > 0 or _attempted
		_ending_left = float(END_WAIT.meal) if res > 0 else 0.25
		if _skip != null and res > 0:
			_skip.hide()
		if res > 0:
			say("Muito bem!", 1.2)
	else:
		_ending_left = float(END_WAIT[mode])
		_stage.call("bow")
		_stage.call("confetti", 50 if mode == "show" else 24)
		_exit.hide()


# --- Entrada ---------------------------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if _closing:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_press(touch.index, touch.position)
		else:
			_release(touch.index, touch.position)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		_drag(drag.index, drag.position)
	elif event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_press(MOUSE_ID, event.position)
			else:
				_release(MOUSE_ID, event.position)
		elif event is InputEventMouseMotion:
			_drag(MOUSE_ID, event.position)


func _to_u(point: Vector2) -> Vector2:
	var local := (point - global_position) / _k
	return Vector2(local.x - 180.0, local.y - _extra)


func _press(index: int, point: Vector2) -> void:
	if confirming or run == null or not state in ["play", "banner"] or _finger_id != -1:
		return
	for button: Button in [_exit, _skip]:
		if button != null and button.visible and button.get_global_rect().has_point(point):
			return
	if state == "banner":
		_banner.hide()
		state = "play"
	_finger_id = index
	_touched = true
	_attempted = true
	_idle = 0.0
	run.finger_down(_to_u(point))
	_pending_input = true


func _drag(index: int, point: Vector2) -> void:
	if index != _finger_id or confirming or run == null:
		return
	run.finger_move(_to_u(point))
	_pending_input = true


func _release(index: int, point: Vector2) -> void:
	if index != _finger_id or run == null:
		return
	_finger_id = -1
	_idle = 0.0
	run.finger_up(_to_u(point))
	_pending_input = true


## Solta o dedo do motor (confirmação aberta, fim).
func _drop_finger() -> void:
	if _finger_id != -1 and run != null and run.stroke.size() > 0:
		run.finger_up(run.stroke[run.stroke.size() - 1])
	_finger_id = -1


# --- Fim -------------------------------------------------------------------------------------------------------------

func _finish() -> void:
	state = "done"
	if mode == "meal":
		var res := int(run.results[0])
		var given := meal
		if res == 2 and not meal.has("order"):
			given = meal.merged({"quality": "perfect"})
		_serve_meal(res > 0, given)
		return
	var outcome: Dictionary = GameState.call("trick_lesson_finish", trick_id, run.report(), run) if mode == "lesson" \
			else GameState.call("trick_show_finish", run.report(), run)
	if outcome.has("error") or outcome.is_empty():
		var error := str(outcome.get("error", ""))
		_back()
		if error != "":
			Events.toast_requested.emit(error)
		return
	result = outcome
	_exit.hide()
	_message.hide()
	_message_left = 0.0
	if not ResourceLoader.exists(END_UI):
		_back()
		return
	_end_layer = Control.new()
	_end_layer.name = "TrickEnd"
	_end_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_end_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_end_layer)
	var ui := load(END_UI) as GDScript
	if mode == "lesson":
		ui.call("lesson_result", _end_layer, trick_id, result, _again, _back)
	else:
		ui.call("show_result", _end_layer, result, _again, _back)


func _again() -> void:
	if _closing:
		return
	var plan: Dictionary = {}
	if mode == "lesson":
		var error := GameState.start_trick_lesson(trick_id)
		if error != "":
			Events.toast_requested.emit(error)
			_back()
			return
		plan = GameState.call("trick_lesson_plan")
	else:
		var offer: Dictionary = GameState.call("start_trick_show")
		if offer.has("error"):
			Events.toast_requested.emit(str(offer.error))
			_back()
			return
		plan = offer.plan
	if is_instance_valid(_end_layer):
		_end_layer.queue_free()
	_end_layer = null
	_plan = plan
	_start_run()


func _skip_meal() -> void:
	_serve_meal(false)


func _serve_meal(success: bool, given: Dictionary = {}) -> void:
	if _closing:
		return
	_close()
	if WeekTutorial.enrolled() and not meal.has("order") and success:
		WeekTutorial.finish("meal_trick")
	serve.call((given if not given.is_empty() else meal) if success else {})


# --- Sair ------------------------------------------------------------------------------------------------------------

func _ask_exit() -> void:
	if state == "done" or state == "ending" or confirming:
		return
	if state == "ready":
		_back()   # nada começou: sai sem perguntar
		return
	_drop_finger()
	confirming = true
	_confirm = Control.new()
	_confirm.name = "TrickConfirm"
	_confirm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_confirm)
	FrameCard.dim(_confirm)
	var card := PanelContainer.new()
	card.name = "ConfirmCard"
	card.add_theme_stylebox_override("panel", _cream_box(22, 16.0, 14.0))
	card.custom_minimum_size.x = minf(size.x - 32.0, 320.0)
	_confirm.add_child(card)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	card.add_child(body)
	var title := _text("ConfirmTitle", 20)
	title.text = "Parar a aula?" if mode == "lesson" else "Parar o show?"
	body.add_child(title)
	var note := _text("ConfirmText", 16)
	note.text = "O biscoito não é gasto." if mode == "lesson" else "Este show não vai contar."
	body.add_child(note)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	body.add_child(row)
	row.add_child(FrameCard.button("Continuar", "green", 128.0, "ConfirmKeep", _keep_playing))
	row.add_child(FrameCard.button("Parar", "yellow", 110.0, "ConfirmEnd", _back))
	card.reset_size()
	card.position = ((size - card.size) * 0.5).round()


func _keep_playing() -> void:
	confirming = false
	_finger_id = -1
	if is_instance_valid(_confirm):
		_confirm.queue_free()
	_confirm = null


## Sair pelo botão, pela aba, pelo Esc ou pelo voltar do celular (a aba não pergunta): nada se perde.
func cancel() -> void:
	_back()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_ESCAPE and not _closing:
		if confirming:
			_keep_playing()
		else:
			_back()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree() and not _closing:
		_back()


func _back() -> void:
	if _closing:
		return
	if meal.has("order"):
		_serve_meal(false)
		return
	if not meal.is_empty() and not serving:
		_serve_meal(false)
		return
	_close()
	if mode == "lesson":
		if GameState.week.tutorial.erase("lesson"):
			Events.week_tutorial_changed.emit()
		GameState.cancel_trick_lesson(trick_id)
		TrickUi.open()
	elif mode == "show":
		GameState.cancel_trick_show()
		TrickUi.open()


func _release_host() -> void:
	if _released:
		return
	_released = true
	Input.use_accumulated_input = _accumulated
	if is_instance_valid(_main) and _main.has_method("set_row2_blocker"):
		_main.call("set_row2_blocker", "trick_lesson", false)
		if _main.has_method("set_hud_hidden"):
			_main.call("set_hud_hidden", "trick_lesson", false)
		if _main.has_method("set_tabs_hidden"):
			_main.call("set_tabs_hidden", "trick_lesson", false)
	_pause_screens(false)
	_main = null


## O jogo cobre a tela toda: as telas de trás não desenham nem animam.
func _pause_screens(on: bool) -> void:
	var screens := _main.get_node_or_null("Layout/Screens") as Control if is_instance_valid(_main) else null
	if screens == null:
		return
	screens.visible = not on
	screens.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


func _close() -> void:
	_closing = true
	_release_host()
	hide()
	queue_free()


func _exit_tree() -> void:
	_release_host()
	_keep.clear()
	if current == self:
		current = null
		if mode == "lesson":
			GameState.cancel_trick_lesson(trick_id)
		elif mode == "show":
			GameState.cancel_trick_show()
	if current == null:
		TiroFigure.release()
		TrickDisc.release()


## Retângulo (tela) que a mão do tutorial aponta: o disco onde se desenha.
func tutorial_rect(id: String) -> Rect2:
	if not result.is_empty() or _closing or run == null or not state in ["play", "banner"]:
		return Rect2()
	match id:
		"meal_gesture":
			return _disc_rect() if name == "MealTrick" and not serving else Rect2()
		"show":
			return _disc_rect() if name == "TrickShow" else Rect2()
	if mode == "lesson" and id == "lesson_gesture_%s" % trick_id:
		return _disc_rect()
	return Rect2()


func _disc_rect() -> Rect2:
	var center := Vector2(0.0, float(run.d.disc.y))
	var radius := float(run.d.disc.r)
	for disc: Dictionary in run.discs:
		if str(disc.state) in ["in", "live"]:
			center = Vector2(float(disc.x), float(disc.y))
			radius = float(disc.r)
			break
	# Gatinho atravessando começa fora da tela.
	center.x = clampf(center.x, -180.0 + radius, 180.0 - radius)
	var at := global_position + Vector2(center.x + 180.0, center.y + _extra) * _k
	return Rect2(at - Vector2.ONE * radius * _k, Vector2.ONE * radius * 2.0 * _k)
