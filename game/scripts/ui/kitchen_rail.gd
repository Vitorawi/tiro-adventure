class_name KitchenRail
extends Control
## O varal de pedidos no alto da cozinha: um bilhete por pedido (`KitchenOrders`), pendurado e balançando. Tocar num bilhete
## emite `picked`; com muitos, o varal anda de lado com o dedo. O bilhete acende (dourado) quando é o escolhido, mostra a
## chama quando a comida dele está no fogão e o botão verde quando já dá para levar.
## Os três pratos da caixa do Feirante dividem um bilhete largo (`BoxTicket`): o que falta fazer e o que ainda dá para usar.

signal picked(id: String)

const DIR := "res://assets/sprites/ui/kitchen/"
const NOTE := Vector2(80, 92)
const INK := Color("5a2c12")
const CREAM := Color("fff3dc")
const SHOWN := 4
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
		text = HomeUi.text(body, "", Rect2(6, 54, 73, 27), 12, INK, INK, 0, "OrderName")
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
		HomeText.fit(text, short(str(data.text)), 73.0, [13, 12] as Array[int], 2)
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
	const PAPER := "res://assets/sprites/ui/market/note.png"
	const DISH_X := 35.0
	var orders: Array[Dictionary] = []
	var types: Array = []
	var bowls: Dictionary = {}  # tipo -> {disc, pic, check, x}
	var goods: Dictionary = {}  # ingrediente -> {pic, glow, badge, text, x}
	var _top := Control.new()
	var _low := Control.new()
	var _key := ""
	var _said := ""

	func _build() -> void:
		paper = SeedBox.pic(body, load(PAPER) as Texture2D, Rect2(0, 13, 80, 79), "Paper")
		paper.stretch_mode = TextureRect.STRETCH_SCALE
		for i in 2:
			var peg := AtlasTexture.new()
			peg.atlas = load(DIR + "note.png") as Texture2D
			peg.region = Rect2(72, 0, 40, 76)
			SeedBox.pic(body, peg, Rect2(0, 1, 15, 28), "Peg_%d" % i)
		var ring := HomeUi.patch(body, Rect2(5, 16, 34, 34), Color.WHITE, 17)
		ring.name = "Face"
		ring.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		ring.add_theme_stylebox_override("panel", SeedBox._pill(Color8(255, 236, 190), 17, INK, 2))
		face = SeedBox.pic(ring, null, Rect2(0, 0, 34, 34), "Picture")
		face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		text = HomeUi.text(body, "", Rect2(54, 18, 90, 32), 13, INK, INK, 0, "BoxSay")
		for part: Control in [_top, _low]:
			part.mouse_filter = Control.MOUSE_FILTER_IGNORE
			body.add_child(part)
		button = HomeUi.patch(body, Rect2(60, 53, 120, 29), Color.WHITE, 10)
		button.name = "Deliver"
		button.add_theme_stylebox_override("panel", SeedBox._pill(Color8(103, 186, 38), 10, Color8(47, 95, 12), 2))
		button_text = HomeUi.text(button, "Levar", Rect2(0, 0, 120, 28), 15, Color.WHITE, Color("2f6a08"), 4, "Text")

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
		var key := "%s|%s" % [view.n, view.limits]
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
		paper.modulate = Color8(255, 226, 150) if chosen.begins_with("box:") else Color.WHITE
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
		var tips: Array = (view.tips as Dictionary).get(now, [])
		for id: String in goods:
			var good: Dictionary = goods[id]
			var n := int(left.get(id, 0)) - inside.count(id)
			good.glow.visible = id in tips
			good.pic.modulate = Color(1, 1, 1, 1) if n > 0 else Color(0.8, 0.72, 0.62, 0.38)
			good.badge.visible = n > 0 and not bool(view.one)
			var shown := "×%d" % n
			if good.text.text != shown:
				good.text.text = shown
				if not Motion.reduced and is_inside_tree() and inside.count(id) > 0:
					var tween := (good.pic as Control).create_tween()
					tween.tween_property(good.pic, "scale", Vector2.ONE * 1.22, 0.1)
					tween.tween_property(good.pic, "scale", Vector2.ONE, 0.16)
		_speak(_line(view, now, inside, made, done))

	## O prato de que se fala: o que a panela está virando, o pedido escolhido ou o primeiro que falta.
	func _type_now(chosen: String, pot_type: String, made: Dictionary) -> String:
		for type: String in [pot_type, chosen.trim_prefix("box:")]:
			if type in types and not made.has(type):
				return type
		for type: String in types:
			if not made.has(type):
				return type
		return ""

	## [frase, é aviso]
	func _line(view: Dictionary, now: String, inside: Array, made: Dictionary, done: bool) -> Array:
		if done:
			return ["Tudo pronto!", false]
		if now == "":
			return ["Os três no fogo!", false]
		if not inside.is_empty():
			var fit := GameState.box_fit(now, inside)
			match str(fit.why):
				"never": return ["%s não vale!" % BoxBoard.the(str(fit.who)).substr(2).capitalize(), true]
				"much": return ["Acabou %s!" % BoxBoard.the(str(fit.who)), true]
			if KitchenPanel.judge(now, inside) == "now":
				if bool(fit.old): return ["Esse ele já provou!", true]
				match str(fit.why):
					"jam", "again": return ["Aí falta para outro!", true]
				return ["Esse vale!", false]
		return ["Um de cada:" if bool(view.one) else "Use só isto:", false]

	func _speak(line: Array) -> void:
		text.add_theme_color_override("font_color", Color("b3261e") if bool(line[1]) else INK)
		if _said == str(line[0]):
			return
		var first := _said == ""
		_said = str(line[0])
		HomeText.fit(text, _said, text.size.x, [15, 14, 13, 12] as Array[int], 2)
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
		var n := limits.size()
		var step := clampf(304.0 / maxf(1.0, n), 30.0, 50.0)
		var wide := maxf(274.0, step * n + 24.0)
		_widen(wide)
		paper.size.x = wide
		for i in 2:
			(body.get_node("Peg_%d" % i) as Control).position.x = 40.0 if i == 0 else wide - 17.0
		button.position.x = (wide - 120.0) / 2.0
		text.size.x = wide - 54.0 - DISH_X * 3.0 - 20.0
		for i in types.size():
			var type: String = types[i]
			var x := wide - 17.0 - DISH_X * (3 - i)
			var disc := SeedBox.pic(_top, BoxBoard.art("disc_on.png"), Rect2(x - 2, 15, 38, 38), "Now_" + type)
			var pic := SeedBox.pic(_top, null, Rect2(x + 2, 19, 30, 30), "Bowl_" + type)
			var flame := SeedBox.pic(_top, load(DIR + "flame.png") as Texture2D, Rect2(x + 19, 14, 16, 18), "Fire_" + type)
			var check := SeedBox.pic(_top, load("res://assets/sprites/ui/cook_v2/cv_check.png") as Texture2D, Rect2(x + 18, 33, 18, 18), "Check_" + type)
			bowls[type] = {"disc": disc, "pic": pic, "flame": flame, "check": check, "x": x}
		var start := (wide - step * n) / 2.0
		var k := 0
		for id: String in limits:
			var x := start + step * k + (step - 31.0) / 2.0
			var glow := SeedBox.pic(_low, BoxBoard.art("disc_on.png"), Rect2(x - 4, 50, 39, 39), "Tip_" + id)
			var pic := SeedBox.pic(_low, BoxBoard.ingredient_art(id), Rect2(x, 52, 31, 31), "Use_" + id)
			pic.pivot_offset = Vector2(15.5, 15.5)
			var badge := HomeUi.patch(_low, Rect2(x + 15, 68, 21, 16), INK, 8)
			badge.name = "Left_" + id
			var number := HomeUi.text(badge, "", Rect2(0, -1, 21, 16), 12, CREAM, INK, 0, "Text")
			goods[id] = {"pic": pic, "glow": glow, "badge": badge, "text": number, "x": x}
			k += 1

	func dish_center(id: String) -> Vector2:
		var bowl: Dictionary = bowls.get(id.trim_prefix("box:"), {})
		return Vector2(float(bowl.x) + 17.0, 34.0) if not bowl.is_empty() else Vector2(size.x / 2.0, 40.0)

	func order_at(point: Vector2) -> String:
		if button.visible or point.y > 52.0:
			return str(order.id)
		for row: Dictionary in orders:
			var bowl: Dictionary = bowls.get(str(row.type), {})
			if not bowl.is_empty() and absf(point.x - float(bowl.x) - 17.0) <= DISH_X / 2.0:
				return str(row.id) if not KitchenOrders.ready(row) else ""
		return str(order.id) if not KitchenOrders.ready(order) else ""

	func sway(time: float) -> void:
		body.rotation = 0.0 if Motion.reduced else deg_to_rad(sin(time * 1.37 + phase) * 0.5)
		for type: String in bowls:
			var flame: Control = bowls[type].flame
			if flame.visible and not Motion.reduced:
				flame.pivot_offset = Vector2(8, 16)
				flame.scale = Vector2(1.0 + 0.055 * sin(time * 12.0), 1.0 - 0.055 * sin(time * 12.0))


var tickets: Array[Ticket] = []
var pot: Array = []  # o que está na panela do Inventar e o tipo que ela mostra (só o bilhete da caixa usa)
var pot_type := ""

var _box_orders: Array[Dictionary] = []
var _hot: Dictionary = {}

var _run := Control.new()
var _t := 0.0
var _x := 0.0
var _min := 0.0
var _finger: Dictionary = {}
var _anim := HomeAnim.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_run.name = "Run"
	_run.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_run)
	_run.gui_input.connect(_on_input)
	add_child(_anim)


## `size.x` = largura da tela. `hot` = ids com comida no fogão.
func fill(orders: Array[Dictionary], chosen: String, hot: Dictionary, animate: bool = true) -> void:
	var old := {}
	for ticket: Ticket in tickets:
		old["box" if ticket is BoxTicket else str(ticket.order.id)] = ticket
	_hot = hot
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
			(ticket as BoxTicket).dress_box(_box_orders, chosen, hot, pot, pot_type)
		else:
			ticket.dress(order, id == chosen, hot.has(id))
		tickets.append(ticket)
	for gone: Ticket in old.values():
		_leave(gone, animate)
	_place(animate, fresh)
	if animate and not Motion.reduced:
		for i in fresh.size():
			drop_in(fresh[i], 0.1 + i * 0.08)


func _place(animate: bool, fresh: Array[Ticket] = []) -> void:
	var n := tickets.size()
	if n == 0:
		return
	var total := 0.0
	for ticket: Ticket in tickets:
		total += ticket.size.x
	var many := total + 12.0 > size.x and (n > SHOWN or total > n * NOTE.x)
	var gap := 0.0 if many else minf(8.0, (size.x - 12.0 - total) / n)
	var next := 6.0 if many else (size.x - total - gap * n) / 2.0 + gap / 2.0
	_min = minf(0.0, size.x - 12.0 - total) if many else 0.0
	_x = clampf(_x, _min, 0.0)
	_run.size = Vector2(maxf(size.x, total + 12.0), 98)
	_run.position.x = _x
	for i in n:
		var wide := tickets[i].size.x
		var at := Vector2(next, 1.0 + sag((next + wide / 2.0 + _x) / maxf(1.0, size.x)))
		next += wide + gap
		if not animate or tickets[i] in fresh:
			tickets[i].position = at
		else:
			_anim.to(tickets[i], ^"position", at, 320.0, [0.3, 1.3, 0.5, 1.0])


## A panela mudou: só o bilhete da caixa refaz a conta.
func recount(chosen: String) -> void:
	for ticket: Ticket in tickets:
		if ticket is BoxTicket and not _box_orders.is_empty():
			(ticket as BoxTicket).dress_box(_box_orders, chosen, _hot, pot, pot_type)


## O bilhete da caixa na tela (vazio = não há caixa aberta ou ele está fora da vista).
func box_rect() -> Rect2:
	for ticket: Ticket in tickets:
		if ticket is BoxTicket:
			return ticket.get_global_rect()
	return Rect2()


## O "Levar" do bilhete da caixa (vazio = ainda falta prato).
func take_rect() -> Rect2:
	for ticket: Ticket in tickets:
		if ticket is BoxTicket and ticket.button.visible:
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
	return ticket.position + ticket.dish_center(id) + Vector2(_run.position.x, 0) if ticket != null else Vector2(size.x / 2.0, 40.0)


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
		if button.pressed:
			if ticket == null: return
			_finger = {"ticket": ticket, "x": button.global_position.x, "from": _x, "moved": false}
			_run.accept_event()
		elif not _finger.is_empty():
			var info := _finger
			_finger = {}
			_run.accept_event()
			if not bool(info.moved) and is_instance_valid(info.ticket) and info.ticket == ticket:
				ticket.bump()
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
		if bool(_finger.moved) and _min < 0.0:
			_x = clampf(float(_finger.from) + walked, _min, 0.0)
			_run.position.x = _x
