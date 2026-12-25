class_name KitchenChip
extends Button
## Bolinha de tipo de prato da caixa da cozinha. Em Cozinhar é o filtro; em Inventar acende o que os ingredientes da panela
## podem virar: "new" (o "?", ainda não inventado), "old" (✓, já conhecido), "dark" (assim não dá).

const TALL := 52.0

var mark := ""
var _disc: TextureRect
var _on: TextureRect
var _bowl: TextureRect
var _name: Label
var _badge: TextureRect


func _init(node_name: String, text: String, icon: Texture2D, wide: float, action: Callable) -> void:
	name = node_name
	flat = true
	focus_mode = Control.FOCUS_NONE
	size = Vector2(wide, TALL)
	custom_minimum_size = size
	pivot_offset = size / 2.0
	for phase: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(phase, StyleBoxEmpty.new())
	var mid := wide / 2.0
	_disc = SeedBox.pic(self, load("res://assets/sprites/ui/recipe_book/rb_tab.png") as Texture2D, Rect2(mid - 20, -1, 40, 40), "Disc")
	_on = SeedBox.pic(self, load("res://assets/sprites/ui/recipe_book/rb_tab_on.png") as Texture2D, Rect2(mid - 24.5, -5, 49, 48), "DiscOn")
	_bowl = SeedBox.pic(self, icon, Rect2(mid - 14, 5, 28, 27), "Icon")
	_name = HomeUi.text(self, text, Rect2(-6, 37, wide + 12.0, 15), 12, Color("fff3dc"), Color("3c1604"), 4, "Text")
	_badge = SeedBox.pic(self, null, Rect2(mid - 25, -5, 19, 19), "Badge")
	pressed.connect(action)
	button_down.connect(func() -> void: create_tween().tween_property(self, "scale", Vector2.ONE * 0.92, 0.07))
	button_up.connect(func() -> void: create_tween().tween_property(self, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	dress(false, "")


## Devolve true se acabou de acender (vira "new" ou "old").
func dress(chosen: bool, new_mark: String) -> bool:
	set_meta("selected", chosen)
	set_meta("mark", new_mark)
	var lit := new_mark in ["new", "old"] and mark not in ["new", "old"]
	mark = new_mark
	_on.visible = chosen
	_disc.visible = not chosen
	var dark := new_mark == "dark"
	_disc.modulate = Color(0.72, 0.58, 0.44) if dark else Color.WHITE
	_bowl.modulate = Color(0.55, 0.47, 0.4, 0.7) if dark else Color.WHITE
	_name.modulate.a = 0.62 if dark else 1.0
	_badge.visible = new_mark in ["new", "old"]
	if _badge.visible:
		_badge.texture = CookV2.tex("mystery_bowl" if new_mark == "new" else "check")
	if lit and is_inside_tree() and not Motion.reduced:
		Motion.pop_in(_badge)
	return lit
