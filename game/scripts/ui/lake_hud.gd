class_name LakeHud
extends Control
## O que fica por cima da cena: sair, almanaque e, com a isca fora d'água, o nível e o desafio do dia (ou a lenda que
## apareceu). Nó em u. Nós (testes): `LakeExit`, `LakeBook`.

const ALMANAC := "res://scripts/ui/fish_almanac.gd"
const WOOD := Color("9a6430")
const SHADOW := Color8(74, 36, 8, 102)
const GOLD := Color("ffc93c")
const TRACK := Color("e3cfa3")
const FILL := Color("f59a23")
const DOT := Color("e8402f")
const ICONS := {"net": "net", "ruler": "ruler", "knot": "knots", "paws": "paw_on", "book": "book", "bubble": "bubble"}
const LEGEND_SECONDS := 4.0
const LEGEND_TEXT := "Uma lenda apareceu!"

var game: LakeGame
var _pen := LakePen.new()
var _exit: Button
var _book: Button
var _run: LakeFishing.Run  ## a pescaria que já foi vista (para o aviso da lenda)
var _legend_left := 0.0
var _book_a := 1.0
var _calm := true
var _air := false
var _new := false
var _level := 1
var _xp := 0.0  ## 0..1 até o próximo nível
var _challenge: Dictionary = {}


func setup(p_game: LakeGame) -> void:
	game = p_game
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_exit = _button("LakeExit", func() -> void: game.ask_exit())
	_book = _button("LakeBook", func() -> void: game.open_almanac())


func _button(node_name: String, action: Callable) -> Button:
	var button := BagUi.plain_button(action)
	button.name = node_name
	button.size = Vector2(48, 48)
	add_child(button)
	return button


func layout(height_u: float) -> void:
	size = Vector2(360.0, height_u)
	var top: float = game.scene.top
	_exit.position = Vector2(30.0, top + 22.0) - _exit.size * 0.5
	_book.position = Vector2(330.0, top + 23.0) - _book.size * 0.5
	queue_redraw()


## Valores que só mudam entre uma pescaria e outra.
func refresh() -> void:
	_level = GameState.fishing_level()
	var levels: Array = Database.fishing.levels
	_xp = 1.0
	if _level < levels.size():
		var from := float(levels[_level - 1])
		_xp = clampf((GameState.fishing.xp - from) / maxf(1.0, float(levels[_level]) - from), 0.0, 1.0)
	_challenge = GameState.lake_challenge() if game.trial == "" else {}  # no teste da DEV nada conta
	_new = ResourceLoader.exists(ALMANAC) and bool((load(ALMANAC) as GDScript).call("any_new"))
	queue_redraw()


func tick(delta: float) -> void:
	var run := game.run
	if run == null:
		return
	var legend_was := _legend_left > 0.0
	if run != _run:
		_run = run
		_legend_left = LEGEND_SECONDS if str(run.plan.get("legend", "")) != "" else 0.0
	_legend_left = maxf(0.0, _legend_left - delta)
	var lake := run.lake
	var in_lake: bool = game.scene.mode == "lake" and game.phase == "play"
	var calm := in_lake and lake.dance == null and lake.phase != "bite" and lake.phase != "call"
	var air := in_lake and lake.phase == "air"
	var book_a := move_toward(_book_a, 1.0 if calm else 0.0, delta / 0.15)
	if calm != _calm or air != _air or book_a != _book_a or legend_was != (_legend_left > 0.0):
		_calm = calm
		_air = air
		_book_a = book_a
		queue_redraw()
	_book.visible = _calm


## O toque em `at` (u) é de um botão daqui?
func blocks(at: Vector2) -> bool:
	for button: Button in [_exit, _book]:
		if button.visible and Rect2(button.position, button.size).grow(4.0).has_point(at):
			return true
	return false


func _draw() -> void:
	if game == null or game.run == null:
		return
	_pen.begin(self)
	var top: float = game.scene.top
	_pen.piece("wood_close", 30.0, top + 22.0, 44.0)
	if _book_a > 0.01:
		_pen.piece("wood_disc", 330.0, top + 23.0, 46.0, _book_a)
		_pen.piece("book", 330.0, top + 23.0, 30.0, _book_a)
		if _new:
			_pen.alpha = _book_a
			_pen.disc(345.0, top + 7.0, 7.0, Color.WHITE)
			_pen.disc(345.0, top + 7.0, 5.4, DOT)
			_pen.alpha = 1.0
	if _air:
		_draw_air(top)


## A ponta da vara fica em `superfície - 172`: em tela baixa o nível e o desafio dividem uma linha só, acima dela.
func _draw_air(top: float) -> void:
	var tight: bool = game.scene.surface - 172.0 < 80.0
	var legend := _legend_left > 0.0
	if not tight:
		_draw_level(180.0 - 66.0, top + 6.0)
		if legend:
			_draw_legend(180.0, top + 43.0)
		else:
			_draw_challenge(180.0, top + 43.0, false)
	elif legend:
		_draw_legend(180.0, top + 4.0)
	elif _challenge.is_empty():
		_draw_level(180.0 - 66.0, top + 1.0)
	else:
		var wide := _challenge_width(true)
		var x := 180.0 - (132.0 + 6.0 + wide) * 0.5
		_draw_level(x, top + 1.0)
		_draw_challenge(x + 138.0 + wide * 0.5, top + 5.0, true)


## Placa creme como a do placar da briga.
func _plate(x: float, y: float, w: float, h: float, fill := LakePen.CREAM) -> void:
	_pen.box(x, y + 3.0, w, h, 12.0, SHADOW)
	_pen.box(x, y, w, h, 12.0, fill, 2.6, WOOD)


## Estrela, "Nv. N" e a barrinha de XP (132 u de largura).
func _draw_level(x: float, y: float) -> void:
	_plate(x, y, 132.0, 31.0)
	var star := PackedVector2Array()
	for i in 10:
		star.append(Vector2(x + 18.0, y + 16.0) + Vector2.from_angle(-PI * 0.5 + TAU * i / 10.0) * (10.0 if i % 2 == 0 else 4.8))
	_pen.poly(star, LakePen.SUN)
	star.append(star[0])
	_pen.line(star, 1.8, WOOD, false)
	_pen.text("Nv. %d" % _level, x + 33.0, y + 15.5, 16.0, LakePen.INK, "left", 0.0, LakePen.INK, 46.0)
	_pen.box(x + 83.0, y + 12.0, 39.0, 7.0, 3.5, TRACK)
	if _xp > 0.01:
		_pen.box(x + 83.0, y + 12.0, maxf(7.0, 39.0 * _xp), 7.0, 3.5, FILL)


func _challenge_text(short: bool) -> String:
	if bool(_challenge.done):
		return "Feito!" if short else "Desafio feito!"
	var progress := "%d/%d" % [int(_challenge.have), int(_challenge.need)]
	return progress if short else progress + " " + str(_challenge.text).substr(str(_challenge.text).find(" ") + 1)


func _challenge_width(short: bool) -> float:
	return LakePen.text_width(_challenge_text(short), 13) + 40.0


func _draw_challenge(center: float, y: float, short: bool) -> void:
	if _challenge.is_empty():
		return
	var wide := _challenge_width(short)
	var x := center - wide * 0.5
	_plate(x, y, wide, 23.0)
	var icon := "wood_ok" if bool(_challenge.done) else str(ICONS.get(str(_challenge.icon), "net"))
	var art := LakeArt.size(icon)
	if art.x > 0.0:
		_pen.piece(icon, x + 17.0, y + 11.5, 18.0 * art.x / maxf(art.x, art.y))
	_pen.text(_challenge_text(short), x + 31.0, y + 11.5, 13.0, LakePen.INK, "left")


func _draw_legend(center: float, y: float) -> void:
	var wide := LakePen.text_width(LEGEND_TEXT, 14) + 48.0
	var x := center - wide * 0.5
	_plate(x, y, wide, 25.0, GOLD)
	_pen.piece("rare_3", x + 18.0, y + 12.0, 24.0)
	_pen.text(LEGEND_TEXT, x + 34.0, y + 12.5, 14.0, LakePen.INK, "left")
