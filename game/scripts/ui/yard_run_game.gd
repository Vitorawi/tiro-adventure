class_name YardRunGame
extends YardPlay
## Corrida do quintal: três pistas, e o dedo desliza para o lado, para cima (pula) e para baixo (abaixa).
## Quem decide tudo é o `YardRun`; quem desenha o mundo é o `yard_run_stage.gd`. Aqui moram a carga, o placar, os
## gestos, a aula e o fim. Regras em docs/plans/corrida/01_JOGO.md.

const STAGE := "res://scripts/ui/yard_run_stage.gd"
const END_UI := "res://scripts/ui/yard_rain_ui.gd"
const HUD_DIR := "res://assets/sprites/ui/leash/hud/"
const STAR := "res://assets/sprites/ui/yard/ball/star.png"
const HAND_TEX := "res://assets/sprites/ui/cook_together/hand.png"
const CREAM := Color("fff3d6")
const CREAM_EDGE := Color("8a5a2c")
const HUD_Z := 2000
const PILL_H := 40.0
const BANNER_TIME := 1.5
const END_WAIT := 1.5
const MOUSE_ID := -2
const LOAD_BUDGET_MS := 18.0   # trabalho de carga por quadro
const SKY := Color("6abefd")
const GRASS := Color("a9d94a")
## O deslize vale assim que anda isto (px de 360), sem esperar o dedo soltar.
const SWIPE := 22.0
const TAP := 12.0
const TAP_TIME := 0.28
## Aula: a frase chega `LESSON_AHEAD` antes do obstáculo e, se ninguém fez nada, o mundo espera a `LESSON_STOP`.
const LESSON_AHEAD := 1.6
const LESSON_SOON := 0.6        # pulo e abaixar: quem obedece na hora já passa; mais cedo, ele pousava antes do tronco
const LESSON_STOP := 0.46
const LESSON := {"left": "Deslize para o lado!", "right": "Deslize para o lado!", "jump": "Deslize para cima!", "duck": "Deslize para baixo!"}
const HINTS := {"hen": "Galinha passando!", "roller": "O fardo rola! Troque de pista.", "bird": "Olha a gralha! Abaixe.",
		"bubble": "A bolha segura uma batida!", "double": "Tudo vale em dobro!", "spring": "Boing! Lá no alto.", "turbo": "Turbo! Derrube tudo.", "magnet": "O ímã puxa tudo!",
		"fly": "Voando! Pegue tudo.", "bale": "Suba pela rampa!"}

## Testes e capturas: não anda sozinho; chame `advance(segundos)`.
var manual := false
## Testes, capturas e medida: quando válida, devolve os gestos de cada passo no lugar do dedo.
var robot: Callable

var run: YardRun.Run
## "loading", "banner", "tutorial", "play", "ending", "done".
var state := "banner"
var confirming := false

var _world: Node2D
var _hud: Control
var _plates_node: Control
var _heart_plate := Rect2()
var _score_plate := Rect2()
var _way := Rect2()            # a barrinha do caminho (fases com objetivo)
var _heart_pics: Array[TextureRect] = []
var _letters: Array[TextureRect] = []
var _powers: RunPowers         # os poderes ligados, com o tempo em volta
var _score_label: Label
var _score_icon: TextureRect
var _medals: Array[TextureRect] = []
var _fills: Array[Control] = []
var _golds: Array[TextureRect] = []
var _goal: YardGoal.Plate          # só nas fases com objetivo
var _goal_level := 0
var _exit: Button
var _message: Label
var _message_left := 0.0
var _banner: PanelContainer
var _banner_left := 0.0
var _confirm: Control
var _tut_panel: PanelContainer
var _tut_label: Label
var _tut_hand: TextureRect
var _need := ""                # o gesto que a aula espera agora ("" = nenhum)
var _need_row := -1
var _waiting := false          # o mundo está parado esperando o gesto
var _hand_time := 0.0
var _tut_end := 0.0
var _extra := 0.0
var _px := 1.0
var _acc := 0.0
var _freeze := 0.0
var _ending_left := 0.0
var _shown_score := 0.0
var _score_bump := 0.0
var _hud_hearts := -1
var _hud_word := -1
var _hud_paws := -1
var _card_open := false
var _loading := false
var _jobs: Array[Dictionary] = []   # {run: Callable, alone: bool}: `alone` deixa o resto para o quadro seguinte
var _spare: Node2D                  # o mundo que está carregando, ainda fora da árvore
var _cover: Control
var _hint_queue: Array[String] = []
var _hints_seen: Array[String] = []   # gravadas só no fim ou na saída

# Dedo.
var _finger_id := -1
var _finger_from := Vector2.ZERO
var _finger_born := 0.0
var _acts: Array[String] = []
var _last_act := ""
var _last_act_at := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	z_index = 4
	texture_filter = SOFT
	var host := get_parent()
	if host != null and host.has_method("set_row2_blocker"):
		_main = host
		host.call("set_row2_blocker", "yard_play", true)
		if host.has_method("set_hud_hidden"):
			host.call("set_hud_hidden", "yard_play", true)
		if host.has_method("set_tabs_hidden"):
			host.call("set_tabs_hidden", "yard_run", true)
		_pause_screens(true)
	resized.connect(_on_resized)
	_begin_loading()
	set_process(not manual)
	set_process_input(true)
	set_process_unhandled_key_input(true)
	_clear_notice.call_deferred()


# --- Carga -----------------------------------------------------------------------------------------------------------

## A tela abre no primeiro quadro com o céu, a grama e a cenoura; o resto entra em partes, um pouco por quadro, e a
## partida (faixa "Nível N") só começa quando tudo está pronto.
func _begin_loading() -> void:
	_loading = true
	state = "loading"
	_build_cover()
	_job(func() -> void: pass, true)   # o primeiro quadro só mostra a capa
	_job(func() -> void: _spare = (load(STAGE) as GDScript).new(), true)
	_job(_build_hud)
	_job(func() -> void:
		_hud.hide()
		if not _prepare_run(bool(round_data.get("tutorial", false))):
			return
		_spare.call("dress", str(run.cfg.get("theme", "garden")))
		for step: Callable in _spare.call("warm_steps"):
			_job(step, true)
		# O cartão do fim sai num quadro só: o script e as peças da moldura já ficam carregados.
		_job(func() -> void: load(END_UI))
		for piece: String in ["frame", "button_green", "button_yellow", "card", "card_on", "close", "pill_neutral", "pill_gold", "plank", "check"]:
			_job(func() -> void: CookV2.tex(piece))
		_job(func() -> void: load("res://assets/sprites/ui/fx/rays.png"))
		_job(func() -> void: _build_world(), true)
		# Placar e faixa desenham uma vez por baixo da capa: as letras deles já saem prontas.
		_job(_show_hud_under_cover, true)
		if not bool(round_data.get("tutorial", false)):
			_job(_show_banner, true)
		_job(_finish_loading))


func _job(run_it: Callable, alone: bool = false) -> void:
	_jobs.append({"run": run_it, "alone": alone})


func _load_step() -> void:
	var from := Time.get_ticks_usec()
	while _loading and not _jobs.is_empty():
		var job: Dictionary = _jobs.pop_front()
		(job.run as Callable).call()
		if bool(job.alone) or (Time.get_ticks_usec() - from) / 1000.0 >= LOAD_BUDGET_MS:
			break


## Testes e capturas: termina a carga de uma vez.
func finish_load() -> void:
	while _loading and not _jobs.is_empty():
		var job: Dictionary = _jobs.pop_front()
		(job.run as Callable).call()


func _show_hud_under_cover() -> void:
	_hud.show()
	_layout()


func _finish_loading() -> void:
	_loading = false
	_jobs.clear()
	_hud.show()
	_enter()
	var cover := _cover
	_cover = null
	if manual or Motion.reduced:
		cover.queue_free()
	else:
		cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tween := cover.create_tween()
		tween.tween_property(cover, "modulate:a", 0.0, 0.15)
		tween.tween_callback(cover.queue_free)


func _build_cover() -> void:
	_cover = Control.new()
	_cover.name = "RunLoading"
	_cover.z_index = HUD_Z + 10
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_cover)
	var box := size if size.x > 1.0 else get_viewport_rect().size
	for part: Array in [[SKY, 0.0, 0.56], [GRASS, 0.56, 1.0]]:
		var rect := ColorRect.new()
		rect.color = part[0]
		rect.anchor_right = 1.0
		rect.anchor_top = part[1]
		rect.anchor_bottom = part[2]
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cover.add_child(rect)
	var picture := _picture(_cover, "LoadingPicture", load(YARD_DIR + "treat_carrot.png") as Texture2D)
	var side := box.x * 0.26
	picture.size = Vector2(side, side)
	picture.position = (box - picture.size) * 0.5
	picture.pivot_offset = picture.size * 0.5
	if not Motion.reduced:
		picture.modulate.a = 0.0
		picture.create_tween().tween_property(picture, "modulate:a", 1.0, 0.15)
		var rock := picture.create_tween().set_loops()
		rock.tween_property(picture, "rotation", 0.22, 0.35).set_trans(Tween.TRANS_SINE)
		rock.tween_property(picture, "rotation", -0.22, 0.35).set_trans(Tween.TRANS_SINE)
	var out := BagUi.plain_button(_close)
	out.name = "LoadingExit"
	_picture(out, "Art", _hud_tex("close")).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	out.custom_minimum_size = Vector2(48, 48)
	out.size = out.custom_minimum_size
	out.position = Vector2(box.x - 8.0 - 46.0, Hud.ROW1_TOP)
	_cover.add_child(out)


func _clear_notice() -> void:
	var notice: Variant = _main.get("_notice") if is_instance_valid(_main) else null
	if notice is Notice:
		(notice as Notice).finish_current()


## Começa a aula (uma vez) ou a partida da rodada aberta; o mundo é montado de novo.
func _start_match(tutorial: bool) -> void:
	if _prepare_run(tutorial):
		_build_world()
		_enter()


## A partida nova do motor, com tudo zerado (sem desenhar nada).
func _prepare_run(tutorial: bool) -> bool:
	var plan: Dictionary = YardRun.tutorial_plan() if tutorial else GameState.yard_run_plan(int(round_data.id))
	if plan.is_empty():
		_close()
		return false
	run = YardRun.new_run(plan)
	_drop_fingers()
	_acc = 0.0
	_freeze = 0.0
	_ending_left = 0.0
	_shown_score = 0.0
	_score_bump = 0.0
	_hud_hearts = -1
	_hud_word = -1
	_hud_paws = -1
	_need = ""
	_need_row = -1
	_waiting = false
	_tut_end = 0.0
	_hint_queue.clear()
	_message.hide()
	_message_left = 0.0
	_tut_hand.hide()
	_tut_panel.hide()
	if not _loading:
		state = "tutorial" if tutorial else "banner"
	return true


## Com o mundo montado: placar no lugar, faixa do nível (ou a aula) e a largada.
func _enter() -> void:
	state = "tutorial" if run.tutorial else "banner"
	_layout()
	if state == "banner":
		_show_banner()
	else:
		_banner.hide()
	if _world != null:
		_world.call("render", 1.0, 0.0)


func _measure() -> void:
	var box := size if size.x > 1.0 else get_viewport_rect().size
	_px = box.x / 360.0
	_extra = box.y / _px - 780.0


func _build_world() -> void:
	if is_instance_valid(_world):
		for sign: Control in [_message, _banner, _tut_panel]:
			sign.reparent(_hud, false)
		remove_child(_world)
		_world.queue_free()
	_measure()
	_world = _spare
	if _world == null:   # jogar de novo, ou a partida logo depois da aula: os desenhos já estão na memória
		_world = (load(STAGE) as GDScript).new()
		_world.call("dress", str(run.cfg.get("theme", "garden")))
		for step: Callable in _world.call("warm_steps"):
			step.call()
	_spare = null
	_world.name = "RunStage"
	_world.z_index = 30
	_world.scale = Vector2.ONE * _px
	add_child(_world)
	move_child(_world, 0)
	_world.set("reduced", Motion.reduced)
	_world.call("setup", run, _extra)
	var signs: Control = _world.get("signs")
	for sign: Control in [_message, _banner, _tut_panel]:
		sign.reparent(signs, false)


func _on_resized() -> void:
	if run == null or _loading:
		return
	var old_k := _px
	var old_extra := _extra
	_measure()
	if absf(old_k - _px) > 0.001 or absf(old_extra - _extra) > 0.5:
		_build_world()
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


func _build_hud() -> void:
	_hud = Control.new()
	_hud.name = "RunHud"
	_hud.z_index = HUD_Z
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_hud)
	_plates_node = Control.new()
	_plates_node.name = "RunPlates"
	_plates_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plates_node.draw.connect(_draw_plates)
	_hud.add_child(_plates_node)
	for i in 4:
		_heart_pics.append(_picture(_hud, "Heart_%d" % i, load(YARD_DIR + "heart.png") as Texture2D))
	for i in 4:
		_letters.append(_picture(_hud, "Letter_%d" % i, load(YARD_DIR + "letter_%s.png" % YardRun.WORD[i]) as Texture2D))
	_powers = RunPowers.new()
	_powers.name = "RunPowers"
	_powers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_powers)
	_score_icon = _picture(_hud, "ScoreIcon", load(STAR) as Texture2D)
	_score_label = _text("RunScore", 20)
	_hud.add_child(_score_label)
	for i in 3:
		_medals.append(_picture(_hud, "Paw_%d" % i, YardGoal.star(false)))
		var fill := Control.new()
		fill.name = "MedalFill_%d" % i
		fill.clip_contents = true
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hud.add_child(fill)
		_fills.append(fill)
		_golds.append(_picture(fill, "Gold", YardGoal.star(true)))
	_exit = BagUi.plain_button(_ask_exit)
	_exit.name = "YardExit"
	var art := _picture(_exit, "Art", _hud_tex("close"))
	art.position = Vector2(2, 2)
	art.size = Vector2(44, 44)
	_hud.add_child(_exit)
	_message = _text("RunMessage", 18)
	_message.add_theme_stylebox_override("normal", _cream_box(18, 14.0, 4.0))
	_message.hide()
	_hud.add_child(_message)
	_banner = PanelContainer.new()
	_banner.name = "RunBanner"
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_theme_stylebox_override("panel", _cream_box(20, 20.0, 8.0))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	_banner.add_child(column)
	column.add_child(_text("BannerLevel", 28))
	column.add_child(_text("BannerNews", 18))
	_banner.hide()
	_hud.add_child(_banner)
	_tut_panel = PanelContainer.new()
	_tut_panel.name = "RunTutorial"
	_tut_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tut_panel.add_theme_stylebox_override("panel", _cream_box(22, 18.0, 10.0))
	_tut_label = _text("TutorialText", 22)
	_tut_panel.add_child(_tut_label)
	_tut_panel.hide()
	_hud.add_child(_tut_panel)
	_tut_hand = _picture(_hud, "TutorialHand", load(HAND_TEX) as Texture2D)
	_tut_hand.hide()


func _draw_plates() -> void:
	if run == null or state == "tutorial":
		return
	for plate: Rect2 in [_heart_plate] if _goal != null else [_heart_plate, _score_plate]:
		var box := _cream_box(int(plate.size.y * 0.5), 0.0, 0.0)
		box.set_border_width_all(3)
		_plates_node.draw_style_box(box, plate)
	if _goal != null:
		# Quanto falta para a linha de chegada.
		var trough := StyleBoxFlat.new()
		trough.bg_color = Color(CREAM, 0.92)
		trough.border_color = CREAM_EDGE
		trough.set_border_width_all(2)
		trough.set_corner_radius_all(int(_way.size.y * 0.5))
		_plates_node.draw_style_box(trough, _way)
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color("7cc52f")
		fill.set_corner_radius_all(int(_way.size.y * 0.5) - 2)
		var inside := _way.grow(-3.0)
		inside.size.x = maxf(inside.size.y, inside.size.x * clampf(run.progress(), 0.0, 1.0))
		_plates_node.draw_style_box(fill, inside)


## Em cima: corações, objetivo (ou pontos) e o X. Embaixo: as letras de TIRO e as estrelas (ou o caminho).
func _layout() -> void:
	if _hud == null or run == null:
		return
	var k := minf(_px, 1.25)
	var top := Hud.ROW1_TOP
	var h := PILL_H * k
	var side := 10.0 * k
	_exit.custom_minimum_size = Vector2(48, 48)
	_exit.size = _exit.custom_minimum_size
	_exit.position = Vector2(size.x - side - 46.0, top + h * 0.5 - 24.0)
	var full := int(run.cfg.get("hearts", 4))
	var heart := 21.0 * k
	_heart_plate = Rect2(side, top, (heart + 1.0 * k) * full + 20.0 * k, h)
	for i in 4:
		_heart_pics[i].size = Vector2(heart, heart)
		_heart_pics[i].pivot_offset = _heart_pics[i].size * 0.5
		_heart_pics[i].position = _heart_plate.position + Vector2(10.5 * k + (heart + 1.0 * k) * i, (h - heart) * 0.5)
	var left := _heart_plate.end.x + 6.0 * k
	var room := _exit.position.x - 4.0 * k - left
	if _goal != null:
		_goal.place(Rect2(left, top, room, h), k)
		_way = Rect2(left + 12.0 * k, top + h + 8.0 * k, room - 24.0 * k, 12.0 * k)
	var wide := 108.0 * k
	_score_plate = Rect2(left + (room - wide) * 0.5, top, wide, h)
	var icon := 28.0 * k
	_score_icon.position = _score_plate.position + Vector2(6.0 * k, (h - icon) * 0.5)
	_score_icon.size = Vector2(icon, icon)
	_score_label.position = _score_plate.position + Vector2(34.0 * k, 0)
	_score_label.size = Vector2(wide - 42.0 * k, h)
	_score_label.theme = HomeUi.theme(int(19.0 * k))
	var medal := 24.0 * k
	for i in 3:
		_medals[i].position = Vector2(_score_plate.get_center().x - medal * 1.5 - 3.0 * k + (medal + 3.0 * k) * i, _score_plate.end.y + 3.0 * k)
		_medals[i].size = Vector2(medal, medal)
		_medals[i].pivot_offset = _medals[i].size * 0.5
		_golds[i].size = _medals[i].size
	var letter := 24.0 * k
	for i in 4:
		_letters[i].size = Vector2(letter, letter)
		_letters[i].pivot_offset = _letters[i].size * 0.5
		_letters[i].position = Vector2(_heart_plate.get_center().x + (letter + 1.0 * k) * (i - 2), _heart_plate.end.y + 4.0 * k)
	_powers.position = Vector2(_heart_plate.position.x, _heart_plate.end.y + 62.0 * k)
	_powers.px = k
	if _world != null:
		_world.set("score_point", (_goal.position + _goal.size * Vector2(0.27, 0.5) if _goal != null else _score_icon.position + _score_icon.size * 0.5) / _px)
	_hud_hearts = -1
	_hud_word = -1
	_refresh_hud()


func _show_banner() -> void:
	if _goal != null:
		YardGoal.fill_banner(_banner, "run", run.level)
	else:
		(_banner.find_child("BannerLevel", true, false) as Label).text = "Nível %d" % run.level
		(_banner.find_child("BannerNews", true, false) as Label).text = str(YardRun.level_cfg(run.level).text)
	_banner.modulate.a = 1.0
	_banner.show()
	_banner.reset_size()
	_place_sign(_banner, 150.0)
	_banner.pivot_offset = _banner.size * 0.5
	_banner_left = BANNER_TIME if _goal == null else YardGoal.intro_time("run", run.level)
	if not Motion.reduced and not manual:
		_banner.scale = Vector2(0.7, 0.7)
		_banner.create_tween().tween_property(_banner, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Frase no céu, em px de 360 (mora no mundo).
func _place_sign(sign: Control, y: float) -> void:
	sign.position = Vector2(roundf((360.0 - sign.size.x) * 0.5), y + Hud.ROW1_TOP / _px)


func say(text: String, seconds: float = 1.3) -> void:
	_message.text = text
	_message.reset_size()
	_place_sign(_message, 96.0)
	_message.modulate.a = 1.0
	_message.show()
	_message_left = seconds


func _queue_hint(key: String) -> void:
	var mark := "yard_run_hint:" + key
	if state != "play" or not HINTS.has(key) or _hint_queue.has(key) or _hints_seen.has(mark) or GameState.progress.seen.has(mark):
		return
	_hint_queue.append(key)


func _step_hints() -> void:
	if state != "play":
		return
	# A dica sai quando a coisa aparece pela primeira vez, ainda longe.
	for thing: Dictionary in run.things:
		var gap: float = run.thing_d(thing) - run.dist
		if gap > 0.0 and gap < run.speed() * 1.9 and str(thing.kind) in ["hen", "roller", "bird"]:
			_queue_hint(str(thing.kind))
	for bale: Dictionary in run.bales:
		if float(bale.from) > run.dist and float(bale.from) - run.dist < run.speed() * 1.9:
			_queue_hint("bale")
	if _hint_queue.is_empty() or _message_left > 0.0:
		return
	var key: String = _hint_queue.pop_front()
	_hints_seen.append("yard_run_hint:" + key)
	say(str(HINTS[key]), 1.5)


## Troca a placa quando a partida é de outra fase.
func _sync_goal() -> void:
	if _goal_level == run.level:
		return
	_goal_level = run.level
	if _goal != null:
		_goal.queue_free()
		_goal = null
	var goal := YardRun.goal(run.level)
	if not goal.is_empty():
		_goal = YardGoal.Plate.new("run", goal)
		_hud.add_child(_goal)
	_layout()


func _refresh_hud() -> void:
	if run == null:
		return
	_sync_goal()
	var tutorial := state == "tutorial"
	_powers.sync(run, tutorial)
	var full := int(run.cfg.get("hearts", 4))
	if _hud_hearts != run.hearts:
		for i in 4:
			_heart_pics[i].visible = i < full and not tutorial
			_heart_pics[i].texture = load(YARD_DIR + ("heart.png" if i < run.hearts else "heart_empty.png")) as Texture2D
			if _hud_hearts > i and i >= run.hearts and not manual:
				Motion.pulse(_heart_pics[i])
		_hud_hearts = run.hearts
	var have := 0
	for i in 4:
		have |= int(bool(run.letters[i])) << i
	if have != _hud_word:
		for i in 4:
			var lit := bool(have >> i & 1)
			_letters[i].visible = not tutorial
			_letters[i].modulate = Color.WHITE if lit else Color(1, 1, 1, 0.38)
			if lit and _hud_word >= 0 and not bool(_hud_word >> i & 1) and not manual:
				Motion.pulse(_letters[i])
		_hud_word = have
	var points := _goal == null and not tutorial
	for node: CanvasItem in [_score_icon, _score_label, _medals[0], _medals[1], _medals[2], _fills[0], _fills[1], _fills[2]]:
		node.visible = points
	_plates_node.queue_redraw()
	if _goal != null:
		_goal.visible = not tutorial
		return
	# A 1ª estrela enche com o caminho (é chegar) e nunca fica atrás da 2ª; a 2ª e a 3ª, com os pontos.
	var cuts := YardRun.cuts(run.level)
	var parts := [maxf(run.progress(), _shown_score / maxf(1.0, float(cuts[1]))), _shown_score / maxf(1.0, float(cuts[1])),
			(_shown_score - float(cuts[1])) / maxf(1.0, float(cuts[2]) - float(cuts[1]))]
	var lit := 0
	for i in 3:
		var part := clampf(float(parts[i]), 0.0, 1.0)
		if part >= 1.0:
			lit += 1
		var side := _medals[i].size.x
		var fill := roundf((part if part >= 1.0 else part * 0.75) * side)
		_golds[i].modulate.a = 1.0 if part >= 1.0 else 0.4   # estrela pela metade não parece ganha
		_fills[i].position = _medals[i].position + Vector2(0, side - fill)
		_fills[i].size = Vector2(side, fill)
		_golds[i].position = Vector2(0, fill - side)
	if lit > _hud_paws and _hud_paws >= 0 and not manual:
		Haptics.success()
	_hud_paws = lit


# --- Jogo ------------------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	var perf := PerfRecorder.begin()
	_tick(minf(delta, 0.1))
	PerfRecorder.end("yard.process", perf)


## Testes e capturas: avança o tempo em passos de 1/60 (com `manual`).
func advance(seconds: float) -> void:
	finish_load()
	for i in roundi(seconds / YardRun.STEP):
		_tick(YardRun.STEP)


func _tick(delta: float) -> void:
	if _loading:
		_load_step()
		return
	if run == null or confirming:
		return
	_time += delta
	if _message_left > 0.0:
		_message_left -= delta
		_message.modulate.a = clampf(_message_left * 4.0, 0.0, 1.0)
		if _message_left <= 0.0:
			_message.hide()
	_step_hints()
	if state == "banner":
		_banner_left -= delta
		_banner.modulate.a = clampf(_banner_left * 4.0, 0.0, 1.0)
		if _banner_left <= 0.0:
			_banner.hide()
			state = "play"
	var alpha := 1.0
	if state == "tutorial":
		_tutorial_tick(delta)
	if state in ["play", "tutorial"]:
		if not _waiting:
			_step_run(delta)
		if not manual:
			alpha = clampf(_acc / YardRun.STEP, 0.0, 1.0)
	_world.call("render", alpha, 0.0 if _waiting else delta)
	_step_score(delta)
	_refresh_hud()
	if state == "ending":
		_ending_left -= delta
		if _ending_left <= 0.0:
			_show_end()
	elif state == "done" and not result.is_empty():
		# Um quadro para cada coisa pesada: prêmio, depois o cartão, depois as dicas vistas.
		if not _card_open:
			_open_card()
		else:
			_flush_hints()


func _step_run(delta: float) -> void:
	if _freeze > 0.0:
		_freeze -= delta
		return
	_acc += delta
	while _acc >= YardRun.STEP and not run.done:
		_acc -= YardRun.STEP
		if robot.is_valid():
			for act: Variant in robot.call():
				_acts.append(str(act))
		_world.call("snapshot")
		run.step(_acts)
		_acts.clear()
		_handle(run.take_events())
		if _freeze > 0.0:
			break
	if run.done and state == "play":
		state = "ending"
		_ending_left = END_WAIT
		_drop_fingers()
		if run.hearts > 0:
			_world.call("confetti", 50)
			say("Chegou!", 2.0)
		else:
			say("Foi quase!", 2.0)


func _step_score(delta: float) -> void:
	if _goal != null:
		_goal.step(run.value(), delta, manual or Motion.reduced)
		return
	var want := float(run.score)
	_shown_score = want if Motion.reduced or manual or want < _shown_score \
			else move_toward(_shown_score, want, maxf(120.0, (want - _shown_score) * 8.0) * delta)
	_score_label.text = str(roundi(_shown_score))
	_score_bump = maxf(0.0, _score_bump - delta)
	_score_label.pivot_offset = _score_label.size * 0.5
	_score_label.scale = Vector2.ONE * (1.0 + 0.25 * sin(_score_bump / 0.25 * PI))


func _handle(events: Array[Dictionary]) -> void:
	for event: Dictionary in events:
		_world.call("on_event", event)
		match str(event.type):
			"hit":
				Haptics.error()
				if not Motion.reduced:
					_freeze = 0.07
			"take":
				var kind := str(event.good.kind)
				if kind not in ["carrot", "treat"]:
					Haptics.success()
					_score_bump = 0.0 if Motion.reduced else 0.25
				_queue_hint(kind)
			"word":
				Haptics.big()
			"smash":
				Haptics.tap()
			"pop":
				Haptics.success()


# --- Dedo ------------------------------------------------------------------------------------------------------------

## Deslizar em qualquer lugar da tela: lados trocam de pista, cima pula, baixo abaixa; um toque curto também pula.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_finger_down(touch.index, touch.position - global_position)
		else:
			_finger_up(touch.index)
	elif event is InputEventScreenDrag:
		var move := event as InputEventScreenDrag
		_finger_move(move.index, move.position - global_position)
	elif event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_finger_down(MOUSE_ID, event.position - global_position)
			else:
				_finger_up(MOUSE_ID)
		elif event is InputEventMouseMotion:
			_finger_move(MOUSE_ID, event.position - global_position)


func _finger_down(index: int, point: Vector2) -> void:
	if _loading or confirming or state == "done" or _finger_id != -1:
		return
	if _exit.visible and Rect2(_exit.position, _exit.size).grow(4.0).has_point(point):
		return
	if state == "banner":
		_banner_left = minf(_banner_left, 0.12)   # encostar já larga
	_finger_id = index
	_finger_from = point
	_finger_born = _time
	_swiped = false


## O gesto vale no meio do caminho: dá para emendar outro sem tirar o dedo.
func _finger_move(index: int, point: Vector2) -> void:
	if index != _finger_id:
		return
	var way := point - _finger_from
	if way.length() < SWIPE * _px:
		return
	_finger_from = point
	# Seguindo no mesmo deslize, só conta de novo se mudar de direção ou andar bastante.
	var act := ("right" if way.x > 0.0 else "left") if absf(way.x) > absf(way.y) else ("duck" if way.y > 0.0 else "jump")
	if _swiped and act == _last_act and _time - _last_act_at < 0.2:
		return
	_swiped = true
	_last_act = act
	_last_act_at = _time
	gesture(act)


func _finger_up(index: int) -> void:
	if index != _finger_id:
		return
	_finger_id = -1
	if not _swiped and _time - _finger_born < TAP_TIME:
		gesture("jump")


func _drop_fingers() -> void:
	_finger_id = -1
	_swiped = false
	_acts.clear()


## Um gesto da pessoa: "left", "right", "jump" ou "duck".
func gesture(act: String) -> void:
	if state == "tutorial" and _waiting:
		if act != _need and not (_need in ["left", "right"] and act in ["left", "right"] and _opens(act)):
			Motion.pulse(_tut_panel)
			return
		_waiting = false
		_lesson_done()
	elif state not in ["play", "tutorial"]:
		return
	_acts.append(act)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo() or _loading or confirming:
		return
	var key := (event as InputEventKey).keycode
	var acts := {KEY_LEFT: "left", KEY_RIGHT: "right", KEY_UP: "jump", KEY_DOWN: "duck", KEY_SPACE: "jump",
			KEY_A: "left", KEY_D: "right", KEY_W: "jump", KEY_S: "duck"}
	if acts.has(key):
		if state == "banner":
			_banner_left = minf(_banner_left, 0.12)
		gesture(str(acts[key]))
		get_viewport().set_input_as_handled()
	elif key == KEY_ESCAPE:
		_ask_exit()


# --- Aula ------------------------------------------------------------------------------------------------------------

## O obstáculo que vem na pista `lane` (o mais perto à frente), ou vazio.
func _ahead(lane: int) -> Dictionary:
	var best := {}
	for thing: Dictionary in run.things:
		var gap: float = run.thing_d(thing) - run.dist
		if int(thing.lane) == lane and gap > 0.0 and (best.is_empty() or gap < float(best.gap)):
			best = {"thing": thing, "gap": gap}
	return best


## Trocar para aquele lado sai da frente do obstáculo?
func _opens(act: String) -> bool:
	var way := 1 if act == "right" else -1
	var here := _ahead(run.lane)
	var lane := run.lane + way
	while absi(lane) <= 1:   # da ponta, a saída pode estar a duas pistas: dois deslizes
		var there := _ahead(lane)
		if here.is_empty() or there.is_empty() or float(there.gap) > float(here.gap) + 120.0:
			return true
		lane += way
	return false


## Uma coisa por vez: a frase chega antes, a mãozinha mostra o gesto e o mundo espera quem ainda não fez.
func _tutorial_tick(delta: float) -> void:
	if run.done:
		_lesson_done()
		_tut_end += delta
		if _tut_end >= 0.5:
			GameState.see_yard_run_tutorial()
			round_data["tutorial"] = false
			_drop_fingers()
			_start_match(false)
		return
	if run.phase != "run" or not _acts.is_empty():   # o gesto feito entra no próximo passo: o mundo volta a andar
		_waiting = false
		_lesson_done()
		return
	var next := _ahead(run.lane)
	var need := ""
	var gap := 0.0
	if not next.is_empty():
		gap = float(next.gap) / run.speed()
		var kind := str(next.thing.kind)
		if kind in YardRun.JUMPS:
			need = "jump"
		elif kind in YardRun.DUCKS:
			need = "duck"
		elif _opens("right"):
			need = "right"
		elif _opens("left"):
			need = "left"
		if gap > (LESSON_SOON if need in ["jump", "duck"] else LESSON_AHEAD) or need == "jump" and not run.grounded and gap < 0.5 or need == "duck" and run.duck > 0.0:
			need = ""
	if need != _need:
		_lesson_done()
		_need = need
		if need != "":
			_hand_time = 0.0
			_tut_label.text = str(LESSON[need])
			_tut_panel.show()
			_tut_panel.reset_size()
			_place_sign(_tut_panel, 62.0)
			_tut_panel.pivot_offset = _tut_panel.size * 0.5
			if not Motion.reduced and not manual:
				Motion.pulse(_tut_panel)
	var stop := LESSON_STOP if need in ["left", "right"] else LESSON_STOP - 0.14
	_waiting = need != "" and gap <= stop
	if _waiting and robot.is_valid():
		gesture(need)
	_hand_time += delta
	_draw_hand()


func _lesson_done() -> void:
	_need = ""
	_tut_panel.hide()
	_tut_hand.hide()


## A mãozinha desliza ao lado do Tiro, no sentido do gesto.
func _draw_hand() -> void:
	_tut_hand.visible = _need != ""
	if _need == "":
		return
	var way: Vector2 = {"left": Vector2.LEFT, "right": Vector2.RIGHT, "jump": Vector2.UP, "duck": Vector2.DOWN}[_need]
	var p := fposmod(_hand_time, 1.15) / 1.15
	var slide := smoothstep(0.18, 0.62, p)
	if Motion.reduced:
		slide = 1.0
		p = 0.5
	var hand := 64.0 * minf(_px, 1.25)
	_tut_hand.size = Vector2(hand, hand)
	_tut_hand.pivot_offset = _tut_hand.size * 0.5
	_tut_hand.modulate.a = clampf(p * 8.0, 0.0, 1.0) * clampf((1.0 - p) * 5.0, 0.0, 1.0)
	_tut_hand.position = Vector2(size.x * 0.5, size.y * 0.56) + way * (slide - 0.5) * 120.0 * _px - _tut_hand.size * 0.5


# --- Sair e fim ------------------------------------------------------------------------------------------------------

func _ask_exit() -> void:
	if state == "done" or confirming:
		return
	confirming = true
	_drop_fingers()
	_confirm = Control.new()
	_confirm.name = "RunConfirm"
	_confirm.z_index = HUD_Z + 50
	_confirm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_confirm)
	FrameCard.dim(_confirm).color = YardGoal.VEIL
	var card := PanelContainer.new()
	card.name = "ConfirmCard"
	card.add_theme_stylebox_override("panel", _cream_box(22, 16.0, 14.0))
	card.custom_minimum_size.x = minf(size.x - 32.0, 320.0)
	_confirm.add_child(card)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	card.add_child(body)
	var title := _text("ConfirmTitle", 20)
	title.text = "Parar de brincar?"
	body.add_child(title)
	var note := _text("ConfirmText", 16)
	note.text = "Esta partida não vai contar."
	body.add_child(note)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	body.add_child(row)
	row.add_child(FrameCard.button("Continuar", "green", 128.0, "ConfirmKeep", _keep_playing))
	row.add_child(FrameCard.button("Parar", "yellow", 110.0, "ConfirmEnd", _close))
	card.reset_size()
	card.position = ((size - card.size) * 0.5).round()


func _keep_playing() -> void:
	confirming = false
	_drop_fingers()
	if is_instance_valid(_confirm):
		_confirm.queue_free()
	_confirm = null


func _show_end() -> void:
	state = "done"
	var outcome := GameState.yard_run_finish(int(round_data.id), run.report(), run)
	if outcome.is_empty():
		_close()
		return
	result = outcome
	_card_open = false
	_exit.hide()
	_message.hide()
	_message_left = 0.0


## No quadro seguinte ao do prêmio (que grava e atualiza o jogo): o cartão não divide o quadro com o save.
func _open_card() -> void:
	_card_open = true
	(load(END_UI) as GDScript).call("open_end", self, result, _play_again, _close)


func _flush_hints() -> void:
	if not _hints_seen.is_empty():
		GameState.mark_seen(_hints_seen)
		_hints_seen.clear()


func _play_again() -> void:
	var next := GameState.start_yard_round("run")
	if next.has("error"):
		Events.toast_requested.emit(str(next.error))
		_close()
		return
	round_data = next
	result = {}
	_exit.show()
	_start_match(bool(round_data.get("tutorial", false)))


func _release_host() -> void:
	# Saiu no meio da carga: nada mais roda, e o mundo que ainda não entrou na árvore é solto.
	_loading = false
	_jobs.clear()
	run = null if state == "loading" else run
	if is_instance_valid(_spare):
		_spare.free()
	_spare = null
	_flush_hints()
	if is_instance_valid(_main) and _main.has_method("set_tabs_hidden"):
		_main.call("set_tabs_hidden", "yard_run", false)
	_pause_screens(false)
	super._release_host()


## O jogo cobre a tela toda: as telas de trás não desenham nem animam.
func _pause_screens(on: bool) -> void:
	var screens := _main.get_node_or_null("Layout/Screens") as Control if is_instance_valid(_main) else null
	if screens == null:
		return
	screens.visible = not on
	screens.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


## Lições da semana: a Corrida tem a própria aula, então o balão da casca não aparece por cima.
func tutorial_rect() -> Rect2:
	return Rect2()


## Os poderes ligados, um embaixo do outro na beirada: o desenho e um anel que esvazia com o tempo (a bolha não tem tempo).
class RunPowers extends Control:
	const LIST := ["turbo", "magnet", "double", "fly", "bubble"]
	const RING := {"turbo": Color("ff8a3c"), "magnet": Color("f0574b"), "double": Color("f2b61f"), "fly": Color("57b6e8"), "bubble": Color("a98cf0")}
	const SIDE := 40.0
	var px := 1.0
	var _now: Array = []      # [nome, parte que falta, segundos que faltam]
	var _full: Dictionary = {}
	var _pics: Dictionary = {}

	func sync(run: YardRun.Run, off: bool) -> void:
		var now: Array = []
		for id: String in LIST:
			var left := (1.0 if run.bubble else 0.0) if id == "bubble" else float(run.get(id))
			if off or left <= 0.0 or (id == "fly" and run.spring > 0.0):
				_full.erase(id)
				continue
			_full[id] = maxf(left, float(_full.get(id, 0.0)))
			now.append([id, left / float(_full[id]), 9.0 if id == "bubble" else left])
		if now.is_empty() and _now.is_empty():
			return
		_now = now
		queue_redraw()

	func _draw() -> void:
		for i in _now.size():
			var id := str(_now[i][0])
			if not _pics.has(id):
				_pics[id] = load(str((preload("res://scripts/ui/yard_run_stage.gd").EXTRA["balloons" if id == "fly" else id] as Array)[0])) as Texture2D
			var pic: Texture2D = _pics[id]
			var mid := Vector2(SIDE * 0.5, (SIDE + 8.0) * i + SIDE * 0.5) * px
			var left := float(_now[i][2])
			var shown := 1.0 if left > 1.2 else 0.45 + 0.55 * absf(sin(left * 9.0))   # pisca quando vai acabar
			draw_circle(mid, SIDE * 0.5 * px, Color("fff6df"), true, -1.0, true)
			draw_arc(mid, SIDE * 0.5 * px, 0.0, TAU, 40, Color("d9c39a"), 4.0 * px, true)
			draw_arc(mid, SIDE * 0.5 * px, -PI * 0.5, -PI * 0.5 + TAU * float(_now[i][1]), 40, Color(RING[id] as Color, shown), 4.0 * px, true)
			var size := pic.get_size()
			size *= 27.0 * px / maxf(size.x, size.y)
			draw_texture_rect(pic, Rect2(mid - size * 0.5, size), false)
