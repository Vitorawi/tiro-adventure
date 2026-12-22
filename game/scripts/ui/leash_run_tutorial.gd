extends Control
## Treino do passeio na tela `LeashRun` (plano "passeio_plataforma", seção 3). Lê `world.lessons`: nas paradas o mundo
## congela, a mãozinha aponta o botão certo, o gesto é apertado pela tela e o SOLTAR só chega ao motor depois de
## `until_x` (a vez guiada não dá para errar). Os itens sem parada ganham anel dourado e um balão curto.
## Este nó desenha o véu com o foco de luz e o anel; o balão é o `_tut_panel` e a mão o `_hand` da `LeashWalk`.
## Sem `class_name`: carregue com preload.

const DOTS := ["jump", "high", "duck", "double", "bone", "scent"]
const DOT_NAMES := {"jump": "Pular", "high": "Alto", "duck": "Agachar", "double": "Duplo", "bone": "Osso", "scent": "Cheiro"}
const BALLOON_SECONDS := 2.6
const PRESS_GUARD := 0.25       # logo que congela, um toque que já vinha não resolve sem querer
const LOCK_SECONDS := 0.9       # antes de uma parada o pulo livre não vale: o Tiro chega no chão
const SLOW := 0.35
const VEIL := Color(0.09, 0.05, 0.02, 0.38)
const GOLD := Color("ffe36b")

var game: Control
var lessons: Array = []
var index := 0                 # próxima lição
var lesson: Dictionary = {}    # a que está na tela (parada ou item explicado)
var guided: Dictionary = {}    # {kind: "jump"|"duck", until_x}
var lit: Dictionary = {}       # bolinhas acesas
var dots: Control

var _watch: Array[Dictionary] = []  # {dot, x}: acende ao passar
var _balloon_left := 0.0
var _slow_until := -1.0
var _blink_left := 0.0
var _locked := false
var _icon: TextureRect
var _face: Control
var _more: Label                # linha miúda "Toque para seguir"


func setup(game_screen: Control) -> void:
	game = game_screen
	lessons = game.call("world_data").lessons
	name = "LeashTutorialFx"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Monta o balão, a mão, o botão final e as bolinhas do alto (depois do resto da tela existir).
func build() -> void:
	dots = Control.new()
	dots.name = "TutorialDots"
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dots.draw.connect(_draw_dots)
	game.add_child(dots)
	var panel := FrameCard.card_panel("LeashTutorial")
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.hide()
	panel.add_theme_stylebox_override("panel", game.call("_cream_box", 18, 0.0, 0.0))
	game.add_child(panel)
	_face = UiKit.disc(load("res://assets/sprites/ui/portraits/lais.png") as Texture2D, 56, 48)
	_face.name = "TutorialFace"
	_face.hide()
	panel.add_child(_face)
	_icon = TextureRect.new()
	_icon.name = "TutorialIcon"
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_icon)
	var label := StepCardUi.wood("", 18)
	label.name = "TutorialText"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(label)
	_more = StepCardUi.wood("Toque para seguir", 13, Palette.GO_INK)
	_more.name = "TutorialMore"
	_more.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_more.hide()
	panel.add_child(_more)
	var button := FrameCard.button("Ir", "green", 200.0, "LeashTutorialNext", func() -> void: game.call("_tutorial_next"))
	button.hide()
	game.add_child(button)
	var hand := TextureRect.new()
	hand.name = "LeashHand"
	hand.texture = load("res://assets/sprites/ui/cook_together/hand.png") as Texture2D
	hand.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hand.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hand.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand.size = Vector2(48.0, 48.0 * 150.0 / 114.0)
	hand.pivot_offset = Vector2(hand.size.x * 0.3, 4.0)
	hand.hide()
	game.add_child(hand)
	game.set("_tut_panel", panel)
	game.set("_tut_label", label)
	game.set("_tut_button", button)
	game.set("_hand", hand)


func layout() -> void:
	if dots == null:
		return
	var width := minf(game.size.x - 24.0, 300.0 * float(game.call("_ui_k")))
	dots.position = Vector2((game.size.x - width) * 0.5, Hud.ROW1_TOP + 49.0)
	dots.size = Vector2(width, 56.0)
	dots.queue_redraw()


## Lugar do osso que voa até a bolinha dele.
func bone_spot() -> Vector2:
	return dots.position + _dot_center(DOTS.find("bone"))


# --- Passo ---------------------------------------------------------------------------------------------------------

## Antes de cada passo fixo: a parada congela o mundo (devolve true); o item sem parada só ganha o balão.
func before_step() -> bool:
	var run: LeashCourse.Run = game.get("run")
	var speed := _speed()
	_locked = false
	if index >= lessons.size():
		return false
	var next: Dictionary = lessons[index]
	var at := float(next.x)
	if bool(next.stop) and run.x >= at - speed * LOCK_SECONDS:
		_locked = true
	if run.x + speed * LeashCourse.STEP < at:
		return false
	index += 1
	lesson = next
	if str(next.dot) != "":
		_watch.append({"dot": str(next.dot), "x": float(next.done_x)})
	if str(next.dot) == "scent":
		_blink_left = 3.0
	if bool(next.stop):
		_freeze(next)
		return true
	_show_balloon(next)
	_balloon_left = BALLOON_SECONDS * (2.0 if _is_dig_lesson(next) else 1.0)
	if bool(next.slow):
		_slow_until = float(next.done_x)
	return false


## Depois de cada passo: solta o botão guiado e acende as bolinhas.
func after_step() -> void:
	var run: LeashCourse.Run = game.get("run")
	if not guided.is_empty() and run.x >= float(guided.until_x):
		var kind := str(guided.kind)
		guided = {}
		# Com o dedo ainda no botão, quem solta é o jogador.
		if kind not in (game.get("_pads") as Dictionary).values():
			game.call(kind + "_release")
	var i := 0
	while i < _watch.size():
		if run.x >= float(_watch[i].x):
			light(str(_watch[i].dot))
			_watch.remove_at(i)
			continue
		i += 1


func light(dot: String) -> void:
	if lit.has(dot):
		return
	lit[dot] = float(game.get("_time"))
	dots.queue_redraw()
	Haptics.success()


func slow_factor() -> float:
	var run: LeashCourse.Run = game.get("run")
	return SLOW if run.x < _slow_until else 1.0


## O botão pode ser soltado agora? (durante a vez guiada o motor segue segurando)
func keeps_held(kind: String) -> bool:
	var run: LeashCourse.Run = game.get("run")
	return not guided.is_empty() and str(guided.kind) == kind and run.x < float(guided.until_x)


## Toque num botão durante o treino. Devolve true se o treino cuidou dele.
func take_press(kind: String) -> bool:
	var run: LeashCourse.Run = game.get("run")
	if str(game.get("state")) != "tutorial":
		if kind != "jump":
			return false
		if keeps_held("jump"):
			return true
		# Entre o primeiro pulo e a parada do duplo, ou quase em cima de uma parada no chão, o pulo espera.
		if index < lessons.size() and bool(lessons[index].stop):
			return str(lessons[index].need) == "double" or (_locked and run.grounded)
		return false
	var need := str(lesson.need)
	if float(game.get("_time")) - float(game.get("_tut_since")) < PRESS_GUARD:
		return true
	if need != "tap" and (need == "duck") != (kind == "duck"):
		return true
	_resume()
	if need == "tap":
		return true
	if kind == "duck":
		run.press_duck()
	else:
		if run.jump_held:
			run.release_jump()
		run.press_jump()
	guided = {"kind": kind, "until_x": float(lesson.until_x)}
	Haptics.tap()
	return true


func _freeze(next: Dictionary) -> void:
	var need := str(next.need)
	game.set("state", "tutorial")
	game.set("_tut_wait", need if need in ["duck", "double", "tap"] else "jump")
	game.set("_tut_since", float(game.get("_time")))
	_balloon_left = 0.0
	_show_balloon(next)
	(game.get("_hand") as Control).show()
	queue_redraw()


func _resume() -> void:
	game.set("state", "walk")
	game.set("_tut_wait", "")
	(game.get("_tut_panel") as Control).hide()
	(game.get("_hand") as Control).hide()
	for pad: String in ["_pad_jump", "_pad_duck"]:
		var node := game.get(pad) as Control
		node.modulate = Color.WHITE
		node.queue_redraw()
	queue_redraw()


func _speed() -> float:
	var run: LeashCourse.Run = game.get("run")
	var chunks: Array = game.call("world_data").chunks
	for chunk: Dictionary in chunks:
		if run.x < float(chunk.x1):
			return float(chunk.speed)
	return float(chunks[-1].speed)


# --- Balão ---------------------------------------------------------------------------------------------------------

func _item_texture(item: String) -> Texture2D:
	var names := {"treat": "treat_0", "bone": "bone", "puff": "puff"}
	if not names.has(item):
		return null
	return game.call("_course_tex", str(names[item])) as Texture2D


func _show_balloon(next: Dictionary) -> void:
	var panel := game.get("_tut_panel") as Control
	var label := game.get("_tut_label") as Label
	_face.hide()
	_icon.texture = _item_texture(str(next.item))
	_icon.visible = _icon.texture != null
	var k: float = game.call("_k")
	var width := minf(game.size.x - 24.0, 310.0 * maxf(k, 1.0))
	var left := 58.0 if _icon.visible else 14.0
	_icon.position = Vector2(14.0, 14.0)
	_icon.size = Vector2(36.0, 36.0)
	label.position = Vector2(left, 6.0)
	_fit_label(label, str(next.text), Vector2(width - left - 14.0, 52.0))
	var more := str(next.need) == "tap"
	_more.visible = more
	_more.position = Vector2(14.0, 54.0)
	_more.size = Vector2(width - 28.0, 20.0)
	panel.size = Vector2(width, 80.0 if more else 64.0)
	panel.show()
	_place_balloon()


## A largura vale antes do texto: senão o rótulo com quebra nasce alto e o texto cai fora do balão.
func _fit_label(label: Label, text: String, box: Vector2) -> void:
	label.text = ""
	label.size = box
	label.text = text
	label.size = box


## O anel só marca o que existe: obstáculo, plataforma, biscoito ou item (nunca o ar sobre o lago).
func _something_there() -> bool:
	if str(lesson.get("item", "")) != "":
		return true
	var x := float(lesson.item_x)
	var world: Dictionary = game.call("world_data")
	var reach := float((world.chunks[0] as Dictionary).tile) * 1.2
	for hazard: Dictionary in world.hazards:
		if absf(float(hazard.x) - x) <= reach:
			return true
	for plat: Dictionary in world.plats:
		if x >= float(plat.x0) - 4.0 and x <= float(plat.x1) + 4.0:
			return true
	return false


## A lição do tesouro aponta o montinho (não o ponto do trecho).
func _is_dig_lesson(next: Dictionary) -> bool:
	return str(next.dot) == "scent" and not bool(next.stop)


## Onde está, na tela, o que a lição aponta.
func _target() -> Vector2:
	var at := Vector2(float(lesson.item_x), -float(lesson.item_y))
	if _is_dig_lesson(lesson):
		for dig: Dictionary in (game.call("world_data") as Dictionary).digs:
			if float(dig.x) >= float(lesson.x):
				at = Vector2(float(dig.x), -float(dig.y) - 12.0)
				break
	var world := game.get("_world") as Node2D
	return world.position + at * world.scale.x


## Balão logo acima do foco, preso à tela, abaixo das bolinhas e das frases.
func _place_balloon() -> void:
	var panel := game.get("_tut_panel") as Control
	var k: float = game.call("_k")
	var target := _target()
	var low := Hud.ROW1_TOP + 168.0
	var y := clampf(target.y - 112.0 * k - panel.size.y, low, game.size.y * 0.5)
	panel.position = Vector2(clampf(target.x - panel.size.x * 0.5, 12.0, game.size.x - panel.size.x - 12.0), y).round()


## Cartão final (chegada ou treino repetido): rosto da Laís, título e o botão verde.
func show_done(title: String, text: String, button_text: String) -> void:
	var panel := game.get("_tut_panel") as Control
	var label := game.get("_tut_label") as Label
	var button := game.get("_tut_button") as Button
	lesson = {}
	_balloon_left = 0.0
	_icon.hide()
	_more.hide()
	_face.show()
	(game.get("_hand") as Control).hide()
	var width := minf(game.size.x - 32.0, 320.0)
	_face.position = Vector2(14.0, 20.0)
	label.position = Vector2(78.0, 8.0)
	_fit_label(label, "%s\n%s" % [title, text], Vector2(width - 90.0, 80.0))
	panel.size = Vector2(width, 96.0)
	panel.position = Vector2((game.size.x - width) * 0.5, maxf(Hud.ROW1_TOP + 130.0, game.size.y * 0.24)).round()
	panel.show()
	button.text = button_text
	button.show()
	button.reset_size()
	button.position = Vector2((game.size.x - button.size.x) * 0.5, panel.position.y + panel.size.y + 10.0).round()
	queue_redraw()


# --- Quadro a quadro -----------------------------------------------------------------------------------------------

func tick(delta: float) -> void:
	var state := str(game.get("state"))
	var time := float(game.get("_time"))
	var panel := game.get("_tut_panel") as Control
	if _balloon_left > 0.0 and state != "tutorial":
		_balloon_left -= delta
		if _balloon_left <= 0.0:
			panel.hide()
			lesson = {}
		elif panel.visible:
			_place_balloon()
			# O item já ficou para trás: o balão sai junto.
			if _target().x < -30.0:
				_balloon_left = 0.0
				panel.hide()
				lesson = {}
	var scent := game.get("_scent_row") as Control
	if _blink_left > 0.0:
		_blink_left -= delta
		scent.modulate.a = 1.0 if Motion.reduced or _blink_left <= 0.0 or fposmod(time, 0.4) < 0.25 else 0.35
	if state == "tutorial":
		_animate_hand(time)
	queue_redraw()
	if not lit.is_empty():
		dots.queue_redraw()


## A mãozinha aperta o botão certo (segurar fica apertada mais tempo); o outro botão escurece.
func _animate_hand(time: float) -> void:
	var need := str(game.get("_tut_wait"))
	if need == "tap":
		_animate_tap(time)
		return
	var duck := need == "duck"
	var wanted := game.get("_pad_duck" if duck else "_pad_jump") as Control
	var other := game.get("_pad_jump" if duck else "_pad_duck") as Control
	other.modulate = Color(0.55, 0.5, 0.48, 1.0)
	wanted.modulate = Color.WHITE
	wanted.queue_redraw()
	var hand := game.get("_hand") as Control
	var hold := duck or str(lesson.get("need", "")) == "hold"
	var period := 1.6 if hold else 0.9
	var f := fposmod(time, period) / period
	var down := f < (0.75 if hold else 0.35)
	hand.scale = Vector2.ONE if Motion.reduced else Vector2.ONE * (0.85 if down else 1.0)
	var lift := 0.0 if Motion.reduced or down else 9.0
	hand.position = wanted.position + wanted.size * Vector2(0.9, 0.26) - Vector2(hand.size.x * 0.3, -lift)
	hand.position.x = minf(hand.position.x, game.size.x - hand.size.x - 2.0)


## Na parada que só pede um toque, nenhum botão é o "certo": os dois apagam e a mãozinha toca no balão.
func _animate_tap(time: float) -> void:
	for pad: String in ["_pad_jump", "_pad_duck"]:
		(game.get(pad) as Control).modulate = Color(0.55, 0.5, 0.48, 1.0)
	var panel := game.get("_tut_panel") as Control
	var hand := game.get("_hand") as Control
	var down := fposmod(time, 0.9) < 0.3
	hand.scale = Vector2.ONE if Motion.reduced else Vector2.ONE * (0.85 if down else 1.0)
	var lift := 0.0 if Motion.reduced or down else 9.0
	hand.position = panel.position + Vector2(panel.size.x - 58.0, panel.size.y - 18.0 + lift)


## Foco de luz de borda macia: transparente por dentro, escurecendo aos poucos até o véu.
func _spotlight(center: Vector2, radius: float, soft: float) -> void:
	var rings := [radius - soft, radius, radius + soft, game.size.length() * 1.5]
	var alphas := [0.0, VEIL.a * 0.55, VEIL.a, VEIL.a]
	var steps := 48
	for i in steps:
		var a := Vector2.from_angle(TAU * float(i) / float(steps))
		var b := Vector2.from_angle(TAU * float(i + 1) / float(steps))
		for r in 3:
			var inner := Color(VEIL, alphas[r])
			var outer := Color(VEIL, alphas[r + 1])
			draw_polygon(PackedVector2Array([center + a * rings[r], center + a * rings[r + 1], center + b * rings[r + 1], center + b * rings[r]]),
					PackedColorArray([inner, outer, outer, inner]))


func _draw() -> void:
	if game == null or lesson.is_empty():
		return
	var state := str(game.get("state"))
	var time := float(game.get("_time"))
	var k: float = game.call("_k")
	var target := _target()
	var pulse := 1.0 if Motion.reduced else 1.0 + 0.09 * sin(time * 7.0)
	if state == "tutorial":
		# Foco de luz em volta do Tiro e do que vem: um arco largo cobre todo o resto.
		var foot: Vector2 = (game.call("tiro_rect") as Rect2).get_center() - game.global_position
		var center := (foot + target) * 0.5
		var radius := maxf(foot.distance_to(target) * 0.5 + 56.0 * k, 92.0 * k)
		_spotlight(center, radius, 26.0 * k)
	if _is_dig_lesson(lesson) and target.x > game.size.x - 30.0 * k:
		return  # o montinho ainda não apareceu
	if (state == "tutorial" or str(lesson.get("item", "")) != "") and _something_there():
		var radius := 27.0 * k * pulse
		draw_arc(target, radius + 2.0 * k, 0.0, TAU, 40, Palette.WOOD_INK, 8.0 * k, true)
		draw_arc(target, radius + 2.0 * k, 0.0, TAU, 40, GOLD, 4.5 * k, true)


# --- Bolinhas ------------------------------------------------------------------------------------------------------

func _dot_center(i: int) -> Vector2:
	var cell := (dots.size.x - 12.0) / float(DOTS.size())
	return Vector2(6.0 + cell * (float(i) + 0.5), 20.0)


## A etapa da vez: a lição que está na tela ou, entre elas, a primeira ainda apagada.
func _current_dot() -> String:
	var now := str(lesson.get("dot", ""))
	if now != "" and not lit.has(now):
		return now
	for id: String in DOTS:
		if not lit.has(id):
			return id
	return ""


## Plaquinha creme com as etapas em medalhinhas: feita = ouro, da vez = aro mel pulsando (com o nome), próxima = bege.
func _draw_dots() -> void:
	var font := HomeUi.theme(13).default_font
	var time := float(game.get("_time"))
	var current := _current_dot()
	dots.draw_style_box(game.call("_cream_box", 20, 0.0, 0.0), Rect2(Vector2.ZERO, Vector2(dots.size.x, 56.0 if current != "" else 40.0)))
	for i in DOTS.size():
		var id: String = DOTS[i]
		var on := lit.has(id)
		var at := _dot_center(i)
		var scale_by := 1.0
		if on and not Motion.reduced:
			scale_by = 1.0 + 0.3 * maxf(0.0, 1.0 - (time - float(lit[id])) / 0.3)
		var side := 30.0 * scale_by
		var medal := game.call("_hud_tex", "medal_off") as Texture2D
		dots.draw_circle(at, side * 0.5, Palette.HONEY if on else Color("d9c3a0"))
		dots.draw_arc(at, side * 0.5, 0.0, TAU, 32, game.get("CREAM_EDGE") if on else Color("a98d68"), 2.0, true)
		if on:
			dots.draw_arc(at, side * 0.5 - 3.0, PI * 1.05, PI * 1.6, 12, Color(1, 1, 1, 0.65), 2.0, true)
		if id == current:
			var pulse := 0.0 if Motion.reduced else sin(time * 6.0) * 1.5
			dots.draw_arc(at, side * 0.5 + 3.0 + pulse, 0.0, TAU, 32, Color("e8890f"), 3.0, true)
			var text: String = DOT_NAMES[id]
			var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			var x := clampf(at.x - width * 0.5, 6.0, dots.size.x - width - 6.0)
			dots.draw_string(font, Vector2(x, 51.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.WOOD_INK)
		_draw_glyph(id, at, side * 0.5, on)


func _draw_glyph(id: String, at: Vector2, r: float, on: bool) -> void:
	var ink := Color.WHITE if on else Color("8a6c4a")
	var s := r / 16.0
	var chevron := func(y: float, up: float) -> void:
		dots.draw_polyline(PackedVector2Array([at + Vector2(-7, y + 3.5 * up) * s, at + Vector2(0, y - 3.5 * up) * s, at + Vector2(7, y + 3.5 * up) * s]), ink, 3.0 * s, true)
	match id:
		"jump":
			chevron.call(-1.0, 1.0)
		"high":
			chevron.call(-5.0, 1.0)
			dots.draw_line(at + Vector2(0, -6) * s, at + Vector2(0, 9) * s, ink, 3.0 * s, true)
		"double":
			chevron.call(-4.0, 1.0)
			chevron.call(4.0, 1.0)
		"duck":
			chevron.call(-3.0, -1.0)
			dots.draw_line(at + Vector2(-7, 7) * s, at + Vector2(7, 7) * s, ink, 3.0 * s, true)
		_:
			var texture := game.call("_hud_tex", ("bone" if on else "bone_off") if id == "bone" else ("paw" if on else "paw_off")) as Texture2D
			var box := Vector2(24.0, 24.0 * float(texture.get_height()) / float(texture.get_width())) * s
			dots.draw_texture_rect(texture, Rect2(at - box * 0.5, box), false)
