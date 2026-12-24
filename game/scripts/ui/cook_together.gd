class_name CookTogether
extends Control
## "Cozinhar junto" (Primeira semana, E04): o minigame do fogão à tigela, em tela cheia por cima de tudo.
## Três passos de 8 a 12 s — Picar (deslizar sobre a linha), Mexer (girar o dedo em volta da panela) e Servir (arrastar a
## concha até a tigela e jogar o coração) — rendem de 1 a 3 brilhos cada; a soma vira 1 a 3 estrelas, que cortam o tempo do
## lote na fila (`CookRules`, `data/cooking.json`). Nada queima e nada se perde: os ingredientes só são gastos no fim do
## Servir (ou ao Pular, que cozinha como o botão Cozinhar, 1 estrela e tempo cheio). Sair (X ou Esc) não gasta nada.
## No fim abre o cartão "Prato pronto!" (ModalCard de madeira): Dar ao Tiro (serve na hora) ou Guardar (fica na fila).
##
## Tudo é desenhado por código numa tela virtual de 360×780 (arte provisória, ver PROVISORIOS.md) escalada para caber.
## O toque é o mouse emulado: o overlay recebe `InputEventMouse*`.
##
## `open(host, spec)` com spec = {name, output, items (ids de item, um por unidade), check: Callable() -> String,
## cook: Callable(stars, together) -> String, on_done: Callable() (opcional)}.
## Nós: `CookTogether`, `SkipButton`, `QuitButton`, `CookResultHost` (cartão `GiveToTiro`, `KeepDish`, `ResultStars`, `TimeChip`).

const W := 360.0
const H := 780.0
# Picar: a tábua (960:593) e a cenoura (780:196) são ilustrações em escala uniforme. O corpo da cenoura
# [0,035 … 0,745] da largura do PNG é o trecho cortável (STRIP_START..STRIP_END); as folhas ficam à direita.
# A posição vertical de tudo (barra, instrução, tábua, tigela) é calculada em `_layout` a partir da cozinha e da barra de abas.
const CARROT_X := 38.0
const CARROT_W := 288.0
const CARROT_H := CARROT_W * 196.0 / 780.0
const CARROT_BODY_U0 := 0.035
const CARROT_BODY_U1 := 0.745
const STRIP_START := CARROT_X + CARROT_W * CARROT_BODY_U0
const STRIP_END := CARROT_X + CARROT_W * CARROT_BODY_U1
# Perfil vertical do corpo da cenoura no PNG: (u, topo v, base v), medido sobre a imagem (frações da largura/altura).
const CARROT_PROFILE: Array[Vector3] = [
	Vector3(0.049, 0.51, 0.607), Vector3(0.097, 0.48, 0.643), Vector3(0.146, 0.454, 0.679), Vector3(0.195, 0.413, 0.714),
	Vector3(0.244, 0.383, 0.745), Vector3(0.292, 0.347, 0.776), Vector3(0.341, 0.316, 0.801), Vector3(0.39, 0.296, 0.827),
	Vector3(0.438, 0.265, 0.847), Vector3(0.487, 0.24, 0.872), Vector3(0.536, 0.214, 0.888), Vector3(0.585, 0.194, 0.898),
	Vector3(0.633, 0.173, 0.913), Vector3(0.682, 0.153, 0.918), Vector3(0.731, 0.158, 0.898),
]
const ART_DIR := "res://assets/sprites/ui/cook_together/"
const PAUSE_SECONDS := 0.55
const INK := Color("2f2414")
const CREAM := Color("fff8ea")
const GREEN := Color("3f7a2e")
const GOLD := Color("f0b429")
const BROWN := Color("8c5a33")

static var _current: CookTogether

var spec: Dictionary = {}
var phase := "picar"
var brilhos: Array[int] = []
var closing := false
var result: Dictionary = {}

var _time := 0.0
var _scale := 1.0
var _origin := Vector2.ZERO
var _items: Array[String] = []
var _font: Font
var _tiro: Texture2D
var _tiro_bounce := 0.0
var _pause := 0.0
var _next_phase := ""
var _skip_btn: Button
var _quit_btn: Button
var _popups: Array[Dictionary] = []

# Picar
var _cuts_each := 3
var _ing_index := 0
var _cut_index := 0
var _strip_start := STRIP_START
var _scores: Array[int] = []
var _pieces: Array[Dictionary] = []
var _slices: Array[Dictionary] = []  # rodelas só de enfeite (cenoura), em fila sobre a tábua
var _bowl_pieces := 0
static var _art: Dictionary = {}
var _art_layer: Control
var _front_layer: Control
static var _tab_edge_frac := -1.0
var _main: Node
var _head_soft := false  # Filhotinho: a cabeça é ilustração (filtro suave); nas outras fases é pixel (nearest)
var _idle := 0.0
# Quadro do Picar (largura 360, altura variável), recalculado em `_layout`
var _tab_top_v := 676.0
var _bar := Rect2(11.5, 188.0, 337.0, 84.0)
var _instr := Rect2(44, 292, 272, 34)
var _board := Rect2(20, 307, 320, 197.7)
var _bowl_rect := Rect2(14, 532, 100, 75.7)
static var _boxes: Dictionary = {}
var _carrot_y := 361.0
var _pot_center := Vector2(180, 480)
var _ring_d := 286.0
var _track_r := 108.0
var _swiping := false
var _swipe_done := false
var _swipe_start := Vector2.ZERO
var _cuts_total := 0
var _cuts_done := 0

# Mexer
var ring := 0.0
var stir_elapsed := 0.0
var stir_zone_now := "slow"
var _stirring := false
var _stir_started := false
var _stir_prev := 0.0
var _stir_accum := 0.0
var _spoon_angle := -0.8
var _swirl := 0.0
var _splashes: Array[Dictionary] = []

# Servir
var servir_level := 0.0
var servir_target := 0.72
var _pouring := false
var _in_band := false
var _spill := false
var _served := false
var _garnish_t := 0.0
var _more_t := 0.0
var _say_t := 0.0
var _spark_t := 0.0
var _tilt := 0.0
var _bowl_pos := Vector2(46, 460)
var _bowl_k := 0.367
var _rng := RandomNumberGenerator.new()


# --- Abrir / fechar ---------------------------------------------------------------------

static func open(host: Node, options: Dictionary) -> CookTogether:
	if is_instance_valid(_current):
		_current.cancel()
	var err := ""
	if (options.get("check", Callable()) as Callable).is_valid():
		err = str((options.check as Callable).call())
	if err != "":
		Events.toast_requested.emit(err)
		return null
	var game := CookTogether.new()
	game.name = "CookTogether"
	game.spec = options
	_current = game
	host.add_child(game)
	game._start()
	return game


static func current() -> CookTogether:
	return _current if is_instance_valid(_current) and not _current.closing else null


func _start() -> void:
	z_index = 4  # acima das telas, abaixo do HUD (8) e da barra de abas (5/6)
	z_as_relative = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_head_soft = str(GameState.dog_look().body) == "puppy"
	_rng.randomize()
	_build_art_layers()
	_font = HomeUi.theme(16, INK).default_font
	_tiro = HomeUi.head_texture()
	for item: Variant in spec.get("items", []):
		_items.append(str(item))
	if _items.is_empty():
		_items.append("carrot")
	var rules: Dictionary = Database.cooking.get("picar", {})
	_cuts_each = clampi(ceili(float(rules.get("cuts", 6)) / _items.size()), int(rules.get("min_cuts_each", 2)), int(rules.get("max_cuts_each", 6)))
	_cuts_total = _cuts_each * _items.size()
	_skip_btn = _flat_button("SkipButton", "Pular")
	_quit_btn = _flat_button("QuitButton", "Sair")
	_skip_btn.pressed.connect(skip)
	_quit_btn.pressed.connect(cancel)
	resized.connect(_layout)
	_layout()
	_restore_tutorial_checkpoint()
	if phase == "servir":
		_start_servir()
	_layout()
	var host := get_parent()
	if host != null and host.has_method("set_row2_blocker"):
		_main = host
		host.call("set_row2_blocker", "cook_together", true)  # a linha 2 do HUD dá lugar ao minigame
	set_process(true)
	set_process_unhandled_key_input(true)


func _flat_button(node_name: String, hint: String) -> Button:
	var button := BagUi.plain_button(func() -> void: pass)
	button.name = node_name
	button.tooltip_text = hint
	button.focus_mode = Control.FOCUS_NONE
	add_child(button)
	return button


func _layout() -> void:
	var width := maxf(size.x, 1.0)
	var k := width / W
	var tab_h := roundf(width * 311.0 / 1080.0)
	var bottom_px := size.y - tab_h
	_tab_top_v = bottom_px / k
	# A cozinha cobre a tela (cover, alinhada em cima); a borda de trás da mesa fica a ~30,5% da altura dela.
	var edge := 0.305 * 1152.0 * maxf(width / 768.0, size.y / 1152.0) / k
	_bar = Rect2(11.5, edge - 50.0, 337.0, 84.0)
	_instr = Rect2(44.0, _bar.end.y + 20.0, 272.0, 34.0)
	_board = Rect2(20.0, _instr.end.y + 6.0, 320.0, 320.0 * 593.0 / 960.0)
	_bowl_rect = Rect2(14.0, _board.end.y + 6.0, 100.0, 100.0 * 318.0 / 420.0)
	_carrot_y = _board.position.y + _board.size.y * 0.42 - 0.535 * CARROT_H
	# Mexer: o aro ocupa a área livre entre a fita de instrução e a barra de abas (a mensagem fica logo abaixo dele)
	var free_top := _instr.end.y + 10.0
	_ring_d = clampf(_tab_top_v - 14.0 - free_top - 40.0, 220.0, 300.0)
	_pot_center = Vector2(180.0, free_top + _ring_d * 0.5)
	_track_r = RING_GROOVE * _ring_scale()
	_bowl_pos = Vector2(46.0, free_top + 142.0)
	_scale = k
	_origin = Vector2.ZERO
	_place(_skip_btn, _skip_rect())
	_place(_quit_btn, Rect2())
	if _quit_btn != null:
		_quit_btn.visible = false  # sair = tocar numa aba, Esc ou voltar (`cancel`)
	_sync_art()
	queue_redraw()


func _place(button: Control, rect: Rect2) -> void:
	if button != null and rect.has_area():
		var box := Vector2(maxf(rect.size.x * _scale, 44.0), maxf(rect.size.y * _scale, 44.0))
		button.size = box
		button.position = _origin + rect.get_center() * _scale - box * 0.5


## Ponto da tela virtual (360×780) em coordenadas do Control: serve ao desenho, ao toque e aos testes.
func to_screen(point: Vector2) -> Vector2:
	return _origin + point * _scale


func _to_virtual(point: Vector2) -> Vector2:
	return (point - _origin) / maxf(_scale, 0.001)


func cancel() -> void:
	if GameState.week.tutorial.erase("cooking"):
		Events.week_tutorial_changed.emit()
	_close()


## Pular: cozinha como o botão Cozinhar (1 estrela, tempo cheio) e fecha. Nada queima, nada se perde.
func skip() -> void:
	if closing or phase == "result":
		return
	var err := str((spec.cook as Callable).call(1, false))
	if err != "":
		Events.toast_requested.emit(err)
	else:
		Events.toast_requested.emit("%s na fila" % str(spec.get("name", "Prato")))
		_done()
	_close()


func _done() -> void:
	var on_done: Callable = spec.get("on_done", Callable())
	if on_done.is_valid():
		on_done.call()


func _close() -> void:
	if closing:
		return
	closing = true
	if _current == self:
		_current = null
	_release_host()
	queue_free()


func _exit_tree() -> void:
	if _current == self:
		_current = null
	_release_host()


## Devolve ao jogo o que o minigame bloqueou (idempotente).
func _release_host() -> void:
	if is_instance_valid(_main) and _main.has_method("set_row2_blocker"):
		_main.call("set_row2_blocker", "cook_together", false)
	_main = null


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_ESCAPE and phase != "result" and not closing:
		cancel()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and phase != "result" and not closing:
		cancel()


# --- Tempo ------------------------------------------------------------------------------

func _process(delta: float) -> void:
	tick(delta)


## Avança o relógio do minigame (a cena chama a cada quadro; os testes chamam com um passo fixo).
func tick(delta: float) -> void:
	var perf := PerfRecorder.begin()
	_tick_inner(delta)
	PerfRecorder.end("cook_together.tick", perf)


func _tick_inner(delta: float) -> void:
	if closing:
		return
	_time += delta
	_tiro_bounce = maxf(0.0, _tiro_bounce - delta * 3.0)
	_idle = 0.0 if (_swiping or _pouring or phase not in ["picar", "servir"]) else _idle + delta
	_say_t = maxf(0.0, _say_t - delta)
	_more_t = maxf(0.0, _more_t - delta)
	_spark_t += delta
	_tilt = move_toward(_tilt, 1.0 if _pouring else 0.0, delta * 6.0)
	if _served:
		_garnish_t += delta
	if phase == "servir" and _pause <= 0.0:
		_tick_servir(delta)
	for popup in _popups:
		popup.t = float(popup.t) + delta
	_popups.assign(_popups.filter(func(p: Dictionary) -> bool: return float(p.t) < 0.9))
	for piece in _pieces:
		piece.t = float(piece.t) + delta
	for slice in _slices:
		slice.t = float(slice.t) + delta
	_bowl_pieces += _pieces.filter(func(p: Dictionary) -> bool: return float(p.t) >= 0.35).size()
	_pieces.assign(_pieces.filter(func(p: Dictionary) -> bool: return float(p.t) < 0.35))
	for splash in _splashes:
		splash.t = float(splash.t) + delta
	_splashes.assign(_splashes.filter(func(s: Dictionary) -> bool: return float(s.t) < 0.5))
	if _pause > 0.0:
		_pause -= delta
		if _pause <= 0.0:
			_enter(_next_phase)
	elif phase == "mexer":
		_tick_stir(delta)
	_sync_art()
	queue_redraw()


func _tick_stir(delta: float) -> void:
	var speed := _stir_accum / maxf(delta, 0.0001)
	_stir_accum = 0.0
	if not _stir_started:
		return
	stir_elapsed += delta
	stir_zone_now = CookRules.stir_zone(speed, GameState.chef_gesture_scale()) if _stirring else "slow"
	if stir_zone_now == "good":
		ring = minf(1.0, ring + delta / float(Database.cooking.get("mexer", {}).get("seconds_full", 8.0)))
		_swirl += delta * 2.0
	elif stir_zone_now == "fast" and not Motion.reduced and _splashes.size() < 8:
		_splashes.append({"t": 0.0, "angle": randf() * TAU})
	if ring >= 1.0:
		_finish_step(CookRules.stir_brilho(stir_elapsed))


# --- Passos -----------------------------------------------------------------------------

func _finish_step(value: int) -> void:
	brilhos.append(clampi(value, 1, 3))
	Haptics.success()
	_pause = SERVE_PAUSE if phase == "servir" else PAUSE_SECONDS
	_next_phase = {"picar": "mexer", "mexer": "servir", "servir": "commit"}.get(phase, "commit")
	phase = "pause_" + phase
	_stirring = false
	_swiping = false
	_pouring = false


func _enter(next: String) -> void:
	if next == "commit":
		_commit()
		return
	phase = next
	if next == "servir":
		_start_servir()
	_layout()
	if WeekTutorial.enrolled() and not WeekTutorial.record("cook").get("done", false):
		GameState.week.tutorial.cooking = {"phase": phase, "brilhos": brilhos.duplicate(), "output": spec.get("output", ""), "items": _items.duplicate(), "key": spec.get("mastery_key", "")}
		Events.week_tutorial_changed.emit()
	_popups.clear()


func total_brilhos() -> int:
	var total := 0
	for value in brilhos:
		total += value
	return total


func _commit() -> void:
	var stars := CookRules.stars_for(total_brilhos())
	var queue_before := GameState.station("stove").queue.size()
	var err := str((spec.cook as Callable).call(stars, true))
	if err != "":
		Events.toast_requested.emit(err)
		_close()
		return
	var entry: Dictionary = GameState.station("stove").queue[queue_before]
	result = {"stars": stars, "index": queue_before, "output": Database.entry_output(entry), "seconds": Database.entry_seconds(entry)}
	phase = "result"
	_layout()
	if WeekTutorial.enrolled():
		WeekTutorial.finish("cook")
		GameState.week.tutorial.erase("cooking")
	_done()
	_show_result()


# --- Toque ------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	var motion := event as InputEventMouseMotion
	if button == null and motion == null:
		return
	accept_event()
	if _pause > 0.0 or phase == "result" or closing:
		return
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		var point := _to_virtual(button.position)
		if button.pressed:
			_press(point)
		else:
			_release(point)
	elif motion != null:
		_move(_to_virtual(motion.position))


func _press(point: Vector2) -> void:
	match phase:
		"picar":
			_idle = 0.0
			if _board.grow(24.0).has_point(point):
				_swiping = true
				_swipe_done = false
				_swipe_start = point
		"mexer":
			var distance := point.distance_to(_pot_center)
			if distance >= 40.0 and distance <= _track_r + 50.0:
				_stirring = true
				_stir_started = true
				_stir_prev = (point - _pot_center).angle()
				_spoon_angle = _stir_prev
		"servir":
			if not _served:
				_pouring = true  # segurar o dedo em qualquer lugar despeja
				_idle = 0.0
				_more_t = 0.0


func _move(point: Vector2) -> void:
	match phase:
		"picar":
			if _swiping and not _swipe_done:
				var delta := point - _swipe_start
				var min_swipe := float(Database.cooking.get("picar", {}).get("min_swipe", 60))
				if absf(delta.y) >= min_swipe and absf(delta.y) >= absf(delta.x):
					_swipe_done = true
					_cut(_swipe_start.x + delta.x * 0.5)
		"mexer":
			if _stirring and point.distance_to(_pot_center) >= 20.0:
				var angle := (point - _pot_center).angle()
				_stir_accum += absf(wrapf(angle - _stir_prev, -PI, PI))
				_stir_prev = angle
				_spoon_angle = angle


func _release(_point: Vector2) -> void:
	_swiping = false
	_stirring = false
	if phase != "servir" or not _pouring:
		return
	_pouring = false
	if servir_level >= servir_target - _good_band():
		_finish_serve()
	else:
		_more_t = 2.2  # soltou cedo: só para; dá para segurar de novo


# --- Picar ------------------------------------------------------------------------------

## x da linha tracejada do próximo corte: divide ao meio o que ainda sobra do ingrediente.
func _mastery_gesture_scale() -> float:
	return float(GameState.recipe_mastery(str(spec.get("mastery_key", ""))).get("gesture_scale", 1.0)) * GameState.chef_gesture_scale()


func guide_x() -> float:
	var left := _cuts_each - _cut_index
	return _strip_start + (STRIP_END - _strip_start) / float(left + 1)


func _cut(x: float) -> void:
	var score := CookRules.cut_brilho(absf(x - guide_x()) / _mastery_gesture_scale())
	_scores.append(score)
	var cut_x := clampf(x, _strip_start + 8.0, STRIP_END - 8.0)
	_pieces.append({"x0": _strip_start, "x1": cut_x, "t": 0.0, "color": _item_color(_items[_ing_index])})
	_add_slice(_strip_start, cut_x)
	_strip_start = cut_x
	_cut_index += 1
	_cuts_done += 1
	_reward_popup(score, Vector2(clampf(cut_x, 70.0, 290.0), _board.end.y + 30.0))
	if _cut_index >= _cuts_each:
		_pieces.append({"x0": _strip_start, "x1": STRIP_END, "t": 0.0, "color": _item_color(_items[_ing_index])})
		_add_slice(_strip_start, STRIP_END)
		_ing_index += 1
		_cut_index = 0
		_strip_start = STRIP_START
		if _ing_index >= _items.size():
			_finish_step(CookRules.average_brilho(_scores))


func _is_carrot(item: String) -> bool:
	return DishRules.ingredient_of_item(item) == "cenoura"


func _add_slice(x0: float, x1: float) -> void:
	if not _is_carrot(_items[_ing_index]):
		return
	_slices.append({"x": (x0 + x1) * 0.5, "w": x1 - x0, "ing": _ing_index, "k": _slices.size() % 3 + 1, "t": 0.0})


func _reward_popup(score: int, point: Vector2) -> void:
	var lines: Dictionary = Database.cooking.lines
	_popup(str(lines.perfect if score == 3 else (lines.good if score == 2 else lines.bad)), point, GREEN if score >= 2 else BROWN)
	Haptics.tap()
	if score == 3 and not Motion.reduced:
		_tiro_bounce = 1.0


func _popup(text: String, point: Vector2, color: Color) -> void:
	_popups.clear()  # um aviso por vez: o último corte cobre o anterior
	_popups.append({"text": text, "pos": point, "t": 0.0, "color": color})


func _item_color(item: String) -> Color:
	var colors: Dictionary = Database.cooking.get("colors", {})
	var ingredient := DishRules.ingredient_of_item(item)
	return Color(str(colors.get(ingredient, colors.get("default", "e0b070"))))


func _broth_color() -> Color:
	var total := Color(0, 0, 0, 1)
	for item in _items:
		var c := _item_color(item)
		total += Color(c.r, c.g, c.b, 0.0)
	var n := float(_items.size())
	return Color(total.r / n, total.g / n, total.b / n, 1.0).lerp(Color.WHITE, 0.35)


# --- Desenho ----------------------------------------------------------------------------

func _shown() -> String:
	return "servir" if phase == "result" else phase.trim_prefix("pause_")


func _draw() -> void:
	var perf := PerfRecorder.begin()
	_draw_inner()
	PerfRecorder.end("cook_together.draw", perf)


func _draw_inner() -> void:
	if _font == null:
		return
	var shown := _shown()
	draw_set_transform(_origin, 0.0, Vector2(_scale, _scale))
	match shown:
		"picar": _draw_picar()
		_: pass
	_draw_tiro()
	for popup in _popups:
		if shown in ["picar", "servir"]:
			_draw_sticker(popup)
			continue
		var t := float(popup.t)
		var color: Color = popup.color
		color.a = 1.0 - t / 0.9
		var rise := 0.0 if Motion.reduced else t * 30.0
		_text(str(popup.text), (popup.pos as Vector2) + Vector2(0, -rise), 20, color, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _text(value: String, point: Vector2, px: int, color: Color = INK, center: bool = false, width: float = 0.0) -> void:
	var at := point
	var align := HORIZONTAL_ALIGNMENT_LEFT
	if center:
		align = HORIZONTAL_ALIGNMENT_CENTER
		at = point - Vector2(150.0 if width <= 0.0 else width / 2.0, 0)
	var box := 300.0 if width <= 0.0 else width
	draw_string_outline(_font, at, value, align, box, px, 5, Color(1, 1, 1, color.a) if color.get_luminance() < 0.5 else Color(0.18, 0.14, 0.08, color.a))
	draw_string(_font, at, value, align, box, px, color)


func _pill(rect: Rect2, fill: Color, border: Color, radius: int = 18) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(3)
	style.set_corner_radius_all(radius)
	draw_style_box(style, rect)


## "Boa!"/"Perfeito!"/"Torto": selo arredondado, levemente inclinado, no canto de cima da tábua (pulinho ao aparecer).
func _draw_sticker(popup: Dictionary) -> void:
	var t := float(popup.t)
	var color: Color = popup.color
	var alpha := clampf((0.9 - t) / 0.25, 0.0, 1.0)
	var pop := 1.0
	var tilt := -0.12
	if Motion.reduced:
		tilt = 0.0
	elif t < 0.12:
		pop = 0.7 + 0.45 * (t / 0.12)
	elif t < 0.22:
		pop = 1.15 - 0.15 * ((t - 0.12) / 0.1)
	var fill := GREEN if color.g > color.r else BROWN
	var text := str(popup.text)
	var half := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x * 0.5 + 16.0
	var center := Vector2(_board.position.x + 82.0, _board.position.y + 40.0) if _shown() == "picar" else Vector2(86.0, _instr.end.y + 34.0)
	draw_set_transform(_origin + center * _scale, tilt, Vector2(_scale * pop, _scale * pop))
	fill.a = alpha
	_pill(Rect2(-half, -17.0, half * 2.0, 34.0), fill, Color(1, 1, 1, alpha), 17)
	_text(text, Vector2(0, 7), 20, Color(CREAM.r, CREAM.g, CREAM.b, alpha), true)
	var spark := Color(1.0, 0.86, 0.25, alpha)
	for i in 3:
		var a := -2.5 + float(i) * 0.5
		draw_line(Vector2(-half - 6.0, -4.0) + Vector2(cos(a), sin(a)) * 4.0, Vector2(-half - 6.0, -4.0) + Vector2(cos(a), sin(a)) * 13.0, spark, 3.0, true)
	draw_set_transform(_origin, 0.0, Vector2(_scale, _scale))


func _bar_rect() -> Rect2:
	return _bar


func _skip_rect() -> Rect2:
	var b := _bar_rect()
	return Rect2(b.end.x - 80.0, b.position.y + (b.size.y - 44.0) * 0.5, 64.0, 44.0)


func _has_carrot() -> bool:
	for item in _items:
		if _is_carrot(item):
			return true
	return false


func _instruction(shown: String) -> String:
	var lines: Dictionary = Database.cooking.lines
	var line := str(lines.get(shown, ""))
	if shown == "servir":
		if _spill:
			line = str(lines.serve_spill)
		elif _pouring and _in_band:
			line = str(lines.serve_now)
		elif _more_t > 0.0:
			line = str(lines.serve_more)
	if shown == "picar" and not _items.is_empty() and lines.has("picar_item"):
		var named: Dictionary = lines.get("picar_names", {})
		var ingredient := DishRules.ingredient_of_item(_items[mini(_ing_index, _items.size() - 1)])
		if named.has(ingredient):
			line = str(lines.picar_item).replace("{item}", str(named[ingredient]))
	return line


func _hop() -> float:
	return 0.0 if Motion.reduced else sin(_time * 3.0) * 3.0 - _tiro_bounce * 22.0


func _head_rect(shown: String) -> Rect2:
	var width := 92.0 if shown == "picar" else 72.0
	var ratio := float(_tiro.get_height()) / maxf(1.0, float(_tiro.get_width()))
	return Rect2((180.0 if shown == "picar" else 300.0) - width * 0.5, _tab_top_v - 14.0 - width * ratio + _hop(), width, width * ratio)


func _draw_tiro() -> void:
	if _tiro == null:
		return
	var shown := _shown()
	if not _head_soft:
		draw_texture_rect(_tiro, _head_rect(shown), false)
	pass


## Posição vertical do trecho cortável da cenoura (a cenoura fica no meio da tábua).
func strip_y() -> float:
	return _carrot_y + 0.15 * CARROT_H


func strip_h() -> float:
	return 0.77 * CARROT_H


func strip_center_y() -> float:
	return _carrot_y + 0.535 * CARROT_H


## Topo e base (em px do espaço virtual) do corpo da cenoura na coluna x, pelo perfil medido.
func _carrot_span(x: float) -> Vector2:
	var last := CARROT_PROFILE[CARROT_PROFILE.size() - 1]
	var u := clampf((x - CARROT_X) / CARROT_W, CARROT_PROFILE[0].x, last.x)
	var a := CARROT_PROFILE[0]
	var b := last
	for n in CARROT_PROFILE.size() - 1:
		if u >= CARROT_PROFILE[n].x and u <= CARROT_PROFILE[n + 1].x:
			a = CARROT_PROFILE[n]
			b = CARROT_PROFILE[n + 1]
			break
	var f := 0.0 if is_equal_approx(a.x, b.x) else (u - a.x) / (b.x - a.x)
	return Vector2(_carrot_y + lerpf(a.y, b.y, f) * CARROT_H, _carrot_y + lerpf(a.z, b.z, f) * CARROT_H)


func _dash_range() -> Vector2:
	return Vector2(_carrot_y - 2.0, _carrot_y + CARROT_H + 4.0)


func _draw_picar() -> void:
	var item := _items[mini(_ing_index, _items.size() - 1)]
	var carrot := _is_carrot(item)
	var all_done := _ing_index >= _items.size()
	var color := _item_color(item)
	var cy := strip_center_y()
	if not carrot:
		for piece in _pieces:
			var t := float(piece.t) / 0.35
			var rect := Rect2(float(piece.x0), cy - 23.0 + t * 190.0, maxf(2.0, float(piece.x1) - float(piece.x0)), 46.0)
			var tint: Color = piece.color
			tint.a = 1.0 - t * 0.5
			draw_rect(rect, tint)
		if not all_done and _strip_start < STRIP_END - 1.0:
			_pill(Rect2(_strip_start, cy - 23.0, STRIP_END - _strip_start, 46.0), color, color.darkened(0.35), 14)
	if not all_done:
		# a linha tracejada de TODOS os cortes que faltam; o brilho só no próximo
		var left := _cuts_each - _cut_index
		var dash := _dash_range()
		for m in range(1, left + 1):
			var gx := _strip_start + (STRIP_END - _strip_start) * float(m) / float(left + 1)
			if m == 1:
				draw_rect(Rect2(gx - 4.0, dash.x - 4.0, 8.0, dash.y - dash.x + 8.0), Color(1.0, 0.92, 0.45, 0.5))
			var y := dash.x
			while y < dash.y:
				var y2 := minf(y + 10.0, dash.y)
				draw_line(Vector2(gx + 1.0, y + 1.0), Vector2(gx + 1.0, y2 + 1.0), Color(0.45, 0.25, 0.08, 0.3), 4.0)
				draw_line(Vector2(gx, y), Vector2(gx, y2), Color.WHITE, 3.0)
				y += 16.0
	_draw_bowl_extras()


# --- Arte ilustrada (filtro suave, em filhos do nó; pixel art fica no nó pai, nearest) ---

class PicarArt extends Control:
	var game: CookTogether
	var mode := 0  # 0 atrás do pai (cenário), 1 na frente (suave)

	func _draw() -> void:
		if game != null:
			game._draw_art(self, mode)


func _build_art_layers() -> void:
	_art_layer = _make_layer("PicarArt", 0)
	_front_layer = _make_layer("PicarFront", 1)
	_sync_art()


func _make_layer(layer_name: String, mode: int) -> PicarArt:
	var layer := PicarArt.new()
	layer.name = layer_name
	layer.game = self
	layer.mode = mode
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.show_behind_parent = mode == 0
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layer)
	return layer


func _sync_art() -> void:
	if _art_layer == null:
		return
	_art_layer.visible = true
	_art_layer.queue_redraw()
	_front_layer.queue_redraw()


## Peça da pasta `ui/home`, guardada num cache: uma textura sem dono é liberada antes de o quadro ser desenhado (sai branca).
func _home_tex(file: String) -> Texture2D:
	var key := "home/" + file
	if not _art.has(key):
		_art[key] = load(HomeUi.DIR + file + ".png")
	return _art[key]


func _art_tex(name: String) -> Texture2D:
	if not _art.has(name):
		_art[name] = load(ART_DIR + name + ".png")
	return _art[name]


func _draw_art(c: CanvasItem, mode: int) -> void:
	if _items.is_empty():
		return
	var shown := _shown()
	if mode == 1:
		_draw_front(c, shown)
		return
	var kitchen := _art_tex("kitchen")
	if kitchen != null:
		var k := maxf(size.x / kitchen.get_width(), size.y / kitchen.get_height())
		var dest := kitchen.get_size() * k
		c.draw_texture_rect(kitchen, Rect2(Vector2((size.x - dest.x) * 0.5, 0.0), dest), false)
	c.draw_set_transform(_origin, 0.0, Vector2(_scale, _scale))
	if shown == "mexer":
		_draw_mexer_art(c)
		return
	if shown == "servir":
		_draw_servir_art(c)
		return
	var board := _art_tex("board")
	if board != null:
		c.draw_texture_rect(board, _board, false)
	if _is_carrot(_items[mini(_ing_index, _items.size() - 1)]):
		_draw_carrot_slices(c)
		if _ing_index < _items.size() and _strip_start < STRIP_END - 1.0:
			_draw_carrot(c)
	var bowl := _art_tex("bowl")
	if bowl != null:
		c.draw_texture_rect(bowl, _bowl_rect, false)
	for n in mini(_bowl_pieces, 14):
		var ingredient := _items[n % _items.size()]
		var cube := _art_tex("cube_%d" % (n % 3 + 1)) if _is_carrot(ingredient) else null
		if cube != null:
			var d := Vector2(26.0, 26.0 * cube.get_height() / cube.get_width())
			c.draw_texture_rect(cube, Rect2(_bowl_spot(n) - d * 0.5, d), false)


## Topo em madeira ilustrada (tábua com os três medalhões, "Pular" e a fita de instrução): peças de `ui/cook_together`
## e `ui/home` desenhadas na camada suave, com a fonte da madeira. NinePatch por StyleBoxTexture; `s` = escala uniforme da
## peça (o que estica é só a região lisa do miolo).
func _nine(c: CanvasItem, file: String, margins: Vector4, rect: Rect2, s: float, dir: String = "") -> void:
	var key := dir + file + str(margins)
	if not _boxes.has(key):
		var box := StyleBoxTexture.new()
		box.texture = load((dir if dir != "" else HomeUi.DIR) + file + ".png") as Texture2D
		box.texture_margin_left = margins.x
		box.texture_margin_top = margins.y
		box.texture_margin_right = margins.z
		box.texture_margin_bottom = margins.w
		_boxes[key] = box
	c.draw_set_transform(_origin + rect.position * _scale, 0.0, Vector2(_scale * s, _scale * s))
	c.draw_style_box(_boxes[key], Rect2(Vector2.ZERO, rect.size / s))
	c.draw_set_transform(_origin, 0.0, Vector2(_scale, _scale))


func _wood_text(c: CanvasItem, value: String, center: Vector2, px: int, color: Color, width: float, outline: bool = false) -> void:
	var size_px := px
	while size_px > 9 and _font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > width:
		size_px -= 1
	var at := Vector2(center.x - width * 0.5, center.y + size_px * 0.35)
	if outline:
		c.draw_string_outline(_font, at, value, HORIZONTAL_ALIGNMENT_CENTER, width, size_px, 4, Palette.WOOD_INK)
	c.draw_string(_font, at, value, HORIZONTAL_ALIGNMENT_CENTER, width, size_px, color)


func _step_x(b: Rect2, i: int) -> float:
	return b.position.x + 40.0 + 90.0 * float(i)


func _draw_top(c: CanvasItem, shown: String) -> void:
	var b := _bar_rect()
	var ink := Palette.WOOD_INK
	var dir := ART_DIR
	_nine(c, "top_plank", Vector4(100, 0, 100, 0), b, b.size.y / 245.0, dir)
	var steps: Array = CookRules.steps()
	var icons := {"picar": "step_cut", "mexer": "step_stir", "servir": "step_serve"}
	var cy := b.get_center().y
	var cord := Color("e8b84a")
	for i in steps.size() - 1:
		var x0 := _step_x(b, i) + 34.0
		var x1 := _step_x(b, i + 1) - 34.0
		c.draw_line(Vector2(x0, cy), Vector2(x1, cy), Color("a9731f"), 5.0, true)
		c.draw_line(Vector2(x0, cy), Vector2(x1, cy), cord, 3.0, true)
	var pulse := 1.0 if Motion.reduced else 1.0 + 0.03 * sin(_time * 3.0)
	for i in steps.size():
		var id := str(steps[i])
		var x := _step_x(b, i)
		var done: bool = i < steps.find(shown) or phase == "result"
		var current: bool = id == shown
		var diameter := b.size.y * 0.80
		if current:
			diameter = b.size.y * 0.88 * pulse
			c.draw_circle(Vector2(x, cy), diameter * 0.5 + 7.0, Color(1.0, 0.86, 0.3, 0.28))
			c.draw_circle(Vector2(x, cy), diameter * 0.5 + 3.0, Color(1.0, 0.86, 0.3, 0.3))
			for t in 3:
				var a := -2.55 + float(t) * 0.42 - (0.35 if t == 0 else 0.0)
				var dir_v := Vector2(cos(a), sin(a))
				c.draw_line(Vector2(x, cy) + dir_v * (diameter * 0.5 + 6.0), Vector2(x, cy) + dir_v * (diameter * 0.5 + 12.0), Color("f6c630"), 2.5, true)
		var tex := _art_tex(str(icons[id]))
		if tex != null:
			c.draw_texture_rect(tex, Rect2(x - diameter * 0.5, cy - diameter * 0.5, diameter, diameter * tex.get_height() / tex.get_width()), false)
		if done:
			var medal := _home_tex("step_done")
			c.draw_texture_rect(medal, Rect2(x + 12.0, cy + 8.0, 24.0, 24.0), false)
		var tag := Rect2(x - 30.0, b.end.y - 14.0, 60.0, 20.0)
		_nine(c, "item_pill", Vector4(32, 43, 28, 43), tag, 0.2)
		_wood_text(c, str(Database.cooking.step_names[id]), tag.get_center(), 12, ink, 52.0)
	var skip := _skip_rect()
	_nine(c, "top_button", Vector4(75, 75, 75, 75), skip, 0.28, dir)
	var icon_c := Vector2(skip.get_center().x, skip.position.y + 14.0)
	var brown := Color("7a4a24")
	for dx in [-6.0, 1.0]:
		c.draw_colored_polygon(PackedVector2Array([icon_c + Vector2(dx - 1.0, -6.0), icon_c + Vector2(dx + 6.0, 0.0), icon_c + Vector2(dx - 1.0, 6.0)]), brown)
	_wood_text(c, "Pular", Vector2(skip.get_center().x, skip.end.y - 11.0), 13, ink, skip.size.x - 8.0)
	var line := _instruction(shown)
	if line != "":
		var ribbon := _instr
		_nine(c, "top_ribbon", Vector4(193, 0, 193, 0), ribbon, ribbon.size.y / 221.0, dir)
		var center := ribbon.get_center() + Vector2(0.0, -1.0)
		_wood_text(c, line, center, 16, ink, ribbon.size.x - 96.0)
		var half := minf(_font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x, ribbon.size.x - 96.0) * 0.5 + 12.0
		for side in [-1.0, 1.0]:
			var p := center + Vector2(side * half, 0.0)
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -4), p + Vector2(3, 0), p + Vector2(0, 4), p + Vector2(-3, 0)]), Color("b9803f"))
	if shown == "picar" and not _items.is_empty():
		var count := Rect2(_board.end.x - 92.0, _board.position.y + 9.0, 64.0, 30.0)
		_nine(c, "item_pill", Vector4(32, 43, 28, 43), count, 1.0 / 3.0)
		_wood_text(c, "%d/%d" % [_cuts_done, _cuts_total], count.get_center(), 17, ink, 52.0)
		if _ing_index + 1 < _items.size():
			var next := Rect2(155.0, _bowl_rect.position.y + 2.0, 142.0, 30.0)
			_nine(c, "item_pill", Vector4(32, 43, 28, 43), next, 1.0 / 3.0)
			_wood_text(c, "Depois: %s" % Database.item_name(_items[_ing_index + 1]), next.get_center(), 13, ink, 126.0)


## Linha (px da tela) do topo visível da madeira da barra de abas (`TabBarArt`): primeira linha opaca da arte, no vão entre as abas.
func _tab_edge_px() -> float:
	var tab_h := roundf(maxf(size.x, 1.0) * 311.0 / 1080.0)
	if _tab_edge_frac < 0.0:
		_tab_edge_frac = 0.0
		var image := (load(HomeUi.DIR + "home_tabbar.png") as Texture2D).get_image()
		if image.is_compressed():
			image.decompress()
		var x := int(float(image.get_width()) * 0.5)
		for y in image.get_height():
			if image.get_pixel(x, y).a > 0.5:
				_tab_edge_frac = float(y) / float(image.get_height())
				break
	return size.y - tab_h + _tab_edge_frac * tab_h


## O Tiro espiando: a base reta da imagem encosta na madeira da barra de abas (3 px para dentro, sem fresta). O pulinho do acerto
## sobe e volta exatamente para essa linha; o balanço parado só respira em altura, com a base fixa.
func _peek_rect(shown: String) -> Rect2:
	var tex := _art_tex("tiro_peek")
	var ratio := float(tex.get_height()) / float(tex.get_width())
	var width := 140.0 if shown == "picar" else 104.0
	var center_x := 180.0 if shown == "picar" else 300.0
	var base := (_tab_edge_px() + 3.0 - _origin.y) / _scale
	var breathe := 1.0 if Motion.reduced else 1.0 + 0.012 * sin(_time * 2.0)
	var lift := 0.0 if Motion.reduced else _tiro_bounce * 10.0
	var height := width * ratio * breathe
	return Rect2(center_x - width * 0.5, base - height - lift, width, height)


## Peças que ficam por cima do desenho do nó pai: topo em madeira, mãozinha e o Tiro espiando do Filhotinho.
func _draw_front(c: CanvasItem, shown: String) -> void:
	c.draw_set_transform(_origin, 0.0, Vector2(_scale, _scale))
	_draw_top(c, shown)
	if shown == "mexer":
		_draw_stir_message(c)
	if shown == "picar":
		_draw_hand(c)
	if shown == "servir":
		_draw_hand_servir(c)
		_draw_say(c)
	if _head_soft:  # Filhotinho: uma ilustração só (cabeça + patinhas apoiadas na borda da mesa)
		c.draw_texture_rect(_art_tex("tiro_peek"), _peek_rect(shown), false)


## Mãozinha com a setinha logo abaixo do próximo corte: antes do 1º corte e quando o jogador fica 3 s parado.
func _draw_hand(c: CanvasItem) -> void:
	if _ing_index >= _items.size() or _swiping or not (_cuts_done == 0 or _idle >= 3.0):
		return
	var hand := _art_tex("hand")
	if hand == null:
		return
	var gx := guide_x()
	var dash := _dash_range()
	var slide := 0.0 if Motion.reduced else (0.5 - 0.5 * cos(_time * TAU / 1.3)) * 8.0
	var arrow_top := dash.y + 3.0
	var arrow := Color("7a4a24")
	c.draw_line(Vector2(gx, arrow_top), Vector2(gx, arrow_top + 14.0 + slide), arrow, 3.0, true)
	c.draw_polyline(PackedVector2Array([Vector2(gx - 5.0, arrow_top + 8.0 + slide), Vector2(gx, arrow_top + 14.0 + slide), Vector2(gx + 5.0, arrow_top + 8.0 + slide)]), arrow, 3.0, true)
	var width := 30.0
	var height := width * hand.get_height() / hand.get_width()
	c.draw_texture_rect(hand, Rect2(gx - width * 0.65, arrow_top + 20.0 + slide, width, height), false)


## Parte da cenoura que ainda não foi cortada (do corte até as folhas) e a face cortada na borda.
func _draw_carrot(c: CanvasItem) -> void:
	var tex := _art_tex("carrot")
	if tex == null:
		return
	var u0 := clampf((_strip_start - CARROT_X) / CARROT_W, 0.0, 1.0)
	var src := Rect2(u0 * tex.get_width(), 0.0, (1.0 - u0) * tex.get_width(), tex.get_height())
	c.draw_texture_rect_region(tex, Rect2(_strip_start, _carrot_y, CARROT_X + CARROT_W - _strip_start, CARROT_H), src)
	if _strip_start > STRIP_START + 0.5:
		var face := _art_tex("cut_face")
		if face != null:
			var span := _carrot_span(_strip_start)
			var h := (span.y - span.x) * 1.06
			var w := h * face.get_width() / face.get_height()
			c.draw_texture_rect(face, Rect2(_strip_start - w * 0.5, (span.x + span.y) * 0.5 - h * 0.5, w, h), false)


## Rodelas do ingrediente atual em fila, à esquerda do corte (no lugar dos pedaços), com um pulinho ao aparecer.
func _draw_carrot_slices(c: CanvasItem) -> void:
	var current := mini(_ing_index, _items.size() - 1)
	for slice in _slices:
		if int(slice.ing) != current:
			continue
		var tex := _art_tex("slice_%d" % int(slice.k))
		if tex == null:
			continue
		var d := clampf(float(slice.w) + 4.0, 24.0, 38.0)
		var pop := 1.0 if Motion.reduced else lerpf(0.6, 1.0, minf(float(slice.t) / 0.2, 1.0))
		var dest := Vector2(d, d * tex.get_height() / tex.get_width()) * pop
		var center := Vector2(float(slice.x), strip_center_y())
		c.draw_texture_rect(tex, Rect2(center - dest * 0.5, dest), false)


## Onde o n-ésimo pedaço pousa na tigela: elipse pequena no interior creme (~47% da altura a partir do topo).
func _bowl_spot(n: int) -> Vector2:
	var center := _bowl_rect.position + Vector2(_bowl_rect.size.x * 0.5, _bowl_rect.size.y * 0.47)
	var r := sqrt((float(n) + 0.5) / 14.0)
	var a := float(n) * 2.4
	return center + Vector2(cos(a) * 30.0 * r, sin(a) * 11.0 * r)


## Quadradinhos coloridos dos ingredientes que não são cenoura, na tigela, e o "Depois: X".
func _draw_bowl_extras() -> void:
	for n in mini(_bowl_pieces, 14):
		var ingredient := _items[n % _items.size()]
		if not _is_carrot(ingredient):
			draw_rect(Rect2(_bowl_spot(n) - Vector2(7, 7), Vector2(14, 14)), _item_color(ingredient).darkened(0.1))


## Mexer (mesmo quadro do Picar): aro de madeira com a panela por cima da cozinha. O dedo gira no sulco do aro; `ring`
## (0→1) é um arco verde dentro do sulco. Medidas das peças (px do PNG): aro 602×612, centro (301, 306), furo de raio 151,
## sulco no raio ~228; panela 900×762, centro (450, 381), borda de raio ~349, sopa de raio ~313.
const RING_CENTER := Vector2(301.0, 306.0)
const RING_HOLE := 151.0
const RING_GROOVE := 228.0
const POT_IMG_CENTER := Vector2(450.0, 381.0)
const POT_IMG_RIM := 349.0
const POT_IMG_SOUP := 313.0


func stir_center() -> Vector2:
	return _pot_center


func stir_radius() -> float:
	return _track_r


## Ponto do aro (virtual) para uma posição do dedo: usado pelos testes.
func _ring_scale() -> float:
	return _ring_d / 602.0


func _pot_scale() -> float:
	return 0.94 * RING_HOLE * 2.0 * _ring_scale() / (POT_IMG_RIM * 2.0)


func _draw_mexer_art(c: CanvasItem) -> void:
	var kr := _ring_scale()
	var ring_tex := _art_tex("stir_ring")
	if ring_tex != null:
		var top_left := _pot_center - RING_CENTER * kr
		c.draw_texture_rect(ring_tex, Rect2(top_left, Vector2(602.0, 612.0) * kr), false)
	var groove := RING_GROOVE * kr
	var width := 45.0 * kr * 0.6
	# tracinhos de guia, suaves, dentro do sulco
	var a := 0.0
	while a < TAU:
		c.draw_arc(_pot_center, groove, a, a + 0.1, 4, Color(1.0, 0.96, 0.82, 0.45), 2.5, true)
		a += 0.22
	# progresso: arco verde (dourado se fora do ponto) com pontas arredondadas
	if ring > 0.005:
		var good := stir_zone_now == "good" or ring >= 1.0
		var color := Color("6cc24a") if good else Color("f0b429")
		var end_angle := -PI / 2.0 + TAU * minf(ring, 1.0)
		c.draw_arc(_pot_center, groove, -PI / 2.0, end_angle, 72, color, width, true)
		for cap in [-PI / 2.0, end_angle]:
			c.draw_circle(_pot_center + Vector2(cos(cap), sin(cap)) * groove, width * 0.5, color)
	var kp := _pot_scale()
	var pot := _art_tex("pot")
	if pot != null:
		c.draw_texture_rect(pot, Rect2(_pot_center - POT_IMG_CENTER * kp, Vector2(900.0, 762.0) * kp), false)
	var soup := POT_IMG_SOUP * kp
	# redemoinho suave por cima da sopa (dentro do círculo)
	for arm in 2:
		var points := PackedVector2Array()
		for step in 60:
			var t := float(step) / 59.0
			var ang := _swirl + float(arm) * PI + t * 3.4 * PI
			points.append(_pot_center + Vector2(cos(ang), sin(ang)) * soup * (0.1 + 0.8 * t))
		c.draw_polyline(points, Color(1.0, 0.95, 0.8, 0.22), 3.0, true)
	# pedaços boiando
	for i in 7:
		var angle := _swirl * 0.8 + float(i) * TAU / 7.0
		var radius := soup * (0.28 + 0.2 * float(i % 3))
		var at := _pot_center + Vector2(cos(angle), sin(angle)) * radius
		var item := _items[i % _items.size()]
		var cube := _art_tex("cube_%d" % (i % 3 + 1)) if _is_carrot(item) else null
		if cube != null:
			var d := Vector2(20.0, 20.0 * cube.get_height() / cube.get_width())
			c.draw_texture_rect(cube, Rect2(at - d * 0.5, d), false)
		else:
			c.draw_circle(at, 7.0, _item_color(item).darkened(0.1))
	# colher: a concha fica na sopa perto do centro e o cabo passa por cima da borda
	var spoon := _art_tex("spoon")
	if spoon != null:
		var dir := Vector2(cos(_spoon_angle), sin(_spoon_angle))
		var ks := 140.0 / 700.0
		var anchor := _pot_center + dir * 10.0
		c.draw_set_transform(_origin + anchor * _scale, _spoon_angle, Vector2(_scale * ks, _scale * ks))
		c.draw_texture(spoon, Vector2(-100.0, -100.0))
		c.draw_set_transform(_origin, 0.0, Vector2(_scale, _scale))
	# vapor
	var steam := _art_tex("steam")
	var rim := POT_IMG_RIM * kp
	if steam != null:
		for i in 3:
			var rise := 0.0 if Motion.reduced else fmod(_time * 16.0 + float(i) * 14.0, 42.0)
			var alpha := 0.55 if Motion.reduced else 0.7 * (1.0 - rise / 42.0)
			var size_v := Vector2(36.0, 36.0 * steam.get_height() / steam.get_width())
			var base := _pot_center + Vector2(-26.0 + float(i) * 26.0, -rim - 4.0 - rise)
			c.draw_texture_rect(steam, Rect2(base - size_v * 0.5, size_v), false, Color(1, 1, 1, alpha))
	# respingos (mexer rápido demais)
	var drop := _art_tex("drop")
	if drop != null:
		for splash in _splashes:
			var s: Dictionary = splash
			var dir_s := Vector2(cos(float(s.angle)), sin(float(s.angle)))
			var at := _pot_center + dir_s * (rim + 6.0 + float(s.t) * 60.0)
			var d := Vector2(14.0, 14.0 * drop.get_height() / drop.get_width())
			c.draw_texture_rect(drop, Rect2(at - d * 0.5, d), false, Color(1, 1, 1, clampf(1.0 - float(s.t) * 2.0, 0.0, 1.0)))
	# brilho dourado de quando está no ponto
	var sparkle := _art_tex("sparkle")
	if sparkle != null and _stir_started and stir_zone_now == "good":
		var phase_t := 0.7 if Motion.reduced else maxf(0.0, sin(_time * 3.0))
		var spots: Array[Vector2] = [Vector2(-soup * 0.45, -soup * 0.35), Vector2(soup * 0.4, soup * 0.25)]
		for n in spots.size():
			var strength := phase_t if n == 0 else maxf(0.0, sin(_time * 3.0 + 2.0))
			if Motion.reduced and n == 1:
				continue
			var d := Vector2(18.0, 18.0 * sparkle.get_height() / sparkle.get_width())
			c.draw_texture_rect(sparkle, Rect2(_pot_center + spots[n] - d * 0.5, d), false, Color(1, 1, 1, strength))


## Aviso do giro ("No ponto!", "Gire mais rápido", "Devagar..."): pílula de madeira entre o aro e o Tiro.
func _draw_stir_message(c: CanvasItem) -> void:
	if not _stir_started:
		return
	var good := stir_zone_now == "good"
	var lines: Dictionary = Database.cooking.lines
	var line := str(lines.in_point) if good else str(lines.too_fast if stir_zone_now == "fast" else lines.too_slow)
	var rect := Rect2(_pot_center.x - 100.0, _pot_center.y + _ring_d * 0.5 + 6.0, 170.0, 30.0)
	rect.position.x = clampf(rect.position.x, 8.0, 360.0 - 8.0 - rect.size.x)
	if good:
		_nine(c, "item_btn_green", Vector4(66, 66, 66, 66), rect, 0.22)
		_wood_text(c, line, rect.get_center(), 15, Palette.WOOD_CREAM, rect.size.x - 20.0, true)
	else:
		_nine(c, "item_pill", Vector4(32, 43, 28, 43), rect, 0.2)
		_wood_text(c, line, rect.get_center(), 15, Palette.WOOD_INK, rect.size.x - 20.0)


# --- Servir: "Encha a tigela até a linha" -----------------------------------------------------
# Segurar o dedo despeja a sopa e o nível sobe numa velocidade constante (`cooking.json → servir.pour_speed`); soltar para.
# A linha dourada é o alvo sorteado por prato; a faixa verde em volta é a zona boa. Soltar com o nível dentro da faixa (ou acima)
# termina o passo; antes disso só para e dá para segurar de novo. Passar da borda transborda e rende 1 brilho.
# Elipses da tigela (px do PNG 627×417): borda interna e fundo visível; a sopa interpola entre as duas conforme o nível.
const BOWL_RIM_C := Vector2(315.0, 104.0)
const BOWL_RIM_R := Vector2(234.0, 74.0)
const BOWL_FLOOR_C := Vector2(315.0, 122.0)
const BOWL_FLOOR_R := Vector2(184.0, 44.0)
const LADLE_MOUTH := Vector2(215.0, 545.0)
const SERVE_PAUSE := 1.3


func _start_servir() -> void:
	servir_level = 0.0
	_pouring = false
	_in_band = false
	_spill = false
	_served = false
	_garnish_t = 0.0
	_more_t = 0.0
	_say_t = 0.0
	_tilt = 0.0
	_idle = 0.0
	var rules: Dictionary = Database.cooking.get("servir", {})
	servir_target = _rng.randf_range(float(rules.get("target_min", 0.6)), float(rules.get("target_max", 0.85)))


func _serve_rule(key: String) -> float:
	return float(Database.cooking.get("servir", {}).get(key, 0.1))


func _good_band() -> float:
	return _serve_rule("good") * _mastery_gesture_scale()


func _tick_servir(delta: float) -> void:
	if _served or not _pouring:
		return
	servir_level = minf(1.0, servir_level + _serve_rule("pour_speed") * delta)
	var inside := absf(servir_level - servir_target) <= _good_band()
	if inside and not _in_band:
		_in_band = true
		_tiro_bounce = 1.0
		_say_t = 1.4
		_spark_t = 0.0
		Haptics.tap()
	elif not inside:
		_in_band = false
	if servir_level >= 1.0:
		_spill = true
		_pouring = false
		_finish_serve()


## Fecha o passo: brilhos pela distância à linha (transbordar = 1) e o selo do resultado.
func _finish_serve() -> void:
	var value := CookRules.serve_brilho(servir_level, servir_target, _mastery_gesture_scale())
	_served = true
	_garnish_t = 0.0
	_in_band = false
	if _spill:
		_popup(str(Database.cooking.lines.serve_spill), Vector2.ZERO, BROWN)
	else:
		_reward_popup(value, Vector2.ZERO)
	_finish_step(value)


func _bowl_pt(p: Vector2) -> Vector2:
	return _bowl_pos + p * _bowl_k


## Elipse da sopa (centro, raios, em px virtuais) para um nível 0..1.
func _soup_ellipse(level: float) -> Array:
	var t := clampf(level, 0.0, 1.0)
	return [_bowl_pt(BOWL_FLOOR_C.lerp(BOWL_RIM_C, t)), (BOWL_FLOOR_R.lerp(BOWL_RIM_R, t)) * _bowl_k]


func _ellipse_points(center: Vector2, radius: Vector2, count: int = 56) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in count:
		var a := TAU * float(i) / float(count)
		points.append(center + Vector2(cos(a) * radius.x, sin(a) * radius.y))
	return points


func _draw_servir_art(c: CanvasItem) -> void:
	var bowl := _art_tex("dog_bowl")
	if bowl != null:
		c.draw_texture_rect(bowl, Rect2(_bowl_pos, Vector2(627.0, 417.0) * _bowl_k), false)
	var base_broth := _broth_color()
	var broth := Color.from_hsv(base_broth.h, clampf(base_broth.s * 1.6, 0.0, 1.0), base_broth.v * 0.97)
	if servir_level > 0.003:
		var soup := _soup_ellipse(servir_level)
		var center: Vector2 = soup[0]
		var radius: Vector2 = soup[1]
		c.draw_colored_polygon(_ellipse_points(center, radius), broth)
		c.draw_colored_polygon(_ellipse_points(center + Vector2(-radius.x * 0.12, -radius.y * 0.18), radius * 0.62), Color(1, 1, 1, 0.16))
		c.draw_polyline(_ellipse_points(center, radius) + PackedVector2Array([center + Vector2(radius.x, 0.0)]), broth.darkened(0.22), 1.5, true)
	# faixa boa (verde suave) e a linha dourada do alvo
	var lit := _in_band and not _served
	var good := _good_band()
	var step := 0.02
	var lv := servir_target - good
	while lv <= servir_target + good + 0.001:
		var e := _soup_ellipse(lv)
		c.draw_polyline(_ellipse_points(e[0], e[1]) + PackedVector2Array([(e[0] as Vector2) + Vector2((e[1] as Vector2).x, 0.0)]), Color(0.35, 0.75, 0.3, 0.16), 2.0, true)
		lv += step
	var line := _soup_ellipse(servir_target)
	var line_points := _ellipse_points(line[0], line[1], 72)
	var gold := Color("ffd24a") if lit else Color("f0b429")
	for i in range(0, line_points.size(), 2):
		var p0 := line_points[i]
		var p1 := line_points[(i + 1) % line_points.size()]
		if lit:
			c.draw_line(p0, p1, Color(1.0, 0.85, 0.3, 0.35), 7.0, true)
		c.draw_line(p0, p1, gold, 3.5 if lit else 2.5, true)
	if lit and not _served:
		var spark := _art_tex("serve_sparkle")
		if spark != null:
			var blink := 0.8 if Motion.reduced else absf(sin(_spark_t * 9.0))
			var at: Vector2 = (line[0] as Vector2) + Vector2((line[1] as Vector2).x * 0.82, -(line[1] as Vector2).y * 0.3)
			var d := Vector2(22.0, 22.0 * spark.get_height() / spark.get_width())
			c.draw_texture_rect(spark, Rect2(at - d * 0.5, d), false, Color(1, 1, 1, blink))
	# concha: a boca fica sobre o meio da tigela; despejando, inclina mais
	var mouth := _bowl_pt(BOWL_RIM_C) + Vector2(0.0, -36.0)
	var surface: Vector2 = _soup_ellipse(maxf(servir_level, 0.02))[0]
	if _pouring:
		var points := PackedVector2Array()
		for i in 9:
			var t := float(i) / 8.0
			var wave := 0.0 if Motion.reduced else sin(_time * 14.0 + float(i) * 1.3) * 1.4 * t
			points.append(mouth.lerp(surface, t) + Vector2(wave, 0.0))
		c.draw_polyline(points, broth.darkened(0.25), 8.0, true)
		c.draw_polyline(points, broth, 5.0, true)
		c.draw_circle(surface, 5.0, broth.lightened(0.15))
	var ladle := _art_tex("ladle")
	if ladle != null:
		var ks := 0.25
		c.draw_set_transform(_origin + mouth * _scale, -deg_to_rad(12.0) * _tilt, Vector2(_scale * ks, _scale * ks))
		c.draw_texture(ladle, -LADLE_MOUTH)
		c.draw_set_transform(_origin, 0.0, Vector2(_scale, _scale))
	# transbordou: gotas escorrem pela frente da tigela
	var drop := _art_tex("drop")
	if _spill and drop != null:
		var front_y := _bowl_pt(Vector2(0.0, 178.0)).y
		for i in 5:
			var x := _bowl_pt(BOWL_RIM_C).x + (float(i) - 2.0) * 34.0
			var fall := 36.0 if Motion.reduced else minf(_garnish_t * 60.0 + float(i) * 5.0, 38.0)
			var d := Vector2(10.0, 10.0 * drop.get_height() / drop.get_width())
			c.draw_texture_rect(drop, Rect2(Vector2(x, front_y + fall) - d * 0.5, d), false)
	# enfeite: salsinha e rodela caem girando e assentam na sopa
	if _served and not _spill:
		_draw_garnish(c, surface)


func _draw_garnish(c: CanvasItem, surface: Vector2) -> void:
	var pieces := [["parsley", Vector2(-30.0, 3.0), 0.0], ["garnish_slice", Vector2(28.0, 6.0), 0.2]]
	for entry in pieces:
		var tex := _art_tex(str(entry[0]))
		if tex == null:
			continue
		var land: Vector2 = surface + (entry[1] as Vector2)
		var t := 1.0 if Motion.reduced else clampf((_garnish_t - float(entry[2])) / 0.45, 0.0, 1.0)
		if t <= 0.0:
			continue
		var fall := 1.0 - pow(1.0 - t, 2.0)
		var at := land + Vector2(0.0, -60.0 * (1.0 - fall))
		var pop := 1.0
		if not Motion.reduced and t >= 1.0:
			pop = 1.0 + 0.2 * maxf(0.0, sin(clampf((_garnish_t - float(entry[2]) - 0.45) / 0.2, 0.0, 1.0) * PI))
		var width := 24.0 * pop
		c.draw_set_transform(_origin + at * _scale, (1.0 - fall) * 4.0, Vector2(_scale, _scale))
		c.draw_texture_rect(tex, Rect2(Vector2(-width * 0.5, -width * 0.5 * tex.get_height() / tex.get_width()), Vector2(width, width * tex.get_height() / tex.get_width())), false)
		c.draw_set_transform(_origin, 0.0, Vector2(_scale, _scale))
	var spark := _art_tex("serve_sparkle")
	if spark != null and (Motion.reduced or (_garnish_t > 0.6 and _garnish_t < 1.1)):
		var alpha := 0.9 if Motion.reduced else sin((_garnish_t - 0.6) / 0.5 * PI)
		var d := Vector2(26.0, 26.0 * spark.get_height() / spark.get_width())
		c.draw_texture_rect(spark, Rect2(surface + Vector2(14.0, -12.0) - d * 0.5, d), false, Color(1, 1, 1, alpha))


## Mãozinha "pressionar e segurar" sobre a tigela: antes do primeiro despejo e depois de 3 s parado.
func _draw_hand_servir(c: CanvasItem) -> void:
	if phase != "servir" or _pouring or _served or not (servir_level < 0.01 or _idle >= 3.0):
		return
	var hand := _art_tex("hand")
	if hand == null:
		return
	var t := 0.0 if Motion.reduced else fmod(_time, 1.8)
	var press := 0.0
	if t > 0.5 and t < 0.7:
		press = (t - 0.5) / 0.2
	elif t >= 0.7 and t < 1.4:
		press = 1.0
	elif t >= 1.4 and t < 1.6:
		press = 1.0 - (t - 1.4) / 0.2
	var width := 36.0 * (1.0 - 0.12 * press)
	var height := width * hand.get_height() / hand.get_width()
	var tip := _bowl_pt(BOWL_RIM_C) + Vector2(54.0, 16.0 + 4.0 * press)
	c.draw_texture_rect(hand, Rect2(tip - Vector2(width * 0.65, 0.0), Vector2(width, height)), false)


## "Au!" do Tiro quando o nível entra na faixa.
func _draw_say(c: CanvasItem) -> void:
	if _say_t <= 0.0:
		return
	var peek := _peek_rect("servir")
	var rect := Rect2(peek.position.x + 40.0, peek.position.y - 16.0, 46.0, 24.0)
	_nine(c, "item_pill", Vector4(32, 43, 28, 43), rect, 0.2)
	_wood_text(c, "Au!", rect.get_center(), 14, Palette.WOOD_INK, rect.size.x - 8.0)


func _show_result() -> void:
	var host := Control.new()
	host.name = "CookResultHost"
	host.z_index = 11  # o cartão cobre o HUD e as abas
	host.z_as_relative = false
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(host)
	var output := str(result.output)
	var stars := int(result.stars)
	var icon: Texture2D = StationWood.food_texture(output)
	if icon == null:
		icon = Database.item_icon(output)
	var card := ModalCard.open(host, {"title": "Prato pronto!", "icon": icon, "icon_px": 96, "confetti": stars == 3, "haptic": "success"})
	card.add_text(Database.item_name(output), &"TitleLabel")
	var row := Control.new()
	row.name = "ResultStars"
	row.custom_minimum_size = Vector2(150, 44)
	row.set_meta("count", stars)
	var picture := TextureRect.new()
	picture.texture = CookPanel.stars_texture(stars, true)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(picture)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.add(row)
	var chips := HFlowContainer.new()
	chips.alignment = FlowContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 4)
	chips.add_child(StepCardUi.wood_chip(UiKit.ctl_icon("clock"), "Tempo −%d%%" % int(round(CookRules.time_cut(stars) * 100.0)), "", Callable(), "TimeChip"))
	chips.add_child(StepCardUi.wood_chip(UiKit.ctl_icon("clock"), "Pronta em %s" % TimeText.short(int(result.seconds)), "", Callable(), "ReadyChip"))
	card.add(chips)
	var info := GameState.dish_info(output)
	if not info.is_empty():
		card.add_text(CookInvent.nutrient_text(info.nutrients, bool(info.meal)), &"SmallLabel")
	# Lado a lado: com nome de duas linhas, um embaixo do outro cortava o "Guardar" em telas de 780.
	card.add_pair("Guardar", _keep, "Dar ao Tiro", "Dar", _give)
	card.box.find_child("Primary", true, false).name = "GiveToTiro"
	card.box.find_child("Ghost", true, false).name = "KeepDish"


func _keep() -> void:
	_close()


func _give() -> void:
	var plate := GameState.cook_plate_now("stove", int(result.index))
	_close()
	if plate.has("error"):
		Events.toast_requested.emit(str(plate.error))
		return
	CookPanel.close_current(true)
	Events.screen_requested.emit(&"pet")
	var output := str(plate.item)
	# Antes da aula da comida (F02B) a papinha não é comida na hora: vai para a Mochila e a aula manda arrastá-la até ele.
	if output == GameState.food_lesson_item() and not GameState.food_lesson_done():
		# Passo 13 (Cozinhar junto) cumprido e ainda não pego: pega agora, para o passo 14 (a aula da comida) abrir já.
		var step := GameState.progress.current_main_quest()
		if step != "" and not GameState.progress.active_steps().values().has(str(Database.week_story.food_lesson.get("quest", ""))) \
				and GameState.quest_objectives_error(step) == "":
			ProgressionUi.claim_quest_fx(step, Vector2(180.0, 600.0))
			return
		Events.care_requested.emit("feed")
		return
	SheetBuilder.request_food(output, func() -> void:
		var line := GameState.taste_line(output)
		if line != "":
			Events.toast_requested.emit(line))


func tutorial_rect() -> Rect2:
	var target: Rect2 = {
		"picar": Rect2(STRIP_START, strip_y(), STRIP_END - STRIP_START, strip_h() + 15.0),
		"mexer": Rect2(_pot_center - Vector2.ONE * _ring_d * 0.5, Vector2.ONE * _ring_d),
		"servir": Rect2(_bowl_pos, Vector2(627.0, 417.0) * _bowl_k),
	}.get(phase, Rect2())
	return Rect2(global_position + to_screen(target.position), target.size * _scale)


func _restore_tutorial_checkpoint() -> void:
	var checkpoint: Dictionary = GameState.week.tutorial.get("cooking", {})
	if WeekTutorial.record("cook").get("done", false) or checkpoint.get("output", "") != spec.get("output", "") or checkpoint.get("items", []) != _items:
		return
	brilhos.assign(checkpoint.brilhos)
	phase = str(checkpoint.phase)
