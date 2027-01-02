class_name KitchenRecipe
extends Control
## O cartão da receita, ao lado da panela: o nome, uma linha curta, cada ingrediente num quadradinho ("tem 7" / "falta 1") e o que
## fazer agora (um botão, ou Cozinhar + Junto). `dress(view)`:
## {name, sub, red, icon, stars (-1 = sem), have, gold, face, units: [{id, icon, need, label, state}], main, side}
## `state` do quadradinho: "ok" (tem), "miss" (falta) ou "hole" (lugar vazio do Inventar). `main`/`side`: {text, kind, node, heart, run}.

signal unit_pressed(id: String)

const BOX := Vector2(182, 177)
const MOOD := 22.0  # o cartão cresce isto para cima quando conta o que o Tiro achou do prato
const WOOD := Color("6a3214")
const INK := Color("5a2c12")
const SOFT := Color("8a4f24")
const RED := Color("c23b22")
const GREEN := Color("4c7d17")

## Fundo de um botão: as pontas do desenho nos dois lados e só o pedaço do meio que cabe (nada espremido).
class Plate:
	extends Control
	var image: Texture2D
	const EDGE := 60.0

	func _init() -> void:
		name = "Art"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func dress(texture: Texture2D, box: Vector2) -> void:
		image = texture
		size = box
		queue_redraw()

	func _draw() -> void:
		if image == null: return
		var full := image.get_size()
		var zoom := size.y / full.y
		var need := size.x / zoom
		var edge := minf(EDGE, need / 2.0)
		var middle := need - edge * 2.0
		var crop := minf(middle, full.x - edge * 2.0)
		draw_texture_rect_region(image, Rect2(0, 0, edge * zoom, size.y), Rect2(0, 0, edge, full.y))
		draw_texture_rect_region(image, Rect2(size.x - edge * zoom, 0, edge * zoom, size.y), Rect2(full.x - edge, 0, edge, full.y))
		if middle > 0.0:
			draw_texture_rect_region(image, Rect2(edge * zoom - 0.25, 0, middle * zoom + 0.5, size.y), Rect2((full.x - crop) / 2.0, 0, crop, full.y))


var main_button: Button
var side_button: Button

var _paper: Panel
var _name: Label
var _sub := Control.new()
var _row := Control.new()
var _ring: Panel
var _face: TextureRect
var _key := ""
var _title := ""
var _anim := HomeAnim.new()
var _main_run := func() -> void: pass
var _side_run := func() -> void: pass


var _mood: Panel


func _init() -> void:
	size = BOX
	custom_minimum_size = BOX
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_anim)
	_paper = HomeUi.patch(self, Rect2(Vector2.ZERO, BOX), Color.WHITE, 20)
	_paper.name = "Art"
	_name = HomeUi.text(self, "", Rect2(8, 6, 166, 34), 17, INK, INK, 0, "DetailName")
	for node: Control in [_sub, _row]:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(node)
	_sub.name = "DetailTime"
	_row.name = "Ingredients"
	main_button = _button("QueueButton", func() -> void: _main_run.call())
	side_button = _button("TogetherButton", func() -> void: _side_run.call())
	_mood = HomeUi.patch(self, Rect2(8, -15, 90, 22), Color("fff7e8"), 11)
	_mood.name = "DishTaste"
	_mood.add_theme_stylebox_override("panel", SeedBox._pill(Color("f6dfb4"), 10, Color("f6dfb4"), 0))
	_ring = HomeUi.patch(self, Rect2(BOX.x - 33.0, 4, 28, 28), Color.WHITE, 19)
	_ring.name = "Asker"
	_ring.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_ring.add_theme_stylebox_override("panel", SeedBox._pill(Color8(255, 236, 190), 19, INK, 2))
	_face = SeedBox.pic(_ring, null, Rect2(0, 0, 28, 28), "Face")


func _button(node_name: String, action: Callable) -> Button:
	var button := BagUi.plain_button(action)
	button.name = node_name
	button.custom_minimum_size = Vector2.ZERO
	add_child(button)
	button.button_down.connect(func() -> void: _anim.to(button, ^"scale", Vector2.ONE * 0.93, 70))
	button.button_up.connect(func() -> void: _anim.to(button, ^"scale", Vector2.ONE, 180, [0.3, 1.7, 0.5, 1.0]))
	button.add_child(Plate.new())
	SeedBox.pic(button, QuestArt.icon("heart"), Rect2(23, 4, 21, 19), "Heart")
	HomeUi.text(button, "", Rect2(), 18, Color.WHITE, Color("2f6a08"), 5, "Text")
	return button


func dress(view: Dictionary, animate: bool = false) -> void:
	var main: Dictionary = view.get("main", {})
	var side: Dictionary = view.get("side", {})
	_main_run = main.get("run", func() -> void: pass)
	_side_run = side.get("run", func() -> void: pass)
	var units: Array = view.get("units", [])
	var key := str([view.get("name"), view.get("sub"), view.get("have"), view.get("stars"), view.get("gold"), main.get("text"), main.get("kind"), main.get("node"), side.get("kind"),
		units.map(func(unit: Dictionary) -> String: return "%s%s%s%s" % [unit.get("id"), unit.need, unit.label, unit.state]), view.get("face"), view.get("taste")])
	if key == _key:
		return
	_key = key
	var gold := bool(view.get("gold", false))
	set_meta("gold", gold)
	var paper := SeedBox._pill(Color("ffeaa6") if gold else Color("fff7e8"), 20, WOOD, 3)
	paper.shadow_color = Color(0.27, 0.11, 0.02, 0.32)
	paper.shadow_size = 5
	paper.shadow_offset = Vector2(0, 3)
	_paper.add_theme_stylebox_override("panel", paper)
	var who: Texture2D = view.get("face")
	_ring.visible = who != null
	_face.texture = who
	if who != null:
		_face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # rosto reduzido: pixel nítido sairia serrilhado
	var changed := _title != str(view.name)
	_title = str(view.name)
	var wide := 132.0 if who != null else 166.0
	# Uma linha sempre que couber (até 14 px): sobra respiro para o aviso e os ingredientes.
	var single := HomeText.width_of(str(view.name), 14) <= wide
	var sizes: Array[int] = [17, 16, 15, 14]
	if not single:
		sizes = [15, 14, 13]
	var plan := HomeText.fit(_name, str(view.name), wide, sizes, 1 if single else 2)
	var tall := HomeText.height_of(int(plan.lines), int(plan.px))
	var top := maxf(4.0, (60.0 - tall - 18.0) / 2.0)
	_name.position = Vector2(8, top)
	_name.size = Vector2(wide, tall)
	_dress_sub(view, top + tall)
	_dress_taste(view.get("taste", []))
	_dress_units(units, animate and changed)
	# Os nomes trocam de dono (Cozinhar/Inventar/Junto sozinho): libera antes de dar.
	main_button.name = "MainAction"
	side_button.name = "SideAction"
	main_button.visible = not main.is_empty()
	side_button.visible = not side.is_empty()
	if not side.is_empty():
		side_button.name = str(side.get("node", "TogetherButton"))
		_dress_button(side_button, Rect2(114, 124, 63, 47), "Junto", str(side.kind), true)
	if not main.is_empty():
		main_button.name = str(main.get("node", "QueueButton"))
		_dress_button(main_button, Rect2(5, 124, 107, 47) if not side.is_empty() else Rect2(6, 124, 170, 47), str(main.text), str(main.kind), bool(main.get("heart", false)))
	if animate and changed and not Motion.reduced:
		_anim.run(&"text", 170, func(p: float) -> void:
			_name.modulate.a = lerpf(0.15, 1.0, p)
			_sub.modulate.a = lerpf(0.15, 1.0, p))


func _clear(node: Control) -> void:
	for old: Node in node.get_children():
		node.remove_child(old)
		old.queue_free()


## Primeira linha do cartão, que cresce para cima para caber: o rostinho e se o Tiro já comeu e gostou ([rostinho, frase]).
func _dress_taste(taste: Array) -> void:
	_clear(_mood)
	_mood.visible = not taste.is_empty()
	var more := MOOD if _mood.visible else 0.0
	_paper.position.y = -more
	_paper.size.y = BOX.y + more
	if taste.is_empty():
		return
	var face := str(taste[0])
	var left := 27.0 if face != "" else 9.0
	var wide := HomeText.width_of(str(taste[1]), 12) + left + 9.0
	_mood.position = Vector2((BOX.x - wide) / 2.0, 6.0 - MOOD)
	_mood.size = Vector2(wide, 20)
	_mood.set_meta("taste", face)
	if face != "":
		_mood.add_child(UiKit.taste_face(face, 20))
		(_mood.get_child(0) as Control).position = Vector2(1, 0)
	var words := HomeUi.text(_mood, str(taste[1]), Rect2(left, 0, 1, 20), 12, INK if face != "" else SOFT, INK, 0, "Text")
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


## Linha de baixo do nome: ícone, texto, estrelas ou "tem N", tudo centralizado.
func _dress_sub(view: Dictionary, y: float) -> void:
	_clear(_sub)
	_sub.position = Vector2(8, y)
	_sub.size = Vector2(166, 18)
	var icon: Texture2D = view.get("icon")
	var stars := int(view.get("stars", -1))
	if stars == 0:
		stars = -1  # ainda sem estrela: nada de lugar vazio
	var have := int(view.get("have", 0))
	var tag := "tem %d" % have if have > 0 else ""
	var tag_w := HomeText.width_of(tag, 12) + 14.0 if tag != "" else 0.0
	var extra := (19.0 if icon != null else 0.0) + (47.0 if stars >= 0 else 0.0) + (tag_w + 5.0 if tag != "" else 0.0)
	var text := HomeUi.text(_sub, "", Rect2(), 14, RED if bool(view.get("red", false)) else SOFT, INK, 0, "Text")
	var fit := HomeText.fit(text, str(view.get("sub", "")), 166.0 - extra, [14, 13, 12] as Array[int], 1)
	var text_w := minf(166.0 - extra, float(fit.width)) if str(view.get("sub", "")) != "" else 0.0
	var x := (166.0 - extra - text_w) / 2.0
	if icon != null:
		SeedBox.pic(_sub, icon, Rect2(x, 1, 16, 16), "Icon")
		x += 19.0
	text.position = Vector2(x, 0)
	text.size = Vector2(text_w + 2.0, 18)
	x += text_w + 5.0
	if stars >= 0:
		for i in 3:
			SeedBox.pic(_sub, KitchenCard.star(i < stars), Rect2(x + i * 14.0, 2, 14, 14), "Star_%d" % i)
	if tag != "":
		var pill := HomeUi.patch(_sub, Rect2(x, 0, tag_w, 18), Color("f0d7a8"), 9)
		pill.name = "Have"
		HomeUi.text(pill, tag, Rect2(0, 0, tag_w, 18), 12, INK, INK, 0, "Text")


func _dress_units(units: Array, animate: bool) -> void:
	_clear(_row)
	_row.position = Vector2(5, 62)
	_row.size = Vector2(172, 58)
	var wide := minf(54.0, (172.0 - 4.0 * (units.size() - 1)) / maxf(1.0, units.size()))
	var x := (172.0 - wide * units.size() - 4.0 * (units.size() - 1)) / 2.0
	for i in units.size():
		var unit: Dictionary = units[i]
		var state := str(unit.state)
		var node := BagUi.plain_button(func() -> void: unit_pressed.emit(str(unit.get("id", ""))))
		node.name = "Ingredient_" + str(unit.id) if str(unit.get("id", "")) != "" else "Hole_%d" % i
		node.custom_minimum_size = Vector2.ZERO
		node.position = Vector2(x + i * (wide + 4.0), 0)
		node.size = Vector2(wide, 58)
		node.pivot_offset = node.size / 2.0
		node.set_meta("state", state)
		node.set_meta("ok", state == "ok")
		_row.add_child(node)
		var card := HomeUi.patch(node, Rect2(0, 0, wide, 58), Color.WHITE, 12)
		card.name = "Card"
		card.add_theme_stylebox_override("panel", {"ok": SeedBox._pill(Color(1, 1, 1, 0.75), 12, Color("d9b27c"), 2), "miss": SeedBox._pill(Color("ffe3da"), 12, Color("d8452b"), 3),
			"hole": SeedBox._pill(Color(1.0, 0.98, 0.94, 0.5), 12, Color(0.72, 0.54, 0.33, 0.55), 2)}[state])
		var art: Texture2D = unit.get("icon")
		if art != null:
			var pic := SeedBox.pic(node, art, Rect2(wide / 2.0 - 19.0, 3, 38, 35), "Picture")
			pic.texture_filter = UiKit.filter_for(art)
			if state != "ok":
				pic.modulate = Color(0, 0, 0, 0.34)
		elif state == "hole":
			HomeUi.text(node, "+", Rect2(0, 3, wide, 34), 28, Color("b98a55"), INK, 0, "Plus")
		if int(unit.need) > 1:
			HomeUi.text(node, "×%d" % int(unit.need), Rect2(3, 1, 22, 15), 12, SOFT, Color.WHITE, 3, "Need")
		var label := HomeUi.text(node, "", Rect2(-1, 38, wide + 2.0, 16), 13, {"ok": GREEN, "miss": RED, "hole": SOFT}[state], INK, 0, "Text")
		var words := str(unit.label)
		if HomeText.width_of(words, 12) > wide:  # "Peixe grande": duas linhas, com o desenho um pouco menor
			label.position = Vector2(-1, 26)
			label.size = Vector2(wide + 2.0, 30)
			if art != null:
				(node.get_node("Picture") as TextureRect).position.y = 1
				(node.get_node("Picture") as TextureRect).size.y = 26
			HomeText.fit(label, words, wide, [12] as Array[int], 2)
		else:
			HomeText.fit(label, words, wide, [13, 12] as Array[int], 1)
		if state == "ok" and bool(unit.get("mark", true)):
			SeedBox.pic(node, CookV2.tex("check"), Rect2(wide - 14.0, -4, 18, 18), "Check")
		elif state == "miss":
			var badge := HomeUi.patch(node, Rect2(wide - 15.0, -5, 19, 19), Color.WHITE, 10)
			badge.name = "Alert"
			badge.add_theme_stylebox_override("panel", SeedBox._pill(Color("e5482f"), 10, Color.WHITE, 2))
			HomeUi.text(badge, "!", Rect2(0, 0, 19, 18), 13, Color.WHITE, Color("a02a14"), 2, "Text")
		if animate and not Motion.reduced:
			var id := node.get_instance_id()  # o quadradinho pode ser trocado no meio da entrada
			_anim.run(id, 200, func(p: float) -> void:
				var alive := instance_from_id(id) as Control
				if alive != null:
					alive.scale = Vector2.ONE * lerpf(0.7, 1.0, p)
					alive.modulate.a = p, [0.3, 1.5, 0.5, 1.0], i * 50.0)


## Meio do quadradinho de um ingrediente, no espaço do pai.
func unit_point(id: String) -> Vector2:
	var node := _row.get_node_or_null("Ingredient_" + id) as Control
	return position + _row.position + node.position + node.size / 2.0 if node != null else position + BOX / 2.0


func _dress_button(button: Button, box: Rect2, text: String, kind: String, heart: bool) -> void:
	button.position = box.position
	button.size = box.size
	button.pivot_offset = box.size / 2.0
	button.set_meta("locked", kind == "off")
	button.set_meta("caption", text)
	(button.get_node("Art") as Plate).dress(KitchenFx.art(HomeUi.DIR + {"claim": "mission_claim", "go": "mission_go", "off": "step_go_locked"}[kind] + ".png"), box.size)
	var pic := button.get_node("Heart") as TextureRect
	pic.visible = heart
	pic.position = Vector2(box.size.x / 2.0 - 10.5, 4)
	pic.modulate = Color(1, 1, 1, 0.6) if kind == "off" else Color.WHITE
	var label := button.get_node("Text") as Label
	var sizes: Array[int] = [14, 13]
	if not heart:
		sizes = [19, 18, 17, 16, 15]
	var plan := HomeText.fit(label, text, box.size.x - 12.0, sizes, 1)
	label.theme = HomeUi.theme(int(plan.px), Color.WHITE, {"claim": Color("2f6a08"), "go": Color("8a3c02"), "off": Color("6b5f50")}[kind], 5)
	label.position = Vector2(0, 21) if heart else Vector2.ZERO
	label.size = Vector2(box.size.x, 19 if heart else box.size.y - 5.0)


func shake() -> void:
	Motion.shake(main_button)
