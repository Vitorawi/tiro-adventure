class_name PlotView
extends Node2D
## Um canteiro da horta em camadas. Contrato em docs/plans/horta/JOGO.md.
## Este nó (filho do sprite do canteiro) é a camada de trás: sombra, canteiro, terra seca, terra molhada e a moldura
## do tempo. `_plant` (no mundo, ordenado por Y no pé) tem a planta; `_marks` (z 2) tem gota, "+", placa e "×N".
## Os três têm escala `px`: dentro deles vale o px de tela do protótipo (`build/horta_prototipo/app.js`).

## Px de tela do protótipo (zoom 0,79) -> unidade da sala. Cada sala pode ter a sua (`plot_px`); a `RoomView` ajusta antes de montar a horta.
const DEFAULT_PX := 1.0 / 0.79
static var px := DEFAULT_PX
const AREA := "res://assets/sprites/areas/farm/horta/"
const GROUP := "horta_plots"
## Canteiro desenhado com 109 px de largura (arte de 486x306).
const BED_RECT := Rect2(-54.5, -34.3, 109.0, 68.64)
## Quanto o pé da planta fica abaixo do meio (só para a ordem por Y; o desenho não muda).
const FOOT := 8.0
const DRY_SECONDS := 0.5
const WET_SECONDS := 0.75
## Raio final da água, em px da arte (62% do "circle()" do protótipo).
const WET_RADIUS := 252.0
## Quando a gota bate na terra.
const DROP_HITS := 0.19
const BOOST_SECONDS := 0.7
const BOOST_DELAY := 0.32
const INK := Color("5a2c12")
## O que aparece ao plantar e ao regar (carregado antes pelas `FarmHands`).
const SOW_ART: Array[String] = ["mound", "foot_shadow", "lip_mid", "lip_dry", "lip_wet"]

var index := -1
var center := Vector2.ZERO
## Semente voando até aqui: não conta como vazio.
var hold := false:
	set(value):
		if hold == value:
			return
		hold = value
		if not value:
			_held_ms = Time.get_ticks_msec()
		if _marks != null:
			_sync_marks(not Motion.reduced)
## Plantado com a caixa aberta: só pede água depois que ela fecha.
var fresh := false
## Cesto enchendo: a terra vazia ainda não pede planta.
var plus_hidden := false
var fx: FarmFx

var _sprite: Sprite2D
var _bed: Node2D
var _dry: Sprite2D
var _wet: Sprite2D
var _rail: Sprite2D
var _spot: Sprite2D
var _plant: Node2D
var _base: Node2D
var _marks: Node2D
var _drop: Node2D
var _drop_bob: Node2D
var _plus: Node2D
var _plus_bob: Node2D
var _sign: Node2D
var _price: Label
var _coin: Sprite2D
var _count: CountBadge
var _wet_material: ShaderMaterial

# Planta atual
var _pl: Node2D
var _parts := {}
var _crop := ""
var _planted := 0.0
var _stage := -1
var _growth := 0.0
var _status := ""
var _boost := {}
var _spring := Vector2.ZERO  # x = ângulo (graus), y = velocidade
var _watered := false
var _water_left := -1.0
var _skin_left := -1.0
var _ask_left := 0.0
var _held_ms := -100000
var _boxed := false
var _sale_wait := 0.0
var _plus_wait := 0.0  # canteiro caindo: o "+" só aparece depois que ele assenta
var _fresh_alone := 0.0  # rede: caixa que sumiu sem liberar o canteiro
var _first := true
var _stale := true
var _thirsty := false
var _drop_on := false
var _plus_on := false
var _sale_on := false
var _rail_on := false
var _dry_on := false
var _lean_on := false
var _lip := ""
var _wet_tween: Tween
var _dry_tween: Tween
var _wet_from := Vector2(0.5, 0.5)
var _clock := 0.0
var _phase := 0.0
var _ripe_delay := 0.0
var _ripe_time := 0.0


static func of(sprite: Sprite2D) -> PlotView:
	return sprite.get_node_or_null("View") as PlotView if sprite else null


func setup(plot_index: int, at: Vector2, world: Node2D) -> void:
	name = "View"
	index = plot_index
	center = at
	_sprite = get_parent() as Sprite2D
	add_to_group(GROUP)
	scale = Vector2.ONE * px / (_sprite.scale if _sprite else Vector2.ONE)
	position = (at - _sprite.position) / _sprite.scale if _sprite else at
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# Posição do protótipo, só para cada canteiro se mexer num tempo diferente.
	var proto := Vector2((at.x - 1244.0) * 0.79 + 180.8, (at.y - 995.0) * 0.79 + 393.5)
	_phase = fposmod(proto.x * 0.0065 + proto.y * 0.003, 2.8)
	_build_bed()
	_plant = _layer(world, "Planta%d" % plot_index, center + Vector2(0, FOOT))
	_base = Node2D.new()
	_base.position = Vector2(0, -FOOT / px)
	_plant.add_child(_base)
	_marks = _layer(world, "Sinais%d" % plot_index, center)
	_marks.z_index = 2
	_build_marks(fposmod(proto.x * 0.011 + proto.y * 0.004, 1.7), fposmod(proto.x * 0.013 + proto.y * 0.007, 1.9))


func _layer(world: Node2D, layer_name: String, at: Vector2) -> Node2D:
	var node := Node2D.new()
	node.name = layer_name
	node.position = at
	node.scale = Vector2.ONE * px
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	world.add_child(node)
	return node


static func _art(file: String) -> Texture2D:
	return load(AREA + file + ".png") as Texture2D


static func _image(parent: Node, texture: Texture2D, rect: Rect2, node_name: String = "") -> Sprite2D:
	var result := Sprite2D.new()
	if node_name != "":
		result.name = node_name
	result.centered = false
	result.texture = texture
	result.position = rect.position
	if texture != null:
		result.scale = rect.size / texture.get_size()
	parent.add_child(result)
	return result


func _build_bed() -> void:
	_spot = _image(self, _art("spot"), Rect2(-63, -37, 126, 74), "Spot")
	_spot.visible = false
	_bed = Node2D.new()
	_bed.name = "Bed"
	add_child(_bed)
	_image(_bed, _art("bed_shadow"), Rect2(-66, -41, 132, 89.8), "Shadow")
	_image(_bed, _art("bed"), BED_RECT, "Base")
	_dry = _image(_bed, _art("soil_dry"), BED_RECT, "Dry")
	_dry.modulate.a = 0.0
	_wet = _image(_bed, _art("soil_wet"), BED_RECT, "Wet")
	_wet_material = ShaderMaterial.new()
	_wet_material.shader = load("res://assets/shaders/plot_wet.gdshader")
	_wet_material.set_shader_parameter("tex_px", _wet.texture.get_size())
	_wet.material = _wet_material
	_wet.visible = false
	_rail = _image(_bed, _art("rail"), BED_RECT, "Rail")
	_rail.region_enabled = true
	_rail.modulate.a = 0.0
	_set_rail(0.0)


func _build_marks(drop_phase: float, plus_phase: float) -> void:
	_sign = Node2D.new()
	_sign.name = "Sign"
	_sign.position = Vector2(0, 18)
	_marks.add_child(_sign)
	var stake := _art("stake")
	var stake_rect := Rect2(-28, -55, 56, 56.0 * stake.get_height() / stake.get_width())
	_image(_sign, stake, Rect2(stake_rect.position + Vector2(0, 2), stake_rect.size)).modulate = Color(0.2, 0.12, 0.02, 0.3)
	_image(_sign, stake, stake_rect)
	_coin = _image(_sign, load(HomeUi.DIR + "delivery_coin.png") as Texture2D, Rect2(-19, -48, 17, 17))
	_price = Label.new()
	_price.name = "Price"
	_price.theme = HomeUi.theme(15, INK)
	_price.position = Vector2(-1, -50)
	_price.size = Vector2(28, 19)
	_price.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_price.rotation_degrees = -3.0
	_price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_price.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_sign.add_child(_price)
	_sign.visible = false
	_plus = Node2D.new()
	_plus.name = "Plus"
	_marks.add_child(_plus)
	_plus_bob = Node2D.new()
	_plus_bob.position = Vector2(0, -2)
	_plus.add_child(_plus_bob)
	_image(_plus_bob, _art("plus"), Rect2(-20, -20, 40, 40))
	_plus.visible = false
	_drop = Node2D.new()
	_drop.name = "Drop"
	_drop.position = Vector2(0, -6)
	_marks.add_child(_drop)
	_drop_bob = Node2D.new()
	_drop_bob.position = Vector2(0, -3.4)
	_drop.add_child(_drop_bob)
	var texture := load("res://assets/sprites/ui/horta/drop.png") as Texture2D
	var wide := 34.0 * texture.get_width() / texture.get_height()
	var rect := Rect2(-wide / 2.0, -30.6, wide, 34.0)
	_image(_drop_bob, texture, Rect2(rect.position + Vector2(0, 3), rect.size)).modulate = Color(0.24, 0.12, 0.03, 0.35)
	_image(_drop_bob, texture, rect)
	_drop.visible = false
	_drop.set_meta("phase", drop_phase)
	_plus.set_meta("phase", plus_phase)
	_count = CountBadge.new()
	_count.name = "Count"
	_count.position = Vector2(26, -28)
	_count.visible = false
	_marks.add_child(_count)


# --- Estado -----------------------------------------------------------------------------

func status() -> String:
	return "holding" if hold else GameState.plot_status(index)


## Lê o GameState e anima só o que mudou (nunca na primeira vez, depois de ficar escondido ou com "Menos animação").
func refresh() -> void:
	if _bed == null:
		return
	var state := GameState.plot_status(index)
	var data: Dictionary = GameState.plot(index)
	var live := state == "growing" or state == "ready"
	var crop := str(data.get("crop", "")) if live else ""
	var planted := float(data.get("planted_at", data.get("ready_at", 0.0))) if live else 0.0
	var shown := is_visible_in_tree()
	var animate := shown and not _first and not _stale and not Motion.reduced
	var was_status := _status
	_status = state
	var new_plant := crop != "" and (crop != _crop or planted != _planted or _pl == null)
	if new_plant:
		var landed := Time.get_ticks_msec() - _held_ms < 600 or hold
		_remove_plant()
		_crop = crop
		_planted = planted
		_growth = GameState.plot_growth(index)
		_boost = {}
		_water_left = -1.0
		if _watered:
			_set_wet(false, animate)  # a planta regada foi trocada direto por outra: a terra seca
		_watered = false
		fresh = _boxed and state == "growing"
		_ask_left = 0.6 if animate and state == "growing" and not _boxed else 0.0
		_make_plant()
		_dress(_stage_of(_growth), false)
		_resize()
		if animate:
			_sow_motion(landed)
	elif crop == "" and _crop != "":
		_remove_plant()
		_crop = ""
	if crop == "":
		fresh = false
		_ask_left = 0.0
		_boost = {}
		_growth = 0.0
	var watered := live and bool(data.get("watered", false))
	if watered != _watered:
		_watered = watered
		if watered and animate and not new_plant:
			_water_motion()
		else:
			_water_left = -1.0
			_set_wet(watered, animate)
	if live and not new_plant and _boost.is_empty():
		_growth = 1.0 if state == "ready" else GameState.plot_growth(index)
		_apply_growth(animate)
	if state == "ready" and was_status == "growing" and animate:
		_ripe_motion()
	if state == "ready":
		fresh = false
		_ask_left = 0.0
	var waiting := 0
	if state == "ready" and bool(data.get("job", {}).get("partial", false)):
		for id: String in data.job.get("yield", {}):
			waiting += int(data.job.yield[id])
	_count.amount = waiting
	_count.visible = waiting > 0 and not _boxed
	_count.queue_redraw()
	_sync_marks(animate)
	_first = false
	if shown:
		_stale = false


func _thirst() -> bool:
	return _status == "growing" and not _watered and not fresh and _ask_left <= 0.0


func _sale() -> bool:
	return _status == "locked" and GameState.plot_can_buy(index) and index == GameState.unlocked_plots


## Liga e desliga cada sinal; só mexe no que mudou.
func _sync_marks(animate: bool) -> void:
	_bed.visible = _status != "locked"
	var sale := _sale()
	var thirst := _thirst()
	var dry := thirst or _water_left > 0.0
	_set_dry(dry, animate)
	_set_lean(thirst, animate)
	_set_drop(thirst and not _boxed, animate)
	_set_plus(_status == "empty" and not hold and not _boxed and not plus_hidden and _plus_wait <= 0.0, animate)
	_set_sale(sale and not _boxed and _sale_wait <= 0.0, animate)
	_set_rail_on(_status == "growing" and _crop != "", animate)
	_skin()


func _set_dry(on: bool, animate: bool) -> void:
	var target := 1.0 if on else 0.0
	if on == _dry_on and (animate or is_equal_approx(_dry.modulate.a, target)):
		return
	_dry_on = on
	if _dry_tween != null:
		_dry_tween.kill()
	if not animate or not is_inside_tree():
		_dry.modulate.a = target
		return
	_dry_tween = create_tween()
	_dry_tween.tween_property(_dry, "modulate:a", target, DRY_SECONDS)


func _set_wet(on: bool, animate: bool) -> void:
	if _wet_tween != null:
		_wet_tween.kill()
	if on:
		_wet.visible = true
		_wet.modulate.a = 1.0
		_wet_material.set_shader_parameter("center", _wet_from)
		if not animate or not is_inside_tree():
			_wet_material.set_shader_parameter("radius", WET_RADIUS * 1.6)
			return
		_wet_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_wet_tween.tween_method(func(r: float) -> void: _wet_material.set_shader_parameter("radius", r), 0.0, WET_RADIUS * 1.25, WET_SECONDS)
		return
	_wet_from = Vector2(0.5, 0.5)
	if not animate or not _wet.visible or not is_inside_tree():
		_wet.visible = false
		return
	_wet_tween = create_tween()
	_wet_tween.tween_interval(0.45)
	_wet_tween.tween_property(_wet, "modulate:a", 0.0, 0.5)
	_wet_tween.tween_callback(func() -> void: _wet.visible = false)


func _set_lean(on: bool, animate: bool) -> void:
	if _pl == null or on == _lean_on:
		return
	_lean_on = on
	var angle := (-6.0 if index % 2 else 6.0) if on else 0.0
	var squash := Vector2(1.0, 0.9) if on else Vector2.ONE
	if not animate:
		_pl.rotation_degrees = angle
		_pl.scale = squash
		return
	var tween := _pl.create_tween().set_parallel()
	tween.set_trans(Tween.TRANS_SINE if on else Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_pl, "rotation_degrees", angle, 0.6 if on else 0.5)
	tween.tween_property(_pl, "scale", squash, 0.6 if on else 0.5)


func _set_drop(on: bool, animate: bool) -> void:
	if on == _drop_on and _drop.visible == on:
		return
	var appearing := on and not _drop_on
	_drop_on = on
	_drop.visible = on
	_drop.scale = Vector2.ONE
	_drop.modulate.a = 1.0
	if on:
		_drop.position.y = -_drop_lift()
		if appearing and animate:
			FarmFx.keys(_drop, _drop, "scale", [Vector2.ZERO, Vector2.ONE * 1.2, Vector2.ONE * 0.94, Vector2.ONE], [0.0, 0.6, 0.82, 1.0], 0.38)


func _set_plus(on: bool, animate: bool) -> void:
	if on == _plus_on and (animate or _plus.visible == on):
		return
	_plus_on = on
	if not animate:
		_plus.visible = on
		_plus.scale = Vector2.ONE
		_plus.modulate.a = 1.0
		return
	if on:
		_plus.visible = true
		_plus.scale = Vector2.ONE * 0.3
		_plus.modulate.a = 0.0
	var tween := _plus.create_tween().set_parallel()
	tween.tween_property(_plus, "scale", Vector2.ONE * (1.0 if on else 0.3), 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_plus, "modulate:a", 1.0 if on else 0.0, 0.2)
	if not on:
		tween.chain().tween_callback(func() -> void:
			if not _plus_on:
				_plus.visible = false)


func _set_sale(on: bool, animate: bool) -> void:
	if on:
		_write_price(str(GameState.plot_cost(index)))
	if on == _sale_on and _spot.visible == on:
		return
	_sale_on = on
	_spot.visible = on
	_sign.visible = on
	_sign.scale = Vector2.ONE
	_sign.rotation = 0.0
	_sign.position = Vector2(0, 18)
	_sign.modulate.a = 1.0
	_spot.modulate.a = 1.0
	if on and animate:
		_spot.modulate.a = 0.0
		create_tween().tween_property(_spot, "modulate:a", 1.0, 0.3)
		FarmFx.keys(_sign, _sign, "scale", [Vector2.ZERO, Vector2.ONE * 1.2, Vector2.ONE * 0.94, Vector2.ONE], [0.0, 0.6, 0.82, 1.0], 0.38)


## Moeda + número centrados juntos na tábua da placa (dois ou três algarismos).
func _write_price(text: String) -> void:
	if _price.text == text:
		return
	_price.text = text
	var width := (load(HomeUi.FONT) as Font).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var left := -(17.0 + 1.0 + width) / 2.0
	_coin.position.x = left
	_price.position.x = left + 18.0


func _set_rail(amount: float) -> void:
	var texture_size := _rail.texture.get_size()
	_rail.region_rect = Rect2(Vector2.ZERO, Vector2(texture_size.x * (0.08 + 0.84 * clampf(amount, 0.0, 1.0)), texture_size.y))


func _set_rail_on(on: bool, animate: bool) -> void:
	if on == _rail_on:
		return
	_rail_on = on
	if animate and is_inside_tree():
		create_tween().tween_property(_rail, "modulate:a", 1.0 if on else 0.0, 0.35)
	else:
		_rail.modulate.a = 1.0 if on else 0.0


# --- Planta -----------------------------------------------------------------------------

func _make_plant() -> void:
	_pl = Node2D.new()
	_pl.name = "Pl"
	_pl.position = Vector2(0, -1.3)
	_base.add_child(_pl)
	var shadow := Sprite2D.new()
	shadow.texture = _art("foot_shadow")
	_pl.add_child(shadow)
	var mound := Node2D.new()
	_pl.add_child(mound)
	var mound_texture := _art("mound")
	var mound_size := Vector2(42.0, 42.0 * mound_texture.get_height() / mound_texture.get_width())
	mound.position = Vector2(0, 10.0 - 42.0 * 157.0 / 227.0 + mound_size.y / 2.0)
	_image(mound, mound_texture, Rect2(-mound_size / 2.0, mound_size))
	var gr := Node2D.new()
	_pl.add_child(gr)
	var sp := Node2D.new()
	sp.name = "Sp"
	gr.add_child(sp)
	var leaf := Node2D.new()
	sp.add_child(leaf)
	var leafy := Sprite2D.new()
	leafy.name = "Leafy"
	leafy.centered = false
	leaf.add_child(leafy)
	var lip := Node2D.new()
	_pl.add_child(lip)
	var lip_image := Sprite2D.new()
	lip_image.texture = _art("lip_mid")
	lip.add_child(lip_image)
	_parts = {"shadow": shadow, "mound": mound, "gr": gr, "sp": sp, "leaf": leaf, "leafy": leafy, "lip": lip, "lip_image": lip_image}
	_stage = -1
	_spring = Vector2.ZERO
	_lean_on = false
	_lip = "mid"
	_ripe_delay = _phase
	_ripe_time = 0.0


func _remove_plant() -> void:
	if _pl != null:
		_pl.queue_free()
	_pl = null
	_parts = {}
	_stage = -1
	_spring = Vector2.ZERO
	_lean_on = false


func _crop_data() -> Dictionary:
	return Database.farm_art.get("crops", {}).get(_crop, {})


static func _stage_of(growth: float) -> int:
	var cuts: Array = Database.farm_art.get("stages", [0.12, 0.38, 0.68, 1.0])
	if growth >= 1.0:
		return 4
	if growth < float(cuts[0]):
		return 0
	if growth < float(cuts[1]):
		return 1
	return 2 if growth < float(cuts[2]) else 3


func _drop_lift() -> float:
	var lift: Array = Database.farm_art.get("drop_lift", [15, 22, 31, 38, 0])
	return float(lift[clampi(_stage, 0, 4)])


## Troca de fase: o desenho novo entra com um pulinho e duas folhas.
func _dress(stage: int, animate: bool) -> void:
	if _pl == null or stage == _stage:
		return
	var old := _stage
	_stage = stage
	var data := _crop_data()
	var mound := _parts.mound as Node2D
	var lip := _parts.lip as Node2D
	var leafy := _parts.leafy as Sprite2D
	var shadow := _parts.shadow as Sprite2D
	var gr := _parts.gr as Node2D
	mound.visible = stage == 0
	leafy.visible = stage > 0 and not data.is_empty()
	var lip_width := 0.0
	if stage > 0 and not data.is_empty():
		lip_width = float(data.lip[stage - 1])
		var sizes: Array = data.stages[stage - 1]
		var art_scale := float(data.scale) * float((Database.farm_art.stage_scale as Array)[stage - 1])
		var y := float(data.base[stage - 1])
		var w := float(sizes[0]) * art_scale
		var h := float(sizes[1]) * art_scale
		var axis := float(sizes[2]) * art_scale
		gr.position = Vector2(0, y)
		leafy.texture = Database.crop_stage_texture(_crop, stage)
		var leaf := _parts.leaf as Node2D
		leaf.position = Vector2(0, -h * 0.03)
		leafy.position = Vector2(-axis, -h * 0.97)
		leafy.scale = Vector2(w, h) / leafy.texture.get_size()
		var shadow_width := lip_width * 1.25 if lip_width > 0.0 else w * 0.86
		_shadow_rect(shadow, Rect2(-shadow_width / 2.0, y - shadow_width * (0.24 if lip_width > 0.0 else 0.3), shadow_width, shadow_width * 0.38))
		if lip_width > 0.0:
			var image := _parts.lip_image as Sprite2D
			var height := lip_width * image.texture.get_height() / image.texture.get_width()
			image.scale = Vector2(lip_width, height) / image.texture.get_size()
			lip.position = Vector2(0, y + 1.5 - lip_width * 60.0 / 224.0 + height / 2.0)
	else:
		gr.position = Vector2.ZERO
		_shadow_rect(shadow, Rect2(-23, 0, 46, 16))
	lip.visible = lip_width > 0.0
	_drop.position.y = -_drop_lift()
	if not animate:
		return
	var sp := _parts.sp as Node2D
	if stage > 0:
		FarmFx.keys(sp, sp, "scale", [Vector2(0.6, 0.4), Vector2(0.88, 1.18), Vector2(1.08, 0.92), Vector2.ONE], [0.0, 0.45, 0.72, 1.0], 0.42)
		if old >= 0 and fx != null:
			fx.leaves(_screen(Vector2(-12, -12)), 1)
			fx.leaves(_screen(Vector2(12, -12)), 1)
	else:
		_pop_mound(0.0)


static func _shadow_rect(shadow: Sprite2D, rect: Rect2) -> void:
	shadow.position = rect.get_center()
	shadow.scale = Vector2(rect.size.x * 1.15, rect.size.y * 1.2) / shadow.texture.get_size()


func _pop_mound(delay: float) -> void:
	var mound := _parts.mound as Node2D
	FarmFx.keys(mound, mound, "scale", [Vector2.ZERO, Vector2.ONE * 1.2, Vector2.ONE * 0.94, Vector2.ONE], [0.0, 0.6, 0.82, 1.0], 0.3 if delay <= 0.0 else 0.32, delay)


## Dentro da fase a planta vai encorpando (0,86 a 1,05); pronta fica em 1.
func _resize() -> void:
	if _pl == null or _stage < 0:
		return
	var factor := 1.0
	if _stage > 0 and _stage < 4:
		var cuts: Array = Database.farm_art.get("stages", [0.12, 0.38, 0.68, 1.0])
		var a := float(cuts[_stage - 1])
		var b := float(cuts[_stage])
		factor = lerpf(0.86, 1.05, clampf((_growth - a) / maxf(b - a, 0.001), 0.0, 1.0))
	(_parts.gr as Node2D).scale = Vector2.ONE * factor


func _apply_growth(animate: bool) -> void:
	if _pl == null:
		return
	_set_rail(_growth)
	_dress(_stage_of(_growth), animate)
	_resize()


func _skin() -> void:
	if _pl == null:
		return
	var wanted := "dry" if _dry_on else ("wet" if _watered and _water_left <= 0.0 and _skin_left <= 0.0 else "mid")
	if wanted != _lip:
		_lip = wanted
		(_parts.lip_image as Sprite2D).texture = _art("lip_" + wanted)


# --- Animações de ação ------------------------------------------------------------------

## Semente na terra: o montinho nasce, a terra pula e quem está perto balança. `landed` = caiu do cartão da caixa.
func _sow_motion(landed: bool) -> void:
	var delay := 0.0 if landed else 0.16
	_set_rail(_growth)
	if _stage == 0:
		_pop_mound(delay)
	if fx == null:
		return
	var tween := create_tween()
	tween.tween_interval(delay + 0.001)
	tween.tween_callback(func() -> void:
		if not is_visible_in_tree():
			return
		fx.clods(_screen(Vector2(0, 4)), 9 if landed else 5, 0.8 if landed else 0.6)
		if landed:
			_near_others())


## A gota cai, a terra escurece de onde a água bateu, a planta se endireita e cresce na hora.
func _water_motion() -> void:
	fresh = false
	_ask_left = 0.0
	_water_left = DROP_HITS
	_skin_left = DROP_HITS + 0.2
	_boost = {"a": _growth, "t": -BOOST_DELAY}
	if _drop.visible:
		var falling := _drop.duplicate() as Node2D
		falling.name = "Falling"
		_marks.add_child(falling)
		var from := falling.position
		var tween := falling.create_tween()
		tween.tween_property(falling, "position", from + Vector2(0, -7), 0.09).set_ease(Tween.EASE_IN)
		tween.parallel().tween_property(falling, "scale", Vector2.ONE * 1.12, 0.09)
		tween.tween_property(falling, "position", from + Vector2(0, 24), 0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.parallel().tween_property(falling, "scale", Vector2(0.5, 0.7), 0.17)
		tween.parallel().tween_property(falling, "modulate:a", 0.9, 0.17)
		tween.tween_callback(falling.queue_free)


func _water_hits() -> void:
	_set_wet(true, true)
	_sync_marks(true)
	kick(randf_range(-160, 160))
	if fx == null:
		return
	fx.splash(_screen(Vector2(0, 2)), 9)
	for i in 3:
		fx.ring(_screen(Vector2(randf_range(-18, 18), randf_range(-6, 8))), i * 0.09)


func _ripe_motion() -> void:
	_ripe_delay = _phase
	_ripe_time = 0.0
	if fx == null:
		return
	for i in 3:
		fx.spark(_screen(Vector2(randf_range(-26, 26), -randf_range(8, 34))), i * 0.09)


## Onde a água bateu (ponto da sala): a terra escurece a partir dali.
func wet_from(point: Vector2) -> void:
	var local := (point - center) / px
	_wet_from = Vector2(clampf(50.0 + local.x / 1.09, 18, 82), clampf(50.0 + local.y / 0.69, 26, 74)) / 100.0


## O dedo está no corpo da planta, acima da terra? (só da fase 3 em diante)
func hit_plant(point: Vector2) -> bool:
	if _pl == null or _stage <= 2:
		return false
	var local := (point - center) / px
	return absf(local.x) < 30.0 and local.y < 0.0 and local.y > -52.0


## Balança a planta como uma mola.
func kick(speed: float) -> void:
	if Motion.reduced or _pl == null:
		return
	_spring.y += speed


func _near_others() -> void:
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var other := node as PlotView
		if other == self or other.get_viewport() != get_viewport():
			continue
		var delta := (center - other.center) / px
		var distance := delta.length()
		if distance < 112.0 and distance > 2.0:
			other.kick((1.0 if delta.x >= 0.0 else -1.0) * 230.0 * (1.0 - distance / 112.0))


## Colheita: agacha, estica e some; `done` no instante em que os legumes saltam. `wait` = fila dos legumes anteriores.
func pull(done: Callable, wait: float = 0.0) -> void:
	if _pl == null:
		done.call()
		return
	var old := _pl
	var parts := _parts
	_pl = null
	_parts = {}
	_crop = ""
	_stage = -1
	_growth = 0.0
	_boost = {}
	_spring = Vector2.ZERO
	_set_rail_on(false, not Motion.reduced)
	if Motion.reduced or not is_visible_in_tree():
		old.queue_free()
		done.call()
		return
	var sp := parts.sp as Node2D
	FarmFx.keys(sp, sp, "scale", [Vector2.ONE, Vector2(1.2, 0.74), Vector2(0.72, 1.42), Vector2(0.2, 0.1)], [0.0, 0.42, 0.78, 1.0], 0.19, wait)
	var fade := sp.create_tween()
	fade.tween_interval(wait + 0.15)
	fade.tween_property(sp, "modulate:a", 0.0, 0.04)
	var pop := create_tween()
	pop.tween_interval(wait + 0.11)
	pop.tween_callback(func() -> void:
		if fx != null and is_visible_in_tree():
			fx.clods(_screen(Vector2(0, 2)), 8, 1.0)
			fx.leaves(_screen(Vector2(-10, -16)), 2)
			fx.leaves(_screen(Vector2(10, -16)), 2)
			_near_others()
		done.call())
	var leave := old.create_tween()
	leave.tween_interval(wait + 0.55)
	for key: String in ["lip", "mound", "shadow"]:
		var node := parts[key] as Node2D
		var base := node.scale
		leave.parallel().tween_property(node, "scale", base * Vector2(1.25, 0.5), 0.1).set_delay(wait + 0.55)
		leave.parallel().tween_property(node, "scale", base * Vector2(1.0, 0.0), 0.16).set_delay(wait + 0.65)
	leave.tween_callback(old.queue_free)


## Canteiro recém-comprado cai do alto, bate no chão e levanta poeira.
func drop_in() -> void:
	if Motion.reduced or not is_inside_tree():
		return
	_plus_wait = 0.55
	_plus_on = false
	_plus.visible = false
	_bed.modulate.a = 0.0
	create_tween().tween_property(_bed, "modulate:a", 1.0, 0.16).set_delay(0.09)
	var frames := [0.0, 0.3, 0.62, 0.8, 1.0]
	FarmFx.keys(_bed, _bed, "position", [Vector2(0, -64), Vector2(0, -40), Vector2.ZERO, Vector2(0, -5), Vector2.ZERO], frames, 0.52, 0.09)
	FarmFx.keys(_bed, _bed, "scale", [Vector2.ONE * 0.86, Vector2.ONE * 0.95, Vector2(1.07, 0.9), Vector2(0.99, 1.03), Vector2.ONE], frames, 0.52, 0.09)
	var tween := create_tween()
	tween.tween_interval(0.41)
	tween.tween_callback(func() -> void:
		if fx != null and is_visible_in_tree():
			fx.dust(_screen(Vector2.ZERO))
		for node: Node in get_tree().get_nodes_in_group(GROUP):
			(node as PlotView).kick(randf_range(-150, 150)))


## A placa sai voando (comprou).
func sale_leave() -> void:
	if not _sign.visible or Motion.reduced:
		return
	var flying := _sign.duplicate() as Node2D
	flying.name = "SignLeaving"
	_marks.add_child(flying)
	var from := flying.position
	var tween := flying.create_tween()
	tween.tween_property(flying, "position", from + Vector2(0, -26), 0.17).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(flying, "rotation_degrees", 14.0, 0.17)
	tween.tween_property(flying, "position", from + Vector2(0, 8), 0.25).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(flying, "rotation_degrees", 40.0, 0.25)
	tween.parallel().tween_property(flying, "scale", Vector2.ONE * 0.4, 0.25)
	tween.parallel().tween_property(flying, "modulate:a", 0.0, 0.25)
	tween.tween_callback(flying.queue_free)


func bump_sign() -> void:
	if _sign.visible and not Motion.reduced:
		FarmFx.keys(_sign, _sign, "scale", [Vector2.ONE, Vector2.ONE * 1.2, Vector2.ONE * 0.95, Vector2.ONE], [0.0, 0.35, 0.7, 1.0], 0.3)


## Depósito cheio: o canteiro balança.
func shake() -> void:
	Motion.shake(_bed)
	if _base != null:
		Motion.shake(_base)


## Caixa de sementes aberta: somem gota, "+", placa e contorno.
func set_boxed(on: bool) -> void:
	if _boxed == on:
		return
	_boxed = on
	_count.visible = _count.amount > 0 and not on
	_sync_marks(not Motion.reduced and is_visible_in_tree())


func set_plus_hidden(on: bool) -> void:
	if plus_hidden == on:
		return
	plus_hidden = on
	_sync_marks(not Motion.reduced and is_visible_in_tree())


## O próximo canteiro só põe a placa depois que o comprado assenta.
func wait_sale(seconds: float) -> void:
	_sale_wait = 0.0 if Motion.reduced else seconds


func _screen(local: Vector2) -> Vector2:
	return get_global_transform_with_canvas() * local


## O que está à mostra (testes e capturas).
func layers() -> Dictionary:
	return {"bed": _bed.visible, "dry": _dry.modulate.a > 0.5, "wet": _wet.visible, "rail": _rail.modulate.a > 0.5,
		"drop": _drop.visible, "plus": _plus_on, "sign": _sign.visible, "spot": _spot.visible, "plant": _pl != null,
		"stage": _stage, "crop": _crop, "count": _count.amount if _count.visible else 0}


func _exit_tree() -> void:
	_stale = true


# --- Um quadro ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _bed == null:
		return
	if not is_visible_in_tree():
		_stale = true
		return
	var dt := minf(delta, 0.05)
	_clock += dt
	if fresh and not _boxed and SeedBox.current() == null:
		_fresh_alone += dt
		if _fresh_alone > 1.6:
			fresh = false
			_sync_marks(true)
	else:
		_fresh_alone = 0.0
	if _ask_left > 0.0:
		_ask_left -= dt
		if _ask_left <= 0.0:
			_sync_marks(true)
	if _sale_wait > 0.0:
		_sale_wait -= dt
		if _sale_wait <= 0.0:
			_sync_marks(true)
	if _plus_wait > 0.0:
		_plus_wait -= dt
		if _plus_wait <= 0.0:
			_sync_marks(true)
	if _water_left > 0.0:
		_water_left -= dt
		if _water_left <= 0.0:
			_water_hits()
	if _skin_left > 0.0:
		_skin_left -= dt
		if _skin_left <= 0.0:
			_skin()
	if _pl == null:
		_animate_marks()
		return
	if _status == "growing":
		var target := GameState.plot_growth(index)
		if target >= 1.0:
			refresh()
			return
		var shown := target
		if not _boost.is_empty():
			_boost.t = float(_boost.t) + dt
			if float(_boost.t) <= 0.0:
				shown = float(_boost.a)
			else:
				var u := minf(1.0, float(_boost.t) / BOOST_SECONDS)
				shown = lerpf(float(_boost.a), target, 1.0 - pow(1.0 - u, 3.0))
				if u >= 1.0:
					_boost = {}
		if absf(shown - _growth) > 0.0005:
			_growth = shown
			_apply_growth(not Motion.reduced)
	elif _status == "ready" and not _boost.is_empty():
		_boost = {}
		_growth = 1.0
		_apply_growth(not Motion.reduced)
	if Motion.reduced or _pl == null:
		return
	_animate_marks()
	if _spring != Vector2.ZERO:
		_spring.y += (-_spring.x * 170.0 - _spring.y * 9.0) * dt
		_spring.x += _spring.y * dt
		if absf(_spring.x) < 0.15 and absf(_spring.y) < 2.0:
			_spring = Vector2.ZERO
		(_parts.sp as Node2D).rotation_degrees = clampf(_spring.x, -26.0, 26.0)
	var leaf := _parts.leaf as Node2D
	if _status == "ready":
		_ripe_time += dt
		_ripe_pose(leaf)
	elif _stage > 0:
		var wave := (1.0 - cos((_clock + _phase) / 3.4 * TAU)) / 2.0
		leaf.rotation_degrees = lerpf(-1.5, 1.8, wave)
		leaf.scale = Vector2.ONE


## A planta pronta espera um pouco e dá um pulinho (quadros do CSS "ripe").
func _ripe_pose(leaf: Node2D) -> void:
	var times := [0.0, 0.52, 0.6, 0.7, 0.8, 0.9, 1.0]
	var poses := [[1.0, 1.0, 0.0], [1.0, 1.0, 0.0], [1.06, 0.93, 0.0], [0.95, 1.08, -2.4], [1.04, 0.96, 1.4], [0.99, 1.02, 0.0], [1.0, 1.0, 0.0]]
	var t := _ripe_time - _ripe_delay
	if t < 0.0:
		return
	var u := fmod(t, 2.8) / 2.8
	for i in range(1, times.size()):
		if u <= float(times[i]):
			var k := (u - float(times[i - 1])) / (float(times[i]) - float(times[i - 1]))
			k = k * k * (3.0 - 2.0 * k)
			var a: Array = poses[i - 1]
			var b: Array = poses[i]
			leaf.scale = Vector2(lerpf(a[0], b[0], k), lerpf(a[1], b[1], k))
			leaf.rotation_degrees = lerpf(a[2], b[2], k)
			return


func _animate_marks() -> void:
	if Motion.reduced:
		return
	if _drop.visible:
		_bob(_drop_bob, -3.4, 1.7, float(_drop.get_meta("phase")))
	if _plus.visible:
		_bob(_plus_bob, -2.0, 1.9, float(_plus.get_meta("phase")))


func _bob(node: Node2D, base_y: float, period: float, phase: float) -> void:
	var wave := (1.0 - cos((_clock + phase) / period * TAU)) / 2.0
	node.position.y = base_y - 6.0 * wave
	node.scale = Vector2(1.03, 0.97).lerp(Vector2(0.98, 1.03), wave)


## "×N": o que ainda espera no canteiro porque não coube.
class CountBadge extends Node2D:
	var amount := 0

	func _draw() -> void:
		if amount <= 0:
			return
		var font := load(HomeUi.FONT) as Font
		var text := "×%d" % amount
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var style := StyleBoxFlat.new()
		style.bg_color = INK
		style.border_color = Color("fff3dc")
		style.set_border_width_all(2)
		style.set_corner_radius_all(12)
		var wide := maxf(28.0, width + 14.0)
		draw_style_box(style, Rect2(-wide / 2.0, -12, wide, 24))
		draw_string(font, Vector2(-width / 2.0, font.get_ascent(14) - font.get_height(14) / 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("ffd668"))
