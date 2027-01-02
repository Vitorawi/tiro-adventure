class_name YardGoal
extends RefCounted
## O objetivo de cada fase do quintal, desenhado igual em todo lugar: na partida, no fim e no caminho.
## A conta (o que vale e quanto falta) é do motor de cada jogo (YardBall, YardRain, YardRun); aqui só se mostra.

const SOFT := CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
const PATH := "res://assets/sprites/ui/path/"
## Véu quase transparente atrás dos cartões: o quintal continua à vista.
const VEIL := Color(0.36, 0.2, 0.08, 0.16)
const TITLES: Array[String] = ["Quase!", "Boa!", "Muito bem!", "Incrível!"]


static func star(lit: bool) -> Texture2D:
	return load(PATH + ("star.png" if lit else "star_empty.png")) as Texture2D


## Número da fase no caminho do quintal (a ordem mora no growth.json).
static func phase(game: String, level: int) -> int:
	return GameState.yard_stage_index(game, level) + 1


static func of(game: String, level: int) -> Dictionary:
	match game:
		"ball": return YardBall.goal(level)
		"run": return YardRun.goal(level)
	return YardRain.goal(level)


## O desenho do objetivo, já no tamanho pedido.
static func icon(game: String, goal: Dictionary, px: float) -> Control:
	var id := str(goal.get("icon", ""))
	if game == "run":
		var file := YardBallUi.picture(load("res://assets/sprites/%s.png" % id) as Texture2D, px, "GoalIcon")
		file.size = Vector2(px, px)
		return file
	if game != "ball":
		var drawn := YardRainUi.ChallengeIcon.new({"jar": "pot"}.get(id, id), px)
		drawn.size = Vector2(px, px)
		return drawn
	var picture := YardBallUi.picture(YardBallUi.art(id), px, "GoalIcon")
	picture.size = Vector2(px, px)
	return picture


## "17 balões"
static func amount(goal: Dictionary, count: int) -> String:
	var words: Array = goal.left
	return "%d %s" % [count, str(words[0] if count == 1 else words[1])]


## "Faltou 1 balão" / "Faltaram 3 balões"
static func missing_text(goal: Dictionary, missing: int, next: int) -> String:
	var head := "Faltou" if missing == 1 else "Faltaram"
	var what := str(missing) if goal.is_empty() else amount(goal, missing)
	return "%s %s para a %dª estrela" % [head, what, next]


## Barra com as três estrelas: a 1ª logo adiante, a 2ª no meio e a 3ª no fim.
class Track extends Control:
	const AT := [0.24, 0.6, 1.0]
	var cuts: Array = [1, 2, 3]
	var shown := 0.0
	var _pop := [0.0, 0.0, 0.0]   # 0 = apagada, 1 = acesa; passa de 1 enquanto pula
	var _beat := [0.0, 0.0, 0.0]
	var star_px := 24.0
	var numbers := false

	func _init(want: Array, px: float = 24.0) -> void:
		cuts = want
		star_px = px
		texture_filter = SOFT
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func ratio(value: float) -> float:
		var from := 0.0
		var base := 0.0
		for i in 3:
			var cut := maxf(from + 1.0, float(cuts[i]))
			if value <= cut:
				return base + (AT[i] - base) * maxf(0.0, value - from) / (cut - from)
			from = cut
			base = AT[i]
		return 1.0

	func lit(value: float) -> int:
		return cuts.filter(func(cut: Variant) -> bool: return value >= float(cut)).size()

	func put(value: float) -> void:
		shown = value
		for i in 3:
			_pop[i] = 1.0 if i < lit(value) else 0.0
		queue_redraw()

	## Anda até `value`; estrela que acende pula.
	func step(value: float, delta: float) -> void:
		var before := lit(shown)
		var speed := maxf(4.0, absf(value - shown) * 7.0)
		shown = move_toward(shown, value, speed * delta)
		for i in range(before, lit(shown)):
			_beat[i] = 0.5
		var moving := shown != value
		for i in 3:
			_beat[i] = maxf(0.0, _beat[i] - delta)
			_pop[i] = 1.0 if i < lit(shown) else 0.0
			moving = moving or _beat[i] > 0.0
		if moving or before != lit(shown):
			queue_redraw()

	func star_at(i: int) -> Vector2:
		var from := star_px * 0.5
		var long := size.x - star_px
		return Vector2(from + long * float(AT[i]), size.y * 0.5 if not numbers else star_px * 0.5)

	func _draw() -> void:
		var y := star_at(0).y
		var high := star_px * 0.42
		var from := star_px * 0.5
		var long := size.x - star_px
		_bar(Rect2(from - high * 0.5, y - high * 0.5, long + high, high), Color("d9bd8a"))
		var fill := long * ratio(shown)
		if fill > 0.5:
			_bar(Rect2(from - high * 0.5, y - high * 0.5, fill + high, high), Color("ffb92e"))
			_bar(Rect2(from - high * 0.2, y - high * 0.32, fill + high * 0.3, high * 0.26), Color(1, 1, 1, 0.5))
		for i in 3:
			var at := star_at(i)
			var beat: float = _beat[i] / 0.5
			var px := star_px * (1.0 + 0.7 * sin(beat * PI))
			if beat > 0.0:
				draw_circle(at, px * (0.5 + 0.6 * (1.0 - beat)), Color(1.0, 0.86, 0.35, 0.45 * beat))
			draw_texture_rect(YardGoal.star(_pop[i] > 0.5), Rect2(at - Vector2(px, px) * 0.5, Vector2(px, px)), false)
			if numbers:
				var font := load(HomeUi.FONT) as Font
				var text := str(int(cuts[i]))
				var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
				draw_string(font, Vector2(clampf(at.x - wide * 0.5, 0.0, size.x - wide), star_px + 14.0), text,
						HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.WOOD_INK)

	func _bar(rect: Rect2, color: Color) -> void:
		var box := StyleBoxFlat.new()
		box.bg_color = color
		box.set_corner_radius_all(int(ceilf(rect.size.y * 0.5)))
		draw_style_box(box, rect)


## A placa da partida: o que juntar, quantos já foram e as estrelas.
class Plate extends Control:
	var track: Track
	var _count: Label
	var _icon: Control
	var _k := 1.0
	var _shown := -1
	var _bump := 0.0

	func _init(game: String, goal: Dictionary) -> void:
		name = "GoalPlate"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_icon = YardGoal.icon(game, goal, 32.0)
		_icon.name = "GoalIcon"
		add_child(_icon)
		_count = StepCardUi.wood("0", 21, Palette.WOOD_INK)
		_count.name = "GoalCount"
		_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(_count)
		track = Track.new(goal.need, 25.0)
		track.name = "GoalTrack"
		add_child(track)
		track.put(0.0)

	func place(rect: Rect2, k: float) -> void:
		_k = k
		position = rect.position
		size = rect.size
		var h := size.y
		_icon.scale = Vector2.ONE * k
		_icon.pivot_offset = Vector2.ZERO
		_icon.position = Vector2(8.0 * k, (h - 32.0 * k) * 0.5)
		_count.theme = HomeUi.theme(int(21.0 * k))
		_count.position = Vector2(41.0 * k, 0)
		_count.size = Vector2(32.0 * k, h)
		_count.pivot_offset = _count.size * 0.5
		track.star_px = 25.0 * k
		track.position = Vector2(77.0 * k, 0)
		track.size = Vector2(size.x - 86.0 * k, h)
		track.queue_redraw()
		queue_redraw()

	func step(value: int, delta: float, still: bool) -> void:
		if value != _shown:
			if _shown >= 0 and value > _shown and not still:
				_bump = 0.28
			_shown = value
			_count.text = str(value)
		_bump = maxf(0.0, _bump - delta)
		var grow := sin(_bump / 0.28 * PI)
		_count.scale = Vector2.ONE * (1.0 + 0.28 * grow)
		_icon.rotation = 0.16 * grow
		if still:
			if track.shown != float(value):
				track.put(value)
		else:
			track.step(value, delta)

	func icon_center() -> Vector2:
		return global_position + Vector2(24.0 * _k, size.y * 0.5)

	func _draw() -> void:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("fff6e0")
		box.border_color = Color("cfae78")
		box.set_border_width_all(3)
		box.set_corner_radius_all(int(size.y * 0.5))
		draw_style_box(box, Rect2(Vector2.ZERO, size))


## No fim da partida: as estrelas grandes que entram pulando.
static func stars_row(count: int, still: bool, hit := Callable()) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "ResultPaws"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.set_meta("paws", count)
	for i in 3:
		var big := 78.0 if i == 1 else 64.0
		var picture := YardBallUi.picture(star(i < count), big, "ResultPaw_%d" % i)
		picture.size_flags_vertical = Control.SIZE_SHRINK_END if i != 1 else Control.SIZE_SHRINK_BEGIN
		picture.pivot_offset = Vector2(big, big) * 0.5
		row.add_child(picture)
		if i < count and not still:
			picture.scale = Vector2.ZERO
			picture.tree_entered.connect(func() -> void:
				var tween := picture.create_tween()
				tween.tween_interval(0.25 + 0.3 * i)
				tween.tween_callback(func() -> void:
					Haptics.tap()
					if hit.is_valid():
						hit.call(i))
				tween.tween_property(picture, "scale", Vector2.ONE, 0.36).from(Vector2.ONE * 1.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT),
					CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	return row


## No fim: a barra da fase, que enche até onde a pessoa chegou.
static func end_track(goal: Dictionary, have: int, width: float, still: bool) -> Control:
	var holder := CenterContainer.new()
	holder.name = "ResultTrack"
	var track := Track.new(goal.need, 24.0)
	track.numbers = true
	track.custom_minimum_size = Vector2(minf(width, 250.0), 42.0)
	track.size = track.custom_minimum_size
	holder.add_child(track)
	track.put(float(have) if still else 0.0)
	if not still:
		track.tree_entered.connect(func() -> void:
			var tween := track.create_tween()
			tween.tween_interval(0.5)
			tween.tween_method(track.put, 0.0, float(have), 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT),
				CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	return holder


## "Fase 4 aberta!" numa pílula verde.
static func opened(number: int) -> Control:
	var center := CenterContainer.new()
	center.name = "PhaseOpen"
	center.add_child(FrameCard.pill("Fase %d aberta!" % number, star(true), "ok", "PhaseOpenPill", Callable(), 16))
	return center


## O aviso do começo da fase: o que fazer, quanto vale e o que cada estrela pede. Some com um toque.
class Intro extends VBoxContainer:
	const WIDE := 252.0
	var _icons: Array[Control] = []
	var _tap: Label
	var _time := 0.0

	func _init(game: String, level: int) -> void:
		var goal := YardGoal.of(game, level)
		name = "PhaseIntro"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		alignment = BoxContainer.ALIGNMENT_CENTER
		custom_minimum_size.x = WIDE
		add_theme_constant_override("separation", 4)
		_line("IntroPhase", "Fase %d" % YardGoal.phase(game, level), 15, Color("a06a35"))
		_line("BannerLevel", str(goal.name), 24, Palette.WOOD_INK)
		var worths: Array = []
		if game == "ball" and str(goal.kind) != "bonus":
			for lane: Variant in goal.get("lanes", [1, 2, 3]):
				worths.append([int(lane), YardBall.worth(level, str(goal.kind), int(lane))])
		if worths.is_empty():
			var stand := Control.new()
			stand.custom_minimum_size = Vector2(WIDE, 74)
			var picture := YardGoal.icon(game, goal, 70.0)
			picture.position = Vector2(WIDE * 0.5 - 35.0, 2)
			picture.pivot_offset = Vector2(35, 62)
			stand.add_child(picture)
			_icons.append(picture)
			add_child(stand)
		else:
			add_child(_worth_row(game, goal, worths))
		_line("BannerNews", str(goal.how), 17, Palette.WOOD_INK)
		var gap := Control.new()
		gap.custom_minimum_size.y = 3
		add_child(gap)
		var track := Track.new(goal.need, 28.0)
		track.name = "IntroTrack"
		track.numbers = true
		track.custom_minimum_size = Vector2(212, 46)
		track.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		track.put(float(goal.need[2]))
		add_child(track)
		_tap = _line("IntroTap", "Toque para começar", 15, Color("4f8a1c"))

	func _line(id: String, text: String, px: int, color: Color) -> Label:
		var label := StepCardUi.wood(text, px, color)
		label.name = id
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = WIDE
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
		return label

	## Perto grande e "+1", longe pequeno e "+3": o mesmo desenho que a pessoa vai ver no campo.
	func _worth_row(game: String, goal: Dictionary, worths: Array) -> Control:
		var row := Control.new()
		row.name = "IntroWorth"
		row.custom_minimum_size = Vector2(WIDE, 84)
		var step := 78.0
		var left := WIDE * 0.5 - step * (worths.size() - 1) * 0.5
		for i in worths.size():
			var px: float = [58.0, 46.0, 35.0][int(worths[i][0]) - 1]
			var picture := YardGoal.icon(game, goal, px)
			picture.position = Vector2(left + step * i - px * 0.5, 58.0 - px)
			row.add_child(picture)
			var far := i == worths.size() - 1
			var tag := StepCardUi.wood("+%d" % int(worths[i][1]), 24 if far else 18, Color("c8730a") if far else Palette.WOOD_INK)
			tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tag.position = Vector2(left + step * i - 30.0, 56.0 if not far else 53.0)
			tag.size = Vector2(60, 28)
			row.add_child(tag)
			picture.pivot_offset = Vector2(px * 0.5, px)
			_icons.append(picture)
		return row

	func _process(delta: float) -> void:
		if Motion.reduced or not is_visible_in_tree():
			return
		_time += delta
		for i in _icons.size():
			var hop := maxf(0.0, sin(_time * 4.2 - i * 0.9))
			_icons[i].scale = Vector2(1.04 - 0.1 * hop, 0.96 + 0.13 * hop)
		_tap.modulate.a = 0.8 + 0.2 * sin(_time * 4.0)


## Quanto o aviso espera sozinho: com calma na primeira vez, curtinho para quem já ganhou estrela ali.
static func intro_time(game: String, level: int) -> float:
	var stars: Dictionary = GameState.week.play.get("path_stars", {})
	return 9.0 if int(stars.get("%s:%d" % [game, level], 0)) == 0 else 3.5


## Põe o aviso da fase dentro da faixa do jogo (uma vez por partida).
static func fill_banner(banner: PanelContainer, game: String, level: int) -> void:
	for child: Node in banner.get_children():
		banner.remove_child(child)
		child.queue_free()
	banner.add_child(Intro.new(game, level))
