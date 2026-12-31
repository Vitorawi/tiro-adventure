class_name YardRainGame
extends YardPlay
## Chuva de petiscos "A torre do Tiro" (docs/plans/chuva): tela cheia, sem abas nem HUD. A regra é a do motor `YardRain`
## (a tela só diz para onde o Tiro deve ir); o mundo é desenhado por `yard_rain_stage.gd` com interpolação entre os passos
## de 1/60. Controle: arrasto RELATIVO em qualquer lugar (o dedo nunca precisa tocar no Tiro). Estende `YardPlay` para a
## casca tratar as brincadeiras do mesmo jeito (aba, Esc, voltar, avisos). A rodada é do `GameState`:
## `start_yard_round("catch")` -> `yard_rain_finish` (ou `cancel_yard_round`). A primeira vez roda antes a aula do motor.

const STAGE := "res://scripts/ui/yard_rain_stage.gd"   # compilado num quadro da carga, não no toque
const STAGE_A := 360.0 / 440.0   # o mesmo `A` do mundo
const END_UI := "res://scripts/ui/yard_rain_ui.gd"
const HUD_DIR := "res://assets/sprites/ui/leash/hud/"
const RAIN_DIR := "res://assets/sprites/ui/yard/rain/"
const STAR := "res://assets/sprites/ui/yard/ball/star.png"
const CLOCK := "res://assets/sprites/ui/home/station_clock.png"
const HAND_TEX := "res://assets/sprites/ui/cook_together/hand.png"
const CREAM := Color("fff3d6")
const CREAM_EDGE := Color("8a5a2c")
const HUD_Z := 2000
const PILL_H := 40.0
const BANNER_TIME := 1.5
const END_WAIT := 1.5
const HINT_TIME := 1.2
const KEY_SPEED := 620.0
const MOUSE_ID := -2
const LOAD_BUDGET_MS := 18.0   # trabalho de carga por quadro
const SKY := Color("6abefd")
const GRASS := Color("a9d94a")
const LESSON := {"walk": "Arraste aqui embaixo!", "catch": "Pegue!", "deliver": "Leve ao pote!", "go": "Agora é com você!"}
const HINTS := {"pinecone": "Desvie da pinha!", "boot": "Saia da coluna da bota!", "bee": "Abelha! Passe pela curva.",
		"thief": "A gralha rouba! Entregue antes.", "wind": "Ventania!", "umbrella": "Guarda-chuva protege!", "magnet": "O ímã puxa os petiscos!"}

## Testes e capturas: não anda sozinho; chame `advance(segundos)`.
var manual := false
## Testes, capturas e medida: quando válida, decide o alvo a cada passo no lugar do dedo.
var robot: Callable

var run: YardRain.Run
## "banner", "tutorial", "play", "ending", "done".
var state := "banner"
var confirming := false
## Para onde o Tiro deve ir (u). Só o arrasto, o teclado e o robô mexem nele.
var target := 0.0

var _world: Node2D
var _hud: Control
var _plates_node: Control
var _finger_node: Control
var _plates: Array[Rect2] = []
var _clock_label: Label
var _clock_icon: TextureRect
var _score_label: Label
var _score_icon: TextureRect
var _medals: Array[TextureRect] = []
var _medal_fill: Control
var _medal_art: TextureRect
var _goal: YardGoal.Plate          # só nas fases com objetivo
var _goal_level := 0
var _exit: Button
var _wish_plate: WishPlate
var _wish_rect := Rect2()
var _message: Label
var _message_left := 0.0
var _banner: PanelContainer
var _banner_left := 0.0
var _confirm: Control
var _tut_panel: PanelContainer
var _tut_label: Label
var _tut_hand: TextureRect
var _tut_step := ""
var _tut_end := 0.0
var _touched := false
var _extra := 0.0
var _px := 1.0
var _acc := 0.0
var _freeze := 0.0
var _shake := 0.0
var _ending_left := 0.0
var _shown_score := 0.0
var _score_bump := 0.0
var _pending := 0            # pontos da entrega ainda voando até o placar
var _pending_left := 0.0
var _wish_bump := 0.0
var _hud_clock := -1
var _card_open := false
var _loading := false
var _jobs: Array[Dictionary] = []   # {run: Callable, alone: bool} — `alone`: o resto fica para o quadro seguinte
var _spare: Node2D                  # o mundo que está carregando, ainda fora da árvore
var _cover: Control
var _hud_wish := "-"
var _hud_fill := -1.0
var _hud_paws := -1
var _hint_queue: Array[String] = []
var _start_panel: YardStart    # a escolha do cestinho antes da primeira partida
var _lift := 0.0               # quanto o campo sobe enquanto ela está aberta
var _asked := false
var _hints_seen: Array[String] = []   # gravadas só no fim ou na saída

# Dedo.
var _fingers: Dictionary = {}    # índice -> última posição
var _finger_id := -1
var _finger_at := Vector2.ZERO
var _finger_alpha := 0.0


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
			host.call("set_tabs_hidden", "yard_rain", true)
		_pause_screens(true)
	resized.connect(_on_resized)
	_begin_loading()
	set_process(not manual)
	set_process_input(true)
	set_process_unhandled_key_input(true)
	_clear_notice.call_deferred()


# --- Carga -----------------------------------------------------------------------------------------------------------

## A tela abre no primeiro quadro com o céu, a grama e o cestinho; o resto entra em partes, um pouco por quadro, e a
## partida (faixa "Nível N" e relógio) só começa quando tudo está pronto.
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
		_spare.call("load_art")
		for name: String in _spare.call("art_names"):
			# As imagens grandes vão sozinhas num quadro.
			_job(func() -> void: _spare.call("tex", name), name.begins_with("field"))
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
		_job(_queue_warm))


func _job(run_it: Callable, alone: bool = false) -> void:
	_jobs.append({"run": run_it, "alone": alone})


func _queue_warm() -> void:
	for step: Callable in _world.call("warm_steps"):
		_job(step, true)
	_job(_finish_loading)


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
	_cover.name = "RainLoading"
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
	var basket := _picture(_cover, "LoadingBasket", load(RAIN_DIR + "basket_%s.png" % GameState.rain_skin()) as Texture2D)
	var side := box.x * 0.3
	basket.size = Vector2(side, side)
	basket.position = (box - basket.size) * 0.5
	basket.pivot_offset = basket.size * 0.5
	if not Motion.reduced:
		basket.modulate.a = 0.0
		basket.create_tween().tween_property(basket, "modulate:a", 1.0, 0.15)
		var rock := basket.create_tween().set_loops()
		rock.tween_property(basket, "rotation", 0.22, 0.35).set_trans(Tween.TRANS_SINE)
		rock.tween_property(basket, "rotation", -0.22, 0.35).set_trans(Tween.TRANS_SINE)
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
	var plan: Dictionary = YardRain.tutorial_plan() if tutorial else GameState.yard_rain_plan(int(round_data.id))
	if plan.is_empty():
		_close()
		return false
	run = YardRain.new_run(plan)
	target = 0.0
	_fingers.clear()
	_finger_id = -1
	_finger_alpha = 0.0
	_acc = 0.0
	_freeze = 0.0
	_shake = 0.0
	_ending_left = 0.0
	_shown_score = 0.0
	_score_bump = 0.0
	_pending = 0
	_wish_bump = 0.0
	_hud_clock = -1
	_hud_wish = "-"
	_hud_fill = -1.0
	_hud_paws = -1
	_tut_step = ""
	_tut_end = 0.0
	_touched = false
	_hint_queue.clear()
	_message.hide()
	_message_left = 0.0
	if not _loading:
		state = "tutorial" if tutorial else "banner"
	return true


## Com o mundo montado: placar no lugar, faixa do nível (ou a aula) e o relógio liberado.
func _enter() -> void:
	var tutorial := bool(round_data.get("tutorial", false))
	state = "tutorial" if tutorial else "banner"
	_asked = _asked or tutorial   # quem veio da aula segue direto
	_layout()
	_tut_panel.visible = tutorial
	_tut_hand.hide()
	_banner.hide()
	if not tutorial:
		if _asked or manual:
			_show_banner()
		else:
			open_start()
	_refresh_hud()


## A escolha do cestinho: o campo espera parado, com o Tiro à vista acima da caixa.
func open_start() -> void:
	_asked = true
	state = "ready"
	_banner.hide()
	YardStart.quiet(_hud, _exit, true)
	_start_panel = YardStart.make("catch", run.level)
	_start_panel.z_index = HUD_Z + 5
	add_child(_start_panel)
	_start_panel.picked.connect(func(id: String) -> void: _world.call("set_skin", id))
	_start_panel.play.connect(_leave_start)
	_lift = _start_panel.lift_for(float(_world.call("ground_px")) * _px, size.y)


func _leave_start() -> void:
	_start_panel = null
	if Motion.reduced or manual:
		_lift = 0.0
		_after_start()
		return
	var tween := create_tween()
	tween.tween_property(self, "_lift", 0.0, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(_after_start)


## Direto para a partida, sem a escolha (testes e capturas).
func skip_start() -> void:
	if _start_panel == null:
		return
	_start_panel.leave()
	_start_panel = null
	_lift = 0.0
	_after_start()


## O campo voltou ao lugar: placar e o aviso do nível.
func _after_start() -> void:
	if state != "ready":
		return
	YardStart.quiet(_hud, _exit, false)
	state = "banner"
	_show_banner()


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
	_world = _spare if _spare != null else (load(STAGE) as GDScript).new()
	_spare = null
	_world.name = "RainStage"
	_world.z_index = 30
	_world.scale = Vector2.ONE * _px
	add_child(_world)
	move_child(_world, 0)
	_world.set("reduced", Motion.reduced)
	_world.call("setup", run, _extra, GameState.rain_skin())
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


func _layer(node_name: String, painter: Callable) -> Control:
	var node := Control.new()
	node.name = node_name
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.draw.connect(painter)
	_hud.add_child(node)
	return node


func _build_hud() -> void:
	_hud = Control.new()
	_hud.name = "RainHud"
	_hud.z_index = HUD_Z
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_hud)
	_finger_node = _layer("RainFinger", _draw_finger)
	_plates_node = _layer("RainPlates", _draw_plates)
	_clock_icon = _picture(_hud, "ClockIcon", load(CLOCK) as Texture2D)
	_clock_label = _text("RainClock", 20)
	_hud.add_child(_clock_label)
	_score_icon = _picture(_hud, "ScoreIcon", load(STAR) as Texture2D)
	_score_label = _text("RainScore", 20)
	_hud.add_child(_score_label)
	for i in 3:
		_medals.append(_picture(_hud, "Paw_%d" % i, YardGoal.star(false)))
	_medal_fill = Control.new()
	_medal_fill.name = "MedalFill"
	_medal_fill.clip_contents = true
	_medal_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_medal_fill)
	_medal_art = _picture(_medal_fill, "Gold", YardGoal.star(true))
	_exit = BagUi.plain_button(_ask_exit)
	_exit.name = "YardExit"
	var art := _picture(_exit, "Art", _hud_tex("close"))
	art.position = Vector2(2, 2)
	art.size = Vector2(44, 44)
	_hud.add_child(_exit)
	_wish_plate = WishPlate.new()
	_wish_plate.name = "WishPlate"
	_wish_plate.hide()
	_hud.add_child(_wish_plate)
	_message = _text("RainMessage", 18)
	_message.add_theme_stylebox_override("normal", _cream_box(18, 14.0, 4.0))
	_message.hide()
	_hud.add_child(_message)
	_banner = PanelContainer.new()
	_banner.name = "RainBanner"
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
	_tut_panel.name = "RainTutorial"
	_tut_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tut_panel.add_theme_stylebox_override("panel", _cream_box(22, 18.0, 10.0))
	_tut_label = _text("TutorialText", 22)
	_tut_panel.add_child(_tut_label)
	_tut_panel.hide()
	_hud.add_child(_tut_panel)
	_tut_hand = _picture(_hud, "TutorialHand", load(HAND_TEX) as Texture2D)
	_tut_hand.hide()


func _draw_plates() -> void:
	if state == "tutorial":
		return
	for plate: Rect2 in ([_plates[0], _plates[1], _wish_rect] if _goal == null else [_plates[0], _wish_rect]) if _plates.size() == 2 else []:
		if plate.size.x > 0.0:
			var box := _cream_box(int(plate.size.y * 0.5), 0.0, 0.0)
			box.set_border_width_all(3)
			_plates_node.draw_style_box(box, plate)


## Marca discreta sob o dedo: um círculo claro com duas setinhas. Some ao soltar.
func _draw_finger() -> void:
	if _finger_alpha <= 0.01:
		return
	var k := minf(_px, 1.25)
	var at := _finger_at
	_finger_node.draw_circle(at, 34.0 * k, Color(1, 1, 1, 0.22 * _finger_alpha), true, -1.0, true)
	_finger_node.draw_arc(at, 34.0 * k, 0.0, TAU, 48, Color(1, 1, 1, 0.65 * _finger_alpha), 2.0 * k, true)
	for side in [-1.0, 1.0]:
		var tip := at + Vector2(side * 23.0, 0) * k
		_finger_node.draw_polyline(PackedVector2Array([tip + Vector2(-side * 8.0, -9.0) * k, tip, tip + Vector2(-side * 8.0, 9.0) * k]),
				Color(1, 1, 1, 0.9 * _finger_alpha), 4.0 * k, true)


## Uma linha só: relógio, pedido, pontos (com as medalhinhas embaixo) e o X.
func _layout() -> void:
	if _hud == null or run == null:
		return
	var k := minf(_px, 1.25)
	var top := Hud.ROW1_TOP
	var h := PILL_H * k
	var side := 8.0 * k
	_exit.custom_minimum_size = Vector2(48, 48)
	_exit.size = _exit.custom_minimum_size
	_exit.position = Vector2(size.x - side - 46.0, top + h * 0.5 - 24.0)
	var widths := [82.0 * k, 96.0 * k, 90.0 * k]
	var gap := 6.0 * k
	var total: float = widths[0] + widths[1] + widths[2] + gap * 2.0
	var x := side + maxf(0.0, _exit.position.x - side - 2.0 - side - total) * 0.5
	var clock := Rect2(x, top, widths[0], h)
	var wish := Rect2(clock.end.x + gap, top, widths[1], h)
	var score := Rect2(wish.end.x + gap, top, widths[2], h)
	_plates = [clock, score]
	if _goal != null:
		_goal.place(Rect2(wish.position, Vector2(score.end.x - wish.position.x, h)), k)
		# Na fase dos pedidos, o que ele quer agora fica logo embaixo do objetivo.
		wish = Rect2(_goal.position.x + (_goal.size.x - wish.size.x) * 0.5, top + h + 5.0 * k, wish.size.x, h)
	var icon := 28.0 * k
	_clock_icon.position = clock.position + Vector2(6.0 * k, (h - icon) * 0.5)
	_clock_icon.size = Vector2(icon, icon)
	_clock_label.position = clock.position + Vector2(34.0 * k, 0)
	_clock_label.size = Vector2(clock.size.x - 38.0 * k, h)
	_score_icon.position = score.position + Vector2(5.0 * k, (h - icon) * 0.5)
	_score_icon.size = Vector2(icon, icon)
	_score_label.position = score.position + Vector2(32.0 * k, 0)
	_score_label.size = Vector2(score.size.x - 37.0 * k, h)
	for label: Label in [_clock_label, _score_label]:
		label.theme = HomeUi.theme(int(19.0 * k))
	_wish_plate.position = wish.position
	_wish_plate.size = wish.size
	_wish_plate.pivot_offset = wish.size * 0.5
	var medal := 22.0 * k
	for i in 3:
		_medals[i].position = Vector2(score.get_center().x - medal * 1.5 - 3.0 * k + (medal + 3.0 * k) * i, score.end.y + 3.0 * k)
		_medals[i].size = Vector2(medal, medal)
		_medals[i].pivot_offset = _medals[i].size * 0.5
	_medal_art.size = Vector2(medal, medal)
	_hud_fill = -1.0
	_hud_wish = "-"
	_tut_step = ""
	_refresh_hud()


func _show_banner() -> void:
	if _goal != null:
		YardGoal.fill_banner(_banner, "catch", run.level)
	else:
		(_banner.find_child("BannerLevel", true, false) as Label).text = "Nível %d" % run.level
		(_banner.find_child("BannerNews", true, false) as Label).text = str(YardRain.level_cfg(run.level).text)
	_banner.modulate.a = 1.0
	_banner.show()
	_banner.reset_size()
	_place_sign(_banner, 62.0 if _goal == null else 30.0)
	_banner.pivot_offset = _banner.size * 0.5
	_banner_left = BANNER_TIME if _goal == null else YardGoal.intro_time("catch", run.level)
	if not Motion.reduced and not manual:
		_banner.scale = Vector2(0.7, 0.7)
		_banner.create_tween().tween_property(_banner, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Frase no meio do céu, em px360 (mora no mundo).
func _place_sign(sign: Control, below: float) -> void:
	sign.position = Vector2(roundf((360.0 - sign.size.x) * 0.5), float(_world.call("release_px")) + below)


func _screen_y(world_px: float) -> float:
	return world_px * _px


## Frase curta, fora do caminho (no alto do céu, abaixo do galho).
func say(text: String, seconds: float = 1.3) -> void:
	_message.text = text
	_message.reset_size()
	_place_sign(_message, 136.0)
	_message.position.y = float(_world.call("clear_sign_y", _message.position.y, _message.size))
	_message.modulate.a = 1.0
	_message.show()
	_message_left = seconds


func _queue_hint(key: String) -> void:
	var mark := "yard_rain_hint:" + key
	if state != "play" or not HINTS.has(key) or _hint_queue.has(key) or _hints_seen.has(mark) or GameState.progress.seen.has(mark):
		return
	_hint_queue.append(key)


func _step_hints() -> void:
	if _hint_queue.is_empty() or _message_left > 0.0:
		return
	var key: String = _hint_queue.pop_front()
	_hints_seen.append("yard_rain_hint:" + key)
	say(str(HINTS[key]), HINT_TIME)


## Troca a placa quando a partida é de outra fase.
func _sync_goal() -> void:
	if _goal_level == run.level:
		return
	_goal_level = run.level
	if _goal != null:
		_goal.queue_free()
		_goal = null
	var goal := YardRain.goal(run.level)
	if not goal.is_empty():
		_goal = YardGoal.Plate.new("catch", goal)
		_hud.add_child(_goal)
	_layout()


func _refresh_hud() -> void:
	if run == null:
		return
	_sync_goal()
	var tutorial := state == "tutorial"
	for node: CanvasItem in [_clock_icon, _clock_label, _score_icon, _score_label, _medals[0], _medals[1], _medals[2]]:
		node.visible = not tutorial
	var seconds := ceili(run.time_left())
	if seconds != _hud_clock:
		_hud_clock = seconds
		_clock_label.text = "0:%02d" % seconds
	if _goal != null:
		_goal.visible = not tutorial
		for node: CanvasItem in [_score_icon, _score_label, _medal_fill, _medals[0], _medals[1], _medals[2]]:
			node.hide()
		_refresh_wish()
		return
	var lit := YardRain.paws_for(run.level, roundi(_shown_score))
	if lit != _hud_paws:
		for i in 3:
			_medals[i].texture = YardGoal.star(i < lit)
			if _hud_paws >= 0 and i >= _hud_paws and i < lit and not manual:
				Motion.pulse(_medals[i])
				Haptics.success()
		_hud_paws = lit
		_hud_fill = -1.0
	_medal_fill.visible = lit < 3 and not tutorial
	if lit < 3:
		var cuts: Array = YardRain.level_cfg(run.level).paws
		var low := 0.0 if lit == 1 else float(cuts[0])
		var high := float(cuts[lit - 1])
		var side := _medals[lit].size.x
		var fill := roundf(clampf((_shown_score - low) / maxf(1.0, high - low), 0.0, 1.0) * side)
		if fill != _hud_fill:
			_hud_fill = fill
			_medal_fill.position = _medals[lit].position + Vector2(0, side - fill)
			_medal_fill.size = Vector2(side, fill)
			_medal_art.position = Vector2(0, fill - side)
			_plates_node.queue_redraw()
	_refresh_wish()


func _refresh_wish() -> void:
	var wish := run.wish
	var key := "" if wish.is_empty() or state == "tutorial" else "%s %d %s" % [str(wish.kind), int(wish.have), str(wish.done)]
	if key == _hud_wish:
		return
	_hud_wish = key
	_wish_plate.visible = key != ""
	_wish_rect = Rect2()
	if key != "":
		_wish_plate.setup(load(RAIN_DIR + "treat_%s.png" % str(wish.kind)) as Texture2D, int(wish.have), int(wish.need), bool(wish.done))
		_wish_rect = Rect2(_wish_plate.position, _wish_plate.size)
	_plates_node.queue_redraw()


# --- Jogo ------------------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	var perf := PerfRecorder.begin()
	_tick(minf(delta, 0.1))
	PerfRecorder.end("yard.process", perf)


## Testes e capturas: avança o tempo em passos de 1/60 (com `manual`).
func advance(seconds: float) -> void:
	finish_load()
	for i in roundi(seconds / YardRain.STEP):
		_tick(YardRain.STEP)


func _tick(delta: float) -> void:
	if _loading:
		_load_step()
		return
	if run == null or confirming:
		return
	_time += delta
	_finger_alpha = move_toward(_finger_alpha, 1.0 if _finger_id != -1 else 0.0, delta * 9.0)
	_finger_node.queue_redraw()
	if _message_left > 0.0:
		_message_left -= delta
		_message.modulate.a = clampf(_message_left * 4.0, 0.0, 1.0)
		var want := float(_world.call("clear_sign_y", float(_world.call("release_px")) + 136.0, _message.size))
		if want > _message.position.y:
			_message.position.y = minf(want, _message.position.y + 400.0 * delta)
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
	if state in ["play", "tutorial"]:
		_step_keys(delta)
		_step_run(delta)
		if not manual:
			alpha = clampf(_acc / YardRain.STEP, 0.0, 1.0)
	if state == "tutorial":
		_tutorial_tick(delta)
	_step_shake(delta)
	_world.call("render", alpha, delta)
	_step_score(delta)
	_refresh_hud()
	if _wish_bump > 0.0:
		_wish_bump = maxf(0.0, _wish_bump - delta)
		_wish_plate.scale = Vector2.ONE * (1.0 + 0.22 * sin(_wish_bump / 0.4 * PI))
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
	while _acc >= YardRain.STEP - 0.00001:
		_acc -= YardRain.STEP
		if run.done:
			break
		if robot.is_valid():
			target = float(robot.call(run))
		_world.call("snapshot")
		run.step(target)
		_handle(run.take_events())
		if _freeze > 0.0:
			_acc = 0.0
			break
	_acc = maxf(_acc, 0.0)
	for thrower: Dictionary in run.throwers:
		if str(thrower.held) == "pinecone":
			_queue_hint("pinecone")
	if run.done and state == "play":
		state = "ending"
		_ending_left = END_WAIT
		_drop_fingers()
		_world.call("happy")
		_world.call("confetti", 50)
		say("Muito bem!", 1.6)


func _step_keys(delta: float) -> void:
	var axis := Input.get_axis("ui_left", "ui_right")
	if axis != 0.0:
		_touched = true
		var limit := float(run.d.move.limit)
		target = clampf(target + axis * KEY_SPEED * delta, -limit, limit)


func _step_shake(delta: float) -> void:
	if _shake <= 0.0:
		_world.position = Vector2(0.0, -_lift)
		return
	_shake = maxf(0.0, _shake - delta)
	_world.position = Vector2(sin(_time * 72.0) * 16.0, cos(_time * 57.0) * 8.0) * _shake * _px


func _step_score(delta: float) -> void:
	if _goal != null:
		_goal.step(run.value(), delta, manual or Motion.reduced)
	if _pending > 0:
		_pending_left -= delta
		if _pending_left <= 0.0:
			_pending = 0
			_score_bump = 0.0 if Motion.reduced else 0.3
	var goal := float(run.score - _pending)
	_shown_score = goal if Motion.reduced or manual or goal < _shown_score \
			else move_toward(_shown_score, goal, maxf(120.0, (goal - _shown_score) * 8.0) * delta)
	_score_label.text = str(roundi(_shown_score))
	_score_bump = maxf(0.0, _score_bump - delta)
	_score_label.pivot_offset = _score_label.size * 0.5
	_score_label.scale = Vector2.ONE * (1.0 + 0.3 * sin(_score_bump / 0.3 * PI))


func _handle(events: Array[Dictionary]) -> void:
	for event: Dictionary in events:
		_world.call("on_event", event)
		match str(event.type):
			"star_up":
				if _goal != null:
					say(["", "1 estrela!", "2 estrelas!", "3 estrelas!"][int(event.stars)])
					Haptics.big()
					_world.call("confetti", [0, 14, 26, 60][int(event.stars)])
			"throw":
				if str(event.kind) in ["umbrella", "magnet"]:
					_queue_hint(str(event.kind))
			"warn":
				_queue_hint(str(event.what))
			"land_on_tower":
				Haptics.tap()
			"full":
				Haptics.success()
			"topple":
				Haptics.error()
				if not Motion.reduced:
					_freeze = 0.05
					_shake = 0.3
			"stun":
				Haptics.error()
				_shake = 0.0 if Motion.reduced else 0.18
			"block", "steal":
				Haptics.error()
			"power":
				Haptics.success()
			"deliver_item":
				Haptics.tap()
			"deliver_end":
				_pending += int(event.points)
				_pending_left = 1.1
				_world.set("score_point", (_score_label.position + _score_label.size * 0.5 if _goal == null else _goal.position + _goal.size * Vector2(0.27, 0.5)) / _px if state != "tutorial" else Vector2.INF)
			"wish_progress":
				_wish_bump = 0.4
			"wish_done":
				_wish_bump = 0.4
				say("Pedido pronto!" if _goal != null else "Pedido pronto! +%d" % int(event.points), 1.5)
				Haptics.big()
			"gold_rain":
				say("Chuva dourada!", 1.4)
				_world.call("confetti", 30)
			"party":
				say("Festa!", 1.4)
				Haptics.big()


# --- Entrada ---------------------------------------------------------------------------------------------------------

## Arrasto relativo: encostar não move nada; `dx` do dedo × `move.gain` = px do Tiro. O excesso na beirada é jogado fora
## (o alvo é preso ali a cada movimento), então voltar responde na hora. Um dedo manda; se ele sai, o outro assume sem salto.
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
	if run == null or confirming or state in ["loading", "ready", "ending", "done"]:
		return
	if _exit.visible and Rect2(_exit.position, _exit.size).has_point(point):
		return
	_fingers[index] = point
	if _finger_id == -1:
		_finger_id = index
		_finger_at = point
		_touched = true
		if state == "banner":
			_banner.hide()
			state = "play"


func _finger_move(index: int, point: Vector2) -> void:
	if not _fingers.has(index):
		return
	var last: Vector2 = _fingers[index]
	_fingers[index] = point
	if index != _finger_id or confirming or run == null or not state in ["play", "tutorial", "banner"]:
		return
	_finger_at = point
	var limit := float(run.d.move.limit)
	var px_per_u: float = float(STAGE_A) * _px
	target = clampf(target + (point.x - last.x) * float(run.d.move.gain) / px_per_u, -limit, limit)


func _finger_up(index: int) -> void:
	_fingers.erase(index)
	if index != _finger_id:
		return
	_finger_id = -1
	# Solta: para onde está.
	if run != null and state in ["play", "tutorial"]:
		target = run.x
	if not _fingers.is_empty():
		_finger_id = int(_fingers.keys()[0])
		_finger_at = _fingers[_finger_id]


func _drop_fingers() -> void:
	_fingers.clear()
	_finger_id = -1


# --- Aula ------------------------------------------------------------------------------------------------------------

func _tutorial_tick(delta: float) -> void:
	var step := str(run.lesson.get("step", "done"))
	if LESSON.has(step) and step != _tut_step:
		_tut_step = step
		_tut_label.text = str(LESSON[step])
		_tut_panel.show()
		_tut_panel.reset_size()
		_place_sign(_tut_panel, 70.0)
		_tut_panel.pivot_offset = _tut_panel.size * 0.5
		if not Motion.reduced and not manual:
			Motion.pulse(_tut_panel)
	var demo := float(_world.get("demo_x"))
	var hand := 62.0 * minf(_px, 1.25)
	_tut_hand.size = Vector2(hand, hand)
	var grass := _screen_y(float(_world.call("ground_px")) + 34.0)
	_tut_hand.visible = false
	if step == "walk" and not _touched:
		# A mãozinha arrasta na grama e o Tiro vai junto (só o desenho: o motor não conta).
		demo = sin(_time * 2.2) * 90.0
		_tut_hand.visible = true
		_tut_hand.position = Vector2(size.x * 0.5 + demo / float(run.d.move.gain) * STAGE_A * _px - hand * 0.35, grass)
	else:
		demo = move_toward(demo, 0.0, 420.0 * delta)
		if step == "deliver" and _finger_id == -1:
			var side := float(run.pot.side)
			var p := smoothstep(0.0, 1.0, clampf(fposmod(_time, 1.7) / 1.1, 0.0, 1.0))
			_tut_hand.visible = true
			_tut_hand.position = Vector2(size.x * 0.5 + side * (p * 90.0 - 30.0) * _px - hand * 0.35, grass)
	_world.set("demo_x", demo)
	if run.done:
		if _tut_end <= 0.0:
			_tut_end = 0.5
		_tut_end -= delta
		if _tut_end <= 0.0:
			GameState.see_yard_rain_tutorial()
			round_data["tutorial"] = false
			_drop_fingers()
			_start_match(false)


# --- Sair e fim ------------------------------------------------------------------------------------------------------

## Os três lugares do pedido: cada um que chega ao pote enche um com o próprio desenho.
class WishPlate extends Control:
	var _icon: Texture2D
	var _have := 0
	var _need := 3
	var _done := false

	func setup(icon: Texture2D, have: int, need: int, done: bool) -> void:
		_icon = icon
		_have = have
		_need = need
		_done = done
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		set_meta("have", have)
		set_meta("need", need)
		queue_redraw()

	func _draw() -> void:
		if _icon == null:
			return
		var k := size.y / 40.0
		for i in _need:
			var center := Vector2(size.x * 0.5 + (i - (_need - 1) * 0.5) * 29.0 * k, size.y * 0.5)
			var full := i < _have
			draw_circle(center, 13.5 * k, Color("ffd34d") if full else Color("ead9b4"), true, -1.0, true)
			draw_arc(center, 13.5 * k, 0.0, TAU, 36, Color("b07c2c") if full else Color("cfae78"), 1.6 * k, true)
			var icon_size := _icon.get_size()
			var fit := icon_size * (25.0 * k / maxf(icon_size.x, icon_size.y))
			draw_texture_rect(_icon, Rect2(center - fit * 0.5, fit), false, Color.WHITE if full else Color(1, 1, 1, 0.55))
		if _done:
			var at := Vector2(size.x - 6.0 * k, size.y - 4.0 * k)
			draw_circle(at, 9.0 * k, Color("3faa46"), true, -1.0, true)
			draw_texture_rect(UiKit.ctl_icon("check"), Rect2(at - Vector2(6, 6) * k, Vector2(12, 12) * k), false, Color.WHITE)


func _ask_exit() -> void:
	if state == "ready":
		_close()   # nada começou: sai sem perguntar
		return
	if state == "done" or confirming:
		return
	confirming = true
	_drop_fingers()
	_finger_alpha = 0.0
	_finger_node.queue_redraw()
	_confirm = Control.new()
	_confirm.name = "RainConfirm"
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
	if run != null:
		target = run.x
	if is_instance_valid(_confirm):
		_confirm.queue_free()
	_confirm = null


func _show_end() -> void:
	state = "done"
	var outcome := GameState.yard_rain_finish(int(round_data.id), run.report(), run)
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
	var next := GameState.start_yard_round("catch")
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
		_main.call("set_tabs_hidden", "yard_rain", false)
	_pause_screens(false)
	super._release_host()


## O jogo cobre a tela toda: as telas de trás não desenham nem animam.
func _pause_screens(on: bool) -> void:
	var screens := _main.get_node_or_null("Layout/Screens") as Control if is_instance_valid(_main) else null
	if screens == null:
		return
	screens.visible = not on
	screens.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


## Lições da semana: a Chuva tem a própria aula, então o balão da casca não aparece por cima.
func tutorial_rect() -> Rect2:
	return Rect2()
