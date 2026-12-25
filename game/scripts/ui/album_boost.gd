class_name AlbumBoost
extends Control
## A parte de baixo da foto grande (`AlbumCard`). À esquerda, a estrela vazia no prato de madeira, com os materiais em
## volta: melhorar é enchê-la. À direita, o trevo da Sorte. Foto com as quatro estrelas: só a estrela cheia, brilhando.
## Aqui moram o desenho e o balanço parado; quem cobra e conduz a animação é a `AlbumCard`.
## Medidas do protótipo aprovado, numa área de 360 × 232 (`k` = escala).

const AREA := Vector2(360, 232)
const CUP := Vector2(120, 123)  ## o meio do prato da estrela
const LUCK := Vector2(298, 136)  ## o meio do prato do trevo
const ORBIT := 94.0
const BUBBLE := 50.0
const ANGLES := {1: [270.0], 2: [235.0, 305.0], 3: [207.0, 270.0, 333.0], 4: [190.0, 241.0, 299.0, 350.0]}

var k := 1.0
var cup: Cup
var clover: AlbumClover
var bubbles: Array[Button] = []
var ready_to_fill := false
var _label: Control
var _luck: Button
var _burst: TextureRect
var _homes: Array[Vector2] = []
var _clock := 0.0
var _still := false
var _spin := 0.0


## `step`: "" = tudo; "upgrade" ou "luck" = a aula, uma peça só e de presente. `acts`: `upgrade`, `luck` e `fetch(item)`.
func _init(photo: String, step: String, scale_by: float, acts: Dictionary) -> void:
	name = "UpgradePanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	k = scale_by
	size = AREA * k
	var cost := GameState.upgrade_cost(photo)
	set_meta("full", cost.is_empty())
	set_meta("step", step)
	if cost.is_empty():
		_complete()
		return
	if step != "luck": _star_side(cost, step != "", acts)
	if step != "upgrade": _luck_side(photo, step != "", acts)


func _pic(host: Control, file: String, rect: Rect2, node_name: String) -> TextureRect:
	var result := TextureRect.new()
	AlbumCard._dress(result, host, node_name, AlbumPage.art(file))
	result.position = rect.position * k
	result.size = rect.size * k
	result.pivot_offset = result.size / 2.0
	return result


# --- A estrela ------------------------------------------------------------------------------------------

func _star_side(cost: Dictionary, gift: bool, acts: Dictionary) -> void:
	var needs: Array = []
	if int(cost.coins) > 0: needs.append(["coins", int(cost.coins), GameState.coins])
	for item: String in cost.items:
		needs.append([item, int(cost.items[item]), GameState.inventory.count(item)])
	var lack := ""
	for need: Array in needs:
		if not gift and int(need[2]) < int(need[1]) and (lack == "" or lack == "coins"): lack = str(need[0])
	ready_to_fill = lack == ""
	var fetch: Callable = acts.fetch
	var button := AlbumCard.tap_button(acts.upgrade if ready_to_fill else fetch.bind(lack), "UpgradeButton" if ready_to_fill else "FetchButton", Vector2(136, 174) * k)
	button.position = (CUP - Vector2(68, 68)) * k
	button.pivot_offset = Vector2(68, 68) * k
	button.set_meta("missing", lack)
	add_child(button)
	_burst = _pic(button, "burst", Rect2(-28, -28, 192, 190), "Burst")
	_burst.modulate.a = 0.0
	_pic(button, "dish", Rect2(0, 0, 136, 136), "Dish")
	cup = Cup.new()
	var whole := AlbumPage.art("star").get_size()
	cup.size = Vector2(88.0, 88.0 * whole.y / whole.x) * k
	cup.position = Vector2(68, 66) * k - cup.size / 2.0
	cup.pivot_offset = cup.size * Vector2(0.5, 0.56)
	button.add_child(cup)
	_label = _tag(button, "boost_ok" if ready_to_fill else "boost_go", Rect2(8, 112, 120, 60))
	var words := "Melhorar" if lack == "" else ("Ganhar" if lack == "coins" else "Buscar")
	var ink := Color("2f6a08") if lack == "" else Color("8a3f00")
	if lack == "":
		HomeUi.text(_label, words, Rect2(0, 0, 120 * k, 56 * k), roundi(21.0 * k), Color.WHITE, ink, roundi(3.0 * k), "Caption")
	else:
		HomeUi.text(_label, words, Rect2(8 * k, 0, 74 * k, 56 * k), roundi(18.0 * k), Color.WHITE, ink, roundi(3.0 * k), "Caption")
		_icon(_label, lack, Vector2(95, 28.5), 26.0)
	var row := Control.new()
	row.name = "Costs"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	var angles: Array = ANGLES[clampi(needs.size(), 1, 4)]
	for i in mini(needs.size(), 4): _bubble(row, needs[i], CUP + Vector2.from_angle(deg_to_rad(angles[i])) * ORBIT, gift, fetch, i)


func _bubble(row: Control, need: Array, center: Vector2, gift: bool, fetch: Callable, index: int) -> void:
	var item := str(need[0])
	var short := not gift and int(need[2]) < int(need[1])
	var button := AlbumCard.tap_button(fetch.bind(item), "Cost_" + item, Vector2.ONE * BUBBLE * k)
	button.position = (center - Vector2.ONE * BUBBLE / 2.0) * k
	button.pivot_offset = button.size / 2.0
	button.set_meta("short", short)
	row.add_child(button)
	bubbles.append(button)
	_homes.append(button.position)
	_pic(button, "dish", Rect2(0, 0, BUBBLE, BUBBLE), "Disc")
	var icon := _icon(button, item, Vector2.ONE * BUBBLE / 2.0, 32.0)
	if short: icon.modulate.a = 0.45
	if gift:
		var done := TextureRect.new()
		AlbumCard._dress(done, button, "Given", load(HomeUi.DIR + "step_done.png") as Texture2D)
		done.size = Vector2.ONE * 23.0 * k
		done.position = Vector2(BUBBLE / 2.0 - 11.5, BUBBLE - 14.0) * k
	else:
		var value := "%d/%d" % [int(need[2]), int(need[1])] if short and item != "coins" else str(need[1])
		var wide := maxf(36.0, HomeText.width_of(value, 13) + 16.0)
		var pill := AlbumPage.panel(button, Rect2((BUBBLE - wide) / 2.0 * k, 38 * k, wide * k, 21 * k), Color("d1432c") if short else Color("4f8b22"), 10.5 * k, Color("fff3dc"), 2 * k, "Pill")
		HomeUi.text(pill, value, Rect2(Vector2.ZERO, pill.size), roundi(13.0 * k), Color.WHITE, Color.WHITE, 0, "Amount")
	if Motion.reduced: return
	button.scale = Vector2.ZERO
	var tween := button.create_tween()
	tween.tween_interval(0.14 + index * 0.08)
	tween.tween_property(button, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _icon(host: Control, item: String, center: Vector2, wide: float) -> TextureRect:
	var texture := load("res://assets/sprites/ui/missions/coin.png") as Texture2D if item == "coins" else QuestArt.item(item)
	var icon := TextureRect.new()
	AlbumCard._dress(icon, host, "Icon", texture)
	var pixel := UiKit.is_pixel(texture)
	icon.size = Vector2.ONE * (32.0 if pixel else wide * k)
	icon.position = (center * k - icon.size / 2.0).round()
	if pixel: icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return icon


func _tag(host: Control, file: String, rect: Rect2) -> Control:
	var tag := Control.new()
	tag.name = "Label"
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.position = rect.position * k
	tag.size = rect.size * k
	tag.pivot_offset = tag.size / 2.0
	host.add_child(tag)
	_pic(tag, file, Rect2(Vector2.ZERO, rect.size), "Art")
	return tag


# --- O trevo ----------------------------------------------------------------------------------------------

func _luck_side(photo: String, gift: bool, acts: Dictionary) -> void:
	var price := int(GameState.reroll_cost(photo).coins)
	_luck = AlbumCard.tap_button(acts.luck, "LuckButton", Vector2(108, 158) * k)
	_luck.position = (LUCK - Vector2(54, 74)) * k
	_luck.pivot_offset = Vector2(54, 74) * k
	_luck.set_meta("price", 0 if gift else price)
	add_child(_luck)
	HomeUi.text(_luck, "Sorte", Rect2(0, 0, 108 * k, 24 * k), roundi(20.0 * k), Color("4a6d12"), Color.WHITE, 0, "Name")
	_pic(_luck, "dish_luck", Rect2(4, 24, 100, 100), "Dish")
	clover = AlbumClover.new(57.0 * k)
	clover.position = Vector2(54, 74.5) * k - clover.pivot_offset
	_luck.add_child(clover)
	var tag := _tag(_luck, "tag", Rect2(9, 114, 90, 40))
	if gift:
		HomeUi.text(tag, "Grátis", Rect2(0, 0, 90 * k, 39 * k), roundi(17.0 * k), Color("5a2c12"), Color.WHITE, 0, "Price")
		return
	var words := HomeText.width_of(str(price), 18) + 2.0
	var from := (90.0 - words - 23.0) / 2.0
	HomeUi.text(tag, str(price), Rect2(from * k, 0, words * k, 39 * k), roundi(18.0 * k), Color("5a2c12") if GameState.coins >= price else Color("c8452f"), Color.WHITE, 0, "Price")
	_icon(tag, "coins", Vector2(from + words + 13.0, 20.0), 20.0).name = "Coin"


# --- Completa ---------------------------------------------------------------------------------------------

func _complete() -> void:
	_burst = _pic(self, "burst", Rect2(100, 4, 160, 158), "Burst")
	_spin = TAU / 16.0
	_pic(self, "star", Rect2(140, 45, 80, 76), "Star")
	HomeUi.text(self, "Foto completa!", Rect2(0, 158 * k, size.x, 32 * k), roundi(25.0 * k), Palette.WOOD_INK, Color.WHITE, 0, "Title")
	HomeUi.text(self, "Toque numa estrela para trocar o jeito dela.", Rect2(0, 190 * k, size.x, 22 * k), roundi(16.0 * k), Palette.WOOD_INK, Color.WHITE, 0, "Hint")


# --- O balanço parado e as mudanças -------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _burst != null and _spin > 0.0 and not Motion.reduced: _burst.rotation += delta * _spin
	if _still or Motion.reduced or not is_visible_in_tree(): return
	_clock += delta
	for i in bubbles.size():
		var fast := 1.5 if bool(bubbles[i].get_meta("short")) else 2.8
		bubbles[i].position.y = _homes[i].y - 2.5 * k * cos((_clock + i * 0.8) * TAU / fast)
	if cup != null and ready_to_fill: cup.scale = Vector2.ONE * (1.035 - 0.035 * cos(_clock * TAU / 1.6))
	if _label != null and ready_to_fill: _label.scale = Vector2.ONE * (1.03 - 0.03 * cos(_clock * TAU / 1.5))
	if clover != null: clover.rotation = deg_to_rad(-7.5 * cos(_clock * TAU / 3.6))


## A animação vai começar: tudo para, e saem o nome do botão e a peça que não foi tocada.
func hush(keep_luck := false) -> void:
	_still = true
	if cup != null: cup.scale = Vector2.ONE
	var leave: Array[Control] = []
	if not keep_luck:
		if _luck != null: leave.append(_luck)
		if _label != null: leave.append(_label)
	for node in leave:
		if Motion.reduced:
			node.scale = Vector2.ZERO
			continue
		node.create_tween().tween_property(node, "scale", Vector2.ZERO, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)


## A bolha ficou vazia: o material dela já saiu voando.
func spend(index: int) -> void:
	var bubble := bubbles[index]
	for child: Node in bubble.get_children():
		if child.name != &"Disc": (child as CanvasItem).visible = false
	bubble.modulate.a = 0.55
	bubble.scale = Vector2.ONE * 0.86


func glow(on: bool) -> void:
	_spin = TAU / 5.0 if on else 0.0
	_burst.create_tween().tween_property(_burst, "modulate:a", 1.0 if on else 0.0, 0.18)


## A estrela do prato: vazia, enchendo de baixo para cima (`fill` de 0 a 1).
class Cup extends Control:
	var fill := 0.0:
		set(value):
			fill = clampf(value, 0.0, 1.0)
			queue_redraw()
	var _empty := AlbumPage.art("star_off")
	var _full := AlbumPage.art("star")

	func _init() -> void:
		name = "Cup"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw() -> void:
		draw_texture_rect(_empty, Rect2(Vector2.ZERO, size), false)
		if fill <= 0.0: return
		var whole := _full.get_size()
		var top := 1.0 - fill
		draw_texture_rect_region(_full, Rect2(0, size.y * top, size.x, size.y * fill), Rect2(0, whole.y * top, whole.x, whole.y * fill))
