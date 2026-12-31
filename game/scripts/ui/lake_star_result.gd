extends "res://scripts/ui/lake_result.gd"
## Cartão do "Pegou!" com o mapa das estrelas: o peixe e a fala, a régua com a bandeirinha do desafio e os três desafios com
## as estrelas caindo. Ganhou alguma coisa: um botão só, que leva ao mapa contar as estrelas. Senão, Lagoa ou De novo.
## Escapou e geladeira cheia seguem no cartão de sempre. Nós: `ResultGoals`, `ResultMap`, `ResultAgain`.

const ROW := 46.0
const STEP := 0.42
const FIRST := 1.05

var _goals_box: Control
var _goal_pen := LakePen.new()
var _goals: Array = []
var _fresh: Array = []
var _done: Array = []
var _heard := 0
var _flag := 0.0
var _paper: Control
var _paper_y := 0.0
var _paper_t := 0.0


func setup(p_game: LakeGame, p_out: Dictionary) -> void:
	var stars: Array = p_out.get("stars", [])
	if not bool(p_out.caught) or str(p_out.get("full", "")) != "" or stars.is_empty():
		super.setup(p_game, p_out)
		return
	game = p_game
	out = p_out
	position = Vector2.ZERO
	size = game.size
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var id := str(out.fish)
	_data = Database.fishing.fish[id]
	_goals = LakeStars.goals(id)
	_fresh = out.new_stars
	_done = stars
	_veil()
	var extras := _extras()
	var tall := WATER_H + 84.0 + _goals.size() * (ROW + 6.0) + 40.0 + extras.size() * 34.0 + 58.0
	var body := _open(_head(), tall)
	_scene_top(body, id, false, FIRST_FISH if game.tutorial else str(_data.says), clampf(112.0 + float(out.cm) * 0.3, 116.0, 148.0))
	if int(out.streak) >= 2:
		_streak(body)
	_name_row(body, WATER_H + 4.0)
	for goal: Array in _goals:
		if str(goal[0]) == "cm":
			_flag = float(goal[1])
	_size_row(body, WATER_H + 38.0)
	_goals_box = Control.new()
	_goals_box.name = "ResultGoals"
	_goals_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goals_box.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_goals_box.position = Vector2(0, WATER_H + 78.0)
	_goals_box.size = Vector2(_width, _goals.size() * (ROW + 6.0))
	_goals_box.draw.connect(_draw_goals)
	body.add_child(_goals_box)
	var y := WATER_H + 78.0 + _goals_box.size.y + 18.0
	var gains := UiKit.hbox(6)
	gains.name = "ResultGains"
	gains.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if int(out.xp) > 0:
		gains.add_child(_xp_pill(int(out.xp), "ResultXp"))
	if _own_coins() > 0:
		gains.add_child(_small_pill("+%d" % _own_coins(), load(COIN) as Texture2D, "ResultCoins"))
	if bool(out.get("shiny", false)):
		gains.add_child(_small_pill("Raro!", LakeArt.tex("rare_3"), "ResultShiny"))
	_center(body, gains, y)
	_late.append(gains)
	y += 20.0
	for row: Array in extras:
		var pill := FrameCard.pill("%s  +%d" % [str(row[1]), int(row[2])], load(COIN) as Texture2D, "gold", "", Callable(), 15)
		_center(body, pill, y + 16.0)
		_late.append(pill)
		y += 34.0
	y += 34.0
	if news(out):
		_button(body, "Oba!", "green", minf(260.0, _width), "ResultMap", game.to_map, Vector2(_width * 0.5, y))
	else:
		_button(body, "Lagoa", "yellow", 118.0, "ResultMap", game.to_map, Vector2(_width * 0.5 - 88.0, y))
		_button(body, "De novo", "green", 164.0, "ResultAgain", game.again, Vector2(_width * 0.5 + 62.0, y))
	if Motion.reduced:
		_t = 9.0
	tick(0.0)


## Com o mapa a lagoa fica acesa atrás: nada escurece.
func _veil() -> void:
	gui_input.connect(func(_event: InputEvent) -> void: pass)


## No lugar da moldura com placa: um papel liso subindo da base, com o título solto na água.
func _open(title_text: String, tall: float) -> Control:
	var wide := minf(size.x - 20.0, 380.0)
	_width = wide - 32.0
	var paper := Control.new()
	paper.name = "ResultCard"
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	paper.size = Vector2(wide, tall + 28.0)
	paper.position = Vector2((size.x - wide) * 0.5, size.y - paper.size.y - 22.0)
	add_child(paper)
	paper.draw.connect(func() -> void:
		_goal_pen.begin(paper)
		_goal_pen.box(0, 5, wide, paper.size.y, 28.0, LakeMap.WOOD_DARK)
		_goal_pen.box(0, 0, wide, paper.size.y, 28.0, LakeMap.PAPER, 4.0, LakeMap.WOOD)
		_goal_pen.word(title_text, LakePen.SUN if bool(out.caught) else LakePen.CREAM, -32.0, 1.0, wide - 40.0, wide * 0.5))
	var body := Control.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.position = Vector2(16, 16)
	body.size = Vector2(_width, tall)
	paper.add_child(body)
	_paper = paper
	_paper_y = paper.position.y
	return body


## Há o que contar no mapa? (estrela, peixe novo, raro pego ou raro chegando)
static func news(result: Dictionary) -> bool:
	return bool(result.get("first", false)) or bool(result.get("shiny", false)) or str(result.get("visit", "")) != "" or not (result.get("new_stars", []) as Array).is_empty()


func _head() -> String:
	return "Brilhante!" if bool(out.get("shiny", false)) else ("Peixe novo!" if bool(out.first) else super._head())


func _draw_bar() -> void:
	super._draw_bar()
	if _flag <= 0.0:
		return
	var x := 2.0 + (_bar.size.x - 4.0) * clampf(_flag / maxf(1.0, float((_data.cm as Array)[1])), 0.0, 1.0)
	_bar.draw_line(Vector2(x, -9), Vector2(x, 13), Color("8c2b18"), 2.2)
	_bar.draw_colored_polygon(PackedVector2Array([Vector2(x, -10), Vector2(x + 11.0, -5.5), Vector2(x, -1)]), Color("e8553f"))


func _draw_goals() -> void:
	_goal_pen.begin(_goals_box)
	for i in _goals.size():
		var late := _fresh.find(i)
		var k := 1.0 if late < 0 else clampf((_t - FIRST - late * STEP) / 0.26, 0.0, 1.0)
		var on := int(_done[i]) > 0 and k > 0.0
		var star := 1.0
		if late >= 0 and k > 0.0 and not Motion.reduced:
			var after := _t - FIRST - late * STEP
			star = lerpf(3.4, 1.0, k * k) if k < 1.0 else 1.0 + 0.25 * maxf(0.0, sin((after - 0.26) * 14.0)) * exp(-(after - 0.26) * 6.0)
		LakeMap.draw_goal(_goal_pen, Rect2(2.0, i * (ROW + 6.0), _width - 4.0, ROW), _goals[i], on, 1.0, star)


func tick(delta: float) -> void:
	super.tick(delta)
	if _paper != null:
		# O papel sobe da base com um leve salto.
		_paper_t += delta
		var k := 1.0 if Motion.reduced else clampf(_paper_t / 0.36, 0.0, 1.0) - 1.0
		_paper.position.y = _paper_y if Motion.reduced else _paper_y + (size.y + 40.0 - _paper_y) * (1.0 - (1.0 + 2.2 * k * k * k + 1.2 * k * k))
	if _goals_box == null:
		return
	while _heard < _fresh.size() and _t >= FIRST + 0.26 + _heard * STEP:
		_heard += 1
		if not Motion.reduced:
			Haptics.success()
	_goals_box.queue_redraw()


func _gui_input(event: InputEvent) -> void:
	super._gui_input(event)
	var button := event as InputEventMouseButton
	if _goals_box != null and button != null and button.pressed:
		_t = maxf(_t, FIRST + _fresh.size() * STEP + 0.3)
