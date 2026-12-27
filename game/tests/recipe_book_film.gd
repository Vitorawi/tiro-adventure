extends "res://tests/kitchen_film.gd"
## Filme do Livro de receitas (NÃO é teste): a abertura, a lista, o filtro, um prato que falta, inventar na cozinha e a volta ao livro
## com a papinha nova que dá o título de Chef.
##   godot --path game --resolution 720x1560 --fixed-fps 30 -s res://tests/recipe_book_film.gd -- --quadros=<pasta>

const Fill := preload("res://tests/helpers/recipe_book_fill.gd")


func piece(node_name: String) -> Control:
	return main.find_child(node_name, true, false) as Control


func _run() -> void:
	cook = load("res://scripts/ui/cook_panel.gd")
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	Fill.setup(state)
	state.call("sync_recipe_titles")
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	_build_finger()
	await wait(1.0)
	_quiet()
	main.call("_on_world_requested", "house", "")
	main.call("show_screen", &"map")
	await wait(1.2)
	_quiet()
	(main.get("_notice").get("_queue") as Array).clear()
	main.get("_notice").call("finish_current")
	house = main.find_child("World_house", true, false) as Control
	house.call("open_station_tray", "stove", "")
	await wait(0.8)
	recording = true
	await wait(0.8)
	await tap(find("BookTab"))
	await wait(3.0)
	await tap(piece("BookType_sopinha"))
	await wait(2.0)
	await tap(piece("BookType_papinha"))
	await wait(2.0)
	await tap(piece("BookSeeAll"))
	await wait(1.9)
	await tap(piece("BookNext"))
	await wait(1.7)
	await tap(piece("BookIng_ovo"))
	await wait(1.7)
	var cells: Dictionary = piece("RecipeBookScreen").get("pages").get("spread").get("cells")
	for id: String in cells:
		if not bool(cells[id].get_meta("known")) and id.count("+") == 2:
			await tap(cells[id])
			break
	await wait(2.0)
	await tap(piece("BookInvent"))
	await wait(1.4)
	for item: String in ["carrot", "potato"]:
		await tap(find("InvCell_" + item))
		await wait(0.8)
	await wait(0.4)
	await tap(find("InvQueueButton"))
	await wait(4.6)
	await tap(find("BookTab"))
	await wait(12.5)
	recording = false
	print("QUADROS ", count)
	quit(0)
