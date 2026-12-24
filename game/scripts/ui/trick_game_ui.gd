class_name TrickGameUi
extends RefCounted
## Telas em volta do jogo de truques (docs/plans/truques/01_JOGO.md, seções 4, 5, 7 e 8): janela do Show, coleção de
## fantasias, fim da aula, fim do show e "Fantasia nova!". As regras ficam no `GameState`; aqui é só desenho.
## O mesmo molde da Chuva (`YardRainUi`), de onde vêm o cartão, a barra e o confete.

const DIR := "res://assets/sprites/ui/trick/play/"
const SOFT := CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
const CARD_Z := 2100
const NEW_WAIT := 2.0
## Quadros do truque (`<prefixo>_0..7`) quando o nome da imagem não é o id do truque.
const FRAMES := {"lie_down": "down"}


static func _art(key: String) -> Texture2D:
	var path := DIR + key + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


# --- O gesto do truque ------------------------------------------------------------------------------------------------

## A forma e a cor do truque num quadradinho creme (a mesma trilha que aparece no jogo, `TrickPlay.path`).
static func gesture_chip(id: String, px: float = 28.0) -> Control:
	var def := TrickPlay.trick_def(id)
	var chip := Control.new()
	chip.name = "Gesture"
	chip.custom_minimum_size = Vector2(px, px)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.set_meta("gesture", str(def.gesture))
	chip.draw.connect(func() -> void:
		var rect := Rect2(Vector2.ZERO, chip.size)
		chip.draw_style_box(UiKit.surface(Color(1.0, 0.96, 0.86), 9), rect)
		var trail := TrickPlay.path(str(def.gesture))
		var color := Color(str(def.color))
		var points := PackedVector2Array()
		for p in trail:
			points.append(rect.get_center() + p * chip.size.x * 0.34)
		var width := chip.size.x * 0.13
		chip.draw_polyline(points, color, width, true)
		chip.draw_circle(points[0], width * 0.75, color, true, -1.0, true)
		# Ponta de seta no fim.
		var tip := points[points.size() - 1]
		var along := (tip - points[points.size() - 4]).normalized()
		var side := along.orthogonal()
		chip.draw_colored_polygon(PackedVector2Array([tip + along * width * 1.5, tip + side * width * 1.2, tip - side * width * 1.2]), color))
	return chip


# --- O Tiro nos menus -------------------------------------------------------------------------------------------------

## Palquinho: um recorte do fundo do show (ou nada) com o Tiro em pé, vestido com `hat`. `floor_at` = altura do chão.
class Stage extends Control:
	var figure: TiroFigure
	var backdrop: Texture2D
	var floor_at := 0.86
	## Quadros do truque tocando em volta do sentadinho ("" = parado).
	var trick := ""
	var _time := 0.0

	func _init(box: Vector2, hat: String, unit: float, scenery: bool = true) -> void:
		custom_minimum_size = box
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = TrickGameUi.SOFT
		backdrop = TrickGameUi._field() if scenery else null
		figure = TiroFigure.new("sit_0", hat, unit)
		figure.name = "Tiro"
		add_child(figure)
		resized.connect(_place)
		_place()

	func _ready() -> void:
		set_process(trick != "" and not Motion.reduced)
		if trick != "" and Motion.reduced and not TiroFigure.info(trick + "_7").is_empty():
			figure.set_pose(trick + "_7")
		_place()

	func _place() -> void:
		var box := size if size.x > 0.0 else custom_minimum_size
		figure.position = Vector2(box.x * 0.5, box.y * floor_at)
		queue_redraw()

	## Os 8 quadros a 12 por segundo, segura a pose, volta a sentar e repete.
	func _process(delta: float) -> void:
		_time = fmod(_time + delta, 2.2)
		var frame := "%s_%d" % [trick, clampi(int((_time - 0.5) * 12.0), 0, 7)]
		figure.set_pose("sit_0" if _time < 0.5 or _time > 1.75 or TiroFigure.info(frame).is_empty() else frame)

	func _draw() -> void:
		if backdrop == null:
			return
		var source := backdrop.get_size()
		var line: float = float(TiroFigure.art().fields.field_show.lines.mat_center) * source.y
		var height := source.x * size.y / maxf(size.x, 1.0)
		draw_texture_rect_region(backdrop, Rect2(Vector2.ZERO, size), Rect2(0.0, line - height * floor_at, source.x, height))


static func _field() -> Texture2D:
	return load(DIR + str(TiroFigure.art().fields.field_show.file)) as Texture2D


static func stage(box: Vector2, hat: String, unit: float, node_name: String, scenery: bool = true) -> Stage:
	var result := Stage.new(box, hat, unit, scenery)
	result.name = node_name
	return result


# --- Desafio do dia ---------------------------------------------------------------------------------------------------

static func _challenge_icon(kind: String) -> Texture2D:
	match kind:
		"chain":
			return UiKit.ui_icon("trick_paw")
		"gold":
			return UiKit.ui_icon("coin")
		"wish":
			return UiKit.ui_icon("heart")
		"stay":
			return Database.item_icon("apple_biscuit")
		"shoo":
			return _art("flower")
		"cat":
			return _art("cat_steal")
		_:
			return UiKit.ui_icon("rare_star")


## Desafio numa linha: rótulo, desenho, n/m e o visto quando pronto.
static func challenge_line(caption: String, kind: String, have: int, need: int, done: bool, px: int = 14) -> HBoxContainer:
	var line := UiKit.hbox(4)
	line.name = "ChallengeLine"
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(StepCardUi.wood(caption, px))
	line.add_child(YardBallUi.picture(_challenge_icon(kind), px + 8.0, "ChallengeIcon"))
	var count := StepCardUi.wood("%d/%d" % [have, need], px, Palette.GO_INK if done else Palette.WOOD_INK)
	count.name = "ChallengeCount"
	line.add_child(count)
	if done:
		line.add_child(YardBallUi.picture(UiKit.ui_icon("check"), px + 4.0, "ChallengeDone"))
	return line


# --- Janela do Show ---------------------------------------------------------------------------------------------------

static func has_new() -> bool:
	for hat: Dictionary in GameState.show_hats():
		if bool(hat.new):
			return true
	return false


## Miolo da janela "Show de truques". `start` começa o show; `hats` abre a coleção.
static func show_content(box: VBoxContainer, start: Callable, hats: Callable) -> void:
	var width := FrameCard.inner_width()
	box.add_theme_constant_override("separation", 7)
	box.add_child(stage(Vector2(width, 168), GameState.show_hat(), 0.62, "ShowStage"))
	var progress := GameState.show_progress()
	var level := UiKit.hbox(8)
	level.alignment = BoxContainer.ALIGNMENT_CENTER
	var level_text := StepCardUi.wood("Mestre" if bool(progress.master) else "Nível %d" % int(progress.level), 19)
	level_text.name = "ShowLevel"
	level.add_child(level_text)
	if not bool(progress.max):
		var bar := YardBallUi.Bar.new(14.0, 130.0)
		bar.name = "ShowLevelBar"
		bar.ratio = float(progress.xp) / 100.0
		level.add_child(bar)
	box.add_child(level)
	var challenge := GameState.show_challenge()
	box.add_child(StepCardUi.wood("Desafio de hoje", 13, Palette.WOOD_INK.lerp(Color.WHITE, 0.25)))
	(box.get_child(box.get_child_count() - 1) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(challenge_line(str(challenge.text), str(challenge.kind), int(challenge.have), int(challenge.need),
			bool(challenge.done), 15))
	var line := UiKit.hbox(12)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	var record := StepCardUi.wood("Recorde: %d" % GameState.trick_show_best(), 15)
	record.name = "ShowRecord"
	line.add_child(record)
	var wardrobe := FrameCard.button("Fantasias", "yellow", 130.0, "ShowHats", hats)
	line.add_child(wardrobe)
	box.add_child(line)
	if has_new():
		var badge := YardBallUi.picture(UiKit.ui_icon("rare_star"), 18.0, "ShowHatsNew")
		badge.size = Vector2(18, 18)
		badge.position = Vector2(-6, -4)
		wardrobe.add_child(badge)
	var reason := GameState.trick_show_error()
	if reason != "":
		var note := StepCardUi.wood(reason, 15)
		note.name = "ShowReason"
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.custom_minimum_size.x = width
		box.add_child(note)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)
	if reason == "":
		row.add_child(FrameCard.button("Começar o show", "green", 230.0, "ShowStart", start))
	else:
		row.add_child(FrameCard.locked_button("Começar o show", "Locked_ShowStart",
				func() -> void: Events.toast_requested.emit(reason), 230.0))


# --- Coleção de fantasias ---------------------------------------------------------------------------------------------

## Conteúdo da janela "Fantasias". `back` volta à janela do Show.
static func collection(back: Callable) -> Control:
	var chosen := GameState.show_hat()
	var width := FrameCard.inner_width()
	var column := UiKit.vbox(8)
	column.name = "HatCollection"
	column.set_meta("frame_card", true)
	var big := stage(Vector2(width, 160), chosen, 0.6, "BigTiro")
	big.floor_at = 0.93
	column.add_child(big)
	var chosen_name := StepCardUi.wood("Sem fantasia", 19)
	chosen_name.name = "BigHatName"
	chosen_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(chosen_name)
	var grid := GridContainer.new()
	grid.name = "HatGrid"
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(grid)
	var tile_width := floorf((width - 12.0) / 4.0)
	var pick := func(id: String, title: String) -> void:
		big.figure.set_hat(id)
		chosen_name.text = title
		for other: Node in grid.get_children():
			var on := str(other.name) == "Hat_" + id
			other.set_meta("selected", on)
			_tile_style(other as Button, on, bool(other.get_meta("owned")))
	var fresh := false
	for hat: Dictionary in GameState.show_hats():
		fresh = fresh or bool(hat.new)
		if str(hat.id) == chosen:
			chosen_name.text = str(hat.name)
		grid.add_child(_tile(hat, str(hat.id) == chosen, tile_width, pick))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.add_child(FrameCard.button("Sem fantasia", "yellow", 150.0, "Hat_none", func() -> void:
		GameState.use_show_hat("none")
		Haptics.tap()
		pick.call("none", "Sem fantasia")))
	row.add_child(FrameCard.button("Voltar", "yellow", 110.0, "HatsBack", back))
	column.add_child(row)
	if fresh:
		column.tree_entered.connect(func() -> void: GameState.see_show_hats(), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	return column


static func _tile(hat: Dictionary, chosen: bool, width: float, pick: Callable) -> Button:
	var id := str(hat.id)
	var owned := bool(hat.owned)
	var button := Button.new()
	button.name = "Hat_" + id
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(width, 90)
	button.set_meta("owned", owned)
	button.set_meta("selected", chosen)
	_tile_style(button, chosen, owned)
	var inside := UiKit.vbox(1)
	inside.alignment = BoxContainer.ALIGNMENT_CENTER
	inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(inside)
	inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 1)
	var image := YardBallUi.picture(_art("hat_" + id), 44.0, "Image")
	image.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if not owned:
		image.modulate = Color(0.2, 0.15, 0.12, 0.55)   # sombra da fantasia que falta
	inside.add_child(image)
	var caption := StepCardUi.wood(str(hat.name) if owned else str(hat.how_text), 12,
			Palette.WOOD_INK if owned else Palette.WOOD_INK.lerp(Color.WHITE, 0.2))
	caption.name = "Caption"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD
	caption.add_theme_constant_override("line_spacing", -2)
	inside.add_child(caption)
	if bool(hat.new):
		var badge := YardBallUi.picture(UiKit.ui_icon("rare_star"), 18.0, "NewHatMark")
		badge.size = Vector2(18, 18)
		badge.position = Vector2(width - 19.0, 1.0)
		button.add_child(badge)
	button.pressed.connect(func() -> void:
		var error := GameState.use_show_hat(id)
		if error != "":
			Haptics.error()
			Motion.shake(button)
			Events.toast_requested.emit(error)
			return
		Haptics.tap()
		pick.call(id, str(hat.name)))
	return button


static func _tile_style(button: Button, chosen: bool, owned: bool) -> void:
	for state: String in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
		button.add_theme_stylebox_override(state, YardRainUi._tile_box(chosen, owned))


# --- Fim da aula ------------------------------------------------------------------------------------------------------

static func _root(host: Control, node_name: String) -> Control:
	var root := Control.new()
	root.name = node_name
	root.z_index = CARD_Z
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	FrameCard.dim(root)
	return root


## Tira o cartão (uma vez só) e chama `then`.
static func _leave(root: Control, then: Callable) -> void:
	if not is_instance_valid(root) or root.is_queued_for_deletion():
		return
	root.name = str(root.name) + "Gone"
	root.hide()
	root.queue_free()
	if then.is_valid():
		then.call()


static func _body() -> VBoxContainer:
	var body := VBoxContainer.new()
	body.name = "ResultBody"
	body.add_theme_constant_override("separation", 8)
	body.custom_minimum_size.x = FrameCard.inner_width()
	return body


static func _actions(body: VBoxContainer) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "ResultActions"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	body.add_child(row)
	return row


static func _wrap(root: Control, title: String, node_name: String, body: Control, close: Callable) -> FrameCard:
	var frame := YardRainUi._frame(root, title, node_name, body, close)
	body.minimum_size_changed.connect(YardRainUi._fit.bind(root, frame, body), CONNECT_DEFERRED)
	return frame


## Cartão do fim da aula por cima de `host`. `result` é o de `GameState.trick_lesson_finish`; "De novo" e "Fechar" tiram o
## cartão e chamam `again` / `close`. Sem biscoito, "De novo" fica bloqueado com o motivo.
static func lesson_result(host: Control, trick_id: String, result: Dictionary, again: Callable, close: Callable) -> Control:
	var root := _root(host, "LessonResult")
	var width := FrameCard.inner_width()
	var body := _body()
	var actor := stage(Vector2(width, 156), GameState.show_hat(), 0.6, "ResultTiro", false)
	actor.floor_at = 0.95
	actor.trick = str(FRAMES.get(trick_id, trick_id))
	body.add_child(actor)
	var head := UiKit.hbox(8)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(gesture_chip(trick_id, 32.0))
	var title := StepCardUi.wood(str(Database.progression.tricks[trick_id].name), 24)
	title.name = "ResultTrick"
	head.add_child(title)
	body.add_child(head)
	var stars := UiKit.icon(CookPanel.stars_texture(int(result.stars), true), 48)
	stars.name = "LessonStars"
	stars.custom_minimum_size.x = 150
	stars.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stars.set_meta("stars", int(result.stars))
	body.add_child(stars)
	var level := YardRainUi._text("ResultLevel", 17)
	level.text = "%s · %d/%d" % [TrickUi.level_name(trick_id), int(result.have), int(result.need)]
	body.add_child(level)
	var bar := YardBallUi.Bar.new(14.0, 180.0)
	bar.name = "ResultBar"
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bar.ratio = float(result.have) / maxf(1.0, float(result.need))
	body.add_child(bar)
	if bool(result.get("level_up", false)):
		var banner := YardRainUi._text("LevelUpBanner", 17)
		banner.text = "Aprendeu!" if bool(result.get("learned", false)) else "Subiu de nível!"
		banner.add_theme_stylebox_override("normal", YardRainUi._level_box())
		body.add_child(banner)
		Haptics.success()
	var done := func() -> void: _leave(root, close)
	var row := _actions(body)
	var reason := GameState.trick_lesson_error(trick_id)
	if reason == "":
		row.add_child(FrameCard.button("De novo", "green", 168.0, "LessonAgain", func() -> void: _leave(root, again)))
	else:
		row.add_child(FrameCard.locked_button(reason, "LessonAgain", Callable(), 176.0))
	row.add_child(FrameCard.button("Fechar", "yellow", 104.0, "LessonDone", done))
	_wrap(root, "Muito bem!" if int(result.stars) >= 2 else "Aula feita!", "LessonResultFrame", body, done)
	if int(result.stars) == 3:
		YardRainUi._confetti(root, 50)
	return root


# --- Fim do show ------------------------------------------------------------------------------------------------------

## Cartão do fim do show por cima de `host`. `result` é o de `GameState.trick_show_finish`; "De novo" e "Fechar" tiram o
## cartão e chamam `again` / `close`. Fantasia nova aparece depois da barra.
static func show_result(host: Control, result: Dictionary, again: Callable, close: Callable) -> Control:
	var root := _root(host, "ShowResult")
	var width := FrameCard.inner_width()
	var body := _body()
	var done := func() -> void: _leave(root, close)
	YardRainUi._paws_part(body, int(result.paws))
	var points := YardRainUi._text("ResultScore", 34)
	points.text = "%d pontos" % int(result.score)
	body.add_child(points)
	var missing := int(result.get("missing", 0))
	if missing > 0 and float(missing) <= 0.2 * float(int(result.score) + missing):
		var near := YardRainUi._text("ResultMissing", 15)
		near.text = "Faltaram %d para a %dª patinha" % [missing, int(result.paws) + 1]
		body.add_child(near)
	else:
		var record := YardRainUi._text("ResultRecord", 15)
		record.text = "Novo recorde!" if bool(result.new_record) and int(result.score) > 0 else "Recorde: %d" % int(result.best)
		body.add_child(record)
	_level_part(root, body, result, width)
	var moved: Dictionary = result.get("challenge", {})
	if not moved.is_empty() and (int(moved.after) > int(moved.before) or bool(moved.done_now)):
		var line := challenge_line("Desafio do dia", str(moved.icon), int(moved.after), int(moved.need), bool(moved.done_now), 16)
		line.name = "ResultChallenge"
		body.add_child(line)
	var chips := HFlowContainer.new()
	chips.name = "ResultGains"
	chips.alignment = FlowContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 6)
	chips.custom_minimum_size.x = width
	body.add_child(chips)
	if int(result.get("coins", 0)) > 0:
		chips.add_child(FrameCard.pill("+%d" % int(result.coins), UiKit.ui_icon("coin"), "gold", "GainCoins", Callable(), 15))
	if int(result.get("biscuits", 0)) > 0:
		chips.add_child(FrameCard.pill("+%d Biscoitos" % int(result.biscuits), Database.item_icon("apple_biscuit"), "gold", "GainBiscuits", Callable(), 15))
	if bool(result.get("photo", false)):
		chips.add_child(FrameCard.pill("Nova foto!", UiKit.ui_icon("star"), "gold", "GainPhoto", Callable(), 15))
	if not bool(result.get("first_today", true)):
		var note := YardRainUi._text("ResultNote", 14)
		note.text = "O prêmio de hoje já foi. Vale recorde e nível."
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size.x = width
		body.add_child(note)
	var row := _actions(body)
	row.add_child(FrameCard.button("De novo", "green", 168.0, "ShowAgain", func() -> void: _leave(root, again)))
	row.add_child(FrameCard.button("Fechar", "yellow", 104.0, "ShowDone", done))
	_wrap(root, "Aplausos!", "ShowResultFrame", body, done)
	var queue: Array[String] = []
	for id: Variant in result.get("new_hats", []):
		queue.append(str(id))
	root.set_meta("new_hats", queue)
	if not queue.is_empty():
		if Motion.reduced:
			_next_new_hat(root, done)
		else:
			var wait := root.create_tween()
			wait.tween_interval(NEW_WAIT)
			wait.tween_callback(_next_new_hat.bind(root, done))
	return root


static func _level_part(root: Control, body: VBoxContainer, result: Dictionary, width: float) -> void:
	var progress := GameState.show_progress()
	var played := int(result.get("played_level", result.level))
	var level_up := bool(result.get("level_up", false))
	if not bool(progress.max) or level_up:
		var line := HBoxContainer.new()
		line.name = "ResultLevelBar"
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override("separation", 8)
		var from_text := YardRainUi._text("ResultFrom", 16)
		from_text.text = "Nível %d" % played
		line.add_child(from_text)
		var bar := YardBallUi.Bar.new(16.0, 130.0)
		bar.name = "ResultBar"
		line.add_child(bar)
		var to_text := YardRainUi._text("ResultTo", 16)
		to_text.text = str(played + 1)
		line.add_child(to_text)
		body.add_child(line)
		var before := float(result.get("xp_before", 0)) / 100.0
		var after := 1.0 if level_up else float(result.get("xp_after", 0)) / 100.0
		bar.ratio = before
		if Motion.reduced:
			bar.ratio = after
		else:
			bar.tree_entered.connect(func() -> void:
				var tween := bar.create_tween()
				tween.tween_interval(0.9)
				tween.tween_property(bar, "ratio", after, 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT),
					CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	if level_up:
		var banner := YardRainUi._text("LevelUpBanner", 16)
		banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		banner.custom_minimum_size.x = width
		banner.text = "Nível %d: %s" % [int(result.level), str(TrickPlay.level_cfg(int(result.level)).text)]
		banner.add_theme_stylebox_override("normal", YardRainUi._level_box())
		body.add_child(banner)
		Haptics.success()
		YardRainUi._confetti(root, 60)
	elif bool(progress.max):
		var master := YardRainUi._text("ResultLevel", 16)
		master.text = str(progress.next_text)
		body.add_child(master)


# --- Fantasia nova ----------------------------------------------------------------------------------------------------

## Uma por vez, no lugar do fim do show; acabou a fila, o resultado volta.
static func _next_new_hat(root: Control, close: Callable) -> void:
	if not is_instance_valid(root) or root.is_queued_for_deletion():
		return
	var old := root.find_child("NewHatFrame", false, false)
	if old != null:
		root.remove_child(old)
		old.queue_free()
	var result_frame := root.find_child("ShowResultFrame", false, false) as Control
	var queue: Array[String] = root.get_meta("new_hats")
	if queue.is_empty():
		GameState.see_show_hats()
		if result_frame != null:
			result_frame.show()
		return
	var id: String = queue.pop_front()
	var title := id
	for hat: Dictionary in GameState.show_hats():
		if str(hat.id) == id:
			title = str(hat.name)
	if result_frame != null:
		result_frame.hide()
	var next := func() -> void: _next_new_hat.call_deferred(root, close)
	var column := UiKit.vbox(10)
	column.name = "NewHat"
	column.custom_minimum_size.x = FrameCard.inner_width()
	var actor := stage(Vector2(FrameCard.inner_width(), 180), id, 0.66, "NewHatTiro", false)
	actor.floor_at = 0.95
	column.add_child(actor)
	var name_label := StepCardUi.wood(title, 22)
	name_label.name = "NewHatName"
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(name_label)
	var row := _actions(column)
	row.add_child(FrameCard.button("Usar", "green", 160.0, "NewHatUse", func() -> void:
		GameState.use_show_hat(id)
		next.call()))
	row.add_child(FrameCard.button("Depois", "yellow", 104.0, "NewHatLater", next))
	_wrap(root, "Fantasia nova!", "NewHatFrame", column, close)
	Haptics.success()
	YardRainUi._confetti(root, 50)
