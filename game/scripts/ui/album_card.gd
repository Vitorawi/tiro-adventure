class_name AlbumCard
extends Control
## A foto grande do Álbum (`AlbumBook`): revelar com o dedo, ver de perto (inclina com o arrasto) e pôr estrelas.
## Uma coisa por vez: enquanto a foto se revela só há a foto; depois das estrelas ela volta para a página. Aberta de
## novo, embaixo fica um painel só: o que a próxima estrela pede e um botão (Melhorar, ou Buscar o que falta), com a
## Sorte ao lado. Quem cobra, sorteia e guarda é o `GameState`.
## Medidas do protótipo aprovado (`build/album_prototipo`), numa coluna de 360.

signal revealed(id: String)  ## a foto foi revelada e já pode voar para a página
signal closed

const DIR := "res://assets/sprites/ui/album/book/"
const LEVELS := ["", "Comum", "Brilhante", "Rara", "Holográfica"]
const TILT := preload("res://assets/shaders/card_tilt.gdshader")
const SURFACE_MARGIN := 1.3
const MAX_STAGE := 640
const SLOP := 9.0
## A janela da foto dentro da polaroide (fração do lado).
const WINDOW := Rect2(0.068, 0.068, 0.864, 0.728)
const MASK := Vector2i(128, 108)
const BRUSH := 20
const REACH := 0.114  ## raio, em fração da largura, que conta como revelado
const ENOUGH := 66  ## dos 120 pedacinhos da foto
const FILM_CODE := "shader_type canvas_item;
uniform sampler2D mask : filter_linear, repeat_disable;
void fragment() {
	COLOR.a *= 1.0 - texture(mask, UV).r;
}"
const MILESTONES := {"styles": "Foto completa!", "rare": "%s fotos raras!", "holo": "A primeira holográfica!"}

static var _brush: Image

var id := ""
var mode := ""  ## "", "reveal", "card" ou "leaving"
var busy := false
var lesson := false
var k := 1.0
var _left := 0.0
var _high := 780.0
var _run := 0
var _anim := HomeAnim.new()
var _dark := TextureRect.new()
var _rays := TextureRect.new()
var _big := Control.new()
var _shadow: Panel
var _surface := TextureRect.new()
var _paint := ShaderMaterial.new()
var _film := TextureRect.new()
var _verso := TextureRect.new()
var _stage: SubViewport
var _stars := Control.new()
var _word: Label
var _panel: Control
var _close: Button
var _pin: Button
var _fx := Control.new()
var _hand := GuideHand.new()
var _level := 0
var _tilt := Vector2.ZERO
var _spin := 0.0
var _mask: Image
var _mask_texture: ImageTexture
var _hits: Dictionary = {}
var _scratching := false
var _last := Vector2.INF
var _press := Vector2.INF
var _moved := false
var _hold: Tween
var _rolled := {}
var _won: Array = []


func _init() -> void:
	name = "AlbumCard"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visible = false
	add_child(_anim)
	var honey := Gradient.new()
	honey.offsets = PackedFloat32Array([0.0, 0.46, 1.0])
	honey.colors = PackedColorArray([Color("fff0c4"), Color("ffcf7a"), Color("eb9f4c")])
	var glow := GradientTexture2D.new()
	glow.gradient = honey
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.34)
	glow.fill_to = Vector2(0.5, 1.02)
	_dress(_dark, self, "Honey", glow)
	_dark.stretch_mode = TextureRect.STRETCH_SCALE
	_dress(_rays, self, "Rays", load("res://assets/sprites/ui/missions/rays.png") as Texture2D)
	_big.name = "BigPhoto"
	_big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_big)
	_paint.shader = TILT
	_paint.set_shader_parameter("max_yaw", 8.0 if Motion.reduced else 20.0)
	_paint.set_shader_parameter("max_pitch", 4.0 if Motion.reduced else 12.0)
	_dress(_surface, _big, "CardSurface", null)
	_surface.stretch_mode = TextureRect.STRETCH_SCALE
	_surface.material = _paint
	_dress(_film, _big, "Film", AlbumPage.art("film"))
	_film.stretch_mode = TextureRect.STRETCH_SCALE
	var film_paint := ShaderMaterial.new()
	var film_shader := Shader.new()
	film_shader.code = FILM_CODE
	film_paint.shader = film_shader
	_film.material = film_paint
	_dress(_verso, _big, "CardBack", load("res://assets/sprites/ui/album/card_back.png") as Texture2D)
	_stars.name = "Stars"
	_stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stars)
	_fx.name = "Effects"
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE


static func _dress(node: TextureRect, host: Control, node_name: String, texture: Texture2D) -> void:
	node.name = node_name
	node.texture = texture
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(node)


func _ready() -> void:
	Events.photo_rolled.connect(func(photo: String, result: Dictionary) -> void:
		if photo == id: _rolled = result)
	Events.album_milestone.connect(func(kind: String, key: String) -> void: _won.append([kind, key]))


func _process(delta: float) -> void:
	if _rays.visible and not Motion.reduced:
		_rays.rotation += delta * TAU / 24.0


# --- Montagem ---------------------------------------------------------------------------------------

func at(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(_left + x * k, y * k, w * k, h * k)


## Arruma tudo para a área do Álbum (`left` = começo da coluna de 360).
func fit(area: Vector2, scale_by: float, left: float) -> void:
	k = scale_by
	_left = left
	_high = area.y / k
	_dark.position = Vector2.ZERO
	_dark.size = area
	var s := side()
	var rect := at(180.0 - s / 2.0, 58, s, s)
	_big.position = rect.position
	_big.size = rect.size
	_big.pivot_offset = rect.size / 2.0
	_rays.size = Vector2.ONE * 640.0 * k
	_rays.position = rect.get_center() - _rays.size / 2.0
	_rays.pivot_offset = _rays.size / 2.0
	if _shadow == null:
		_shadow = AlbumPage.panel(_big, Rect2(), Color(0.4, 0.18, 0.03, 0.3), 14.0 * k, Color(), 0.0, "Shadow")
		(_shadow.get_theme_stylebox("panel") as StyleBoxFlat).anti_aliasing_size = 9.0
		_big.move_child(_shadow, 0)
	_shadow.position = rect.size * Vector2(0.03, 0.05)
	_shadow.size = rect.size * Vector2(0.95, 0.98)
	_surface.size = rect.size * SURFACE_MARGIN
	_surface.position = (rect.size - _surface.size) / 2.0
	_paint.set_shader_parameter("card_px", rect.size.x)
	_paint.set_shader_parameter("surface_px", _surface.size)
	_film.position = WINDOW.position * rect.size
	_film.size = WINDOW.size * rect.size
	_verso.size = rect.size
	_stars.position = at(0, 58.0 + s + 6.0, 0, 0).position
	if _word == null:
		_word = HomeUi.text(self, "", Rect2(), roundi(29.0 * k), Color.WHITE, Color("6a3214"), roundi(7.0 * k), "LevelWord")
		add_child(_fx)
		_close = _round_button("CloseCard")
		_close.pressed.connect(close)
		_pin = _cover_button()
		add_child(_hand)
	var word := at(0, 58.0 + s + 70.0, 360, 40)
	_word.position = word.position
	_word.size = word.size
	_word.pivot_offset = word.size / 2.0
	_close.position = at(308, 4, 0, 0).position
	_pin.position = at(8, 6, 0, 0).position


func side() -> float:
	return minf(312.0, _high - 348.0)


func _round_button(node_name: String) -> Button:
	var button := BagUi.plain_button(func() -> void: pass)
	button.name = node_name
	button.size = Vector2.ONE * 48.0 * k
	CookV2.contained(button, "close", button.size / 2.0, 40.0 * k, "Art")
	Motion.press(button)
	add_child(button)
	return button


## "Capa": a foto escolhida mora na primeira página e no botão do Álbum.
func _cover_button() -> Button:
	var button := BagUi.plain_button(_choose_cover)
	button.name = "CoverButton"
	button.size = Vector2(124, 48) * k
	var pin := TextureRect.new()
	_dress(pin, button, "Pin", AlbumPage.art("pin"))
	pin.size = Vector2(42, 46) * k
	pin.position = Vector2(2, 0) * k
	pin.pivot_offset = pin.size / 2.0
	var label := HomeUi.text(button, "Capa", Rect2(50 * k, 0, 74 * k, 46 * k), roundi(16.0 * k), Color("5a2c12"), Color.WHITE, 0, "Caption")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	add_child(button)
	return button


func _sync_cover() -> void:
	var on := id in GameState.featured_photos()
	var pin := _pin.get_node("Pin") as TextureRect
	pin.modulate = Color.WHITE if on else Color(0.82, 0.76, 0.7, 0.8)
	pin.scale = Vector2.ONE * (1.12 if on else 1.0)
	pin.rotation_degrees = -6.0 if on else 0.0
	(_pin.get_node("Caption") as Label).text = "Na capa" if on else "Capa"
	_pin.set_meta("on", on)


func _choose_cover() -> void:
	if busy or GameState.feature_photo(id) != "": return
	_sync_cover()
	Haptics.tap()
	Motion.bounce(_pin.get_node("Pin"))


## (Re)desenha a polaroide do nível `level` no SubViewport. `words` = com título e data.
func _face(level: int, words := true, frame := 0) -> void:
	_level = level
	if _stage != null:
		_stage.queue_free()
		remove_child(_stage)
	var px := mini(roundi(_big.size.x * 2.0), MAX_STAGE)
	_stage = SubViewport.new()
	_stage.name = "CardStage"
	_stage.size = Vector2i(px, px)
	_stage.transparent_bg = true
	_stage.gui_disable_input = true
	_stage.disable_3d = true
	add_child(_stage)
	var card := PhotoCard.make(id, float(px), {"level": level, "effects": true, "tilt": _tilt})
	_stage.add_child(card)
	if frame > 0:
		(card.find_child("CardFrame", true, false) as TextureRect).texture = load(PhotoCard.FRAMES_DIR + "frame_%d.png" % frame) as Texture2D
	if words:
		var info := GameState.photo_info(id)
		var title := HomeUi.text(card, str(Database.photo(id).title), Rect2(0, px * 0.8, px, px * 0.075), roundi(px * 0.0625), Palette.WOOD_INK, Palette.WOOD_INK, 0, "PhotoTitle")
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		HomeUi.text(card, _date(info), Rect2(0, px * 0.876, px, px * 0.055), roundi(px * 0.0417), Color("96643a"), Color.WHITE, 0, "PhotoDate")
	_surface.texture = _stage.get_texture()
	_sync_foil()


## "25 de dezembro · Filhotinho"
static func _date(info: Dictionary) -> String:
	var parts := Time.get_datetime_dict_from_unix_time(GameState._local_time(float(info.get("at", 0.0))))
	var text := "%d de %s" % [int(parts.day), PhotoCard.MONTHS[int(parts.month) - 1]]
	for phase: Dictionary in Database.growth.phases:
		if str(phase.id) == str(info.get("phase", "")): return text + " · " + str(phase.name)
	return text


func _foil() -> ShaderMaterial:
	var foil := _stage.find_child("CardFoil", true, false) as Control if _stage != null else null
	return foil.material as ShaderMaterial if foil != null else null


## O brilho dos níveis 3 e 4 anda sozinho; nos outros a carta só se redesenha quando muda.
func _sync_foil() -> void:
	var foil := _foil()
	if foil != null: foil.set_shader_parameter("tilt", _tilt)
	_stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS if foil != null and not Motion.reduced else SubViewport.UPDATE_ONCE


func _set_tilt(value: Vector2) -> void:
	_tilt = value
	_paint.set_shader_parameter("tilt", value)
	var foil := _foil()
	if foil != null: foil.set_shader_parameter("tilt", value)


func _let_go() -> void:
	var from := _tilt
	_anim.run(&"tilt", 450, func(p: float) -> void: _set_tilt(from * (1.0 - p)), [0.3, 1.7, 0.5, 1.0])


## As quatro estrelas embaixo da foto. Tocar numa que ela já tem mostra a foto daquele jeito.
func _star_row(have: int, seen: int) -> void:
	for child in _stars.get_children():
		_stars.remove_child(child)
		child.queue_free()
	for i in range(1, 5):
		var button := BagUi.plain_button(_see.bind(i))
		button.name = "Star_%d" % i
		button.size = Vector2(58, 60) * k
		button.position = Vector2(180.0 + (i - 2.5) * 60.0 - 29.0, 0) * k
		button.set_meta("has", i <= have)
		_stars.add_child(button)
		for on: bool in [false, true]:
			var star := TextureRect.new()
			_dress(star, button, "On" if on else "Off", AlbumPage.art("star" if on else "star_off"))
			star.size = Vector2.ONE * 50.0 * k
			star.position = Vector2(4, 3) * k
			star.pivot_offset = star.size / 2.0
			star.visible = not on or i <= have
		AlbumPage.panel(button, Rect2(20 * k, 55 * k, 18 * k, 6 * k), Color("7a3d18"), 3 * k, Color(), 0.0, "Seen").visible = i == seen


func _star(index: int) -> Control:
	return _stars.get_node("Star_%d" % index) as Control


func _light_star(index: int) -> void:
	var button := _star(index)
	button.set_meta("has", true)
	var star := button.get_node("On") as Control
	star.visible = true
	_anim.run("star%d" % index, 420, func(p: float) -> void: star.scale = Vector2.ONE * lerpf(0.3, 1.0, p), [0.3, 1.9, 0.5, 1.0])
	sparks(button.global_position + button.size / 2.0, 8, 44.0)
	Haptics.tap()


func _mark_seen(level: int) -> void:
	for i in range(1, 5):
		(_star(i).get_node("Seen") as Control).visible = i == level


func _see(level: int) -> void:
	if busy or mode != "card": return
	if level > GameState.photo_rarity(id):
		Motion.bounce(_star(level).get_node("Off"))
		return
	GameState.set_photo_variant(id, level)
	_face(level)
	_mark_seen(level)
	_pop(_big, 1.03)


# --- O painel da próxima estrela ----------------------------------------------------------------------

func _build_panel() -> void:
	if _panel != null:
		remove_child(_panel)
		_panel.queue_free()
	_panel = Control.new()
	_panel.name = "UpgradePanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var rect := at(10, _high - 206.0, 340, 192)
	_panel.position = rect.position
	_panel.size = rect.size
	add_child(_panel)
	move_child(_panel, _word.get_index())
	var cost := GameState.upgrade_cost(id)
	var free := GameState.photo_upgrade_free(id)
	var balloon := NinePatchRect.new()
	balloon.name = "Balloon"
	balloon.texture = HomeUi.tex("nova_strip_gold" if cost.is_empty() or free else "nova_strip")
	for edge: String in ["left", "right", "top", "bottom"]:
		balloon.set("patch_margin_" + edge, SpeakerStrip.BALLOON_MARGIN)
	balloon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	balloon.scale = Vector2.ONE / 3.0
	balloon.position = -Vector2.ONE * SpeakerStrip.BALLOON_PAD
	balloon.size = (rect.size + Vector2.ONE * SpeakerStrip.BALLOON_PAD * 2.0) * 3.0
	_panel.add_child(balloon)
	_panel.set_meta("full", cost.is_empty())
	if cost.is_empty():
		HomeUi.text(_panel, "Foto completa!", Rect2(0, 44 * k, 340 * k, 34 * k), roundi(26.0 * k), Palette.WOOD_INK, Color.WHITE, 0, "Title")
		HomeUi.text(_panel, "Toque numa estrela para mudar\ncomo ela aparece no Álbum.", Rect2(0, 84 * k, 340 * k, 46 * k), roundi(16.0 * k), Palette.WOOD_INK, Color.WHITE, 0, "Hint")
		return
	HomeUi.text(_panel, "Presente da Laís!" if free else "Próxima estrela", Rect2(0, 12 * k, 340 * k, 28 * k), roundi(21.0 * k), Palette.WOOD_INK, Color.WHITE, 0, "Title")
	var row := Control.new()
	row.name = "Costs"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(row)
	var needs: Array = []
	if int(cost.coins) > 0: needs.append(["coins", int(cost.coins), GameState.coins])
	for item: String in cost.items:
		needs.append([item, int(cost.items[item]), GameState.inventory.count(item)])
	var lack := ""
	for i in needs.size():
		var x := 170.0 + (i - (needs.size() - 1) / 2.0) * 68.0 - 30.0
		var short: bool = not free and int(needs[i][2]) < int(needs[i][1])
		if short and (lack == "" or lack == "coins"): lack = str(needs[i][0])
		_cost(row, str(needs[i][0]), int(needs[i][1]), int(needs[i][2]), short, Rect2(x * k, 46 * k, 60 * k, 66 * k), free)
	var words := "Melhorar"
	if lack == "coins": words = "Ganhar moedas"
	elif lack != "": words = "Buscar " + str(Database.items[lack].name).to_lower()
	var action := MissionUi.button("claim" if lack == "" else "go", words, _upgrade if lack == "" else _fetch.bind(lack), 186.0 * k, roundi((21.0 if words.length() < 10 else (18.0 if words.length() < 15 else 15.0)) * k))
	action.name = "UpgradeButton" if lack == "" else "FetchButton"
	action.set_meta("missing", lack)
	_panel.add_child(action)
	action.custom_minimum_size = Vector2(186, 50) * k
	action.position = Vector2((36.0 if not free else 77.0) * k, 126 * k)
	action.size = action.custom_minimum_size
	if not free: _luck_button()


func _cost(row: Control, item: String, need: int, have: int, short: bool, rect: Rect2, free: bool) -> void:
	var button := BagUi.plain_button(func() -> void:
		if not busy: _fetch(item))
	button.name = "Cost_" + item
	button.position = rect.position
	button.size = rect.size
	button.set_meta("short", short)
	row.add_child(button)
	AlbumPage.panel(button, Rect2(4 * k, 0, 52 * k, 52 * k), Color("f3e0bb"), 26 * k, Color("dcbf92"), 2 * k, "Disc")
	var texture := load("res://assets/sprites/ui/missions/coin.png") as Texture2D if item == "coins" else QuestArt.item(item)
	var icon := TextureRect.new()
	_dress(icon, button, "Icon", texture)
	var pixel := UiKit.is_pixel(texture)
	var wide := 32.0 if pixel else 38.0 * k
	icon.size = Vector2.ONE * wide
	icon.position = Vector2(30.0, 26.0) * k - icon.size / 2.0
	if pixel: icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if short: icon.modulate.a = 0.55
	var value := "%d/%d" % [have, need] if short and item != "coins" else str(need)
	var pill_w := maxf(40.0, HomeText.width_of(value, 13) + 16.0) * k
	var pill := AlbumPage.panel(button, Rect2(30 * k - pill_w / 2.0, 46 * k, pill_w, 20 * k), Color("c8452f") if short else Color("4f8b22"), 10 * k, Color(), 0.0, "Pill")
	HomeUi.text(pill, value, Rect2(Vector2.ZERO, pill.size), roundi(13.0 * k), Color.WHITE, Color.WHITE, 0, "Amount")
	if free:
		var line := AlbumPage.panel(button, Rect2(8 * k, 54 * k, 44 * k, 3 * k), Color("e2503d"), 1.5 * k, Color(), 0.0, "Strike")
		line.pivot_offset = line.size / 2.0
		line.rotation_degrees = -8.0


func _luck_button() -> void:
	var price := int(GameState.reroll_cost(id).coins)
	var button := BagUi.plain_button(_luck)
	button.name = "LuckButton"
	button.position = Vector2(242, 112) * k
	button.size = Vector2(74, 74) * k
	button.set_meta("price", price)
	_panel.add_child(button)
	AlbumPage.panel(button, Rect2(9 * k, 0, 56 * k, 56 * k), Color("fff1cf"), 28 * k, Color("6a3214"), 3 * k, "Disc")
	var clover := TextureRect.new()
	_dress(clover, button, "Clover", AlbumPage.art("clover"))
	clover.size = Vector2.ONE * 38.0 * k
	clover.position = Vector2(18, 8) * k
	var words := "Sorte %d" % price
	var pill_w := (HomeText.width_of(words, 13) + 38.0) * k
	var pill := AlbumPage.panel(button, Rect2(37 * k - pill_w / 2.0, 50 * k, pill_w, 22 * k), Color("5a2c12") if GameState.coins >= price else Color("a5563f"), 11 * k, Color(), 0.0, "Pill")
	HomeUi.text(pill, words, Rect2(7 * k, 0, pill_w - 31 * k, 22 * k), roundi(13.0 * k), Color("fff3dc"), Color.WHITE, 0, "Price")
	var coin := TextureRect.new()
	_dress(coin, pill, "Coin", load("res://assets/sprites/ui/missions/coin.png") as Texture2D)
	coin.size = Vector2.ONE * 15.0 * k
	coin.position = Vector2(pill_w - 21 * k, 3.5 * k)
	Motion.press(button)


## O que falta: o "Como fazer" do material abre por cima; o Ir dele leva até lá e fecha o Álbum.
func _fetch(item: String) -> void:
	if busy: return
	if item == "coins":
		Places.go(Places.goal_target({"type": "coins"}))
	else:
		TaskHelp.open("item", item)


func _slide_panel(up: bool) -> void:
	if _panel == null: return
	var home := at(10, _high - 206.0, 0, 0).position.y
	var from := _panel.position.y
	_panel.visible = true
	var target := home if up else home + 240.0 * k
	_anim.run(&"panel", 340 if up else 200, func(p: float) -> void: _panel.position.y = lerpf(from, target, p), [0.3, 1.25, 0.5, 1.0] if up else HomeAnim.EASE_IN, 0.0,
		func() -> void: _panel.visible = up)


## O estado mudou com a carta aberta (veio material, moeda): só o painel se refaz.
func refresh() -> void:
	if mode == "card" and not busy: _build_panel()


# --- Abrir e fechar -----------------------------------------------------------------------------------

## Mostra a foto já revelada, vinda da página (`from` = lugar dela na tela).
func open_photo(photo: String, from := Rect2()) -> void:
	_run += 1
	id = photo
	mode = "card"
	busy = false
	_won.clear()
	if photo == GameState.album_lesson_photo() and GameState.album_more_ready(): GameState.advance_album_more(4)
	GameState.open_album_photo(photo)
	_film.visible = false
	_verso.visible = false
	_set_tilt(Vector2.ZERO)
	_face(GameState.photo_shown_rarity(id))
	_star_row(GameState.photo_rarity(id), _level)
	_stars.visible = true
	_word.visible = false
	_rays.visible = false
	_close.visible = true
	_pin.visible = true
	_sync_cover()
	_build_panel()
	_panel.position.y += 240.0 * k
	_slide_panel(true)
	_show()
	if from.size.x > 0.0: _fly_in(from, 0.0, 340)
	if GameState.photo_upgrade_free(id):
		_hand.tap(func() -> Vector2: return _middle(_panel.get_node_or_null("UpgradeButton") as Control))


func _show() -> void:
	visible = true
	_big.visible = true
	_big.modulate.a = 1.0
	_big.scale = Vector2.ONE
	_big.rotation = 0.0
	_big.position = at(180.0 - side() / 2.0, 58, 0, 0).position
	_dark.modulate.a = 1.0
	_anim.run(&"dark", 180, func(p: float) -> void: _dark.modulate.a = p)


func _fly_in(from: Rect2, turn: float, ms: float) -> void:
	var home := _big.position
	var start := from.get_center() - global_position - _big.size / 2.0
	var small := from.size.x / _big.size.x
	_anim.run(&"big", ms, func(p: float) -> void:
		_big.position = start.lerp(home, p)
		_big.scale = Vector2.ONE * lerpf(small, 1.0, p)
		_big.rotation_degrees = lerpf(turn, 0.0, p), [0.3, 1.15, 0.4, 1.0])


func close() -> void:
	if mode in ["", "leaving"] or busy or lesson: return
	drop()
	closed.emit()


## Some já, sem esperar nada (o Álbum fechou ou a foto chegou na página).
func drop() -> void:
	_run += 1
	mode = ""
	busy = false
	_scratching = false
	_hand.rest()
	visible = false
	for key: Variant in [&"big", &"dark", &"panel", &"tilt", &"word", &"film"]: _anim.stop(key)
	if _stage != null:
		remove_child(_stage)
		_stage.queue_free()
		_stage = null


## A foto revelada voa até o lugar dela na página (`to` na tela, `turn` = inclinação).
func land(to: Rect2, turn: float) -> void:
	mode = "leaving"
	_rays.visible = false
	_word.visible = false
	_stars.visible = false
	var home := _big.position
	var end := to.get_center() - global_position - _big.size / 2.0
	var small := to.size.x / _big.size.x
	_anim.run(&"dark", 380, func(p: float) -> void: _dark.modulate.a = 1.0 - p)
	_anim.run(&"big", 520, func(p: float) -> void:
		_big.position = home.lerp(end, p) - Vector2(0, 30.0 * k * sin(p * PI))
		_big.scale = Vector2.ONE * lerpf(1.0, small, p)
		_big.rotation_degrees = 4.0 * sin(p * PI) + turn * p, [0.45, 0.05, 0.3, 1.0])
	await _pause(520.0)


# --- Revelar com o dedo -------------------------------------------------------------------------------

## A foto nova sai da página coberta pelo filme; o dedo passa e ela aparece.
func reveal(photo: String, from: Rect2, in_lesson := false) -> void:
	_run += 1
	var run := _run
	id = photo
	mode = "reveal"
	lesson = in_lesson
	busy = true
	_won.clear()
	_set_tilt(Vector2.ZERO)
	for level in range(1, 5): AlbumArt.request(PhotoCard.art_resource_path(id, level), _nothing)
	_face(maxi(1, GameState.photo_shown_rarity(id)), false, 1)
	_star_row(0, 0)
	_stars.visible = false
	_word.visible = false
	_rays.visible = false
	_verso.visible = false
	_pin.visible = false
	_close.visible = not in_lesson
	if _panel != null: _panel.visible = false
	_new_film()
	_show()
	_fly_in(from, -3.0, 420)
	await _pause(420.0)
	if run != _run: return
	busy = false
	_scratching = true
	if in_lesson or GameState.progress.stat("photo_opens") < 2: _show_rub()


static func _nothing(_texture: Texture2D) -> void:
	pass


func _show_rub() -> void:
	var middle := _film.get_global_rect().get_center()
	_hand.pat(middle, _film.size.x * 0.3, 0.3)


func _new_film() -> void:
	_mask = Image.create_empty(MASK.x, MASK.y, false, Image.FORMAT_RGBA8)
	_mask.fill(Color.BLACK)
	_mask_texture = ImageTexture.create_from_image(_mask)
	(_film.material as ShaderMaterial).set_shader_parameter("mask", _mask_texture)
	_hits.clear()
	_last = Vector2.INF
	_film.modulate.a = 1.0
	_film.visible = true


static func _brush_image() -> Image:
	if _brush == null:
		_brush = Image.create_empty(BRUSH * 2, BRUSH * 2, false, Image.FORMAT_RGBA8)
		for y in BRUSH * 2:
			for x in BRUSH * 2:
				var far := Vector2(x + 0.5, y + 0.5).distance_to(Vector2.ONE * BRUSH) / BRUSH
				_brush.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - (far - 0.35) / 0.65, 0.0, 1.0)))
	return _brush


## Passa o dedo em `point` (tela). Público para os testes.
func scratch(point: Vector2) -> void:
	if not _scratching: return
	var here := (point - _film.global_position) / _film.size
	var from := _last if _last.is_finite() else here
	var steps := maxi(1, ceili((here - from).length() * 36.0))
	var brush := _brush_image()
	for i in range(1, steps + 1):
		var spot := from.lerp(here, float(i) / steps)
		_mask.blend_rect(brush, Rect2i(Vector2i.ZERO, brush.get_size()), Vector2i(spot * Vector2(MASK)) - Vector2i.ONE * BRUSH)
		for j in 120:
			var cell := Vector2((j % 12 + 0.5) / 12.0, (floorf(j / 12.0) + 0.5) / 10.0)
			if ((cell - spot) * Vector2(1.0, _film.size.y / _film.size.x)).length() < REACH: _hits[j] = true
	_last = here
	_mask_texture.update(_mask)
	if _hits.size() > ENOUGH: _develop()


func _develop() -> void:
	_scratching = false
	_hand.rest()
	var run := _run
	busy = true
	_close.visible = false
	_rolled = {}
	var before := GameState.photo_rarity(id)
	var error := GameState.open_photo_card(id)
	if error != "":
		busy = false
		lesson = false
		drop()
		closed.emit()
		return
	GameState.mark_photo_seen(id)
	var level := int(_rolled.get("rolled", GameState.photo_rarity(id)))
	var better := level > before
	_anim.run(&"film", 260, func(p: float) -> void: _film.modulate.a = 1.0 - p, HomeAnim.EASE_OUT, 0.0, func() -> void: _film.visible = false)
	await _pause(120.0)
	if run != _run: return
	flash(0.85)
	_face(level)
	_pop(_big, 1.07)
	Haptics.success()
	_rays.visible = level > 1
	if level >= 3: confetti(_fx, size, 44 if level == 4 else 24, k)
	_star_row(0, 0)
	_stars.visible = true
	await _pause(240.0)
	for i in range(1, level + 1):
		if run != _run: return
		_light_star(i)
		await _pause(190.0)
	if run != _run: return
	if not better: _say("Essa você já tinha!")
	elif level > 1: _say(LEVELS[level] + "!")
	if lesson: get_parent().call("lesson_shown")
	await _wait_tap(2000.0 if lesson else 1500.0)
	if run != _run: return
	await _celebrate(run)
	if run != _run: return
	revealed.emit(id)


# --- Melhorar e Sorte ---------------------------------------------------------------------------------

func _upgrade() -> void:
	if busy or mode != "card" or GameState.upgrade_photo_error(id) != "": return
	_run += 1
	var run := _run
	busy = true
	_hand.rest()
	_close.visible = false
	var free := GameState.photo_upgrade_free(id)
	var middle := _big.global_position + _big.size * Vector2(0.5, 0.45)
	var costs := _panel.get_node("Costs").get_children()
	for i in costs.size():
		var icon := costs[i].get_node("Icon") as TextureRect
		icon.self_modulate.a = 0.0
		_throw(icon, middle, 480.0 + i * 110.0, 30.0 * k * (1.0 if i % 2 == 1 else -1.0))
	await _pause(420.0 + costs.size() * 110.0)
	if run != _run: return
	_anim.run(&"shake", 380, func(p: float) -> void:
		var x := float(HomeAnim.keys([0.0, 0.14, 0.28, 0.43, 0.57, 0.71, 0.86, 1.0], [0.0, -3.0, 3.0, -4.0, 4.0, -3.0, 3.0, 0.0], p)) * k
		_big.position.x = at(180.0 - side() / 2.0, 0, 0, 0).position.x + x
		_big.rotation_degrees = x * 0.4, HomeAnim.LINEAR)
	await _pause(360.0)
	if run != _run: return
	if GameState.upgrade_photo(id) != "":
		_settle()
		return
	if free: GameState.finish_album_more()
	await _grown(run, GameState.photo_rarity(id) - 1)


## A foto subiu de `before` para o nível de agora: clarão, estrelas novas e o nome do nível.
func _grown(run: int, before: int) -> void:
	var level := GameState.photo_rarity(id)
	GameState.set_photo_variant(id, level)
	flash(0.95)
	_face(level)
	_pop(_big, 1.12)
	_rays.visible = true
	Haptics.big()
	if level >= 3: confetti(_fx, size, 44 if level == 4 else 22, k)
	_slide_panel(false)
	_mark_seen(level)
	for i in range(before + 1, level + 1):
		await _pause(200.0)
		if run != _run: return
		_light_star(i)
	_say(LEVELS[level] + "!")
	await _wait_tap(1500.0)
	if run != _run: return
	await _celebrate(run)
	if run == _run: _settle()


## Sorte: a foto gira e pode voltar com mais estrelas. Nunca perde nenhuma.
func _luck() -> void:
	if busy or mode != "card": return
	var price := int(GameState.reroll_cost(id).coins)
	if GameState.reroll_photo_error(id) != "":
		Motion.shake(_panel.get_node("LuckButton") as CanvasItem)
		_tell("Faltam %d moedas" % maxi(1, price - GameState.coins))
		return
	_run += 1
	var run := _run
	busy = true
	_close.visible = false
	_slide_panel(false)
	var before := GameState.photo_rarity(id)
	if GameState.reroll_photo(id) != "":
		_settle()
		return
	for i in 5:
		var ms: float = [130.0, 110.0, 110.0, 140.0, 200.0][i]
		_anim.run(&"flip", ms, func(p: float) -> void: _big.scale.x = 1.0 - p, HomeAnim.EASE_IN)
		await _pause(ms)
		if run != _run: return
		_verso.visible = i % 2 == 0 and i < 4
		_anim.run(&"flip", ms, func(p: float) -> void: _big.scale.x = p, HomeAnim.EASE_OUT)
		if i == 4 and GameState.photo_rarity(id) > before:
			_big.scale.x = 1.0
			_anim.stop(&"flip")
			await _grown(run, before)
			return
		await _pause(ms)
		if run != _run: return
	_say("Ficou igual. Quase!")
	await _wait_tap(1200.0)
	if run != _run: return
	_settle()


func _settle() -> void:
	busy = false
	_word.visible = false
	_rays.visible = false
	_verso.visible = false
	_big.scale = Vector2.ONE
	_close.visible = true
	_star_row(GameState.photo_rarity(id), _level)
	_build_panel()
	_panel.position.y += 240.0 * k
	_slide_panel(true)


## Os prêmios de coleção que esta foto fechou, num momento só: o nome do mais bonito e as moedas somadas.
func _celebrate(run: int) -> void:
	if _won.is_empty(): return
	var coins := 0
	var words := ""
	for won: Array in _won:
		coins += int(GameState.album_milestone_rewards(won[0], won[1]).get("coins", 0))
		var text := str(MILESTONES[won[0]])
		if words == "" or won[0] == "styles": words = text % won[1] if "%s" in text else text
	_won.clear()
	_say(words)
	loot(_fx, coins, Vector2(size.x / 2.0, _word.position.y + 42.0 * k), k)
	await _wait_tap(1900.0)
	if run == _run: _word.visible = false


# --- Efeitos ------------------------------------------------------------------------------------------

func _pause(ms: float) -> void:
	var tween := create_tween()
	tween.tween_interval(0.001 if Motion.reduced else ms / 1000.0)
	await tween.finished


## Espera para curtir; um toque adianta.
func _wait_tap(ms: float) -> void:
	_hold = create_tween()
	_hold.tween_interval(ms / 1000.0)
	await _hold.finished
	_hold = null


func _say(text: String) -> void:
	_word.text = text
	HomeUi.resize(_word, roundi((29.0 if text.length() < 16 else 23.0) * k))
	_word.visible = true
	_anim.run(&"word", 350, func(p: float) -> void: _word.scale = Vector2.ONE * lerpf(0.6, 1.0, p), [0.3, 1.8, 0.5, 1.0])


## Recado curto por cima do painel, sem travar nada.
func _tell(text: String) -> void:
	_say(text)
	var run := _run
	await _wait_tap(1300.0)
	if run == _run and not busy: _word.visible = false


func _pop(node: Control, to: float) -> void:
	_anim.run("pop%d" % node.get_instance_id(), 300, func(p: float) -> void:
		node.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.4, 0.75, 1.0], [1.0, to, 0.97, 1.0], p)))


static func _middle(node: Control) -> Vector2:
	return node.get_global_rect().get_center() if is_instance_valid(node) and node.is_inside_tree() else Vector2.INF


func flash(strength: float) -> void:
	if Motion.reduced: return
	var white := ColorRect.new()
	white.color = Color(1, 1, 1, strength)
	white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	white.size = size
	_fx.add_child(white)
	var tween := white.create_tween()
	tween.tween_property(white, "color:a", 0.0, 0.44)
	tween.tween_callback(white.queue_free)


## O desenho de `icon` sai do lugar dele e entra na foto.
func _throw(icon: TextureRect, to: Vector2, ms: float, sway: float) -> void:
	if Motion.reduced: return
	var copy := TextureRect.new()
	_dress(copy, _fx, "Thrown", icon.texture)
	copy.texture_filter = icon.texture_filter
	copy.size = icon.size
	copy.pivot_offset = icon.size / 2.0
	var from := icon.global_position - _fx.global_position
	var end := to - _fx.global_position - icon.size / 2.0
	copy.position = from
	var tween := copy.create_tween()
	tween.tween_method(func(p: float) -> void:
		copy.position = from.lerp(end, p) + Vector2(sway * sin(p * PI), -40.0 * k * sin(p * PI))
		copy.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.45, 1.0], [1.0, 1.5, 0.5], p))
		copy.rotation = p * 3.5, 0.0, 1.0, ms / 1000.0).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(copy.queue_free)


func sparks(center: Vector2, count: int, reach: float) -> void:
	if Motion.reduced: return
	for i in count:
		var spark := TextureRect.new()
		_dress(spark, _fx, "Spark", load(HomeUi.DIR + "step_sparkle.png") as Texture2D)
		var wide := randf_range(13.0, 24.0) * k
		spark.size = Vector2.ONE * wide
		spark.pivot_offset = spark.size / 2.0
		var from := center - _fx.global_position - spark.size / 2.0
		var away := Vector2.from_angle(TAU * i / count + randf() * 0.5) * reach * k * randf_range(0.7, 1.3)
		spark.position = from
		var tween := spark.create_tween()
		tween.tween_method(func(p: float) -> void:
			spark.position = from + away * (1.0 - (1.0 - p) * (1.0 - p)) + Vector2(0, 12.0 * k * p * p)
			spark.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.5, 1.0], [0.4, 1.0, 0.0], p))
			spark.rotation = p * 1.6, 0.0, 1.0, randf_range(0.52, 0.78))
		tween.tween_callback(spark.queue_free)


static func confetti(host: Control, area: Vector2, count: int, k: float) -> void:
	if Motion.reduced: return
	var party := CPUParticles2D.new()
	party.name = "Confetti"
	party.amount = count
	party.lifetime = 2.2
	party.one_shot = true
	party.explosiveness = 0.75
	party.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	party.emission_rect_extents = Vector2(area.x * 0.46, 8.0)
	party.position = Vector2(area.x / 2.0, -14.0)
	party.direction = Vector2.DOWN
	party.spread = 24.0
	party.gravity = Vector2(0, 260.0)
	party.initial_velocity_min = 90.0 * k
	party.initial_velocity_max = 260.0 * k
	party.angle_max = 360.0
	party.angular_velocity_min = -360.0
	party.angular_velocity_max = 360.0
	party.scale_amount_min = 6.0 * k
	party.scale_amount_max = 10.0 * k
	var colors := Gradient.new()
	colors.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	colors.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8])
	colors.colors = PackedColorArray([Color("ff8fa3"), Color("ffd34d"), Color("8fd36a"), Color("79c8f2"), Color("c79bf2")])
	party.color_initial_ramp = colors
	party.finished.connect(party.queue_free)
	host.add_child(party)
	party.emitting = true


## "+35" com a moeda, subindo em `at` (o meio de cima dela).
static func loot(host: Control, coins: int, at: Vector2, k: float) -> void:
	if coins <= 0: return
	var words := "+%d" % coins
	var wide := HomeText.width_of(words, 34) + 52.0
	var row := Control.new()
	row.name = "Loot"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size = Vector2(wide, 46) * k
	row.pivot_offset = row.size / 2.0
	host.add_child(row)
	var coin := TextureRect.new()
	_dress(coin, row, "Coin", load("res://assets/sprites/ui/missions/coin.png") as Texture2D)
	coin.size = Vector2.ONE * 44.0 * k
	var label := HomeUi.text(row, words, Rect2(48 * k, 0, (wide - 48.0) * k, 44 * k), roundi(34.0 * k), Color.WHITE, Color("6a3214"), roundi(8.0 * k), "Amount")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var home := at - Vector2(row.size.x / 2.0, 0)
	row.position = home
	var tween := row.create_tween()
	tween.tween_method(func(p: float) -> void:
		row.position.y = home.y + float(HomeAnim.keys([0.0, 0.18, 0.26, 0.86, 1.0], [60.0, -10.0, 0.0, 0.0, -26.0], p)) * k
		row.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.18, 0.26, 1.0], [0.3, 1.12, 1.0, 1.0], p))
		row.modulate.a = float(HomeAnim.keys([0.0, 0.12, 0.86, 1.0], [0.0, 1.0, 1.0, 0.0], p)), 0.0, 1.0, 2.1)
	tween.tween_callback(row.queue_free)


# --- Dedo ---------------------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			_press = event.global_position
			_moved = false
			_last = Vector2.INF
			if _scratching: scratch(event.global_position)
			elif _hold != null and _hold.is_valid(): _hold.custom_step(60.0)
			return
		if _press.is_finite() and _moved and _tilt != Vector2.ZERO: _let_go()
		elif _press.is_finite() and not _moved and mode == "card" and not busy and not _big.get_global_rect().has_point(event.global_position): close()
		_press = Vector2.INF
		_last = Vector2.INF
	elif event is InputEventMouseMotion and _press.is_finite():
		accept_event()
		if _scratching:
			scratch(event.global_position)
			return
		var away: Vector2 = event.global_position - _press
		if not _moved and away.length() < SLOP: return
		_moved = true
		if mode == "card" and not busy:
			_anim.stop(&"tilt")
			_set_tilt((away / (130.0 * k)).clamp(-Vector2.ONE, Vector2.ONE))
