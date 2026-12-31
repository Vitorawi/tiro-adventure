class_name YardBallGame
extends YardPlay
## Bolinha "Vai buscar!" (docs/plans/bolinha): tela cheia, sem abas nem HUD. A regra é a do motor `YardBall` (a tela só
## manda o puxão e os toques); o mundo é desenhado por `yard_ball_stage.gd` com interpolação entre os passos de 1/60.
## Estende `YardPlay` para a casca tratar as duas do mesmo jeito (aba, Esc, voltar e avisos). A rodada é do `GameState`:
## `start_yard_round/start_duo` -> `yard_ball_finish` (ou `cancel_yard_round`). A primeira vez roda antes a aula.

const StageScript := preload("res://scripts/ui/yard_ball_stage.gd")
const HUD_DIR := "res://assets/sprites/ui/leash/hud/"
const BALL_DIR := "res://assets/sprites/ui/yard/ball/"
const CLOCK := "res://assets/sprites/ui/home/station_clock.png"
const HAND_TEX := "res://assets/sprites/ui/cook_together/hand.png"
const WISH_ICON := {"ducks": "duck", "blocks": "block_star", "bear": "bear", "train": "wagon_pink", "balloon": "balloon_pink"}
const CREAM := Color("fff3d6")
const WISH_NAME := {"ducks": "Patinhos", "blocks": "Bloquinhos", "bear": "Ursinhos", "train": "Vagões", "balloon": "Qualquer balão"}
## Desenhos do grupo na plaquinha (o cacho e a torrinha são montados na própria placa).
const WISH_GROUP := {"ducks": ["duck"], "blocks": ["block_arch", "block_heart", "block_star"], "bear": ["bear"],
		"balloon": ["balloon_blue", "balloon_yellow", "balloon_pink"]}
const GOLD_NEWS := "Dourado vale o dobro!"   # a dica única do primeiro alvo dourado
const WISH_ENTER := 1.2        # segundos do pedido novo grande
var _waiting_ball := false       # puxando antes de a bolinha chegar
const CREAM_EDGE := Color("8a5a2c")
const HUD_Z := 2000
const PILL_H := 40.0
const BANNER_TIME := 1.6
const END_WAIT := 1.4
## Frase da primeira vez de cada perigo (uma por save), com uma parada curta.
const HINTS := {"tramp": "Galinha no trampolim!\nToque nela!", "hen": "A galinha pega a bolinha!",
		"cloth": "Passe pelos vãos do varal!", "wind": "O vento desvia a bolinha!", "cat": "O gatinho rouba! Toque nele!"}
const HINT_TIME := 1.5
const AIM_FROM := 0.45        # o puxão começa abaixo desta fração da tela

## Testes e capturas: não anda sozinho; chame `advance(segundos)`.
var manual := false
## "Toque no Tiro!" em texto só nas duas primeiras vezes; depois basta a mãozinha no balão.
static var _tap_asked := 0

var run: YardBall.Run
## "banner", "tutorial", "play", "ending", "done".
var state := "banner"
var confirming := false

var _world: Node2D
var _hud: Control
var _plates_node: Control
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
var _wish_have := 0
var _gold_told := false
var _wish_enter := 0.0          # o pedido novo fica grande no meio por um instante
var _wish_home := Vector2.ZERO
var _row := -1                  # fileira sob o anel: vibra ao cruzar
var _bonus_balls: Dictionary = {}
var _wish_ref: Dictionary = {}  # o pedido que a placa está mostrando
var _wish_shown: Dictionary = {} # o que já fez a entrada grande
var _wish_fill: Array[String] = []  # o desenho do que encheu cada lugar
var _duo_label: Label
var _duo_rect := Rect2()
var _message: Label
var _message_left := 0.0
var _banner: PanelContainer
var _banner_left := 0.0
var _confirm: Control
var _new_skins: Array[String] = []
var _card: Control
var _tut_panel: PanelContainer
var _tut_label: Label
var _tut_hand: TextureRect
var _tut_drags: Dictionary = {}
var _tut_step := -1
var _tut_end := 0.0
var _extra := 0.0
var _unit := 1.0
var _acc := 0.0
var _freeze := 0.0
const ZOOM_TIME := 0.35
var _zoom := 0.0
var _zoom_left := 0.0
var _shown_score := 0.0          # o placar conta até o valor
var _score_bump := 0.0
var _ending_left := 0.0
var _hud_clock := -1
var _hud_score := -1
var _hud_wish := ""
var _hud_duo := ""
var _hud_fill := -1.0
var _hud_paws := -1
var _wish_bump := 0.0
var _shake := 0.0
var _seen_messages: Dictionary = {}
var _start_panel: YardStart    # a escolha da bolinha antes da primeira partida
var _lift := 0.0               # quanto o campo sobe enquanto ela está aberta
var _asked := false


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
			host.call("set_tabs_hidden", "yard_ball", true)
		_pause_screens(true)
	_build_hud()
	resized.connect(_layout)
	_start_match(bool(round_data.get("tutorial", false)))
	set_process(not manual)
	_clear_notice.call_deferred()


func _clear_notice() -> void:
	var notice: Variant = _main.get("_notice") if is_instance_valid(_main) else null
	if notice is Notice:
		(notice as Notice).finish_current()


## Começa a aula (uma vez) ou a partida da rodada aberta. O mundo é montado de novo: outra corrida, outros objetos.
func _start_match(tutorial: bool) -> void:
	_bonus_balls.clear()
	_wish_have = 0
	_wish_enter = 0.0
	_wish_ref = {}
	_wish_shown = {}
	_gold_told = false
	_wish_fill = []
	var plan: Dictionary = YardBall.tutorial_plan() if tutorial else GameState.yard_ball_plan(int(round_data.id))
	if plan.is_empty():
		_close()
		return
	run = YardBall.new_run(plan)
	_hud_clock = -1
	_hud_score = -1
	_hud_wish = "-"
	_hud_duo = "-"
	_hud_fill = -1.0
	_hud_paws = -1
	_tut_step = -1
	_tut_end = 0.0
	_tut_drags.clear()
	_seen_messages.clear()
	_acc = 0.0
	_freeze = 0.0
	_zoom_left = 0.0
	_shown_score = 0.0
	_score_bump = 0.0
	_ending_left = 0.0
	_dragging = false
	_message.hide()
	state = "tutorial" if tutorial else "banner"
	_asked = _asked or tutorial   # quem veio da aula segue direto
	_build_world()
	_layout()
	if tutorial:
		_banner.hide()
		_tut_panel.show()
		_tut_hand.show()
	else:
		_tut_panel.hide()
		_tut_hand.hide()
		if _asked or manual or duo != "":
			_show_banner()
		else:
			open_start()
		_warm_texts()
	_refresh_hud()


## A escolha da bolinha: o campo espera parado, com o Tiro à vista acima da caixa.
func open_start() -> void:
	_asked = true
	state = "ready"
	_banner.hide()
	YardStart.quiet(_hud, _exit, true)
	_start_panel = YardStart.make("ball", run.level)
	_start_panel.z_index = HUD_Z + 5
	add_child(_start_panel)
	_start_panel.picked.connect(func(id: String) -> void: _world.call("set_skin", id))
	_start_panel.play.connect(_leave_start)
	_set_lift(_start_panel.lift_for(_on_screen(_world.call("seat")).y + 40.0 * _unit, size.y))


func _leave_start() -> void:
	_start_panel = null
	if Motion.reduced or manual:
		_set_lift(0.0)
		_after_start()
		return
	var tween := create_tween()
	tween.tween_method(_set_lift, _lift, 0.0, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(_after_start)


## Direto para a partida, sem a escolha (testes e capturas).
func skip_start() -> void:
	if _start_panel == null:
		return
	_start_panel.leave()
	_start_panel = null
	_set_lift(0.0)
	_after_start()


## O campo voltou ao lugar: placar e o aviso do nível.
func _after_start() -> void:
	if state != "ready":
		return
	YardStart.quiet(_hud, _exit, false)
	state = "banner"
	_show_banner()


func _set_lift(px: float) -> void:
	_lift = px
	_place_world()


func _build_world() -> void:
	if is_instance_valid(_world):
		remove_child(_world)
		_world.queue_free()
	_measure()
	_world = StageScript.new()
	_world.name = "BallStage"
	_world.z_index = 30
	add_child(_world)
	move_child(_world, 0)
	_world.set("reduced", Motion.reduced)
	_world.call("setup", run, _extra, duo, bool((round_data.get("variant", {}) as Dictionary).get("squeak", false)))
	_place_world()
	run.view_extra = _extra
	_world.call("snapshot")
	_world.call("render", 1.0, 0.0)


func _measure() -> void:
	var box := size if size.x > 1.0 else get_viewport_rect().size
	_unit = box.x / 360.0
	_extra = box.y / _unit - 780.0


## A câmera desce `CAMERA_DOWN` u: o mundo inteiro desce e os pontos da tela passam por `_on_screen`.
func _place_world() -> void:
	_world.scale = Vector2.ONE * _unit
	_world.position = Vector2(0.0, StageScript.CAMERA_DOWN * _unit - _lift)


func _on_screen(point: Vector2) -> Vector2:
	return point * _unit + _world.position


func _k_ui() -> float:
	return minf((size.x if size.x > 1.0 else get_viewport_rect().size.x) / 360.0, 1.25)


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


func _hud_tex(name: String) -> Texture2D:
	return load(HUD_DIR + name + ".png") as Texture2D


func _build_hud() -> void:
	_hud = Control.new()
	_hud.name = "BallHud"
	_hud.z_index = HUD_Z
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_hud)
	_plates_node = Control.new()
	_plates_node.name = "BallPlates"
	_plates_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plates_node.draw.connect(_draw_plates)
	_hud.add_child(_plates_node)
	_clock_icon = _picture(_hud, "ClockIcon", load(CLOCK) as Texture2D)
	_clock_label = _text("BallClock", 20)
	_hud.add_child(_clock_label)
	_score_icon = _picture(_hud, "ScoreIcon", load(BALL_DIR + "star.png") as Texture2D)
	_score_label = _text("BallScore", 20)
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
	_duo_label = _text("BallDuo", 16)
	_hud.add_child(_duo_label)
	_message = _text("BallMessage", 22)
	_message.add_theme_stylebox_override("normal", _cream_box(20, 18.0, 4.0))
	_message.hide()
	_hud.add_child(_message)
	_banner = PanelContainer.new()
	_banner.name = "BallBanner"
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
	_tut_panel.name = "BallTutorial"
	_tut_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tut_panel.add_theme_stylebox_override("panel", _cream_box(22, 18.0, 10.0))
	_tut_label = _text("TutorialText", 22)
	_tut_panel.add_child(_tut_label)
	_tut_panel.hide()
	_hud.add_child(_tut_panel)
	_tut_hand = _picture(_hud, "TutorialHand", load(HAND_TEX) as Texture2D)
	_tut_hand.hide()


## Plaquinhas creme arredondadas atrás dos números.
func _draw_plates() -> void:
	var rects: Array[Rect2] = [_duo_rect]
	if state != "tutorial":
		rects.append_array(_plates if _goal == null else [_plates[0]])
	for plate: Rect2 in rects:
		if plate.size.x > 0.0:
			var box := _cream_box(int(plate.size.y * 0.5), 0.0, 0.0)
			box.set_border_width_all(3)
			_plates_node.draw_style_box(box, plate)


func _layout() -> void:
	if _hud == null:
		return
	_measure()
	if is_instance_valid(_world):
		_place_world()
	var k := _k_ui()
	var top := Hud.ROW1_TOP
	var h := PILL_H * k
	var side := 9.0 * k
	_exit.custom_minimum_size = Vector2(48, 48)
	_exit.size = _exit.custom_minimum_size
	_exit.position = Vector2(size.x - side - 46.0, top + h * 0.5 - 24.0)
	var room := _exit.position.x - side - 4.0
	var gap := 5.0 * k
	var widths := [88.0 * k, 90.0 * k, 104.0 * k]
	var total: float = widths[0] + widths[1] + widths[2] + gap * 2.0
	var x := side + maxf(0.0, room - side - total) * 0.5
	_plates.clear()
	for i in 3:
		_plates.append(Rect2(x, top, widths[i], h))
		x += widths[i] + gap
	if _goal != null:   # fase com objetivo: uma placa só, no lugar dos pontos e das estrelas soltas
		_goal.place(Rect2(_plates[1].position, Vector2(_plates[2].end.x - _plates[1].position.x, h)), k)
	var icon := 30.0 * k
	_clock_icon.position = _plates[0].position + Vector2(6.0 * k, (h - icon) * 0.5)
	_clock_icon.size = Vector2(icon, icon)
	_clock_label.position = _plates[0].position + Vector2(36.0 * k, 0)
	_clock_label.size = Vector2(_plates[0].size.x - 42.0 * k, h)
	_score_icon.position = _plates[1].position + Vector2(6.0 * k, (h - icon) * 0.5)
	_score_icon.size = Vector2(icon, icon)
	_score_label.position = _plates[1].position + Vector2(36.0 * k, 0)
	_score_label.size = Vector2(_plates[1].size.x - 42.0 * k, h)
	for label: Label in [_clock_label, _score_label]:
		label.theme = HomeUi.theme(int(20.0 * k))
	for i in 3:
		_medals[i].position = _plates[2].position + Vector2((8.0 + 31.0 * i) * k, (h - 28.0 * k) * 0.5)
		_medals[i].size = Vector2(28, 28) * k
		_medals[i].pivot_offset = _medals[i].size * 0.5
	_medal_art.size = Vector2(28, 28) * k
	_hud_fill = -1.0
	_message.position = Vector2(0, top + 118.0 * k)
	_tut_panel.position.y = top + 58.0 * k
	_tut_step = -1
	_hud_wish = "-"
	_hud_duo = "-"
	_refresh_hud()
	_plates_node.queue_redraw()


func _show_banner() -> void:
	var level := run.level
	(_banner.find_child("BannerLevel", true, false) as Label).text = "Nível %d" % level if _goal == null else str(YardBall.goal(level).name)
	var news := _banner.find_child("BannerNews", true, false) as Label
	news.text = str(YardBall.level_cfg(level).text) if _goal == null else str(YardBall.goal(level).todo) + "!"
	_banner.show()
	_banner.reset_size()
	_banner.position = Vector2((size.x - _banner.size.x) * 0.5, Hud.ROW1_TOP + 130.0 * _k_ui())
	_banner.pivot_offset = _banner.size * 0.5
	_banner_left = BANNER_TIME
	if not Motion.reduced and not manual:
		_banner.scale = Vector2(0.7, 0.7)
		_banner.create_tween().tween_property(_banner, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Os avisos e o "✓" do pedido passam uma vez quase invisíveis durante a faixa: o primeiro aviso de verdade não engasga.
func _warm_texts() -> void:
	_message.text = "Bolona! Pedido do Tiro! +0123456789 Pegou no ar! Vem! Festa!"
	_message.reset_size()
	_message.position.x = 0.0
	_message.modulate.a = 0.004
	_message.show()
	_message_left = 0.2


func say(text: String, once: String = "") -> void:
	if once != "":
		if _seen_messages.has(once):
			return
		_seen_messages[once] = true
	_message.text = text
	_message.reset_size()
	_message.position.x = (size.x - _message.size.x) * 0.5
	_message.modulate.a = 1.0
	_message.show()
	_message_left = 1.4


## O placar pula e conta até o valor (uns 0,4 s).
func _step_score(delta: float) -> void:
	if _goal != null:
		_goal.step(run.value(), delta, manual or Motion.reduced)
	var goal := float(run.score)
	_shown_score = goal if Motion.reduced or goal < _shown_score \
			else move_toward(_shown_score, goal, maxf(90.0, (goal - _shown_score) * 7.0) * delta)
	_score_label.text = str(roundi(_shown_score))
	_score_bump = maxf(0.0, _score_bump - delta)
	_score_label.pivot_offset = _score_label.size * 0.5
	_score_label.scale = Vector2.ONE * (1.0 + 0.35 * sin(_score_bump / 0.3 * PI))


## Troca a placa quando a partida é de outra fase.
func _sync_goal() -> void:
	if _goal_level == run.level:
		return
	_goal_level = run.level
	if _goal != null:
		_goal.queue_free()
		_goal = null
	var goal := YardBall.goal(run.level)
	if not goal.is_empty():
		_goal = YardGoal.Plate.new("ball", goal)
		_hud.add_child(_goal)
	_layout()


func _refresh_hud() -> void:
	if run == null:
		return
	_sync_goal()
	var tutorial := state == "tutorial"
	for node: CanvasItem in [_clock_icon, _clock_label, _score_icon, _score_label, _medal_fill, _medals[0], _medals[1], _medals[2]]:
		node.visible = not tutorial
	var seconds := ceili(run.time_left())
	if seconds != _hud_clock:
		_hud_clock = seconds
		_clock_label.text = "0:%02d" % seconds if seconds < 60 else "%d:%02d" % [seconds / 60, seconds % 60]
	if run.score != _hud_score:
		if _hud_score >= 0 and not Motion.reduced:
			_score_bump = 0.3
		_hud_score = run.score
	if _goal != null:
		_goal.visible = not tutorial
		for node: CanvasItem in [_score_icon, _score_label, _medal_fill, _medals[0], _medals[1], _medals[2]]:
			node.hide()
		_refresh_duo()
		_gold_hint()
		return
	var cuts: Array = YardBall.level_cfg(run.level).paws
	var lit := YardBall.paws_for(run.level, run.score)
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
		var low := 0.0 if lit == 1 else float(cuts[0])
		var high := float(cuts[lit - 1])
		var side := _medals[lit].size.x
		var fill := roundf(clampf((run.score - low) / maxf(1.0, high - low), 0.0, 1.0) * side)
		if fill != _hud_fill:
			_hud_fill = fill
			_medal_fill.position = _medals[lit].position + Vector2(0, side - fill)
			_medal_fill.size = Vector2(side, fill)
			_medal_art.position = Vector2(0, fill - side)
	_refresh_wish()
	_refresh_duo()
	_gold_hint()


## Um pedido novo zera os lugares. Chamado antes de contar um acerto e antes de desenhar a placa.
func _sync_wish() -> bool:
	if is_same(run.wish, _wish_ref):
		return false
	_wish_ref = {} if run.wish.has("goal") else run.wish
	_wish_fill = []
	_wish_have = 0
	_hud_wish = "-"
	return true


## Guarda o desenho do que foi acertado para o lugar da placa (a cor do balão, a peça do bloco).
func _fill_wish(kind: String, object_id: int) -> void:
	_sync_wish()
	if _wish_ref.is_empty():
		return
	var group := "balloon" if kind == "party" else kind
	if group != str(_wish_ref.kind) or _wish_fill.size() >= int(_wish_ref.need):
		return
	_wish_fill.append(str(_world.call("hit_art", object_id, kind)))
	_hud_wish = "-"


func _refresh_wish() -> void:
	_sync_wish()
	var wish := run.wish
	# O pedido entra grande assim que a partida está valendo (o primeiro também).
	if state == "play" and not wish.is_empty() and not bool(wish.done) and not is_same(wish, _wish_shown):
		_wish_shown = wish
		_wish_enter = 0.0 if Motion.reduced else WISH_ENTER
		_world.call("call_wish", WISH_ENTER)
		_hud_wish = "-"
	var key := "" if wish.is_empty() or state == "tutorial" else "%s %d %s %d" % [str(wish.kind), int(wish.have), str(wish.done), _wish_fill.size()]
	if key == _hud_wish:
		return
	_hud_wish = key
	_wish_plate.visible = key != ""
	if key == "":
		return
	var k := _k_ui()
	var kind := str(wish.kind)
	var need := int(wish.need)
	var have := mini(int(wish.have), need)
	var fill: Array[String] = _wish_fill.duplicate()
	while fill.size() < have:
		fill.append(str((WISH_GROUP.get(kind, [WISH_ICON.get(kind, "star")]) as Array).back()))
	var box := Vector2((58.0 + maxf(116.0, 34.0 * need + 4.0)) * k, 62.0 * k)
	_wish_home = Vector2(9.0 * k if duo != "" else (size.x - box.x) * 0.5, Hud.ROW1_TOP + 47.0 * k)
	_wish_plate.size = box
	_wish_plate.pivot_offset = box * 0.5
	_wish_plate.setup(kind, str(WISH_NAME.get(kind, "")), WISH_GROUP.get(kind, [WISH_ICON.get(kind, "star")]), fill, need, bool(wish.done), k)
	if have > _wish_have:
		_wish_bump = 0.4
	_wish_have = have
	if _wish_enter <= 0.0:
		_wish_plate.position = _wish_home
		_wish_plate.scale = Vector2.ONE


func _refresh_duo() -> void:
	var text := ""
	if duo != "" and state != "tutorial":
		text = "Tiro %d · %s %d" % [run.tiro_brought, str(GameState.friend_def(duo).name), run.friend_brought]
	if text == _hud_duo:
		return
	_hud_duo = text
	_duo_label.visible = text != ""
	_duo_rect = Rect2()
	if text != "":
		var k := _k_ui()
		_duo_label.text = text
		var width := 154.0 * k
		_duo_rect = Rect2(size.x - 9.0 * k - width, Hud.ROW1_TOP + 60.0 * k, width, 36.0 * k)
		_duo_label.position = _duo_rect.position
		_duo_label.size = _duo_rect.size
		_duo_label.theme = HomeUi.theme(int(15.0 * k))
	_plates_node.queue_redraw()


# --- Jogo ------------------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	var perf := PerfRecorder.begin()
	_tick(minf(delta, 0.1))
	PerfRecorder.end("yard.process", perf)


## Testes e capturas: avança o tempo em passos de 1/60 (com `manual`).
func advance(seconds: float) -> void:
	for i in roundi(seconds / YardBall.STEP):
		_tick(YardBall.STEP)


func _tick(delta: float) -> void:
	if run == null or confirming or state == "done":
		return
	_time += delta
	if _message_left > 0.0:
		_message_left -= delta
		_message.modulate.a = clampf(_message_left * 3.0, 0.0, 1.0)
		if _message_left <= 0.0:
			_message.hide()
	if _wish_bump > 0.0:
		_wish_bump = maxf(0.0, _wish_bump - delta)
		if _wish_enter <= 0.0:
			_wish_plate.scale = Vector2.ONE * (1.0 + 0.3 * sin(_wish_bump * PI * 2.0))
	if _wish_enter > 0.0 and run != null:
		# Entra grande no céu (sem cobrir a fileira do fundo) e desliza para o lugar.
		_wish_enter = maxf(0.0, _wish_enter - delta)
		var back := 1.0 - clampf(_wish_enter / 0.25, 0.0, 1.0)
		var middle := Vector2((size.x - _wish_plate.size.x) * 0.5, Hud.ROW1_TOP + 92.0 * _k_ui())
		var pop := minf(1.0, (WISH_ENTER - _wish_enter) / 0.15)
		_wish_plate.position = middle.lerp(_wish_home, smoothstep(0.0, 1.0, back))
		_wish_plate.scale = Vector2.ONE * lerpf(1.7 * (0.5 + 0.5 * pop), 1.0, smoothstep(0.0, 1.0, back))
		if _wish_enter <= 0.0:
			_hud_wish = "-"
	# A frase fica sempre abaixo da plaquinha, grande ou no lugar.
	_message.position.y = Hud.ROW1_TOP + (190.0 if _wish_enter > 0.0 else 118.0) * _k_ui()
	_step_camera(delta)
	if state == "banner":
		_banner_left -= delta
		_banner.modulate.a = clampf(_banner_left * 4.0, 0.0, 1.0)
		if _banner_left <= 0.0:
			_banner.hide()
			_banner.modulate.a = 1.0
			state = "play"
	if state in ["play", "tutorial"]:
		_step_run(delta)
	var alpha := clampf(_acc / YardBall.STEP, 0.0, 1.0) if not manual else 1.0
	if _dragging:
		_update_aim()
	_world.set("text_block", Rect2((_message.position - _world.position) / _unit, _message.size / _unit) if _message.visible else Rect2())
	_world.call("render", alpha, delta)
	_refresh_hud()
	_step_score(delta)
	if state == "tutorial":
		_tutorial_tick(delta)
	elif state == "ending":
		_ending_left -= delta
		if _ending_left <= 0.0:
			_show_end()


func _punch(hold: float, zoom: float) -> void:
	if Motion.reduced:
		return
	_world.call("punch", hold)
	_zoom_left = ZOOM_TIME
	_zoom = zoom


## Tremidinha de perigo e o zoom do acerto. Só mexe no desenho: o dedo e a mira não mudam.
func _step_camera(delta: float) -> void:
	if _shake <= 0.0 and _zoom_left <= 0.0:
		return
	_shake = maxf(0.0, _shake - delta)
	_zoom_left = maxf(0.0, _zoom_left - delta)
	_place_world()
	_world.position.x += sin(_time * 70.0) * 9.0 * _shake * _unit
	if _zoom_left > 0.0:
		var t := ZOOM_TIME - _zoom_left
		var k := _zoom * maxf(0.0, sin(minf(1.0, t / 0.07) * PI * 0.5) * exp(-9.0 * maxf(0.0, t - 0.07)))
		k *= clampf(_zoom_left / 0.08, 0.0, 1.0)
		var middle := (size * 0.5 - _world.position) / _unit
		_world.scale = Vector2.ONE * _unit * (1.0 + k)
		_world.position -= middle * _unit * k


func _step_run(delta: float) -> void:
	if _freeze > 0.0:
		_freeze -= delta
		return
	_acc += delta
	while _acc >= YardBall.STEP - 0.00001:
		_acc -= YardBall.STEP
		if run.done:
			break
		_world.call("snapshot")
		run.step()
		_handle(run.take_events())
		_check_hints()
		if _freeze > 0.0:
			_acc = 0.0
			break
	_acc = maxf(_acc, 0.0)
	if run.done and state == "play":
		state = "ending"
		_ending_left = END_WAIT
		_dragging = false
		_world.call("aim", {}, Vector2.ZERO)
		_world.call("happy")
		_world.call("confetti", 50)
		say("Muito bem!")


## Os pontos do pedido saem do alvo e voam até o placar.
func _fly_points(points: int, from: Vector2) -> void:
	# Voa no mesmo sistema dos outros números: o mundo os empilha e nunca deixa um cobrir o outro.
	var score := _clock_label.get_global_rect().get_center() + Vector2(90.0 * _k_ui(), 0.0)
	var to := (score - _world.position) / _unit
	_world.call("popup", from + Vector2(0.0, -70.0), "+%d" % points, 34, Color("ffd84a"), to)


## A mira agora: desenha e dá uma vibradinha a cada fileira cruzada.
func _update_aim() -> void:
	var drag := (_finger - _start) / _unit
	var path := run.aim(drag)
	_world.call("aim", path, drag)
	# Mirou adiantado e a bolinha chegou: um toquinho avisa que já é só soltar.
	var ready := bool(path.get("ready", run.can_throw()))
	if ready and _waiting_ball:
		Haptics.tap()
		_world.call("ring", _world.call("seat") + _world.call("pull_offset"), 34.0, 1.0)
	_waiting_ball = not ready
	var row := -1
	if bool(path.get("ok", false)) and not (path.get("legs", []) as Array).is_empty():
		var z := float(((path.legs as Array)[0].to as Vector3).y)
		row = 0 if z < 1.5 else (1 if z < 2.5 else 2)
	if row != _row and row >= 0 and _row >= 0:
		Haptics.tap()
	_row = row


func _check_hints() -> void:
	if state != "play" or _freeze > 0.0:
		return
	for o: Dictionary in run.objects:
		var kind_id := str(o.kind)
		if kind_id == "hen" and str(o.state) == "sit":
			kind_id = "tramp"
		if not HINTS.has(kind_id) or str(o.state) in ["enter", "hit", "leave"] or (kind_id == "cat" and str(o.state) != "warn"):
			continue
		var key := "yard_ball_hint:" + kind_id
		if GameState.progress.seen.has(key):
			continue
		GameState.mark_seen([key] as Array[String])
		say(str(HINTS[kind_id]))
		_message_left = HINT_TIME + 0.8
		_freeze = HINT_TIME
		return


## Primeira vez com um dourado em campo: a frase aparece uma vez por save, sem parar o jogo.
func _gold_hint() -> void:
	if state != "play" or _gold_told or _message_left > 0.0:
		return
	for o: Dictionary in run.objects:
		if bool(o.get("gold", false)) and str(o.state) == "idle":
			_gold_told = true
			if not GameState.progress.seen.has("yard_ball_hint:gold"):
				GameState.mark_seen(["yard_ball_hint:gold"] as Array[String])
				say(GOLD_NEWS)
				_message_left = 2.4
			return


func _handle(events: Array[Dictionary]) -> void:
	for event: Dictionary in events:
		var x := float(event.x)
		var z := float(event.z)
		var at: Vector2 = _world.call("project", x, z, float(event.h))
		var ground: Vector2 = _world.call("project", x, z, 0.0)
		var s := YardBall.scale_at(z)
		match str(event.type):
			"star_up":
				_star_up(int(event.stars))
			"throw":
				Haptics.tap()
				_world.call("dust", _world.call("seat") + Vector2(0, 20), 3, 24.0)
			"bounce":
				if bool(event.get("wind", false)):
					_world.call("wind_kick")
					_world.call("sparkle", at + Vector2(0, -60), 8)
				else:
					_world.call("ring", ground + Vector2(0, -16.0 * s), 62.0 * s + 14.0)
					_world.call("ring", ground + Vector2(0, -16.0 * s), 36.0 * s + 8.0)
					_world.call("sparkle", ground + Vector2(0, -20.0 * s), 8, 14.0)
					Haptics.tap()
			"land":
				# Bateu num perigo no alto: quica para o lado antes de cair.
				if float(event.h) > 6.0:
					_world.call("kick_ball", int(event.get("id", -1)))
				else:
					_world.call("dust", ground, 4, 26.0 * s)
			"roll":
				_world.call("dust", ground, 2, 18.0 * s)
			"bonus":
				var ball_id := int(event.get("id", event.get("ball", -1)))
				_bonus_balls[ball_id] = true
				_world.call("bonus_ball", ball_id)
				_world.call("ring", ground + Vector2(0, -16.0 * s), 62.0 * s + 14.0)
				_world.call("sparkle", ground + Vector2(0, -20.0 * s), 14, 18.0)
				Haptics.success()
			"hit":
				var bounces := int(event.get("bounces", 0))
				var points := int(event.points)
				var burst: Texture2D = _world.call("tex", "hit")
				_fill_wish(str(event.get("kind", "")), int(event.get("object", -1)))
				if float(event.h) > 6.0:
					_world.call("kick_ball", int(event.get("id", -1)))
				_world.call("particle", at + Vector2(0, -20.0 * s), burst, Color.WHITE, (74.0 + 20.0 * bounces) * s, Vector2.ZERO, 0.2)
				# Número e multiplicador numa palavra só: nunca um cobre o outro.
				var made := str(event.get("kind", ""))
				var counts: Variant = _goal != null and (bounces > 0 if str(YardBall.goal(run.level).kind) == "bonus"
						else {"party": "balloon", "ducks": "duck", "loco": "train"}.get(made, made) == str(YardBall.goal(run.level).kind))
				# Na fase com objetivo o número é a conta dela: o que não conta só faz festa.
				var words := "+%d" % points if _goal == null else ("+1" if counts else "")   # o ×2 do trampolim sai escrito por cima
				var golden := bool(event.get("gold", false))
				if words != "":
					_world.call("popup", at + Vector2(0, -34.0 * s), words, 38 if golden or counts else 24 + 7 * bounces,
							Color("ffd84a") if bounces > 0 or golden or counts else Color.WHITE)
				if golden:
					_world.call("gold_burst", at, 56.0 * s + 14.0)
				if bounces > 0:
					_world.call("sparkle", at, 12, 18.0)
				var ball_id := int(event.get("id", event.get("ball", -1)))
				if bool(event.get("bonus", false)) or _bonus_balls.has(ball_id):
					_bonus_balls.erase(ball_id)
					_world.call("popup", at + Vector2(0, -74.0 * s), "Trampolim! ×2" if _goal == null else "Quicou!", 26, Color("ffd84a"))
					_world.call("confetti", 30)
				if golden or bounces > 0 or str(event.get("kind", "")) in ["star", "gift"] or bool(event.get("giant", false)):
					Haptics.success()
				else:
					Haptics.tap()
				# Peso do acerto: pausa curtinha do desenho e um zoom que volta de mola; trampolim bate mais forte.
				var strong := golden or bounces > 0 or bool(event.get("bonus", false))
				_punch(0.06 if strong else 0.045, 0.022 if strong else 0.015)
			"toot":
				_world.call("loco_hit", int(event.get("object", -1)))
			"combo_up":
				_world.call("combo_badge", at, "×%s" % String.num(float(event.mult), 1).trim_suffix(".0"))
			"giant":
				say("Bolona!")
				_world.call("sparkle", _world.call("seat"), 14, 22.0)
				_world.call("ring", _world.call("seat"), 70.0, 1.0)
			"wish_done":
				say("Isso!")
				_punch(0.06, 0.022)
				_wish_bump = 0.5
				_fly_points(int(event.points), at)
				_world.call("confetti", 36)
				Haptics.big()
			"catch_air":
				say("Pegou no ar!")
				if _goal == null:
					_world.call("popup", at + Vector2(0, -40), "+%d" % int(event.points), 26, Color("ffd84a"))
				_world.call("sparkle", at + Vector2(0, -30), 10)
				Haptics.success()
			"pick":
				_world.call("sparkle", ground + Vector2(0, -22.0 * s), 4, 10.0)
			"return":
				_world.call("present", str(event.get("who", "tiro")))
				_world.call("sparkle", _world.call("seat"), 5, 12.0)
				Haptics.tap()
			"cheer":
				_world.call("cheer", UiKit.ui_icon("heart"))
				say("Vem!")
				Haptics.success()
			"block_fall":
				_world.call("block_fall", int(event.object), int(event.left))
			"hen_grab":
				# O "Ops!" sai no "steal", que o motor manda junto.
				_world.call("feathers", ground)
			"hen_drop":
				_world.call("hen_scared")
				_world.call("feathers", ground)
			"danger_in":
				Haptics.tap()
			"hen_on_tramp":
				_world.call("feathers", ground)
				_world.call("dust", ground, 4, 26.0 * s)
			"hen_off":
				_world.call("hen_scared")
				_world.call("feathers", ground)
				Haptics.success()
			"cloth_fall":
				_world.call("cloth_fall", int(event.get("index", -1)))
				_world.call("sparkle", at, 6, 12.0)
				Haptics.success()
			"pull":
				_world.call("wind_kick")
				_world.call("sparkle", at, 6, 12.0, Color.WHITE)
			"steal":
				_shake = 0.0 if Motion.reduced else 0.3
				_world.call("popup", at + Vector2(0, -40), "Ops!", 30, Color("ff8a7a"))
				_world.call("feathers", ground)
				Haptics.error()
			"chase":
				_world.call("dust", ground, 3, 22.0 * s)
			"rescued":
				_world.call("popup", at + Vector2(0, -40), "Boa!", 26, Color("b8f27a"))
				_world.call("sparkle", at + Vector2(0, -20), 10)
				Haptics.success()
			"gift":
				if _goal == null:
					_world.call("popup", at + Vector2(0, -30), "+%d" % int(event.points), 30, Color("ffd84a"))
				_world.call("sparkle", at + Vector2(0, -20), 12)
				say("Presente do gatinho!")
				Haptics.success()
			"combo_break":
				_world.call("break_combo", at + Vector2(0, -50))
				Haptics.error()
			"cat_flee":
				_world.call("dust", ground, 4, 26.0 * s)
			"distract":
				if _tap_asked < 2:
					_tap_asked += 1
					say("Toque no Tiro!")
			"distract_done":
				if _goal == null:
					_world.call("popup", at + Vector2(0, -50), "+%d" % int(event.points), 24, Color("ff8fb0"))
				_world.call("sparkle", at + Vector2(0, -30), 8, 14.0, Color("ff8fb0"))
				Haptics.tap()
			"party":
				say("Festa!")
				_world.call("confetti", 70)
				Haptics.big()
			"wave":
				_world.call("confetti", 10)


# --- Entrada ---------------------------------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_touch_down(event.position)
		elif _dragging:
			_touch_up(event.position)
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_finger = event.position
		if state in ["play", "tutorial"] and not confirming:
			_update_aim()
		accept_event()


func _touch_down(point: Vector2) -> void:
	if run == null or confirming or state in ["ready", "ending", "done"]:
		return
	if state == "banner":
		_banner.hide()
		state = "play"
	var u: Vector2 = _world.call("tap_point", (point - _world.position) / _unit)
	if run.tap(u.x, u.y) != "":
		_handle(run.take_events())
		return
	if point.y < size.y * AIM_FROM:
		return
	_row = -1
	_waiting_ball = false
	_dragging = true
	_start = point
	_finger = point
	_world.call("aim", {"ok": false}, Vector2.ZERO)


## Solta: responde no mesmo quadro (dedo para cima cancela sem gastar).
func _touch_up(point: Vector2) -> void:
	_dragging = false
	_finger = point
	_world.call("aim", {}, Vector2.ZERO)
	if state in ["play", "tutorial"] and run.throw((point - _start) / _unit):
		_world.call("snapshot")
		_handle(run.take_events())
		_world.call("render", 1.0, 0.0)


# --- Aula ------------------------------------------------------------------------------------------------------------

## Um puxão que faz o que a lição pede (para a mãozinha mostrar): curto na primeira, bem mais longo na terceira.
func _demo_drag(far: bool) -> Vector2:
	var best := Vector2(0, 112 if far else 46)
	var best_score := 1.0e9
	for i in 16:
		var length := 36.0 + 6.0 * i
		if far != (length >= 90.0) or (not far and length > 66.0):
			continue
		for j in 21:
			var angle := deg_to_rad(-40.0 + 4.0 * j)
			var drag := Vector2(sin(angle), cos(angle)) * length
			var path := run.aim(drag)
			if not bool(path.ok) or int(path.target) < 0:
				continue
			var score := absf(angle) * 100.0 + absf(length - (112.0 if far else 48.0)) * 0.3
			if score < best_score:
				best_score = score
				best = drag
	return best


func _tutorial_tick(delta: float) -> void:
	var texts: Array = YardBall.data().tutorial.texts
	var step := mini(run.tutorial_step, 3)
	if step != _tut_step:
		_tut_step = step
		_tut_label.text = str(texts[step])
		_tut_panel.reset_size()
		_tut_panel.position.x = roundf((size.x - _tut_panel.size.x) * 0.5)
		_tut_panel.pivot_offset = _tut_panel.size * 0.5
		if not Motion.reduced and not manual:
			Motion.pulse(_tut_panel)
	var demo := step in [0, 2] and not _dragging and run.can_throw() and run.balls_in_hand() > 0 \
			and not run.balls.any(func(b: Dictionary) -> bool: return b.state == "fly")
	_tut_hand.visible = demo or step == 1
	var seat := _on_screen(_world.call("seat"))
	var hand := 58.0 * _k_ui()
	_tut_hand.size = Vector2(hand, hand)
	if demo:
		if not _tut_drags.has(step):
			_tut_drags[step] = _demo_drag(step == 2)
		var drag: Vector2 = (_tut_drags[step] as Vector2) * _unit
		var p := fposmod(_time, 1.8)
		var f := smoothstep(0.0, 1.0, clampf((p - 0.3) / 0.9, 0.0, 1.0))
		_tut_hand.modulate.a = 1.0 - clampf((p - 1.5) / 0.3, 0.0, 1.0)
		_tut_hand.position = seat + drag * f - Vector2(hand * 0.35, hand * 0.1)
	elif step == 1:
		var dog := _on_screen(_world.call("dog_point", 70.0))
		_tut_hand.modulate.a = 1.0
		_tut_hand.position = dog + Vector2(-hand * 0.5, -hand - absf(sin(_time * 5.0)) * 10.0)
		_tut_hand.flip_v = true
	if step != 1:
		_tut_hand.flip_v = false
	if run.done:
		if _tut_end <= 0.0:
			_tut_end = 1.3
			_tut_label.text = str(texts[3])
			_tut_hand.hide()
		_tut_end -= delta
		if _tut_end <= 0.0:
			GameState.see_yard_ball_tutorial()
			round_data["tutorial"] = false
			_start_match(false)


# --- Sair e fim ------------------------------------------------------------------------------------------------------

## A plaquinha do pedido: à esquerda o desenho do grupo, à direita o nome e os lugares que os acertos enchem.
class WishPlate extends Control:
	var _group: Array[Texture2D] = []
	var _fill: Array[Texture2D] = []
	var _kind := ""
	var _title := ""
	var _need := 3
	var _done := false
	var _k := 1.0

	func setup(kind: String, title: String, group: Array, fill: Array[String], need: int, done: bool, k: float) -> void:
		_kind = kind
		_title = title
		_need = need
		_done = done
		_k = k
		_group = []
		for name: String in group:
			_group.append(load("res://assets/sprites/ui/yard/ball/%s.png" % name) as Texture2D)
		_fill = []
		for name: String in fill:
			_fill.append(load("res://assets/sprites/ui/yard/ball/%s.png" % name) as Texture2D)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		set_meta("have", fill.size())
		set_meta("need", need)
		set_meta("art", fill.duplicate())
		set_meta("group", kind)
		set_meta("title", title)
		set_meta("font_px", _font_px())
		queue_redraw()

	func _font_px() -> int:
		return maxi(12, roundi(15.0 * _k))

	## Desenha inteiro dentro de um quadrado, sem deformar; `turn` inclina pelo meio.
	func _fit(texture: Texture2D, center: Vector2, side: float, turn: float = 0.0) -> void:
		var full := texture.get_size()
		var box := full * (side / maxf(full.x, full.y))
		draw_set_transform(center, turn, Vector2.ONE)
		draw_texture_rect(texture, Rect2(-box * 0.5, box), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _draw_group() -> void:
		var center := Vector2(30.0 * _k, size.y * 0.5)
		if _kind == "balloon" and _group.size() == 3:
			# Cacho: azul e amarelo atrás, abertos; rosa na frente.
			_fit(_group[0], center + Vector2(-13.0, -4.0) * _k, 42.0 * _k, -0.3)
			_fit(_group[1], center + Vector2(13.0, -4.0) * _k, 42.0 * _k, 0.3)
			_fit(_group[2], center + Vector2(0.0, 4.0) * _k, 46.0 * _k)
		elif _kind == "blocks" and _group.size() == 3:
			# Torrinha: cada peça apoiada na de baixo.
			var unit := 0.19 * _k
			var base := size.y - 5.0 * _k
			var rise: Array[float] = [0.0, 74.0, 159.0]
			for i in 3:
				var box := _group[i].get_size() * unit
				draw_texture_rect(_group[i], Rect2(Vector2(center.x - box.x * 0.5, base - rise[i] * unit - box.y), box), false)
		elif not _group.is_empty():
			_fit(_group[0], center, 50.0 * _k)

	func _draw() -> void:
		if _group.is_empty():
			return
		var back := StyleBoxFlat.new()
		back.bg_color = Color("fff3d6")
		back.border_color = Color("8a5a2c")
		back.set_border_width_all(maxi(2, roundi(3.0 * _k)))
		back.set_corner_radius_all(roundi(18.0 * _k))
		back.anti_aliasing = true
		draw_style_box(back, Rect2(Vector2.ZERO, size))
		_draw_group()
		var left := 56.0 * _k
		var width := size.x - left - 6.0 * _k
		var font := load(HomeUi.FONT) as Font
		draw_string(font, Vector2(left, 20.0 * _k), _title, HORIZONTAL_ALIGNMENT_CENTER, width, _font_px(), Color("5a3310"))
		var step := 34.0 * _k
		var first := left + width * 0.5 - step * float(_need - 1) * 0.5
		for i in _need:
			var center := Vector2(first + step * float(i), 42.0 * _k)
			var full := i < _fill.size()
			draw_circle(center, 15.0 * _k, Color.WHITE if full else Color("f1e2bd"), true, -1.0, true)
			draw_arc(center, 15.0 * _k, 0.0, TAU, 40, Color("f0ae1c") if full else Color("d9bd8a"), (3.0 if full else 2.0) * _k, true)
			if not full:
				continue
			if _kind == "balloon":
				# Só o corpo do balão: sem o barbante ele fica grande e a cor aparece.
				var part := Vector2(_fill[i].get_width(), _fill[i].get_height() * 0.72)
				var box := part * (26.0 * _k / part.y)
				draw_texture_rect_region(_fill[i], Rect2(center - box * 0.5, box), Rect2(Vector2.ZERO, part))
			else:
				_fit(_fill[i], center, 27.0 * _k)
		if _done:
			var check := UiKit.ctl_icon("check")
			draw_circle(Vector2(size.x - 4.0 * _k, size.y - 6.0 * _k), 10.0 * _k, Color("3faa46"), true, -1.0, true)
			draw_texture_rect(check, Rect2(Vector2(size.x - 11.0 * _k, size.y - 13.0 * _k), Vector2(14, 14) * _k), false, Color.WHITE)


func _ask_exit() -> void:
	if state == "done" or confirming:
		return
	if state == "ready":
		_close()   # nada começou: sai sem perguntar
		return
	confirming = true
	_dragging = false
	_world.call("aim", {}, Vector2.ZERO)
	_confirm = Control.new()
	_confirm.name = "BallConfirm"
	_confirm.z_index = HUD_Z + 50
	_confirm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_confirm)
	FrameCard.dim(_confirm).color = YardGoal.VEIL
	var width := minf(size.x - 32.0, 320.0)
	var card := PanelContainer.new()
	card.name = "ConfirmCard"
	card.add_theme_stylebox_override("panel", _cream_box(22, 16.0, 14.0))
	card.custom_minimum_size.x = width
	_confirm.add_child(card)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	card.add_child(body)
	body.add_child(_text("ConfirmTitle", 20))
	(body.get_child(0) as Label).text = "Parar de brincar?"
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


## Acendeu mais uma estrela: a partida para um tiquinho para comemorar.
func _star_up(stars: int) -> void:
	if _goal == null:
		return
	say(["", "1 estrela!", "2 estrelas!", "3 estrelas!"][stars])
	Haptics.big()
	_world.call("confetti", [0, 14, 26, 60][stars])


func _keep_playing() -> void:
	confirming = false
	if is_instance_valid(_confirm):
		_confirm.queue_free()
	_confirm = null


func _show_end() -> void:
	state = "done"
	var outcome := GameState.yard_ball_finish(int(round_data.id), run.report(), run)
	if outcome.is_empty():
		_close()
		return
	result = outcome
	_exit.hide()
	_message.hide()
	_card = Control.new()
	_card.name = "BallResult"
	_card.z_index = HUD_Z + 100
	_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_card)
	FrameCard.dim(_card).color = YardGoal.VEIL
	var width := FrameCard.inner_width()
	var body := VBoxContainer.new()
	body.name = "ResultBody"
	body.add_theme_constant_override("separation", 8)
	body.custom_minimum_size.x = width
	var still := manual or Motion.reduced
	var goal: Dictionary = outcome.get("goal", {})
	body.add_child(YardGoal.stars_row(int(outcome.paws), still, _star_landed))
	var points := _text("ResultScore", 34 if goal.is_empty() else 28)
	points.text = "%d pontos" % int(outcome.score) if goal.is_empty() else YardGoal.amount(goal, int(outcome.goal_have))
	body.add_child(points)
	if not goal.is_empty():
		body.add_child(YardGoal.end_track(goal, int(outcome.goal_have), width, still))
	# Quanto faltou para a próxima estrela (sem objetivo, só quando foi por pouco: até 20% dela).
	var missing := int(outcome.get("missing", 0))
	if missing > 0 and (not goal.is_empty() or float(missing) <= 0.2 * float(int(outcome.score) + missing)):
		var close_call := _text("ResultMissing", 16)
		close_call.text = YardGoal.missing_text(goal, missing, int(outcome.paws) + 1)
		body.add_child(close_call)
	elif goal.is_empty():
		var record := _text("ResultRecord", 15)
		record.text = "Novo recorde!" if bool(outcome.new_record) and int(outcome.score) > 0 else "Recorde: %d" % int(outcome.record)
		body.add_child(record)
	if goal.is_empty():
		_level_part(body, outcome, width)
	elif bool(outcome.level_up):
		body.add_child(YardGoal.opened(YardGoal.phase("ball", int(outcome.played_level)) + 1))
		Haptics.success()
		_world.call("confetti", 60)
	_challenge_part(body, outcome)
	var chips := HFlowContainer.new()
	chips.name = "ResultGains"
	chips.alignment = FlowContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 6)
	chips.custom_minimum_size.x = width
	body.add_child(chips)
	if int(outcome.happiness) > 0:
		chips.add_child(FrameCard.pill("+%d Felicidade" % int(outcome.happiness), UiKit.ui_icon("heart"), "neutral", "GainHappy", Callable(), 15))
	if int(outcome.smart) > 0:
		chips.add_child(FrameCard.pill("Esperteza", UiKit.ui_icon("star"), "gold", "GainSmart", Callable(), 15))
	if int(outcome.coins) > 0:
		chips.add_child(FrameCard.pill("+%d" % int(outcome.coins), UiKit.ui_icon("coin"), "gold", "GainCoins", Callable(), 15))
	if duo != "":
		chips.add_child(FrameCard.pill("Tiro %d · %s %d" % [int(outcome.brought), str(GameState.friend_def(duo).name), int(outcome.friend_brought)],
				null, "neutral", "GainDuo", Callable(), 15))
	if not bool(outcome.rewarded):
		var note := _text("ResultNote", 14)
		note.text = "Só por diversão neste período."
		body.add_child(note)
	var row := HBoxContainer.new()
	row.name = "ResultActions"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	body.add_child(row)
	if duo == "":
		# Tudo feito, ou fase nova aberta: o verde leva adiante. Senão, chama para tentar outra vez.
		var ahead := not goal.is_empty() and (bool(outcome.level_up) or int(outcome.paws) >= 3)
		row.add_child(FrameCard.button("De novo" if ahead else "Jogar de novo", "yellow" if ahead else "green", 112.0 if ahead else 168.0, "BallAgain", _play_again))
		row.add_child(FrameCard.button("Continuar" if ahead else "Fechar", "green" if ahead else "yellow", 160.0 if ahead else 104.0, "BallClose", _close))
	else:
		row.add_child(FrameCard.button("Oba!", "green", 168.0, "BallClose", _close))
	var frame := FrameCard.new("Muito bem!" if goal.is_empty() else YardGoal.TITLES[int(outcome.paws)], _close, false)
	frame.name = "BallResultFrame"
	_card.add_child(frame)
	frame.body.add_child(body)
	body.size.x = width
	_fit_end.call_deferred(frame, body)
	# Os selos só sabem a altura depois de quebrar a linha: a moldura acompanha.
	body.minimum_size_changed.connect(_fit_end.bind(frame, body), CONNECT_DEFERRED)
	_new_skins = []
	for id: Variant in outcome.get("new_skins", []):
		_new_skins.append(str(id))
	if not _new_skins.is_empty():
		if manual or Motion.reduced:
			_next_new_ball()
		else:
			var wait := _card.create_tween()
			wait.tween_interval(2.0)
			wait.tween_callback(_next_new_ball)


## Cada estrela que chega solta uns papeizinhos.
func _star_landed(_i: int) -> void:
	_world.call("confetti", 14)


## Barra de nível do fim: enche do que era até o que ficou; subiu, vira a faixa do nível novo.
func _level_part(body: VBoxContainer, outcome: Dictionary, width: float) -> void:
	var progress := GameState.ball_progress()
	var played := int(outcome.get("played_level", outcome.level))
	var level_up := bool(outcome.level_up)
	if not bool(progress.max) or level_up:
		var line := HBoxContainer.new()
		line.name = "ResultLevelBar"
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override("separation", 8)
		var from_text := _text("ResultFrom", 16)
		from_text.text = "Nível %d" % played
		line.add_child(from_text)
		var bar: Control = YardBallUi.Bar.new(16.0, 130.0)
		bar.name = "ResultBar"
		line.add_child(bar)
		var to_text := _text("ResultTo", 16)
		to_text.text = str(played + 1)
		line.add_child(to_text)
		body.add_child(line)
		var before := float(outcome.get("xp_before", 0)) / 100.0
		var after := 1.0 if level_up else float(outcome.get("xp_after", 0)) / 100.0
		bar.set("ratio", before)
		if manual or Motion.reduced:
			bar.set("ratio", after)
		else:
			var tween := bar.create_tween()
			tween.tween_interval(0.9)
			tween.tween_property(bar, "ratio", after, 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if level_up:
		var banner := _text("LevelUpBanner", 16)
		banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		banner.custom_minimum_size.x = width
		banner.text = "Nível %d: %s" % [int(outcome.level), str(YardBall.level_cfg(int(outcome.level)).text)]
		banner.add_theme_stylebox_override("normal", _level_box())
		body.add_child(banner)
		Haptics.success()
		_world.call("confetti", 60)
	elif bool(progress.max):
		var master := _text("ResultLevel", 16)
		master.text = str(progress.next_text)
		body.add_child(master)


## Desafio do dia: só aparece se andou nesta partida.
func _challenge_part(body: VBoxContainer, outcome: Dictionary) -> void:
	var moved: Dictionary = outcome.get("challenge", {})
	if moved.is_empty() or (int(moved.after) <= int(moved.before) and not bool(moved.done_now)):
		return
	var challenge := GameState.ball_challenge()
	var done := bool(moved.done_now)
	var line := YardBallUi.challenge_line("Desafio do dia", str(challenge.icon), int(moved.after), int(moved.need), done, 16)
	line.name = "ResultChallenge"
	body.add_child(line)


## Uma bolinha nova por vez, por cima do fim da partida.
func _next_new_ball() -> void:
	if not is_instance_valid(_card):
		return
	var old := _card.find_child("NewBallFrame", false, false)
	if old != null:
		_card.remove_child(old)
		old.queue_free()
	var result_frame := _card.find_child("BallResultFrame", false, false) as Control
	if _new_skins.is_empty():
		GameState.see_ball_skins()
		if result_frame != null:
			result_frame.show()
		return
	var id: String = _new_skins.pop_front()
	var title := id
	for skin: Dictionary in GameState.ball_skins():
		if str(skin.id) == id:
			title = str(skin.name)
	if result_frame != null:
		result_frame.hide()
	var width := FrameCard.inner_width()
	var content := YardBallUi.new_ball(id, title, width, func() -> void:
		GameState.use_ball_skin(id)
		_next_new_ball.call_deferred(), func() -> void: _next_new_ball.call_deferred())
	var frame := FrameCard.new("Bolinha nova!", _close, false)
	frame.name = "NewBallFrame"
	_card.add_child(frame)
	frame.body.add_child(content)
	content.size.x = width
	_fit_end.call_deferred(frame, content)
	Haptics.success()
	_world.call("confetti", 50)


func _level_box() -> StyleBoxFlat:
	var box := _cream_box(14, 10.0, 6.0)
	box.bg_color = Color("ffdc6a")
	return box


func _fit_end(frame: FrameCard, body: Control) -> void:
	if not is_instance_valid(frame):
		return
	var height := body.get_combined_minimum_size().y
	body.size = Vector2(body.custom_minimum_size.x, height)
	frame.fit(height)
	frame.position = Vector2(FrameCard.rest_x(), roundf((size.y - frame.size.y) * 0.5))


func _play_again() -> void:
	var next := GameState.start_yard_round("ball")
	if next.has("error"):
		Events.toast_requested.emit(str(next.error))
		return
	round_data = next
	result = {}
	if is_instance_valid(_card):
		_card.queue_free()
	_card = null
	_exit.show()
	_start_match(bool(round_data.get("tutorial", false)))


func _release_host() -> void:
	if is_instance_valid(_main) and _main.has_method("set_tabs_hidden"):
		_main.call("set_tabs_hidden", "yard_ball", false)
	_pause_screens(false)
	super._release_host()


## O jogo cobre a tela toda: as telas de trás não desenham nem animam. Sem isso o Tiro da tela inicial reagia por baixo
## e carregava uma folha de animação de 14 MB no meio da partida (uma travada).
func _pause_screens(on: bool) -> void:
	var screens := _main.get_node_or_null("Layout/Screens") as Control if is_instance_valid(_main) else null
	if screens == null:
		return
	screens.visible = not on
	screens.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


## Lições da semana: a Bolinha tem a própria aula, então o balão da casca não aparece por cima.
func tutorial_rect() -> Rect2:
	return Rect2()
