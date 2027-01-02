class_name YardRainUi
extends RefCounted
## Telas em volta da Chuva de petiscos "A torre do Tiro" (docs/plans/chuva/01_JOGO.md, seções 11 e 13): desafio do
## dia, fim da partida e "Cestinho novo!" (a escolha antes da partida é a `YardStart`). As regras ficam no `GameState`; aqui é só desenho.
## O mesmo molde da Bolinha (`YardBallUi`).

const DIR := "res://assets/sprites/ui/yard/rain/"
const MEDAL_DIR := "res://assets/sprites/ui/leash/hud/"
const ART_DATA := "res://data/yard_rain_art.json"
const SOFT := CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
const EDGE := Color("8a5a2c")
const CARD_Z := 2100        # por cima do placar do jogo
const NEW_WAIT := 2.0       # o "Cestinho novo!" espera a pessoa ver o resultado

static var _images: Dictionary = {}
static var _textures: Dictionary = {}   # quem desenha em `_draw` precisa segurar a textura, senão sai branca


static func art(key: String) -> Texture2D:
	if not _textures.has(key):
		_textures[key] = load(DIR + key + ".png") as Texture2D
	return _textures[key]


## Âncoras de uma imagem (pixels da fonte), de `yard_rain_art.json`.
static func info(key: String) -> Dictionary:
	if _images.is_empty():
		var parsed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ART_DATA))
		_images = parsed.images
	return _images.get(key, {})


static func _point(value: Array) -> Vector2:
	return Vector2(float(value[0]), float(value[1]))


## O cestinho (fundo, petiscos dentro e a frente por cima), sempre em escala uniforme no meio do espaço dado.
class Basket extends Control:
	const TREATS := [["treat_strawberry", 0.0, -34.0], ["treat_apple", -0.46, -10.0], ["treat_bone", 0.44, -8.0]]

	var skin := "wicker":
		set(value):
			skin = value
			queue_redraw()
	var filled := false

	func _init(skin_id: String = "wicker", with_treats: bool = false, box: Vector2 = Vector2(80, 64)) -> void:
		skin = skin_id
		filled = with_treats
		custom_minimum_size = box
		pivot_offset = box * 0.5
		texture_filter = YardRainUi.SOFT
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(func() -> void: pivot_offset = size * 0.5)

	## [textura, retângulo] na ordem de desenho, em pixels da fonte.
	func _layers() -> Array:
		var key := "basket_" + skin
		var data := YardRainUi.info(key)
		var whole := Rect2(Vector2.ZERO, YardRainUi._point(data.size))
		var layers := [[YardRainUi.art(key), whole]]
		if filled:
			var mouth := YardRainUi._point(data.mouth)
			for treat: Array in TREATS:
				var px := YardRainUi._point(YardRainUi.info(str(treat[0])).size)
				var at := mouth + Vector2(float(treat[1]) * float(data.mouth_rx), float(treat[2]))
				layers.append([YardRainUi.art(str(treat[0])), Rect2(at - px * 0.5, px)])
		layers.append([YardRainUi.art(key + "_front"), whole])
		return layers

	func _draw() -> void:
		var layers := _layers()
		var bounds: Rect2 = layers[0][1]
		for layer: Array in layers:
			bounds = bounds.merge(layer[1])
		var scale_by := minf(size.x / bounds.size.x, size.y / bounds.size.y)
		var origin := (size - bounds.size * scale_by) * 0.5 - bounds.position * scale_by
		for layer: Array in layers:
			var rect: Rect2 = layer[1]
			draw_texture_rect(layer[0], Rect2(origin + rect.position * scale_by, rect.size * scale_by), false)


## Desenho do desafio do dia (o campo `icon` de `yard_rain.json → challenge`).
class ChallengeIcon extends Control:
	var kind := "pot"

	func _init(icon_kind: String = "pot", px: float = 24.0) -> void:
		kind = icon_kind
		custom_minimum_size = Vector2(px, px)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		texture_filter = YardRainUi.SOFT
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _fit(key: String, box: Rect2) -> void:
		var texture := YardRainUi.art(key)
		var source := texture.get_size()
		var scale_by := minf(box.size.x / source.x, box.size.y / source.y)
		draw_texture_rect(texture, Rect2(box.position + (box.size - source * scale_by) * 0.5, source * scale_by), false)

	func _draw() -> void:
		var all := Rect2(Vector2.ZERO, size)
		match kind:
			"tower":
				var piece := Vector2(size.x, size.y * 0.5)
				_fit("treat_cheese", Rect2(Vector2(0.0, size.y * 0.5), piece))
				_fit("treat_apple", Rect2(Vector2(0.0, size.y * 0.25), piece))
				_fit("treat_strawberry", Rect2(Vector2.ZERO, piece))
			"gold":
				_fit("treat_gold", all)
			"strawberry":
				_fit("treat_strawberry", all)
			"basket":
				_fit("basket_wicker", all)
			"wish":
				_fit("label", all)
			_:
				_fit("jar", all)


## Desafio do dia numa linha: rótulo, desenho, n/m e o visto quando pronto (meta "count" = o rótulo do n/m).
static func challenge_line(caption: String, icon_kind: String, have: int, need: int, done: bool, px: int = 14) -> HBoxContainer:
	var line := UiKit.hbox(4)
	line.name = "ChallengeLine"
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(StepCardUi.wood(caption, px))
	# A Corrida diz o desenho pelo caminho do arquivo.
	var icon: Control = YardBallUi.picture(load("res://assets/sprites/%s.png" % icon_kind) as Texture2D, px + 10.0) if icon_kind.begins_with("ui/") \
			else ChallengeIcon.new(icon_kind, px + 10.0)
	icon.name = "ChallengeIcon"
	line.add_child(icon)
	var count := StepCardUi.wood("%d/%d" % [have, need], px, Palette.GO_INK if done else Palette.WOOD_INK)
	count.name = "ChallengeCount"
	line.add_child(count)
	line.set_meta("count", count)
	if done:
		var check := YardBallUi.picture(UiKit.ui_icon("check"), px + 4.0, "ChallengeDone")
		line.add_child(check)
	return line


static func _tile_box(chosen: bool, owned: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("ffefb4") if chosen else (Color("fff6e0") if owned else Color("eadcbe"))
	box.border_color = Color("f0a818") if chosen else Color("cfae78")
	box.set_border_width_all(4 if chosen else 2)
	box.set_corner_radius_all(12)
	box.anti_aliasing = true
	return box


# --- Fim da partida -------------------------------------------------------------------------------------------------

## Abre o fim da partida por cima de `host` (a tela do jogo, que cobre a tela toda). `outcome` é o retorno de
## `GameState.yard_rain_finish` (ou `yard_run_finish`: a Corrida usa o mesmo cartão, `game` "run"). "Jogar de novo" e "Fechar" tiram o cartão e chamam `on_again` / `on_close`.
## Devolve o nó raiz (`RainResult`), para quem quiser tirá-lo antes (Esc, voltar).
static func open_end(host: Control, outcome: Dictionary, on_again: Callable, on_close: Callable) -> Control:
	var root := Control.new()
	root.name = "RainResult"
	root.z_index = CARD_Z
	host.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	FrameCard.dim(root).color = YardGoal.VEIL
	var leave := func(then: Callable) -> void:
		if not is_instance_valid(root) or root.is_queued_for_deletion():
			return
		root.name = "RainResultGone"
		root.hide()
		root.queue_free()
		then.call()
	var close := func() -> void: leave.call(on_close)
	var width := FrameCard.inner_width()
	var body := VBoxContainer.new()
	body.name = "ResultBody"
	body.add_theme_constant_override("separation", 8)
	body.custom_minimum_size.x = width
	var goal: Dictionary = outcome.get("goal", {})
	var air := Control.new()   # a estrela do meio, mais alta, não encosta no título
	air.custom_minimum_size.y = 2.0
	body.add_child(air)
	body.add_child(YardGoal.stars_row(int(outcome.paws), Motion.reduced, func(_i: int) -> void: _confetti(root, 14)))
	var points := _text("ResultScore", 34 if goal.is_empty() else 28)
	points.text = "%d pontos" % int(outcome.score) if goal.is_empty() else YardGoal.amount(goal, int(outcome.goal_have))
	body.add_child(points)
	if not goal.is_empty():
		body.add_child(YardGoal.end_track(goal, int(outcome.goal_have), width, Motion.reduced))
	# Quanto faltou para a próxima estrela (sem objetivo, só quando foi por pouco: até 20% dela).
	var missing := int(outcome.get("missing", 0))
	if missing > 0 and (not goal.is_empty() or float(missing) <= 0.2 * float(int(outcome.score) + missing)):
		var close_call := _text("ResultMissing", 16)
		close_call.text = YardGoal.missing_text(goal, missing, int(outcome.paws) + 1)
		body.add_child(close_call)
	elif goal.is_empty():
		var record := _text("ResultRecord", 15)
		record.text = "Novo recorde!" if bool(outcome.new_record) and int(outcome.score) > 0 else "Recorde: %d" % GameState.yard_record(_game_of(outcome))
		body.add_child(record)
	var level_up := bool(outcome.get("level_up", false))
	if goal.is_empty():
		_level_part(root, body, outcome, width)
	elif level_up:
		body.add_child(YardGoal.opened(YardGoal.phase(_game_of(outcome), int(outcome.get("played_level", 1))) + 1))
		Haptics.success()
		_confetti(root, 60)
	_challenge_part(body, outcome)
	var chips := HFlowContainer.new()
	chips.name = "ResultGains"
	chips.alignment = FlowContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 6)
	chips.custom_minimum_size.x = width
	body.add_child(chips)
	if int(outcome.get("happiness", 0)) > 0:
		chips.add_child(FrameCard.pill("+%d Felicidade" % int(outcome.happiness), UiKit.ui_icon("heart"), "neutral", "GainHappy", Callable(), 15))
	if int(outcome.get("smart", 0)) > 0:
		chips.add_child(FrameCard.pill("Esperteza", UiKit.ui_icon("star"), "gold", "GainSmart", Callable(), 15))
	if int(outcome.get("coins", 0)) > 0:
		chips.add_child(FrameCard.pill("+%d" % int(outcome.coins), UiKit.ui_icon("coin"), "gold", "GainCoins", Callable(), 15))
	if not bool(outcome.get("rewarded", true)):
		var note := _text("ResultNote", 14)
		note.text = "Só por diversão neste período."
		body.add_child(note)
	var row := HBoxContainer.new()
	row.name = "ResultActions"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	body.add_child(row)
	var ahead := not goal.is_empty() and (level_up or int(outcome.paws) >= 3)
	row.add_child(FrameCard.button("De novo" if ahead else "Jogar de novo", "yellow" if ahead else "green", 112.0 if ahead else 168.0, "RainAgain", func() -> void: leave.call(on_again)))
	row.add_child(FrameCard.button("Continuar" if ahead else "Fechar", "green" if ahead else "yellow", 160.0 if ahead else 104.0, "RainClose", close))
	var frame := _frame(root, "Muito bem!" if goal.is_empty() else YardGoal.TITLES[int(outcome.paws)], "RainResultFrame", body, close)
	# Os selos só sabem a altura depois de quebrar a linha: a moldura acompanha.
	body.minimum_size_changed.connect(_fit.bind(root, frame, body), CONNECT_DEFERRED)
	var queue: Array[String] = []
	for id: Variant in outcome.get("new_skins", []):
		queue.append(str(id))
	root.set_meta("new_skins", queue)
	if not queue.is_empty():
		if Motion.reduced:
			_next_new_basket(root, close)
		else:
			var wait := root.create_tween()
			wait.tween_interval(NEW_WAIT)
			wait.tween_callback(_next_new_basket.bind(root, close))
	return root


static func _frame(root: Control, title: String, node_name: String, content: Control, close: Callable) -> FrameCard:
	var frame := FrameCard.new(title, close, false)
	frame.name = node_name
	root.add_child(frame)
	frame.body.add_child(content)
	content.size.x = content.custom_minimum_size.x
	_fit.call_deferred(root, frame, content)
	return frame


## Chega adiado: sem tipo nos argumentos, porque a tela pode já ter fechado.
static func _fit(root: Variant, frame: Variant, content: Variant) -> void:
	if not is_instance_valid(frame) or not is_instance_valid(root) or not is_instance_valid(content):
		return
	var height: float = content.get_combined_minimum_size().y
	content.size = Vector2(content.custom_minimum_size.x, height)
	frame.fit(height)
	frame.position = Vector2(FrameCard.rest_x(), roundf((root.size.y - frame.size.y) * 0.5))


static func _text(node_name: String, px: int) -> Label:
	var label := StepCardUi.wood("", px, Palette.WOOD_INK)
	label.name = node_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


## Barra de nível: enche do que era até o que ficou; subiu, vira a faixa do nível novo.
static func _game_of(outcome: Dictionary) -> String:
	return str(outcome.get("game", "catch"))


static func _level_part(root: Control, body: VBoxContainer, outcome: Dictionary, width: float) -> void:
	var progress := GameState.run_progress() if _game_of(outcome) == "run" else GameState.rain_progress()
	var played := int(outcome.get("played_level", outcome.level))
	var level_up := bool(outcome.get("level_up", false))
	if not bool(progress.max) or level_up:
		var line := HBoxContainer.new()
		line.name = "ResultLevelBar"
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override("separation", 8)
		var from_text := _text("ResultFrom", 16)
		from_text.text = "Nível %d" % played
		line.add_child(from_text)
		var bar := YardBallUi.Bar.new(16.0, 130.0)
		bar.name = "ResultBar"
		line.add_child(bar)
		var to_text := _text("ResultTo", 16)
		to_text.text = str(int(outcome.level) if level_up else played + 1)
		line.add_child(to_text)
		body.add_child(line)
		var before := float(outcome.get("xp_before", 0)) / 100.0
		var after := 1.0 if level_up else float(outcome.get("xp_after", 0)) / 100.0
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
		var banner := _text("LevelUpBanner", 16)
		banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		banner.custom_minimum_size.x = width
		banner.text = "Nível %d: %s" % [int(outcome.level), str((YardRun.level_cfg(int(outcome.level)) if _game_of(outcome) == "run" else YardRain.level_cfg(int(outcome.level))).text)]
		banner.add_theme_stylebox_override("normal", _level_box())
		body.add_child(banner)
		Haptics.success()
		_confetti(root, 60)
	elif bool(progress.max):
		var master := _text("ResultLevel", 16)
		master.text = str(progress.next_text)
		body.add_child(master)


static func _level_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("ffdc6a")
	box.border_color = EDGE
	box.set_border_width_all(2)
	box.set_corner_radius_all(14)
	box.content_margin_left = 10.0
	box.content_margin_right = 10.0
	box.content_margin_top = 6.0
	box.content_margin_bottom = 6.0
	return box


## Desafio do dia: só aparece se andou nesta partida.
static func _challenge_part(body: VBoxContainer, outcome: Dictionary) -> void:
	var moved: Dictionary = outcome.get("challenge", {})
	if moved.is_empty() or (int(moved.after) <= int(moved.before) and not bool(moved.done_now)):
		return
	var challenge := GameState.run_challenge() if _game_of(outcome) == "run" else GameState.rain_challenge()
	var line := challenge_line("Desafio do dia", str(challenge.icon), int(moved.after), int(moved.need), bool(moved.done_now), 16)
	line.name = "ResultChallenge"
	body.add_child(line)


## Papeizinhos caindo uma vez, por cima do cartão.
static func _confetti(root: Control, count: int) -> void:
	if Motion.reduced:
		return
	var image := Image.create(6, 9, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var paper := CPUParticles2D.new()
	paper.name = "Confetti"
	paper.texture = ImageTexture.create_from_image(image)
	paper.z_index = 1
	paper.amount = count
	paper.lifetime = 2.2
	paper.one_shot = true
	paper.explosiveness = 0.75
	paper.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	var screen := FrameCard.screen()
	paper.emission_rect_extents = Vector2(screen.x * 0.5, 40.0)
	paper.position = Vector2(screen.x * 0.5, -40.0)
	paper.direction = Vector2.DOWN
	paper.spread = 25.0
	paper.gravity = Vector2(0, 260)
	paper.initial_velocity_min = 80.0
	paper.initial_velocity_max = 220.0
	paper.angle_min = -180.0
	paper.angle_max = 180.0
	paper.angular_velocity_min = -360.0
	paper.angular_velocity_max = 360.0
	var colors := Gradient.new()
	colors.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	colors.colors = PackedColorArray([Color("ff6f91"), Color("ffc93c"), Color("6fd3ff"), Color("7be07b"), Color("c49bff")])
	paper.color_initial_ramp = colors
	root.add_child(paper)
	paper.emitting = true


# --- Cestinho novo --------------------------------------------------------------------------------------------------

## Um cestinho novo por vez, no lugar do fim da partida; acabou a fila, o resultado volta.
static func _next_new_basket(root: Control, close: Callable) -> void:
	if not is_instance_valid(root) or root.is_queued_for_deletion():
		return
	var old := root.find_child("NewBasketFrame", false, false)
	if old != null:
		root.remove_child(old)
		old.queue_free()
	var result_frame := root.find_child("RainResultFrame", false, false) as Control
	var queue: Array[String] = root.get_meta("new_skins")
	if queue.is_empty():
		GameState.see_rain_skins()
		if result_frame != null:
			result_frame.show()
		return
	var id: String = queue.pop_front()
	var title := id
	for skin: Dictionary in GameState.rain_skins():
		if str(skin.id) == id:
			title = str(skin.name)
	if result_frame != null:
		result_frame.hide()
	var next := func() -> void: _next_new_basket.call_deferred(root, close)
	var content := new_basket(id, title, FrameCard.inner_width(), func() -> void:
		GameState.use_rain_skin(id)
		next.call(), next)
	_frame(root, "Cestinho novo!", "NewBasketFrame", content, close)
	Haptics.success()
	_confetti(root, 50)


## Conteúdo do cartão "Cestinho novo!": o cestinho grande nos raios, o nome, Usar e Depois.
static func new_basket(id: String, name_text: String, width: float, use: Callable, later: Callable) -> Control:
	var column := UiKit.vbox(10)
	column.name = "NewBasket"
	column.custom_minimum_size.x = width
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(width, 170)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.clip_contents = true
	column.add_child(stage)
	var rays := YardBallUi.picture(load("res://assets/sprites/ui/fx/rays.png") as Texture2D, 190.0, "NewBasketRays")
	rays.size = Vector2(190, 190)
	rays.pivot_offset = Vector2(95, 95)
	rays.position = Vector2(width * 0.5 - 95.0, -10.0)
	rays.modulate = Color(1.0, 0.85, 0.4, 0.55)
	stage.add_child(rays)
	var image := Basket.new(id, true, Vector2(170, 128))
	image.name = "NewBasketImage"
	image.size = Vector2(170, 128)
	image.pivot_offset = Vector2(85, 64)
	image.position = Vector2(width * 0.5 - 85.0, 21.0)
	stage.add_child(image)
	var title := StepCardUi.wood(name_text, 22)
	title.name = "NewBasketName"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.add_child(FrameCard.button("Usar", "green", 160.0, "NewBasketUse", use))
	row.add_child(FrameCard.button("Depois", "yellow", 104.0, "NewBasketLater", later))
	column.add_child(row)
	if not Motion.reduced:
		stage.tree_entered.connect(func() -> void:
			rays.create_tween().set_loops().tween_property(rays, "rotation", TAU, 14.0).from(0.0)
			var jump := image.create_tween()
			image.scale = Vector2.ONE * 0.2
			jump.tween_property(image, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	return column
