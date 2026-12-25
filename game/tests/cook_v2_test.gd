extends SceneTree
## Peças `cv_*` da casca v2: (1) cada PNG tem a borda desenhada (alpha > 200) onde `CookV2.CORE` diz; (2) a fileira de bolinhas do
## Livro de receitas nas quatro telas. O fogão tem tela própria (`kitchen_test`, `kitchen_rules_test`).
## --headless --path game -s res://tests/cook_v2_test.gd

const SIZES: Array[Vector2i] = [Vector2i(360, 737), Vector2i(360, 780), Vector2i(390, 844), Vector2i(412, 915)]
const EPS := 0.6

var failures := 0
var state: Node
var main: Control


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("COOK V2: " + message)


func frames(count: int = 3) -> void:
	for i in count:
		await process_frame


# --- 1. Bordas desenhadas ---------------------------------------------------------------

func _check_core() -> void:
	var core: Dictionary = load("res://scripts/ui/cook_v2.gd").CORE
	for piece: String in core:
		var path := "res://assets/sprites/ui/cook_v2/cv_%s.png" % piece
		var image := (load(path) as Texture2D).get_image() if ResourceLoader.exists(path) else null
		check(image != null, "cv_%s.png existe" % piece)
		if image == null:
			continue
		var x0 := image.get_width()
		var y0 := image.get_height()
		var x1 := -1
		var y1 := -1
		for y in image.get_height():
			for x in image.get_width():
				if image.get_pixel(x, y).a8 > 200:
					x0 = mini(x0, x)
					y0 = mini(y0, y)
					x1 = maxi(x1, x)
					y1 = maxi(y1, y)
		var expected: Array = core[piece]
		var got := [image.get_width(), image.get_height(), x0, y0, x1 + 1, y1 + 1]  # CORE guarda o fim exclusivo
		check(got == expected, "CORE de %s = %s (PNG: %s)" % [piece, expected, got])


# --- 2. Alinhamento ---------------------------------------------------------------------

func reset_world() -> void:
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("dev_week_goto", 7)
	state.call("_mark_all_seen")
	state.set("coins", 5000)
	for id: String in state.get("stations"):
		state.get("stations")[id].queue.clear()
	state.get("inventory").call("from_dict", {})
	state.set("animals", {})


func _near(a: float, b: float, message: String) -> void:
	check(absf(a - b) <= EPS, "%s (%.2f x %.2f)" % [message, a, b])


## Retângulo global do nó (é um Control sem escala própria).
func _rect(target: Control) -> Rect2:
	return target.get_global_rect()


func _run() -> void:
	_check_core()
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	Motion.reduced = true
	reset_world()
	for window_size in SIZES:
		root.size = window_size
		await frames(3)
		main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
		root.add_child(main)
		await frames(4)
		for member: String in ["_celebration", "_welcome", "_walk_result"]:
			(main.get(member) as CanvasLayer).hide()
		main.set("_modal_queue", [] as Array[Callable])
		var size := Vector2i(root.get_visible_rect().size.round())
		await _audit_book_tabs("%dx%d" % [size.x, size.y])
		main.queue_free()
		await frames(3)
	print("COOK V2: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


## Bolinhas de tipo grandes (56 px; na tela lógica de 360, pelo menos 50; o mesmo passo nas três telas): cinco inteiras à vista, sem encostar uma na outra.
var tab_steps := {}


func _audit_tabs(label: String, pattern: String, scroll_name: String, root_node: Control) -> void:
	var host: Control = root_node
	var clip := _rect(host.find_child(scroll_name, true, false) as Control)
	var cards: Array = host.find_children(pattern, "Control", true, false)
	cards.sort_custom(func(a: Control, b: Control) -> bool: return a.position.x < b.position.x)
	var full := 0
	for card: Control in cards:
		var disc := _rect(card.get_node("Art") as Control)
		check(card.size.x >= (55.0 if root.get_visible_rect().size.x >= 380.0 else 50.0), "%s: bolinha de %.1f px" % [label, card.size.x])
		if clip.grow(0.5).encloses(Rect2(card.global_position, Vector2(card.size.x, card.size.x))):
			full += 1
		var name_label := card.get_node("Name") as Label
		check(name_label.get_theme_font_size("font_size") >= 12, "%s: nome %s com %d px" % [label, name_label.text, name_label.get_theme_font_size("font_size")])
		check(disc.size.x > 0.0, "%s: bolinha sem arte" % label)
	check(full >= mini(5, cards.size()), "%s: só %d bolinhas inteiras" % [label, full])
	# A primeira bolinha e a seta ficam longe da madeira, com a mesma folga dos dois lados.
	var g: Object = (root_node).get("geo")
	var arrow_name: String = "BookTypeArrow"
	var arrow_node := host.find_child(arrow_name, true, false) as Control
	var left_gap := _rect(cards[0] as Control).position.x - float(g.get("cream_l"))
	check(left_gap >= 8.0, "%s: bolinhas a %.1f px da madeira" % [label, left_gap])
	if arrow_node != null and arrow_node.visible:
		_near(float(g.get("cream_r")) - _rect(arrow_node).end.x, left_gap, "%s: seta com a mesma folga das bolinhas" % label)
	if cards.size() > 1:
		var step: float = (cards[1] as Control).position.x - (cards[0] as Control).position.x
		check(step - (cards[0] as Control).size.x >= 3.0, "%s: bolinhas encostadas (passo %.1f)" % [label, step])
		var width := str(snappedf(root.get_visible_rect().size.x, 1.0))
		if not tab_steps.has(width):
			tab_steps[width] = step
		if cards.size() >= 5:
			check(absf(float(tab_steps[width]) - step) < 0.6, "%s: passo %.1f diferente do das outras telas (%.1f)" % [label, step, tab_steps[width]])


## O Livro de receitas usa a mesma fileira.
func _audit_book_tabs(label: String) -> void:
	var book: Script = load("res://scripts/ui/recipe_book_panel.gd")
	book.call("open", "")
	await frames(4)
	var screen := main.find_child("RecipeBookScreen", true, false) as Control
	check(screen != null, "%s: livro abre" % label)
	if screen != null:
		_audit_tabs(label + " livro", "BookType_*", "BookTypes", screen)
	book.call("close_current", true)
	await frames(3)
