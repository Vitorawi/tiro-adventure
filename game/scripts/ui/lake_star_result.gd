extends "res://scripts/ui/lake_result.gd"
## Fim da pescaria na lagoa das estrelas: o peixe cresce enquanto os centímetros contam, as três barrinhas enchem e cada
## estrela acende na hora em que é alcançada. Embaixo, uma frase com o próximo passo. O raro acende as duas dele no fim.
## Ganhou coisa grande: um botão só, que leva ao mapa. Senão, Lagoa ou De novo. Geladeira cheia segue no cartão de sempre.
## Nós: `ResultGoals`, `ResultMap`, `ResultAgain`, `ResultHint`, `ResultCm`.

const START := 0.6
const TIPS := {"red": "Vermelha? Tire o dedo mais rápido", "taps": "No azul, bata mais rápido",
		"follow": "Na dourada, siga a patinha", "late": "Não demore: encha o anel"}

var _goals_box: Control
var _goal_pen := LakePen.new()
var _had: Array = []
var _got: Array = []
var _lit_at: Array[float] = [-1.0, -1.0, -1.0]
var _rare_at: Array[float] = [-1.0, -1.0]
var _cm: Label
var _hint: Label
var _buttons: Array[Control] = []
var _size01 := 0.0
var _q := 0.0
var _rare := false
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
	_rare = bool(out.get("shiny", false))
	_q = float(out.get("q", 0.0))
	_size01 = float(out.get("size", 0.0))
	_got = LakeStars.earned(id, out)
	for i in stars.size():
		_had.append(0 if (out.new_stars as Array).has(i) else int(stars[i]))
	_veil()
	var extras := _extras()
	var wide_goals := LakeTrio.TALL + (LakeTrio.RARE + 8.0 if _rare else 0.0)
	var body := _open(_head(), WATER_H + 84.0 + wide_goals + 82.0 + extras.size() * 34.0 + 62.0)
	_scene_top(body, id, false, FIRST_FISH if game.tutorial else str(_data.says), 128.0)
	if int(out.streak) >= 2:
		_streak(body)
	_name_row(body, WATER_H + 4.0)
	_cm = LakeWindow.txt(body, "", Rect2(0, WATER_H + 34.0, _width, 40), 30, Color("c96a00"), HORIZONTAL_ALIGNMENT_CENTER, 1, "ResultCm")
	_bar = Control.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(_bar)
	_goals_box = Control.new()
	_goals_box.name = "ResultGoals"
	_goals_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goals_box.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_goals_box.position = Vector2(0, WATER_H + 80.0)
	_goals_box.size = Vector2(_width, wide_goals)
	_goals_box.draw.connect(_draw_goals)
	body.add_child(_goals_box)
	var y := WATER_H + 80.0 + wide_goals + 8.0
	_hint = LakeWindow.txt(body, hint(out), Rect2(0, y, _width, 28), 17, CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 1, "ResultHint")
	y += 50.0
	var gains := UiKit.hbox(6)
	gains.name = "ResultGains"
	gains.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if int(out.xp) > 0:
		gains.add_child(_xp_pill(int(out.xp), "ResultXp"))
	if _own_coins() > 0:
		gains.add_child(_small_pill("+%d" % _own_coins(), load(COIN) as Texture2D, "ResultCoins"))
	_center(body, gains, y)
	_late.append(gains)
	y += 20.0
	for row: Array in extras:
		var pill := FrameCard.pill("%s  +%d" % [str(row[1]), int(row[2])], load(COIN) as Texture2D, "gold", "", Callable(), 15)
		_center(body, pill, y + 16.0)
		_late.append(pill)
		y += 34.0
	_two_buttons(body, y + 34.0, news(out) or game.tutorial)
	if Motion.reduced:
		_t = 9.0
	tick(0.0)


func _two_buttons(body: Control, y: float, one: bool) -> void:
	if one:
		_button(body, "Oba!" if bool(out.caught) else "Lagoa", "green", minf(260.0, _width), "ResultMap", game.to_map, Vector2(_width * 0.5, y))
	else:
		_button(body, "Lagoa", "yellow", 118.0, "ResultMap", game.to_map, Vector2(_width * 0.5 - 88.0, y))
		_button(body, "De novo", "green", 164.0, "ResultAgain", game.again, Vector2(_width * 0.5 + 62.0, y))
	for found in ["ResultMap", "ResultAgain"]:
		var button := body.find_child(found, true, false) as Control
		if button != null:
			_buttons.append(button)


## Escapou: quanto ele já tinha crescido e o que fazer da próxima. O raro só tem uma chance.
func _build_escape(id: String, legend: bool) -> void:
	if legend or not LakeStars.active() or LakeStars.goals(id).is_empty():
		super._build_escape(id, legend)
		return
	var rare := bool(out.get("shiny", false))
	var why := str(out.get("why", ""))
	var reason := str(GameState.LAKE_WHY.get(why, "Foi por pouco"))
	var body := _open("Escapou!", WATER_H + 148.0)
	_scene_top(body, id, false, str(_data.says), 120.0)
	_home = Vector2(_width * 0.32, 66.0)
	LakeWindow.txt(body, reason if rare else "Já estava com %s cm!" % LakeTrio.cm(float(out.cm)), Rect2(0, WATER_H + 12.0, _width, 28), 19,
			CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 1, "ResultWhy" if rare else "ResultCm")
	LakeWindow.txt(body, "Ele volta outro dia!" if rare else reason, Rect2(0, WATER_H + 44.0, _width, 26), 16, LakeWindow.SOFT,
			HORIZONTAL_ALIGNMENT_CENTER, 1, "ResultHint" if rare else "ResultWhy")
	_two_buttons(body, WATER_H + 112.0, rare)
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


## Hora de voltar ao mapa? (raro pego ou chegando, e o peixe que fechou a terceira estrela)
static func news(result: Dictionary) -> bool:
	return bool(result.get("shiny", false)) or (result.get("new_stars", []) as Array).has(2)


## A frase do fim: o que ele ganhou ou o que fazer para ganhar a próxima.
static func hint(result: Dictionary) -> String:
	var id := str(result.fish)
	if bool(result.get("shiny", false)):
		return "O raro vale +%d estrelas!" % LakeStars.rare_stars() if int(result.get("rare_stars", 0)) > 0 else "Mais um raro!"
	var earned := LakeStars.earned(id, result)
	if earned[2]:
		return "Gigante! Recorde novo!" if bool(result.record) and not bool(result.first) else "Gigante!"
	if (result.new_stars as Array).has(1):
		return "Agora vêm os grandões!"
	if earned[1]:
		var miss := maxf(0.5, LakeGrowth.giant_cm(id) - float(result.cm))
		return "%s %s cm para o Gigante!" % ["Faltou" if miss <= 1.0 else "Faltaram", LakeTrio.cm(miss)]
	if float(result.q) > float(LakeGrowth.cfg().well) - 0.07:
		return "Quase pescou bem!"
	return str(TIPS.get(str(result.get("weak", "")), TIPS.follow))


func _head() -> String:
	if _rare:
		return _name() + " raro!"
	return "Peixe novo!" if bool(out.first) else _name()


func _name_row(body: Control, y: float) -> void:
	LakeWindow.txt(body, str(_data.get("nick", "")) if _head().begins_with(_name()) else _name(), Rect2(0, y, _width, 28), 18, LakeWindow.SOFT,
			HORIZONTAL_ALIGNMENT_CENTER, 1, "ResultName")


func _draw_bar() -> void:
	pass


## Quando a contagem termina e quando a frase e os botões entram.
func _counted() -> float:
	return START + 0.5 + 0.8 * _size01


func _ready_at() -> float:
	return _counted() + (0.52 if _rare else 0.0) + 0.1


## Aula: a contagem acabou e os botões já estão à vista.
func settled() -> bool:
	return _goals_box != null and _t >= _ready_at() + 0.5


## Aula: o lugar da estrela `i` na tela.
func star_rect(i: int) -> Rect2:
	var wide := (_goals_box.size.x - 18.0) / 3.0
	return Rect2(_goals_box.global_position + Vector2(1.0 + i * (wide + 8.0), 0.0), Vector2(wide, LakeTrio.TALL))


func earned_well() -> bool:
	return bool(_got[1]) or int(_had[1]) > 0


func _pop(at: float) -> float:
	if at < 0.0 or Motion.reduced:
		return 1.0
	var age := _t - at
	return lerpf(2.6, 1.0, pow(clampf(age / 0.24, 0.0, 1.0), 2.0)) if age < 0.24 else 1.0 + 0.2 * maxf(0.0, sin((age - 0.24) * 14.0)) * exp(-(age - 0.24) * 6.0)


func _draw_goals() -> void:
	_goal_pen.begin(_goals_box)
	var id := str(out.fish)
	var p := clampf((_t - START) / maxf(0.01, _counted() - START), 0.0, 1.0)
	var m := 1.0 - pow(1.0 - p, 2.0)
	var now := [1.0, _q * m, _size01 * m]
	var fill := [minf(1.0, p * 4.0), now[1] / float(LakeGrowth.cfg().well), now[2] / float(LakeGrowth.cfg().giant)]
	var on := [0, 0, 0]
	for i in 3:
		on[i] = 1 if int(_had[i]) > 0 or (_lit_at[i] >= 0.0) else 0
	LakeTrio.paint(_goal_pen, Rect2(1, 0, _width - 2.0, LakeTrio.TALL), id, on, fill, 1.0, [_pop(_lit_at[0]), _pop(_lit_at[1]), _pop(_lit_at[2])])
	if _rare:
		var lit := int(_rare_at[0] >= 0.0) + int(_rare_at[1] >= 0.0)
		LakeTrio.paint_rare(_goal_pen, Rect2(1, LakeTrio.TALL + 8.0, _width - 2.0, LakeTrio.RARE), id, lit, 1.0, [_pop(_rare_at[0]), _pop(_rare_at[1])])


func tick(delta: float) -> void:
	super.tick(delta)
	if _paper != null:
		# O papel sobe da base com um leve salto.
		_paper_t += delta
		var k := 1.0 if Motion.reduced else clampf(_paper_t / 0.36, 0.0, 1.0) - 1.0
		_paper.position.y = _paper_y if Motion.reduced else _paper_y + (size.y + 40.0 - _paper_y) * (1.0 - (1.0 + 2.2 * k * k * k + 1.2 * k * k))
	if _goals_box == null:
		return
	var p := clampf((_t - START) / maxf(0.01, _counted() - START), 0.0, 1.0)
	var m := 1.0 - pow(1.0 - p, 2.0)
	_fish.scale *= 0.72 + 0.4 * _size01 * m
	_cm.text = "%s cm" % LakeTrio.cm(float(out.cm) if p >= 1.0 else LakeGrowth.cm_of(str(out.fish), _size01 * m))
	var need := [0.25, float(LakeGrowth.cfg().well), float(LakeGrowth.cfg().giant)]
	var have := [p, _q * m, _size01 * m]
	for i in 3:
		if _lit_at[i] < 0.0 and bool(_got[i]) and p > 0.2 and (p >= 1.0 or float(have[i]) >= float(need[i])):
			_light(_lit_at, i)
	if _rare:
		for i in 2:
			if _rare_at[i] < 0.0 and _t >= _counted() + 0.26 * (i + 1):
				_light(_rare_at, i)
	var ready_now := _t >= _ready_at()
	_hint.visible = ready_now
	var after := clampf((_t - _ready_at()) / 0.22, 0.0, 1.0)
	_hint.pivot_offset = _hint.size * 0.5
	_hint.scale = Vector2.ONE * (1.0 if Motion.reduced else 0.7 + 0.3 * after + 0.12 * sin(PI * after))
	for node in _late:
		node.modulate.a = 1.0 if ready_now else 0.0
	for button in _buttons:
		button.visible = _t >= _ready_at() + 0.3
	_goals_box.queue_redraw()


func _light(list: Array[float], i: int) -> void:
	list[i] = _t
	if not Motion.reduced:
		Haptics.success()


## Tocar adianta a contagem.
func _gui_input(event: InputEvent) -> void:
	super._gui_input(event)
	var button := event as InputEventMouseButton
	if _goals_box != null and button != null and button.pressed:
		_t = maxf(_t, _ready_at() + 0.3)
