class_name TrickGameUi
extends RefCounted
## Telas em volta do jogo de truques (docs/plans/truques/01_JOGO.md, seções 4, 5, 7 e 8): fim da aula, fim do show e
## "Fantasia nova!" (o menu é a `PlayBox`; a escolha da fantasia, a `YardStart`). As regras ficam no `GameState`; aqui é só desenho.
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
		figure = TiroFigure.new(TiroFigure.REST, hat, unit)
		figure.name = "Tiro"
		add_child(figure)
		resized.connect(_place)
		_place()

	func _ready() -> void:
		set_process(trick != "" and not Motion.reduced)
		_place()

	func _place() -> void:
		var box := size if size.x > 0.0 else custom_minimum_size
		figure.position = Vector2(box.x * 0.5, box.y * floor_at)
		queue_redraw()

	## Abana o rabo, faz o truque e volta a sentar, em laço.
	func _process(delta: float) -> void:
		var id := str(TiroFigure.TRICKS.get(trick, "give"))
		var frames := TiroFigure.clip(id)
		var fps := float(TiroFigure.CLIPS[id][1])
		var rest := float(TiroFigure.CLIPS.wag[0]) / float(TiroFigure.CLIPS.wag[1])
		_time = fmod(_time + delta, rest + frames.size() / fps)
		if _time < rest:
			figure.set_pose("wag_%d" % int(_time * float(TiroFigure.CLIPS.wag[1])))
		else:
			figure.set_pose(frames[mini(int((_time - rest) * fps), frames.size() - 1)])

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
	if result.has("hits"):
		var chips := UiKit.hbox(6)
		chips.name = "ResultNumbers"
		chips.alignment = BoxContainer.ALIGNMENT_CENTER
		chips.add_child(FrameCard.pill("%d acertos" % int(result.hits), null, "neutral", "ResultHits", Callable(), 15))
		chips.add_child(FrameCard.pill("%d seguidos" % int(result.chain), null, "neutral", "ResultChain", Callable(), 15))
		body.add_child(chips)
	var level := YardRainUi._text("ResultLevel", 17)
	level.text = GrowthUi.trick_line(trick_id)
	level.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	level.custom_minimum_size.x = 270
	level.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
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
	# Três estrelas: o verde leva adiante, como nas fases do quintal. Senão, chama para tentar outra vez.
	var ahead := int(result.stars) >= 3
	if reason == "":
		row.add_child(FrameCard.button("De novo", "yellow" if ahead else "green", 112.0 if ahead else 168.0, "LessonAgain", func() -> void: _leave(root, again)))
	else:
		row.add_child(FrameCard.locked_button(reason, "LessonAgain", Callable(), 176.0))
	if ahead:
		row.add_child(FrameCard.button("Continuar", "green", 160.0 if reason == "" else 104.0, "LessonDone", done))
	else:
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
	_paws_part(body, int(result.paws))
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
	# O primeiro show do dia já valeu o prêmio: o verde leva adiante.
	var ahead := bool(result.get("first_today", true))
	row.add_child(FrameCard.button("De novo", "yellow" if ahead else "green", 112.0 if ahead else 168.0, "ShowAgain", func() -> void: _leave(root, again)))
	row.add_child(FrameCard.button("Continuar" if ahead else "Fechar", "green" if ahead else "yellow", 160.0 if ahead else 104.0, "ShowDone", done))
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


static func _paws_part(body: VBoxContainer, paws: int) -> void:
	var medals := HBoxContainer.new()
	medals.name = "ResultPaws"
	medals.alignment = BoxContainer.ALIGNMENT_CENTER
	medals.add_theme_constant_override("separation", 10)
	medals.set_meta("paws", paws)
	body.add_child(medals)
	for i in 3:
		var texture := load("res://assets/sprites/ui/leash/hud/" + ("medal" if i < paws else "medal_off") + ".png") as Texture2D
		var medal := YardBallUi.picture(texture, 62.0, "ResultPaw_%d" % i)
		medal.pivot_offset = Vector2(31, 31)
		medals.add_child(medal)
		if i < paws and not Motion.reduced:
			medal.scale = Vector2.ZERO
			medal.tree_entered.connect(func() -> void:
				var tween := medal.create_tween()
				tween.tween_interval(0.25 + 0.22 * i)
				tween.tween_property(medal, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT),
					CONNECT_ONE_SHOT | CONNECT_DEFERRED)
