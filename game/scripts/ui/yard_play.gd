class_name YardPlay
extends Control
## Brincadeiras do quintal do Sítio: Chuva de petiscos, Corrida no quintal e Pega no ar!, com a mesma casca (fundo,
## placar de madeira, fita, Sair e o cartão do fim). A Bolinha tem tela própria (`YardBallGame`, que estende esta classe
## para a casca do jogo tratar as brincadeiras do mesmo jeito).

const YARD_DIR := "res://assets/sprites/ui/yard/"
const TOP_DIR := "res://assets/sprites/ui/cook_together/"
const SOFT := CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
## Chuva de petiscos: linha (fração do palco) onde fica a boca do Tiro. Corrida: centro das três faixas do `run_lanes.png`.
const CATCH_Y := 0.86
const LANES := [0.205, 0.49, 0.78]
const RUN_Y := 0.84
const AIR_Y := 0.86
const AIR_X := 0.6
const AIR_FROM := Vector2(0.15, 0.74)
## Pega no ar!: altura visível de cada quadro do pulo (× altura do Tiro parado) e quanto do quadro o bicho ocupa
## (medido em `anim/jump_*.png`): pronto, agachado, subindo, no alto, caindo, pousando.
const AIR_FRAME_H: Array[float] = [1.0, 0.82, 1.02, 1.12, 0.98, 0.78]
const AIR_FRAME_FILL: Array[float] = [0.687, 0.597, 0.867, 0.99, 0.75, 0.537]
static var current: YardPlay

var kind := ""
var duo := ""  # amigo da Bolinha a dois
var round_data: Dictionary
var result: Dictionary = {}
var _stage: Control
var _score: Label
var _record: Label
var _hint: Label
var _feedback: Label
var _jump: Button
var _again: Button
var _finger := Vector2.ZERO
var _start := Vector2.ZERO
var _dragging := false
# Casca: fundo, placar de madeira e cartão do fim.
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
# Chuva de petiscos e Corrida: a partida roda aqui (sorteio pela semente da rodada) e o placar vai para o GameState no fim.
var _rng := RandomNumberGenerator.new()
var _arc_t := 0.0
var _arc_over := false
var _hearts := 3
var _points := 0
var _streak := 0
var _objs: Array[Dictionary] = []
var _pops: Array[Dictionary] = []
var _next_spawn := 0.6
var _dog_x := 0.5
var _target_x := 0.5
var _dizzy_until := -1.0
var _chomp_until := -1.0
var _safe_until := -1.0
var _lane := 1
var _scroll := 0.0
var _meters := 0.0
var _jump_at := -9.0
## Animação do Tiro: fase do ciclo de quadros (`anim/<ciclo>_0..5`), velocidade de lado (frações do palco por s) para
## acelerar e frear suave e inclinar o corpo, e o achatadinho do pouso.
var _phase := 0.0
var _dog_vx := 0.0
var _land_at := -9.0
var _letters := 0
var _swiped := false
var _last_peak := -9.0
var _throw_at := -9.0
var _held := ""


static func open() -> void:
	Places.open("farm", "week_yard")


static func menu() -> Control:
	return PlayMenuUi.yard_menu()


## `duo` = id do amigo da Bolinha a dois (só no modo "ball", aberto na `YardBallGame`).
static func start(mode: String, duo: String = "") -> void:
	if is_instance_valid(current): return
	var round := GameState.start_duo(duo) if duo != "" else GameState.start_yard_round(mode)
	if round.has("error"):
		Events.toast_requested.emit(str(round.error))
		return
	# A Bolinha tem tela própria (`YardBallGame`, motor `YardBall`).
	var game: YardPlay = load("res://scripts/ui/yard_ball_game.gd").new() if mode == "ball" else YardPlay.new()
	game.kind = mode
	game.duo = duo
	game.round_data = round
	game.name = "YardPlay"
	current = game
	Events.sheet_close_requested.emit()
	var root := GameState.get_tree().root
	var host := root.get_node_or_null("Main")
	(host if host != null else root).add_child(game)


func _ready() -> void:
	_build_ball()
	_begin()


func _begin() -> void:
	result.clear()
	_feedback.text = ""
	_again.hide()
	if _result_card != null: _result_card.hide()
	_arcade_reset()
	_sync_score()
	_stage.queue_redraw()


func _sync_score() -> void:
	_turn_label.text = str(_arcade_score())
	_score.text = ""
	_record.text = str(GameState.yard_record(kind))
	if _top != null: _top.queue_redraw()


func _process(_delta: float) -> void:
	var perf := PerfRecorder.begin()
	_process_inner(_delta)
	PerfRecorder.end("yard.process", perf)


func _process_inner(_delta: float) -> void:
	_shell_tick(_delta)
	_arcade_tick(_delta)


func _stage_input(event: InputEvent) -> void:
	_arcade_input(event)
	_stage.accept_event()


func _jump_now() -> void:
	if kind == "air":
		_air_jump()


func _finish(outcome: Dictionary) -> void:
	result = outcome
	var rewards := PackedStringArray()
	if int(outcome.happiness) > 0: rewards.append("+%d Felicidade" % int(outcome.happiness))
	if int(outcome.smart) > 0: rewards.append("Momento de Esperteza")
	if int(outcome.coins) > 0: rewards.append("+%d moedas pelo recorde" % int(outcome.coins))
	_hint.text = "Só por diversão neste período." if not outcome.rewarded else " · ".join(rewards)
	if _hint.text == "": _hint.text = "Contou para crescer!"
	_again.show()
	_show_result(outcome)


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
		if _main.has_method("set_hud_hidden"): _main.call("set_hud_hidden", "yard_play", false)
	_main = null


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		_close()


func _draw_stage() -> void:
	var perf := PerfRecorder.begin()
	_draw_stage_inner()
	PerfRecorder.end("yard.draw_stage", perf)


func _draw_stage_inner() -> void:
	match kind:
		"catch": _draw_catch()
		"run": _draw_run()
		"air": _draw_air()


func tutorial_rect() -> Rect2:
	var at := _stage.get_global_rect()
	if kind == "catch":
		var dog := at.position + Vector2(_dog_x, CATCH_Y) * _stage.size
		return Rect2(dog - Vector2(60, 90), Vector2(120, 110))
	return at


# --- Casca no quintal: arte do Scenario (tools/bolinha_art.py) ----------------------------------------------------
## Mesma casca do "Cozinhar junto": abaixo do HUD e da barra de abas (z 4), a linha 2 do HUD some e tocar numa aba sai.
## Fundo do quintal cobrindo a tela, placar de madeira sob o HUD, fita com a dica e o palco (YardStage) entre a fita e a
## cerquinha de baixo, onde ficam Sair e Pula!. As regras não mudaram: o palco continua mandando coordenadas relativas.
func _build_ball() -> void:
	z_index = 4
	z_as_relative = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	for caption: Array in [["YardTurnCaption", "Pontos"], ["YardRecordCaption", "Recorde"]]:
		_board_label(str(caption[0]), 13).text = str(caption[1])
	_feedback_pill = FrameCard.pill("", null, "gold", "YardFeedbackPill", Callable(), 16)
	_feedback_pill.custom_minimum_size.y = 36.0
	add_child(_feedback_pill)
	_feedback = _feedback_pill.find_child("Text", true, false) as Label
	_feedback.name = "YardFeedback"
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
		if host.has_method("set_hud_hidden"): host.call("set_hud_hidden", "yard_play", true)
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


func _show_result(outcome: Dictionary) -> void:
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
	_sync_score()
	_result_card.show()
	_layout_ball()
	if not Motion.reduced: Motion.pop_in(_result_card)


## Escala da tela (360 de largura = 1) e linhas fixas: placar sob o HUD, palco até a cerquinha, barra de abas embaixo.
func _k() -> float:
	return maxf(size.x, 1.0) / 360.0


func _tab_top() -> float:
	return size.y - roundf(maxf(size.x, 1.0) * 311.0 / 1080.0)


func _board_rect() -> Rect2:
	var k := _k()
	# O HUD some durante o minijogo: o placar sobe para o topo e o palco ganha a altura dele.
	return Rect2(6.0 * k, Hud.ROW1_TOP, size.x - 12.0 * k, 62.0 * k)


func _ribbon_rect() -> Rect2:
	var k := _k()
	var board := _board_rect()
	return Rect2(20.0 * k, board.end.y + 1.0 * k, size.x - 40.0 * k, 46.0 * k)


## Faixa creme do banner (`banner.png`, 900×155: creme entre x 101 e 800, meio da faixa em y 65), em px da tela.
func _banner_text_rect() -> Rect2:
	var ribbon := _ribbon_rect()
	var s := ribbon.size.y / 155.0
	var left := ribbon.position.x + 108.0 * s
	var right := ribbon.end.x - 108.0 * s
	var mid := ribbon.position.y + 65.0 * s
	return Rect2(left, mid - 15.0 * _k(), right - left, 30.0 * _k())


## Durante a Chuva e a Corrida a fita mostra o tempo, com o reloginho ao lado.
func _show_clock() -> bool:
	return not _arc_over and _hint.text.length() > 0 and _hint.text[0].is_valid_int()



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
	_place_label("YardHint", _banner_text_rect())
	_fit(_hint, _banner_text_rect().size.x, 18, 13)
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


func _shell_tick(delta: float) -> void:
	_time += delta
	if _hint != null and _ribbon_rect().size.x > 0.0:
		var text_rect := _banner_text_rect()
		var room := text_rect.size.x - (30.0 * _k() if _show_clock() else 0.0)
		_fit(_hint, room, 18, 13)
		_hint.position.x = text_rect.position.x + (30.0 * _k() if _show_clock() else 0.0) * 0.5
		_top.queue_redraw()
	_feedback_pill.visible = _feedback.text != "" and not result.get("done", false)
	if _feedback_pill.visible:
		_feedback_pill.reset_size()
		_feedback_pill.position.x = (size.x - _feedback_pill.size.x) * 0.5


func _yard_tex(file: String) -> Texture2D:
	if not _tex.has(file):
		_tex[file] = _stick_tex() if file == "stick" else load(YARD_DIR + file + ".png")
	return _tex[file]


## O graveto de mastigar usa o ícone do próprio item (pixel 32 px): dobrado em escala inteira, sem borrar, para a vovó jogar.
func _stick_tex() -> Texture2D:
	var icon := Database.item_icon("stick_chew")
	if icon == null or not UiKit.is_pixel(icon):
		return icon
	var image := icon.get_image()
	if image == null or image.is_compressed():
		return icon
	image.resize(image.get_width() * 2, image.get_height() * 2, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(image)


func _draw_field() -> void:
	if kind == "run":
		_draw_lanes()
		return
	var tex := _yard_tex("catch_field" if kind in ["catch", "air"] else "yard_field")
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
	var ball := _yard_tex("treat_bone")
	var heart_px := 24.0 * k
	var total := heart_px * 3.0 + 6.0 * k * 2.0
	for i in 3:
		var at := Vector2(mid.get_center().x - total * 0.5 + i * (heart_px + 6.0 * k), mid.get_center().y - heart_px * 0.5)
		_top.draw_texture_rect(_yard_tex("heart" if i < _hearts else "heart_empty"), Rect2(at, Vector2(heart_px, heart_px * 0.9)), false)
	_top.draw_texture_rect(ball, Rect2(left.position + Vector2(5.0, (left.size.y - 28.0 * k) * 0.5 + 0.0), Vector2(28, 28) * k), false)
	var trophy := _yard_tex("trophy")
	_top.draw_texture_rect(trophy, Rect2(right.position + Vector2(4.0, (right.size.y - 28.0 * k) * 0.5), Vector2(30, 28) * k), false)
	var ribbon := _ribbon_rect()
	_nine(_top, YARD_DIR + "banner.png", Vector4(112, 0, 106, 0), ribbon, ribbon.size.y / 155.0)
	if _show_clock():
		var text_rect := _banner_text_rect()
		var px := _hint.get_theme_font_size("font_size")
		var text_w := _hint.get_theme_font("font").get_string_size(_hint.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var icon := 24.0 * k
		var cx := text_rect.get_center().x + 15.0 * k - text_w * 0.5 - icon * 0.5 - 6.0 * k
		var clock := _yard_tex("clock")
		var dest := Vector2(icon * clock.get_width() / clock.get_height(), icon)
		_top.draw_texture_rect(clock, Rect2(Vector2(cx, text_rect.get_center().y) - dest * 0.5, dest), false)


func _shadow(at: Vector2, width: float) -> void:
	_stage.draw_set_transform(at, 0.0, Vector2(1.0, 0.32))
	_stage.draw_circle(Vector2.ZERO, width * 0.5, Color(0.16, 0.24, 0.05, 0.28), true, -1, true)
	_stage.draw_set_transform(Vector2.ZERO)


# --- Chuva de petiscos e Corrida no quintal ---------------------------------------------------------------------------
func _arcade_rules() -> Dictionary:
	return GameState.yard_arcade_rules(kind)


func _arcade_reset() -> void:
	_rng.seed = hash(int(round_data.get("id", 0)) * 7919 + Time.get_ticks_msec())
	_arc_t = 0.0
	_arc_over = false
	_hearts = int(_arcade_rules().get("hearts", 3))
	_points = 0
	_streak = 0
	_objs.clear()
	_pops.clear()
	_next_spawn = 0.8
	_dog_x = 0.5
	_target_x = 0.5
	_dizzy_until = -1.0
	_chomp_until = -1.0
	_safe_until = -1.0
	_lane = 1
	_scroll = 0.0
	_meters = 0.0
	_jump_at = -9.0
	_letters = 0
	_last_peak = -9.0
	_throw_at = -9.0
	_held = ""
	_jump.visible = kind == "air"
	_hint.text = {"catch": "Arraste para pegar os petiscos", "run": "Deslize para trocar de faixa", "air": "Toque em Pula! no alto"}.get(kind, "")


func _arcade_score() -> int:
	return _points + (int(_meters / 10.0) if kind == "run" else 0)


func _combo() -> int:
	var rules := _arcade_rules()
	return mini(1 + _streak / maxi(int(rules.get("combo_every", 3)), 1), int(rules.get("combo_max", 3)))


func _arcade_input(event: InputEvent) -> void:
	if _arc_over: return
	var point := Vector2.INF
	var pressed := false
	var released := false
	if event is InputEventScreenTouch:
		point = event.position
		pressed = event.pressed
		released = not event.pressed
	elif event is InputEventScreenDrag:
		point = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		point = event.position
		pressed = event.pressed
		released = not event.pressed
	elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		point = event.position
	if point == Vector2.INF: return
	if kind == "air":
		if pressed: _air_jump()
		return
	if kind == "catch":
		if not released: _target_x = clampf(point.x / maxf(_stage.size.x, 1.0), 0.1, 0.9)
		return
	if pressed:
		_start = point
		_swiped = false
	elif released:
		if not _swiped and point.distance_to(_start) < 18.0 * _k(): _run_jump()
	elif not _swiped and absf(point.x - _start.x) > 26.0 * _k():
		_swiped = true
		_lane = clampi(_lane + (1 if point.x > _start.x else -1), 0, LANES.size() - 1)


func _run_jump() -> void:
	if _arc_t - _jump_at >= float(_arcade_rules().get("jump_seconds", 0.6)):
		_jump_at = _arc_t


func _airborne() -> bool:
	return _arc_t - _jump_at < float(_arcade_rules().get("jump_seconds", 0.6))


func _arcade_tick(delta: float) -> void:
	_stage.queue_redraw()
	for pop: Dictionary in _pops:
		pop.t = float(pop.t) + delta
	_pops = _pops.filter(func(pop: Dictionary) -> bool: return float(pop.t) < 0.9)
	if _arc_over: return
	var rules := _arcade_rules()
	_arc_t += delta
	var p := clampf(_arc_t / float(rules.seconds), 0.0, 1.0)
	_next_spawn -= delta
	if _next_spawn <= 0.0:
		_spawn(p)
		var every: Array = rules.get("spawn_every", rules.get("throw_every", [1.0, 1.0]))
		_next_spawn = lerpf(float(every[0]), float(every[1]), p) * _rng.randf_range(0.85, 1.15)
	if kind == "air":
		_air_step(delta, rules)
	elif kind == "catch":
		_glide(_target_x, 3.0, delta)
		_phase += delta * (7.0 + 9.0 * minf(absf(_dog_vx) / 2.0, 1.0))
		_catch_step(delta, rules)
	else:
		var speed := lerpf(float(rules.speed[0]), float(rules.speed[1]), p)
		_scroll += speed * delta * _stage.size.y
		_meters += float(rules.meters_per_second) * speed / float(rules.speed[0]) * delta
		var was_air := _airborne()
		_glide(float(LANES[_lane]), 3.4, delta)
		_phase += delta * 11.0 * speed / float(rules.speed[0])
		_run_step(delta, rules, speed)
		if was_air and not _airborne(): _land_at = _arc_t
	var left := maxf(0.0, float(rules.seconds) - _arc_t)
	if _arc_t > 2.5:
		var clock := "0:%02d" % ceili(left)
		_hint.text = clock + ("  ·  Combo x%d" % _combo() if kind in ["catch", "air"] and _combo() > 1 else "")
	_sync_score()
	if left <= 0.0 or _hearts <= 0:
		_end_arcade()


## Anda até `target` acelerando e freando (mola amortecida), no máximo `top` frações do palco por segundo.
func _glide(target: float, top: float, delta: float) -> void:
	if Motion.reduced:
		_dog_x = move_toward(_dog_x, target, top * delta)
		_dog_vx = 0.0
		return
	var want := clampf((target - _dog_x) * 16.0, -top, top)
	_dog_vx = lerpf(_dog_vx, want, 1.0 - exp(-20.0 * delta))
	_dog_x += _dog_vx * delta
	if absf(target - _dog_x) < 0.002 and absf(_dog_vx) < 0.05:
		_dog_x = target
		_dog_vx = 0.0


## Quadro `anim/<ciclo>_<n>` (6 por ciclo).
func _frame(cycle: String, index: int) -> Texture2D:
	return _yard_tex("anim/%s_%d" % [cycle, posmod(index, 6)])


## Desenha um quadro com o pé no meio de baixo em `foot`, altura `height`, espelhado, inclinado e achatado.
func _draw_frame(tex: Texture2D, foot: Vector2, height: float, flip: bool = false, tilt: float = 0.0, squash: Vector2 = Vector2.ONE, alpha: float = 1.0) -> Rect2:
	var dest := Vector2(height * tex.get_width() / tex.get_height(), height)
	_stage.draw_set_transform(foot, tilt, Vector2(-squash.x if flip else squash.x, squash.y))
	_stage.draw_texture_rect(tex, Rect2(Vector2(-dest.x * 0.5, -dest.y), dest), false, Color(1, 1, 1, alpha))
	_stage.draw_set_transform(Vector2.ZERO)
	return Rect2(foot - Vector2(dest.x * 0.5 * squash.x, dest.y * squash.y), dest * squash)


func _spawn(p: float) -> void:
	var rules := _arcade_rules()
	var item := {"y": -0.06, "done": false, "seed": _rng.randf() * TAU}
	if kind == "air":
		_air_spawn(p, rules, item)
		return
	if kind == "catch":
		var bad_chance := lerpf(float(rules.bad_chance[0]), float(rules.bad_chance[1]), p)
		if _rng.randf() < bad_chance:
			item.id = str(rules.bad[_rng.randi_range(0, rules.bad.size() - 1)])
			item.bad = true
		elif _rng.randf() < float(rules.gold_chance):
			item.id = "gold"
		else:
			item.id = ["bone", "apple", "carrot"][_rng.randi_range(0, 2)]
		item.x = _rng.randf_range(0.12, 0.88)
		item.base_x = item.x
		item.speed = lerpf(float(rules.fall_speed[0]), float(rules.fall_speed[1]), p) * _rng.randf_range(0.9, 1.15)
	else:
		item.lane = _rng.randi_range(0, LANES.size() - 1)
		var r := _rng.randf()
		if r < float(rules.bad_chance):
			item.id = str(rules.bad[_rng.randi_range(0, rules.bad.size() - 1)])
			item.bad = true
		elif r < float(rules.bad_chance) + float(rules.letter_chance):
			item.id = "letter"
			item.letter = _letters
		else:
			item.id = "treat"
	_objs.append(item)


func _pop(text: String, at: Vector2, color: Color = Palette.WOOD_CREAM) -> void:
	_pops.append({"text": text, "at": at, "t": 0.0, "color": color})


func _hurt() -> void:
	if _arc_t < _safe_until: return
	_hearts -= 1
	_streak = 0
	_dizzy_until = _arc_t + 0.8
	_safe_until = _arc_t + 1.2
	Haptics.error()
	_pop("Ai!", Vector2(_dog_x, ({"catch": CATCH_Y, "air": AIR_Y}.get(kind, RUN_Y) as float) - 0.2), Color("ff8d7a"))


func _catch_step(delta: float, rules: Dictionary) -> void:
	for item: Dictionary in _objs:
		item.y = float(item.y) + float(item.speed) * delta
		if item.id == "bee":
			item.x = clampf(float(item.base_x) + sin(_arc_t * 3.2 + float(item.seed)) * 0.12, 0.06, 0.94)
		if item.done or float(item.y) < CATCH_Y - 0.13 or float(item.y) > CATCH_Y - 0.02: continue
		if absf(float(item.x) - _dog_x) > 0.11: continue
		item.done = true
		if item.get("bad", false):
			_hurt()
			continue
		var before := _combo()
		_streak += 1
		var got := int(rules.items.get(item.id, 1)) * _combo()
		_points += got
		_chomp_until = _arc_t + 0.35
		_pop("+%d" % got, Vector2(float(item.x), float(item.y) - 0.06), Color("ffd34d") if item.id == "gold" else Palette.WOOD_CREAM)
		if _combo() > before: _feedback.text = "Combo x%d!" % _combo()
	for item: Dictionary in _objs:
		if not item.done and float(item.y) > 1.05 and not item.get("bad", false):
			_streak = 0  # deixou cair: o combo recomeça
	_objs = _objs.filter(func(item: Dictionary) -> bool: return not item.done and float(item.y) < 1.08)


func _run_step(delta: float, rules: Dictionary, speed: float) -> void:
	var lane_now := 0
	for i in LANES.size():
		if absf(float(LANES[i]) - _dog_x) < absf(float(LANES[lane_now]) - _dog_x): lane_now = i
	for item: Dictionary in _objs:
		item.y = float(item.y) + speed * delta
		if item.done or int(item.lane) != lane_now or absf(float(item.y) - (RUN_Y - 0.05)) > 0.05: continue
		if item.get("bad", false):
			if _airborne():
				item.done = true
				_points += 1
				_pop("Pulou! +1", Vector2(_dog_x, RUN_Y - 0.22))
			else:
				item.done = true
				_hurt()
			continue
		item.done = true
		if item.id == "letter":
			_points += int(rules.items.letter)
			_letters += 1
			if _letters >= rules.letters.size():
				_letters = 0
				_points += int(rules.letter_bonus)
				_feedback.text = "T-I-R-O! +%d" % int(rules.letter_bonus)
			else:
				_pop(str(rules.letters[_letters - 1]), Vector2(_dog_x, RUN_Y - 0.2), Color("ffd34d"))
		else:
			_points += int(rules.items.treat)
			_chomp_until = _arc_t + 0.25
			_pop("+1", Vector2(_dog_x, RUN_Y - 0.2))
	_objs = _objs.filter(func(item: Dictionary) -> bool: return float(item.y) < 1.1 and not (item.done and item.get("bad", false) == false))


func _end_arcade() -> void:
	_arc_over = true
	_objs.clear()
	_jump.hide()
	var outcome := GameState.yard_arcade_finish(int(round_data.id), _arcade_score())
	if outcome.is_empty():
		GameState.cancel_yard_round(int(round_data.id))
		outcome = {"done": true, "rewarded": false, "happiness": 0, "smart": 0, "coins": 0, "score": _arcade_score(), "record": GameState.yard_record(kind)}
	_finish(outcome)


func _draw_item(file: String, center: Vector2, width: float, flip: bool = false, alpha: float = 1.0) -> void:
	var tex := _yard_tex(file)
	var dest := Vector2(width, width * tex.get_height() / tex.get_width())
	var rect := Rect2(center - dest * 0.5, dest)
	if flip:
		_stage.draw_set_transform(Vector2(rect.get_center().x * 2.0, 0.0), 0.0, Vector2(-1, 1))
	_stage.draw_texture_rect(tex, rect, false, Color(1, 1, 1, alpha))
	_stage.draw_set_transform(Vector2.ZERO)


func _draw_pops(k: float) -> void:
	var font := HomeUi.theme(18).default_font
	for pop: Dictionary in _pops:
		var t := float(pop.t)
		var at := (pop.at as Vector2) * _stage.size - Vector2(40.0 * k, t * 40.0 * k)
		var color: Color = pop.color
		color.a = 1.0 - t / 0.9
		var ink := Palette.WOOD_INK
		ink.a = color.a
		var px := int(round(22.0 * k))
		_stage.draw_string_outline(font, at, str(pop.text), HORIZONTAL_ALIGNMENT_CENTER, 80.0 * k, px, 5, ink)
		_stage.draw_string(font, at, str(pop.text), HORIZONTAL_ALIGNMENT_CENTER, 80.0 * k, px, color)


func _tiro_alpha() -> float:
	return 0.45 if _arc_t < _safe_until and fmod(_arc_t, 0.2) < 0.1 and not _arc_over else 1.0


func _draw_catch() -> void:
	var k := _k()
	var extent := _stage.size
	for item: Dictionary in _objs:
		var file := "treat_" + str(item.id) if not item.get("bad", false) else "bad_" + str(item.id)
		var width := (60.0 if item.id == "gold" else 52.0) * k
		var at := Vector2(float(item.x), float(item.y)) * extent
		if item.id == "gold" and not Motion.reduced:
			_stage.draw_circle(at, 26.0 * k, Color(1.0, 0.86, 0.3, 0.25 + 0.1 * sin(_time * 8.0)))
		_draw_item(file, at, width, item.id == "bee" and cos(_arc_t * 3.2 + float(item.seed)) > 0.0)
	var base := Vector2(_dog_x, CATCH_Y) * extent
	var pose := ""
	if _arc_t < _dizzy_until: pose = "tiro_dizzy"
	elif _arc_t < _chomp_until: pose = "tiro_chomp"
	_shadow(base + Vector2(0, 52.0 * k), 70.0 * k)
	var height := 108.0 * k
	if pose == "":
		# Pulinhos no lugar olhando para cima; corre mais rápido e inclina para o lado em que está indo.
		var tilt := 0.0 if Motion.reduced else clampf(_dog_vx * 0.09, -0.22, 0.22)
		var tex := _frame("catch", 0 if Motion.reduced else int(_phase))
		_draw_frame(tex, base + Vector2(0, height * 0.68), height * 1.04, false, tilt, Vector2.ONE, _tiro_alpha())
	else:
		var tex := _yard_tex(pose)
		var dest := Vector2(height * tex.get_width() / tex.get_height(), height)
		_stage.draw_texture_rect(tex, Rect2(base + Vector2(-dest.x * 0.5, -dest.y * 0.32), dest), false, Color(1, 1, 1, _tiro_alpha()))
	_draw_pops(k)
	_draw_slide_hint(k, base)


## Mãozinha de dica nos primeiros segundos: arrasta de um lado para o outro (Chuva) ou desliza e toca (Corrida).
func _draw_slide_hint(k: float, base: Vector2) -> void:
	if _arc_t > 2.4 or _arc_over or Motion.reduced: return
	var tex := _yard_tex("hand")
	var dest := Vector2(42.0, 42.0 * tex.get_height() / tex.get_width()) * k
	var sway := sin(_time * 3.0) * 46.0 * k
	var tip := base + Vector2(sway, 92.0 * k)
	var arrow_y := tip.y - 8.0 * k
	_stage.draw_line(Vector2(base.x - 56.0 * k, arrow_y), Vector2(base.x + 56.0 * k, arrow_y), Color(1, 1, 1, 0.8), 3.0 * k, true)
	for side in [-1.0, 1.0]:
		var end := Vector2(base.x + side * 60.0 * k, arrow_y)
		_stage.draw_colored_polygon(PackedVector2Array([end, end - Vector2(side * 9.0, -6.0) * k, end - Vector2(side * 9.0, 6.0) * k]), Color(1, 1, 1, 0.8))
	_stage.draw_texture_rect(tex, Rect2(tip - Vector2(dest.x * 0.24, dest.y * 0.04), dest), false)


func _draw_lanes() -> void:
	var tex := _yard_tex("run_lanes")
	var h := size.x * tex.get_height() / tex.get_width()
	var offset := fmod(_scroll, h)
	var y := offset - h
	while y < size.y:
		_bg.draw_texture_rect(tex, Rect2(0.0, y, size.x, h), false)
		y += h


func _draw_run() -> void:
	var k := _k()
	var extent := _stage.size
	_bg.queue_redraw()
	var files := {"mud": "run_mud", "hen": "hen", "bucket": "bucket", "treat": "treat_bone"}
	var widths := {"mud": 84.0, "hen": 64.0, "bucket": 60.0, "treat": 46.0, "letter": 48.0}
	var rules := _arcade_rules()
	for item: Dictionary in _objs:
		var at := Vector2(float(LANES[int(item.lane)]), float(item.y)) * extent
		var file := str(files.get(item.id, "treat_bone"))
		if item.id == "letter": file = "letter_" + str(rules.letters[int(item.letter) % rules.letters.size()]).to_lower()
		if item.id in ["hen", "bucket"]:
			_shadow(at + Vector2(0, 20.0 * k), 46.0 * k)
		var bob := sin(_time * 6.0 + float(item.seed)) * 3.0 * k if item.id in ["treat", "letter"] and not Motion.reduced else 0.0
		_draw_item(file, at + Vector2(0, bob), float(widths.get(item.id, 40.0)) * k, item.id == "hen" and sin(float(item.seed)) > 0.0)
	var base := Vector2(_dog_x, RUN_Y) * extent
	var air := _airborne()
	var lift := 0.0
	if air:
		lift = sin(clampf((_arc_t - _jump_at) / float(rules.get("jump_seconds", 0.6)), 0.0, 1.0) * PI) * 46.0 * k
	_shadow(base + Vector2(0, 40.0 * k), (60.0 - lift * 0.3) * k)
	var step := posmod(int(_phase), 6)
	if not _arc_over and not air and not Motion.reduced and step in [0, 1, 3, 4]:
		# Poeirinha da pata que acabou de bater no chão (esquerda nos quadros 0-1, direita nos 3-4).
		_draw_item("dust", base + Vector2((-18.0 if step < 2 else 18.0) * k, 46.0 * k), 26.0 * k, step >= 3, 0.7)
	var height := 96.0 * k
	var tilt := 0.0 if Motion.reduced else clampf(_dog_vx * 0.1, -0.25, 0.25)
	if _arc_t < _dizzy_until or air:
		var tex := _yard_tex("tiro_dizzy" if _arc_t < _dizzy_until else "tiro_back_jump")
		var stretch := Vector2(0.94, 1.08) if air and not Motion.reduced else Vector2.ONE
		_draw_frame(tex, base + Vector2(0, height * 0.5 - lift), height, false, tilt, stretch, _tiro_alpha())
	else:
		# Corrida de costas em 6 quadros; achata um pouquinho logo depois de pousar.
		var land := clampf((_arc_t - _land_at) / 0.16, 0.0, 1.0)
		var squash := Vector2.ONE if Motion.reduced else Vector2(1.0 + 0.12 * (1.0 - land), 1.0 - 0.14 * (1.0 - land))
		_draw_frame(_frame("back", 0 if Motion.reduced else int(_phase)), base + Vector2(0, height * 0.5), height * 1.03, false, tilt, squash, _tiro_alpha())
	# Letras T-I-R-O já pegas, no canto de cima do palco.
	var tile := 26.0 * k
	for i in rules.letters.size():
		var at := Vector2(extent.x - (rules.letters.size() - i) * (tile + 4.0 * k) - 6.0 * k, 54.0 * k)
		_stage.draw_texture_rect(_yard_tex("letter_" + str(rules.letters[i]).to_lower()), Rect2(at, Vector2(tile, tile)), false, Color.WHITE if i < _letters else Color(0.42, 0.38, 0.34, 0.95))
	_draw_pops(k)
	if _arc_t < 2.4 and not _arc_over and not Motion.reduced:
		_draw_slide_hint(k, base + Vector2(0, -10.0 * k))


# --- Pega no ar! -------------------------------------------------------------------------------------------------------
## A vovó, atrás da moita, joga bolinha, osso e frisbee em arco (às vezes um sapato velho). A coisa passa pelo ponto mais
## alto bem em cima do Tiro; tocar em Pula! (ou em qualquer lugar do palco) faz ele saltar, e no alto do pulo ele morde o
## que estiver ali. Na hora certa = Perfeito! (dobra); sapato na boca tira um coração.
func _air_height() -> float:
	return 104.0 * _k()


func _air_lift_max() -> float:
	return minf(_stage.size.y * 0.27, 150.0 * _k())


## Onde fica a boca do Tiro no alto do pulo, em px do palco (a argola dourada mostra esse ponto).
func _air_mouth() -> Vector2:
	var base := Vector2(AIR_X, AIR_Y) * _stage.size
	return base - Vector2(0.0, _air_lift_max() + _air_height() * 0.66)


func _air_jump() -> void:
	if _arc_over or result.get("done", false): return
	var js := float(_arcade_rules().get("jump_seconds", 0.62))
	if _arc_t - _jump_at < js: return
	_jump_at = _arc_t
	_swiped = false  # aqui quer dizer: o alto deste pulo ainda não foi conferido
	Haptics.tap()


func _air_spawn(p: float, rules: Dictionary, item: Dictionary) -> void:
	var flight := lerpf(float(rules.flight[0]), float(rules.flight[1]), p) * _rng.randf_range(0.92, 1.08)
	var start := maxf(_arc_t, _last_peak + 0.62 - flight * 0.5)
	item.t0 = start
	item.flight = flight
	item.peak = start + flight * 0.5
	_last_peak = float(item.peak)
	var bad_chance := lerpf(float(rules.bad_chance[0]), float(rules.bad_chance[1]), p)
	if _rng.randf() < bad_chance and _arc_t > 2.0:
		item.id = str(rules.bad[_rng.randi_range(0, rules.bad.size() - 1)])
		item.bad = true
	else:
		var ids: Array = rules.items.keys()
		item.id = str(ids[_rng.randi_range(0, ids.size() - 1)])
	var mouth := _air_mouth() / _stage.size
	item.peak_y = mouth.y
	_objs.append(item)


## Posição (fração do palco) no instante `t`: sai da moita, passa pelo alto em cima do Tiro e cai do outro lado.
func _air_pos(item: Dictionary, t: float) -> Vector2:
	var u := (t - float(item.t0)) / float(item.flight)
	var end_x := AIR_X * 2.0 - AIR_FROM.x
	var x := lerpf(AIR_FROM.x, end_x, u)
	var arc := 1.0 - pow(2.0 * u - 1.0, 2.0)
	return Vector2(x, lerpf(AIR_FROM.y, float(item.peak_y), arc))


func _air_step(_delta: float, rules: Dictionary) -> void:
	var js := float(rules.get("jump_seconds", 0.62))
	for item: Dictionary in _objs:
		if _arc_t >= float(item.t0) and float(item.get("thrown", 0.0)) == 0.0:
			item.thrown = 1.0
			_throw_at = _arc_t
	# No alto do pulo: morde o que estiver mais perto do ponto mais alto.
	if not _swiped and _arc_t - _jump_at >= js * 0.5 and _arc_t - _jump_at < js:
		_swiped = true
		var best: Dictionary = {}
		var gap := INF
		for item: Dictionary in _objs:
			if item.done or _arc_t < float(item.t0): continue
			var off := absf(_arc_t - float(item.peak))
			if off < gap:
				gap = off
				best = item
		if not best.is_empty() and gap <= float(rules.good_window):
			best.done = true
			var at := _air_mouth() / _stage.size
			if best.get("bad", false):
				_held = ""
				_hurt()
				_feedback.text = "Sapato não!"
			else:
				var perfect := gap <= float(rules.perfect_window)
				var before := _combo()
				_streak += 1
				var got := int(rules.items.get(best.id, 1)) * (2 if perfect else 1) * _combo()
				_points += got
				_held = str(best.id)
				_chomp_until = _arc_t + 0.55
				_pop(("Perfeito! +%d" if perfect else "Boa! +%d") % got, at - Vector2(0.0, 0.05), Color("ffd34d") if perfect else Palette.WOOD_CREAM)
				if perfect: Haptics.success()
				if _combo() > before: _feedback.text = "Combo x%d!" % _combo()
	for item: Dictionary in _objs:
		if item.done or item.get("missed", false) or item.get("bad", false): continue
		if _arc_t > float(item.peak) + float(rules.good_window):
			item.missed = true
			_streak = 0  # passou sem pegar: o combo recomeça
	_objs = _objs.filter(func(item: Dictionary) -> bool: return not item.done and _arc_t < float(item.t0) + float(item.flight) * 1.05)


func _air_file(id: String) -> String:
	return {"ball": "ball_red", "bone": "treat_bone", "stick": "stick", "frisbee": "frisbee", "shoe": "bad_shoe"}.get(id, "treat_bone")


func _draw_air() -> void:
	var k := _k()
	var extent := _stage.size
	var rules := _arcade_rules()
	var js := float(rules.get("jump_seconds", 0.62))
	# Argola dourada: onde a boca do Tiro chega no alto do pulo. Acende quando algo vai passar por ali.
	var mouth := _air_mouth()
	var glow := 0.0
	for item: Dictionary in _objs:
		if item.done or item.get("bad", false): continue
		glow = maxf(glow, 1.0 - absf(_arc_t - float(item.peak)) / 0.45)
	_stage.draw_arc(mouth, 30.0 * k, 0.0, TAU, 40, Color(1.0, 0.88, 0.4, 0.35 + 0.55 * glow), (3.0 + 2.0 * glow) * k, true)
	# Braço da vovó saindo da moita (sobe ao jogar) e a moita na frente.
	var bush_c := Vector2(AIR_FROM.x - 0.02, AIR_FROM.y + 0.05) * extent
	var raise := clampf(1.0 - absf(_arc_t - _throw_at - 0.12) / 0.3, 0.0, 1.0) if not _arc_over else 0.0
	var arm := _yard_tex("grandma_arm")
	var arm_w := 66.0 * k
	var arm_dest := Vector2(arm_w, arm_w * arm.get_height() / arm.get_width())
	var arm_at := bush_c + Vector2(-arm_dest.x * 0.1, -arm_dest.y * (0.98 + 0.5 * raise))
	_stage.draw_texture_rect(arm, Rect2(arm_at, arm_dest), false)
	_shadow(bush_c + Vector2(0, 46.0 * k), 130.0 * k)
	_draw_item("bush", bush_c, 140.0 * k)
	# Coisas voando (com sombra no chão e giro), por trás do Tiro.
	for item: Dictionary in _objs:
		if _arc_t < float(item.t0): continue
		var at := _air_pos(item, _arc_t) * extent
		_shadow(Vector2(at.x, AIR_Y * extent.y + 44.0 * k), 30.0 * k)
		var width := {"frisbee": 64.0, "ball": 40.0, "bone": 54.0, "stick": 58.0, "shoe": 56.0}.get(str(item.id), 48.0) as float
		var spin := 0.0 if Motion.reduced else (_arc_t - float(item.t0)) * (9.0 if item.id == "frisbee" else 5.0)
		_stage.draw_set_transform(at, spin if item.id != "frisbee" else sin(spin) * 0.25, Vector2.ONE)
		var tex := _yard_tex(_air_file(str(item.id)))
		var dest := Vector2(width, width * tex.get_height() / tex.get_width()) * k
		_stage.draw_texture_rect(tex, Rect2(-dest * 0.5, dest), false)
		_stage.draw_set_transform(Vector2.ZERO)
	# Tiro: pronto no chão, esticado no pulo, com a bolinha (ou o que pegou) na boca depois.
	var base := Vector2(AIR_X, AIR_Y) * extent
	var air := _arc_t - _jump_at < js
	var lift := sin(clampf((_arc_t - _jump_at) / js, 0.0, 1.0) * PI) * _air_lift_max() if air else 0.0
	_shadow(base + Vector2(0, 46.0 * k), (74.0 - lift * 0.2) * k)
	var holding := _arc_t < _chomp_until and _held != ""
	var since := _arc_t - _jump_at
	var foot := base + Vector2(0, 50.0 * k - lift)
	var alpha := _tiro_alpha()
	if _arc_t < _dizzy_until or (holding and not air):
		# Tonto ou com o que pegou na boca: poses paradas de antes.
		var pose := "tiro_dizzy" if _arc_t < _dizzy_until else ("tiro_ball" if _held == "ball" else "tiro_ready")
		var rect := _draw_frame(_yard_tex(pose), foot, _air_height(), false, 0.0, Vector2.ONE, alpha)
		if pose == "tiro_ready":
			var hold := _yard_tex(_air_file(_held))
			var hw := 38.0 * k
			_stage.draw_texture_rect(hold, Rect2(Vector2(rect.get_center().x - hw * 0.5, rect.position.y + rect.size.y * 0.36), Vector2(hw, hw * hold.get_height() / hold.get_width())), false)
	else:
		# Pulo em quadros: sobe esticando, alto com as patas para cima, cai e achata ao pousar; parado, respira.
		var index := 0
		var squash := Vector2.ONE
		if air and not Motion.reduced:
			var p := since / js
			index = 2 if p < 0.16 else (3 if p < 0.62 else (4 if p < 0.9 else 5))
		elif since < js + 0.14 and not Motion.reduced:
			index = 5
		elif not Motion.reduced:
			var breath := sin(_time * 3.4) * 0.025
			squash = Vector2(1.0 - breath * 0.5, 1.0 + breath)
		_draw_frame(_frame("jump", index), foot, _air_height() * AIR_FRAME_H[index] / AIR_FRAME_FILL[index], false, 0.0, squash, alpha)
		if holding:
			var hold := _yard_tex(_air_file(_held))
			var hw := 38.0 * k
			var top := foot.y - _air_height() * AIR_FRAME_H[index]
			_stage.draw_texture_rect(hold, Rect2(Vector2(foot.x - hw * 0.5, top + _air_height() * 0.08), Vector2(hw, hw * hold.get_height() / hold.get_width())), false)
	_draw_pops(k)
