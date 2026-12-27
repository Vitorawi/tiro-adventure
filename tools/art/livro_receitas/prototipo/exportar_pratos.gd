extends SceneTree
## Grava os pratos (d_*.png) e os ingredientes (i_*.png) do jogo numa pasta, para o montar.py.
## godot --headless --path game -s ../tools/art/livro_receitas/prototipo/exportar_pratos.gd -- /pasta/de/saida

const DRAWN := {
	"papinha_cenoura_batata": "puppy_mash", "papinha_batata_ovo": "egg_mash", "mingau_aveia_banana": "banana_mash",
	"petisco_cenoura": "carrot_snack", "papinha_de_peixe": "fish_mash", "sopinha_de_legumes": "vegetable_soup",
}
const FIXED := ["sweet_potato_chips", "corn_crunch", "egg_scramble", "mint_snack", "lambari_crunch", "apple_biscuit", "oat_biscuit", "milk_porridge", "fish_stew"]
const INVENTED := [
	["papinha", ["abobrinha", "ovo"]], ["papinha", ["batata_doce", "milho"]], ["petisco", ["maca", "melancia"]],
	["mingau", ["arroz", "banana"]], ["sopinha", ["milho", "ovo", "abobrinha"]], ["biscoito", ["aveia", "banana"]],
]


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var db: Node = root.get_node("Database")
	var dish_art: GDScript = load("res://scripts/ui/dish_art.gd")
	var wood: GDScript = load("res://scripts/ui/station_wood.gd")
	var orders: GDScript = load("res://scripts/ui/kitchen_orders.gd")
	for dish: Dictionary in db.dishes.named:
		var found: Array[String] = []
		for ingredient: String in dish.ingredients:
			if ingredient not in found:
				found.append(ingredient)
		var texture: Texture2D = wood.food_texture(DRAWN[dish.id]) if DRAWN.has(dish.id) else null
		if texture == null:
			texture = dish_art.compose(str(dish.type), found)
		_save(texture, out + "/d_%s.png" % dish.id)
	for id: String in FIXED:
		_save(wood.food_texture(id), out + "/d_%s.png" % id)
	for pair: Array in INVENTED:
		var items: Array[String] = []
		items.assign(pair[1])
		_save(dish_art.compose(pair[0], items), out + "/d_inv_%s_%s.png" % [pair[0], "_".join(items)])
	for ingredient: String in db.dishes.ingredients:
		_save(orders.item_icon(str(db.dishes.ingredients[ingredient].items[0])), out + "/i_%s.png" % ingredient)
	quit()


func _save(texture: Texture2D, path: String) -> void:
	if texture == null:
		return
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	image.save_png(path)
