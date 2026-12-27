extends "res://tests/kitchen_test.gd"
## Capturas e medidas do Livro de receitas (NÃO é teste da suíte; sai com erro se um texto não couber ou algo sair da tela).
##   godot --path game --resolution 360x780 -s res://tests/recipe_book_shots.gd -- --out=livro [--only=a,b]
## PNGs em build/screenshots/<out>/<largura>x<altura>_<tela>.png.

const Fill := preload("res://tests/helpers/recipe_book_fill.gd")

var only := ""


func book() -> Control:
	return main.find_child("RecipeBookScreen", true, false) as Control


func piece(node_name: String) -> Control:
	return book().find_child(node_name, true, false) as Control if book() != null else null


func snap(name: String, seconds: float = 0.5) -> void:
	await wait(seconds)
	if only != "" and not name.left(1) in only.split(","):
		return
	measure(name)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	image.save_png(ProjectSettings.globalize_path(folder + "%dx%d_%s.png" % [image.get_width(), image.get_height(), name]))


func measure(name: String) -> void:
	var screen := root.get_visible_rect().grow(1.0)
	for node: Node in book().find_children("*", "Label", true, false):
		var label := node as Label
		if label.is_visible_in_tree() and label.text != "" and label.modulate.a > 0.0:
			var wide := label.get_minimum_size().x
			if wide > label.size.x + 1.5 or bool(label.get_meta("lines_over", false)):
				check(false, "%s: '%s' (%s) não cabe: %.0f em %.0f" % [name, label.text, label.name, wide, label.size.x])
			var ink := Rect2(label.get_global_rect().get_center() - Vector2(wide / 2.0, 1), Vector2(wide, 2))
			if ink.intersects(screen) and not screen.encloses(ink):
				check(false, "%s: '%s' sai da tela" % [name, label.text])


func _open(focus: String = "") -> void:
	load("res://scripts/ui/recipe_book_ui.gd").call("open", focus)
	await wait(1.3)


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	cook = load("res://scripts/ui/cook_panel.gd")
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	Fill.setup(state)
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await wait(1.0)
	(main.get("_notice").get("_queue") as Array).clear()
	main.get("_notice").call("finish_current")
	await _open()
	await snap("a_abertura")
	await tap(piece("BookSeeAll"))
	await snap("b_lista", 1.4)
	await tap(piece("BookNext"))
	await snap("b_lista_2", 1.4)
	await tap(piece("BookIng_ovo"))
	await snap("c_filtro", 1.2)
	var known := ""
	var unknown := ""
	for id: String in book().get("pages").get("spread").get("cells"):
		var button: Button = book().get("pages").get("spread").get("cells")[id]
		if bool(button.get_meta("known")) and known == "": known = button.name
		if not bool(button.get_meta("known")) and unknown == "": unknown = button.name
	if known != "":
		await tap(piece(known))
		await snap("d_receita", 1.2)
		await tap(piece("BookBack"))
		await wait(0.8)
	await tap(piece(unknown))
	await snap("d_falta", 1.2)
	await tap(piece("BookType_mingau"))
	await snap("e_mingau", 1.4)
	await tap(piece("BookType_petisco"))
	await snap("e_petisco", 1.6)
	state.call("note_recipe_hint", "bloblo")
	state.call("_recipe_source", "eggs")
	await _open("secrets")
	await snap("f_secreta")
	# Prato novo que vira título: a festa.
	await _open("papinha")
	load("res://scripts/ui/recipe_book_ui.gd").call("close_current", true)
	Fill.make(state, "papinha", ["cenoura", "batata", "ovo"], 1, 1)
	load("res://scripts/ui/recipe_book_ui.gd").call("open")
	for i in 9:
		await snap("g_festa_%d" % i, 0.95)
	print("PRONTO, falhas: ", failures)
	quit(int(failures > 0))
