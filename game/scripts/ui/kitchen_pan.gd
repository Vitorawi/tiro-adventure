class_name KitchenPan
extends Button
## Uma boca do fogão (a fila de sempre, com cara de panelinha): livre = só a boca; cozinhando = chama, tampa pulando e o tempo;
## na fila = tampada, esperando; pronto = o prato aparece pulando com o ✓; trancada = cadeado e preço da próxima.
## A meta `state` guarda free, busy, queued, ready ou locked (os mesmos nomes da fila antiga). O nó é tocável por inteiro.

const DIR := "res://assets/sprites/ui/kitchen/"
const BOX := Vector2(78, 74)
const INK := Color8(74, 36, 17)
const CREAM := Color8(255, 243, 220)

var color_key := "r"
var info: Dictionary = {"state": "free"}
var held := false  # a panelinha ainda está voando para cá

var _food: Texture2D
var _t := randf() * 3.0
var _hop := 1.0
var _born := 9.0


func _init() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	custom_minimum_size = BOX
	size = BOX
	pivot_offset = Vector2(BOX.x / 2.0, BOX.y)
	for phase: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(phase, StyleBoxEmpty.new())
	set_meta("state", "free")


func dress(data: Dictionary) -> void:
	var before := str(info.get("state", ""))
	info = data
	var state := str(data.state)
	set_meta("state", state)
	set_meta("output", str(data.get("output", "")))
	if state == "ready" or state == "busy" or state == "queued":
		_food = KitchenOrders.item_icon(str(data.output))
	if state == "ready" and before != "ready":
		_born = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE if state == "free" else Control.MOUSE_FILTER_STOP
	queue_redraw()


func state() -> String:
	return str(info.state)


func hop() -> void:
	_hop = 0.0


## Onde o prato aparece (no espaço do pai).
func food_point() -> Vector2:
	return position + pivot_offset + (Vector2(BOX.x / 2.0, 14.0) - pivot_offset) * scale


func remaining() -> float:
	return maxf(0.0, float(info.get("ready_at", 0.0)) - GameState.now())


func _process(delta: float) -> void:
	_t += delta
	_born += delta
	_hop = minf(1.0, _hop + delta / 0.48)
	if state() != "free" or _hop < 1.0:
		queue_redraw()


func _draw() -> void:
	var lift := _lift()
	draw_set_transform(Vector2(0, lift + (2.0 if button_pressed else 0.0)))
	var now := state()
	_pic("burner", Rect2(9, 34, 60, 39.3), Color(1, 1, 1, 0.5) if now == "locked" else Color.WHITE)
	if held:
		return
	match now:
		"locked":
			_draw_lock()
		"busy", "queued":
			_draw_cooking(now == "busy")
		"ready":
			_draw_ready(lift)


func _pic(file: String, box: Rect2, tint: Color = Color.WHITE) -> void:
	draw_texture_rect(load(DIR + file + ".png"), box, false, tint)


func _draw_lock() -> void:
	draw_texture_rect(SeedBox.art("lock"), Rect2(28, 13, 24, 30), false)
	var price := int(info.get("price", 0))
	draw_style_box(SeedBox._pill(Color8(255, 250, 240), 10, Color8(90, 44, 18), 2), Rect2(9, 53, 60, 20))
	draw_texture_rect(QuestArt.icon("coin"), Rect2(13, 55, 16, 16), false)
	draw_string(HomeText.font(), Vector2(29, 68), str(price), HORIZONTAL_ALIGNMENT_CENTER, 36, 13, Color8(90, 44, 18))


func _draw_cooking(lit: bool) -> void:
	if lit:
		var flick := 1.0 if Motion.reduced else 1.0 + 0.055 * sin(_t * 12.0)
		_pic("flame", Rect2(39.0 - 15.0 * flick, 59.0 - 33.0 / flick, 30.0 * flick, 33.0 / flick))
	_pic("pan_open_" + color_key, Rect2(7, 2, 64, 41.8))
	var beat := fmod(_t, 1.5) / 1.5
	var jump := 0.0
	var tilt := 0.0
	if lit and not Motion.reduced and beat > 0.6:
		jump = float(HomeAnim.keys([0.6, 0.66, 0.72, 0.78, 0.86, 1.0], [0.0, -3.0, 0.0, -4.0, 0.0, 0.0], beat))
		tilt = float(HomeAnim.keys([0.6, 0.66, 0.72, 0.78, 0.86, 1.0], [0.0, -5.0, 0.0, 5.0, 0.0, 0.0], beat))
	var lift := _lift()
	draw_set_transform(Vector2(39, 32 + jump + lift), deg_to_rad(tilt))
	_pic("lid_" + color_key, Rect2(-26.5, -33, 53, 33))
	draw_set_transform(Vector2(0, lift))
	var seconds := maxf(1.0, float(info.get("seconds", 1.0)))
	var left := remaining()
	draw_style_box(SeedBox._pill(INK, 10, CREAM, 2), Rect2(12, 54, 54, 20))
	if lit:
		var share := clampf(1.0 - left / seconds, 0.0, 1.0)
		draw_style_box(SeedBox._pill(Color8(248, 170, 42), 8, Color.TRANSPARENT, 0), Rect2(14, 56, maxf(16.0, 50.0 * share), 16))
	draw_string_outline(HomeText.font(), Vector2(12, 69), clock_text(left), HORIZONTAL_ALIGNMENT_CENTER, 54, 13, 4, INK)
	draw_string(HomeText.font(), Vector2(12, 69), clock_text(left), HORIZONTAL_ALIGNMENT_CENTER, 54, 13, Color.WHITE)


## Pulinho de quando a panela chega ou é tocada.
func _lift() -> float:
	return 0.0 if Motion.reduced or _hop >= 1.0 else float(HomeAnim.keys([0.0, 0.3, 0.55, 0.75, 1.0], [0.0, -9.0, 0.0, -4.0, 0.0], _hop))


func _draw_ready(lift: float) -> void:
	_pic("pan_open_" + color_key, Rect2(7, 2, 64, 41.8))
	var beat := fmod(_t, 1.1) / 1.1
	var up := 0.0 if Motion.reduced or beat > 0.55 else sin(beat / 0.55 * PI) * 7.0
	var grow := 1.0 if Motion.reduced or _born > 0.42 else float(HomeAnim.keys([0.0, 0.6, 0.82, 1.0], [0.0, 1.2, 0.94, 1.0], _born / 0.42))
	if _food != null:
		var full := _food.get_size()
		var box := full * minf(48.0 / full.x, 42.0 / full.y) * grow
		draw_texture_rect(_food, Rect2(Vector2(39.0 - box.x / 2.0, 33.0 - up - box.y), box), false)
	draw_set_transform(Vector2(63, 3 + lift - up), 0.0, Vector2.ONE * grow)
	draw_texture_rect(load(CookV2.DIR + "cv_check.png"), Rect2(-12, -12, 24, 24), false)
	draw_set_transform(Vector2.ZERO)


## "4:59", "1h 20".
static func clock_text(seconds: float) -> String:
	var left := ceili(seconds)
	if left >= 3600:
		return "%dh %02d" % [left / 3600, left % 3600 / 60]
	return "%d:%02d" % [left / 60, left % 60]
