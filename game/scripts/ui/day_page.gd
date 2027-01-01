class_name DayPage
extends Control
## A tela Dia e noite (página inteira do `FramePanel`, nó `TodayPanel`). A mesma varanda, metade de dia e metade de noite, com uma
## tigela em cada lado: comeu nos dois, as duas metades da patinha se juntam. É a hora de verdade do celular.
##  - em cima: sol e lua com as horas, o Tiro do lado de agora, as tigelas e a patinha partida ao meio;
##  - embaixo: uma frase, UMA ação (dar comida, deixar pronto ou tirar da tigela) e a fila das patinhas para crescer.
## A aula (`lesson`) é a própria tela se montando, no toque da pessoa (`PageTalk`).
## Regras e estados vêm do `GameState`/`MealUi` (`period_state`): aqui só se lê e se desenha.

const DIR := "res://assets/sprites/ui/day/"
const DAY := preload(DIR + "day.webp")
const NIGHT := preload(DIR + "night.webp")
const SHADER := preload("res://assets/shaders/day_night.gdshader")
const BOWLS := {"done": "bowl_full", "stored": "bowl_stored"}
const STAR := preload("res://assets/sprites/ui/missions/star.png")
const SHEET := 262.0
const BOWL := Vector2(90.0, 67.5)  # o recorte da tigela; a base dela fica a 95% da altura
const PAW := 80.0
## O Tiro com fome: um sonho com comida na cabeça e um teatrinho que se repete (olha, fareja a tigela vazia, late).
const DREAM := Vector2(100.0, 66.0)
const DREAM_SECONDS := 1.9
const ACT_SECONDS := 6.4
const SNIFF := Vector2(1.9, 4.0)  # de quando a quando ele está com o focinho na tigela

var lesson := ""  # "", "first" (aula da história: dá a patinha de presente) ou "again" (rever)
var talk: PageTalk

var _anim := HomeAnim.new()
var _bottom := 0.0
var _scene := Control.new()
var _view := TextureRect.new()
var _paint := ShaderMaterial.new()
var _tiro: IsoFigure
var _paw := Control.new()
var _header := Control.new()
var _sheet := Control.new()
var _split := 0.5
var _zoom := 0.0  # 1 = a varanda ocupa a página toda (na aula, antes da folha); 0 = só a parte de cima
var _order: Array = []
var _signature := ""
var _trading := false  # a fila das patinhas virou o "trocar estrelas por uma patinha"
var _entered := false
var _clock := 0.0
var _act := 0.0         # em que ponto do teatrinho da fome ele está
var _act_step := ""
var _dream: Control      # a nuvem com a comida que ele imagina (só com fome)
var _dream_item := -1
var _shown: Dictionary = {}  # metade -> já apareceu na tela (a aula mostra uma de cada vez)
var _paw_on := true
var _sheet_on := true
var _hours_on := true
var _halves: Dictionary = {}  # metade -> 0..1, quanto daquela metade da patinha está pintada


func _init() -> void:
	name = "TodayPanel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents = true
	add_child(_anim)
	_scene.name = "DayScene"
	_scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scene)
	_paint.shader = SHADER
	_paint.set_shader_parameter("night", NIGHT)
	_view.name = "DayView"
	_view.texture = DAY
	_view.material = _paint
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_SCALE
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene.add_child(_view)
	_header.name = "DayHeader"
	_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_header)
	_sheet.name = "DaySheet"
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sheet)
	talk = PageTalk.new()
	add_child(talk)
	_order = Database.meals.periods.keys()
	for period: String in _order:
		_shown[period] = true
	Events.state_changed.connect(refresh)


## A página aberta agora, se houver.
static func current() -> DayPage:
	var panel := FramePanel.current()
	return panel.body() as DayPage if panel != null else null


func teaching() -> bool:
	return lesson != "" and talk.running()


## O papel passa por trás das abas, mas o toque ali é delas.
func _has_point(point: Vector2) -> bool:
	return point.y < _bottom


func place(area: Vector2, bottom: float) -> void:
	size = area
	_bottom = bottom
	talk.place(area)
	_signature = ""
	if not _entered and lesson != "":
		_hide_all()
	refresh()
	if not _entered:
		_entered = true
		if lesson != "": _begin_lesson()
		else: _arrive()


# --- Dados -----------------------------------------------------------------------------------------------------

func _now_period() -> String:
	return str(GameState.meal_info().period)


static func other(period: String) -> String:
	var order: Array = Database.meals.periods.keys()
	return str(order[1 - order.find(period)])


## Quanto da metade da patinha já está ganho: comeu naquele período (ou a patinha do dia já saiu).
func _won(period: String) -> bool:
	return bool(GameState.meal_info().paw) or MealUi.period_state(period) == "done"


func refresh() -> void:
	if size.x <= 0.0 or is_queued_for_deletion():
		return
	var info := GameState.meal_info()
	var states: Array = _order.map(func(period: String) -> String: return MealUi.period_state(period))
	var paws := goal()
	var next := str([states, info.period, info.paw, MealUi.asking_period(), GameState.stored_meals(), _storable(), paws, GameState.star_paw_error(), GameState.stars_to_trade(), _trading, size, _shown, _paw_on, _sheet_on, _hours_on, lesson])
	if next == _signature:
		return
	_signature = next
	_layout_scene()
	_build_header()
	_build_sheet()
	if lesson == "":
		for period: String in _order:
			_fill(period, 1.0 if _won(period) else 0.0, _entered)


## A meta das patinhas: {have, need, next} (vazio = a fase não pede patinhas).
static func goal() -> Dictionary:
	var info := GameState.growth_info()
	for req: Dictionary in info.requirements:
		if str(req.get("counter", "")) == "well_fed_day":
			return {"have": mini(int(req.have), int(req.need)), "need": int(req.need), "next": str(info.next.name)}
	if info.phase == "newborn":
		var won := GameState.paw_stamps().filter(func(entry: Dictionary) -> bool: return entry.kind != "missed").size()
		return {"have": mini(won, MealUi.paws_needed()), "need": MealUi.paws_needed(), "next": ""}
	return {}


## Pratos que dá para deixar prontos agora (no máximo quatro).
func _storable() -> Array[String]:
	var items: Array[String] = []
	if not GameState.food_lesson_done() or GameState.week.stored.size() >= int(Database.meals.get("stored_slots", 2)):
		return items
	for id: String in GameState.meal_items_owned():
		if GameState.store_meal_error(id) == "": items.append(id)
	return items.slice(0, 4)


# --- Cena ------------------------------------------------------------------------------------------------------

func _sheet_top() -> float:
	return _bottom - SHEET


func _center_x(period: String) -> float:
	return size.x * (0.25 if _order.find(period) == 0 else 0.75)


func _set_split(value: float) -> void:
	_split = value
	_paint.set_shader_parameter("split", value)


func _layout_scene() -> void:
	for old: Node in _scene.get_children():
		if old != _view and old != _paw:
			_scene.remove_child(old)
			old.queue_free()
	for period: String in _order:
		_build_half(period)
	if _paw.get_parent() == null:
		_build_paw()
	_scene.move_child(_paw, -1)
	_paw.visible = _paw_on
	_place_scene()


## Tudo no lugar para o tamanho de agora da varanda (`_zoom`): o céu fica no alto e as tigelas ficam no chão.
func _place_scene() -> void:
	var small := _sheet_top() + 10.0
	var tall := lerpf(small, _bottom + 24.0, _zoom)
	var side := maxf(tall, size.x * 1.1)
	_scene.size = Vector2(size.x, tall)
	_view.size = Vector2(side, side)
	_view.position = Vector2((size.x - side) / 2.0, tall - side)
	var cut := (side - size.x) / 2.0 / side
	_paint.set_shader_parameter("window", Vector2(cut, 1.0 - cut))
	_set_split(_split)
	var floor_y := lerpf(small - 44.0, _bottom - 52.0, _zoom)
	var talking := lesson != ""
	for period: String in _order:
		var half := _scene.find_child("Slot_" + period, false, false)
		if half == null: continue
		var sky := half.get_node("Top") as Control
		sky.position = Vector2(_center_x(period), (188.0 if talking else 86.0))  # na aula a faixa da Laís ocupa o alto
		sky.scale = Vector2.ONE * (lerpf(0.8, 1.0, _zoom) if talking else 1.0)
		var roomy := _zoom > 0.6 or not talking  # na última fala o céu fica baixo: só o sol e a lua
		(sky.get_node("SlotName") as Control).visible = roomy
		(sky.get_node("SlotHours") as Control).visible = roomy and _hours_on
		var ground := half.get_node("Floor") as Control
		ground.position = Vector2(_center_x(period), floor_y)
		ground.scale = Vector2.ONE * lerpf(1.0, 1.25, _zoom)
	_paw.position = Vector2(size.x / 2.0, lerpf(floor_y - PAW / 2.0 - 43.0, floor_y - 235.0, _zoom)) - _paw.pivot_offset
	_paw.scale = Vector2.ONE * _paw_size()


func _paw_size() -> float:
	return lerpf(1.0, 1.35, _zoom)


## Um lado da varanda. No alto (`Top`): astro, nome e horas. No chão (`Floor`): o Tiro do lado de agora, a tigela e o estado dela.
func _build_half(period: String) -> void:
	var sun := _order.find(period) == 0
	var state := MealUi.period_state(period)
	var now := _now_period() == period
	var side := Control.new()
	side.name = "Slot_" + period
	side.set_meta("state", state)
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.visible = bool(_shown[period])
	_scene.add_child(side)
	var top := Control.new()
	top.name = "Top"
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(top)
	var px := 84.0 if now else 70.0
	var sky := GrowthPage.art(top, load(DIR + ("sun.png" if sun else "moon.png")), Rect2(-px / 2.0 + (8.0 if sun else -8.0), -px / 2.0, px, px), "Sky")
	sky.pivot_offset = sky.size / 2.0
	var ink := Color("7a3c00") if sun else Color("1c2560")
	HomeUi.text(top, "Dia" if sun else "Noite", Rect2(-80.0, 42.0, 160.0, 28.0), 24, Color.WHITE, ink, 6, "SlotName")
	var window := GameState.meal_window(period)
	HomeUi.text(top, "das %dh às %dh" % [window.x, window.y], Rect2(-80.0, 68.0, 160.0, 20.0), 15, Color.WHITE, ink, 5, "SlotHours")
	var ground := Control.new()
	ground.name = "Floor"
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(ground)
	var way := 1.0 if sun else -1.0  # os dois lados são espelhados: a tigela fica para o meio, o Tiro para fora
	# As duas tigelas ficam lado a lado no meio, com a patinha em cima; na aula, que olha de perto, cada uma no seu canto.
	var spot := Vector2((22.0 if lesson != "" else size.x / 2.0 - _center_x(_order[0]) - BOWL.x / 2.0 - 5.0) * way, -3.0)
	var hungry := now and state == "open" and MealUi.asking_period() == period
	var shade := GrowthPage.art(ground, HomeUi.tex_plain("home_nova_sh_dog"), Rect2(spot.x - 46.0, -13.0, 92.0, 19.0), "BowlShade")
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	var bowl := GrowthPage.art(ground, load(DIR + str(BOWLS.get(state, "bowl_empty")) + ".png"), Rect2(spot - Vector2(BOWL.x / 2.0, BOWL.y * 0.95), BOWL), "Bowl")
	bowl.pivot_offset = Vector2(BOWL.x / 2.0, BOWL.y * 0.95)
	bowl.set_meta("rest", bowl.position)
	bowl.set_meta("way", way)
	if now:
		_tiro = figure(GameState.growth.phase)
		_tiro.name = "DayTiro"
		_tiro.set_height(118.0)
		_tiro.position = Vector2(-34.0 * way, -1.0)
		_tiro.set_meta("rest", _tiro.position)
		_tiro.scale.x = way
		ground.add_child(_tiro)
	if state in ["soon", "closed"]: bowl.modulate = Color(0.80, 0.80, 0.92, 1.0)
	if hungry:
		_build_dream(ground, way)
	else:
		_build_state(ground, period, state, Vector2(spot.x - 9.0 * way, 18.0))


## Com fome ninguém precisa ler: ele olha para a tigela vazia e sonha com comida.
func _build_dream(host: Control, way: float) -> void:
	_dream = Control.new()
	_dream.name = "Dream"
	_dream.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dream.size = DREAM
	_dream.position = Vector2(38.0 * way - DREAM.x / 2.0, -184.0)
	_dream.set_meta("rest", _dream.position)
	_dream.pivot_offset = Vector2(DREAM.x / 2.0 - 30.0 * way, DREAM.y)
	host.add_child(_dream)
	for dot: Array in [["home_bubble_dot_big", 11.0, Vector2(-36.0, 66.0)], ["home_bubble_dot_small", 7.0, Vector2(-41.0, 78.0)]]:
		var side := float(dot[1])
		var at: Vector2 = Vector2(DREAM.x / 2.0, 0.0) + Vector2(dot[2].x * way, dot[2].y)
		GrowthPage.art(_dream, HomeUi.tex_plain(str(dot[0])), Rect2(at - Vector2.ONE * side / 2.0, Vector2.ONE * side), "Dot")
	GrowthPage.art(_dream, load("res://assets/sprites/ui/growth/cloud.png"), Rect2(Vector2.ZERO, DREAM), "Cloud")
	var dish := GrowthPage.art(_dream, null, Rect2(DREAM / 2.0 - Vector2(23.0, 24.0), Vector2(46.0, 46.0)), "Dish")
	dish.pivot_offset = dish.size / 2.0
	_dream_item = -1
	_act = 0.0
	_act_step = ""
	_dream_next()


## As comidas do sonho: as que ele tem em casa ou, sem nenhuma, as mais conhecidas.
func _dream_foods() -> Array[String]:
	var foods: Array[String] = []
	for id: String in GameState.meal_items_owned():
		if id != "dog_food": foods.append(id)  # a ração é a própria tigela: sonho é com prato gostoso
	for id: String in ["puppy_mash", "vegetable_soup", "mashed_potato"]:
		if foods.size() < 3 and not foods.has(id): foods.append(id)
	return foods.slice(0, 4)


func _dream_next() -> void:
	var foods := _dream_foods()
	_dream_item = (_dream_item + 1) % foods.size()
	var dish := _dream.get_node("Dish") as TextureRect
	var next := MealUi.dish_texture(foods[_dream_item])
	if dish.texture == null or Motion.reduced:
		dish.texture = next
		return
	_anim.run(&"dream", 420, func(p: float) -> void:
		if not is_instance_valid(dish): return
		if p >= 0.4: dish.texture = next
		dish.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.4, 0.75, 1.0], [1.0, 0.0, 1.14, 1.0], p)), HomeAnim.LINEAR)


## Etiqueta curta embaixo da tigela: o que aconteceu ou quando vai ser.
func _build_state(host: Control, period: String, state: String, center: Vector2) -> void:
	var words := ""
	var back := Palette.WOOD_INK
	var ink := Palette.WOOD_CREAM
	match state:
		"done":
			words = "Comeu!"
			back = Color("3f9a2c")
			ink = Color.WHITE
		"stored":
			words = "Come às %dh" % GameState.meal_window(period).x
			back = Palette.HONEY
			ink = Palette.WOOD_INK
		"open":
			words = "Agora"
			back = Palette.HONEY
			ink = Palette.WOOD_INK
		"soon": words = "Só às %dh" % GameState.meal_window(period).x
		_: words = "Passou"
	var check := 20.0 if state == "done" else 0.0
	var width := HomeText.width_of(words, 16) + 22.0 + check
	var pill := HomeUi.patch(host, Rect2(center.x - width / 2.0, center.y - 13.0, width, 26.0), back, 13)
	pill.name = "SlotPill"
	pill.pivot_offset = pill.size / 2.0
	if check > 0.0:
		GrowthPage.art(pill, GrowthPage.CHECK, Rect2(4.0, 2.0, 22.0, 22.0), "SlotCheck")
	HomeUi.text(pill, words, Rect2(check + 2.0, 0.0, width - check - 4.0, 26.0), 16, ink, ink, 0, "SlotState")


## A patinha inteira vazia e, por cima, a metade dourada (dia) e a metade azul (noite), cada uma no seu recorte.
func _build_paw() -> void:
	_paw.name = "DayPaw"
	_paw.size = Vector2(PAW, PAW)
	_paw.pivot_offset = _paw.size / 2.0
	_paw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene.add_child(_paw)
	GrowthPage.art(_paw, load(DIR + "paw_empty.png"), Rect2(0, 0, PAW, PAW), "Empty")
	for i in 2:
		var half := Control.new()
		half.name = "Half_" + str(_order[i])
		half.clip_contents = true
		half.mouse_filter = Control.MOUSE_FILTER_IGNORE
		half.position = Vector2(PAW / 2.0 * i, 0.0)
		half.size = Vector2(PAW / 2.0, PAW)
		half.modulate.a = 0.0
		_paw.add_child(half)
		GrowthPage.art(half, load(DIR + ("paw_gold.png" if i == 0 else "paw_night.png")), Rect2(-PAW / 2.0 * i, 0.0, PAW, PAW), "Art")


## Pinta (ou apaga) uma metade da patinha.
func _fill(period: String, amount: float, animate: bool = true) -> void:
	if is_equal_approx(float(_halves.get(period, 0.0)), amount): return
	_halves[period] = amount
	var half := _paw.find_child("Half_" + period, false, false) as Control
	if half == null: return
	if not animate:
		half.modulate.a = amount
		return
	_anim.run([&"half", period], 420, func(p: float) -> void:
		half.modulate.a = lerpf(1.0 - amount, amount, minf(1.0, p * 1.6))
		if amount > 0.5: _paw.scale = Vector2.ONE * _paw_size() * float(HomeAnim.keys([0.0, 0.4, 1.0], [1.0, 1.18, 1.0], p)))
	if amount > 0.5: Haptics.success()


func _process(delta: float) -> void:
	_clock += delta
	if Motion.reduced: return
	for period: String in _order:
		var side := _scene.find_child("Slot_" + period, false, false)
		if side == null: continue
		var sky := side.get_node_or_null("Top/Sky") as Control
		if sky != null: sky.rotation = sin(_clock * 0.9 + _order.find(period)) * 0.07
	if is_instance_valid(_dream) and not _dream.is_queued_for_deletion():
		_play_hungry(delta)


## O teatrinho: sentado olhando para cá, vai com o focinho na tigela vazia (que escorrega e volta), senta e late.
func _play_hungry(delta: float) -> void:
	var before := _act
	_act = fmod(_act + delta, ACT_SECONDS)
	if int(_clock / DREAM_SECONDS) != int((_clock - delta) / DREAM_SECONDS): _dream_next()
	_dream.position = (_dream.get_meta("rest") as Vector2) + Vector2(0.0, sin(_clock * 1.7) * 2.6)
	var step := "sniff" if _act >= SNIFF.x and _act < SNIFF.y else "sit"
	if step != _act_step:
		_act_step = step
		_tiro.pose(step, &"se")
	if before < SNIFF.y + 0.75 and _act >= SNIFF.y + 0.75: _tiro.react("bark")
	var bowl := _dream.get_parent().get_node("Bowl") as Control
	var slide := 0.0
	var tilt := 0.0
	for nudge: float in [SNIFF.x + 0.62, SNIFF.x + 1.30]:
		var t := (_act - nudge) / 0.52
		if t > 0.0 and t < 1.0:
			slide += float(HomeAnim.keys([0.0, 0.28, 0.6, 1.0], [0.0, 5.0, 4.0, 0.0], t))
			tilt += sin(t * TAU * 1.5) * (1.0 - t) * 0.05
	var way := float(bowl.get_meta("way"))
	bowl.position = (bowl.get_meta("rest") as Vector2) + Vector2(slide * way, 0.0)
	bowl.rotation = tilt
	# Para cheirar, ele recua um passo: assim o focinho encosta na beirada em vez de sumir na frente dela.
	var back := smoothstep(SNIFF.x - 0.15, SNIFF.x + 0.35, _act) * (1.0 - smoothstep(SNIFF.y, SNIFF.y + 0.45, _act))
	_tiro.position = (_tiro.get_meta("rest") as Vector2) + Vector2((slide - 16.0 * back) * way, 0.0)


# --- Alto e folha ----------------------------------------------------------------------------------------------

func _build_header() -> void:
	for old: Node in _header.get_children():
		_header.remove_child(old)
		old.queue_free()
	_header.size = Vector2(size.x, 70.0)
	_header.visible = lesson == ""
	var close := GrowthPage.round_button(_header, "CloseButton", "close", Vector2(size.x - 28.0, 36.0))
	close.pressed.connect(func() -> void: FramePanel.close_current())
	var help := StepCardUi.help_button(func() -> void: teach("again"))
	help.name = "MealHelp"
	help.focus_mode = Control.FOCUS_NONE
	_header.add_child(help)
	help.size = Vector2(48, 48)
	help.position = Vector2(4.0, 12.0)


## A frase da folha: o que está acontecendo agora, sem números.
func phrase() -> String:
	var info := GameState.meal_info()
	var now := _now_period()
	var night := _order.find(now) == 1
	if MealUi.asking_period() != "": return "O Tiro está com fome!"
	if bool(info.paw): return "A patinha de hoje está pronta!"
	if MealUi.period_state(now) == "done" and not night: return "Meia patinha! A outra metade é de noite."
	if night and MealUi.period_state(str(_order[0])) == "closed": return "Hoje não deu. Amanhã tem outra patinha!"
	return "Comeu de dia e de noite? Ganhou uma patinha!"


func _build_sheet() -> void:
	for old: Node in _sheet.get_children():
		_sheet.remove_child(old)
		old.queue_free()
	_sheet.position = Vector2(0.0, _sheet_top())
	_sheet.size = Vector2(size.x, SHEET)
	_sheet.visible = _sheet_on
	GrowthPage.paper(_sheet, size.y - _sheet.position.y)
	var wide := minf(size.x - 24.0, 404.0)
	var left := (size.x - wide) / 2.0
	var title := HomeUi.text(_sheet, "", Rect2(left, 12.0, wide, 46.0), 20, Palette.WOOD_INK, Palette.WOOD_INK, 0, "DayPhrase")
	HomeText.fit(title, phrase(), wide - 8.0, [21, 20, 19, 18] as Array[int], 2)
	var stored := GameState.stored_meals()
	var action := Rect2(left, 64.0, wide, 84.0)
	if MealUi.asking_period() != "" and GameState.food_lesson_done():
		var give := GrowthPage.go_button(_sheet, Rect2(action.get_center() - Vector2(125.0, 31.0), Vector2(250.0, 62.0)), "Dar comida", true, 26)
		give.name = "GiveFood"
		give.pressed.connect(MealUi.give_food)
	elif not stored.is_empty():
		_build_stored(action, stored[0])
	elif not _storable().is_empty():
		_build_store(action)
	else:
		_build_wait(action)
	_build_paws(Rect2(left, 160.0, wide, 82.0))


## O que está na tigela coberta e o "Tirar".
func _build_stored(rect: Rect2, entry: Dictionary) -> void:
	var card := GrowthPage.box(_sheet, rect, "StoredCard")
	GrowthPage.art(card, MealUi.dish_texture(str(entry.item)), Rect2(12.0, 12.0, 58.0, 58.0), "StoredDish")
	var words := rect.size.x - 78.0 - 96.0
	var line := HomeUi.text(card, "", Rect2(78.0, 4.0, words, rect.size.y - 12.0), 16, Palette.WOOD_INK, Palette.WOOD_INK, 0, "StoredLabel")
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	HomeText.fit(line, "Guardado! Ele come sozinho " + MealUi.stored_when(entry) + ".", words, [17, 16, 15, 14] as Array[int], 3)
	var take := GrowthPage.go_button(card, Rect2(rect.size.x - 90.0, 19.0, 80.0, 40.0), "Tirar", false, 18)
	take.name = "CancelStored"
	take.pressed.connect(func() -> void:
		var error := GameState.cancel_stored_meal(str(entry.period))
		if error != "": Events.toast_requested.emit(error))


## Deixar pronto: toque num prato e ele vai para a tigela da outra metade.
func _build_store(rect: Rect2) -> void:
	var holder := Control.new()
	holder.name = "StoreCard"
	holder.position = rect.position
	holder.size = rect.size
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_child(holder)
	var goes := MealUi.target_phrase(GameState.meal_next_target())
	var title := HomeUi.text(holder, "", Rect2(0.0, -4.0, rect.size.x, 22.0), 16, Color(Palette.WOOD_INK, 0.86), Palette.WOOD_INK, 0, "StoreTitle")
	HomeText.fit(title, "Deixar pronto para %s? Toque num prato." % goes, rect.size.x, [16, 15, 14, 13] as Array[int], 1)
	var items := _storable()
	var side := 62.0
	var gap := 10.0
	var from := (rect.size.x - items.size() * side - (items.size() - 1) * gap) / 2.0
	for i in items.size():
		var id := items[i]
		var tile := GrowthPage.plain_tile(Vector2(side, side), false, false)
		tile.name = "StoreNow_" + id
		tile.position = Vector2(from + i * (side + gap), 22.0)
		holder.add_child(tile)
		GrowthPage.art(tile, MealUi.dish_texture(id), Rect2(7.0, 7.0, side - 14.0, side - 14.0), "Dish")
		tile.pressed.connect(func() -> void:
			var error := GameState.store_meal(id)
			if error != "": Events.toast_requested.emit(error)
			else: _pop_bowl(other(_now_period())))


func _pop_bowl(period: String) -> void:
	var side := _scene.find_child("Slot_" + period, false, false)
	var bowl := side.get_node_or_null("Floor/Bowl") as Control if side != null else null
	if bowl == null: return
	Haptics.success()
	_anim.run(&"bowl", 380, func(p: float) -> void:
		if is_instance_valid(bowl): bowl.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.4, 0.75, 1.0], [0.7, 1.16, 0.96, 1.0], p)))


## Nada para fazer agora: só diz quando a outra metade começa.
func _build_wait(rect: Rect2) -> void:
	var next := GameState.next_meal_in()
	if next.is_empty() or bool(next.open):
		return
	var card := GrowthPage.box(_sheet, rect, "DayDone")
	var sun := _order.find(str(next.period)) == 0
	GrowthPage.art(card, load(DIR + ("sun.png" if sun else "moon.png")), Rect2(16.0, 12.0, 56.0, 56.0), "NextSky")
	var hour := GameState.meal_window(str(next.period)).x
	var words := "Ele come de novo às %dh%s. Faltam %s." % [hour, ", amanhã cedo" if sun else "", MealUi.span_text(int(next.seconds))]
	var line := HomeUi.text(card, "", Rect2(86.0, 4.0, rect.size.x - 100.0, rect.size.y - 12.0), 17, Palette.WOOD_INK, Palette.WOOD_INK, 0, "DayDoneText")
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	HomeText.fit(line, words, rect.size.x - 100.0, [18, 17, 16, 15] as Array[int], 2)


## A fila das patinhas para crescer; tocar abre o Crescimento no pedido das patinhas.
func _build_paws(rect: Rect2) -> void:
	var paws := goal()
	if paws.is_empty(): return
	var row := GrowthPage.plain_tile(rect.size, false, false)
	row.name = "GrowthLink"
	row.position = rect.position
	_sheet.add_child(row)
	row.pressed.connect(func() -> void:
		if _trading: _set_trading(false)
		else: GrowthUi.open("days"))
	if _trading:
		_build_trade(row, rect.size)
		return
	var words := "Patinhas para virar %s" % paws.next if str(paws.next) != "" else "Patinhas para crescer"
	var title := HomeUi.text(row, "", Rect2(12.0, 6.0, rect.size.x - 76.0, 22.0), 16, Palette.WOOD_INK, Palette.WOOD_INK, 0, "PawGoal")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	HomeText.fit(title, words, rect.size.x - 80.0, [17, 16, 15, 14] as Array[int], 1)
	var amount := HomeUi.text(row, "%d/%d" % [paws.have, paws.need], Rect2(rect.size.x - 62.0, 6.0, 52.0, 22.0), 18, Palette.WOOD_INK, Palette.WOOD_INK, 0, "PawCount")
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var count := int(paws.need)
	var side := minf(42.0, (rect.size.x - 24.0) / count - 4.0)
	var room := rect.size.x - 24.0
	if lesson == "" and GameState.star_paw_error() == "":
		room -= 116.0
		var trade := GrowthPage.go_button(row, Rect2(rect.size.x - 116.0, 33.0, 106.0, 40.0), "        Trocar", false, 17)
		trade.name = "TradePaw"
		GrowthPage.art(trade, STAR, Rect2(9.0, 9.0, 21.0, 21.0), "Star")
		trade.pressed.connect(_set_trading.bind(true))
	side = minf(side, room / count - 4.0)
	var step := minf(side + 14.0, (room - side) / maxf(1.0, count - 1)) if room < rect.size.x - 24.0 else (room - side) / maxf(1.0, count - 1)
	var line := Control.new()
	line.name = "PawCard"
	line.position = Vector2(12.0, 32.0)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	for i in count:
		var won := i < int(paws.have)
		var paw := GrowthPage.art(line, load(DIR + ("paw_gold.png" if won else "paw_empty.png")), Rect2(i * step, 0.0, side, side), "Paw_%d" % i)
		paw.pivot_offset = paw.size / 2.0
		paw.set_meta("won", won)


func _set_trading(on: bool) -> void:
	_trading = on
	refresh()


## Perdeu um dia? As estrelas pagam a patinha. Diz o que acontece antes de gastar: nada do que elas abriram se fecha.
func _build_trade(row: Button, area: Vector2) -> void:
	row.name = "TradeCard"
	var price := GameState.star_paw_price()
	GrowthPage.art(row, STAR, Rect2(12.0, 8.0, 32.0, 32.0), "Star")
	HomeUi.text(row, str(price), Rect2(6.0, 40.0, 44.0, 24.0), 20, Palette.WOOD_INK, Palette.WOOD_INK, 0, "TradePrice")
	HomeUi.text(row, "=", Rect2(48.0, 22.0, 18.0, 30.0), 24, Palette.WOOD_INK, Palette.WOOD_INK, 0, "TradeEqual")
	GrowthPage.art(row, load(DIR + "paw_gold.png"), Rect2(68.0, 16.0, 46.0, 46.0), "TradeArt")
	var words := area.x - 124.0 - 104.0
	var line := HomeUi.text(row, "", Rect2(122.0, 4.0, words, area.y - 12.0), 15, Palette.WOOD_INK, Palette.WOOD_INK, 0, "TradeText")
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	HomeText.fit(line, "Você tem %d para trocar" % GameState.stars_to_trade(), words, [16, 15, 14, 13] as Array[int], 3)
	var go := GrowthPage.go_button(row, Rect2(area.x - 100.0, 18.0, 90.0, 42.0), "Trocar", true, 19)
	go.name = "ConfirmTrade"
	go.pressed.connect(func() -> void:
		var error := GameState.buy_star_paw()
		_set_trading(false)
		if error != "":
			Events.toast_requested.emit(error)
			return
		Haptics.success()
		var paws := goal()
		var paw := _sheet.find_child("Paw_%d" % (int(paws.get("have", 1)) - 1), true, false) as Control
		if paw != null:
			_anim.run(&"traded", 520, func(p: float) -> void:
				if is_instance_valid(paw): paw.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.45, 0.75, 1.0], [0.3, 1.5, 0.92, 1.0], p))))


# --- Entrada e aula --------------------------------------------------------------------------------------------

## Abre com a noite chegando até a metade e as peças pulando de leve.
func _arrive() -> void:
	if Motion.reduced: return
	var start := 1.0 if _order.find(_now_period()) == 0 else 0.0
	_anim.run(&"split", 700, func(p: float) -> void: _set_split(lerpf(start, 0.5, p)), HomeAnim.EASE_IN_OUT)
	_slide_sheet()


func _slide_sheet() -> void:
	var top := _sheet_top()
	_anim.run(&"sheet", 320, func(p: float) -> void: _sheet.position.y = top + 70.0 * (1.0 - p))


func teach(which: String) -> void:
	lesson = which
	_hide_all()
	_signature = ""
	refresh()
	_begin_lesson()


## O palco vazio da aula: só o lado de agora.
func _hide_all() -> void:
	var now := _now_period()
	_shown[now] = true
	_shown[other(now)] = false
	_paw_on = false
	_sheet_on = false
	_hours_on = false
	_zoom = 1.0
	for period: String in _order: _fill(period, 0.0, false)
	_set_split(1.0 if _order.find(now) == 0 else 0.0)


func _begin_lesson() -> void:
	talk.finished.connect(_lesson_done, CONNECT_ONE_SHOT)
	var now := _now_period()
	var texts: Dictionary = Database.week_story.day_lesson[now]
	var beats: Array = [
		{"text": str(texts.first_done if MealUi.period_state(now) == "done" else texts.first)},
		{"text": str(texts.other), "enter": _show_other, "hold": 1.2},
		{"text": str(texts.clock), "enter": _show_hours, "hold": 0.8},
		{"text": str(texts.paw), "enter": _show_paw, "hold": 1.6}]
	if lesson == "first":
		beats.append({"text": str(texts.gift), "enter": _give_paw, "hold": 0.9})
	beats.append({"text": str(texts.why), "enter": _show_sheet, "hold": 0.8})
	talk.start("lais", beats)


## A outra metade do céu entra devagar, com o astro e a tigela dela.
func _show_other() -> void:
	var now := _now_period()
	var next := other(now)
	var start := _split
	_anim.run(&"split", 900, func(p: float) -> void: _set_split(lerpf(start, 0.5, p)), HomeAnim.EASE_IN_OUT)
	_shown[next] = true
	_signature = ""
	refresh()
	var side := _scene.find_child("Slot_" + next, false, false) as Control
	var sky := side.get_node("Top/Sky") as Control
	var rest := sky.position.y
	side.modulate.a = 0.0
	_anim.run(&"other", 620, func(p: float) -> void:
		if not is_instance_valid(side): return
		side.modulate.a = p
		sky.position.y = rest + 90.0 * (1.0 - p), HomeAnim.EASE_OUT, 420.0)


## As horas aparecem embaixo do sol e da lua: é o relógio do celular.
func _show_hours() -> void:
	_hours_on = true
	_signature = ""
	refresh()
	for i in _order.size():
		var hours := _scene.find_child("Slot_" + str(_order[i]), false, false).get_node("Top/SlotHours") as Control
		hours.pivot_offset = hours.size / 2.0
		_anim.run([&"hours", i], 420, func(p: float) -> void:
			if is_instance_valid(hours): hours.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.5, 1.0], [0.2, 1.2, 1.0], p)), HomeAnim.EASE_OUT, 160.0 * i)


## A patinha aparece vazia e a metade de agora se pinta.
func _show_paw() -> void:
	_paw_on = true
	_paw.visible = true
	_anim.run(&"paw", 420, func(p: float) -> void: _paw.scale = Vector2.ONE * _paw_size() * float(HomeAnim.keys([0.0, 0.6, 1.0], [0.2, 1.12, 1.0], p)))
	var now := _now_period()
	if lesson == "first" or _won(now):
		_anim.run(&"later", 1, func(_p: float) -> void: pass, HomeAnim.LINEAR, 620.0, func() -> void: _fill(now, 1.0))
	elif _won(other(now)):
		_fill(other(now), 1.0)


## Só na história: a outra metade vem de presente.
func _give_paw() -> void:
	GameState.grant_lesson_paw(LessonGuide.fed_item())
	for period: String in _order: _fill(period, 1.0)


## A varanda sobe, dando lugar à folha com a fila das patinhas.
func _show_sheet() -> void:
	_anim.run(&"zoom", 520, func(p: float) -> void:
		_zoom = 1.0 - p
		_place_scene(), HomeAnim.EASE_IN_OUT)
	_sheet_on = true
	_signature = ""
	refresh()
	_slide_sheet()
	if lesson != "first" or Motion.reduced: return
	var paw := _sheet.find_child("Paw_0", true, false) as Control
	if paw == null: return
	_anim.run(&"first_paw", 520, func(p: float) -> void:
		if is_instance_valid(paw): paw.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.5, 1.0], [2.2, 0.9, 1.0], p)), HomeAnim.EASE_OUT, 300.0)


func _lesson_done() -> void:
	var finished := lesson
	lesson = ""
	for period: String in _order: _shown[period] = true
	_paw_on = true
	_sheet_on = true
	_hours_on = true
	_zoom = 0.0
	_signature = ""
	refresh()
	LessonGuide.day_lesson_done()
	if finished == "first":
		FramePanel.close_current()  # a história continua na tela do Tiro


## O boneco do Tiro já sentado, sem mostrar a troca de pose.
static func figure(phase: String) -> IsoFigure:
	var tiro := IsoFigure.new()
	tiro.setup(str(DogLook.figure(phase).body))
	tiro.pose("sit", &"se")
	for i in 2: tiro.advance(IsoFigure.POSE_SECONDS)
	return tiro
