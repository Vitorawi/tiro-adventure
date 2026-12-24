extends Control
## Placar da lagoa. Atrair: ★ nível · almanaque · X (a vara, a isca e a ajuda moram na bancadinha, embaixo). Briga: nós · patinha · X.
## Também a marca do dedo, a seta do que fazer (embaixo), o desafio do dia, a sequência e o balão do Tiro.
## Nó em `u` (360 de largura), por cima do mundo. Nós (testes): `LakeBook`, `LakeExit`.

const FONT := "res://assets/fonts/font_wood.tres"
const CREAM := Color("fff3d6")
const EDGE := Color("8a5a2c")
const INK := Color("4a2408")
const SUN := Color("ffd93b")
const TOP := 10.0
const PILL := 44.0

var game: LakeGame
var _height := 780.0
var _font: Font
var _plates: Control
var _book: Button
var _finger := Vector2.ZERO
var _finger_on := false
var _finger_alpha := 0.0
var _trail := PackedVector2Array()
var _challenge_left := 0.0
var _rare_left := 0.0
var _rare_i := -1
var _rare_text := ""
var _rare_color := Color.WHITE
var _plank: StyleBoxTexture
var _paper: StyleBoxTexture
var _challenge_flash := 0.0  ## depois do lançamento a placa só pisca quando o número muda
var _challenge: Dictionary = {}
var _say := ""
var _say_left := 0.0
var _say_span := 2.5
var _say_fish := ""
var _tip_see: Button
var _sight_i := -1
var _sight_text := ""
var _sight_left := 0.0
var _book_new := false
var _time := 0.0
var _banner_until := 0.0
var _cue_side := 0
var _cue_since := 0.0


func setup(p_game: LakeGame, k: float, height_u: float) -> void:
	game = p_game
	_height = height_u
	scale = Vector2.ONE * k
	size = Vector2(360.0, height_u)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if _plates != null:
		return
	_font = load(FONT) as Font
	_plates = Control.new()
	_plates.name = "Plates"
	_plates.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plates.draw.connect(_draw_plates)
	add_child(_plates)
	_book = _button("LakeBook", Rect2(256, TOP - 2, 48, 50), func() -> void: game.open_almanac())
	_tip_see = _button("LakeTipSee", Rect2(0, 0, 110, 44), func() -> void:
		_say_left = 0.0
		_tip_see.visible = false
		game.open_almanac(_say_fish))
	_tip_see.visible = false


func _button(node_name: String, rect: Rect2, action: Callable) -> Button:
	var result := BagUi.plain_button(action)
	result.name = node_name
	result.position = rect.position
	result.custom_minimum_size = rect.size
	result.size = rect.size
	add_child(result)
	return result


func _fight() -> bool:
	return game.run != null and game.run.state in ["fight", "net", "caught", "escaped"]


## Toque em cima de um botão do placar (o jogo não age).
func blocks(at: Vector2) -> bool:
	for button: Button in [_book, _tip_see]:
		if button.visible and Rect2(button.position, button.size).grow(4.0).has_point(at):
			return true
	return false


func refresh() -> void:
	if _plates == null:
		return
	var calm := not _fight()
	_book.visible = calm
	var almanac := "res://scripts/ui/fish_almanac.gd"
	_book_new = ResourceLoader.exists(almanac) and bool((load(almanac) as GDScript).call("any_new"))
	_plates.queue_redraw()


func finger(at: Vector2, down: bool) -> void:
	_finger = at
	_finger_on = down


## A faixa da lenda passa primeiro: o desafio espera.
func hold_challenge(seconds: float) -> void:
	_banner_until = _time + seconds
	_challenge_left += seconds


func show_challenge() -> void:
	var before := int(_challenge.get("have", -1))
	_challenge = GameState.lake_challenge()
	_challenge_left = 2.8
	_challenge_flash = 1.0 if before >= 0 and int(_challenge.get("have", -1)) != before else 0.0


const SAY_SECONDS := 4.5

## `fish` != "" = depois de escapar: o motivo e o botão "Ver dica" (abre a página no truque).
func say_dog(text: String, fish := "") -> void:
	_say = text
	_say_left = SAY_SECONDS if fish != "" else 2.5
	_say_span = _say_left
	_say_fish = fish


## Primeiro avistamento: etiqueta junto do peixe e o livro dá um pulinho.
func sighted(i: int, id: String) -> void:
	_sight_i = i
	_sight_text = "%s, %s" % [Database.item_name(id), str(Database.fishing.fish[id].get("nick", ""))]
	_sight_left = 1.5
	_book_new = true


func tick(delta: float) -> void:
	_time += delta
	_finger_alpha = move_toward(_finger_alpha, 1.0 if _finger_on else 0.0, delta * 9.0)
	_challenge_left = maxf(0.0, _challenge_left - delta)
	_rare_left = maxf(0.0, _rare_left - delta)
	_challenge_flash = maxf(0.0, _challenge_flash - delta)
	if game.run.state != "aim" and _challenge_flash <= 0.0 and _time >= _banner_until:
		_challenge_left = 0.0
	_say_left = maxf(0.0, _say_left - delta)
	_sight_left = maxf(0.0, _sight_left - delta)
	_tip_see.visible = _say_left > 0.0 and _say_fish != "" and game.phase == "play"
	_plates.queue_redraw()


func _text(at: Vector2, text: String, size_px: int, color: Color = INK, centered := true, outline := 0) -> void:
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var pos := Vector2(at.x - (width * 0.5 if centered else 0.0), at.y + size_px * 0.35)
	if outline > 0:
		_plates.draw_string_outline(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, outline, INK)
	_plates.draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


func _plate(rect: Rect2) -> void:
	if _plank == null:
		_plank = FrameCard.style("plank", 0.2, 46)
	_plates.draw_style_box(_plank, rect)


func _icon(id: String, center: Vector2, px: float, tint := Color.WHITE) -> void:
	var texture := LakeArt.tex(id)
	var unit := px / maxf(texture.get_width(), texture.get_height())
	var box := texture.get_size() * unit
	_plates.draw_texture_rect(texture, Rect2(center - box * 0.5, box), false, tint)


func _draw_plates() -> void:
	if game == null or game.run == null:
		return
	_draw_finger()
	if game.phase == "card":
		return
	if _fight():
		_draw_fight_top()
	else:
		_draw_calm_top()
	_draw_depth()
	_draw_cue()
	_draw_challenge()
	_draw_rare_word()
	_draw_streak()
	_draw_say()
	_draw_sighted()


func _draw_calm_top() -> void:
	var level := GameState.fishing_level()
	var lv := Rect2(130, TOP + 1, 100, PILL)
	_plate(lv)
	_plates.draw_colored_polygon(_star_points(lv.position + Vector2(24, 21), 14.0), SUN)
	_plates.draw_polyline(_closed(_star_points(lv.position + Vector2(24, 21), 14.0)), EDGE, 2.0, true)
	_text(lv.position + Vector2(68, 22), "Nv. %d" % level, 20)
	# Barra fina do XP.
	var levels: Array = Database.fishing.levels
	if level < levels.size():
		var from := float(levels[level - 1])
		var k := clampf((GameState.fishing.xp - from) / maxf(1.0, float(levels[level]) - from), 0.0, 1.0)
		_plates.draw_rect(Rect2(lv.position + Vector2(44, 34), Vector2(46, 4)), Color("e3cfa3"))
		_plates.draw_rect(Rect2(lv.position + Vector2(44, 34), Vector2(46 * k, 4)), Color("f59a23"))
	var hop := 0.0 if Motion.reduced or _sight_left <= 0.0 else absf(sin(_sight_left * 9.0)) * 7.0
	_icon("book", Vector2(280, TOP + 23 - hop), 46.0)
	if _book_new:
		_plates.draw_circle(Vector2(298, TOP + 6), 7.0, Color.WHITE, true, -1.0, true)
		_plates.draw_circle(Vector2(298, TOP + 6), 5.4, Color("e8402f"), true, -1.0, true)


func _draw_fight_top() -> void:
	var line := game.run.line
	var rect := Rect2(8, TOP + 1, 112, PILL)
	_plate(rect)
	var step := 80.0 / maxf(1.0, line.knots_max - 1)
	_plates.draw_line(rect.position + Vector2(16, 22), rect.position + Vector2(96, 22), Color("c99435"), 4.0, true)
	for i in line.knots_max:
		var at := rect.position + Vector2(16 + step * i, 22)
		var on := i < line.knots
		var r := minf(11.0, step * 0.55)
		var base := line.knots_max - (game.run.fish[game.run.hooked].extra_knots if game.run.hooked >= 0 else 0)
		_plates.draw_circle(at, r, EDGE, true, -1.0, true)
		_plates.draw_circle(at, r - 2.4, (Color("5fcf4a") if i >= base else Color("ffc02e")) if on else Color("d8c49a"), true, -1.0, true)
		if on:
			_plates.draw_circle(at + Vector2(-2.6, -3.0), 2.6, Color("fff0b0"), true, -1.0, true)
	var f := game.run.fight
	var full := f.power >= 1.0
	var bar := Rect2(152, TOP + 9, 134, 28)
	_plate(bar)
	var inner := Rect2(bar.position + Vector2(16, 7), Vector2(108, 14))
	_plates.draw_rect(inner, Color("e3cfa3"))
	var fill := f.power if f.power_left <= 0.0 else f.power_left / float(game.run.d.fight.power_seconds)
	var color := Color("ffb51f")
	if full and not Motion.reduced:
		color = color.lerp(Color("fff07a"), 0.5 + 0.5 * sin(_time * 12.0))
	_plates.draw_rect(Rect2(inner.position, Vector2(inner.size.x * clampf(fill, 0.0, 1.0), inner.size.y)), color)
	var paw := Vector2(150, TOP + 23)
	if full and not Motion.reduced:
		_plates.draw_circle(paw, 27.0 + 3.0 * sin(_time * 12.0), Color(1.0, 0.92, 0.3, 0.5), true, -1.0, true)
	_icon("paw_on" if full or f.power_left > 0.0 else "paw_off", paw, 46.0)
	if full:
		_text(Vector2(219, TOP + 54), "Toque no Tiro!", 18, SUN, true, 7)


func _star_points(at: Vector2, r: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 10:
		points.append(at + Vector2.from_angle(-PI * 0.5 + TAU * i / 10.0) * (r if i % 2 == 0 else r * 0.5))
	return points


func _closed(points: PackedVector2Array) -> PackedVector2Array:
	points.append(points[0])
	return points


func _draw_challenge() -> void:
	if _challenge_left <= 0.0 or _challenge.is_empty() or is_instance_valid(game.box) or _time < _banner_until:
		return
	var a := clampf(minf(_challenge_left, maxf(0.0, 2.8 - _challenge_left)) * 4.0, 0.0, 1.0)
	_plates.draw_set_transform(Vector2(0.0, (1.0 - a) * 14.0), 0.0, Vector2.ONE)
	var text := "%d/%d" % [int(_challenge.have), int(_challenge.need)]
	var name_text := str(_challenge.text)
	var width := clampf(_font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 92.0, 160.0, 300.0)
	var rect := Rect2(180.0 - width * 0.5, game.stage.surface + 14.0, width, 34.0)
	_plate(rect)
	_plates.draw_circle(rect.position + Vector2(19, 17), 11.0, Color("3faa46") if bool(_challenge.done) else SUN, true, -1.0, true)
	if bool(_challenge.done):
		_plates.draw_texture_rect(UiKit.ctl_icon("check"), Rect2(rect.position + Vector2(12, 10), Vector2(14, 14)), false, Color.WHITE)
	else:
		_text(rect.position + Vector2(19, 17), "!", 16)
	_text(rect.position + Vector2(36, 17), name_text, 16, INK, false)
	_text(rect.position + Vector2(width - 28, 17), text, 17, Color("a9500a"))
	_plates.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_streak() -> void:
	var streak := GameState.fishing.streak
	if streak < 2 or game.run.state in ["fight", "net"]:
		return
	var rect := Rect2(248, TOP + 56, 104, 28)
	_plate(rect)
	for i in 3:
		var at := rect.position + Vector2(13 + i * 8, 14)
		_plates.draw_circle(at, 6.0, Color("2aa8c9") if i < streak else Color("d8c49a"), true, -1.0, true)
		_plates.draw_arc(at, 6.0, -PI * 0.5, PI * 0.5, 10, INK, 1.4, true)
	_text(rect.position + Vector2(70, 14), "%d seguidos" % streak, 14)


## Balão do Tiro (depois de escapar): até três linhas e, com peixe, o "Ver dica" logo abaixo.
func _draw_say() -> void:
	if _say_left <= 0.0 or game.stage == null:
		return
	var a := clampf(minf(_say_left, _say_span - _say_left) * 6.0, 0.0, 1.0)
	var lines: Array[String] = []
	var line := ""
	for word: String in _say.split(" "):
		var next := word if line == "" else line + " " + word
		if line != "" and _font.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x > 250.0:
			lines.append(line)
			line = word
		else:
			line = next
	lines.append(line)
	var width := 34.0
	for one: String in lines:
		width = maxf(width, _font.get_string_size(one, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 34.0)
	var head := game.stage.dog_rect()
	var tall := 20.0 + lines.size() * 21.0
	var rect := Rect2(clampf(head.get_center().x - width * 0.3, 10.0, 350.0 - width), maxf(62.0, head.position.y - tall - 2.0), width, tall)
	_plates.draw_set_transform(rect.get_center() * (1.0 - a), 0.0, Vector2.ONE * a)
	_plates.draw_colored_polygon(PackedVector2Array([Vector2(rect.position.x + 32, rect.end.y - 4), Vector2(rect.position.x + 52, rect.end.y - 4), Vector2(rect.position.x + 34, rect.end.y + 14)]), CREAM)
	if _paper == null:
		_paper = FrameCard.card_style(false, 0.0, 0.0)
	_plates.draw_style_box(_paper, rect)
	for i in lines.size():
		_text(Vector2(rect.get_center().x, rect.position.y + 20.0 + i * 21.0), lines[i], 18)
	_plates.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _say_fish != "":
		# Embaixo do Tiro, já na água: não cobre o balão nem o cachorro.
		var pill := Rect2(Vector2(125.0, game.stage.surface + 56.0), Vector2(110, 36))
		_tip_see.position = pill.position - Vector2(0, 4)
		_plate(pill)
		_icon("book", pill.position + Vector2(22, 18), 26.0)
		_text(pill.position + Vector2(68, 18), "Ver dica", 17)


## Etiqueta do primeiro avistamento, junto do peixe.
func rare_word(i: int, text: String, color: Color) -> void:
	_rare_i = i
	_rare_text = text
	_rare_color = color
	_rare_left = 1.7


## "Raro!" perto do peixe e na frente de tudo; se a placa do desafio está em cima, vai por baixo dele.
func _draw_rare_word() -> void:
	if _rare_left <= 0.0 or game.stage == null:
		return
	var view := game.stage.fish_view(_rare_i)
	if view == null:
		return
	var at := view.position + Vector2(0.0, -view.length * 0.3 - 18.0)
	if at.y < game.stage.surface + 66.0:
		at.y = view.position.y + view.length * 0.3 + 22.0
	var wide := _font.get_string_size(_rare_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	var pos := Vector2(clampf(at.x - wide * 0.5, 8.0, 352.0 - wide), at.y + 9.0)
	var a := clampf(_rare_left * 3.0, 0.0, 1.0)
	_plates.draw_string_outline(_font, pos, _rare_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 7, Color(INK, a))
	_plates.draw_string(_font, pos, _rare_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(_rare_color, a))


func unsight() -> void:
	_sight_left = 0.0


func _draw_sighted() -> void:
	if _sight_left <= 0.0 or game.stage == null or game.stage.fx.call("has_hint"):
		return  # com dica na tela a etiqueta espera
	var view := game.stage.fish_view(_sight_i)
	if view == null:
		return
	var a := clampf(minf(_sight_left, 1.5 - _sight_left) * 6.0, 0.0, 1.0)
	var width := _font.get_string_size(_sight_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 54.0
	var at := view.position + Vector2(-width * 0.5, -view.length * 0.3 - 40.0)
	var rect := Rect2(clampf(at.x, 8.0, 352.0 - width), maxf(game.stage.surface + 6.0, at.y), width, 30.0)
	if _challenge_left > 0.0 and rect.position.y < game.stage.surface + 54.0:
		rect.position.y = game.stage.surface + 54.0  # a placa do desafio fica inteira
	for i in 6:
		var spark := view.position + Vector2.from_angle(TAU * i / 6.0 + _time * 2.0) * view.length * 0.55
		var r := 5.0 * a
		_plates.draw_line(spark - Vector2(r, 0), spark + Vector2(r, 0), Color("fff07a", a), 2.2, true)
		_plates.draw_line(spark - Vector2(0, r), spark + Vector2(0, r), Color("fff07a", a), 2.2, true)
	_plates.draw_set_transform(rect.get_center() * (1.0 - a), 0.0, Vector2.ONE * a)
	_plate(rect)
	_text(rect.get_center() + Vector2(13, 0), _sight_text, 16)
	var tier := int(game.run.fish[_sight_i].rarity)
	_plates.draw_texture_rect(LakeArt.tex("rare_%d" % tier), Rect2(rect.position + Vector2(5, 1), Vector2(28, 28)), false)
	_plates.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Na briga, o círculo claro sob o dedo; na lagoa, só um rastro discreto (a isca vai junto do dedo).
func _draw_finger() -> void:
	if game.run.duel != null and game.run.state == "fight":
		return  # a cordinha e o brilho são da `LakeDuelView`
	var at := _finger
	if not _finger_on:
		_trail.clear()
	elif _trail.is_empty() or _trail[_trail.size() - 1].distance_to(at) > 4.0:
		_trail.append(at)
		while _trail.size() > 9:
			_trail.remove_at(0)
	elif _trail.size() > 1:
		_trail.remove_at(0)
	if _finger_alpha <= 0.01 or game.run.state in ["caught", "escaped"]:
		return
	if game.run.state not in ["fight", "net"]:
		for i in _trail.size():
			var k := float(i + 1) / _trail.size()
			_plates.draw_circle(_trail[i], 2.0 + 5.0 * k, Color(1, 1, 1, 0.26 * k * _finger_alpha), true, -1.0, true)
		_plates.draw_arc(at, 17.0, 0.0, TAU, 32, Color(1, 1, 1, 0.55 * _finger_alpha), 2.2, true)
		return
	_plates.draw_circle(at, 34.0, Color(1, 1, 1, 0.20 * _finger_alpha), true, -1.0, true)
	_plates.draw_arc(at, 34.0, 0.0, TAU, 40, Color(1, 1, 1, 0.75 * _finger_alpha), 2.6, true)


func _arrow(at: Vector2, dir: Vector2, size_u: float, color: Color) -> void:
	var side := dir.orthogonal()
	_plates.draw_colored_polygon(PackedVector2Array([at + dir * size_u, at + side * size_u * 0.8, at - side * size_u * 0.8]), color)


## Régua fina na beirada: a rede em cima, o rostinho do peixe subindo até ela (quanto falta).
func _draw_depth() -> void:
	var run := game.run
	if run.state not in ["fight", "net"] or run.hooked < 0:
		return
	var top := game.stage.surface + 24.0
	var bottom := _height - (310.0 if run.duel != null else 190.0)
	var x := 336.0
	_plates.draw_line(Vector2(x, top), Vector2(x, bottom), Color(INK, 0.55), 8.0, true)
	_plates.draw_line(Vector2(x, top), Vector2(x, bottom), CREAM, 3.6, true)
	for i in range(1, 4):
		var tick_y := lerpf(top, bottom, i / 4.0)
		_plates.draw_line(Vector2(x - 6.0, tick_y), Vector2(x + 6.0, tick_y), Color(CREAM, 0.8), 2.0, true)
	var deep := maxf(360.0, float(run.plan.depth))
	var share := clampf(run.fish[run.hooked].pos.y / deep, 0.0, 1.0)
	var at := Vector2(x, lerpf(top, bottom, share))
	_plates.draw_circle(Vector2(x, top), 11.0, EDGE, true, -1.0, true)
	_plates.draw_circle(Vector2(x, top), 8.6, Color("8dff7a") if run.state == "net" else CREAM, true, -1.0, true)
	_icon("net", Vector2(x, top), 18.0)
	_plates.draw_circle(at, 13.0, EDGE, true, -1.0, true)
	_plates.draw_circle(at, 11.0, Color("7fd8ee"), true, -1.0, true)
	var face := LakeArt.tex(LakeArt.fish_piece(run.fish[run.hooked].id))
	var box := face.get_size() * (24.0 / face.get_width())
	_plates.draw_texture_rect(face, Rect2(at - box * 0.5, box), false)


## O que o dedo deve fazer agora. Puxar: a seta grande entra pela beirada do lado certo, na altura do polegar, e
## três divisas correm do dedo até ela. Soltar e recolher: os discos `let_go` / `hold` no centro, embaixo.
func _draw_cue() -> void:
	var run := game.run
	var mood := ""
	var dir := 0
	if run.state == "fight" and run.duel == null and not game.confirming:
		var f := run.fight
		var warning := f.warn_left > 0.0
		mood = f.warn_kind if warning else f.mood
		dir = f.warn_dir if warning else f.run_dir
	var pulling := mood in ["run", "jerk", "wrap", "feint"] and dir != 0
	var want := -dir if pulling else 0
	if want != _cue_side:
		_cue_side = want
		_cue_since = _time
	if game.stage.fx != null:
		game.stage.fx.set("order_side", want)
	if mood == "":
		return
	var at := Vector2(180.0, _height - 94.0)
	var beat := 0.0 if Motion.reduced else fposmod(_time * 1.6, 1.0)
	if pulling:
		_draw_pull(want)
	elif mood in ["dive", "jump", "shock"]:
		var release := not run.holding
		var side := 74.0 * (1.0 if release else 1.0 + 0.10 * sin(_time * 12.0))
		if release:
			_plates.draw_arc(at, 38.0 + beat * 16.0, 0.0, TAU, 36, Color(0.6, 1.0, 0.5, 1.0 - beat), 4.0, true)
		_sprite("let_go", at + Vector2(0.0, 0.0 if release else -beat * 8.0), side)
		_text(at + Vector2(0, 50), "Solto!" if release else "Solte o dedo", 18, Color("9dff86") if release else CREAM, true, 7)
	elif mood == "tired" or (mood == "calm" and not run.holding):
		var side := 70.0 * (1.0 if run.holding or Motion.reduced else 1.0 + 0.08 * sin(_time * 8.0))
		if not run.holding:
			_plates.draw_arc(at, 50.0 - beat * 14.0, 0.0, TAU, 36, Color(1.0, 0.95, 0.6, beat), 4.0, true)
		_sprite("hold", at, side)
		_text(at + Vector2(0, 50), "Segure", 18, CREAM, true, 7)


## `want`: +1 puxar para a direita, -1 para a esquerda.
func _draw_pull(want: int) -> void:
	var run := game.run
	var done := run.fight.countering
	var wrong := run.holding and run.fight.lean * float(want) < -0.3
	var age := 1.0 if Motion.reduced else clampf((_time - _cue_since) / 0.28, 0.0, 1.0)
	var enter := (1.0 - age) * (1.0 - age) * 90.0 - sin(PI * age) * 8.0
	var pulse := 0.0 if Motion.reduced or done else maxf(0.0, sin(_time * 9.0)) * 6.0
	var width := 86.0 if done else 76.0
	var at := Vector2(180.0 + want * (180.0 - width * 0.5 - 6.0), _height - 146.0)
	# O dedo nunca cobre a seta: ela sobe.
	if _finger_on and absf(_finger.x - at.x) < 80.0 and _finger.y < at.y + 76.0 and _finger.y > at.y - 60.0:
		at.y = _finger.y - 96.0
	if game.stage.fx != null:
		game.stage.fx.set("order_at", at)
	at.x += want * (enter + pulse)
	if wrong and not Motion.reduced:
		at.x += sin(_time * 50.0) * 6.0
	var from := _finger + Vector2(want * 40.0, 0.0) if _finger_on else Vector2(180.0 - want * 30.0, at.y)
	from.y = lerpf(from.y, at.y, 0.5)
	var to := at - Vector2(want * (width * 0.5 + 16.0), 0.0)
	if (to.x - from.x) * want > 58.0:
		for i in 3:
			var k := (i + 0.5) / 3.0 if Motion.reduced else fposmod(_time * 1.3 + i / 3.0, 1.0)
			_sprite("chevron", from.lerp(to, k), 20.0 + 6.0 * k, want < 0, sin(PI * k))
	_sprite("arrow_ok" if done else "arrow_go", at, width, want < 0)


## Peça centrada com a largura pedida (espelhada quando aponta para a esquerda).
func _sprite(id: String, center: Vector2, width: float, mirrored := false, a := 1.0) -> void:
	var texture := LakeArt.tex(id)
	var box := texture.get_size() * (width / texture.get_width())
	_plates.draw_set_transform(center, 0.0, Vector2(-1.0 if mirrored else 1.0, 1.0))
	_plates.draw_texture_rect(texture, Rect2(-box * 0.5, box), false, Color(1, 1, 1, a))
	_plates.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
