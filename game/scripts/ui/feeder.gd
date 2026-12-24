class_name Feeder
extends Button
## Comedouro de duas tigelas no chão do quarto (nó `MealDay`): sol = primeira metade do dia, lua = a segunda.
## Medalhão aceso = ele já comeu; paninho = há comida guardada. Toque abre a folha Hoje; com a roda de comidas
## aberta (`offer`), a tigela da vez ganha um anel e a plaquinha "Guardar" (`StoreMeal`).

const ART := "nova_comedouro"
## Nome de cada metade nas imagens do comedouro.
const FILES := {"sun": "sol", "moon": "lua"}
## Centro das tigelas e dos medalhões, em frações da imagem (`tools/home_quarto_art.py`).
const BOWLS := {"sun": Vector2(0.298, 0.348), "moon": Vector2(0.695, 0.232)}
const MEDALS := {"sun": Vector2(0.354, 0.678), "moon": Vector2(0.782, 0.530)}
const RING_RADIUS := Vector2(0.17, 0.19)
const PLATE_WIDTH := 112.0
const DROP := 26.0

var _art: TextureRect
var _cloth: Dictionary = {}
var _lit: Dictionary = {}
var _discs: Dictionary = {}
var _tweens: Dictionary = {}
var _ring: Control
var _plate: Button
var _offered := ""
var _flying: TextureRect
var _synced := false


func _init() -> void:
	name = "MealDay"
	focus_mode = Control.FOCUS_NONE
	for style: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())
	_art = _layer(ART, "Bowls")
	for period: String in BOWLS:
		_cloth[period] = _layer(ART + "_pano_" + str(FILES[period]), "Cloth_" + period)
		_cloth[period].hide()
		_lit[period] = _layer(ART + "_aceso_" + str(FILES[period]), "Lit_" + period)
		_lit[period].hide()
		var disc := Control.new()
		disc.name = "Disc_" + period
		disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		disc.set_meta("state", "soon")
		add_child(disc)
		_discs[period] = disc
	_ring = Control.new()
	_ring.name = "BowlRing"
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.draw.connect(_draw_ring)
	_ring.hide()
	add_child(_ring)
	pressed.connect(_on_pressed)
	Motion.press(self)


func _ready() -> void:
	_plate = WelcomeSheet._button("Guardar", false, PLATE_WIDTH, "StoreMeal", _on_plate)
	_plate.add_theme_font_size_override("font_size", 14)
	_plate.add_theme_constant_override("icon_max_width", 18)
	_plate.expand_icon = true
	# Folga dos lados: o sol (ou a lua) não encosta na borda.
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var room := StyleBoxEmpty.new()
		room.content_margin_left = 12.0
		room.content_margin_right = 12.0
		_plate.add_theme_stylebox_override(state, room)
	_plate.hide()
	add_child(_plate)
	Events.state_changed.connect(sync)
	Events.meal_stored.connect(func(_period: String) -> void: sync())
	Events.stored_meal_eaten.connect(func(_period: String) -> void: sync())
	# O tempo passa sem mudar o estado do jogo: o comedouro se confere sozinho de vez em quando.
	var timer := Timer.new()
	timer.name = "Tick"
	timer.wait_time = 5.0
	timer.autostart = true
	timer.timeout.connect(sync)
	add_child(timer)
	sync()


func _layer(file: String, node_name: String) -> TextureRect:
	var result := HomeUi.pic(self, file, Rect2(), node_name)
	result.stretch_mode = TextureRect.STRETCH_SCALE
	return result


## Ocupa a caixa do quarto em `scene` (retângulo do quarto na tela).
func place(scene: Rect2) -> void:
	var factor := scene.size.x / 900.0
	position = scene.position + Vector2(88.0, 887.6) * factor
	var box := Vector2(175.1, 102.5) * factor
	position.x = maxf(position.x, 2.0)
	if size.is_equal_approx(box):
		_place_offer()
		return
	custom_minimum_size = box
	size = box
	pivot_offset = box / 2.0
	_art.size = box
	_ring.size = box
	for period: String in BOWLS:
		for layer: TextureRect in [_cloth[period], _lit[period]]:
			layer.size = box
			layer.position = Vector2.ZERO
		_cloth[period].pivot_offset = box * (BOWLS[period] as Vector2)
		_lit[period].pivot_offset = box * (MEDALS[period] as Vector2)
		var disc: Control = _discs[period]
		disc.size = Vector2.ONE * box.x * 0.16
		disc.position = box * (MEDALS[period] as Vector2) - disc.size / 2.0
	_place_offer()


## Medalhões e paninhos; o que mudou entra animado.
func sync() -> void:
	var on := GameState.food_clock_on()
	visible = on
	if not on:
		stop_offer()
		_synced = false
		return
	set_meta("state", "asking" if MealUi.asking_period() != "" else "calm")
	var stored: Array = GameState.stored_meals()
	var animate := _synced and is_visible_in_tree() and not Motion.reduced
	for period: String in BOWLS:
		var state := MealUi.period_state(period)
		(_discs[period] as Control).set_meta("state", state)
		var covered := stored.any(func(entry: Dictionary) -> bool: return str(entry.period) == period)
		_show_lit(period, state == "done", animate)
		_show_cloth(period, covered, animate)
	_synced = true
	if offering() and _flying == null and not GameState.meal_ask_allowed(_offered):
		stop_offer()


func _show_lit(period: String, on: bool, animate: bool) -> void:
	var layer: TextureRect = _lit[period]
	if bool(layer.get_meta("on", false)) == on:
		return
	layer.set_meta("on", on)
	_stop(layer)
	layer.visible = on
	layer.scale = Vector2.ONE
	layer.modulate.a = 1.0
	if on and animate:
		layer.scale = Vector2.ONE * 0.6
		layer.modulate.a = 0.0
		var tween := layer.create_tween().set_parallel()
		tween.tween_property(layer, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(layer, "modulate:a", 1.0, 0.2)
		_tweens[layer] = tween


func _show_cloth(period: String, on: bool, animate: bool) -> void:
	var layer: TextureRect = _cloth[period]
	if bool(layer.get_meta("on", false)) == on:
		return
	layer.set_meta("on", on)
	_stop(layer)
	layer.scale = Vector2.ONE
	layer.modulate.a = 1.0
	layer.position.y = 0.0
	layer.visible = on
	if not animate:
		return
	var tween := layer.create_tween()
	if on:
		layer.position.y = -DROP
		layer.modulate.a = 0.0
		tween.tween_property(layer, "position:y", 0.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.parallel().tween_property(layer, "modulate:a", 1.0, 0.1)
		tween.tween_property(layer, "scale", Vector2(1.04, 0.92), 0.06)
		tween.tween_property(layer, "scale", Vector2.ONE, 0.06)
	else:
		layer.visible = true
		tween.tween_property(layer, "position:y", -DROP, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(layer, "modulate:a", 0.0, 0.38)
		tween.tween_callback(layer.hide)
	_tweens[layer] = tween


func _stop(layer: Object) -> void:
	var tween: Tween = _tweens.get(layer)
	if tween != null:
		tween.kill()


func bowl_center(period: String) -> Vector2:
	return get_global_transform() * (size * (BOWLS.get(period, BOWLS.sun) as Vector2))


## Área que recebe a comida solta (tigelas e, se houver, a plaquinha), em coordenadas da tela.
func bowl_rect() -> Rect2:
	if not is_visible_in_tree():
		return Rect2()
	var rect := get_global_rect()
	if _plate != null and _plate.visible:
		rect = rect.merge(_plate.get_global_rect())
	return rect


## Roda aberta: se este prato pode ser guardado, anel dourado na tigela da vez e plaquinha "Guardar" acima dela.
func offer(item: String) -> void:
	if _flying != null:
		return
	if not visible or not GameState.meal_ask_allowed(item):
		stop_offer()
		return
	_offered = item
	var period := str(GameState.meal_next_target().get("period", "sun"))
	_plate.icon = UiKit.ctl_icon(MealUi.period_icon(period))
	for state: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		_plate.add_theme_color_override(state, Palette.WOOD_INK)
	_plate.set_meta("period", period)
	_ring.set_meta("period", period)
	_ring.show()
	_ring.queue_redraw()
	_plate.show()
	_place_offer()


func stop_offer() -> void:
	_offered = ""
	if _plate != null:
		_plate.hide()
	_ring.hide()


func offering() -> bool:
	return _offered != ""


func _place_offer() -> void:
	if _plate == null or not _plate.visible:
		return
	_ring.queue_redraw()
	var period := str(_plate.get_meta("period", "sun"))
	var at := size * (BOWLS[period] as Vector2) - Vector2(_plate.size.x / 2.0, _plate.size.y + size.y * 0.24)
	var screen := get_viewport_rect().size.x if is_inside_tree() else 360.0
	at.x = clampf(at.x, 4.0 - position.x, screen - 4.0 - _plate.size.x - position.x)
	_plate.position = at


func _draw_ring() -> void:
	var period := str(_ring.get_meta("period", "sun"))
	var center: Vector2 = _ring.size * (BOWLS[period] as Vector2)
	var radius: Vector2 = _ring.size * RING_RADIUS
	_ring.draw_set_transform(center, 0.0, Vector2(1.0, radius.y / maxf(radius.x, 1.0)))
	_ring.draw_arc(Vector2.ZERO, radius.x, 0.0, TAU, 40, Palette.HONEY_EDGE, 5.0, true)
	_ring.draw_arc(Vector2.ZERO, radius.x, 0.0, TAU, 40, Color("ffd75a"), 3.0, true)


## Voo do prato até a tigela da vez; ao pousar, guarda (o paninho cai pelo `sync`).
func store(item: String, from_global: Vector2) -> void:
	if _flying != null:
		return
	var error := GameState.store_meal_error(item)
	if error != "":
		refuse()
		Events.toast_requested.emit(error)
		return
	stop_offer()
	if Motion.reduced or not is_visible_in_tree():
		_land(item)
		return
	_flying = UiKit.icon(Database.item_icon(item), 44)
	_flying.name = "FlyingDish"
	_flying.texture_filter = UiKit.filter_for(_flying.texture)
	_flying.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flying.top_level = true
	_flying.z_as_relative = false
	_flying.z_index = Motion.WORLD_FX_Z
	add_child(_flying)
	_flying.size = Vector2(44, 44)
	var target := bowl_center(str(GameState.meal_next_target().get("period", "sun"))) - Vector2(22, 28)
	var origin := from_global - Vector2(22, 22)
	_flying.position = origin
	var dish := _flying
	var tween := dish.create_tween()
	tween.tween_method(func(t: float) -> void:
		dish.position = origin.lerp(target, t) + Vector2(0, -90.0 * sin(PI * t)), 0.0, 1.0, 0.35)
	tween.tween_callback(func() -> void:
		_flying = null
		dish.queue_free()
		_land(item))


func _land(item: String) -> void:
	var error := GameState.store_meal(item)
	if error != "":
		refuse()
		Events.toast_requested.emit(error)
	sync()


func refuse() -> void:
	Motion.shake(self)


func _on_pressed() -> void:
	if offering():
		store(_offered, get_viewport_rect().size * Vector2(0.5, 0.72))
	else:
		MealUi.open_today()


func _on_plate() -> void:
	if offering():
		store(_offered, get_viewport_rect().size * Vector2(0.5, 0.72))
