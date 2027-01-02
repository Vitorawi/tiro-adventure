class_name LeashWalk
extends Control
## Passear junto v3, "corrida sem paradas": a Laís leva o Tiro pela guia e o cenário rola sem parar por evento comum. Coisas vêm
## da direita e o jogador usa dois botões grandes embaixo: PULAR (toque; no ar, toque de novo = pulo duplo) e AGACHAR (o Tiro fica
## agachado enquanto o botão estiver apertado; apertar no ar faz ele descer rápido e pousar com peso). Obstáculos baixos pedem pulo,
## altos e a poça comprida pedem pulo duplo, galhos pedem agachar; bola e passarinho chegam rápido. Quando aparece o "!" de um susto,
## o Agachar vira SEGURAR: a Laís segura a guia. Achado brilhando no chão: o Tiro o pega ao passar agachado (sem parar, sem tocar mais
## nada; em pé ou no ar ele só passa). Os últimos 20% são a "Reta final!". As regras (plano por semente em batidas, física, pontuação, validação,
## patinhas, coragem, achados) ficam no `LeashRules` e no
## `GameState` (`start_leash_walk` / `leash_walk_finish` / `cancel_leash_walk`); aqui só se joga e se monta o relatório.
## Molde do `YardPlay`: z 4 (abaixo do HUD e das abas), a linha 2 do HUD e o próprio HUD somem, Esc/voltar = `cancel()`.
## Quem não aperta nada termina o passeio e leva 1 patinha; o evento de história e o tutorial nunca se perdem (o jogo espera).
## Nós: `LeashBg`, `LeashStage`, `LeashObjects`, `LeashTiro`, `LeashLais`, `LeashLine`, `ScareSprite`, `ScareWarn`, `CalmRing`,
## `FriendGreet`, `LeashFx`, `LeashSay`, `LeashScore` (pontos, combo e patinhas), `LeashProgress`, `LeashHint`, `LeashExit`,
## `LeashTutorial`, `LeashHand`, `LeashConfirm`. `LeashFinish` é o X do canto de cima; tocar numa aba também pergunta antes (`hold_tab`).

const SOFT := CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
const YARD := "res://assets/sprites/ui/yard/"
const LEASH := "res://assets/sprites/ui/leash/"
const ROUTE_BGS := ["park_loop", "flower_street", "forest_trail", "sunset_walk", "park_lookout"]
## Velocidade do cenário em unidades de 360 px por segundo (multiplicada pela pressa do passeio, 1,0 a 1,35).
const PX_PER_SECOND := 165.0
const REDUCED_SPEED := 0.75
## Posições na tela (fração da largura): a Laís e o Tiro ficam parados; o mundo é que corre.
const LAIS_X := 0.10
const TIRO_X := 0.34
const GROUND := 0.775
const TIRO_H := 96.0
const LAIS_H := 130.0
const JUMP_H := 150.0
## Quantas vezes JUMP_H o Tiro sobe no pico do pulo duplo (para o balão e os testes saberem o teto).
const DOUBLE_PEAK := 1.75
## Altura mínima (px) dos dois botões grandes (cresce com a largura da tela). Baixos o bastante para não tapar o chão
## logo abaixo das poças; a área de toque passa do desenho para cima (`PAD_REACH`).
const PAD_H := 68.0
## Folga entre os botões grandes e a barra de abas, e quanto a área de toque deles passa do desenho para cima.
const PAD_GAP := 12.0
const PAD_REACH := 22.0
## Depois de "Continuar" na confirmação, o passeio espera este tempo antes de voltar a andar.
const RESUME_SECONDS := 0.9
const PET_ALL := ["puddle", "log", "pebble"]
## Cores provisórias por cenário (só se faltar a arte de fundo): céu, morros, chão, caminho, copa das árvores.
const SCENES := {
	"park_loop": ["bfe6f5", "8fcf7a", "7bc06a", "e6d3a3", "5fae56"],
	"flower_street": ["ffe3ee", "b9dca0", "9ccf80", "f0dcc0", "e58fb0"],
	"sunset_walk": ["ffc58a", "d98a6a", "b8905a", "e0b078", "a86a4a"],
	"forest_trail": ["9ccfb4", "4f8a5a", "6a9a4e", "c9b07a", "2f6a3e"],
	"park_lookout": ["a9d7f5", "7fb7a0", "86b86a", "dfd0a0", "4f9a5a"],
}

static var current: LeashWalk

var route := ""
var plan: Dictionary = {}
var report: Dictionary = {}
var outcome: Dictionary = {}
var manual := false
var _arrival := false  # treino da primeira vez = a caminhada até a Praça: termina em "Chegamos na Praça!" e entra nela
var progress := 0.0
var holding := false
## walk | standoff (susto obrigatório: o relógio espera o dedo) | tutorial | ending | done
var state := "walk"
var finished := false
var confirming := false  # a confirmação do Terminar está aberta: o passeio fica parado

var _rules: Dictionary
var _game: Dictionary
var _texts: Dictionary
var _block: Dictionary
var _events: Array = []
var _duration := 40.0
var _clock := 0.0  # segundos na linha do tempo do plano
var _elapsed := 0.0  # segundos de parede (inclui as esperas)
var _time := 0.0
var _scroll := 0.0
var _phase := 0.0
var _tiro_name := ""   # desenho de agora, nas fases com passeio próprio
var _slow_until := -1.0
var _first := 0  # primeiro evento ainda sem resultado
var _ev: Dictionary = {}  # índice -> {phase, ...}
var _results: Dictionary = {}
var _dug: Array[int] = []
var _held: Array[int] = []
var _greeted: Array[String] = []
var _inputs: Array[Dictionary] = []  # {t: relógio do plano, act: tap|duck|up}: as ações que a física (e o validate) refazem
var _m: Dictionary = LeashRules.motion_new()  # física do Tiro (a mesma de `LeashRules`)
var _step_acc := 0.0
var _jump_t := -1.0  # segundos desde que saiu do chão (-1 = no chão)
var _h := 0.0  # altura do Tiro em "pulos" (1,0 = o pico do pulo simples)
var _vy := 0.0
var _air_jumps := 0
var _duck_left := 0.0
var _duck_since := 0.0
var _land_until := -1.0
var _powers: Array[int] = []
var _shield := 0
var _magnet_until := -1.0
var _excite_k := 0.0
var _was_excited := false
var _best_score := 0
var _record_shown := false
var _pads: Dictionary = {}  # ponteiro -> "jump" | "duck" | "free" (onde o dedo caiu)
var _hold_pad := false  # o botão Agachar está servindo de "Segurar" (susto)
var _jump_flash := -9.0
var _hint_id := ""
var _star_t := 0.0
var _pointers: Dictionary = {}
var _hold_acc := 0.0
var _standoff_i := -1
var _resolved_t := 0.0
var _live: Dictionary = {"score": 0, "max_score": 0, "max_combo": 0}
var _mult := 1
var _max_total := 1
var _lit := 1
var _paw_pulse: Array[float] = [-9.0, -9.0, -9.0]
var _combo_pulse := -9.0
var _scored_pulse := -9.0
var _scared_until := -1.0
var _stumble_until := -1.0
var _trip_until := -1.0
var _hop_until := -1.0
var _meet_id := ""
var _meet_until := -1.0
var _say_until := -1.0
var _shake_until := -1.0
var _end_t := 0.0
var _jumps_seen := 0
var _tex: Dictionary = {}
var _fx_list: Array[Dictionary] = []
var _main: Node
# Tutorial do primeiro passeio (`leash.json → tutorial`): o passo pausa o jogo e espera a ação.
var _tutorial := false  # (antigo tutorial dentro do passeio: não existe mais; o treino é outra rodada)
var _training := false  # rodada de TREINO (pular, agachar, pulo duplo): sem energia, sem prêmio, impossível perder
var _train: Dictionary = {}
var _tut_step := 0
var _tut_wait := ""
var _tut_since := 0.0

var _bg: Control
var _stage: Control
var _objects: Control
var _fx: Control
var _tiro: Control
var _lais: Control
var _line: Line2D
var _scare: Control
var _warn: Control
var _ring: Control
var _friend: Control
var _buddy: Control  # amigo-parceiro andando ao lado do Tiro (passeio em dupla)
var _score: Control
var _track: Control
var _hint: Label
var _say: Control
var _confirm: Control
var _finish: Button  # o X do canto de cima ("Terminar"): encerra no meio, valendo o trecho andado
var _resume_left := 0.0
var _pad_jump: Control  # botão grande PULAR (embaixo, à direita)
var _pad_duck: Control  # botão grande AGACHAR / SEGURAR (embaixo, à esquerda)
var _tut_panel: Control
var _tut_label: Label
var _tut_button: Button
var _hand: TextureRect


# --- Abrir / fechar ------------------------------------------------------------------------------------------------

## A rodada que está na tela (ou null). Os testes `-s` leem por aqui (não referenciam o tipo).
static func running() -> LeashWalk:
	return current if is_instance_valid(current) else null


## Abre pelo painel Passeios, pelo "Ir" da missão ou pelo DEV. Erro do motor (cansado, dormindo, bloqueado): aviso e não abre.
static func start(route_id: String, buddy: String = "") -> LeashWalk:
	if route_id == "training":
		return start_training()
	var host := GameState.get_tree().root.get_node_or_null("Main")
	return open(host if host != null else GameState.get_tree().root, route_id, {"buddy": buddy})


## Treino na coleira (Laís e Tiro, três lições e um passeio curtinho misturado). A 1ª vez é a caminhada até a Praça
## (cartão final "Chegamos na Praça!" + "Entrar na Praça"); depois pode ser repetido pelo menu de Passeios.
static func start_training() -> LeashWalk:
	var host := GameState.get_tree().root.get_node_or_null("Main")
	return open(host if host != null else GameState.get_tree().root, "training", {"training": true})


static func open(host: Node, route_id: String, options: Dictionary = {}) -> LeashWalk:
	if is_instance_valid(current):
		return null
	var needs_pack := bool(options.get("training", false)) or LeashCourse.has_route(route_id)
	if needs_pack and not Packs.has_all(["passeio"]):
		PackGate.open(["passeio"], func() -> void: LeashWalk.open(host, route_id, options))
		return null
	WalksUi.focus_route = ""
	var plan_data := GameState.start_leash_training() if bool(options.get("training", false)) else GameState.start_leash_walk(route_id, str(options.get("buddy", "")))
	if plan_data.has("error"):
		Events.toast_requested.emit(str(plan_data.error))
		return null
	Events.sheet_close_requested.emit()
	# Percurso de plataforma (passeio v4) tem tela própria; as outras rotas e o treino seguem nesta.
	var game: LeashWalk = load("res://scripts/ui/leash_run.gd").new() if plan_data.has("course") else LeashWalk.new()
	game.route = route_id
	game.plan = plan_data
	game.manual = bool(options.get("manual", false))
	game.name = "LeashWalk"
	current = game
	host.add_child(game)
	return game


func _ready() -> void:
	_rules = Database.leash
	_game = _rules.get("game", {})
	_texts = _rules.get("texts", {})
	_block = GameState.walk_def(route).get("leash", {})
	_events = plan.get("events", [])
	_duration = float(plan.get("duration", _rules.get("duration", 40)))
	_training = bool(plan.get("training", false))
	_arrival = _training and not GameState.leash_training_done()
	_tutorial = false
	_tut_step = 5
	if _training:
		_block = {"bg": str(_rules.get("training", {}).get("bg", "park_loop"))}
	for i in _events.size():
		_ev[i] = {"phase": "wait"}
	_best_score = 0 if _training else GameState.leash_record(route)
	_max_total = maxi(1, int(LeashRules.tally(plan, LeashRules.report_for(plan, _rules, "perfect"), _rules).max_score))
	_build()
	set_process(not manual)
	set_process_input(true)
	set_process_unhandled_key_input(true)
	_layout()
	_refresh_hud()
	_clear_notice.call_deferred()
	_level_banner.call_deferred()
	if _training:
		_train_start()


## Nenhum aviso fica por cima do jogo (a fila da casca segura os novos até a tela de resultado fechar).
func _clear_notice() -> void:
	var host := get_parent()
	var notice: Variant = host.get("_notice") if host != null else null
	if notice is Notice and is_instance_valid(current):
		(notice as Notice).finish_current()


## Sair pelo Esc, pelo voltar do celular ou por outra tela que abre: devolve a energia, nada se perde e nada conta.
func cancel() -> void:
	_close()


func _close() -> void:
	if not finished and not _training:
		GameState.cancel_leash_walk(str(plan.get("id", "")))
	_release_host()
	current = null
	hide()
	queue_free()


func _exit_tree() -> void:
	if not finished and _training:
		GameState.note_play("quit", "passeio:treino")
	if not finished and not plan.is_empty() and not _training:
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
	_objects = _node("LeashObjects", _stage)
	_objects.draw.connect(_draw_objects)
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
	_fx = _node("LeashFx", _stage)
	_fx.draw.connect(_draw_fx)
	_say = FrameCard.pill("", null, "neutral", "LeashSay", Callable(), 16)
	_say.hide()
	_stage.add_child(_say)
	_track = _node("LeashProgress", self)
	_track.draw.connect(_draw_track)
	_score = _node("LeashScore", self)
	_score.draw.connect(_draw_score)
	_hint = StepCardUi.wood("", 20, Palette.WOOD_CREAM)
	_hint.name = "LeashHint"
	_hint.theme = HomeUi.theme(20, Palette.WOOD_CREAM, Palette.WOOD_INK, 6)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_theme_stylebox_override("normal", _hint_box())
	_hint.hide()
	add_child(_hint)
	# Longe dos polegares: um X no canto de cima (abre a confirmação), nunca perto de Agachar/Pular.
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
	_build_tutorial()
	resized.connect(_layout)
	var host := get_parent()
	if host != null and host.has_method("set_row2_blocker"):
		_main = host
		host.call("set_row2_blocker", "leash_walk", true)
		if host.has_method("set_hud_hidden"):
			host.call("set_hud_hidden", "leash_walk", true)


## Fundo da dica: faixa escura arredondada, para ler em cima de qualquer cenário.
func _hint_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(Palette.WOOD_INK, 0.82)
	box.set_corner_radius_all(18)
	box.content_margin_left = 18.0
	box.content_margin_right = 18.0
	box.content_margin_top = 4.0
	box.content_margin_bottom = 5.0
	return box


## Mostra a dica (ou esconde, se vazia) centrada logo abaixo do placar, sem cobrir o Tiro nem o chão.
func _set_hint(message: String) -> void:
	if _hint.text != message:
		_hint.text = message
		_hint.reset_size()
	_hint.visible = message != ""
	_hint.position = Vector2((size.x - _hint.size.x) * 0.5, Hud.ROW1_TOP + 104.0)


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
	face.texture = ProgressionUi.npc_portrait("lais")  # o treino é a caminhada com a Laís até a Praça
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.texture_filter = UiKit.filter_for(face.texture)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tut_panel.add_child(face)
	_tut_label = StepCardUi.wood("", 18)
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
	_finish.position = Vector2(size.x - 4.0 * k - _finish.size.x, top - 2.0)
	var track_end := size.x - _finish.position.x + 8.0
	_track.size = Vector2(size.x - _track.position.x - track_end, 32.0)
	_score.position = Vector2(12.0 * k, top + 42.0)
	_score.size = Vector2(size.x - 24.0 * k, 54.0)
	var stage_top := top + 100.0
	_stage.position = Vector2(0.0, stage_top)
	_stage.size = Vector2(size.x, maxf(_tab_top() - stage_top, 120.0))
	for node: Control in [_objects, _fx]:
		node.position = Vector2.ZERO
		node.size = _stage.size
	var pad_h := maxf(PAD_H, PAD_H * k)
	var pad_w := (size.x - 24.0 * k - 24.0 * k) * 0.5
	var pad_y := _tab_top() - PAD_GAP - pad_h
	_pad_duck.position = Vector2(12.0 * k, pad_y)
	_pad_duck.size = Vector2(pad_w, pad_h)
	_pad_jump.position = Vector2(size.x - 12.0 * k - pad_w, pad_y)
	_pad_jump.size = Vector2(pad_w, pad_h)
	_set_hint(_hint.text)
	var panel_w := size.x - 24.0 * k
	_tut_panel.size = Vector2(panel_w, 84.0)
	_tut_panel.position = Vector2(12.0 * k, stage_top + 6.0)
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
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		point = touch.position
		pointer = touch.index
		pressed = touch.pressed
		released = not touch.pressed
	elif event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.button_index != MOUSE_BUTTON_LEFT or click.device == InputEvent.DEVICE_ID_EMULATION:
			return  # o toque já veio como ScreenTouch: o mouse emulado não conta duas vezes
		point = click.position
		pointer = -1
		pressed = click.pressed
		released = not click.pressed
	else:
		return
	if pressed:
		if _over_button(point) or _pads.has(pointer):
			return
		var kind := "free"
		if pad_zone("jump").has_point(point):
			kind = "jump"
		elif pad_zone("duck").has_point(point):
			kind = "duck"
		_pads[pointer] = kind
		_pad_pressed(kind)
	elif released and _pads.has(pointer):
		var kind: String = _pads[pointer]
		_pads.erase(pointer)
		_pad_released(kind)


## Área de toque de um botão grande: metade da tela cada um, um pouco acima do desenho e até a barra de abas. Errar a borda
## por alguns pixels ainda pula ou agacha.
func pad_zone(kind: String) -> Rect2:
	var pad := (_pad_jump if kind == "jump" else _pad_duck).get_global_rect()
	var half := size.x * 0.5
	var y0 := pad.position.y - PAD_REACH * _k()
	return Rect2(global_position.x + (half if kind == "jump" else 0.0), y0, half, global_position.y + _tab_top() - y0)


func _over_button(point: Vector2) -> bool:
	for button: Control in [_tut_button, _finish]:
		if button != null and button.is_visible_in_tree() and button.get_global_rect().has_point(point):
			return true
	return false


## Um dedo caiu em "jump" (PULAR), "duck" (AGACHAR/SEGURAR) ou "free" (fora dos botões: só cava e continua as dicas).
func _pad_pressed(kind: String) -> void:
	match kind:
		"jump":
			jump_press()
		"duck":
			duck_press()
		_:
			if state == "tutorial" and _tut_wait == "hint" and _time - _tut_since >= 0.3:
				_hint_resume()


func _pad_released(kind: String) -> void:
	if kind == "duck":
		duck_release()
	elif kind == "free":
		pass


## O botão Agachar está apertado agora (por dedo na tela ou pela API dos testes).
func duck_held() -> bool:
	return bool(_m.held) or _hold_pad


## Botão PULAR apertado. Nas dicas e no treino continua o jogo; andando, pula (no ar, pulo duplo).
func jump_press() -> void:
	if finished or confirming:
		return
	_jump_flash = _time
	if state == "tutorial":
		if _time - _tut_since < 0.3 and _tut_wait != "double2":
			return
		if _tut_wait == "hint":
			_hint_resume()
		elif _training and _tut_wait in ["jump", "double", "double2"]:
			_jump()
			_tutorial_on_press()
		return
	if state == "walk":
		_jump()


## Botão AGACHAR apertado: andando, o Tiro agacha enquanto o botão estiver apertado; num susto o botão é o SEGURAR.
func duck_press() -> void:
	if finished or confirming:
		return
	if state == "tutorial":
		if _time - _tut_since < 0.3:
			return
		if _tut_wait == "hint":
			_hint_resume()
		elif _training and _tut_wait == "duck":
			_duck_down()
			_tutorial_on_press()
		return
	if _scare_open():
		holding = true
		_hold_pad = true
		return
	if state == "walk":
		_duck_down()


## Botão AGACHAR solto: levanta (depois do mínimo) e deixa de segurar a guia.
func duck_release() -> void:
	if _hold_pad:
		_hold_pad = false
		holding = false
	if bool(_m.held):
		LeashRules.motion_release(_m)
		_pull()
		_inputs.append({"t": snappedf(_clock, 0.001), "act": "up"})


## Compatibilidade (testes e teclado): o "botão principal". Num susto vira Segurar; andando, pula.
func press() -> void:
	if finished or confirming:
		return
	if _scare_open() and state != "tutorial":
		holding = true
		return
	jump_press()


## O dedo "principal" subiu (se era o último, deixou de segurar).
func release() -> void:
	if not _hold_pad:
		holding = false


## Retângulo do Tiro na tela.
func tiro_rect() -> Rect2:
	return _tiro.get_global_rect()


## Há um susto avisado ou em curso (aviso, segurando ou à espera): o toque não pula.
func _scare_open() -> bool:
	if state == "standoff":
		return true
	for i in range(_first, _events.size()):
		var e: Dictionary = _ev[i]
		if str(_events[i].kind) in ["scare", "story"] and str(e.phase) in ["warn", "hold"]:
			return true
	return false


## PULA (toque): do chão, ou o pulo duplo no ar (sempre aceito uma vez por salto). A física é a de `LeashRules`.
func _jump() -> bool:
	var grounded := LeashRules.on_ground(_m)
	if not LeashRules.motion_tap(_m, _game):
		return false
	_pull()
	if grounded:
		_dust(_tiro_foot(), 4)
	else:
		_sparkle(_tiro_foot() - Vector2(0.0, 30.0 * _k()), 6, "spark")
	_inputs.append({"t": snappedf(_clock, 0.001), "act": "tap"})
	Haptics.tap()
	return true


## AGACHAR: no chão o Tiro se encolhe (enquanto o botão estiver apertado); no ar ele desce rápido e agacha ao pousar.
func _duck_down() -> void:
	var grounded := LeashRules.on_ground(_m)
	var was_duck := float(_m.duck) > 0.0 or bool(_m.held)
	LeashRules.motion_duck(_m, _game)
	_pull()
	_inputs.append({"t": snappedf(_clock, 0.001), "act": "duck"})
	if grounded and not was_duck:
		Haptics.tap()
		_dust(_tiro_foot(), 3)


## Copia a física pura para as variáveis que a tela lê (altura, abaixado...).
func _pull() -> void:
	_h = float(_m.h)
	_vy = float(_m.vy)
	_air_jumps = int(_m.air)
	_duck_left = float(_m.duck)
	_duck_since = float(_m.since)
	_jump_t = 0.0 if (_h > 0.0 or _vy != 0.0) else -1.0


## O Tiro está encolhido (abaixado)?
func ducking() -> bool:
	return _duck_left > 0.0


## Altura atual do Tiro (1,0 = pico do pulo simples).
func height() -> float:
	return _h


# --- Passo do jogo -------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	tick(delta)


## Um passo do jogo. Os testes chamam direto com passos curtos (o `_process` fica desligado com `manual`).
func tick(delta: float) -> void:
	if finished or confirming:
		return
	if _resume_left > 0.0:
		_resume_left -= delta
		_refresh_hud()
		return
	_time += delta
	_elapsed += delta
	_phase += delta * (4.0 + 7.0 * _pressa()) * (0.0 if state in ["standoff", "tutorial"] else 1.0)
	_tick_physics(delta)
	_sync_pad_hold()
	_excite_k = move_toward(_excite_k, 1.0 if _excited() else 0.0, delta / 0.3)
	_tick_powers(delta)
	match state:
		"walk": _tick_walk(delta)
		"standoff": _tick_standoff(delta)
		"tutorial": _tick_tutorial()
		"ending": _tick_ending(delta)
	_tick_fx(delta)
	_layout_actors()
	_refresh_hud()
	_queue_draws()


## Agachar apertado quando um susto aparece: o mesmo dedo passa a segurar a guia (o botão virou "Segurar"). Quando o susto
## acaba com o dedo ainda no botão, ele volta a ser Agachar e o Tiro se abaixa para o que vier.
func _sync_pad_hold() -> void:
	if _hold_pad and state == "walk" and not _scare_open() and LeashRules.on_ground(_m):  # no ar não: cortaria o pulo
		_hold_pad = false
		holding = false
		if not bool(_m.held):
			_duck_down()
	if bool(_m.held) and not _hold_pad and not holding and _scare_open():
		holding = true
		_hold_pad = true


func _pressa() -> float:
	var speed: Array = plan.get("speed", _game.get("speed", [1.0, 1.35]))
	var base := lerpf(float(speed[0]), float(speed[1]), clampf(progress, 0.0, 1.0))
	var boost := 1.0 + (float(_game.get("powers", {}).get("excited_speed", 1.25)) - 1.0) * _excite_k
	return base * boost * (REDUCED_SPEED if Motion.reduced else 1.0)


## Modo empolgado (petisco turbo ou combo ×4 mantido): pontos em dobro e o Tiro corre mais.
func _excited() -> bool:
	return _clock < float(_live.get("excited_until", -1.0))


func _tick_powers(delta: float) -> void:
	if _excited() and not Motion.reduced:
		_star_t -= delta
		if _star_t <= 0.0:
			_star_t = 0.07
			_fx_list.append({"p": _tiro_foot() + Vector2(-14.0 * _k(), -20.0 * _k() - _h * JUMP_H * _k()), "v": Vector2(-60.0, -20.0) * _k(), "life": 0.0, "max": 0.5, "kind": "star", "r": 4.0 * _k()})
	var now_excited := _excited()
	if now_excited and not _was_excited:
		_pop(str(_texts.get("excited", "")), "gold")
		Haptics.success()
	_was_excited = now_excited


## Passo fixo de 1/120 s (o mesmo da simulação): só congela nas dicas e no treino; no susto da história ele termina de pousar.
func _tick_physics(delta: float) -> void:
	if state not in ["walk", "ending", "training_done", "standoff"]:
		return
	_step_acc += delta
	while _step_acc >= LeashRules.MOTION_STEP:
		_step_acc -= LeashRules.MOTION_STEP
		var fall_speed := float(_m.vy)
		if LeashRules.motion_step(_m, LeashRules.MOTION_STEP, _game):
			# Descida rápida (Agachar no ar) pousa com peso: poeira, achatadinho e um tremidinho.
			var hard := fall_speed < -LeashRules.launch_speed(_game) * 1.4
			_land_until = _time + (0.26 if hard else 0.14)
			_dust(_tiro_foot(), 8 if hard else 3)
			if hard and not Motion.reduced:
				_shake_until = _time + 0.14
	_pull()


func _advance_clock(delta: float) -> void:
	_clock += delta
	progress = clampf(_clock / _duration, 0.0, 1.0)
	var slow := 0.35 if _time < _slow_until else 1.0
	_scroll += PX_PER_SECOND * _pressa() * slow * delta


## Os últimos ~20% da rodada: "Reta final!" (faixa rápida) e riscos de velocidade.
func final_stretch() -> bool:
	return not _training and progress >= float(plan.get("final_at", _game.get("final_from", 0.8)))


func _tick_walk(delta: float) -> void:
	_advance_clock(delta)
	if final_stretch() and not _final_said and state == "walk":
		_final_said = true
		_pop(str(_texts.get("hint_final", "Reta final!")), "gold")
		Haptics.tap()
	_eval_events()
	if state == "walk" and _clock >= _duration and _first >= _events.size():
		_begin_ending()
	elif state == "walk" and _clock >= _duration + 8.0:
		_begin_ending()  # rede de segurança: nada pendente segura o fim


func _eval_events() -> void:
	var warn := _warn_seconds()
	var hw := _hit_window()
	for i in range(_first, _events.size()):
		var event: Dictionary = _events[i]
		var t := float(event.t) * _duration
		var data: Dictionary = _ev[i]
		if str(data.phase) == "done":
			continue
		match str(event.kind):
			"obstacle", "treat", "bone", "power":
				if _training and _train_freeze(i, event, t):
					return
				if not _training and _hint_due(i, event, t):
					return
				var ehw := LeashRules.event_hw(event, hw, _game)
				if _clock >= t - ehw:
					_note_auto(i, event)
				if _clock >= t + ehw:
					_grade_window(i, event, t)
			"scent":
				# O achado brilha no chão e o Tiro o pega ao passar agachado (sem parar). Em pé ou no ar só passa direto.
				if str(data.phase) == "wait":
					if _hint_due(i, event, t):
						return
					if _clock >= t + LeashRules.event_hw(event, hw, _game):
						_grade_scent(i, event)
			"scare", "story":
				var forced := bool(event.get("forced_calm", false))
				if str(data.phase) == "wait" and str(event.kind) == "scare" and _hint_due(i, event, t):
					return
				if str(data.phase) == "wait" and _clock >= t - warn:
					data["phase"] = "warn"
				if str(data.phase) == "warn" and _clock >= t:
					if forced:
						_start_standoff(i)
						return
					if holding:
						data["phase"] = "hold"
						data["end"] = t + float(_rules.get("hold_seconds", 0.7))
					else:
						_scare_fail(i, event)
				if str(data.phase) == "hold":
					if not holding:
						_scare_fail(i, event)
					elif _clock >= float(data.end):
						_scare_ok(i, event)
			"friend":
				if _clock >= t:
					_greet(i, event)
	while _first < _events.size() and str(_ev[_first].phase) == "done":
		_first += 1


## No modo empolgado os obstáculos baixos passam sozinhos (a nota sai "perfeita"). A altura e o abaixar vêm da simulação.
func _note_auto(i: int, event: Dictionary) -> void:
	if _excited() and str(event.get("fam", "")) == "low":
		_ev[i]["auto"] = true


func _hint_due(i: int, event: Dictionary, t: float) -> bool:
	if _training or str(_ev[i].phase) != "wait":
		return false
	var id := _hint_for(event)
	var ahead := 1.1 if str(event.kind) != "scare" else _warn_seconds() + 0.6
	if id == "" or GameState.leash_hint_seen(id) or _clock < t - ahead:
		return false
	_hint_show(id)
	return true


func _hint_for(event: Dictionary) -> String:
	match str(event.kind):
		"obstacle", "treat":
			var need := str(event.get("need", "jump"))
			return need if need in ["double", "duck"] else ""
		"bone":
			return "bone"
		"scent":
			return "scent"
		"scare":
			return "scare"
		"power":
			return "power_" + str(event.id)
	return ""


func _hint_show(id: String) -> void:
	_hint_id = id
	_tut_since = _time
	_tut_wait = "hint"
	state = "tutorial"
	_tut_label.text = str(_texts.get("hints", {}).get(id, ""))
	_tut_panel.show()
	_tut_button.hide()
	_clear_pops()  # um "Ops!" de um erro anterior não fica parado na tela enquanto o jogo espera
	_hand.show()
	if not Motion.reduced:
		_hand.pivot_offset = _hand.size * 0.5
		var tween := _hand.create_tween().set_loops()
		if id in ["duck", "scare", "scent"]:
			_hold_tween(tween)
		else:
			tween.tween_property(_hand, "scale", Vector2(0.86, 0.86), 0.5)
			tween.tween_property(_hand, "scale", Vector2.ONE, 0.5)
	_layout_hand()


## A mãozinha aperta o botão e SEGURA (agachar / segurar).
func _hold_tween(tween: Tween) -> void:
	tween.tween_property(_hand, "scale", Vector2(0.8, 0.8), 0.15)
	tween.tween_interval(0.85)
	tween.tween_property(_hand, "scale", Vector2.ONE, 0.12)
	tween.tween_interval(0.45)


## Tira o balão de resultado ("Ops!", "Perfeito!") da tela.
func _clear_pops() -> void:
	for child in _stage.get_children():
		if str(child.name).begins_with("LeashPop"):
			child.queue_free()
			_stage.remove_child(child)


func _hint_resume() -> void:
	if _hint_id != "":
		GameState.see_leash_hint(_hint_id)
	_hint_id = ""
	_tutorial_resume()


## Metade da janela de colisão (s): o nível do caminho a aumenta, então pede mais precisão.
func _hit_window() -> float:
	return float(plan.get("hit_window", _game.get("physics", {}).get("hit_window", 0.12)))


## Nível do caminho neste passeio (1 a 10).
func level() -> int:
	return int(plan.get("level", 1))


func _warn_seconds() -> float:
	return float(plan.get("warn_seconds", _rules.get("warn_seconds", 1.0)))


func _grade_window(i: int, event: Dictionary, t: float) -> void:
	var data: Dictionary = _ev[i]
	var kind := str(event.kind)
	var grade := "miss"
	if kind == "obstacle" and bool(data.get("auto", false)):
		grade = "perfect"
	else:
		# A nota sai da MESMA física que desenha o Tiro, refeita com os toques gravados (`LeashRules.grade_inputs`).
		grade = LeashRules.grade_inputs(event, _duration, _inputs, _hit_window(), _rules, kind == "treat" and _magnet_until > 0.0 and _magnet_until >= t - _hit_window())
	data["phase"] = "done"
	if _training:
		_train_graded(i, grade)
		return
	if kind in ["obstacle", "treat"]:
		_jumps_seen += 1
	var origin := _object_pos(i) + Vector2(0, -26.0 * _k())
	if kind == "power":
		if grade != "":
			_pick_power(i, event)
		_resolved(event)
		return
	if kind == "bone":
		if grade != "":
			_results[str(i)] = "perfect"
			_ev[i]["got"] = 1
			_pop(str(_texts.get("bone", "Uau!")), "gold")
			Haptics.success()
			_sparkle(origin + Vector2(0, -90.0 * _k()), 14, "spark")
		_resolved(event)
		return
	var treat := kind == "treat"
	if grade == "miss" and _shield > 0 and not treat:
		_shield = 0
		_results[str(i)] = "shield"
		_pop(str(_texts.get("shield", "")), "ok")
		Haptics.success()
		_sparkle(_tiro_foot() + Vector2(0, -50.0 * _k()), 8, "heart")
		_resolved(event)
		return
	_results[str(i)] = grade
	match grade:
		"perfect", "good":
			_pop(str(_texts.get("perfect" if grade == "perfect" else "good", "")), "gold" if grade == "perfect" else "ok")
			Haptics.success()
			if treat:
				var count := _treat_count(str(event.get("shape", "arc")))
				_ev[i]["got"] = count if grade == "perfect" else count - 1
				for n in int(_ev[i].got):
					_sparkle(origin + Vector2((n - 1) * 26.0 * _k(), -60.0 * _k()), 4, "biscuit")
			else:
				_sparkle(_tiro_foot() + Vector2(0, -50.0 * _k()), 8, "spark")
		_:
			if not treat:
				_pop(str(_texts.get("miss", "Ops!")), "missing")
				Haptics.error()
				_stumble_until = _time + 0.55
				_slow_until = _time + 0.6
				_shake_until = _time + 0.25
				_trip_until = _time + 0.5
				_splash(_tiro_foot() + Vector2(10.0 * _k(), 0), str(event.get("id", "puddle")))
	_resolved(event)


func _treat_count(shape: String) -> int:
	return 3 if shape == "arc" else 4


func _pick_power(i: int, event: Dictionary) -> void:
	_powers.append(i)
	var id := str(event.id)
	match id:
		"magnet":
			_magnet_until = _clock + float(_game.get("powers", {}).get("magnet_seconds", 6.0))
		"bandana":
			_shield = 1
	_pop(str(_texts.get("powers", {}).get(id, "")), "gold")
	Haptics.success()
	_sparkle(_tiro_foot() + Vector2(0, -60.0 * _k()), 12, "spark")


## O ímã está puxando os petiscos?
func magnet_on() -> bool:
	return _clock < _magnet_until


func shield_on() -> bool:
	return _shield > 0


## Nota do achado: pegou se o Tiro estava agachado na janela dele (a mesma física dos toques gravados).
func _grade_scent(i: int, event: Dictionary) -> void:
	_ev[i]["phase"] = "done"
	if LeashRules.grade_inputs(event, _duration, _inputs, _hit_window(), _rules) != "miss":
		_dug.append(i)
		_pop(str(_texts.get("dug", "Achou algo!")), "gold")
		Haptics.success()
		_sparkle(_tiro_foot() + Vector2(18.0 * _k(), -8.0 * _k()), 10, "spark")
	_resolved(event)


func _greet(i: int, event: Dictionary) -> void:
	_ev[i]["phase"] = "done"
	var id := str(event.id)
	_greeted.append(id)
	_pop(_friend_name(id), "gold")
	_say_text(str(GameState.friend_def(id).get("greet", "")))
	_hop_until = _time + 0.4
	_meet_id = id
	_meet_until = _time + 1.6


func _start_standoff(i: int) -> void:
	_ev[i]["phase"] = "standoff"
	_standoff_i = i
	_hold_acc = 0.0
	state = "standoff"
	var event: Dictionary = _events[i]
	var story_say := str((_texts.get("story_hint", {}) as Dictionary).get(str(event.get("id", "")), ""))
	_say_text(story_say if story_say != "" else str(_texts.get("hint_story", "")))


## Susto obrigatório (história e tutorial): o tempo só corre enquanto o dedo segura. Nunca se perde.
func _tick_standoff(delta: float) -> void:
	if holding:
		_hold_acc += delta
	if _hold_acc >= float(_rules.get("hold_seconds", 0.7)):
		var i := _standoff_i
		_standoff_i = -1
		state = "walk"
		_scare_ok(i, _events[i])


func _scare_ok(i: int, event: Dictionary) -> void:
	_ev[i]["phase"] = "done"
	_ev[i]["shown_until"] = _time + 1.0
	_held.append(i)
	_pop(str(_texts.get("say_held", "Bom garoto!")), "ok")
	Haptics.success()
	_sparkle(_tiro.position + _tiro.size * 0.5, 8, "heart")
	if str(event.kind) == "story" and str(event.get("friend", "")) != "" and GameState.friend_unlocked(str(event.friend)):
		var friend_id := str(event.friend)
		if friend_id not in _greeted:
			_greeted.append(friend_id)
		_meet_until = _time + 1.8
		_meet_id = friend_id
		_say_text(str(GameState.friend_def(friend_id).get("greet", "")))
	_resolved(event)


func _scare_fail(i: int, event: Dictionary) -> void:
	_ev[i]["phase"] = "done"
	_ev[i]["shown_until"] = _time + 1.2
	_pop(str(_texts.get("scared", "Ops!")), "missing")
	Haptics.error()
	_scared_until = _time + 0.9
	_stumble_until = _time + 0.7
	_trip_until = _time + 0.8
	_slow_until = _time + 0.8
	_shake_until = _time + 0.3
	_resolved(event)


func _resolved(event: Dictionary) -> void:
	_resolved_t = maxf(_resolved_t, float(event.t))
	var before := int(_live.score)
	var before_mult := _mult
	_live = LeashRules.tally(plan, {"results": _results, "dug": _dug, "held": _held, "powers": _powers}, _rules, _resolved_t)
	_mult = int(_live.mult)
	if int(_live.score) > before:
		_scored_pulse = _time
	if _mult > before_mult:
		_combo_pulse = _time
	if not _record_shown and not _tutorial and _best_score > 0 and int(_live.score) > _best_score:
		_record_shown = true
		_pop(str(_texts.get("record", "")), "gold")
		Haptics.success()
	var thresholds: Array = _game.get("paws", [0.4, 0.68])
	var now_lit := 1
	for n in thresholds.size():
		if float(_live.score) >= float(thresholds[n]) * float(_max_total) - 0.0001:
			now_lit = n + 2
	if now_lit > _lit:
		for n in range(_lit, now_lit):
			_paw_pulse[n] = _time
		_lit = now_lit
		Haptics.success()
		# A 3ª patinha acendeu: avisa uma vez que terminar o passeio sobe o nível (no balão único).
		if _lit >= 3 and not _three_said and not _tutorial and level() < int(_game.get("level_rewards", {}).get("max", 10)):
			_three_said = true
			_pop(str(_texts.get("level_three", "")), "gold", 1.6)


func _begin_ending() -> void:
	state = "ending"
	_end_t = 0.0
	progress = 1.0


func _tick_tutorial() -> void:
	pass  # as dicas e o treino esperam o toque certo (`jump_press` / `duck_press`)


func _tick_ending(delta: float) -> void:
	_end_t += delta
	if _end_t >= 1.0:
		complete()


## O X: pede a confirmação (diz o que se perde) e, só se ele confirmar, encerra o passeio valendo o trecho andado.
## No treino também sai ("Parar o treino?"): nada conta e ele recomeça do início na próxima vez.
func finish_early() -> void:
	if finished or state in ["ending", "training_done"] or confirming:
		return
	_open_confirm()


## Um toque numa aba durante o passeio (a barra fica logo abaixo dos botões): pergunta antes, em vez de perder tudo num
## escorregão do dedo. Devolve true quando o passeio segura a tela.
func hold_tab() -> bool:
	if finished or state == "done":
		return false
	if not confirming and state not in ["ending", "training_done"]:
		_open_confirm()
	return true


## Texto da confirmação: o que ele ganha andando só `progress` do caminho.
func confirm_text() -> String:
	if _training:
		return str(_texts.get("confirm_training", ""))
	var early_rules: Dictionary = _rules.get("early", {})
	if progress < float(early_rules.get("min", 0.2)):
		return str(_texts.get("confirm_short", ""))
	var text := str(_texts.get("confirm_body", "")) % roundi(progress * 100.0)
	if progress < float(early_rules.get("full_courage_from", 0.5)):
		text += " " + str(_texts.get("confirm_courage", ""))
	return text


func _open_confirm() -> void:
	duck_release()  # o dedo pode ter saído do botão por causa do cartão: ninguém fica agachado sozinho
	_pads.clear()
	_resume_left = 0.0
	confirming = true
	holding = false
	_pointers.clear()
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
	var title := StepCardUi.wood(str(_texts.get("confirm_training_title" if _training else "confirm_title", "")), 20)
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
	row.add_child(FrameCard.button(str(_texts.get("confirm_keep", "Continuar")), "green", 120.0, "ConfirmKeep", _keep_walking))
	row.add_child(FrameCard.button(str(_texts.get("confirm_training_end" if _training else "finish", "Terminar")), "yellow", 120.0, "ConfirmEnd", _confirm_end))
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


## "Continuar": fecha o cartão e dá um instante para pôr os dedos nos botões antes de o passeio andar.
func _keep_walking() -> void:
	_close_confirm()
	_resume_left = RESUME_SECONDS
	_refresh_hud()


func _confirm_end() -> void:
	_close_confirm()
	if _training:
		_close()
		return
	if progress < float(_rules.get("early", {}).get("min", 0.2)):
		Events.toast_requested.emit(str(_texts.get("finish_short", "")))
		_close()
		return
	complete(true)


## Monta o relatório e entrega ao `GameState`. Erro (não deveria): aviso e a rodada é desfeita (energia devolvida).
func complete(early: bool = false) -> void:
	if finished:
		return
	var limit := clampf(progress, 0.0, 1.0) + LeashRules.EARLY_MARGIN if early else 2.0
	report = {"elapsed": _elapsed, "results": _results.duplicate(), "dug": _dug.duplicate(), "held": _held.duplicate(), "powers": _powers.duplicate(), "greeted": _greeted.duplicate(), "level": level(), "inputs": _inputs.duplicate(true)}
	var total := LeashRules.tally(plan, report, _rules, limit)
	report["score"] = int(total.score)
	report["max_combo"] = int(total.max_combo)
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


# --- Dicas de primeira vez e treino -----------------------------------------------------------------------------------

func _tutorial_show_hand(kind: String) -> void:
	_hand.show()
	_hand.scale = Vector2.ONE
	_layout_hand()
	if Motion.reduced:
		return
	_hand.pivot_offset = _hand.size * 0.5
	var tween := _hand.create_tween().set_loops()
	if kind in ["duck", "scare", "scent"]:
		_hold_tween(tween)
	elif kind in ["double", "double2"]:
		tween.tween_property(_hand, "scale", Vector2(0.8, 0.8), 0.16)
		tween.tween_property(_hand, "scale", Vector2.ONE, 0.12)
		tween.tween_property(_hand, "scale", Vector2(0.8, 0.8), 0.16)
		tween.tween_property(_hand, "scale", Vector2.ONE, 0.56)
	else:
		tween.tween_property(_hand, "scale", Vector2(0.86, 0.86), 0.5)
		tween.tween_property(_hand, "scale", Vector2.ONE, 0.5)


func _layout_hand() -> void:
	var kind := _hint_id if _tut_wait == "hint" else _tut_wait
	var pad := _pad_duck if kind in ["duck", "scare", "scent"] else _pad_jump
	var at := pad.position + pad.size * Vector2(0.80, 0.42)
	_hand.position = at - Vector2(_hand.size.x * 0.3, -6.0 * _k())


## O botão que o treino esperava foi apertado: o jogo volta a andar.
func _tutorial_on_press() -> void:
	if not _training:
		return
	var frozen := int(_train.get("frozen", -1))
	if _ev.has(frozen):
		(_ev[frozen] as Dictionary)["freeze_step"] = int((_ev[frozen] as Dictionary).get("freeze_step", 0)) + 1
	_tutorial_resume()


func _tutorial_resume() -> void:
	_tut_wait = ""
	if not _training:
		_tut_panel.hide()
	_hand.hide()
	_hand.scale = Vector2.ONE
	if state == "tutorial":
		state = "walk"


func _tutorial_next() -> void:
	if _training and state == "training_done":
		_train_finish()


## Treino: o primeiro obstáculo de cada lição CONGELA o jogo no instante certo, com a mãozinha, até o toque certo.
func _train_freeze(i: int, event: Dictionary, t: float) -> bool:
	var data: Dictionary = _ev[i]
	if not bool(data.get("freeze", false)) or str(data.phase) != "wait" or state != "walk":
		return false
	var need := str(event.get("need", "jump"))
	var ideal_t: Dictionary = LeashRules.ideal(_game)
	var lead := float(ideal_t.jump)
	var step := int(data.get("freeze_step", 0))
	if step >= (2 if need == "double" else 1):
		return false
	var ideal := t - lead
	var wait := "jump"
	if need == "double":
		ideal = t - float(ideal_t.double_first) if step == 0 else t - float(ideal_t.double_second)
		wait = "double" if step == 0 else "double2"
	elif need == "duck":
		ideal = t - float(LeashRules.event_hw(event, _hit_window(), _game)) - float(ideal_t.duck_before)
		wait = "duck"
	if _clock < ideal:
		return false
	_clock = ideal
	_train["frozen"] = i
	_tut_since = _time
	_tut_wait = wait
	state = "tutorial"
	var st := _train_stage()
	_tut_label.text = str(_rules.training.get("second_tap", "")) if wait == "double2" else str(st.get("text", ""))
	_tut_panel.show()
	_tutorial_show_hand(wait)
	return true


func _train_cfg() -> Dictionary:
	return _rules.get("training", {})


func _train_stage() -> Dictionary:
	var stages: Array = _train_cfg().get("stages", [])
	return stages[mini(int(_train.get("stage", 0)), stages.size() - 1)]


## Obstáculos de cada lição, errando ou acertando: o 1º com a mãozinha e o 2º sozinho.
func _train_need() -> int:
	return maxi(1, int(_train_stage().get("count", 2)))


func _train_start() -> void:
	_train = {"stage": 0, "hits": 0, "tries": 0, "frozen": -1, "spawn_at": -1.0}
	_score.hide()
	_tut_label.text = str(_train_stage().get("text", ""))
	_tut_panel.show()
	_train_spawn(true)


## Põe o próximo obstáculo a caminho (devagar). `guided` = congela o jogo na hora certa, com a mãozinha.
func _train_spawn(guided: bool) -> void:
	var cfg := _train_cfg()
	var st := _train_stage()
	var pick := st
	var ids: Array = pick.get("obstacles", ["puddle"])
	var t_abs := _clock + float(cfg.get("gap", 3.0) if int(_train.tries) == 0 else cfg.get("next_gap", 2.4))
	var event := {"i": _events.size(), "t": t_abs / _duration, "kind": "obstacle", "id": str(ids[int(_train.tries) % ids.size()]), "fam": str(pick.fam), "need": str(pick.need)}
	_events.append(event)
	_ev[int(event.i)] = {"phase": "wait", "freeze": guided, "freeze_step": 0}


func _train_graded(i: int, grade: String) -> void:
	var st := _train_stage()
	var missed := grade == "miss"
	_train["tries"] = int(_train.tries) + 1
	if missed:
		_pop(str(st.get("retry", "Quase!")), "missing")
	else:
		_train["hits"] = int(_train.hits) + 1
		_pop(str(st.get("ok", "Isso!")), "gold")
		Haptics.success()
		_sparkle(_tiro_foot() + Vector2(0, -50.0 * _k()), 8, "spark")
	if int(_train.tries) < _train_need():
		_tut_label.text = str(st.get("text", ""))  # o 2º é sozinho: volta a instrução inteira
		_train_spawn(missed)  # errou com a mãozinha: ela volta no segundo
		return
	# Errar não prende ninguém: depois de `count` obstáculos a lição segue (o primeiro passeio de verdade é calmo).
	_train["stage"] = int(_train.stage) + 1
	_train["hits"] = 0
	_train["tries"] = 0
	if int(_train.stage) >= (_train_cfg().stages as Array).size():
		_train_done()
		return
	_tut_label.text = str(_train_stage().get("text", ""))
	_train_spawn(true)


func _train_done() -> void:
	state = "training_done"
	var cfg := _train_cfg()
	_tut_label.text = "%s\n%s" % [str(cfg.get("arrival_title" if _arrival else "done_title", "Pronto!")), str(cfg.get("arrival_text" if _arrival else "done_text", ""))]
	_tut_panel.show()
	_tut_button.text = str(cfg.get("go" if _arrival else "back", "Ir"))
	_tut_button.show()
	_finish.hide()  # acabou: a única saída é o botão do cartão
	_hand.hide()
	_set_hint("")
	_layout()
	_sparkle(_tiro_foot() + Vector2(0, -60.0 * _k()), 14, "heart")
	Haptics.success()


## O botão do cartão final: conta o treino e, na primeira vez (a chegada), entra na Praça.
func _train_finish() -> void:
	if finished:
		return
	var go := _arrival
	GameState.finish_leash_training()
	finished = true
	state = "done"
	_release_host()
	current = null
	hide()
	queue_free()
	if go:
		Events.world_requested.emit("park", "")


# --- Texto, estalos e efeitos --------------------------------------------------------------------------------------

func _say_text(text: String) -> void:
	if text == "":
		return
	var label := _say.find_child("Text", true, false) as Label
	if label != null:
		label.text = text
	_say.show()
	_say.reset_size()
	_say_until = _time + 1.4


const LevelUi := preload("res://scripts/ui/leash_level_ui.gd")

var _three_said := false
var _final_said := false


## A novidade do nível e a altura da faixa (a tela de plataforma troca as duas).
func _level_news(lvl: int) -> String:
	return LevelUi.news(lvl)


func _banner_y() -> float:
	return 84.0 * _k()


## Faixa rápida (~1 s, não bloqueia) com o medalhão do nível e a novidade principal. Nada no tutorial nem na primeira vez no nível 1.
func _level_banner() -> void:
	if finished or _training or not is_instance_valid(_stage):
		return
	var lvl := level()
	var first_here := GameState.progress.stat("leash_walk:" + route) == 0
	if lvl == 1 and first_here:
		return
	var news_text := ""
	if lvl >= 2 and GameState.see_leash_level(route, lvl):
		news_text = _level_news(lvl)
	var card := FrameCard.card("LevelBanner", true, 10.0, 6.0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := UiKit.vbox(0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(column)
	var row := UiKit.hbox(6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(row)
	row.add_child(LevelUi.medal(lvl, 34.0, "LevelBannerMedal"))
	var title := StepCardUi.wood(str(_texts.get("level_banner", "Nível %d")) % lvl, 20, Palette.WOOD_INK)
	title.name = "LevelBannerTitle"
	row.add_child(title)
	# Objetivo do nível: 3 patinhas no passeio inteiro levam ao próximo (no último, "Mestre do caminho").
	var goal_text := str(_texts.get("level_max", "Mestre do caminho!")) if GameState.leash_master(route) else str(_texts.get("level_goal", "Faça 3 patinhas para o Nível %d")) % (lvl + 1)
	var goal := StepCardUi.wood(goal_text, 14, Palette.WOOD_INK)
	goal.name = "LevelBannerGoal"
	goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(goal)
	if news_text != "":
		var news := StepCardUi.wood(news_text, 14, Palette.GO_INK)
		news.name = "LevelBannerNews"
		news.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(news)
	_stage.add_child(card)
	card.reset_size()
	card.position = Vector2((_stage.size.x - card.size.x) * 0.5, _banner_y())
	if Motion.reduced:
		get_tree().create_timer(1.2).timeout.connect(card.queue_free)
		return
	card.modulate.a = 0.0
	var tween := card.create_tween()
	tween.tween_property(card, "modulate:a", 1.0, 0.15)
	tween.tween_interval(0.8)
	tween.tween_property(card, "modulate:a", 0.0, 0.25)
	tween.tween_callback(card.queue_free)


func _pop(text: String, kind: String, hold: float = 0.0) -> void:
	if text == "":
		return
	# UM balão de retorno, em cima da cabeça do Tiro: o novo troca o anterior na hora.
	_clear_pops()
	var pill := FrameCard.pill(text, null, kind, "LeashPop", Callable(), 20)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(pill)
	pill.reset_size()
	# Texto longo (ex.: "3 patinhas! Termine para subir de nível") nunca passa da tela: encolhe a fonte até caber.
	var px := 20
	while pill.size.x > _stage.size.x - 16.0 and px > 14:
		px -= 1
		pill.queue_free()
		_stage.remove_child(pill)
		pill = FrameCard.pill(text, null, kind, "LeashPop", Callable(), px)
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stage.add_child(pill)
		pill.reset_size()
	# Acima do ponto mais alto do pulo: o balão nunca cobre o Tiro no ar.
	var head_y := _tiro_foot().y - (TIRO_H + JUMP_H * DOUBLE_PEAK) * _k() - pill.size.y - 4.0 * _k()
	pill.position = Vector2(clampf(_tiro.position.x + _tiro.size.x * 0.5 - pill.size.x * 0.5, 6.0, _stage.size.x - pill.size.x - 6.0), maxf(head_y, 4.0))
	if Motion.reduced:
		get_tree().create_timer(0.6 + hold).timeout.connect(pill.queue_free)
		return
	pill.pivot_offset = pill.size * 0.5
	pill.scale = Vector2(0.6, 0.6)
	var tween := pill.create_tween()
	tween.tween_property(pill, "scale", Vector2(1.15, 1.15), 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(pill, "scale", Vector2.ONE, 0.07)
	tween.tween_property(pill, "modulate:a", 0.0, 0.22).set_delay(0.2 + hold)
	tween.tween_callback(pill.queue_free)


func _sparkle(at: Vector2, count: int, kind: String) -> void:
	if Motion.reduced:
		return
	for n in count:
		var angle := TAU * float(n) / float(count) + float(n) * 0.7
		var speed := (60.0 + float((n * 37) % 50)) * _k()
		_fx_list.append({"p": at, "v": Vector2(cos(angle), sin(angle) - 0.6) * speed, "life": 0.0, "max": 0.7, "kind": kind, "r": (3.0 + float(n % 3)) * _k()})


func _dust(at: Vector2, count: int) -> void:
	if Motion.reduced:
		return
	for n in count:
		_fx_list.append({"p": at + Vector2(float(n) * 5.0 - 6.0, 0.0), "v": Vector2(float(n % 2) * 40.0 - 20.0, -28.0 - float(n) * 6.0) * _k(), "life": 0.0, "max": 0.4, "kind": "dust", "r": 3.0 * _k()})


func _splash(at: Vector2, obstacle_id: String) -> void:
	if Motion.reduced:
		return
	var kind := "drop" if obstacle_id == "puddle" else "dust"
	for n in 9:
		var angle := -PI * (0.15 + 0.7 * float(n) / 8.0)
		_fx_list.append({"p": at, "v": Vector2(cos(angle), sin(angle)) * (70.0 + float((n * 29) % 40)) * _k(), "life": 0.0, "max": 0.6, "kind": kind, "r": 3.5 * _k()})


func _tick_fx(delta: float) -> void:
	var i := 0
	while i < _fx_list.size():
		var particle := _fx_list[i]
		particle["life"] = float(particle.life) + delta
		particle["v"] = (particle.v as Vector2) + Vector2(0, 160.0 * _k()) * delta
		particle["p"] = (particle.p as Vector2) + (particle.v as Vector2) * delta
		if float(particle.life) >= float(particle.max):
			_fx_list.remove_at(i)
		else:
			i += 1


func _friend_name(id: String) -> String:
	return str(Database.friends.get("friends", {}).get(id, {}).get("name", id.capitalize()))


func _yard_tex(file: String) -> Texture2D:
	return _any_tex(YARD + file + ".png")


## Quadro de `ui/leash/<nome>.png` (cache; nulo se faltar).
func _leash_tex(file: String) -> Texture2D:
	var path := DogArt.walk_path(file) if file.begins_with("tiro_") else LEASH + file + ".png"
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


func _ground_y() -> float:
	return _stage.size.y * GROUND


func _tiro_foot() -> Vector2:
	return Vector2(TIRO_X * _stage.size.x, _ground_y() + 10.0 * _k())


## Onde o evento `i` está agora (pé do objeto, no palco): chega na altura do Tiro no instante `t` do plano.
func _object_pos(i: int) -> Vector2:
	var event: Dictionary = _events[i]
	var t := float(event.t) * _duration
	var away := (t - _clock) * PX_PER_SECOND * _pressa() * _k()
	if bool(event.get("fast", false)):
		away *= float(_game.get("fast_factor", 1.6))  # bola e passarinho chegam mais rápido (a hora de passar é a mesma)
	return Vector2(_tiro_foot().x + away, _ground_y() + 6.0 * _k())


func _layout_actors() -> void:
	if _stage == null:
		return
	var k := _k()
	var ground := _ground_y()
	var lais_h := LAIS_H * k
	var lais_tex := _leash_tex("lais_walk_0")
	var lais_w := lais_h * lais_tex.get_width() / lais_tex.get_height()
	var lais_foot := Vector2(LAIS_X * _stage.size.x, ground + 6.0 * k)
	var idle := state in ["standoff", "tutorial", "ending"]
	var bob := 0.0 if Motion.reduced or idle else absf(sin(_phase * 1.4)) * 3.0 * k
	_lais.size = Vector2(lais_w, lais_h)
	_lais.position = lais_foot - Vector2(lais_w * 0.5, lais_h + bob)
	var tex := _tiro_frame()
	var height := TIRO_H * k * (1.12 if _time < _scared_until else 1.0)
	var own := DogArt.walk_info(_tiro_name)   # fase com o passeio dela: tela, pé e argola de cada desenho
	if not own.is_empty():
		height *= float(own.get("k", 1.0))
	var width := height * tex.get_width() / tex.get_height()
	var lift := _h * JUMP_H * k
	if _h <= 0.0 and _time < _hop_until:
		lift = sin(clampf((_hop_until - _time) / 0.4, 0.0, 1.0) * PI) * 10.0 * k
	var foot := _tiro_foot() - Vector2(0.0, lift)
	if _time < _scared_until and not Motion.reduced:
		foot.x += sin(_time * 38.0) * 1.6 * k
	if _time < _stumble_until:
		foot.x += 12.0 * k * clampf((_stumble_until - _time) / 0.55, 0.0, 1.0)
	# Falta desenhar o Tiro abaixado deste passeio antigo no filhote: por enquanto ele encolhe.
	var sx := 1.0
	var sy := 1.0
	if not own.is_empty():
		pass
	elif not Motion.reduced:
		if _duck_left > 0.0:
			sx = 1.12
			sy = 0.62
	elif _duck_left > 0.0:
		sx = 1.1
		sy = 0.62
	width *= sx
	height *= sy
	_tiro.size = Vector2(width, height)
	_tiro.position = foot - (Vector2(width * 0.5, height) if own.is_empty() else _spot(own, "foot"))
	# Guia: da mão da Laís à coleira; barriguda quando ele está perto, esticada quando ele puxa.
	var from := _lais.position + Vector2(lais_w * 0.78, lais_h * 0.52)
	var to := _tiro.position + (Vector2(width * 0.30, height * 0.42) if own.is_empty() else _spot(own, "collar"))
	var pts := PackedVector2Array()
	var steps := 1 if Motion.reduced else 14
	var slack := clampf(1.0 - from.distance_to(to) / (190.0 * k), 0.0, 1.0)
	for n in range(steps + 1):
		var u := float(n) / float(steps)
		var p := from.lerp(to, u)
		if steps > 1:
			p.y += sin(u * PI) * slack * 38.0 * k
		pts.append(p)
	_line.points = pts
	_line.width = 3.0 * k
	_layout_scare(k, ground)
	_layout_friend(k, ground)
	_layout_buddy(k, ground)
	_layout_overlays(k)
	_stage.position.x = sin(_time * 90.0) * 2.5 * k if _time < _shake_until and not Motion.reduced else 0.0


## O susto que está avisando ou em curso: sprite que chega da direita + balão "!".
func _layout_scare(k: float, ground: float) -> void:
	var shown := -1
	var approach := _warn_seconds() + 1.4  # o susto já aparece na beira da tela antes do aviso
	for i in range(_events.size()):
		if str(_events[i].kind) not in ["scare", "story"]:
			continue
		var phase_i := str(_ev[i].phase)
		var left := float(_events[i].t) * _duration - _clock
		if phase_i in ["warn", "hold", "standoff"] or (phase_i == "wait" and left < approach) or (phase_i == "done" and _time < float(_ev[i].get("shown_until", -1.0))):
			shown = i
			break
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
	var remaining := float(event.t) * _duration - _clock
	var phase := str(_ev[shown].phase)
	var travel := maxf(_stage.size.x - _tiro_foot().x - 70.0 * k - 90.0 * k, 60.0 * k)
	var slide := clampf(remaining / (_warn_seconds() + 1.4), 0.0, 1.0) * travel
	_scare.size = Vector2(176.0 * k, 126.0 * k)
	_scare.position = Vector2(_tiro_foot().x + 70.0 * k + slide - _scare.size.x * 0.5, ground + 16.0 * k - _scare.size.y)
	if _scare_id(event) == "friend_jump" and not Motion.reduced:
		# A Pipoca vem pulando e, no susto, cai em cima do Tiro.
		_scare.position.y -= absf(sin(_time * 11.0)) * 18.0 * k * clampf(slide / travel, 0.2, 1.0)
	_scare.set_meta("id", _scare_id(event))
	_scare.set_meta("frame", 1 if phase != "warn" else 0)
	_scare.show()
	_warn.size = Vector2(50.0 * k, 44.0 * k)
	_warn.position = _scare.position + Vector2(_scare.size.x * 0.5 - _warn.size.x * 0.5, -_warn.size.y + 18.0 * k)
	_warn.visible = phase in ["warn", "wait"] and remaining < _warn_seconds()


func _scare_id(event: Dictionary) -> String:
	return str(event.get("scare", "")) if str(event.kind) == "story" else str(event.id)


func _layout_friend(k: float, ground: float) -> void:
	var shown := -1
	for i in _events.size():
		if str(_events[i].kind) == "friend":
			shown = i
			break
	if shown < 0:
		_friend.hide()
		return
	var event: Dictionary = _events[shown]
	var t := float(event.t) * _duration
	var fx := _tiro_foot().x + 84.0 * k + maxf(0.0, t - _clock) * PX_PER_SECOND * 0.55 * k
	if _clock > t + 1.6:
		fx -= (_clock - t - 1.6) * PX_PER_SECOND * 1.4 * k
	_friend.size = Vector2(150.0 * k, 100.0 * k)
	_friend.position = Vector2(fx - _friend.size.x * 0.5, ground + 10.0 * k - _friend.size.y)
	_friend.visible = fx > -80.0 * k and fx < _stage.size.x + 80.0 * k and _clock > t - 3.5
	_friend.set_meta("id", str(event.id))


func _layout_buddy(k: float, ground: float) -> void:
	if _buddy == null:
		return
	var s := 2.4 * k
	_buddy.size = Vector2(64.0 * s, 64.0 * s)
	var bob := 0.0 if Motion.reduced or state in ["standoff", "tutorial", "ending"] else absf(sin(_phase * 1.4 + 1.0)) * 4.0 * k
	_buddy.position = Vector2(_tiro_foot().x - 62.0 * k - _buddy.size.x * 0.5, ground + 12.0 * k - _buddy.size.y - bob)
	if _leash_tex("friend_%s_walk_0" % str(_buddy.get_meta("id", ""))) != null:
		_buddy.size = Vector2(150.0 * k, 104.0 * k)
		_buddy.position = Vector2(_tiro_foot().x - 58.0 * k - _buddy.size.x * 0.5, ground + 4.0 * k - _buddy.size.y - bob)


func _draw_buddy() -> void:
	var id := str(_buddy.get_meta("id", ""))
	var idle := Motion.reduced or state in ["standoff", "tutorial", "ending"]
	var walk := _leash_tex("friend_%s_walk_%d" % [id, 0 if idle else int(_time * 7.0) % 2])
	if walk != null:
		_buddy.texture_filter = SOFT  # arte ilustrada, a mesma do encontro no caminho
		_blit(_buddy, walk)
		return
	for side: String in ["east", "west"]:
		var path := "res://assets/sprites/characters/dog_%s/rotations/%s.png" % [id, side]
		if ResourceLoader.exists(path):
			_buddy.draw_texture_rect(_any_tex(path), Rect2(Vector2.ZERO, _buddy.size), false)
			return


func _layout_overlays(k: float) -> void:
	_ring.visible = state == "standoff" or _hold_active()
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


## Um susto comum está sendo segurado (entre a chegada e o fim do 1,2 s).
func _hold_active() -> bool:
	for i in range(_first, _events.size()):
		if str(_ev[i].phase) == "hold":
			return true
	return false


func _hold_fraction() -> float:
	if state == "standoff":
		return clampf(_hold_acc / float(_rules.get("hold_seconds", 1.2)), 0.0, 1.0)
	for i in range(_first, _events.size()):
		if str(_ev[i].phase) == "hold":
			var t := float(_events[i].t) * _duration
			return clampf((_clock - t) / float(_rules.get("hold_seconds", 0.7)), 0.0, 1.0)
	return 0.0


## Ponto do desenho de agora (pé ou argola da coleira) em px da tela, dentro do `_tiro`.
func _spot(info: Dictionary, key: String) -> Vector2:
	return Vector2(float(info[key][0]) / float(info.size[0]), float(info[key][1]) / float(info.size[1])) * _tiro.size


func _tiro_frame() -> Texture2D:
	if not DogArt.walk_data().is_empty():
		_tiro_name = _own_pose()
		return _leash_tex(_tiro_name)
	var alt := 0 if Motion.reduced else 1
	if _time < _scared_until:
		return _leash_tex("tiro_scared_%d" % ((int(_time * 6.0) % 2) * alt))
	if _time < _stumble_until:
		return _leash_tex("tiro_pull_%d" % ((int(_time * 8.0) % 2) * alt))
	if state == "ending":
		return _leash_tex("tiro_proud")
	if _duck_left > 0.0:
		var duck_tex := _leash_tex("tiro_duck_%d" % (0 if _duck_since < 0.15 else 1))
		return duck_tex if duck_tex != null else _leash_tex("tiro_walk_%d" % (int(_phase) % 6))
	if _jump_t >= 0.0:
		var jump_tex := _leash_tex("tiro_jump_%d" % (0 if _vy > 0.0 else 1))
		return jump_tex if jump_tex != null else _leash_tex("tiro_walk_2")
	if state in ["standoff", "tutorial"] or _hold_active():
		return _leash_tex("tiro_walk_0")
	if _meet_id != "" and _time < _meet_until:
		return _leash_tex("tiro_greet_%d" % ((int(_time * 5.0) % 2) * alt))
	return _leash_tex("tiro_walk_%d" % (int(_phase) % 6))


## A fase com passeio próprio: andar e correr são quadros de vídeo, e cada pose parada é um desenho só.
func _own_pose() -> String:
	if _time < _scared_until:
		return "tiro_scared_0"
	if _time < _stumble_until:
		return "tiro_hurt"
	if state == "ending":
		return "tiro_proud"
	if _duck_left > 0.0:
		return "tiro_slide" if _duck_since < 0.15 else "tiro_crawl_%d" % (int(_phase * 0.8) % 2)
	if _jump_t >= 0.0:
		return "tiro_rise" if _vy > 1.4 else ("tiro_fall" if _vy < -1.4 else "tiro_apex")
	if state in ["standoff", "tutorial"] or _hold_active():
		return "tiro_walk_4"
	if _meet_id != "" and _time < _meet_until:
		return "tiro_greet_0"
	return DogArt.walk_step("walk", _phase / 6.0)


func _refresh_hud() -> void:
	var message := ""
	if _tut_wait != "" or _training:
		message = ""
	elif _resume_left > 0.0:
		message = str(_texts.get("hint_resume", ""))
	elif state == "standoff":
		message = str(_texts.get("hint_hold", ""))
	elif _scare_open():
		message = str(_texts.get("hint_hold", ""))
	elif state == "walk" and _jump_ahead():
		message = str(_texts.get("hint_jump", ""))
	_set_hint(message)
	_finish.visible = state not in ["ending", "done", "training_done"] and not finished


## Falta pouco para um obstáculo ou petisco chegar (dica "Toque para pular!", só nos dois primeiros do passeio).
func _jump_ahead() -> bool:
	if _jumps_seen >= 2:
		return false
	for i in range(_first, _events.size()):
		if str(_events[i].kind) in ["obstacle", "treat"] and str(_events[i].get("need", "jump")) == "jump" and str(_ev[i].phase) == "wait":
			var remaining := float(_events[i].t) * _duration - _clock
			return remaining < 1.3 and remaining > 0.0
	return false


func _queue_draws() -> void:
	_bg.queue_redraw()
	_objects.queue_redraw()
	_track.queue_redraw()
	_score.queue_redraw()
	_tiro.queue_redraw()
	_pad_duck.queue_redraw()
	_pad_jump.queue_redraw()
	_lais.queue_redraw()
	_ring.queue_redraw()
	_scare.queue_redraw()
	_warn.queue_redraw()
	_friend.queue_redraw()
	_fx.queue_redraw()
	if _buddy != null:
		_buddy.queue_redraw()


## Pontuação ao vivo, para a tela e os testes.
func live_score() -> int:
	return int(_live.score)


func lit_paws() -> int:
	return _lit


func combo_mult() -> int:
	return _mult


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
	var travel := _scroll * k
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
	# Bandeirinha de chegada: aparece quando o fim do passeio se aproxima.
	var flag_x := _stage.position.x + _tiro_foot().x + (_duration - _clock) * PX_PER_SECOND * _pressa() * k
	if _arrival and state == "training_done":
		flag_x = _stage.position.x + _tiro_foot().x + 150.0 * k  # a chegada à Praça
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
	var travel := _scroll * k
	for i in range(-1, 6):
		var x := fposmod(i * 190.0 * k - travel * 0.10, w + 260.0 * k) - 130.0 * k
		var cloud_y := _stage.position.y + (24.0 + float((i * 37) % 31)) * k
		_bg.draw_circle(Vector2(x, cloud_y), 18.0 * k, Color(1, 1, 1, 0.55))
		_bg.draw_circle(Vector2(x + 18.0 * k, cloud_y + 4.0 * k), 14.0 * k, Color(1, 1, 1, 0.55))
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


func _draw_lais() -> void:
	var pose := "lais_walk_%d" % (int(_phase * 0.8) % 6)
	if state == "standoff" or _hold_active():
		pose = "lais_kneel_%d" % (1 if holding else 0)
	elif state == "tutorial":
		pose = "lais_point"
	elif state == "ending":
		pose = "lais_walk_0"
	elif _time < _trip_until:
		pose = "lais_trip"
	_blit(_lais, _leash_tex(pose))


## Os dois botões grandes: PULAR (verde, direita) e AGACHAR (mel, esquerda); num susto o Agachar vira SEGURAR (coral).
func _draw_pad(node: Control, kind: String) -> void:
	var k := _k()
	var holding_mode := kind == "duck" and (_scare_open() or state == "standoff" or (_tut_wait == "hint" and _hint_id == "scare"))
	var down := _pad_down(kind)
	var face := Color("4cbf63") if kind == "jump" else (Color("ff8f6b") if holding_mode else Color("ffb730"))
	var edge := Color("2b7a3c") if kind == "jump" else (Color("b8482c") if holding_mode else Color("c9831a"))
	var depth := 6.0 * k
	var w := node.size.x
	var h := node.size.y
	var top := depth * 0.8 if down else 0.0
	var base := StyleBoxFlat.new()
	base.bg_color = edge
	base.set_corner_radius_all(int(24.0 * k))
	node.draw_style_box(base, Rect2(0.0, depth * 0.4, w, h - depth * 0.4))
	var front := StyleBoxFlat.new()
	front.bg_color = face.darkened(0.12) if down else face
	front.set_corner_radius_all(int(24.0 * k))
	front.border_color = Color(1, 1, 1, 0.55)
	front.set_border_width_all(int(3.0 * k))
	node.draw_style_box(front, Rect2(0.0, top, w, h - depth))
	# Brilho pedindo o toque (treino, aviso de susto): contorno dourado que pulsa.
	var glow := _pad_glow(kind)
	if glow > 0.0:
		var pulse := 0.6 + 0.4 * sin(_time * 7.0) if not Motion.reduced else 1.0
		var ring := StyleBoxFlat.new()
		ring.bg_color = Color(0, 0, 0, 0)
		ring.border_color = Color(1.0, 0.92, 0.45, 0.9 * pulse * glow)
		ring.set_border_width_all(int(5.0 * k))
		ring.set_corner_radius_all(int(27.0 * k))
		node.draw_style_box(ring, Rect2(-3.0 * k, top - 3.0 * k, w + 6.0 * k, h - depth + 6.0 * k))
	var names: Dictionary = _texts.get("buttons", {})
	var label := str(names.get("hold" if holding_mode else kind, ""))
	var font := HomeUi.theme(22).default_font
	var px := int(22.0 * minf(k, 1.25))
	var text_w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var icon_w := 30.0 * k
	var x0 := (w - (icon_w + 8.0 * k + text_w)) * 0.5
	var cy := top + (h - depth) * 0.5
	_draw_pad_icon(node, "hold" if holding_mode else kind, Vector2(x0 + icon_w * 0.5, cy), 15.0 * k)
	var base_y := cy + float(px) * 0.34
	node.draw_string_outline(font, Vector2(x0 + icon_w + 8.0 * k, base_y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, edge.darkened(0.3))
	node.draw_string(font, Vector2(x0 + icon_w + 8.0 * k, base_y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)


func _draw_pad_icon(node: Control, kind: String, at: Vector2, r: float) -> void:
	var ink := Color.WHITE
	var width := maxf(3.0, r * 0.3)
	match kind:
		"jump":
			node.draw_polyline(PackedVector2Array([at + Vector2(-r, r * 0.35), at + Vector2(0, -r * 0.55), at + Vector2(r, r * 0.35)]), ink, width, true)
			node.draw_polyline(PackedVector2Array([at + Vector2(-r, r * 1.0), at + Vector2(0, r * 0.1), at + Vector2(r, r * 1.0)]), Color(1, 1, 1, 0.6), width, true)
		"duck":
			node.draw_polyline(PackedVector2Array([at + Vector2(-r, -r * 0.4), at + Vector2(0, r * 0.5), at + Vector2(r, -r * 0.4)]), ink, width, true)
			node.draw_line(at + Vector2(-r * 0.9, r * 1.0), at + Vector2(r * 0.9, r * 1.0), Color(1, 1, 1, 0.6), width, true)
		_:
			# Coleira: a argola do pescoço e a guia ondulada saindo dela.
			var ring := at + Vector2(r * 0.55, -r * 0.1)
			node.draw_arc(ring, r * 0.42, 0.0, TAU, 20, ink, width, true)
			var leash := PackedVector2Array()
			for n in 9:
				var u := float(n) / 8.0
				leash.append(Vector2(lerpf(ring.x - r * 0.4, at.x - r * 1.05, u), ring.y + r * 0.1 + sin(u * PI * 2.0) * r * 0.42))
			node.draw_polyline(leash, ink, width, true)


func _pad_down(kind: String) -> bool:
	for value: Variant in _pads.values():
		if str(value) == kind:
			return true
	if kind == "jump":
		return _time - _jump_flash < 0.12
	return duck_held() or float(_m.duck) > 0.0


## O botão está sendo pedido (treino ou aviso de susto): 1,0 acende o contorno.
func _pad_glow(kind: String) -> float:
	if state == "tutorial":
		var wait := _hint_id if _tut_wait == "hint" else _tut_wait
		if kind == "duck" and wait in ["duck", "scare", "scent"]:
			return 1.0
		if kind == "jump" and wait in ["jump", "double", "double2"]:
			return 1.0
		return 0.0
	if kind == "duck" and (_scare_open() or state == "standoff"):
		return 1.0
	if kind == "jump" and not _training and state == "walk" and not _scare_open() and _jump_ahead():
		return 1.0  # os dois primeiros pulos: a dica de cima e o botão certo aceso
	return 0.0


func _draw_tiro() -> void:
	var tex := _tiro_frame()
	if tex == null:
		return
	var box := _tiro.size
	if _excite_k > 0.02:
		_tiro.draw_circle(box * 0.5, box.y * 0.62, Color(1.0, 0.85, 0.3, 0.22 * _excite_k))
	_tiro.draw_texture_rect(tex, Rect2(Vector2.ZERO, box), false)
	if _shield > 0:
		# Bandana vermelha no pescoço: o próximo erro não conta.
		var own := DogArt.walk_info(_tiro_name)
		var neck := Vector2(box.x * 0.66, box.y * 0.40) if own.is_empty() else _spot(own, "collar") - Vector2(3.0, 4.0) * box.y / 96.0
		var u := box.y / 96.0
		var bandana := PackedVector2Array([neck + Vector2(-9.0, -3.0) * u, neck + Vector2(9.0, -3.0) * u, neck + Vector2(0.0, 15.0) * u])
		_tiro.draw_colored_polygon(bandana, Color("d6453d"))
		_tiro.draw_polyline(PackedVector2Array([bandana[0], bandana[1], bandana[2], bandana[0]]), Color("7a2a24"), 1.5 * u, true)


func _jump_glow(i: int) -> float:
	if str(_ev[i].phase) != "wait" or state not in ["walk", "tutorial"]:
		return 0.0
	var event: Dictionary = _events[i]
	var ideal_t: Dictionary = LeashRules.ideal(_game)
	var need := str(event.get("need", "jump"))
	var ideal_lead := float(ideal_t.jump)
	if need == "double" or str(event.kind) == "bone":
		ideal_lead = float(ideal_t.double_first)
	elif need == "duck":
		ideal_lead = LeashRules.event_hw(event, _hit_window(), _game) + float(ideal_t.duck_before)
	var d := float(event.t) * _duration - ideal_lead - _clock
	var good := _hit_window()
	if d > 0.5 or d < -good:
		return 0.0
	return 1.0 if absf(d) <= good else 0.55


func _draw_objects() -> void:
	var k := _k()
	var w := _stage.size.x
	for i in range(_events.size() - 1, -1, -1):
		var event: Dictionary = _events[i]
		var kind := str(event.kind)
		if kind not in ["obstacle", "scent"]:
			continue
		var pos := _object_pos(i)
		if pos.x > w + 90.0 * k and bool(event.get("fast", false)) and pos.x < w + 700.0 * k and str(_ev[i].phase) == "wait":
			_draw_fast_arrow(pos, k, str(event.get("fam", "low")))  # vem rápido de fora da tela: uma setinha avisa
		if pos.x < -90.0 * k or pos.x > w + 90.0 * k:
			continue
		match kind:
			"obstacle": _draw_hazard(i, event, pos, k)
			"scent": _draw_scent(i, pos, k)


## Setinha na borda direita: um obstáculo rápido está chegando (na altura em que ele vem).
func _draw_fast_arrow(pos: Vector2, k: float, fam: String) -> void:
	var y := pos.y - (100.0 if fam == "air" else 20.0) * k
	var x := _stage.size.x - 18.0 * k
	var pulse := 1.0 if Motion.reduced else 0.7 + 0.3 * sin(_time * 18.0)
	var tri := PackedVector2Array([Vector2(x + 8.0 * k, y), Vector2(x - 8.0 * k, y - 9.0 * k), Vector2(x - 8.0 * k, y + 9.0 * k)])
	_objects.draw_colored_polygon(tri, Color(0.85, 0.27, 0.22, pulse))
	_objects.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color("5a3a1e"), 2.0 * k, true)


func _draw_hazard(i: int, event: Dictionary, pos: Vector2, k: float) -> void:
	var fam := str(event.get("fam", "low"))
	var id := str(event.id)
	var glow := _jump_glow(i)
	var pulse := 0.65 + 0.35 * (1.0 if Motion.reduced else sin(_time * 16.0))
	if fam == "air":
		# Sem sombra no chão: uma faixinha de "perigo no alto" na altura do jogador em pé.
		_draw_air_strip(pos, k, glow * pulse)
	else:
		var span := 1.8 if fam == "wide" else 1.0
		_ellipse(pos + Vector2(0, 4.0 * k), Vector2(40.0 * k * span, 9.0 * k), Color(0, 0, 0, 0.28))
		if glow > 0.0:
			_ellipse(pos + Vector2(0, 2.0 * k), Vector2(56.0 * k * span, 15.0 * k), Color(1.0, 0.9, 0.35, 0.55 * glow * pulse))
	var tex := _leash_tex("obs_" + id)
	if tex != null:
		_blit_at(_objects, tex, pos + Vector2(0, 4.0 * k), (72.0 if fam != "low" else 40.0) * k)
	else:
		_draw_hazard_code(id, pos, k)
	if str(_ev[i].phase) == "wait" and state in ["walk", "tutorial"]:
		var top := (-150.0 if fam == "air" else (-100.0 if fam == "high" else -56.0)) * k
		_draw_badge(pos + Vector2(0, top), str(event.get("need", "jump")), k)
	if bool(event.get("fast", false)) and not Motion.reduced:
		# Riscos de velocidade atrás do bicho que chega rápido.
		var y0 := pos.y - (96.0 if fam == "air" else 16.0) * k
		for n in 3:
			var ly := y0 + (float(n) - 1.0) * 9.0 * k
			_objects.draw_line(Vector2(pos.x + 26.0 * k, ly), Vector2(pos.x + (54.0 + float(n % 2) * 14.0) * k, ly), Color(1, 1, 1, 0.55), 2.5 * k)


## Faixinha amarela e preta onde o perigo começa (a cabeça do Tiro em pé); o brilho acende na hora de abaixar.
func _draw_air_strip(pos: Vector2, k: float, glow: float) -> void:
	var y := pos.y - 72.0 * k
	if glow > 0.0:
		_objects.draw_rect(Rect2(pos.x - 52.0 * k, y - 4.0 * k, 104.0 * k, 22.0 * k), Color(1.0, 0.9, 0.35, 0.4 * glow))
	_objects.draw_rect(Rect2(pos.x - 40.0 * k, y - 1.0 * k, 80.0 * k, 6.0 * k), Color("ffb53a"))
	for n in 8:
		_objects.draw_rect(Rect2(pos.x - 40.0 * k + float(n) * 10.0 * k + 2.0 * k, y - 1.0 * k, 4.0 * k, 6.0 * k), Color("5a3a1e"))


## Selo da ação certa, para ler em um segundo: seta para cima (pule), duas setas (pule de novo no ar) ou para baixo (abaixe).
func _draw_badge(at: Vector2, need: String, k: float) -> void:
	var fill := Color("fff2cf")
	var ink := Color("3c8f4b") if need != "duck" else Color("d2691e")
	_objects.draw_circle(at, 14.0 * k, Color("5a3a1e"))
	_objects.draw_circle(at, 12.0 * k, fill)
	var chevrons := 2 if need == "double" else 1
	for n in chevrons:
		var cy := (float(n) - float(chevrons - 1) * 0.5) * 7.0 * k
		var dir := 1.0 if need == "duck" else -1.0
		_objects.draw_polyline(PackedVector2Array([at + Vector2(-6.0 * k, cy - dir * 3.0 * k), at + Vector2(0.0, cy + dir * 3.0 * k), at + Vector2(6.0 * k, cy - dir * 3.0 * k)]), ink, 3.0 * k, true)


func _box(canvas: CanvasItem, rect: Rect2, fill: Color, line: float = 2.0) -> void:
	canvas.draw_rect(rect.grow(line), Color("5a3a1e"))
	canvas.draw_rect(rect, fill)


## Obstáculos desenhados em código (formas arredondadas, contorno marrom). Os PNGs `obs_<id>` de `ui/leash/` os substituem.
func _draw_hazard_code(id: String, pos: Vector2, k: float) -> void:
	var o := _objects
	var ink := Color("5a3a1e")
	match id:
		"puddle":
			_ellipse(pos + Vector2(0, 2.0 * k), Vector2(38.0 * k, 12.0 * k), Color("3f86bd"))
			_ellipse(pos + Vector2(0, 1.0 * k), Vector2(33.0 * k, 9.5 * k), Color("5fa8d8"))
			_ellipse(pos + Vector2(-8.0 * k, -1.0 * k), Vector2(15.0 * k, 4.0 * k), Color("b8e3f7"))
		"pebble":
			o.draw_circle(pos + Vector2(-9.0 * k, -9.0 * k), 13.0 * k, ink)
			o.draw_circle(pos + Vector2(-9.0 * k, -9.0 * k), 11.0 * k, Color("8a8a97"))
			o.draw_circle(pos + Vector2(10.0 * k, -7.0 * k), 11.0 * k, ink)
			o.draw_circle(pos + Vector2(10.0 * k, -7.0 * k), 9.0 * k, Color("a6a6b3"))
		"root":
			o.draw_polyline(PackedVector2Array([pos + Vector2(-34.0 * k, -2.0 * k), pos + Vector2(-14.0 * k, -22.0 * k), pos + Vector2(8.0 * k, -8.0 * k), pos + Vector2(34.0 * k, -20.0 * k)]), ink, 12.0 * k, true)
			o.draw_polyline(PackedVector2Array([pos + Vector2(-34.0 * k, -2.0 * k), pos + Vector2(-14.0 * k, -22.0 * k), pos + Vector2(8.0 * k, -8.0 * k), pos + Vector2(34.0 * k, -20.0 * k)]), Color("9a6a3a"), 7.0 * k, true)
		"log":
			_box(o, Rect2(pos.x - 32.0 * k, pos.y - 26.0 * k, 64.0 * k, 26.0 * k), Color("8a5a2b"), 2.0 * k)
			o.draw_circle(Vector2(pos.x + 32.0 * k, pos.y - 13.0 * k), 15.0 * k, ink)
			o.draw_circle(Vector2(pos.x + 32.0 * k, pos.y - 13.0 * k), 13.0 * k, Color("c58a4a"))
			o.draw_arc(Vector2(pos.x + 32.0 * k, pos.y - 13.0 * k), 7.0 * k, 0.0, TAU, 16, Color("8a5a2b"), 2.0 * k)
		"bench":
			_box(o, Rect2(pos.x - 36.0 * k, pos.y - 74.0 * k, 72.0 * k, 10.0 * k), Color("b5733a"), 2.0 * k)
			_box(o, Rect2(pos.x - 36.0 * k, pos.y - 58.0 * k, 72.0 * k, 10.0 * k), Color("b5733a"), 2.0 * k)
			_box(o, Rect2(pos.x - 38.0 * k, pos.y - 40.0 * k, 76.0 * k, 10.0 * k), Color("c98448"), 2.0 * k)
			_box(o, Rect2(pos.x - 30.0 * k, pos.y - 30.0 * k, 7.0 * k, 30.0 * k), Color("3a3a44"), 1.5 * k)
			_box(o, Rect2(pos.x + 23.0 * k, pos.y - 30.0 * k, 7.0 * k, 30.0 * k), Color("3a3a44"), 1.5 * k)
		"fence":
			_box(o, Rect2(pos.x - 36.0 * k, pos.y - 52.0 * k, 72.0 * k, 8.0 * k), Color("f2e2c0"), 2.0 * k)
			_box(o, Rect2(pos.x - 36.0 * k, pos.y - 26.0 * k, 72.0 * k, 8.0 * k), Color("f2e2c0"), 2.0 * k)
			for n in 4:
				var x := pos.x - 33.0 * k + float(n) * 22.0 * k
				o.draw_colored_polygon(PackedVector2Array([Vector2(x - 2.0 * k, pos.y - 72.0 * k), Vector2(x + 8.0 * k, pos.y - 82.0 * k), Vector2(x + 18.0 * k, pos.y - 72.0 * k), Vector2(x + 18.0 * k, pos.y), Vector2(x - 2.0 * k, pos.y)]), ink)
				o.draw_colored_polygon(PackedVector2Array([Vector2(x, pos.y - 72.0 * k), Vector2(x + 8.0 * k, pos.y - 79.0 * k), Vector2(x + 16.0 * k, pos.y - 72.0 * k), Vector2(x + 16.0 * k, pos.y - 2.0 * k), Vector2(x, pos.y - 2.0 * k)]), Color("fff3d6"))
		"wheelbarrow":
			o.draw_colored_polygon(PackedVector2Array([pos + Vector2(-34.0 * k, -50.0 * k), pos + Vector2(26.0 * k, -50.0 * k), pos + Vector2(18.0 * k, -22.0 * k), pos + Vector2(-22.0 * k, -22.0 * k)]), ink)
			o.draw_colored_polygon(PackedVector2Array([pos + Vector2(-31.0 * k, -47.0 * k), pos + Vector2(23.0 * k, -47.0 * k), pos + Vector2(16.0 * k, -25.0 * k), pos + Vector2(-20.0 * k, -25.0 * k)]), Color("4f9a6a"))
			o.draw_circle(pos + Vector2(-4.0 * k, -64.0 * k), 17.0 * k, ink)
			o.draw_circle(pos + Vector2(-4.0 * k, -64.0 * k), 15.0 * k, Color("8a6a44"))
			o.draw_circle(pos + Vector2(26.0 * k, -12.0 * k), 13.0 * k, ink)
			o.draw_circle(pos + Vector2(26.0 * k, -12.0 * k), 9.0 * k, Color("7d7d8a"))
			o.draw_line(pos + Vector2(-34.0 * k, -48.0 * k), pos + Vector2(-48.0 * k, -26.0 * k), ink, 5.0 * k)
		"big_pot":
			o.draw_circle(pos + Vector2(0, -66.0 * k), 22.0 * k, ink)
			o.draw_circle(pos + Vector2(-9.0 * k, -64.0 * k), 13.0 * k, Color("5fae56"))
			o.draw_circle(pos + Vector2(9.0 * k, -68.0 * k), 13.0 * k, Color("78c466"))
			o.draw_circle(pos + Vector2(0, -75.0 * k), 9.0 * k, Color("ef8fb0"))
			o.draw_colored_polygon(PackedVector2Array([pos + Vector2(-26.0 * k, -48.0 * k), pos + Vector2(26.0 * k, -48.0 * k), pos + Vector2(20.0 * k, 0), pos + Vector2(-20.0 * k, 0)]), ink)
			o.draw_colored_polygon(PackedVector2Array([pos + Vector2(-23.0 * k, -45.0 * k), pos + Vector2(23.0 * k, -45.0 * k), pos + Vector2(18.0 * k, -3.0 * k), pos + Vector2(-18.0 * k, -3.0 * k)]), Color("d9683a"))
		"log_big":
			_box(o, Rect2(pos.x - 22.0 * k, pos.y - 74.0 * k, 44.0 * k, 74.0 * k), Color("8a5a2b"), 2.0 * k)
			_ellipse(pos + Vector2(0, -74.0 * k), Vector2(24.0 * k, 8.0 * k), ink)
			_ellipse(pos + Vector2(0, -74.0 * k), Vector2(21.0 * k, 6.0 * k), Color("c58a4a"))
		"low_branch":
			_box(o, Rect2(pos.x - 46.0 * k, pos.y - 94.0 * k, 92.0 * k, 18.0 * k), Color("8a5a2b"), 2.0 * k)
			for n in 4:
				var lx := pos.x - 36.0 * k + float(n) * 24.0 * k
				o.draw_circle(Vector2(lx, pos.y - 98.0 * k), 12.0 * k, ink)
				o.draw_circle(Vector2(lx, pos.y - 98.0 * k), 10.0 * k, Color("5fae56"))
				o.draw_circle(Vector2(lx + 6.0 * k, pos.y - 74.0 * k), 8.0 * k, ink)
				o.draw_circle(Vector2(lx + 6.0 * k, pos.y - 74.0 * k), 6.0 * k, Color("78c466"))
		"long_puddle":
			_ellipse(pos + Vector2(0, 2.0 * k), Vector2(78.0 * k, 15.0 * k), ink)
			_ellipse(pos + Vector2(0, 1.0 * k), Vector2(74.0 * k, 12.5 * k), Color("3f86bd"))
			_ellipse(pos + Vector2(0, 0), Vector2(66.0 * k, 9.5 * k), Color("5fa8d8"))
			_ellipse(pos + Vector2(-22.0 * k, -2.0 * k), Vector2(24.0 * k, 3.5 * k), Color("b8e3f7"))
			o.draw_circle(pos + Vector2(40.0 * k, -3.0 * k), 3.5 * k, Color("e8f6ff"))
		"stream":
			o.draw_rect(Rect2(pos.x - 76.0 * k, pos.y - 12.0 * k, 152.0 * k, 17.0 * k), ink)
			o.draw_rect(Rect2(pos.x - 73.0 * k, pos.y - 9.0 * k, 146.0 * k, 11.0 * k), Color("4a95cc"))
			for n in 5:
				var wx := pos.x - 62.0 * k + float(n) * 31.0 * k + (0.0 if Motion.reduced else sin(_time * 3.0 + float(n)) * 3.0 * k)
				o.draw_line(Vector2(wx, pos.y - 5.0 * k), Vector2(wx + 14.0 * k, pos.y - 5.0 * k), Color("b8e3f7"), 2.5 * k)
			for end: float in [-1.0, 1.0]:
				o.draw_circle(Vector2(pos.x + end * 80.0 * k, pos.y - 4.0 * k), 9.0 * k, ink)
				o.draw_circle(Vector2(pos.x + end * 80.0 * k, pos.y - 4.0 * k), 7.0 * k, Color("9a9aa6"))
		"ball":
			var ball := pos + Vector2(0, -15.0 * k)
			o.draw_circle(ball, 16.0 * k, ink)
			o.draw_circle(ball, 14.0 * k, Color("e0534a"))
			var spin := 0.0 if Motion.reduced else _time * 9.0
			for n in 3:
				var a := spin + float(n) * TAU / 3.0
				o.draw_line(ball, ball + Vector2(cos(a), sin(a)) * 13.0 * k, Color("fff3d6"), 3.0 * k)
			o.draw_circle(ball, 4.0 * k, Color("fff3d6"))
		"swoop":
			var bird := pos + Vector2(0, -100.0 * k)
			var flap := 0.0 if Motion.reduced else sin(_time * 18.0) * 11.0 * k
			o.draw_colored_polygon(PackedVector2Array([bird + Vector2(-6.0 * k, -2.0 * k), bird + Vector2(-26.0 * k, -16.0 * k - flap), bird + Vector2(-16.0 * k, 4.0 * k)]), ink)
			o.draw_colored_polygon(PackedVector2Array([bird + Vector2(-6.0 * k, -2.0 * k), bird + Vector2(-23.0 * k, -14.0 * k - flap), bird + Vector2(-14.0 * k, 3.0 * k)]), Color("5f7fb8"))
			_ellipse(bird, Vector2(19.0 * k, 12.0 * k), ink)
			_ellipse(bird, Vector2(17.0 * k, 10.0 * k), Color("7d9bd0"))
			o.draw_circle(bird + Vector2(-13.0 * k, -3.0 * k), 7.5 * k, ink)
			o.draw_circle(bird + Vector2(-13.0 * k, -3.0 * k), 6.0 * k, Color("7d9bd0"))
			o.draw_colored_polygon(PackedVector2Array([bird + Vector2(-19.0 * k, -4.0 * k), bird + Vector2(-29.0 * k, 0), bird + Vector2(-19.0 * k, 2.0 * k)]), Color("f2b43a"))
			o.draw_circle(bird + Vector2(-15.0 * k, -5.0 * k), 1.8 * k, ink)
		"clothesline":
			o.draw_polyline(PackedVector2Array([pos + Vector2(-46.0 * k, -112.0 * k), pos + Vector2(0, -102.0 * k), pos + Vector2(46.0 * k, -112.0 * k)]), ink, 3.0 * k, true)
			var colors := [Color("e86a6a"), Color("6aa8e8"), Color("f2c14e")]
			for n in 3:
				var cx := pos.x - 30.0 * k + float(n) * 30.0 * k
				_box(o, Rect2(cx - 10.0 * k, pos.y - 108.0 * k + (8.0 * k if n == 1 else 0.0), 20.0 * k, 34.0 * k), colors[n], 2.0 * k)
		"butterflies":
			for n in 3:
				var bx := pos.x - 28.0 * k + float(n) * 28.0 * k
				var by := pos.y - (92.0 + float(n % 2) * 10.0) * k + (0.0 if Motion.reduced else sin(_time * 7.0 + float(n)) * 4.0 * k)
				o.draw_circle(Vector2(bx - 7.0 * k, by), 9.0 * k, ink)
				o.draw_circle(Vector2(bx + 7.0 * k, by), 9.0 * k, ink)
				o.draw_circle(Vector2(bx - 7.0 * k, by), 7.0 * k, [Color("f58fb8"), Color("f7d155"), Color("8fc5f5")][n])
				o.draw_circle(Vector2(bx + 7.0 * k, by), 7.0 * k, [Color("f58fb8"), Color("f7d155"), Color("8fc5f5")][n])
				o.draw_rect(Rect2(bx - 1.5 * k, by - 7.0 * k, 3.0 * k, 14.0 * k), ink)
		"bee":
			var bee := pos + Vector2(0, -86.0 * k + (0.0 if Motion.reduced else sin(_time * 9.0) * 4.0 * k))
			_ellipse(bee + Vector2(-8.0 * k, -12.0 * k), Vector2(10.0 * k, 7.0 * k), Color(0.85, 0.95, 1.0, 0.85))
			_ellipse(bee + Vector2(6.0 * k, -12.0 * k), Vector2(10.0 * k, 7.0 * k), Color(0.85, 0.95, 1.0, 0.85))
			_ellipse(bee, Vector2(22.0 * k, 15.0 * k), ink)
			_ellipse(bee, Vector2(20.0 * k, 13.0 * k), Color("f7d155"))
			o.draw_rect(Rect2(bee.x - 6.0 * k, bee.y - 12.0 * k, 5.0 * k, 24.0 * k), ink)
			o.draw_rect(Rect2(bee.x + 6.0 * k, bee.y - 11.0 * k, 5.0 * k, 22.0 * k), ink)
			o.draw_colored_polygon(PackedVector2Array([bee + Vector2(-20.0 * k, -2.0 * k), bee + Vector2(-30.0 * k, 0), bee + Vector2(-20.0 * k, 4.0 * k)]), ink)
		"sign":
			o.draw_line(pos + Vector2(-22.0 * k, -128.0 * k), pos + Vector2(-22.0 * k, -100.0 * k), ink, 3.0 * k)
			o.draw_line(pos + Vector2(22.0 * k, -128.0 * k), pos + Vector2(22.0 * k, -100.0 * k), ink, 3.0 * k)
			_box(o, Rect2(pos.x - 34.0 * k, pos.y - 100.0 * k, 68.0 * k, 28.0 * k), Color("f2c14e"), 2.0 * k)
			o.draw_rect(Rect2(pos.x - 2.5 * k, pos.y - 94.0 * k, 5.0 * k, 12.0 * k), ink)
			o.draw_circle(pos + Vector2(0, -77.0 * k), 3.0 * k, ink)
		_:
			_box(o, Rect2(pos.x - 26.0 * k, pos.y - 30.0 * k, 52.0 * k, 30.0 * k), Color("9a9aa6"), 2.0 * k)


func _ellipse_fx(center: Vector2, radii: Vector2, color: Color) -> void:
	_fx.draw_set_transform(center, 0.0, radii)
	_fx.draw_circle(Vector2.ZERO, 1.0, color)
	_fx.draw_set_transform(Vector2.ZERO)


func _ellipse(center: Vector2, radii: Vector2, color: Color) -> void:
	_objects.draw_set_transform(center, 0.0, radii)
	_objects.draw_circle(Vector2.ZERO, 1.0, color)
	_objects.draw_set_transform(Vector2.ZERO)


func _draw_treats(i: int, pos: Vector2, k: float) -> void:
	var event: Dictionary = _events[i]
	var shape := str(event.get("shape", "arc"))
	var got := int(_ev[i].get("got", 0))
	var open := str(_ev[i].phase) != "done"
	var glow := _jump_glow(i)
	var count := _treat_count(shape)
	if open:
		if shape != "tunnel":
			_ellipse_fx(pos + Vector2(0, 4.0 * k), Vector2(46.0 * k, 9.0 * k), Color(0, 0, 0, 0.25))
		if glow > 0.0:
			var beat := 0.65 + 0.35 * (1.0 if Motion.reduced else sin(_time * 16.0))
			_ellipse_fx(pos + Vector2(0, 2.0 * k), Vector2(60.0 * k, 14.0 * k), Color(1.0, 0.9, 0.35, 0.5 * glow * beat))
	var pull := 0.0
	if magnet_on() and open:
		pull = clampf(1.0 - (float(event.t) * _duration - _clock) / 1.6, 0.0, 1.0)
		pull *= pull
	var center := _tiro.position + _tiro.size * 0.5
	var stair_h := [0.5, 0.85, 1.2, 1.5]
	for n in count:
		if not open and n < got:
			continue
		var at := pos
		match shape:
			"stairs":
				at += Vector2((float(n) - 1.5) * 28.0 * k, -(TIRO_H + JUMP_H * float(stair_h[n])) * k)
			"tunnel":
				at += Vector2((float(n) - 1.5) * 22.0 * k, -34.0 * k)
			_:
				# Os petiscos seguem o ARCO REAL do pulo (o do Tiro): é por onde ele passa se pular no tempo certo.
				var big := shape == "arc_big"
				var spacing := (40.0 if big else 34.0) * k
				var off := (float(n) - float(count - 1) * 0.5) * spacing
				var dt := off / maxf(1.0, PX_PER_SECOND * _pressa() * k)
				var half := float(_game.get("jump_seconds", 0.85)) * 0.5 * (1.35 if big else 1.0)
				var peak := 1.6 if big else 1.0
				var arc_h := maxf(0.2, peak * (1.0 - (dt / half) * (dt / half)))
				at += Vector2(off, -(JUMP_H * arc_h + 58.0) * k)
		if pull > 0.0:
			at = at.lerp(center, pull)
		_draw_biscuit(_fx, at, k)


func _draw_biscuit(canvas: CanvasItem, at: Vector2, k: float) -> void:
	var tex := _leash_tex("treat")
	if tex != null:
		_blit_at(canvas, tex, at + Vector2(0, 12.0 * k), 24.0 * k)
	else:
		canvas.draw_circle(at, 12.5 * k, Color("5a3a1e"))
		canvas.draw_circle(at, 10.5 * k, Color("f2b94c"))
		canvas.draw_circle(at + Vector2(-3, -2) * k, 1.5 * k, Color("b9792a"))
		canvas.draw_circle(at + Vector2(3, 2) * k, 1.5 * k, Color("b9792a"))
		canvas.draw_circle(at + Vector2(2, -4) * k, 1.5 * k, Color("b9792a"))


## Osso dourado: raro, no alto (só o pulo duplo chega).
func _draw_bone(i: int, pos: Vector2, k: float) -> void:
	if str(_ev[i].phase) == "done" and int(_ev[i].get("got", 0)) > 0:
		return
	var at := pos + Vector2(0, -(TIRO_H + JUMP_H * 1.55) * k)
	var tex := _leash_tex("bone_gold")
	var twinkle := 1.0 if Motion.reduced else 0.8 + 0.2 * sin(_time * 8.0)
	_ellipse_fx(pos + Vector2(0, 4.0 * k), Vector2(30.0 * k, 7.0 * k), Color(0, 0, 0, 0.2))
	if tex != null:
		_blit_at(_fx, tex, at + Vector2(0, 14.0 * k), 28.0 * k)
	else:
		var ink := Color("5a3a1e")
		var gold := Color("f5c842")
		_fx.draw_line(at + Vector2(-16.0 * k, 0), at + Vector2(16.0 * k, 0), ink, 11.0 * k)
		_fx.draw_line(at + Vector2(-16.0 * k, 0), at + Vector2(16.0 * k, 0), gold, 7.0 * k)
		for end: float in [-1.0, 1.0]:
			for dy: float in [-5.0, 5.0]:
				_fx.draw_circle(at + Vector2(end * 18.0 * k, dy * k), 7.5 * k, ink)
				_fx.draw_circle(at + Vector2(end * 18.0 * k, dy * k), 5.5 * k, gold)
	for n in 3:
		var a := at + Vector2((float(n) - 1.0) * 22.0 * k, -14.0 * k - float(n % 2) * 8.0 * k)
		_fx.draw_line(a - Vector2(4.0 * k, 0), a + Vector2(4.0 * k, 0), Color(1, 1, 0.8, twinkle), 2.0 * k)
		_fx.draw_line(a - Vector2(0, 4.0 * k), a + Vector2(0, 4.0 * k), Color(1, 1, 0.8, twinkle), 2.0 * k)


## Poder: bolha flutuando na altura do pulo (ímã roxo, bandana vermelha, turbo laranja).
func _draw_power(i: int, event: Dictionary, pos: Vector2, k: float) -> void:
	if i in _powers:
		return
	var id := str(event.id)
	var tint := {"magnet": Color("a566d9"), "bandana": Color("e0534a"), "turbo": Color("f59a2c")}.get(id, Color("ffffff")) as Color
	var bob := 0.0 if Motion.reduced else sin(_time * 5.0 + float(i)) * 3.0 * k
	var at := pos + Vector2(0, -(TIRO_H + JUMP_H * 0.55) * k + bob)
	var tex := _leash_tex("power_" + id)
	_ellipse_fx(pos + Vector2(0, 4.0 * k), Vector2(24.0 * k, 6.0 * k), Color(0, 0, 0, 0.2))
	_fx.draw_circle(at, 26.0 * k, Color(tint.r, tint.g, tint.b, 0.22))
	if tex != null:
		_blit_at(_fx, tex, at + Vector2(0, 16.0 * k), 32.0 * k)
		return
	_fx.draw_circle(at, 21.0 * k, Color("5a3a1e"))
	_fx.draw_circle(at, 19.0 * k, Color(1, 1, 1, 0.82))
	_fx.draw_arc(at, 19.0 * k, 0.0, TAU, 28, tint, 3.0 * k, true)
	match id:
		"magnet":
			_fx.draw_arc(at + Vector2(0, 2.0 * k), 9.0 * k, PI, TAU, 14, Color("5a3a1e"), 6.0 * k, true)
			_fx.draw_arc(at + Vector2(0, 2.0 * k), 9.0 * k, PI, TAU, 14, tint, 3.5 * k, true)
			_fx.draw_rect(Rect2(at.x - 12.0 * k, at.y + 2.0 * k, 6.0 * k, 9.0 * k), Color("d6453d"))
			_fx.draw_rect(Rect2(at.x + 6.0 * k, at.y + 2.0 * k, 6.0 * k, 9.0 * k), Color("d6453d"))
		"bandana":
			var tri := PackedVector2Array([at + Vector2(-12.0 * k, -8.0 * k), at + Vector2(12.0 * k, -8.0 * k), at + Vector2(0, 11.0 * k)])
			_fx.draw_colored_polygon(tri, tint)
			_fx.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color("7a2a24"), 2.0 * k, true)
		_:
			_draw_biscuit(_fx, at + Vector2(0, 1.0 * k), k * 0.9)
			var bolt := PackedVector2Array([at + Vector2(2.0 * k, -12.0 * k), at + Vector2(-6.0 * k, 2.0 * k), at + Vector2(0, 2.0 * k), at + Vector2(-3.0 * k, 12.0 * k), at + Vector2(7.0 * k, -4.0 * k), at + Vector2(1.0 * k, -4.0 * k)])
			_fx.draw_colored_polygon(bolt, Color("ffe14d"))
			_fx.draw_polyline(PackedVector2Array([bolt[0], bolt[1], bolt[2], bolt[3], bolt[4], bolt[5], bolt[0]]), Color("8a5a00"), 1.5 * k, true)


## Achado brilhando no chão (o Tiro o pega ao passar agachado): halo dourado que pulsa, estrelinhas e a setinha para baixo.
func _draw_scent(i: int, pos: Vector2, k: float) -> void:
	if str(_ev[i].phase) == "done" and i in _dug:
		return
	var pulse := 1.0 if Motion.reduced else 0.85 + 0.15 * sin(_time * 5.0 + float(i))
	var glow := _jump_glow(i)
	var ground := pos + Vector2(0.0, 2.0 * k)
	_ellipse(ground, Vector2(34.0 * k, 9.0 * k) * pulse, Color(1.0, 0.88, 0.35, 0.45))
	_ellipse(ground, Vector2(22.0 * k, 6.0 * k) * pulse, Color(1.0, 0.95, 0.65, 0.7))
	var tex := _leash_tex("scent_glow")
	if tex != null:
		var side := 26.0 * k * 3.0 * pulse
		_objects.draw_texture_rect(tex, Rect2(Vector2(pos.x - side * 0.5, pos.y - side * 0.5 - 6.0 * k), Vector2(side, side * tex.get_height() / tex.get_width())), false)
	for n in 3:
		var bob := 0.0 if Motion.reduced else sin(_time * 4.0 + float(n) * 2.1 + float(i)) * 3.0 * k
		var at := ground + Vector2((float(n) - 1.0) * 16.0 * k, -(10.0 + float(n % 2) * 9.0) * k + bob)
		_objects.draw_line(at - Vector2(4.0 * k, 0), at + Vector2(4.0 * k, 0), Color(1, 1, 0.8, 0.9), 2.0 * k)
		_objects.draw_line(at - Vector2(0, 4.0 * k), at + Vector2(0, 4.0 * k), Color(1, 1, 0.8, 0.9), 2.0 * k)
	if glow > 0.0 and str(_ev[i].phase) == "wait":
		_draw_badge(pos + Vector2(0, -40.0 * k), "duck", k)


func _draw_friend() -> void:
	var id := str(_friend.get_meta("id", ""))
	if id == "":
		return
	var near := absf(_friend.position.x + _friend.size.x * 0.5 - _tiro.position.x - _tiro.size.x * 0.5) < 110.0 * _k()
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
	var pulse := 1.0 if Motion.reduced else 1.0 + 0.1 * sin(_time * 14.0)
	_warn.draw_set_transform(Vector2(w, h) * 0.5 * (1.0 - pulse), 0.0, Vector2(pulse, pulse))
	_warn.draw_texture_rect(_leash_tex("warn_bubble"), Rect2(Vector2.ZERO, Vector2(w, h)), false)
	var font := HomeUi.theme(26).default_font
	_warn.draw_string(font, Vector2(0, h * 0.64), "!", HORIZONTAL_ALIGNMENT_CENTER, w, int(h * 0.6), Palette.ALERT_INK)
	_warn.draw_set_transform(Vector2.ZERO)


func _draw_ring() -> void:
	var center := _ring.size * 0.5
	var radius := _ring.size.x * 0.5 - 6.0
	_ring.draw_arc(center, radius, 0.0, TAU, 40, Color(1, 1, 1, 0.55), 7.0, true)
	var fraction := _hold_fraction()
	if fraction > 0.0:
		_ring.draw_arc(center, radius, -PI * 0.5, -PI * 0.5 + TAU * fraction, 40, Palette.GO, 7.0, true)


## Estalos: brilhos dourados, corações, gotas, poeira e biscoitinhos subindo para o placar.
## Riscos de velocidade discretos na reta final e no modo empolgado (nada com Menos animação).
func _draw_speed_lines(k: float) -> void:
	if Motion.reduced or not (final_stretch() or _excited()) or state not in ["walk", "ending"]:
		return
	var w := _stage.size.x
	var ground := _ground_y()
	for n in 7:
		var lane := ground - (40.0 + float((n * 37) % 120)) * k
		var x := fposmod(float(n) * 83.0 * k - _scroll * 1.8, w + 120.0 * k) - 40.0 * k
		_fx.draw_line(Vector2(x, lane), Vector2(x + (26.0 + float(n % 3) * 10.0) * k, lane), Color(1, 1, 1, 0.45), 2.0 * k)


func _draw_fx() -> void:
	var k := _k()
	_draw_speed_lines(k)
	for i in _events.size():
		var kind := str(_events[i].kind)
		if kind in ["treat", "bone", "power"]:
			var pos := _object_pos(i)
			if pos.x > -80.0 * k and pos.x < _stage.size.x + 80.0 * k:
				match kind:
					"treat": _draw_treats(i, pos, k)
					"bone": _draw_bone(i, pos, k)
					_: _draw_power(i, _events[i], pos, k)
	if magnet_on():
		var c := _tiro.position + _tiro.size * 0.5
		var fade := clampf((_magnet_until - _clock) / 1.0, 0.0, 1.0)
		for r: float in [0.55, 0.85]:
			_fx.draw_arc(c, _tiro.size.y * r, 0.0, TAU, 32, Color(0.65, 0.4, 0.85, 0.5 * fade), 3.0 * k, true)
	for particle in _fx_list:
		var life := float(particle.life) / float(particle.max)
		var alpha := clampf(1.0 - life, 0.0, 1.0)
		var at: Vector2 = particle.p
		var r := float(particle.r)
		match str(particle.kind):
			"spark":
				_fx.draw_circle(at, r * (1.4 - life * 0.6), Color(1.0, 0.86, 0.3, alpha))
			"biscuit":
				_fx.draw_circle(at, r * 1.8, Color(0.96, 0.8, 0.4, alpha))
			"heart":
				_fx.draw_circle(at, r * 1.4, Color(0.95, 0.45, 0.55, alpha))
			"drop":
				_fx.draw_circle(at, r, Color(0.45, 0.72, 0.92, alpha))
			"star":
				var star := PackedVector2Array([at + Vector2(0, -r * 1.8), at + Vector2(r * 0.5, -r * 0.5), at + Vector2(r * 1.8, 0), at + Vector2(r * 0.5, r * 0.5), at + Vector2(0, r * 1.8), at + Vector2(-r * 0.5, r * 0.5), at + Vector2(-r * 1.8, 0), at + Vector2(-r * 0.5, -r * 0.5)])
				_fx.draw_colored_polygon(star, Color(1.0, 0.88, 0.3, alpha))
			_:
				_fx.draw_circle(at, r, Color(0.72, 0.6, 0.45, alpha * 0.8))


## Treino: as quatro lições em pílulas (na ordem), a atual dourada e enchendo com os acertos.
func _draw_train_track() -> void:
	var stages: Array = _train_cfg().get("stages", [])
	var w := _track.size.x
	var h := _track.size.y
	var weights: Array[float] = [1.0, 1.15, 1.45, 1.25]
	var total := 0.0
	for n in stages.size():
		total += weights[mini(n, weights.size() - 1)]
	var gap := 5.0
	var usable := w - gap * float(stages.size() - 1)
	var font := HomeUi.theme(12).default_font
	var x := 0.0
	for n in stages.size():
		var pill_w := usable * weights[mini(n, weights.size() - 1)] / total
		var box := Rect2(x, 2.0, pill_w, h - 4.0)
		x += pill_w + gap
		var current := n == int(_train.get("stage", 0)) and state != "training_done"
		var done := n < int(_train.get("stage", 0)) or state == "training_done"
		_track.draw_rect(box.grow(2.0), Palette.WOOD_INK)
		_track.draw_rect(box, Palette.GO if done else (Palette.WOOD_CREAM if not current else Color(1.0, 0.95, 0.75)))
		if current:
			var fraction := clampf(float(_train.get("tries", 0)) / float(maxi(1, _train_need())), 0.0, 1.0)
			_track.draw_rect(Rect2(box.position, Vector2(box.size.x * fraction, box.size.y)), Palette.HONEY)
		var st: Dictionary = stages[n]
		var label := str(st.get("name", ""))
		var ink := Color.WHITE if done else Palette.WOOD_INK
		var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		_track.draw_string(font, Vector2(box.position.x + (box.size.x - width) * 0.5, box.position.y + box.size.y * 0.5 + 4.5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink)


func _draw_track() -> void:
	if _training:
		_draw_train_track()
		return
	var w := _track.size.x
	var h := _track.size.y
	var y := h * 0.5
	_track.draw_rect(Rect2(0, y - 5.0, w, 10.0), Palette.WOOD_INK, true)
	_track.draw_rect(Rect2(2, y - 3.0, w - 4.0, 6.0), Palette.WOOD_CREAM, true)
	_track.draw_rect(Rect2(2, y - 3.0, (w - 4.0) * progress, 6.0), Palette.HONEY, true)
	for span: Variant in plan.get("segments", []):
		var x0 := clampf(float((span as Array)[0]) * w, 4.0, w - 4.0)
		var x1 := clampf(float((span as Array)[1]) * w, 4.0, w - 4.0)
		var passed := progress >= float((span as Array)[1])
		_track.draw_rect(Rect2(x0, y - 9.0, x1 - x0, 3.0), Palette.GO if passed else Color(0.45, 0.28, 0.12, 0.7), true)
	for i in _events.size():
		var event: Dictionary = _events[i]
		var x := clampf(float(event.t) * w, 6.0, w - 6.0)
		var done := str(_ev[i].phase) == "done"
		match str(event.kind):
			"scent": _track.draw_circle(Vector2(x, y), 4.0, Palette.HONEY_INK if not done else Palette.GO)
			"scare", "story": _track.draw_circle(Vector2(x, y), 5.0, Palette.ALERT if not done else Palette.GO)
			"friend": _track.draw_circle(Vector2(x, y), 5.0, Palette.SKY if not done else Palette.GO)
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


## Placar: pontos à esquerda, combo no meio e as três patinhas (acendem ao vivo) com a meta de cada uma embaixo.
func _draw_score() -> void:
	var w := _score.size.x
	var font := HomeUi.theme(24).default_font
	var small := HomeUi.theme(13).default_font
	var pulse := clampf(1.0 - (_time - _scored_pulse) / 0.35, 0.0, 1.0) if not Motion.reduced else 0.0
	var big := int(26.0 + 8.0 * pulse)
	var text := str(int(_live.score))
	_score.draw_string_outline(font, Vector2(2, 28), text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, 6, Palette.WOOD_INK)
	_score.draw_string(font, Vector2(2, 28), text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, Palette.WOOD_CREAM)
	_score.draw_string_outline(small, Vector2(2, 47), "pontos", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Palette.WOOD_INK)
	_score.draw_string(small, Vector2(2, 47), "pontos", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Palette.WOOD_CREAM)
	# Combo: só aparece de ×2 em diante.
	if _mult > 1:
		var bump := clampf(1.0 - (_time - _combo_pulse) / 0.4, 0.0, 1.0) if not Motion.reduced else 0.0
		var combo := "×%d" % _mult
		var size_px := int(26.0 + 10.0 * bump)
		var x := w * 0.46
		_score.draw_string_outline(font, Vector2(x, 30), combo, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 6, Palette.WOOD_INK)
		_score.draw_string(font, Vector2(x, 30), combo, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Palette.HONEY)
	var thresholds: Array = _game.get("paws", [0.4, 0.68])
	if not bool(plan.get("tutorial", false)):
		LevelUi._draw_medal(_score, level(), 28.0, Vector2(70.0, 40.0))
	_draw_status_chips(font, 104.0)
	var gold := _leash_tex("paw_gold")
	var empty := _leash_tex("paw_empty")
	for n in 3:
		var cx := w - 18.0 - float(2 - n) * 54.0
		var lit := n < _lit
		var grow := 1.0 + 0.5 * clampf(1.0 - (_time - _paw_pulse[n]) / 0.5, 0.0, 1.0) if not Motion.reduced else 1.0
		var side := 30.0 * grow
		var tex := gold if lit else empty
		if tex != null:
			var hop := 0.0 if Motion.reduced else 7.0 * sin(clampf((_time - _paw_pulse[n]) / 0.5, 0.0, 1.0) * PI)
			_score.draw_texture_rect(tex, Rect2(Vector2(cx - side * 0.5, 17.0 - side * 0.5 - hop), Vector2(side, side)), false)
		else:
			_score.draw_circle(Vector2(cx, 17.0), side * 0.5, Palette.HONEY if lit else Palette.WOOD_CREAM)
	# Barrinha fina de pontos embaixo das patinhas, com marcas nos limites.
	var bar_x0 := w - 18.0 - 2.0 * 54.0 - 27.0
	var bar_w := 2.0 * 54.0 + 54.0
	var fraction := clampf(float(_live.score) / maxf(float(_max_total), 1.0), 0.0, 1.0)
	_score.draw_rect(Rect2(bar_x0 - 1.0, 36.0, bar_w + 2.0, 9.0), Palette.WOOD_INK)
	_score.draw_rect(Rect2(bar_x0, 37.0, bar_w, 7.0), Color(1, 1, 1, 0.45))
	_score.draw_rect(Rect2(bar_x0, 37.0, bar_w * fraction, 7.0), Palette.HONEY)
	for threshold: Variant in thresholds:
		var mark_x := bar_x0 + bar_w * float(threshold)
		_score.draw_rect(Rect2(mark_x - 1.5, 34.0, 3.0, 13.0), Palette.WOOD_INK)
		_score.draw_rect(Rect2(mark_x - 0.5, 35.0, 1.0, 11.0), Palette.WOOD_CREAM)


## Ímã, bandana e modo empolgado ativos: três bolinhas ao lado dos pontos, com o tempo que falta em arco.
func _draw_status_chips(font: Font, x0: float) -> void:
	var powers: Dictionary = _game.get("powers", {})
	var chips: Array[Dictionary] = []
	if magnet_on():
		chips.append({"color": Color("a566d9"), "frac": clampf((_magnet_until - _clock) / float(powers.get("magnet_seconds", 6.0)), 0.0, 1.0), "mark": "U"})
	if _shield > 0:
		chips.append({"color": Color("e0534a"), "frac": 1.0, "mark": "B"})
	if _excited():
		chips.append({"color": Color("f59a2c"), "frac": clampf((float(_live.get("excited_until", 0.0)) - _clock) / float(powers.get("excited_seconds", 4.0)), 0.0, 1.0), "mark": "x2"})
	for n in chips.size():
		var c := Vector2(x0 + float(n) * 26.0, 16.0)
		_score.draw_circle(c, 11.0, Palette.WOOD_INK)
		_score.draw_circle(c, 9.0, chips[n].color)
		_score.draw_arc(c, 12.0, -PI * 0.5, -PI * 0.5 + TAU * float(chips[n].frac), 20, Palette.WOOD_CREAM, 2.5, true)
		_score.draw_string(font, c + Vector2(-8.0, 5.0), str(chips[n].mark), HORIZONTAL_ALIGNMENT_CENTER, 16.0, 11, Palette.WOOD_CREAM)
