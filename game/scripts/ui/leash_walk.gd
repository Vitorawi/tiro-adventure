class_name LeashWalk
extends Control
## Passear junto (plano "Praça e mata", etapa 02): o Tiro puxa a guia, a Laís vem atrás. Segurar o dedo encurta a guia
## (o ritmo desce), soltar deixa ele ir (o ritmo sobe). Cheiro com a guia solta, susto que se segura, amigo que se
## cumprimenta. As regras (plano por semente, validação, patinhas, coragem, achados) ficam no `GameState`
## (`start_leash_walk` / `leash_walk_finish` / `cancel_leash_walk`); aqui só se joga e se monta o relatório.
## Molde do `YardPlay`: z 4 (abaixo do HUD e das abas), a linha 2 do HUD e o próprio HUD somem, aba/Esc/voltar = `cancel()`.
## Arte: ilustrações do Scenario em `ui/leash/` (Tiro de coleira, Laís, sustos, amigos, cenários em camadas, peças do ritmo).
## O cão-parceiro (`LeashBuddyDog`) ainda usa o sprite pixel do mapa (etapa 10, ver `PROVISORIOS.md`).
## Nós: `LeashBg`, `LeashStage`, `LeashTiro`, `LeashLais`, `LeashLine`, `LeashScent_<i>`, `ScareSprite`, `ScareWarn`, `CalmRing`,
## `FriendGreet`, `LeashSay`, `RhythmMeter`/`RhythmMarker`, `LeashProgress`, `LeashHint`, `LeashExit`, `LeashTutorial`, `LeashHand`.

const SOFT := CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
const YARD := "res://assets/sprites/ui/yard/"
const LEASH := "res://assets/sprites/ui/leash/"
const ROUTE_BGS := ["park_loop", "flower_street", "forest_trail", "sunset_walk", "park_lookout"]
## Comprimento do caminho em unidades de 360 px de largura e velocidade da guia curta (fração da normal).
const WORLD_LEN := 2800.0
const HOLD_SPEED := 0.6
const REDUCED_SPEED := 0.75
## Posições na tela (fração da largura): a Laís fica fixa; o Tiro anda entre "perto" e "solto".
const LAIS_X := 0.16
const TIRO_NEAR := 0.45
const TIRO_FAR := 0.72
const GROUND := 0.80
const TIRO_H := 96.0
const LAIS_H := 130.0
const FRIEND_SPEED := 22.0
## Cores provisórias por cenário: céu, morros, chão, caminho, copa das árvores.
const SCENES := {
	"park_loop": ["bfe6f5", "8fcf7a", "7bc06a", "e6d3a3", "5fae56"],
	"flower_street": ["ffe3ee", "b9dca0", "9ccf80", "f0dcc0", "e58fb0"],
	"sunset_walk": ["ffc58a", "d98a6a", "b8905a", "e0b078", "a86a4a"],
	"forest_trail": ["9ccfb4", "4f8a5a", "6a9a4e", "c9b07a", "2f6a3e"],
	"park_lookout": ["a9d7f5", "7fb7a0", "86b86a", "dfd0a0", "4f9a5a"],
}
## Disquinhos provisórios dos sustos: cor e letra (no lugar da arte da etapa 09).
const SCARES := {
	"pigeons": ["8a9bb0", "P"], "sprinkler": ["4aa3df", "R"], "branch": ["8b5a2b", "G"],
	"bike": ["e5483c", "B"], "cat": ["6b6b78", "G"], "friend_jump": ["f3a83b", "!"],
}

static var current: LeashWalk

var route := ""
var plan: Dictionary = {}
var report: Dictionary = {}
var outcome: Dictionary = {}
var manual := false
var progress := 0.0
var rhythm := 0.5
var holding := false
var state := "walk"  # walk | sniff | sulk | frozen | tutorial | ending | done
var finished := false

var _rules: Dictionary
var _texts: Dictionary
var _block: Dictionary
var _events: Array = []
var _duration := 50.0
var _next := 0
var _warned: Dictionary = {}
var _resolved: Dictionary = {}
var _sniffed: Array[int] = []
var _held: Array[int] = []
var _calmed: Array[int] = []
var _greeted: Array[String] = []
var _green_time := 0.0
var _rhythm_time := 0.0
var _elapsed := 0.0
var _time := 0.0
var _above := 0.0
var _below := 0.0
var _sniff_left := 0.0
var _calm_t := 0.0
var _frozen_index := -1
var _hop_until := -1.0
var _trip_until := -1.0  # a Laís tropeça de leve no puxão
var _meet_id := ""
var _meet_until := -1.0  # Pipoca e Tiro se cheirando depois de acalmar
var _say_until := -1.0
var _end_t := 0.0
var _phase := 0.0
var _tiro_x := TIRO_NEAR
var _pointer := -2
var _finger := Vector2.ZERO
var _friend_touch := false
var _tex: Dictionary = {}
var _main: Node
# Tutorial do primeiro passeio (`leash.json → tutorial`): passo pausa o jogo e espera a ação.
var _tutorial := false
var _tut_step := 0
var _tut_wait := ""
var _tut_shown: Dictionary = {}
var _tut_since := 0.0

var _bg: Control
var _stage: Control
var _tiro: Control
var _lais: Control
var _line: Line2D
var _scare: Control
var _warn: Control
var _ring: Control
var _friend: Control
var _buddy: Control  # amigo-parceiro andando ao lado do Tiro (passeio em dupla)
var _meter: Control
var _marker: Control
var _track: Control
var _hint: Label
var _say: Control
var confirming := false  # a confirmação do Terminar está aberta: o passeio fica parado
var _confirm: Control
var _finish: Button  # "Terminar": encerra no meio, valendo o trecho andado (no primeiro passeio vira "Pular")
var _skip: Button
var _tut_panel: Control
var _tut_label: Label
var _tut_button: Button
var _hand: TextureRect
var _scents: Array[Control] = []


# --- Abrir / fechar ------------------------------------------------------------------------------------------------

## A rodada que está na tela (ou null). Os testes `-s` leem por aqui (não referenciam o tipo).
static func running() -> LeashWalk:
	return current if is_instance_valid(current) else null


## Abre pelo painel Passeios, pelo "Ir" da missão ou pelo DEV. Erro do motor (cansado, dormindo, bloqueado): aviso e não abre.
static func start(route_id: String, buddy: String = "") -> LeashWalk:
	var host := GameState.get_tree().root.get_node_or_null("Main")
	return open(host if host != null else GameState.get_tree().root, route_id, {"buddy": buddy})


static func open(host: Node, route_id: String, options: Dictionary = {}) -> LeashWalk:
	if is_instance_valid(current):
		return null
	WalksUi.focus_route = ""
	var plan_data := GameState.start_leash_walk(route_id, str(options.get("buddy", "")))
	if plan_data.has("error"):
		Events.toast_requested.emit(str(plan_data.error))
		return null
	Events.sheet_close_requested.emit()
	var game := LeashWalk.new()
	game.route = route_id
	game.plan = plan_data
	game.manual = bool(options.get("manual", false))
	game.name = "LeashWalk"
	current = game
	host.add_child(game)
	return game


func _ready() -> void:
	_rules = Database.leash
	_texts = _rules.get("texts", {})
	_block = GameState.walk_def(route).get("leash", {})
	_events = plan.get("events", [])
	_duration = float(plan.get("duration", _rules.get("duration", 50)))
	rhythm = float(_rules.rhythm.start)
	_tutorial = bool(plan.get("tutorial", false))
	_tut_step = GameState.park.leash_tutorial if _tutorial else 5
	_build()
	set_process(not manual)
	set_process_input(true)
	set_process_unhandled_key_input(true)
	_layout()
	_refresh_hud()
	if _tutorial:
		_tutorial_check()


## Sair pela aba, pelo Esc ou pelo voltar do celular (não há botão Sair): devolve a energia, nada se perde e nada conta.
func cancel() -> void:
	_close()


func _close() -> void:
	if not finished:
		GameState.cancel_leash_walk(str(plan.get("id", "")))
	_release_host()
	current = null
	hide()
	queue_free()


func _exit_tree() -> void:
	if not finished and not plan.is_empty():
		GameState.cancel_leash_walk(str(plan.get("id", "")))
	_release_host()
	if current == self:
		current = null


func _release_host() -> void:
	if is_instance_valid(_main) and _main.has_method("set_row2_blocker"):
		_main.call("set_row2_blocker", "leash_walk", false)
		if _main.has_method("set_hud_hidden"):
			_main.call("set_hud_hidden", "leash_walk", false)
	_main = null


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		_close()


# --- Montagem ------------------------------------------------------------------------------------------------------

func _k() -> float:
	return maxf(size.x, 1.0) / 360.0


func _tab_top() -> float:
	return size.y - roundf(maxf(size.x, 1.0) * 311.0 / 1080.0)


func _build() -> void:
	z_index = 4
	z_as_relative = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg = _node("LeashBg", self)
	_bg.draw.connect(_draw_bg)
	_stage = _node("LeashStage", self)
	_stage.clip_contents = true
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in _events.size():
		var scent: Control = null
		if str(_events[i].kind) == "scent":
			scent = _node("LeashScent_%d" % i, _stage)
			scent.draw.connect(_draw_scent.bind(i))
		_scents.append(scent)
	if not (plan.get("buddy", {}) as Dictionary).is_empty():
		_buddy = _node("LeashBuddyDog", _stage)
		_buddy.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_buddy.set_meta("id", str(plan.buddy.id))
		_buddy.draw.connect(_draw_buddy)
	_friend = _node("FriendGreet", _stage)
	_friend.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_friend.hide()
	_friend.draw.connect(_draw_friend)
	_scare = _node("ScareSprite", _stage)
	_scare.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_scare.hide()
	_scare.draw.connect(_draw_scare)
	_lais = _node("LeashLais", _stage)
	_lais.draw.connect(_draw_lais)
	_line = Line2D.new()
	_line.name = "LeashLine"
	_line.width = 3.0
	_line.default_color = Color("7a4a24")
	_line.antialiased = true
	_stage.add_child(_line)
	_tiro = _node("LeashTiro", _stage)
	_tiro.draw.connect(_draw_tiro)
	_ring = _node("CalmRing", _stage)
	_ring.draw.connect(_draw_ring)
	_ring.hide()
	_warn = _node("ScareWarn", _stage)
	_warn.draw.connect(_draw_warn)
	_warn.hide()
	_say = FrameCard.pill("", null, "neutral", "LeashSay", Callable(), 16)
	_say.hide()
	_stage.add_child(_say)
	_track = _node("LeashProgress", self)
	_track.draw.connect(_draw_track)
	_meter = _node("RhythmMeter", self)
	_meter.draw.connect(_draw_meter)
	_marker = _node("RhythmMarker", _meter)
	_marker.draw.connect(_draw_marker)
	_hint = StepCardUi.wood("", 17, Palette.WOOD_CREAM)
	_hint.name = "LeashHint"
	_hint.theme = HomeUi.theme(17, Palette.WOOD_CREAM, Palette.WOOD_INK, 5)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_hint)
	_finish = FrameCard.button(str(_texts.get("finish", "Terminar")), "yellow", 132.0, "LeashFinish", finish_early)
	add_child(_finish)
	_skip = FrameCard.button(str(_texts.get("skip", "Pular")), "yellow", 132.0, "LeashSkip", skip)
	add_child(_skip)
	_build_tutorial()
	resized.connect(_layout)
	var host := get_parent()
	if host != null and host.has_method("set_row2_blocker"):
		_main = host
		host.call("set_row2_blocker", "leash_walk", true)
		if host.has_method("set_hud_hidden"):
			host.call("set_hud_hidden", "leash_walk", true)


func _node(node_name: String, parent: Node) -> Control:
	var node := Control.new()
	node.name = node_name
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.texture_filter = SOFT
	parent.add_child(node)
	return node


func _build_tutorial() -> void:
	_tut_panel = FrameCard.card_panel("LeashTutorial")
	_tut_panel.hide()
	_tut_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tut_panel)
	var face := TextureRect.new()
	face.name = "TutorialFace"
	face.texture = ProgressionUi.npc_portrait("lais")
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.texture_filter = UiKit.filter_for(face.texture)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tut_panel.add_child(face)
	_tut_label = StepCardUi.wood("", 17)
	_tut_label.name = "TutorialText"
	_tut_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tut_panel.add_child(_tut_label)
	_tut_button = FrameCard.button("Vamos!", "green", 120.0, "LeashTutorialNext", func() -> void: _tutorial_next())
	_tut_button.hide()
	add_child(_tut_button)
	_hand = TextureRect.new()
	_hand.name = "LeashHand"
	_hand.texture = _yard_tex("hand")
	_hand.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hand.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_hand.texture_filter = SOFT
	_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand.hide()
	add_child(_hand)


func _layout() -> void:
	if _stage == null:
		return
	var k := _k()
	var top := Hud.ROW1_TOP
	_track.position = Vector2(12.0 * k, top + 4.0)
	_track.size = Vector2(size.x - _track.position.x - 14.0 * k, 32.0)
	_meter.position = Vector2(14.0 * k, top + 52.0)
	_meter.size = Vector2(size.x - 28.0 * k, 28.0)
	_marker.size = Vector2(18.0, 38.0)
	var stage_top := top + 92.0
	_stage.position = Vector2(0.0, stage_top)
	_stage.size = Vector2(size.x, maxf(_tab_top() - stage_top, 120.0))
	_hint.size = Vector2(size.x - 24.0 * k, 28.0)
	_hint.position = Vector2(12.0 * k, _tab_top() - 100.0)
	for end_button: Button in [_finish, _skip]:
		end_button.reset_size()
		end_button.position = Vector2((size.x - end_button.size.x) * 0.5, _tab_top() - 8.0 - end_button.size.y - 4.0)
	var panel_w := size.x - 24.0 * k
	_tut_panel.size = Vector2(panel_w, 84.0)
	_tut_panel.position = Vector2(12.0 * k, stage_top + 10.0)
	var face := _tut_panel.get_node("TutorialFace") as Control
	face.position = Vector2(8, 10)
	face.size = Vector2(64, 64)
	_tut_label.position = Vector2(82, 6)
	_tut_label.size = Vector2(panel_w - 94.0, 72)
	_tut_button.reset_size()
	_tut_button.position = Vector2((size.x - _tut_button.size.x) * 0.5, _tut_panel.position.y + 92.0)
	_hand.size = Vector2(52.0, 52.0 * 150.0 / 114.0)
	_bg.queue_redraw()
	_layout_actors()


# --- Entrada -------------------------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if finished or state == "done" or confirming:
		return
	var point := Vector2.ZERO
	var pressed := false
	var released := false
	var pointer := -2
	var drag := false
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		point = touch.position
		pointer = touch.index
		pressed = touch.pressed
		released = not touch.pressed
	elif event is InputEventScreenDrag:
		var move := event as InputEventScreenDrag
		point = move.position
		pointer = move.index
		drag = true
	elif event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.button_index != MOUSE_BUTTON_LEFT:
			return
		point = click.position
		pointer = -1
		pressed = click.pressed
		released = not click.pressed
	elif event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if not holding or _pointer != -1:
			return
		point = motion.position
		pointer = -1
		drag = true
	else:
		return
	if drag:
		if holding and pointer == _pointer:
			_finger = point
		return
	if pressed:
		if holding or _over_button(point):
			return
		_press(point, pointer)
	elif released and holding and pointer == _pointer:
		_release()


func _over_button(point: Vector2) -> bool:
	for button: Control in [_tut_button, _finish, _skip]:
		if button != null and button.is_visible_in_tree() and button.get_global_rect().has_point(point):
			return true
	return false


func _press(point: Vector2, pointer: int) -> void:
	holding = true
	_pointer = pointer
	_finger = point
	_friend_touch = _friend.visible and _friend.get_global_rect().grow(14.0).has_point(point)
	if _tut_wait == "hold":
		_tutorial_done(1)
	elif _tut_wait == "scare":
		_tutorial_resume()


func _release() -> void:
	holding = false
	_pointer = -2
	_calm_t = 0.0
	if _tut_wait == "release":
		_tutorial_done(2)
	elif _tut_wait == "scent":
		_tutorial_resume()


## Retângulo do Tiro na tela (o toque que acalma tem de cair aqui).
func tiro_rect() -> Rect2:
	return _tiro.get_global_rect()


func meter_rect() -> Rect2:
	return _meter.get_global_rect()


# --- Passo do jogo -------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	tick(delta)


## Um passo do jogo. Os testes chamam direto com passos curtos (o `_process` fica desligado com `manual`).
func tick(delta: float) -> void:
	if finished or confirming:
		return
	_time += delta
	_phase += delta * (5.0 + 9.0 * rhythm) * (0.0 if state in ["sulk", "frozen", "tutorial"] else 1.0)
	_tut_hold()
	match state:
		"walk": _tick_walk(delta)
		"sniff":
			_elapsed += delta
			_sniff_left -= delta
			if _sniff_left <= 0.0:
				state = "walk"
		"sulk":
			_elapsed += delta
			if not holding:
				state = "walk"
				rhythm = maxf(rhythm, float(_rules.rhythm.green[0]) + 0.05)
		"frozen": _tick_frozen(delta)
		"tutorial": _tick_tutorial()
		"ending": _tick_ending(delta)
	_follow(delta)
	_layout_actors()
	_refresh_hud()
	_queue_draws()


## Passo do tutorial pausado: o balão fica pelo menos um instante; "cheirar" segue com o dedo solto, "susto" com ele segurando.
func _tick_tutorial() -> void:
	if _time - _tut_since < 0.9:
		return
	if _tut_wait == "scent" and not holding:
		_tutorial_resume()
	elif _tut_wait == "scare" and holding:
		_tutorial_resume()


func _tick_walk(delta: float) -> void:
	_elapsed += delta
	var rhythm_rules: Dictionary = _rules.rhythm
	var green: Array = rhythm_rules.green
	var floor_value := float(_rules.get("tutorial", {}).get("meter_floor", 0.0)) if _tutorial else 0.0
	if holding:
		rhythm = maxf(floor_value, rhythm - float(rhythm_rules.fall) * delta)
	else:
		rhythm = minf(1.0, rhythm + float(rhythm_rules.rise) * delta)
	_rhythm_time += delta
	if rhythm >= float(green[0]) and rhythm <= float(green[1]):
		_green_time += delta
	# Arrancada: ritmo alto demais por muito tempo. Emburrado: baixo demais; ele senta até soltar.
	if rhythm > float(green[1]):
		_above += delta
		if _above >= float(rhythm_rules.pull_after):
			_above = 0.0
			rhythm = 0.6
			_hop_until = _time + 0.5
			_trip_until = _time + 0.6
	else:
		_above = 0.0
	if rhythm < float(green[0]) and not _tutorial:
		_below += delta
		if _below >= float(rhythm_rules.sulk_after):
			_below = 0.0
			state = "sulk"
			return
	else:
		_below = 0.0
	var speed := 1.0 / _duration
	speed *= HOLD_SPEED if holding else 1.0
	speed *= REDUCED_SPEED if Motion.reduced else 1.0
	progress = minf(1.0, progress + speed * delta)
	_advance_events()
	if progress >= 1.0 and state == "walk":
		_begin_ending()


func _advance_events() -> void:
	while _next < _events.size() and state == "walk":
		var event: Dictionary = _events[_next]
		var t := float(event.t)
		var kind := str(event.kind)
		if kind in ["scare", "story"] and not _warned.has(_next) and progress * _duration >= t * _duration - _warn_seconds():
			_warned[_next] = true
			if _tutorial and _tut_step <= 3 and kind == "scare":
				_tutorial_show("scare", "scare")
				return
		if kind == "scent" and _tutorial and _tut_step <= 2 and progress >= t - 0.04 and _tut_wait == "" and not _tut_shown.has("scent"):
			_tutorial_show("scent", "scent")
			return
		if progress < t:
			break
		_resolve(_next, event)
		_next += 1


func _resolve(index: int, event: Dictionary) -> void:
	_resolved[index] = true
	match str(event.kind):
		"scent":
			var near := rhythm >= float(_rules.sniff_min)
			if _tutorial and not near:
				rhythm = float(_rules.sniff_min) + 0.1
				near = true
			if near:
				state = "sniff"
				_sniff_left = float(_rules.sniff_seconds)
				_sniffed.append(index)
				if _tutorial and _tut_step <= 2:
					GameState.advance_leash_tutorial(3)
					_tut_step = 3
		"scare", "story":
			_resolve_scare(index, event)
		"friend":
			var id := str(event.id)
			var in_green := rhythm >= float(_rules.rhythm.green[0]) and rhythm <= float(_rules.rhythm.green[1])
			if in_green or _friend_touch:
				_greeted.append(id)
				_pop(_friend_name(id), "gold")
				_say_text(str(GameState.friend_def(id).get("greet", "")))
				_hop_until = _time + 0.4


func _resolve_scare(index: int, event: Dictionary) -> void:
	var forced := bool(event.get("forced_calm", false))
	if holding and not forced:
		if str(event.kind) == "scare":
			_held.append(index)
			_pop("+1", "ok")
		else:
			_calmed.append(index)
		_say_text(str(_texts.get("say_held", "Calma, Tiro")))
		_tutorial_scare_done(true)
		return
	state = "frozen"
	_frozen_index = index
	_calm_t = 0.0
	var story_say := str((_texts.get("story_say", {}) as Dictionary).get(str(event.get("id", "")), ""))
	_say_text(story_say if str(event.kind) == "story" and story_say != "" else str(_texts.get("scared", "Ele se assustou!")))
	_tutorial_scare_done(false)


func _tick_frozen(delta: float) -> void:
	_elapsed += delta
	# Só o dedo em cima do Tiro acalma; soltar ou sair de cima zera.
	if holding and tiro_rect().grow(6.0).has_point(_finger):
		_calm_t += delta
	else:
		_calm_t = 0.0
	if _calm_t >= float(_rules.calm_seconds):
		var event: Dictionary = _events[_frozen_index]
		_calmed.append(_frozen_index)
		_pop("+1", "ok")
		_say_text(str(_texts.get("say_calm", "Pronto, pronto")))
		if str(event.kind) == "story" and str(event.get("friend", "")) != "" and GameState.friend_unlocked(str(event.friend)):
			var friend_id := str(event.friend)
			if friend_id not in _greeted:
				_greeted.append(friend_id)
			_meet_until = _time + 1.8
			_meet_id = friend_id
			_say_text(str(GameState.friend_def(friend_id).get("greet", "")))
		_frozen_index = -1
		_calm_t = 0.0
		state = "walk"


func _begin_ending() -> void:
	state = "ending"
	_end_t = 0.0
	if _tutorial and _tut_step <= 4:
		_tutorial_show("end", "end")


func _tick_ending(delta: float) -> void:
	if _tut_wait == "end":
		return
	_end_t += delta
	if _end_t >= 1.0:
		complete()


## "Terminar": pede a confirmação (diz o que se perde) e, só se ele confirmar, encerra o passeio valendo o trecho andado.
func finish_early() -> void:
	if finished or state == "ending" or _tutorial or confirming:
		return
	_open_confirm()


## Texto da confirmação: o que ele ganha andando só `progress` do caminho.
func confirm_text() -> String:
	var early_rules: Dictionary = _rules.get("early", {})
	if progress < float(early_rules.get("min", 0.2)):
		return str(_texts.get("confirm_short", ""))
	var text := str(_texts.get("confirm_body", "")) % roundi(progress * 100.0)
	if progress < float(early_rules.get("full_courage_from", 0.5)):
		text += " " + str(_texts.get("confirm_courage", ""))
	return text


func _open_confirm() -> void:
	confirming = true
	holding = false
	_pointer = -2
	_confirm = Control.new()
	_confirm.name = "LeashConfirm"
	_confirm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_confirm)
	FrameCard.dim(_confirm)
	var k := _k()
	var width := minf(size.x - 32.0 * k, 330.0)
	var card := FrameCard.card_panel("ConfirmCard")
	_confirm.add_child(card)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.position = Vector2(16, 14)
	card.add_child(body)
	var title := StepCardUi.wood(str(_texts.get("confirm_title", "")), 20)
	title.name = "ConfirmTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(title)
	var label := StepCardUi.wood(confirm_text(), 16)
	label.name = "ConfirmText"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(width - 32.0, 0)
	body.add_child(label)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	body.add_child(row)
	row.add_child(FrameCard.button(str(_texts.get("confirm_keep", "Continuar")), "green", 120.0, "ConfirmKeep", _close_confirm))
	row.add_child(FrameCard.button(str(_texts.get("finish", "Terminar")), "yellow", 120.0, "ConfirmEnd", _confirm_end))
	body.size = Vector2(width - 32.0, 0)
	card.size = Vector2(width, 0)
	_place_confirm.call_deferred(card, body)


func _place_confirm(card: Control, body: Control) -> void:
	if not is_instance_valid(card) or not is_instance_valid(body):
		return
	body.size = Vector2(card.size.x - 32.0, body.get_combined_minimum_size().y)
	card.size = Vector2(card.size.x, body.size.y + 28.0)
	card.position = ((size - card.size) * 0.5).round()


func _close_confirm() -> void:
	confirming = false
	if is_instance_valid(_confirm):
		_confirm.queue_free()
	_confirm = null


func _confirm_end() -> void:
	_close_confirm()
	if progress < float(_rules.get("early", {}).get("min", 0.2)):
		Events.toast_requested.emit(str(_texts.get("finish_short", "")))
		_close()
		return
	complete(true)


## "Pular" (só no primeiro passeio): a Praça abre do mesmo jeito, sem prêmio.
func skip() -> void:
	if finished or not _tutorial:
		return
	outcome = GameState.skip_leash_walk(str(plan.id))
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


## Monta o relatório e entrega ao `GameState`. Erro (não deveria): aviso e a rodada é desfeita (energia devolvida).
func complete(early: bool = false) -> void:
	if finished:
		return
	var ratio := 0.0 if _rhythm_time <= 0.0 else clampf(_green_time / _rhythm_time, 0.0, 1.0)
	report = {"elapsed": _elapsed, "green_ratio": ratio, "sniffed": _sniffed.duplicate(), "held": _held.duplicate(),
			"calmed": _calmed.duplicate(), "greeted": _greeted.duplicate()}
	if early:
		report["early"] = true
		report["progress"] = clampf(progress, 0.0, 1.0)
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


func _follow(delta: float) -> void:
	var target := TIRO_NEAR + (TIRO_FAR - TIRO_NEAR) * clampf(rhythm, 0.0, 1.0)
	if state == "frozen":
		target = LAIS_X + 0.13
	elif state == "ending":
		target = 0.62
	_tiro_x = lerpf(_tiro_x, target, clampf(delta * (3.0 if state != "frozen" else 6.0), 0.0, 1.0)) if not Motion.reduced else target


# --- Tutorial ------------------------------------------------------------------------------------------------------

## Passos 0 e 1 abrem sozinhos no começo; os demais quando o caminho chega neles.
func _tutorial_check() -> void:
	if _tut_step <= 0:
		_tutorial_show("hold", "hold")
	elif _tut_step <= 1:
		_tutorial_show("release", "release")


func _tutorial_show(text_key: String, wait: String) -> void:
	_tut_shown[text_key] = true
	_tut_since = _time
	_tut_wait = wait
	state = "tutorial" if state != "ending" else "ending"
	_tut_label.text = str(_texts.get("tutorial", {}).get(text_key, ""))
	_tut_panel.show()
	_tut_button.visible = wait == "end"
	_hand.visible = wait != "end"
	if not Motion.reduced and _hand.visible:
		_hand.pivot_offset = _hand.size * 0.5
		var tween := _hand.create_tween().set_loops()
		tween.tween_property(_hand, "scale", Vector2(0.86, 0.86), 0.5)
		tween.tween_property(_hand, "scale", Vector2.ONE, 0.5)
	_layout_hand()


func _layout_hand() -> void:
	var k := _k()
	var at := Vector2(size.x * 0.5, _stage.position.y + _stage.size.y * 0.55)
	if _tut_wait in ["scent", "release"]:
		at.y += 30.0 * k
	_hand.position = at - Vector2(_hand.size.x * 0.3, 0.0)


## Sai do estado pausado do tutorial e segue o jogo.
func _tutorial_resume() -> void:
	_tut_wait = ""
	_tut_panel.hide()
	_hand.hide()
	_hand.scale = Vector2.ONE
	if state == "tutorial":
		state = "walk"


func _tutorial_done(next_step: int) -> void:
	GameState.advance_leash_tutorial(next_step)
	_tut_step = maxi(_tut_step, next_step)
	_tutorial_resume()
	if next_step == 1 and _tut_step <= 1:
		_tutorial_show("release", "release")


func _tutorial_next() -> void:
	if _tut_wait == "end":
		_tutorial_resume()
		state = "ending"
		_end_t = 1.0
		GameState.advance_leash_tutorial(5)


func _tutorial_scare_done(held: bool) -> void:
	if not _tutorial:
		return
	if _tut_step <= 3:
		GameState.advance_leash_tutorial(4)
		_tut_step = 4
	if not held:
		_tut_label.text = str(_texts.get("tutorial", {}).get("scare_missed", ""))
		_tut_panel.show()
		_tut_wait = "calm_hint"


## No passo do susto o jogo só segue com o dedo segurando; o aviso de "acalmar" some quando ele acalma.
func _tut_hold() -> void:
	if not _tutorial:
		return
	if _tut_wait == "calm_hint" and state != "frozen":
		_tut_wait = ""
		_tut_panel.hide()


# --- Texto, estalos e desenho --------------------------------------------------------------------------------------

func _say_text(text: String) -> void:
	if text == "":
		return
	var label := _say.find_child("Text", true, false) as Label
	if label != null:
		label.text = text
	_say.show()
	_say.reset_size()
	_say_until = _time + 1.4


func _pop(text: String, kind: String) -> void:
	var pill := FrameCard.pill(text, null, kind, "LeashPop", Callable(), 16)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(pill)
	pill.reset_size()
	pill.position = _tiro.position + Vector2(_tiro.size.x * 0.2, -18.0)
	if Motion.reduced:
		get_tree().create_timer(1.0).timeout.connect(pill.queue_free)
		return
	var tween := pill.create_tween().set_parallel(true)
	tween.tween_property(pill, "position:y", pill.position.y - 50.0, 0.9)
	tween.tween_property(pill, "modulate:a", 0.0, 0.9).set_delay(0.4)
	tween.chain().tween_callback(pill.queue_free)


func _friend_name(id: String) -> String:
	return str(Database.friends.get("friends", {}).get(id, {}).get("name", id.capitalize()))


func _yard_tex(file: String) -> Texture2D:
	return _any_tex(YARD + file + ".png")


## Quadro de `ui/leash/<nome>.png` (cache; nulo se faltar).
func _leash_tex(file: String) -> Texture2D:
	var path := LEASH + file + ".png"
	if not _tex.has(path) and not ResourceLoader.exists(path):
		return null
	return _any_tex(path)


## Cenário: `bg_<rota>_far.webp` e `_ground.webp` (emenda pronta) e, na praça, a camada do meio `.png`.
func _bg_tex(route_key: String, layer: String, ext: String = "webp") -> Texture2D:
	var path := LEASH + "bg_%s_%s.%s" % [route_key, layer, ext]
	if not _tex.has(path) and not ResourceLoader.exists(path):
		return null
	return _any_tex(path)


## Desenha `tex` dentro de `node` sem distorcer: encostada embaixo, centrada; `flip` espelha (olha para a esquerda).
func _blit(node: Control, tex: Texture2D, flip: bool = false) -> void:
	if tex == null:
		return
	var box := node.size
	var s := minf(box.x / tex.get_width(), box.y / tex.get_height())
	var size := Vector2(tex.get_width(), tex.get_height()) * s
	var rect := Rect2(Vector2((box.x - size.x) * 0.5, box.y - size.y), size)
	if flip:
		node.draw_set_transform(Vector2(rect.position.x * 2.0 + rect.size.x, 0.0), 0.0, Vector2(-1, 1))
	node.draw_texture_rect(tex, rect, false)
	node.draw_set_transform(Vector2.ZERO)


## Um enfeite de altura `height` com o pé em `foot`.
func _blit_at(node: Control, tex: Texture2D, foot: Vector2, height: float) -> void:
	if tex == null:
		return
	var width := height * tex.get_width() / tex.get_height()
	node.draw_texture_rect(tex, Rect2(foot - Vector2(width * 0.5, height), Vector2(width, height)), false)


func _any_tex(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load(path) as Texture2D
	return _tex[path]


func _event_x(event: Dictionary) -> float:
	return float(event.t) * WORLD_LEN


## Posição na tela (px do palco) de um ponto do mundo (unidades de 360).
func _screen_x(world_x: float) -> float:
	return _tiro_x * _stage.size.x + (world_x - progress * WORLD_LEN) * _k()


func _ground_y() -> float:
	return _stage.size.y * GROUND


func _layout_actors() -> void:
	if _stage == null:
		return
	var k := _k()
	var ground := _ground_y()
	var lais_h := LAIS_H * k
	var lais_tex := _leash_tex("lais_walk_0")
	var lais_w := lais_h * lais_tex.get_width() / lais_tex.get_height()
	var lais_foot := Vector2(LAIS_X * _stage.size.x, ground + 6.0 * k)
	var bob := 0.0 if Motion.reduced or state in ["frozen", "sulk", "tutorial", "ending"] else absf(sin(_phase * 1.4)) * 3.0 * k
	_lais.size = Vector2(lais_w, lais_h)
	_lais.position = lais_foot - Vector2(lais_w * 0.5, lais_h + bob)
	var tex := _tiro_frame()
	var height := TIRO_H * k * (1.18 if state == "frozen" else 1.0)
	var width := height * tex.get_width() / tex.get_height()
	var hop := 0.0
	if _time < _hop_until:
		hop = sin(clampf((_hop_until - _time) / 0.5, 0.0, 1.0) * PI) * 16.0 * k
	var foot := Vector2(_tiro_x * _stage.size.x, ground + 10.0 * k - hop)
	if state == "frozen" and not Motion.reduced:
		foot.x += sin(_time * 38.0) * 1.6 * k
	_tiro.size = Vector2(width, height)
	_tiro.position = foot - Vector2(width * 0.5, height)
	# Guia: da mão da Laís à coleira; barriguda quando ele está perto, esticada quando solto.
	var from := _lais.position + Vector2(lais_w * 0.78, lais_h * 0.52)
	var to := _tiro.position + Vector2(width * (0.30 if state != "frozen" else 0.5), height * 0.42)
	var pts := PackedVector2Array()
	var steps := 1 if Motion.reduced else 14
	var slack := clampf(1.0 - from.distance_to(to) / (190.0 * k), 0.0, 1.0)
	for i in range(steps + 1):
		var u := float(i) / float(steps)
		var p := from.lerp(to, u)
		if steps > 1:
			p.y += sin(u * PI) * slack * 38.0 * k
		pts.append(p)
	_line.points = pts
	_line.width = 3.0 * k
	_layout_events(k, ground)
	_layout_overlays(k)


func _layout_events(k: float, ground: float) -> void:
	for i in _events.size():
		var event: Dictionary = _events[i]
		var x := _screen_x(_event_x(event))
		match str(event.kind):
			"scent":
				var scent := _scents[i]
				scent.size = Vector2(46.0 * k, 26.0 * k)
				scent.position = Vector2(x - scent.size.x * 0.5, ground + 4.0 * k)
				scent.visible = x > -60.0 * k and x < _stage.size.x + 60.0 * k and not _sniffed.has(i)
				scent.modulate.a = 0.35 if i < _next and not _sniffed.has(i) else 1.0
			"friend":
				var t := float(event.t)
				var fx := _screen_x(_event_x(event) + (t - progress) * _duration * FRIEND_SPEED)
				_friend.size = Vector2(150.0 * k, 100.0 * k)
				_friend.position = Vector2(fx - _friend.size.x * 0.5, ground + 10.0 * k - _friend.size.y)
				_friend.visible = fx > -80.0 * k and fx < _stage.size.x + 80.0 * k
				_friend.set_meta("id", str(event.id))
			_:
				pass
	_layout_scare(k, ground)
	_layout_buddy(k, ground)
	_friend.visible = _friend.visible and _has_friend()


## O susto que está avisando (ou o que ele fugiu e segue à vista até acalmar): sprite + balão "!".
func _layout_scare(k: float, ground: float) -> void:
	var shown := -1
	for i in _events.size():
		if str(_events[i].kind) in ["scare", "story"] and _warned.has(i) and not _resolved.has(i):
			shown = i
			break
	if shown < 0 and state == "frozen":
		shown = _frozen_index
	if shown < 0 and _time < _meet_until and _meet_id != "":
		# Depois de acalmar, o amigo fica ao lado do Tiro, os dois se cheirando.
		_scare.size = Vector2(140.0 * k, 96.0 * k)
		_scare.position = _tiro.position + Vector2(_tiro.size.x * 0.75, _tiro.size.y - _scare.size.y + 6.0 * k)
		_scare.set_meta("id", "friend_meet")
		_scare.show()
		_warn.hide()
		return
	if shown < 0:
		_scare.hide()
		_warn.hide()
		return
	var event: Dictionary = _events[shown]
	var remaining := (float(event.t) - progress) * _duration
	var slide := clampf(remaining / _warn_seconds(), 0.0, 1.0) * 70.0 * k
	_scare.size = Vector2(140.0 * k, 100.0 * k)
	_scare.position = Vector2(_screen_x(_event_x(event)) + slide - _scare.size.x * 0.5, ground + 14.0 * k - _scare.size.y)
	if _scare_id(event) == "friend_jump" and state != "frozen" and not Motion.reduced:
		# A Pipoca vem pulando e, no susto, cai em cima do Tiro.
		_scare.position.y -= absf(sin(_time * 11.0)) * 18.0 * k * clampf(slide / (70.0 * k), 0.2, 1.0)
	_scare.set_meta("id", _scare_id(event))
	_scare.set_meta("frame", 1 if state == "frozen" or remaining <= 0.0 else 0)
	_scare.show()
	_warn.size = Vector2(44.0 * k, 38.0 * k)
	_warn.position = _scare.position + Vector2(_scare.size.x * 0.5 - _warn.size.x * 0.5, -_warn.size.y + 14.0 * k)
	_warn.visible = state != "frozen"


## Segundos de aviso do susto: o da regra, ou mais longo com o Bolota (`longer_warn`).
func _warn_seconds() -> float:
	return float(plan.get("warn_seconds", _rules.warn_seconds))


func _layout_buddy(k: float, ground: float) -> void:
	if _buddy == null:
		return
	var s := 2.4 * k
	_buddy.size = Vector2(64.0 * s, 64.0 * s)
	var bob := 0.0 if Motion.reduced or state in ["frozen", "sulk", "tutorial", "ending"] else absf(sin(_phase * 1.4 + 1.0)) * 4.0 * k
	var foot_x := _tiro_x * _stage.size.x - 62.0 * k
	_buddy.position = Vector2(foot_x - _buddy.size.x * 0.5, ground + 12.0 * k - _buddy.size.y - bob)


func _draw_buddy() -> void:
	var id := str(_buddy.get_meta("id", ""))
	for side: String in ["east", "west"]:
		var path := "res://assets/sprites/characters/dog_%s/rotations/%s.png" % [id, side]
		if ResourceLoader.exists(path):
			_buddy.draw_texture_rect(_any_tex(path), Rect2(Vector2.ZERO, _buddy.size), false)
			return


func _has_friend() -> bool:
	for event: Dictionary in _events:
		if str(event.kind) == "friend":
			return true
	return false


func _scare_id(event: Dictionary) -> String:
	return str(event.get("scare", "")) if str(event.kind) == "story" else str(event.id)


func _layout_overlays(k: float) -> void:
	_ring.visible = state == "frozen"
	if _ring.visible:
		var diameter := maxf(_tiro.size.x, _tiro.size.y) + 28.0 * k
		_ring.size = Vector2(diameter, diameter)
		_ring.position = _tiro.position + _tiro.size * 0.5 - _ring.size * 0.5
	if _say.visible:
		if _time > _say_until:
			_say.hide()
		else:
			_say.reset_size()
			_say.position = Vector2(clampf(_tiro.position.x - 20.0 * k, 8.0, _stage.size.x - _say.size.x - 8.0), _tiro.position.y - _say.size.y - 8.0 * k)
	_layout_hand()


func _tiro_frame() -> Texture2D:
	var alt := 0 if Motion.reduced else 1
	match state:
		"frozen": return _leash_tex("tiro_scared_%d" % ((int(_time * 6.0) % 2) * alt))
		"sniff": return _leash_tex("tiro_sniff_%d" % ((int(_time * 4.0) % 2) * alt))
		"sulk": return _leash_tex("tiro_sulk")
		"ending": return _leash_tex("tiro_proud")
		"tutorial": return _leash_tex("tiro_walk_0")
	if _meet_id != "" and _time < _meet_until:
		return _leash_tex("tiro_greet_%d" % ((int(_time * 5.0) % 2) * alt))
	if rhythm > float(_rules.rhythm.green[1]):
		return _leash_tex("tiro_pull_%d" % (int(_phase) % 2))
	return _leash_tex("tiro_walk_%d" % (int(_phase) % 6))


func _refresh_hud() -> void:
	var texts := _texts
	var rules_green: Array = _rules.rhythm.green
	var message := str(texts.get("hint_ok", ""))
	match state:
		"frozen":
			message = str(texts.get("hint_calm", ""))
			if _frozen_index >= 0 and str(_events[_frozen_index].kind) == "story":
				message = str((texts.get("story_hint", {}) as Dictionary).get(str(_events[_frozen_index].get("id", "")), message))
		"sniff": message = str(texts.get("hint_sniff", ""))
		"sulk": message = str(texts.get("hint_sulk", ""))
		_:
			if rhythm > float(rules_green[1]):
				message = str(texts.get("hint_hold", ""))
			elif rhythm < float(rules_green[0]):
				message = str(texts.get("hint_release", ""))
	if _tut_wait != "" and _tut_wait != "calm_hint":
		message = ""
	_hint.text = message
	var open_end := state not in ["ending", "done"] and not finished
	_finish.visible = open_end and not _tutorial
	_skip.visible = open_end and _tutorial
	_marker.position = Vector2(clampf(rhythm, 0.0, 1.0) * _meter.size.x - _marker.size.x * 0.5, -5.0)


func _queue_draws() -> void:
	_bg.queue_redraw()
	_track.queue_redraw()
	_meter.queue_redraw()
	_marker.queue_redraw()
	_tiro.queue_redraw()
	_lais.queue_redraw()
	_ring.queue_redraw()
	_scare.queue_redraw()
	_warn.queue_redraw()
	_friend.queue_redraw()
	if _buddy != null:
		_buddy.queue_redraw()
	for scent in _scents:
		if scent != null:
			scent.queue_redraw()


# Desenho ---------------------------------------------------------------------------------------------------------------

func _scene_colors() -> Array[Color]:
	var entry: Array = SCENES.get(str(_block.get("bg", route)), SCENES.park_loop)
	var colors: Array[Color] = []
	for hex: String in entry:
		colors.append(Color(hex))
	return colors


func _draw_bg() -> void:
	var key := str(_block.get("bg", route))
	if key not in ROUTE_BGS:
		key = "park_loop"
	var far := _bg_tex(key, "far")
	if far == null:
		_draw_bg_code()
		return
	var k := _k()
	var w := size.x
	var h := size.y
	var ground := _stage.position.y + _ground_y()
	var travel := progress * WORLD_LEN * k
	# Longe (céu, morros, casas) quase parado; meio (bancos, lampiões) mais rápido; chão na velocidade do passeio.
	var far_w := far.get_width() * h / far.get_height()
	var x := -fposmod(travel * 0.12, far_w)
	while x < w:
		_bg.draw_texture_rect(far, Rect2(x, 0.0, far_w, h), false)
		x += far_w
	var mid := _bg_tex(key, "mid", "png")
	if mid != null:
		var s := 0.42 * k
		var mid_w := mid.get_width() * s
		var mid_h := mid.get_height() * s
		var mx := -fposmod(travel * 0.5, mid_w)
		while mx < w:
			_bg.draw_texture_rect(mid, Rect2(mx, ground - 10.0 * k - mid_h, mid_w, mid_h), false)
			mx += mid_w
	var strip := _bg_tex(key, "ground")
	if strip != null:
		var top := ground - 6.0 * k
		var strip_h := maxf(h - top, 8.0)
		var strip_w := strip.get_width() * strip_h / strip.get_height()
		var gx := -fposmod(travel, strip_w)
		while gx < w:
			_bg.draw_texture_rect(strip, Rect2(gx, top, strip_w, strip_h), false)
			gx += strip_w
		_bg.draw_rect(Rect2(0, top, w, 3.0 * k), Color(0, 0, 0, 0.07))
	# Bandeirinha de chegada.
	var flag_x := _screen_x(WORLD_LEN) + _stage.position.x
	var flag := _leash_tex("flag_end")
	if flag != null and flag_x < w + 60.0 * k:
		var flag_h := 120.0 * k
		_bg.draw_texture_rect(flag, Rect2(flag_x - 6.0 * k, ground + 8.0 * k - flag_h, flag_h * flag.get_width() / flag.get_height(), flag_h), false)


## Cenário em formas de código (só se faltar a arte do caminho).
func _draw_bg_code() -> void:
	var colors := _scene_colors()
	var k := _k()
	var w := size.x
	var h := size.y
	var ground := _stage.position.y + _ground_y()
	var horizon := ground - 64.0 * k
	_bg.draw_rect(Rect2(0, 0, w, h), colors[0])
	var travel := progress * WORLD_LEN * k
	# Nuvens (longe), morros, árvores (meio), chão e caminho (perto): três velocidades.
	for i in range(-1, 6):
		var x := fposmod(i * 190.0 * k - travel * 0.10, w + 260.0 * k) - 130.0 * k
		var cloud_y := _stage.position.y + (24.0 + float((i * 37) % 31)) * k
		_bg.draw_circle(Vector2(x, cloud_y), 18.0 * k, Color(1, 1, 1, 0.55))
		_bg.draw_circle(Vector2(x + 18.0 * k, cloud_y + 4.0 * k), 14.0 * k, Color(1, 1, 1, 0.55))
		_bg.draw_circle(Vector2(x - 16.0 * k, cloud_y + 6.0 * k), 12.0 * k, Color(1, 1, 1, 0.55))
	for i in range(-1, 5):
		var x := fposmod(i * 230.0 * k - travel * 0.25, w + 300.0 * k) - 150.0 * k
		_bg.draw_circle(Vector2(x, horizon + 52.0 * k), 96.0 * k, colors[1])
	_bg.draw_rect(Rect2(0, horizon, w, h - horizon), colors[2])
	for i in range(-1, 6):
		var x := fposmod(i * 150.0 * k - travel * 0.55, w + 220.0 * k) - 110.0 * k
		var lift := float((i * 53) % 17) * 0.4 * k
		_bg.draw_rect(Rect2(x - 4.0 * k, horizon - 10.0 * k - lift, 8.0 * k, 28.0 * k), Color("6b4423"))
		_bg.draw_circle(Vector2(x, horizon - 24.0 * k - lift), (22.0 + float((i * 29) % 9)) * k, colors[4])
	_bg.draw_rect(Rect2(0, ground - 6.0 * k, w, 52.0 * k), colors[3])
	_bg.draw_rect(Rect2(0, ground - 6.0 * k, w, 3.0 * k), colors[3].darkened(0.12))
	for i in range(-1, 12):
		var x := fposmod(i * 64.0 * k - travel, w + 128.0 * k) - 64.0 * k
		_bg.draw_rect(Rect2(x, ground + (14.0 + float((i * 41) % 23)) * k, 18.0 * k, 3.0 * k), colors[3].darkened(0.1))
	# Bandeirinha de chegada.
	var flag_x := _screen_x(WORLD_LEN) + _stage.position.x
	if flag_x < w + 40.0 * k:
		_bg.draw_rect(Rect2(flag_x, ground - 70.0 * k, 4.0 * k, 78.0 * k), Color("6b4423"))
		_bg.draw_colored_polygon(PackedVector2Array([Vector2(flag_x + 4.0 * k, ground - 70.0 * k), Vector2(flag_x + 40.0 * k, ground - 58.0 * k), Vector2(flag_x + 4.0 * k, ground - 46.0 * k)]), Palette.ALERT)


func _draw_lais() -> void:
	var pose := "lais_walk_%d" % (int(_phase * 0.8) % 6)
	match state:
		"frozen": pose = "lais_kneel_%d" % (1 if holding else 0)
		"tutorial": pose = "lais_point"
		"sniff", "sulk", "ending": pose = "lais_walk_0"
		_:
			if _time < _trip_until:
				pose = "lais_trip"
	_blit(_lais, _leash_tex(pose))


func _draw_tiro() -> void:
	_blit(_tiro, _tiro_frame())


func _draw_scent(index: int) -> void:
	var node := _scents[index]
	var w := node.size.x
	var h := node.size.y
	var tex := _leash_tex("scent_glow")
	if tex == null:
		return
	var pulse := 1.0 if Motion.reduced else 0.85 + 0.15 * sin(_time * 4.0 + index)
	var side := h * 2.2 * pulse
	node.draw_texture_rect(tex, Rect2(Vector2(w * 0.5 - side * 0.5, h * 0.55 - side * 0.5), Vector2(side, side * tex.get_height() / tex.get_width())), false)


func _draw_friend() -> void:
	var id := str(_friend.get_meta("id", ""))
	if id == "":
		return
	var near := absf(_friend.position.x + _friend.size.x * 0.5 - _tiro.position.x - _tiro.size.x * 0.5) < 100.0 * _k()
	var pose := "sniff" if near else "walk_%d" % (int(_time * 4.0) % 2)
	_blit(_friend, _leash_tex("friend_%s_%s" % [id, pose]), true)


func _draw_scare() -> void:
	var id := str(_scare.get_meta("id", ""))
	var frame := int(_scare.get_meta("frame", 0))
	if id == "friend_jump":
		_blit(_scare, _leash_tex("friend_pipoca_walk_%d" % (int(_time * 8.0) % 2)), true)
	elif id == "friend_meet":
		_blit(_scare, _leash_tex("friend_%s_sniff" % _meet_id), true)
	else:
		_blit(_scare, _leash_tex("scare_%s_%d" % [id, frame]))
	if id == "pigeons" and frame == 1:
		_blit_at(_scare, _leash_tex("dust_puff"), Vector2(_scare.size.x * 0.5, _scare.size.y * 0.85), _scare.size.y * 0.4)


func _draw_warn() -> void:
	var w := _warn.size.x
	var h := _warn.size.y
	_warn.draw_texture_rect(_leash_tex("warn_bubble"), Rect2(Vector2.ZERO, Vector2(w, h)), false)
	var font := HomeUi.theme(26).default_font
	_warn.draw_string(font, Vector2(0, h * 0.64), "!", HORIZONTAL_ALIGNMENT_CENTER, w, int(h * 0.6), Palette.ALERT_INK)


func _draw_ring() -> void:
	var center := _ring.size * 0.5
	var radius := _ring.size.x * 0.5 - 6.0
	_ring.draw_arc(center, radius, 0.0, TAU, 40, Color(1, 1, 1, 0.55), 7.0, true)
	var fraction := clampf(_calm_t / float(_rules.calm_seconds), 0.0, 1.0)
	if fraction > 0.0:
		_ring.draw_arc(center, radius, -PI * 0.5, -PI * 0.5 + TAU * fraction, 40, Palette.GO, 7.0, true)


func _draw_track() -> void:
	var w := _track.size.x
	var h := _track.size.y
	var y := h * 0.5
	_track.draw_rect(Rect2(0, y - 5.0, w, 10.0), Palette.WOOD_INK, true)
	_track.draw_rect(Rect2(2, y - 3.0, w - 4.0, 6.0), Palette.WOOD_CREAM, true)
	_track.draw_rect(Rect2(2, y - 3.0, (w - 4.0) * progress, 6.0), Palette.HONEY, true)
	for i in _events.size():
		var event: Dictionary = _events[i]
		var x := clampf(float(event.t) * w, 6.0, w - 6.0)
		var done := _resolved.has(i)
		match str(event.kind):
			"scent": _track.draw_circle(Vector2(x, y), 5.0, Palette.HONEY_INK if not done else Palette.GO)
			"scare", "story": _track.draw_circle(Vector2(x, y), 6.0, Palette.ALERT if not done else Palette.GO)
			"friend": _track.draw_circle(Vector2(x, y), 6.0, Palette.SKY if not done else Palette.GO)
	var thumb := Vector2(clampf(progress * w, 12.0, w - 12.0), y)
	var paw := _leash_tex("paw_gold")
	if paw != null:
		_track.draw_texture_rect(paw, Rect2(thumb - Vector2(13, 13), Vector2(26, 26)), false)
	else:
		_track.draw_circle(thumb, 9.0, Palette.WOOD_CREAM)
		_track.draw_arc(thumb, 9.0, 0.0, TAU, 20, Palette.WOOD_INK, 2.5, true)
	var goal := _leash_tex("progress_flag")
	if goal != null:
		_track.draw_texture_rect(goal, Rect2(w - 20.0, -4.0, 24.0, 36.0), false)
	else:
		_track.draw_rect(Rect2(w - 3.0, 2.0, 3.0, h - 4.0), Palette.ALERT, true)


func _draw_meter() -> void:
	var w := _meter.size.x
	var h := _meter.size.y
	var green: Array = _rules.rhythm.green
	var a := float(green[0]) * w
	var b := float(green[1]) * w
	var bar := _leash_tex("rhythm_bar")
	_meter.draw_rect(Rect2(0, 0, a, h), Color("e5736a"), true)
	_meter.draw_rect(Rect2(a, 0, b - a, h), Color("5fc46e"), true)
	_meter.draw_rect(Rect2(b, 0, w - b, h), Color("e5736a"), true)
	if bar == null:
		_meter.draw_rect(Rect2(-3, -3, w + 6.0, h + 6.0), Palette.WOOD_INK, false, 3.0)
		return
	# Moldura de madeira em nove fatias: a borda de 40 px da arte vira `edge` px, a calha creme fica sobre as três faixas.
	var edge := 0.381 * h
	var sc := (h + 2.0 * edge) / bar.get_height()
	var box := StyleBoxTexture.new()
	box.texture = bar
	box.texture_margin_left = 40.0
	box.texture_margin_right = 40.0
	box.texture_margin_top = 40.0
	box.texture_margin_bottom = 40.0
	box.draw_center = false
	_meter.draw_set_transform(Vector2(-edge, -edge), 0.0, Vector2(sc, sc))
	_meter.draw_style_box(box, Rect2(0, 0, (w + 2.0 * edge) / sc, (h + 2.0 * edge) / sc))
	_meter.draw_set_transform(Vector2.ZERO)


func _draw_marker() -> void:
	var w := _marker.size.x
	var h := _marker.size.y
	var bone := _leash_tex("rhythm_marker")
	if bone == null:
		_marker.draw_rect(Rect2(w * 0.5 - 2.0, 4.0, 4.0, h - 6.0), Palette.WOOD_INK, true)
		return
	_marker.draw_texture_rect(bone, Rect2(0, 0, w, h), false)
