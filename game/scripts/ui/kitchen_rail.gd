class_name KitchenRail
extends Control
## O varal de pedidos no alto da cozinha: um bilhete por pedido (`KitchenOrders`), pendurado e balançando. Tocar num bilhete
## emite `picked`; com muitos, o varal anda de lado com o dedo. O bilhete acende (dourado) quando é o escolhido, mostra a
## chama quando a comida dele está no fogão e o botão verde quando já dá para levar.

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
		size = NOTE
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		pivot_offset = Vector2(40, 8)
		body.name = "In"
		body.size = NOTE
		body.pivot_offset = Vector2(40, 8)
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(body)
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
		text = HomeUi.text(body, "", Rect2(3, 54, 73, 27), 12, INK, INK, 0, "OrderName")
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


var tickets: Array[Ticket] = []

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
		old[str(ticket.order.id)] = ticket
	var fresh: Array[Ticket] = []
	tickets.clear()
	for order: Dictionary in orders:
		var id := str(order.id)
		var ticket: Ticket = old.get(id)
		if ticket == null:
			ticket = Ticket.new()
			_run.add_child(ticket)
			fresh.append(ticket)
		old.erase(id)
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
	var many := n > SHOWN and n * 80.0 + 12.0 > size.x
	var step := 80.0 if many else minf(88.0, (size.x - 12.0) / n)
	var first := 6.0 if many else (size.x - step * n) / 2.0 + (step - 80.0) / 2.0
	_min = minf(0.0, size.x - 12.0 - step * n) if many else 0.0
	_x = clampf(_x, _min, 0.0)
	_run.size = Vector2(maxf(size.x, step * n + 12.0), 98)
	_run.position.x = _x
	for i in n:
		var at := Vector2(first + i * step, 1.0 + sag((first + i * step + 40.0 + _x) / maxf(1.0, size.x)))
		if not animate or tickets[i] in fresh:
			tickets[i].position = at
		else:
			_anim.to(tickets[i], ^"position", at, 320.0, [0.3, 1.3, 0.5, 1.0])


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
		if str(ticket.order.id) == id:
			return ticket
	return null


## Meio do desenho do bilhete, no espaço do varal.
func dish_point(id: String) -> Vector2:
	var ticket := ticket_of(id)
	return ticket.position + Vector2(46.0 + _run.position.x, 40.0) if ticket != null else Vector2(size.x / 2.0, 40.0)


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
		if Rect2(ticket.position, NOTE).grow(2.0).has_point(point):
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
				picked.emit(str(ticket.order.id))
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
