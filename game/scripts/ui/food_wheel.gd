class_name FoodWheel
extends Control
## Roda de comidas da home (só apresentação): bandeja que gira com embalo e mola, tipos sobre a tábua das abas, "Dar" e
## arrasto até o Tiro. A lista vem da `Pantry`. Ocupa a tela toda; tudo é contado do centro da largura.
## Quem usa define `paws` e `head` (y na tela), chama `setup` (também para atualizar com ela aberta) e `open`.
## O Banho usa a mesma roda (`mode` "bath"): o banho simples e os xampus que a pessoa tem.
## Mora na casca, logo antes da folha: recebe o toque antes do topo e das abas, e depois do guia, das folhas e dos cartões.

signal given(item: String, from: Vector2)  ## `from` em coordenadas globais (de onde o prato saiu)
signal closed
signal opened
signal moved  ## o prato da frente mudou
signal bowled(item: String, from: Vector2)  ## toque ou soltura no comedouro (`bowl`); a roda não fecha sozinha

const BODY_CURVE := [0.22, 1.16, 0.4, 1.0]
const PLATE_W := 316.0
const PLATE_ONE_W := 220.0
const DISH := 112.0
const DISH_PIVOT := Vector2(56, 97)  ## o ponto do prato na bandeja, dentro do nó `Care_<comida>`
const STUDS := 16
const CREAM := Color("fff0cf")
const GOLD := Color("ffd45e")
const DARK := Color("2c0f02")
const GREEN_INK := Color("2f6a08")
const SUN := Color("f3a51f")

## Patas e cabeça do Tiro (y). Zero = contas padrão da home (patas em altura − 182).
var paws := 0.0
var head := 0.0
## Retângulo global do comedouro do quarto (vazio = sem comedouro).
var bowl := Rect2()
## Quanto o quarto sobe com a roda aberta (vale depois de `setup`/`open`).
var lift := 0.0
var is_open := false
var mode := "food"  ## "food" ou "bath" (ver `setup`)

var _foods: Array[Dictionary] = []
var _best := 0
var _anim := HomeAnim.new()
var _body: Control
var _types: Control
var _platsh: TextureRect
var _tray: TextureRect
var _studs: Array[TextureRect] = []
var _glow: TextureRect
var _dishes: Control
var _cards: Array[Control] = []  ## um por comida, na ordem da lista
var _order: Array[int] = []
var _plate: Control
var _plate_bg: TextureRect
var _plate_in: Control
var _fav: TextureRect
var _sun: TextureRect
var _new: Panel
var _name: Label
var _qty: Panel
var _qty_text: Label
var _give: TextureRect
var _give_text: Label
var _empty_go: Button
var _help: Button  ## sem comida: a ração da vovó, quando ela pode trazer
var _x: Control
var _tab_off: Texture2D  ## guardadas: sem isto a imagem é descarregada e recarregada a cada troca de tipo
var _tab_on: Texture2D
var _suns: Dictionary = {}
var _signature := ""
var _ghost: Control
var _ghost_pics: Array[TextureRect] = []
var _chips: Array[Dictionary] = []

var _cx := 180.0
var _pos := 0.0
var _vel := 0.0
var _to := 0.0
var _front := -1
var _front_key := ""
var _cy := 548.0
var _top := 634.0
var _bar := 104.0
var _blend := 1.0
var _blend_from: Dictionary = {}
var _ready_fx := false
var _glow_t := 0.0
var _open_id := 0
var _warming := false

var _drag := {}
var _press := ""


func _init() -> void:
	name = "FoodMenu"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_as_relative = false
	z_index = 7  # acima da tábua das abas (5) e abaixo do HUD (8) e das folhas
	visible = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	resized.connect(_seat)
	visibility_changed.connect(func() -> void:
		if is_open and not is_visible_in_tree(): close(true))
	_seat()


# --- Montagem -------------------------------------------------------------------------------------

func _node(host: Control, rect: Rect2 = Rect2(), node_name: String = "") -> Control:
	var result := Control.new()
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.position = rect.position
	result.size = rect.size
	if node_name != "":
		result.name = node_name
	host.add_child(result)
	return result


func _pic(host: Control, path: String, rect: Rect2, node_name: String = "") -> TextureRect:
	var result := TextureRect.new()
	if path != "":
		result.texture = load(path) as Texture2D
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.position = rect.position
	result.size = rect.size
	if node_name != "":
		result.name = node_name
	host.add_child(result)
	return result


func _art(host: Control, file: String, rect: Rect2, pad: float = 0.0) -> TextureRect:
	return _pic(host, HomeUi.DIR + "home_" + file + ".png", rect.grow(pad))


func _build() -> void:
	_tab_off = load("res://assets/sprites/ui/recipe_book/rb_tab.png") as Texture2D
	_tab_on = load("res://assets/sprites/ui/recipe_book/rb_tab_on.png") as Texture2D
	for period: String in Database.meals.get("periods", {}):
		_suns[period] = load(UiKit.CTL_DIR + MealUi.period_icon(period) + ".svg") as Texture2D
	add_child(_anim)
	_body = _node(self, Rect2(), "WheelBody")
	_platsh = _art(_body, "nova_roda_sombra_bandeja", Rect2(0, 0, 360, 70))
	_tray = _pic(_body, HomeUi.DIR + "home_nova_roda_bandeja.png", Rect2(0, 0, 344, 178), "FoodTray")
	_tray.stretch_mode = TextureRect.STRETCH_SCALE  # a bandeja é mais larga que o desenho, como no protótipo
	for i in STUDS:
		_studs.append(_art(_body, "nova_roda_pino", Rect2(0, 0, 7, 7), 3))
	_glow = _art(_body, "nova_roda_brilho", Rect2(0, 0, 136, 56))
	_dishes = _node(_body, Rect2(), "FoodDishes")

	_plate = _node(_body, Rect2(0, 0, PLATE_W, 50), "FoodPlate")
	_plate_bg = _art(_plate, "nova_roda_placa", Rect2(0, 0, PLATE_W, 50), 12)
	_plate_in = _node(_plate, Rect2(0, 0, PLATE_W, 50))
	_plate_in.pivot_offset = Vector2(120, 25)
	_fav = _pic(_plate_in, HomeUi.DIR + "taste_favorite.png", Rect2(0, 10.5, 26, 26))
	_sun = UiKit.ctl("sun", 26, SUN)
	_sun.size = Vector2(26, 26)
	_plate_in.add_child(_sun)
	_new = HomeUi.patch(_plate_in, Rect2(0, 12.5, 49, 22), Color("ffc02e"), 11)
	_new.name = "NewTaste"
	var new_text := HomeUi.text(_new, "Nova!", Rect2(0, 0, 49, 22), 13)
	new_text.name = "NewText"
	_name = HomeUi.text(_plate_in, "", Rect2(0, 0, 160, 20), 16, Palette.WOOD_INK, Palette.WOOD_INK, 0, "FoodName")
	_qty = HomeUi.patch(_plate_in, Rect2(0, 12.5, 30, 22), Color("f0d7a8"), 11)
	_qty_text = HomeUi.text(_qty, "", Rect2(0, 0, 30, 22), 14, Palette.WOOD_INK, Palette.WOOD_INK, 0, "FoodCount")
	_give = _pic(_plate, HomeUi.DIR + "mission_claim.png", Rect2(236, 7, 72, 38), "FoodGive")
	_give_text = HomeUi.text(_give, "Dar", Rect2(0, 0, 72, 34), 18, Color.WHITE, GREEN_INK, 4)
	_empty_go = ShopV2.yellow(_plate, "FoodEmptyGo", "Ir cozinhar", Rect2(188, 3, 120, 44), func() -> void:
		close()
		Events.world_requested.emit("house", "place:stove"))
	_help = ShopV2.yellow(_plate, "FoodHelpButton", "Pedir à vovó", Rect2(188, 3, 120, 44), func() -> void:
		var error := GameState.emergency_food()
		Events.toast_requested.emit(error if error != "" else "A vovó trouxe %d rações!" % int(Database.progression.settings.emergency_food_amount)))

	_x = _node(_body, Rect2(0, 0, 46, 46), "FoodClose")
	_pic(_x, "res://assets/sprites/ui/leash/hud/close.png", Rect2(5, 5, 36, 36))

	_types = _node(self, Rect2(), "FoodTypes")
	_ghost = _node(self, Rect2(0, 0, 104, 88), "FoodGhost")
	for i in 2:
		_ghost_pics.append(_pic(_ghost, "", Rect2(0, 8.0 if i == 0 else 0.0, 104, 88)))
	_ghost_pics[0].self_modulate = Color(0.27, 0.11, 0.02, 0.28)
	_ghost.visible = false
	_body.position.y = 300.0
	_body.modulate.a = 0.0
	_body.visible = false


## Monta a lista. Com a roda aberta, atualiza sem recomeçar: o prato da frente continua (ou o vizinho ocupa o lugar).
func setup(foods: Array[Dictionary], best: int, new_mode: String = "food") -> void:
	var signature := new_mode + ";"
	for food: Dictionary in foods:
		signature += "%s:%s:%d:%s;" % [food.key, food.item, food.count, food.mark]
	if is_open and signature == _signature:
		return
	_signature = signature
	mode = new_mode
	_give_text.text = "Lavar" if mode == "bath" else "Dar"
	var keep_key := _front_key
	var keep_index := _front
	var offset := _pos - roundf(_pos)
	_blend_from = {}
	if is_open:
		for i in _cards.size():
			if _cards[i].visible:
				_blend_from[str(_foods[i].key)] = [_cards[i].position, _cards[i].scale]
		_cancel_drag()
	var old: Dictionary = {}
	for i in _cards.size():
		old[str(_foods[i].key)] = _cards[i]
	_foods = foods
	_best = clampi(best, 0, maxi(0, foods.size() - 1))
	_cards = []
	_order = []
	for food: Dictionary in _foods:
		var card: Control = old.get(str(food.key))
		if card == null:
			card = _new_card()
		else:
			old.erase(str(food.key))
		_dress_card(card, food)
		_cards.append(card)
	for key: String in old:
		var gone: Control = old[key]
		_anim.stop(gone.get_meta("pic"))
		_dishes.remove_child(gone)
		gone.queue_free()
	_build_types()
	_front = -1
	_front_key = ""
	if not is_open:
		_pos = _best
		_to = _best
		_seat()
		return
	var index := -1
	for i in _foods.size():
		if str(_foods[i].key) == keep_key:
			index = i
	if index >= 0:
		_pos = index + offset
		_to = index
	else:
		_to = clampi(keep_index, 0, maxi(0, _foods.size() - 1))
		_pos = _to
	_front_key = keep_key if index >= 0 else ""
	_move_types(true)
	if Motion.reduced:
		_blend = 1.0
		_blend_from = {}
	else:
		_blend = 0.0
		_anim.run(&"blend", 260, func(p: float) -> void:
			_blend = p
			_place(), HomeAnim.EASE_OUT)
	_seat()


func _new_card() -> Control:
	var card := _node(_dishes, Rect2(0, 0, DISH, DISH))
	card.pivot_offset = DISH_PIVOT
	_art(card, "nova_roda_sombra_prato", Rect2(DISH_PIVOT + Vector2(-48, -7), Vector2(96, 27)))
	var picture := _pic(card, "", Rect2(0, 0, DISH, DISH))
	card.set_meta("pic", picture)
	return card


func _dress_card(card: Control, food: Dictionary) -> void:
	card.name = "Care_" + str(food.item)
	card.set_meta("item", str(food.item))
	var picture: TextureRect = card.get_meta("pic")
	var texture: Texture2D = food.icon
	var box := Vector2(DISH, DISH)
	if texture != null:
		picture.texture_filter = UiKit.filter_for(texture)
		if UiKit.is_pixel(texture):
			box = texture.get_size() * maxf(1.0, floorf(DISH / maxf(texture.get_width(), 1.0)))  # pixel: escala inteira
		else:
			box = Vector2(DISH, DISH * texture.get_height() / maxf(texture.get_width(), 1.0))
			if mode == "bath": box *= minf(1.0, DISH / box.y)  # frasco é alto: cabe no lugar do prato
	picture.texture = texture
	picture.size = box
	picture.position = Vector2((DISH - box.x) / 2.0, DISH - box.y)
	picture.pivot_offset = Vector2(box.x / 2.0, box.y * 0.9)
	picture.set_meta("rest", picture.position.y)


func _build_types() -> void:
	var kinds: Array[String] = []
	if _many():
		for food: Dictionary in _foods:
			if not kinds.has(str(food.type)):
				kinds.append(str(food.type))
	var current: Array[String] = []
	for chip: Dictionary in _chips:
		current.append(str(chip.t))
	if current == kinds:
		return
	for chip: Dictionary in _chips:
		var root: Control = chip.root
		for key: Variant in [root.get_instance_id(), [root.get_instance_id(), ^"position:y"], [root.get_instance_id(), ^"modulate:a"], [(chip.icon as Object).get_instance_id(), ^"scale"]]:
			_anim.stop(key)  # animação de um tipo que sai não pode continuar depois dele
		_types.remove_child(root)
		root.queue_free()
	_chips.clear()
	for i in kinds.size():
		var kind := kinds[i]
		var root := _node(_types, Rect2(i * 56, 112, 56, 90), "Type_" + kind)
		root.pivot_offset = Vector2(28, 45)
		root.modulate.a = 0.0
		var back := _pic(root, "", Rect2(2, 1, 52, 52))
		back.texture = _tab_off
		var icon_path := HomeUi.DIR + "food_dog_food.png" if kind == "outros" else "res://assets/sprites/ui/recipe_book/rb_bowl_%s.png" % kind
		var icon := _pic(root, icon_path, Rect2(9, 12, 38, 31))
		icon.pivot_offset = Vector2(19, 15.5)
		var label := HomeUi.text(root, str(Pantry.TYPE_NAMES[kind]), Rect2(-6, 53, 68, 19), 13, CREAM, DARK, 4)
		_chips.append({"t": kind, "root": root, "back": back, "icon": icon, "label": label, "on": false})


# --- API ------------------------------------------------------------------------------------------

func front_item() -> String:
	return str(_foods[_front].item) if _front >= 0 and _front < _foods.size() else ""


## Os nós `Care_<comida>`, na ordem da lista.
func all_cards() -> Array[Control]:
	return _cards.duplicate()


## Gira até o prato que tem `item`. Devolve o nó `Care_<...>` dele (ou null).
func reveal(item: String) -> Control:
	for i in _foods.size():
		if item == str(_foods[i].item) or item in (_foods[i].items as Array):
			spin_to(i)
			return _cards[i]
	return null


func spin_to(index: int) -> void:
	var n := _foods.size()
	if index < 0 or index >= n:
		return
	_to = float(index) if _pair() else roundf(_pos) + _near(index - posmod(roundi(_pos), n), n)
	if Motion.reduced or not is_open:
		_pos = _to
		_vel = 0.0
		_place()


func open() -> void:
	if is_open:
		return
	is_open = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ready_fx = false
	_open_id += 1
	_drag.clear()
	_release()
	var n := _foods.size()
	_to = _best
	_pos = _to - (1.7 if n > 2 and not Motion.reduced else 0.0)
	_vel = 0.0
	_front = -1
	_front_key = ""
	_blend = 1.0
	_blend_from = {}
	_anim.stop(&"hide")
	visible = true
	_body.visible = true
	_seat()
	for i in n:
		var card := _cards[i]
		var picture: TextureRect = card.get_meta("pic")
		picture.visible = true
		_fade_card(card, 1.0)
		var rest: float = picture.get_meta("rest")
		var d := absf(_near(i - _to, n))
		if d < 4.0:
			_anim.run(picture, 340, func(p: float) -> void:
				picture.position.y = rest + float(HomeAnim.keys([0.0, 0.7, 1.0], [40.0, -6.0, 0.0], p))
				picture.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.7, 1.0], [0.0, 1.1, 1.0], p)), HomeAnim.EASE_OUT, 120 + d * 50)
		else:
			_anim.stop(picture)
			picture.position.y = rest
			picture.scale = Vector2.ONE
	_anim.to(_body, ^"position:y", 0.0, 420, BODY_CURVE)
	_anim.to(_body, ^"modulate:a", 1.0, 80)
	_move_types(true)
	opened.emit()
	var id := _open_id
	if Motion.reduced:
		_ready_fx = true
		return
	get_tree().create_timer(0.38).timeout.connect(func() -> void:
		if is_open and id == _open_id:
			_ready_fx = true)


## `now` = sem animação (a tela do Tiro saiu de vista).
func close(now: bool = false) -> void:
	if not is_open:
		return
	is_open = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ready_fx = false
	_cancel_drag()
	_release()
	if now or Motion.reduced:
		for prop: NodePath in [^"position:y", ^"modulate:a"]:
			_anim.stop([_body.get_instance_id(), prop])
		_body.position.y = 300.0
		_body.modulate.a = 0.0
		_body.visible = false
	else:
		_anim.to(_body, ^"position:y", 300.0, 420, BODY_CURVE)
		var from := _body.modulate.a
		_anim.run(&"fade", 120, func(p: float) -> void:
			_body.modulate.a = from * (1.0 - p)
			_body.visible = p < 1.0 or is_open, HomeAnim.EASE, 200)
	_move_types(false, now)
	closed.emit()
	if is_open:
		return
	if now or Motion.reduced:
		visible = false
	else:  # só some depois da saída (quem olha `visible` vê a roda até o fim)
		_anim.run(&"hide", 1, func(_p: float) -> void: pass, HomeAnim.LINEAR, 600, func() -> void:
			if not is_open: visible = false)


## Desenha tudo uma vez, quase invisível, para o primeiro abrir não engasgar (abaixo de 0,7% o motor nem desenha).
func warm() -> void:
	if is_open or _warming or not is_inside_tree():
		return
	_warming = true
	visible = true
	_body.visible = true
	_body.position.y = 0.0
	_body.modulate.a = 0.01
	for chip: Dictionary in _chips:
		(chip.root as Control).modulate.a = 0.01
		(chip.root as Control).position.y = 12.0
	for i in _foods.size():
		if is_open: break
		_front = i
		_show_plate()
		await get_tree().process_frame
	_warming = false
	if is_open:
		return
	_front = -1
	_front_key = ""
	for chip: Dictionary in _chips:
		(chip.root as Control).modulate.a = 0.0
		(chip.root as Control).position.y = 112.0
	_body.position.y = 300.0
	_body.modulate.a = 0.0
	_body.visible = false
	visible = false


# --- Contas ---------------------------------------------------------------------------------------

func _many() -> bool:
	return _foods.size() > 5


## A primeira comida da vida dele: um prato só e sem botão, para aprender a levar até a boca.
func _solo() -> bool:
	return mode == "food" and _foods.size() == 1 and GameState.progress.stat("feed") == 0


## No banho, só duas coisas: lado a lado, sem dar a volta (em volta, a outra ficaria escondida atrás).
func _pair() -> bool:
	return mode == "bath" and _foods.size() == 2


func _near(d: float, n: int) -> float:
	return d if _pair() else d - n * roundf(d / n)


func _within(p: float, slack: float = 0.0) -> float:
	return clampf(p, -slack, _foods.size() - 1.0 + slack) if _pair() else p


func _gap() -> float:
	if _pair():
		return 1.15
	return TAU / mini(7, maxi(2, _foods.size()))


## Posição, escala, profundidade e opacidade do prato i.
func _spot(i: int) -> Dictionary:
	var n := _foods.size()
	if n == 1:
		return {"x": _cx, "y": _cy + 22.0, "s": 1.14, "z": 1.0, "o": 1.0}
	var d := _near(i - _pos, n)
	var t := d * _gap()
	var c := cos(t)
	var few := 0.62 if n <= 5 else 0.42
	return {
		"x": _cx + 126.0 * sin(t), "y": _cy + 50.0 * c,
		"s": few + (1.0 - few) * pow((1.0 + c) * 0.5, 2.5), "z": c,
		"o": clampf((3.55 - absf(d)) / 0.45, 0.0, 1.0) if n > 7 else 1.0,
	}


func _seat() -> void:
	if _body == null or size.x <= 0.0:
		return
	var h := size.y
	_cx = roundf(size.x / 2.0)
	_bar = size.x * 311.0 / 1080.0  # a barra de abas do jogo: os tipos ficam no lugar dela
	_top = h - _bar - 42.0 if _many() else h - 62.0
	_cy = _top - 86.0
	var feet := paws if paws > 0.0 else h - 182.0
	lift = maxf(0.0, feet - _cy + 29.0)
	_body.size = size
	_dishes.size = size
	_tray.position = Vector2(_cx - 172.0, _cy - 82.0)
	_platsh.position = Vector2(_cx - 180.0, _cy + 50.0)
	_glow.position = Vector2(_cx - 68.0, _cy + (-2.0 if _foods.size() == 1 else 26.0))
	_x.position = Vector2(_cx + 130.0, _cy - 128.0)
	var solo := _solo()
	var width := PLATE_ONE_W if solo else PLATE_W
	_plate.size = Vector2(width, 50)
	_plate.position = Vector2(_cx - width / 2.0, _top)
	_plate_bg.texture = HomeUi.tex("nova_roda_placa_um" if solo else "nova_roda_placa")
	_plate_bg.size = Vector2(width + 24.0, 74.0)
	_types.position = Vector2(roundf(_cx - _chips.size() * 28.0), h - _bar)
	_types.size = Vector2(_chips.size() * 56.0, _bar)
	_place()


func _place() -> void:
	var n := _foods.size()
	var zs: Array = []
	for i in n:
		var p := _spot(i)
		var card := _cards[i]
		card.visible = p.o > 0.0
		zs.append([roundi(p.z * 50.0), i])
		if not card.visible:
			continue
		var at := Vector2(p.x, p.y) - DISH_PIVOT
		var s := Vector2.ONE * float(p.s)
		if _blend < 1.0:
			var from: Array = _blend_from.get(str(_foods[i].key), [])
			if not from.is_empty():
				at = (from[0] as Vector2).lerp(at, _blend)
				s = (from[1] as Vector2).lerp(s, _blend)
		card.position = at
		card.scale = s
		card.modulate.a = p.o
	zs.sort()
	var order: Array[int] = []
	for z: Array in zs:
		order.append(z[1])
	if order != _order:
		_order = order
		for k in order.size():
			_dishes.move_child(_cards[order[k]], k)
	var turn := _gap() * _pos
	for j in STUDS:
		var t := j * PI / 8.0 - turn
		var c := cos(t)
		var stud := _studs[j]
		stud.visible = c >= -0.12
		if stud.visible:
			stud.position = Vector2(_cx + 165.0 * sin(t), _cy + 79.0 * c + 7.0) - Vector2(6.5, 6.5)
	var front := posmod(roundi(_within(_pos)), n) if n > 0 else -1
	if front != _front or n == 0:
		_front = front
		_show_plate()


func _show_plate() -> void:
	var n := _foods.size()
	var food: Dictionary = _foods[_front] if _front >= 0 and _front < n else {}
	var width := _plate.size.x
	var button := n > 0 and not _solo()
	_give.visible = button
	var help := n == 0 and _grandma_ready()
	_help.visible = help
	_empty_go.visible = n == 0 and not help
	_fav.visible = false
	_sun.visible = false
	_new.visible = false
	_qty.visible = false
	if food.is_empty():
		var empty := HomeText.fit(_name, "Sem comida por enquanto", 164.0, [16, 15, 14], 2)
		_label_at(12.0, 168.0, empty)
		for chip: Dictionary in _chips:
			_chip_state(chip, false)
		return
	var mark: String = food.get("mark", "")
	var icon: Control = null
	match mark:
		"fav": icon = _fav
		"new": icon = _new
		"meal":
			icon = _sun
			_sun.texture = _suns.get(GameState.meal_period_now(), _sun.texture)
	if icon:
		icon.visible = true
	_qty.visible = int(food.count) >= 2
	var qty_w := 0.0
	if _qty.visible:
		_qty_text.text = "×%d" % int(food.count)
		qty_w = ceilf(HomeText.width_of(_qty_text.text, 14)) + 16.0
		_qty.size.x = qty_w
		_qty_text.size.x = qty_w
	var area := 210.0 if button else width - 20.0
	var mark_w := icon.size.x if icon else 0.0
	var used := (mark_w + 7.0 if mark_w > 0.0 else 0.0) + (qty_w + 7.0 if _qty.visible else 0.0)
	var plan := HomeText.fit(_name, str(food.name), area - used, [16, 15, 14], 2)
	var w := minf(ceilf(float(plan.width)) + 1.0, area - used)
	var x := (15.0 if button else 10.0) + (area - used - w) * 0.5
	if icon:
		icon.position.x = x
		x += mark_w + 7.0
	_label_at(x, w, plan)
	_qty.position.x = x + w + 7.0
	for chip: Dictionary in _chips:
		_chip_state(chip, str(chip.t) == str(food.type))
	var key := str(food.key)
	if key == _front_key:
		return
	var first := _front_key == ""
	_front_key = key
	if _warming:
		return
	moved.emit()
	if first or not is_open or not (_ready_fx or not _drag.is_empty()):
		return
	Haptics.tap()
	_anim.run(&"plate", 150, func(p: float) -> void:
		_plate_in.position.y = 6.0 * (1.0 - p)
		_plate_in.modulate.a = lerpf(0.2, 1.0, p))
	var picture: TextureRect = _cards[_front].get_meta("pic")
	_anim.run(picture, 240, func(p: float) -> void:
		picture.scale = HomeAnim.keys([0.0, 0.35, 0.7, 1.0], [Vector2.ONE, Vector2(1.07, 0.95), Vector2(0.98, 1.04), Vector2.ONE], p))


func _label_at(x: float, width: float, plan: Dictionary) -> void:
	var height := ceilf(HomeText.height_of(int(plan.lines), int(plan.px)))
	_name.position = Vector2(x, roundf(23.5 - height / 2.0))
	_name.size = Vector2(width, height)


func _chip_state(chip: Dictionary, on: bool) -> void:
	if chip.on == on:
		return
	chip.on = on
	var back: TextureRect = chip.back
	back.texture = _tab_on if on else _tab_off
	back.position = Vector2(-3, -4) if on else Vector2(2, 1)
	back.size = Vector2.ONE * (62.0 if on else 52.0)
	(chip.label as Label).theme = HomeUi.theme(13, GOLD if on else CREAM, DARK, 4)
	_anim.to(chip.icon, ^"scale", Vector2.ONE * (1.14 if on else 1.0), 200, [0.3, 1.6, 0.5, 1.0])


func _move_types(up: bool, now: bool = false) -> void:
	for i in _chips.size():
		var root: Control = _chips[i].root
		if now:
			for prop: NodePath in [^"position:y", ^"modulate:a"]:
				_anim.stop([root.get_instance_id(), prop])
			root.position.y = 12.0 if up else 112.0 + _bar
			root.modulate.a = 1.0 if up else 0.0
			continue
		_anim.to(root, ^"position:y", 12.0 if up else 112.0 + _bar, 360, [0.3, 1.25, 0.5, 1.0], i * 30)
		_anim.to(root, ^"modulate:a", 1.0 if up else 0.0, 200, HomeAnim.EASE, i * 30)


## A vovó já é conhecida e pode trazer ração agora (a ajuda de quem ficou sem nada).
func _grandma_ready() -> bool:
	return (GameState.progress.seen.has("npc_intro:bloblo") or GameState.progress.claimed_quests.has("bloblo_meet")) \
			and GameState.progress.cooldown_left("emergency_food", GameState.now()) <= 0.0


func _process(delta: float) -> void:
	if not is_open:
		return
	# Um aviso tocado pode abrir uma tela por baixo da roda (caderninho, Livro, Hoje): ela sai da frente.
	if FramePanel.current() != null or MarketStall.current() != null or NotebookScreen.current() != null or RecipeBookPanel.current() != null or PurchaseCard.current() != null or BuyBalloon.current() != null or PlayBox.current() != null or WalkBox.current() != null or BagPage.overlay() != null:
		close()
		return
	if Motion.reduced:
		_glow.modulate.a = 0.7
	else:
		_glow_t = fmod(_glow_t + delta, 1.6)
		_glow.modulate.a = HomeAnim.keys([0.0, 0.5, 1.0], [0.25, 1.0, 0.25], _glow_t / 1.6, HomeAnim.EASE_IN_OUT)
	if _drag.get("hold", false) or _foods.is_empty():
		return
	if absf(_to - _pos) < 0.0008 and absf(_vel) < 0.004:
		if _pos != _to:
			_pos = _to
			_place()
		return
	if Motion.reduced:
		_pos = _to
		_vel = 0.0
	else:
		var h := minf(delta, 0.06) / 4.0
		for i in 4:
			_vel += (120.0 * (_to - _pos) - 19.0 * _vel) * h
			_pos += _vel * h
	_place()


# --- Toque ----------------------------------------------------------------------------------------

func _pick(p: Vector2) -> int:
	var best := -1
	var z := -9.0
	for i in _foods.size():
		var q := _spot(i)
		if q.o < 0.5 or q.z < z:
			continue
		var dx: float = (p.x - q.x) / (60.0 * q.s)
		var dy: float = (p.y - (q.y - 30.0 * q.s)) / (54.0 * q.s)
		if dx * dx + dy * dy < 1.0:
			best = i
			z = q.z
	return best


func _fade_card(card: Control, alpha: float) -> void:
	for child: Node in card.get_children():
		(child as CanvasItem).self_modulate.a = alpha


func _cancel_drag() -> void:
	_drag.clear()
	_anim.stop(&"ghost")
	if _ghost:
		_ghost.visible = false
	for card: Control in _cards:
		_fade_card(card, 1.0)


func _serve(from: Vector2) -> void:
	var item := front_item()
	if item == "":
		return
	var at := get_global_transform() * from
	close()
	given.emit(item, at)


func _give_rect() -> Rect2:
	var rect := Rect2(_plate.position + _give.position, _give.size)
	return rect.grow_individual(0, maxf(0.0, 44.0 - rect.size.y) / 2.0, 0, maxf(0.0, 44.0 - rect.size.y) / 2.0)


func _input(event: InputEvent) -> void:
	if is_open and is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


## O botão voltar do aparelho fecha a roda.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_open:
		close()


## "Ir cozinhar" e "Pedir à vovó" são botões de verdade, filhos da roda: recebem o toque antes dela.
func _gui_input(event: InputEvent) -> void:
	if not is_open or not (event is InputEventMouse):
		return
	accept_event()
	var p := (event as InputEventMouse).position
	var touch := event.device == InputEvent.DEVICE_ID_EMULATION
	var button := event as InputEventMouseButton
	if button:
		if button.button_index != MOUSE_BUTTON_LEFT:
			return
		if button.pressed: _down(p)
		else: _up(p, touch)
	elif not _drag.is_empty():
		_move(p, touch)


## "Dar" e X afundam um pouco sob o dedo.
func _hold(what: String) -> void:
	_press = what
	var target: Control = _give if what == "give" else _x
	target.pivot_offset = target.size / 2.0
	_anim.to(target, ^"scale", Vector2.ONE * 0.92, 80)


func _on_bowl(p: Vector2, slack: float) -> bool:
	return bowl.has_area() and bowl.grow(slack).has_point(get_global_transform() * p)


func _release() -> void:
	if _press != "" and _press != "bowl":
		_anim.to(_give if _press == "give" else _x, ^"scale", Vector2.ONE, 180, [0.3, 1.6, 0.5, 1.0])
	_press = ""


func _down(p: Vector2) -> void:
	_release()
	if Rect2(_x.position, _x.size).has_point(p):
		_hold("x")
		return
	# O comedouro do quarto vale antes de qualquer outra coisa (inclusive de "tocar fora fecha").
	if _on_bowl(p, 8.0) and front_item() != "":
		_press = "bowl"
		return
	if _give.visible and _give_rect().has_point(p):
		_hold("give")
		return
	if Rect2(_plate.position, _plate.size).has_point(p):
		return
	if p.y >= _cy - 112.0 and p.y < _top:
		if _foods.is_empty():
			return
		_drag = {"s": p, "p": p, "from": _pos, "hit": _pick(p), "mode": "", "lt": Time.get_ticks_msec(), "v": 0.0, "hold": true}
		_vel = 0.0
		return
	for chip: Dictionary in _chips:
		var root: Control = chip.root
		if Rect2(_types.position + root.position, Vector2(56, 90)).has_point(p):
			_tap_type(chip)
			return
	if p.y < size.y - _bar or _chips.is_empty():
		close()


func _tap_type(chip: Dictionary) -> void:
	var n := _foods.size()
	var root: Control = chip.root
	_anim.run(root.get_instance_id(), 200, func(k: float) -> void: root.scale = Vector2.ONE * lerpf(0.9, 1.0, k))
	var own: Array[int] = []
	for i in n:
		if str(_foods[i].type) == str(chip.t):
			own.append(i)
	if own.is_empty():
		return
	var at := posmod(roundi(_to), n)
	var next := own[0]
	if str(_foods[at].type) == str(chip.t):
		next = own[(own.find(at) + 1) % own.size()]
	_to = roundf(_to) + _near(next - at, n)


func _move(p: Vector2, touch: bool) -> void:
	var d: Vector2 = p - _drag.s
	if _drag.mode == "" and d.length() > 8.0:
		var lifting: bool = _drag.hit == _front and d.y < 0.0 and -d.y > absf(d.x) * 0.8
		_drag.mode = "lift" if lifting else "spin"
		if lifting:
			_anim.stop(&"ghost")
			var texture: Texture2D = _foods[_front].icon
			for picture: TextureRect in _ghost_pics:
				picture.texture = texture
				picture.texture_filter = UiKit.filter_for(texture)
			_ghost.modulate.a = 1.0
			_ghost.visible = true
			_fade_card(_cards[_front], 0.18)
	var n := _foods.size()
	var px := minf(113.0, 126.0 * _gap())
	if _drag.mode == "spin" and n > 1:
		var now := Time.get_ticks_msec()
		var ms: float = now - _drag.lt
		# dois eventos no mesmo quadro não contam para a velocidade
		if ms >= 4.0:
			_drag.v = _drag.v * 0.6 + (-(p.x - _drag.p.x) / px / ms * 1000.0) * 0.4
			_drag.p = p
			_drag.lt = now
		_pos = _within(_drag.from - d.x / px, 0.3)
		_place()
	if _drag.mode == "lift":
		_ghost.position = p - Vector2(52, 48 + (30.0 if touch else 0.0))


func _up(p: Vector2, touch: bool) -> void:
	var press := _press
	_release()
	if press == "x" and Rect2(_x.position, _x.size).has_point(p):
		close()
		return
	if press == "bowl":
		if _on_bowl(p, 8.0) and front_item() != "":
			var plate := _spot(_front)
			bowled.emit(front_item(), get_global_transform() * Vector2(plate.x, plate.y - 30.0 * plate.s))
		return
	if press == "give" and _give_rect().has_point(p):
		_serve(Vector2(_cx, _cy + 16.0))
		return
	if _drag.is_empty():
		return
	var g := _drag
	_drag = {}
	var n := _foods.size()
	if g.mode == "":
		_to = _within(roundf(_pos))
		if g.hit >= 0:
			if g.hit != _front:
				_to = float(g.hit) if _pair() else roundf(_pos) + _near(g.hit - _front, n)
			else:
				_serve(Vector2(_cx, _cy + 16.0))
		return
	if g.mode == "spin":
		var v: float = 0.0 if Time.get_ticks_msec() - g.lt > 90 else g.v
		_vel = v
		_to = _within(roundf(_pos + v * 0.24))
		return
	var carried := Vector2(p.x, p.y - (30.0 if touch else 0.0))
	if _on_bowl(p, 16.0) or _on_bowl(carried, 16.0):
		_ghost.visible = false
		_fade_card(_cards[_front], 1.0)
		bowled.emit(front_item(), get_global_transform() * carried)
		return
	var feet := paws if paws > 0.0 else size.y - 182.0
	var mouth := (head if head > 0.0 else feet - 274.0) - lift
	if absf(p.x - _cx) < 110.0 and p.y > mouth - 30.0 and p.y < maxf(mouth + 215.0, _cy - 84.0):
		_ghost.visible = false
		_serve(Vector2(p.x, p.y - (30.0 if touch else 0.0)))
		return
	# Soltou fora: o prato volta para a bandeja.
	_fade_card(_cards[_front], 1.0)
	var from := _ghost.position
	var back := Vector2(_cx - 52.0, _cy - 32.0)
	_anim.run(&"ghost", 200, func(k: float) -> void:
		_ghost.position = from.lerp(back, k)
		_ghost.modulate.a = lerpf(1.0, 0.4, k)
		_ghost.visible = k < 1.0, HomeAnim.EASE_IN)
