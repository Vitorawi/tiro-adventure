class_name KitchenRail
extends Control
## O varal de pedidos no alto da cozinha: um bilhete por pedido (`KitchenOrders`), pendurado e balançando. Tocar num bilhete
## emite `picked`. Nenhum bilhete fica cortado na beirada: com muitos, eles se dividem em páginas inteiras, e a setinha (ou
## o dedo) passa para a próxima. O bilhete acende (dourado) quando é o escolhido, mostra a
## chama quando a comida dele está no fogão e o botão verde quando já dá para levar.
## Os três pratos da caixa do Feirante dividem um bilhete largo só deles (`BoxTicket`): o que falta fazer e o que ainda dá para usar.

signal picked(id: String)
signal tip_asked(type: String)  # a lâmpada do bilhete da caixa

const DIR := "res://assets/sprites/ui/kitchen/"
const NOTE := Vector2(80, 92)
const INK := Color("5a2c12")
const CREAM := Color("fff3dc")
const SHOWN := 4
const ARROW := 28.0
const FLOOR := 95.0  ## daqui para baixo é do chapéu do Tiro e do cartão da receita
const SLOP := 9.0


class Ticket:
	extends Control
	var order: Dictionary = {}
	var body := Control.new()
	var phase := randf() * TAU
	var paper: TextureRect
	var gold: TextureRect
	var dish: TextureRect
	var face: TextureRect
	var fire: TextureRect
	var text: Label
	var count: Panel
	var count_text: Label
	var button: Panel
	var button_text: Label

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.name = "In"
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(body)
		_widen(NOTE.x)
		_build()

	func _widen(wide: float) -> void:
		for part: Control in [self, body]:
			part.size = Vector2(wide, NOTE.y)
			part.pivot_offset = Vector2(wide / 2.0, 8)

	## Meio do desenho do pedido `id`, dentro do bilhete.
	func dish_center(_id: String) -> Vector2:
		return Vector2(46, 40)

	## O pedido que o dedo quis neste ponto do bilhete.
	func order_at(_point: Vector2) -> String:
		return str(order.id)

	func _build() -> void:
		paper = SeedBox.pic(body, load(DIR + "note.png") as Texture2D, Rect2(-1, 0, 82, 92), "Paper")
		gold = SeedBox.pic(body, load(DIR + "note_gold.png") as Texture2D, Rect2(-1, 0, 82, 92), "PaperGold")
		for sheet: TextureRect in [paper, gold]:
			sheet.stretch_mode = TextureRect.STRETCH_SCALE
		dish = SeedBox.pic(body, null, Rect2(25, 23, 42, 34), "Dish")
		var ring := HomeUi.patch(body, Rect2(-4, 14, 32, 32), Color.WHITE, 16)
		ring.name = "Face"
		ring.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		ring.add_theme_stylebox_override("panel", SeedBox._pill(Color8(255, 236, 190), 16, INK, 2))
		face = SeedBox.pic(ring, null, Rect2(0, 0, 32, 32), "Picture")
		fire = SeedBox.pic(body, load(DIR + "flame.png") as Texture2D, Rect2(59, 13, 20, 22), "Fire")
		fire.pivot_offset = Vector2(10, 20)
		text = HomeUi.text(body, "", Rect2(8, 52, 66, 27), 12, INK, INK, 0, "OrderName")
		count = HomeUi.patch(body, Rect2(50, 15, 30, 18), INK, 9)
		count.name = "Count"
		count_text = HomeUi.text(count, "", Rect2(0, 0, 30, 18), 12, CREAM, INK, 0, "Text")
		button = HomeUi.patch(body, Rect2(7, 57, 64, 25), Color.WHITE, 9)
		button.name = "Deliver"
		button.add_theme_stylebox_override("panel", SeedBox._pill(Color8(103, 186, 38), 9, Color8(47, 95, 12), 2))
		button_text = HomeUi.text(button, "", Rect2(0, 0, 64, 24), 13, Color.WHITE, Color("2f6a08"), 4, "Text")

	func dress(data: Dictionary, chosen: bool, hot: bool) -> void:
		var done := KitchenOrders.ready(data)
		var was := order.is_empty() or KitchenOrders.ready(order)
		order = data
		name = "Order_" + str(data.id).replace(":", "_")
		set_meta("order", str(data.id))
		set_meta("selected", chosen)
		set_meta("ready", done)
		gold.visible = chosen or done
		paper.visible = not gold.visible
		dish.texture = data.picture
		face.texture = KitchenOrders.face(str(data.who))
		face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		fire.visible = hot and not done
		count.visible = int(data.need) > 1 and not fire.visible and not done
		count_text.text = "%d/%d" % [int(data.have), int(data.need)]
		var wide := HomeText.width_of(count_text.text, 12) + 11.0
		count.position.x = 80.0 - wide
		count.size.x = wide
		count_text.size.x = wide
		text.visible = not done
		HomeText.fit(text, short(str(data.text)), 66.0, [13, 12] as Array[int], 2)
		button.visible = done
		button_text.text = "Dar" if str(data.done) == "give" else "Levar"
		if done and not was:
			bump()

	## Palavra que não cabe no papel ("Ração de crescimento"): fica só o começo; o nome inteiro está no cartão da receita.
	static func short(words: String) -> String:
		for word: String in words.split(" ", false):
			if HomeText.width_of(word, 12) > 64.0:
				return words.get_slice(" de ", 0).get_slice(" com ", 0)
		return words

	func bump() -> void:
		if Motion.reduced or not is_inside_tree(): return
		var tween := create_tween()
		tween.tween_property(self, "scale", Vector2.ONE * 1.16, 0.12).set_ease(Tween.EASE_OUT)
		tween.tween_property(self, "scale", Vector2.ONE * 0.95, 0.12)
		tween.tween_property(self, "scale", Vector2.ONE, 0.10)

	func sway(time: float) -> void:
		body.rotation = 0.0 if Motion.reduced else deg_to_rad(sin(time * 1.37 + phase) * 1.4)
		if fire.visible:
			fire.scale = Vector2.ONE if Motion.reduced else Vector2(1.0 + 0.055 * sin(time * 12.0), 1.0 - 0.055 * sin(time * 12.0))


## A caixa do Feirante num bilhete só. Em cima, o rosto dele, o que a caixa pede agora e os três pratos (feito = visto verde,
## o da vez = disco aceso). Embaixo, só os ingredientes que ela aceita, com quantos ainda dá para usar: a conta já desce com o
## que está na panela. Dica comprada fica acesa. Com os três prontos, o botão Levar.
class BoxTicket:
	extends Ticket
	const DISH_X := 35.0
	const ROW := 57.0  # alto da fileira de ingredientes
	const LAMP_W := 40.0
	var room := 344.0  # largura que o varal deixa para ele
	var orders: Array[Dictionary] = []
	var types: Array = []
	var bowls: Dictionary = {}  # tipo -> {disc, pic, check, x}
	var goods: Dictionary = {}  # ingrediente -> {pic, glow, badge, text, x}
	var sheet: Panel
	var lamp: Panel
	var now_type := ""  # o prato de que o bilhete fala
	var tips: Array = []
	var _price: Label
	var _price_star: TextureRect
	var _top := Control.new()
	var _low := Control.new()
	var _key := ""
	var _said := ""

	func _build() -> void:
		sheet = HomeUi.patch(body, Rect2(0, 9, 80, 84), CREAM, 16)
		sheet.name = "Paper"
		for i in 2:
			var peg := AtlasTexture.new()
			peg.atlas = load(DIR + "note.png") as Texture2D
			peg.region = Rect2(72, 0, 40, 76)
			SeedBox.pic(body, peg, Rect2(0, -5, 12, 22), "Peg_%d" % i)
		var ring := HomeUi.patch(body, Rect2(7, 17, 34, 34), Color.WHITE, 17)
		ring.name = "Face"
		ring.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		ring.add_theme_stylebox_override("panel", SeedBox._pill(Color8(255, 236, 190), 17, INK, 2))
		face = SeedBox.pic(ring, null, Rect2(0, 0, 34, 34), "Picture")
		face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		text = HomeUi.text(body, "", Rect2(44, 16, 90, 36), 13, INK, INK, 0, "BoxSay")
		for part: Control in [_top, _low]:
			part.mouse_filter = Control.MOUSE_FILTER_IGNORE
			body.add_child(part)
		lamp = HomeUi.patch(body, Rect2(0, 13, LAMP_W, 41), Color.WHITE, 12)
		lamp.name = "AskTip"
		lamp.add_theme_stylebox_override("panel", SeedBox._pill(Color8(255, 190, 92), 12, Color8(146, 78, 14), 2))
		lamp.pivot_offset = lamp.size / 2.0
		SeedBox.pic(lamp, BoxBoard.art("lamp.png"), Rect2((LAMP_W - 22.0) / 2.0, 1, 22, 22), "Lamp")
		_price = HomeUi.text(lamp, "", Rect2(0, 20, LAMP_W, 16), 13, INK, INK, 0, "Price")
		_price_star = SeedBox.pic(lamp, load(BoxBoard.STAR_ON) as Texture2D, Rect2(21, 23, 14, 14), "Star")
		button = HomeUi.patch(body, Rect2(60, 56, 150, 33), Color.WHITE, 11)
		button.name = "Deliver"
		button.add_theme_stylebox_override("panel", SeedBox._pill(Color8(103, 186, 38), 11, Color8(47, 95, 12), 2))
		button_text = HomeUi.text(button, "Levar", Rect2(0, 0, 150, 32), 17, Color.WHITE, Color("2f6a08"), 4, "Text")

	## Os pedidos da caixa que ainda estão abertos, o escolhido, o que está no fogo e o que está na panela.
	func dress_box(list: Array[Dictionary], chosen: String, hot: Dictionary, pot: Array, pot_type: String) -> void:
		orders = list
		order = list[0]
		for row: Dictionary in list:
			if str(row.id) == chosen: order = row
		name = "Order_box"
		set_meta("order", str(order.id))
		var view := GameState.box_view()
		if view.is_empty():
			return
		var key := "%s|%s|%d" % [view.n, view.limits, int(room)]
		if key != _key:
			_key = key
			_lay(view)
		face.texture = KitchenOrders.face("merchant")
		var made := GameState.box_made()
		var now := _type_now(chosen, pot_type, made)
		var done := list.all(func(row: Dictionary) -> bool: return KitchenOrders.ready(row))
		set_meta("selected", chosen.begins_with("box:"))
		if done and not bool(get_meta("ready", false)) and has_meta("ready"):
			bump()
		set_meta("ready", done)
		_paint(chosen.begins_with("box:"))
		for type: String in bowls:
			var bowl: Dictionary = bowls[type]
			var where := str(made.get(type, {}).get("where", ""))
			var ready := where in ["box", "bag"]
			bowl.disc.visible = type == now and not done
			bowl.check.visible = ready
			bowl.flame.visible = hot.has("box:" + type) and not ready
			bowl.pic.texture = KitchenOrders.item_icon(str(made[type].item)) if made.has(type) else load("res://assets/sprites/ui/recipe_book/rb_bowl_%s.png" % type) as Texture2D
			bowl.pic.modulate.a = 1.0 if made.has(type) or type == now else 0.62
		_low.visible = not done
		button.visible = done
		var left := GameState.box_left(now if now != "" else str(order.type))
		var inside: Array = pot if pot_type == now or pot_type == "" else []
		if now == "":  # os três já têm prato
			left = view.left
			for type: String in made:
				if made[type].where != "box": left = BoxRules.minus(left, made[type].it)
		tips = (view.tips as Dictionary).get(now, [])
		now_type = now
		lamp.visible = now != "" and not done
		var cost := GameState.box_tip_price()
		_price.text = "−%d" % cost if cost > 0 else "grátis"
		HomeUi.resize(_price, 13 if cost > 0 else 12)
		_price.size.x = 21.0 if cost > 0 else LAMP_W
		_price_star.visible = cost > 0
		for id: String in goods:
			var good: Dictionary = goods[id]
			var n := int(left.get(id, 0)) - inside.count(id)
			good.glow.visible = id in tips
			good.pic.modulate = Color(1, 1, 1, 1) if n > 0 else Color(0.8, 0.72, 0.62, 0.38)
			good.text.visible = n > 0 and not bool(view.one)
			good.seat.modulate.a = 1.0 if n > 0 else 0.45
			var shown := "×%d" % n
			if good.text.text != shown:
				good.text.text = shown
				if not Motion.reduced and is_inside_tree() and inside.count(id) > 0:
					var tween := (good.pic as Control).create_tween()
					tween.tween_property(good.pic, "scale", Vector2.ONE * 1.22, 0.1)
					tween.tween_property(good.pic, "scale", Vector2.ONE, 0.16)
		_speak(_line(view, now, inside, made, done))

	## Papel inteiro, de cantos redondos: dourado quando a caixa é o pedido escolhido.
	func _paint(chosen: bool) -> void:
		var style := SeedBox._pill(Color8(255, 232, 170) if chosen else Color8(255, 246, 226), 16, INK, 2)
		style.shadow_color = Color(0.2, 0.08, 0.02, 0.35)
		style.shadow_size = 3
		style.shadow_offset = Vector2(0, 3)
		sheet.add_theme_stylebox_override("panel", style)

	## O prato de que se fala: o que a panela está virando, o pedido escolhido ou o primeiro que falta.
	func _type_now(chosen: String, pot_type: String, made: Dictionary) -> String:
		for type: String in [pot_type, chosen.trim_prefix("box:")]:
			if type in types and not made.has(type):
				return type
		for type: String in types:
			if not made.has(type):
				return type
		return ""

	## [frase, é aviso, a mesma coisa mais curta (ingrediente de nome comprido em tela estreita)]
	func _line(view: Dictionary, now: String, inside: Array, made: Dictionary, done: bool) -> Array:
		if done:
			return ["Tudo pronto!", false]
		if now == "":
			return ["Os três no fogo!", false]
		if not inside.is_empty():
			var fit := GameState.box_fit(now, inside)
			match str(fit.why):
				"never": return ["%s não vale!" % BoxBoard.the(str(fit.who)).substr(2).capitalize(), true, "Esse não vale!"]
				"much": return ["Acabou %s!" % BoxBoard.the(str(fit.who)), true, "Esse já acabou!"]
			if KitchenPanel.judge(now, inside) == "now":
				if bool(fit.old): return ["Esse ele já provou!", true]
				match str(fit.why):
					"jam", "again": return ["Aí falta para outro!", true]
				return ["Esse vale!", false]
		if not tips.is_empty() and inside.is_empty():
			return ["Dica: leva %s!" % " e ".join(PackedStringArray(tips.map(func(id: Variant) -> String: return BoxBoard.the(str(id)).substr(2)))), false, "Use o que acendeu!"]
		return ["Um de cada:" if bool(view.one) else "Use só isto:", false]

	func _speak(line: Array) -> void:
		text.add_theme_color_override("font_color", Color("b3261e") if bool(line[1]) else INK)
		if _said == str(line[0]):
			return
		var first := _said == ""
		_said = str(line[0])
		HomeText.fit(text, _said, text.size.x, [15, 14, 13, 12] as Array[int], 2)
		if line.size() > 2 and bool(text.get_meta("lines_over")):
			HomeText.fit(text, str(line[2]), text.size.x, [15, 14, 13, 12] as Array[int], 2)
		if first or Motion.reduced or not is_inside_tree(): return
		text.pivot_offset = text.size / 2.0
		var tween := text.create_tween()
		tween.tween_property(text, "scale", Vector2.ONE * 1.12, 0.09)
		tween.tween_property(text, "scale", Vector2.ONE, 0.14)

	func _lay(view: Dictionary) -> void:
		for part: Control in [_top, _low]:
			for child: Node in part.get_children():
				child.free()
		bowls.clear()
		goods.clear()
		types = view.types
		var limits: Dictionary = view.limits
		_said = ""
		_widen(room)
		sheet.size.x = room
		for i in 2:
			(body.get_node("Peg_%d" % i) as Control).position.x = 46.0 if i == 0 else room - 58.0
		button.position.x = (room - button.size.x) / 2.0
		lamp.position.x = room - 11.0 - DISH_X * 3.0 - LAMP_W
		text.size.x = lamp.position.x - text.position.x - 5.0
		for i in types.size():
			var type: String = types[i]
			var x := room - 8.0 - DISH_X * (3 - i)
			var disc := SeedBox.pic(_top, BoxBoard.art("disc_on.png"), Rect2(x - 1, 15, 37, 37), "Now_" + type)
			var pic := SeedBox.pic(_top, null, Rect2(x + 2, 18, 31, 31), "Bowl_" + type)
			var flame := SeedBox.pic(_top, load(DIR + "flame.png") as Texture2D, Rect2(x + 20, 13, 16, 18), "Fire_" + type)
			var check := SeedBox.pic(_top, load("res://assets/sprites/ui/cook_v2/cv_check.png") as Texture2D, Rect2(x + 18, 34, 18, 18), "Check_" + type)
			bowls[type] = {"disc": disc, "pic": pic, "flame": flame, "check": check, "x": x}
		# Um cantinho por ingrediente, com o desenho e, ao lado, quantos ainda dá para usar.
		var n := limits.size()
		var one := bool(view.one)
		var step := minf((room - 12.0) / maxf(1.0, n), 74.0)
		var start := (room - step * n) / 2.0
		var k := 0
		for id: String in limits:
			var x := start + step * k + 2.0
			var wide := step - 4.0
			var seat := HomeUi.patch(_low, Rect2(x, ROW, wide, 33), Color(1.0, 0.985, 0.94, 0.95), 11)
			seat.name = "Seat_" + id
			var glow := SeedBox.pic(_low, BoxBoard.art("disc_on.png"), Rect2(x - 3, ROW - 3, 39, 39), "Tip_" + id)
			var icon := clampf(wide - 20.0, 24.0, 31.0)
			var left := (wide - icon) / 2.0 if one else (wide - icon - 20.0) / 2.0
			var pic := SeedBox.pic(_low, BoxBoard.ingredient_art(id), Rect2(x + left, ROW + (33.0 - icon) / 2.0, icon, icon), "Use_" + id)
			pic.pivot_offset = Vector2.ONE * icon / 2.0
			glow.position = pic.position + pic.size / 2.0 - glow.size / 2.0
			var number := HomeUi.text(_low, "", Rect2(x + left + icon - 1.0, ROW, 22, 32), 15 if step > 52.0 else 13, INK, INK, 0, "Left_" + id)
			goods[id] = {"pic": pic, "glow": glow, "seat": seat, "text": number}
			k += 1

	func dish_center(id: String) -> Vector2:
		var bowl: Dictionary = bowls.get(id.trim_prefix("box:"), {})
		return Vector2(float(bowl.x) + DISH_X / 2.0, 34.0) if not bowl.is_empty() else Vector2(size.x / 2.0, 40.0)

	func lamp_at(point: Vector2) -> bool:
		return lamp.visible and Rect2(lamp.position.x - 2.0, 0, LAMP_W + 3.0, 56).has_point(point)

	## Onde o ingrediente `id` está no bilhete.
	func good_point(id: String) -> Vector2:
		var pic := (goods.get(id, {}) as Dictionary).get("pic") as Control
		return pic.position + pic.size / 2.0 if pic != null else size / 2.0

	func order_at(point: Vector2) -> String:
		if button.visible or point.y > 55.0:
			return str(order.id)
		for row: Dictionary in orders:
			var bowl: Dictionary = bowls.get(str(row.type), {})
			if not bowl.is_empty() and absf(point.x - float(bowl.x) - DISH_X / 2.0) <= DISH_X / 2.0:
				return str(row.id) if not KitchenOrders.ready(row) else ""
		return str(order.id) if not KitchenOrders.ready(order) else ""

	func sway(time: float) -> void:
		body.rotation = 0.0 if Motion.reduced else deg_to_rad(sin(time * 1.37 + phase) * 0.3)
		for id: String in tips:  # a dica respira
			if goods.has(id) and not Motion.reduced:
				var glow: Control = goods[id].glow
				glow.pivot_offset = glow.size / 2.0
				glow.scale = Vector2.ONE * (1.08 + 0.1 * sin(time * 5.0))
		for type: String in bowls:
			var flame: Control = bowls[type].flame
			if flame.visible and not Motion.reduced:
				flame.pivot_offset = Vector2(8, 16)
				flame.scale = Vector2(1.0 + 0.055 * sin(time * 12.0), 1.0 - 0.055 * sin(time * 12.0))


var tickets: Array[Ticket] = []
var pot: Array = []  # o que está na panela do Inventar e o tipo que ela mostra (só o bilhete da caixa usa)
var pot_type := ""
var corner := 0.0  # o canto direito que o botão Habilidades ocupa: os bilhetes param antes dele

var _box_orders: Array[Dictionary] = []
var _hot: Dictionary = {}

var _run := Control.new()
var _t := 0.0
var _x := 0.0
var _pages: Array[Array] = []
var _page := 0
var _chosen := ""
var _prev: Panel
var _next: Panel
var _finger: Dictionary = {}
var _anim := HomeAnim.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_run.name = "Run"
	_run.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_run)
	_run.gui_input.connect(_on_input)
	_prev = _arrow("PrevOrders", true)
	_next = _arrow("NextOrders", false)
	add_child(_anim)


## `size.x` = largura da tela. `hot` = ids com comida no fogão.
func fill(orders: Array[Dictionary], chosen: String, hot: Dictionary, animate: bool = true) -> void:
	var old := {}
	for ticket: Ticket in tickets:
		old["box" if ticket is BoxTicket else str(ticket.order.id)] = ticket
	_hot = hot
	var was := _shown_ids()
	var came: Ticket = null
	_box_orders = orders.filter(func(order: Dictionary) -> bool: return order.food.has("box"))
	var fresh: Array[Ticket] = []
	tickets.clear()
	for order: Dictionary in orders:
		var boxed: bool = order.food.has("box")
		if boxed and order != _box_orders[0]:
			continue
		var id := "box" if boxed else str(order.id)
		var ticket: Ticket = old.get(id)
		if ticket == null:
			ticket = BoxTicket.new() if boxed else Ticket.new()
			_run.add_child(ticket)
			fresh.append(ticket)
		old.erase(id)
		if boxed:
			(ticket as BoxTicket).room = minf(_wide() - 16.0 - (ARROW if orders.size() > _box_orders.size() and (corner <= 0.0 or order != orders[0]) else 0.0), 400.0)
			var full := bool(ticket.get_meta("ready", false))
			(ticket as BoxTicket).dress_box(_box_orders, chosen, hot, pot, pot_type)
			if bool(ticket.get_meta("ready", false)) and not full:
				came = ticket
		else:
			ticket.dress(order, id == chosen, hot.has(id))
		tickets.append(ticket)
	for gone: Ticket in old.values():
		_leave(gone, animate)
	_split()
	# Fica onde a pessoa estava; o pedido recém-escolhido (ou a caixa que acabou de ficar pronta) traz a página dele.
	var target := _page_of(chosen) if chosen != "" and chosen != _chosen else -1
	if came != null:
		target = maxi(0, _page_with([came]))
	if target < 0:
		target = maxi(0, _page_with(was))
	_chosen = chosen
	_page = clampi(target, 0, maxi(0, _pages.size() - 1))
	_place(animate, fresh)
	if animate and not Motion.reduced:
		for i in fresh.size():
			drop_in(fresh[i], 0.1 + i * 0.08)


## A largura que os bilhetes podem usar.
func _wide() -> float:
	return size.x - corner


## Divide os bilhetes em páginas que cabem inteiras: a caixa tem a dela; os outros vão de três ou quatro em quatro.
func _split() -> void:
	_pages.clear()
	var alone := tickets.all(func(ticket: Ticket) -> bool: return not ticket is BoxTicket) and tickets.size() <= SHOWN \
			and tickets.size() * NOTE.x + 12.0 <= _wide()
	var per := SHOWN if alone else clampi(floori((_wide() - (ARROW if corner > 0.0 else 2.0 * ARROW) + 12.0) / NOTE.x), 1, SHOWN)
	for ticket: Ticket in tickets:
		if ticket is BoxTicket or _pages.is_empty() or _pages[-1][0] is BoxTicket or _pages[-1].size() >= per:
			_pages.append([ticket])
		else:
			_pages[-1].append(ticket)


func _page_of(id: String) -> int:
	var ticket := ticket_of(id)
	for i in _pages.size():
		if ticket != null and ticket in _pages[i]: return i
	return -1


func _shown_ids() -> Array:
	return _pages[_page] if _page < _pages.size() else []


## A página onde está o primeiro destes bilhetes que continua no varal.
func _page_with(shown: Array) -> int:
	for ticket: Variant in shown:
		for i in _pages.size():
			if is_instance_valid(ticket) and ticket in _pages[i]: return i
	return -1


func _place(animate: bool, fresh: Array[Ticket] = []) -> void:
	_run.size = Vector2(maxf(size.x, size.x * _pages.size()), 98)
	for p in _pages.size():
		var total := 0.0
		for ticket: Ticket in _pages[p]:
			total += ticket.size.x
		var n := _pages[p].size()
		var gap := clampf((_wide() - 12.0 - total) / n, 0.0, 8.0)
		var next := (_wide() - total - gap * n) / 2.0 + gap / 2.0
		if corner > 0.0 and p > 0:
			next = maxf(next, ARROW + 5.0)
		if _pages[p][0] is BoxTicket and _pages.size() > 1:
			next = 8.0 if p == 0 else _wide() - 8.0 - total
		for ticket: Ticket in _pages[p]:
			var at := Vector2(size.x * p + next, 1.0 if ticket is BoxTicket else 1.0 + sag((next + ticket.size.x / 2.0) / maxf(1.0, size.x)))
			next += ticket.size.x + gap
			if not animate or ticket in fresh:
				ticket.position = at
			else:
				_anim.to(ticket, ^"position", at, 320.0, [0.3, 1.3, 0.5, 1.0])
	_settle(animate and fresh.size() < tickets.size())


func _settle(animate: bool) -> void:
	_x = -size.x * _page
	if animate and not Motion.reduced:
		_anim.to(_run, ^"position", Vector2(_x, 0), 260.0, HomeAnim.EASE_OUT)
	else:
		_anim.stop([_run.get_instance_id(), ^"position"])
		_run.position.x = _x
	_prev.position = Vector2(3, 36)
	_next.position = Vector2(size.x - ARROW - 3.0, 36) if corner <= 0.0 else Vector2(size.x - corner / 2.0 - ARROW / 2.0, 67)
	_next.size.y = 38.0 if corner <= 0.0 else FLOOR - 67.0
	(_next.get_child(0) as Control).position.y = (_next.size.y - 20.0) / 2.0
	_prev.visible = _page > 0
	_next.visible = _page < _pages.size() - 1
	_mark(_prev, false)
	_mark(_next, false)
	for p in _pages.size():  # pedido pronto em outra página: visto verde na setinha
		if p != _page and _pages[p].any(func(ticket: Ticket) -> bool: return bool(ticket.get_meta("ready", false))):
			_mark(_prev if p < _page else _next, true)


func turn(page: int) -> void:
	_page = clampi(page, 0, maxi(0, _pages.size() - 1))
	_settle(true)


## A linguinha de papel que vira a página do varal. Não é a seta de voltar (`BackArrow`), por isso tem outro desenho.
func _arrow(node_name: String, back: bool) -> Panel:
	var result := HomeUi.patch(self, Rect2(0, 36, ARROW, 38), Color.WHITE, 11)
	result.name = node_name
	result.add_theme_stylebox_override("panel", SeedBox._pill(Color("fff3dc"), 11, INK, 2))
	var chevron := UiKit.ctl("back" if back else "chev", 20, INK)
	chevron.position = Vector2((ARROW - 20.0) / 2.0, 9)
	chevron.size = Vector2(20, 20)
	result.add_child(chevron)
	SeedBox.pic(result, load(CookV2.DIR + "cv_check.png") as Texture2D, Rect2(ARROW - 14.0, -7, 18, 18), "Ready")
	return result


func _mark(arrow: Control, on: bool) -> void:
	(arrow.get_node("Ready") as Control).visible = on


## A panela mudou: só o bilhete da caixa refaz a conta.
func recount(chosen: String) -> void:
	for ticket: Ticket in tickets:
		if ticket is BoxTicket and not _box_orders.is_empty():
			(ticket as BoxTicket).dress_box(_box_orders, chosen, _hot, pot, pot_type)


## O bilhete da caixa na tela (vazio = não há caixa aberta ou ele está fora da vista).
func box_rect() -> Rect2:
	for ticket: Ticket in tickets:
		if ticket is BoxTicket and ticket in _shown_ids():
			return ticket.get_global_rect()
	return Rect2()


func box_ticket() -> BoxTicket:
	for ticket: Ticket in tickets:
		if ticket is BoxTicket and ticket in _shown_ids():
			return ticket
	return null


## O "Levar" do bilhete da caixa (vazio = ainda falta prato).
func take_rect() -> Rect2:
	for ticket: Ticket in tickets:
		if ticket is BoxTicket and ticket.button.visible and ticket in _shown_ids():
			return ticket.button.get_global_rect()
	return Rect2()


## A corda cede no meio.
static func sag(share: float) -> float:
	return 8.0 * (1.0 - pow(2.0 * clampf(share, 0.0, 1.0) - 1.0, 2.0)) - 3.0


func drop_in(ticket: Ticket, delay: float) -> void:
	var to := ticket.position
	ticket.position.y = -120.0
	ticket.rotation = deg_to_rad(-10.0)
	var tween := ticket.create_tween()
	tween.tween_interval(delay)
	tween.tween_property(ticket, "position:y", to.y + 5.0, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(ticket, "rotation", deg_to_rad(3.0), 0.28)
	tween.tween_property(ticket, "position:y", to.y, 0.13)
	tween.parallel().tween_property(ticket, "rotation", 0.0, 0.13)


## Pedido atendido: o bilhete solta do varal e sobe.
func _leave(ticket: Ticket, animate: bool) -> void:
	ticket.name = "OldOrder"
	if not animate or Motion.reduced or not is_inside_tree():
		ticket.queue_free()
		return
	var tween := ticket.create_tween()
	tween.tween_property(ticket, "position:y", ticket.position.y + 8.0, 0.1)
	tween.tween_property(ticket, "position:y", -130.0, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(ticket, "rotation", deg_to_rad(-14.0), 0.32)
	tween.tween_callback(ticket.queue_free)


func ticket_of(id: String) -> Ticket:
	for ticket: Ticket in tickets:
		if str(ticket.order.id) == id or (ticket is BoxTicket and id.begins_with("box:")):
			return ticket
	return null


## Meio do desenho do bilhete, no espaço do varal.
func dish_point(id: String) -> Vector2:
	var ticket := ticket_of(id)
	if ticket == null:
		return Vector2(size.x / 2.0, 40.0)
	var at := ticket.position + ticket.dish_center(id) + Vector2(_x, 0)
	return Vector2(clampf(at.x, 20.0, size.x - 20.0), at.y)  # em outra página: voa para o lado da setinha


func _process(delta: float) -> void:
	_t += delta
	for ticket: Ticket in tickets:
		ticket.sway(_t)


func _draw() -> void:
	var points := PackedVector2Array()
	for i in 25:
		points.append(Vector2(size.x * i / 24.0, 7.0 + sag(i / 24.0)))
	draw_set_transform(Vector2(0, 2.5))
	draw_polyline(points, Color(0.2, 0.08, 0.02, 0.28), 5.0, true)
	draw_set_transform(Vector2.ZERO)
	draw_polyline(points, INK, 5.4, true)
	draw_polyline(points, Color("d9a566"), 2.8, true)


# --- Dedo ----------------------------------------------------------------------------------

func _ticket_at(point: Vector2) -> Ticket:
	for ticket: Ticket in tickets:
		if Rect2(ticket.position, ticket.size).grow(2.0).has_point(point):
			return ticket
	return null


func _on_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		var ticket := _ticket_at(button.position)
		var seen := button.position.x + _run.position.x
		if button.pressed:
			var side := -1 if _prev.visible and seen < ARROW + 10.0 else 1 if _next.visible and seen > _next.position.x - 5.0 and button.position.y > _next.position.y - 5.0 else 0
			if side != 0:
				turn(_page + side)
				_run.accept_event()
				return
			if ticket == null: return
			_anim.stop([_run.get_instance_id(), ^"position"])
			_run.position.x = _x
			_finger = {"ticket": ticket, "x": button.global_position.x, "from": _x, "moved": false}
			_run.accept_event()
		elif not _finger.is_empty():
			var info := _finger
			_finger = {}
			_run.accept_event()
			if bool(info.moved):
				var walked := _run.position.x - float(info.from)
				turn(_page - int(signf(walked)) if absf(walked) > 30.0 else _page)
			elif is_instance_valid(info.ticket) and info.ticket == ticket:
				ticket.bump()
				if ticket is BoxTicket and (ticket as BoxTicket).lamp_at(button.position - ticket.position):
					tip_asked.emit((ticket as BoxTicket).now_type)
					return
				var id := ticket.order_at(button.position - ticket.position)
				if id != "": picked.emit(id)
		return
	var motion := event as InputEventMouseMotion
	if motion != null and not _finger.is_empty():
		if not motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_finger = {}
			return
		var walked := (motion.global_position.x - float(_finger.x)) / maxf(0.01, get_global_transform().get_scale().x)
		if absf(walked) > SLOP: _finger.moved = true
		if bool(_finger.moved) and _pages.size() > 1:
			_run.position.x = clampf(float(_finger.from) + walked, -size.x * (_pages.size() - 1), 0.0)
