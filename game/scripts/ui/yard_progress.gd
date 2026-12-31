class_name YardProgress
extends Control
## A aba Progresso do caminho do quintal: quantas estrelas há em cada canto e o que cada brincadeira já deu para o Tiro
## usar (bolinhas, cestinhos e fantasias). Colorido = já é dele; sombra = falta. Só mostra: quem escolhe o que usar é o
## começo de cada brincadeira (`YardStart`).

const PLACES := ["place_yard", "garden_flowers", "place_river", "place_orchard"]
const GAMES: Array[Dictionary] = [
	{"id": "ball", "name": "Bolinhas"},
	{"id": "catch", "name": "Cestinhos"},
	{"id": "show", "name": "Fantasias do Show"},
]
const PAINTED := 4                # cantos já pintados no caminho
const SIDE := 14.0
const TOP := 28.0
const GAP := 9.0
const PLACE_HIGH := 66.0
const SHADOW := Color(0.24, 0.16, 0.12, 0.42)

var _game := "ball"               # a brincadeira escolhida em cima da estante
var _path: Dictionary
var _shelf: Control


## Monta tudo de novo com o que vale agora. `animate`: as coisas entram saltando (só ao abrir a aba).
func fill(path: Dictionary, animate: bool = false) -> void:
	_path = path
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	var back := Panel.new()
	back.name = "Back"
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", SeedBox._pill(Color("f3d9a4"), 24, Color("f3d9a4"), 0))
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var wide := size.x - SIDE * 2.0
	var shown: Array = []
	var place := Vector2((wide - GAP) / 2.0, PLACE_HIGH)
	for i in 4:
		shown.append(_place(path, i, Rect2(Vector2(SIDE + (i % 2) * (place.x + GAP), TOP + floorf(i / 2.0) * (place.y + GAP)), place)))
	var y := TOP + PLACE_HIGH * 2.0 + GAP * 2.0
	_shelf = YardPath._paper(self, Rect2(SIDE, y, wide, size.y - y - 16.0), 20, 2, "Shelf")
	_shelf.mouse_filter = Control.MOUSE_FILTER_PASS
	shown.append(_shelf)
	_fill_shelf(false)
	if animate and not Motion.reduced:
		for node: Control in shown:
			node.pivot_offset = node.size / 2.0
		Motion.stagger_in(shown, 0.045)


func _place(path: Dictionary, index: int, rect: Rect2) -> Control:
	var painted := index < PAINTED
	var card := YardPath._paper(self, rect, 16, 2, "Place_%d" % index)
	var icon := SeedBox.pic(card, YardPath._art(str(PLACES[index])), Rect2(7, 10, 46, 46), "Icon")
	var gate: Dictionary = path.gates[index]
	var title := HomeUi.text(card, str(gate.name), Rect2(57, 11 if painted else 14, rect.size.x - 62, 20), 14, YardPath.INK, YardPath.INK, 0, "PlaceName")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if not painted:
		icon.modulate = Color(1, 1, 1, 0.45)
		card.self_modulate = Color(1, 1, 1, 0.6)
		var soon := HomeUi.text(card, "Em breve", Rect2(57, 33, rect.size.x - 62, 18), 13, Color("8a6236"), YardPath.INK, 0, "Soon")
		soon.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		return card
	var have := 0
	var from := 0 if index == 0 else int(path.gates[index - 1].after) + 1
	for i in range(from, int(gate.after) + 1):
		have += int(path.stages[i].stars)
	SeedBox.pic(card, YardPath._art("star"), Rect2(56, 32, 24, 23), "Star")
	var count := HomeUi.text(card, "%d/%d" % [have, (int(gate.after) - from + 1) * 3], Rect2(84, 32, rect.size.x - 90, 22), 17, YardPath.INK, YardPath.INK, 0, "PlaceStars")
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return card


static func _items(id: String) -> Array:
	return GameState.ball_skins() if id == "ball" else GameState.rain_skins() if id == "catch" else GameState.show_hats()


## A estante: em cima as três brincadeiras (quanto já ganhou em cada uma), no meio as oito coisas da escolhida em duas
## tábuas e embaixo como se ganha a próxima, ou a que foi tocada.
func _fill_shelf(animate: bool) -> void:
	for child: Node in _shelf.get_children():
		_shelf.remove_child(child)
		child.queue_free()
	var wide := _shelf.size.x
	var each := (wide - 20.0 - 12.0) / 3.0
	for i in GAMES.size():
		_choice(GAMES[i], Rect2(10 + i * (each + 6.0), 10, each, 50))
	var list := _items(_game)
	for game: Dictionary in GAMES:
		if game.id == _game:
			HomeUi.text(_shelf, str(game.name), Rect2(10, 65, wide - 20, 22), 17, YardPath.INK, YardPath.INK, 0, "ShelfName")
	var row := (_shelf.size.y - 88.0 - 54.0) / 2.0
	var cell := (wide - 24.0) / 4.0
	var things: Array = []
	for line in 2:
		var board := Panel.new()
		board.name = "Board_%d" % line
		board.mouse_filter = Control.MOUSE_FILTER_IGNORE
		board.add_theme_stylebox_override("panel", SeedBox._pill(Color("c98850"), 5, Color("8a4a1e"), 1))
		board.position = Vector2(10, 88.0 + (line + 1) * row - 12.0)
		board.size = Vector2(wide - 20.0, 10)
		_shelf.add_child(board)
	for i in list.size():
		things.append(_item(list[i], Rect2(12 + (i % 4) * cell, 88.0 + floorf(i / 4.0) * row, cell, row - 9.0)))
	HomeUi.text(_shelf, "", Rect2(34, _shelf.size.y - 51, wide - 68, 20), 16, YardPath.INK, YardPath.INK, 0, "ItemName")
	HomeUi.text(_shelf, "", Rect2(34, _shelf.size.y - 31, wide - 68, 20), 14, Color("8a6236"), YardPath.INK, 0, "How")
	_tell("")
	if animate and not Motion.reduced:
		Motion.stagger_in(things, 0.03)


static func _picture(game: String, id: String, px: float) -> Control:
	var art: Control
	if game == "catch":
		art = YardRainUi.Basket.new(id, false, Vector2(px, px * 0.78))
		art.name = "Art"
	else:
		art = YardBallUi.picture(YardBallUi.ball(id) if game == "ball" else TrickGameUi._art("hat_" + id), px, "Art")
	art.size = art.custom_minimum_size
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return art


func _choice(game: Dictionary, rect: Rect2) -> void:
	var id := str(game.id)
	var on := id == _game
	var button := _button("Game_" + id, rect, _shelf)
	button.set_meta("selected", on)
	button.add_theme_stylebox_override("normal", SeedBox._pill(Color("ffe08a") if on else Color("fbe6bb"), 16, Color("f0a01c") if on else Color("c98850"), 3 if on else 2))
	for phase: String in ["hover", "pressed", "hover_pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(phase, button.get_theme_stylebox("normal"))
	var list := _items(id)
	var own := list.filter(func(one: Dictionary) -> bool: return bool(one.owned)).size()
	var art := _picture(id, {"ball": "red", "catch": "wicker", "show": "cowboy"}[id], 34.0)
	art.position = Vector2(8, (rect.size.y - art.size.y) / 2.0)
	button.add_child(art)
	HomeUi.text(button, "%d/%d" % [own, list.size()], Rect2(44, 0, rect.size.x - 50, rect.size.y - 1), 17, YardPath.INK, YardPath.INK, 0, "GameCount")
	button.pressed.connect(func() -> void:
		if _game == id:
			return
		_game = id
		Haptics.tap()
		_fill_shelf(true))


static func _button(node_name: String, rect: Rect2, parent: Control) -> Button:
	var button := Button.new()
	button.name = node_name
	button.focus_mode = Control.FOCUS_NONE
	for phase: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(phase, StyleBoxEmpty.new())
	button.position = rect.position
	button.size = rect.size
	parent.add_child(button)
	return button


func _item(item: Dictionary, rect: Rect2) -> Control:
	var button := _button("Won_" + str(item.id), rect, _shelf)
	button.set_meta("owned", bool(item.owned))
	var px := minf(rect.size.x - 6.0, rect.size.y - 12.0)
	var art := _picture(_game, str(item.id), px)
	art.position = Vector2((rect.size.x - art.size.x) / 2.0, rect.size.y - 2.0 - art.size.y)
	art.pivot_offset = Vector2(art.size.x / 2.0, art.size.y)
	if not bool(item.owned):
		art.modulate = SHADOW
	button.add_child(art)
	if bool(item.new):
		var flower := UiKit.spark(20)
		flower.name = "New"
		flower.position = Vector2(rect.size.x - 20.0, art.position.y - 6.0)
		flower.size = Vector2(20, 20)
		flower.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(flower)
	button.pressed.connect(func() -> void:
		_tell(str(item.id))
		if bool(item.owned):
			Haptics.tap()
			Motion.bounce(art)
		else:
			Motion.shake(art))
	button.pivot_offset = Vector2(rect.size.x / 2.0, rect.size.y)
	return button


## A linha de baixo: o que foi tocado ou, sem toque, o que está mais perto de ganhar.
func _tell(picked: String) -> void:
	var best := {}
	var near := -1.0
	for item: Dictionary in _items(_game):
		if str(item.id) == picked:
			best = item
			break
		var part := float(item.have) / maxf(1.0, float(item.need))
		if not bool(item.owned) and part > near:
			near = part
			best = item
	var title := _shelf.get_node("ItemName") as Label
	var how := _shelf.get_node("How") as Label
	title.text = "Tudo ganho!" if best.is_empty() else str(best.name)
	how.text = "" if best.is_empty() else "O Tiro já ganhou!" if bool(best.owned) else str(best.how_text)
