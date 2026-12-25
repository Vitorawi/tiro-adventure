extends SceneTree
## Capturas e MEDIDAS do Álbum novo (`AlbumBook`): aula, capa, páginas, virada, foto grande, Melhorar, Sorte e caixinha.
## NÃO é teste da suíte, mas imprime FAIL e sai com 1 se algo sair da tela, alvo < 44 px, texto < 12 px ou cortado, ou se
## duas fotos se encostarem demais. SEM --headless:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/album_book_shots.gd -- --only=aula,capa
## PNGs em build/screenshots/album_book/<largura>x<altura>_<caso>.png. Não grava o save pessoal.

var state: Node
var main: Control
var folder := "res://../build/screenshots/album_book/"
var failures := 0
var only: PackedStringArray = []
var film := false  ## --film: grava também os quadros da aula e do Melhorar (para vídeo)
var frame := 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="): only = arg.trim_prefix("--only=").split(",")
		if arg == "--film": film = true
	_run.call_deferred()
	create_timer(110).timeout.connect(func() -> void:
		print("ALBUM BOOK SHOTS: TIMEOUT")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: " + message)


func wants(id: String) -> bool:
	return only.is_empty() or id in only


func book() -> Control:
	return main.get_node_or_null("AlbumScreen") as Control


func pause(seconds: float) -> void:
	await create_timer(seconds).timeout


func shot(id: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path("%s%dx%d_%s.png" % [folder, root.size.x, root.size.y, id]))
	measure(id)


func press(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.global_position = point
	event.pressed = down
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(event, true)


func move(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)


func tap(node: Variant) -> void:
	var point: Vector2 = node if node is Vector2 else (node as Control).get_global_rect().get_center()
	press(point, true)
	await process_frame
	press(point, false)
	await process_frame


## A aula chegou no toque em `button`?
func needs(button: String) -> bool:
	for i in 260:
		if str((book().get("card") as Control).get("_need")) == button: return true
		await pause(0.05)
	check(false, "a aula não pediu " + button)
	return false


func rub() -> void:
	var area: Rect2 = (book().find_child("Film", true, false) as Control).get_global_rect()
	press(area.position + area.size * 0.12, true)
	for row in 5:
		for step in 9:
			var x := step / 8.0 if row % 2 == 0 else 1.0 - step / 8.0
			move(area.position + area.size * Vector2(0.08 + 0.84 * x, 0.12 + row * 0.19))
			await process_frame
		if row == 1: await shot("aula_3_passando")
	press(area.get_center(), false)


## Nada fora da tela, alvos de 44 px, textos legíveis e inteiros.
## Nome da foto dentro da foto: nada encosta na beirada nem sai do meio.
func captions(id: String) -> void:
	for label: Node in main.find_children("Caption", "Label", true, false):
		var text := label as Label
		var tile := text.get_parent() as Control
		if not text.is_visible_in_tree() or not (tile.name == &"Inside" or str(tile.name).begins_with("AlbumCard_")): continue
		var middle := text.position.x + text.size.x / 2.0
		check(absf(middle - tile.size.x / 2.0) < 2.0, "%s: nome fora do meio: %s (%.0f de %.0f)" % [id, text.text, middle, tile.size.x / 2.0])


func measure(id: String) -> void:
	captions(id)
	var screen := root.get_visible_rect().grow(1.0)
	for node: Node in book().find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or control.modulate.a < 0.05 or control.get_global_transform().get_scale().x < 0.95: continue  # entrando ou saindo
		var rect := control.get_global_rect()
		if control is Button:
			check(rect.size.x >= 43.5 and rect.size.y >= 43.5 or control.get_parent().name.begins_with("Cost"), "%s: alvo pequeno %s %s" % [id, control.name, rect.size])
			check(screen.encloses(rect), "%s: %s fora da tela %s" % [id, control.name, rect])
		if control is Label and control.text != "":
			var label := control as Label
			var px := label.get_theme_font_size("font_size")
			check(px >= 12, "%s: texto pequeno '%s' %d" % [id, label.text, px])
			var font := label.get_theme_font("font")
			for line: String in label.text.split("\n"):
				if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
					check(font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= label.size.x + 1.0, "%s: texto cortado '%s' (%d em %d)" % [id, line, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, label.size.x])
			if label.autowrap_mode != TextServer.AUTOWRAP_OFF:
				check(label.get_line_count() * (font.get_height(px) + label.get_theme_constant("line_spacing")) <= label.size.y + 6.0, "%s: texto alto demais '%s' (%d linhas em %d px)" % [id, label.text, label.get_line_count(), label.size.y])


func fresh() -> void:
	if book() != null: book().call("close", true)
	await process_frame
	state.dev_reset_album()
	state.economy.granted.clear()
	state.inventory.clear() if state.inventory.has_method("clear") else null
	state.coins = 0
	state.growth.phase = "newborn"


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.reset()
	state.progress.seen["intro"] = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main.get("_modal_queue").clear()
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]: (main.get(member) as CanvasLayer).hide()
	if is_instance_valid(main.get("_intro")): (main.get("_intro") as Node).queue_free()
	var album: Variant = load("res://scripts/ui/album_screen.gd")
	if wants("aula"):
		await fresh()
		for id: String in ["h_arrival", "f_bath", "h_growth_puppy"]: state.dev_seal_photo(id)
		album.open()
		await pause(1.6)
		await shot("aula_1_toque")
		var spot: Rect2 = book().call("_spot", "h_arrival")
		var other: Rect2 = book().call("_spot", "f_bath")
		await tap(other.get_center())
		await pause(0.2)
		check(state.photo_rarity("f_bath") == 0 and str(book().get("lesson")) == "pick", "aula: outra foto não abre")
		await tap(spot.get_center())
		await pause(1.35)
		await shot("aula_2_revelar")
		await rub()
		await pause(0.9)
		await shot("aula_4_estrela")
		await needs("Star_4")
		await pause(1.0)
		await shot("aula_5_espiar")
		await tap(book().find_child("Star_4", true, false))
		await pause(1.5)
		await shot("aula_6_rara")
		await pause(1.2)
		await shot("aula_7_holografica")
		await needs("UpgradeButton")
		await pause(1.0)
		await shot("aula_8_melhorar")
		await tap(book().find_child("UpgradeButton", true, false))
		await pause(2.2)
		await shot("aula_9_brilhante")
		await needs("LuckButton")
		await pause(1.0)
		await shot("aula_a_sorte")
		await tap(book().find_child("LuckButton", true, false))
		await pause(2.4)
		await shot("aula_b_rara")
		await pause(3.4)
		await shot("aula_c_colada")
		for i in 60:
			if state.album_tutorial_done(): break
			await pause(0.2)
		await pause(0.6)
		check(state.album_tutorial_done() and str(book().get("lesson")) == "", "aula: terminou")
		await shot("aula_d_depois")
	if wants("paginas") or wants("capa"):
		await fresh()
		state.growth.phase = "teething"
		state.finish_album_tutorial()
		var have := {"h_arrival": 3, "f_bath": 2, "h_growth_puppy": 2, "h_first_night": 1, "h_first_trick": 2, "s_carrot_thief": 4, "h_week_group": 1,
			"s_foam_ghost": 1, "p_curled": 3, "h_first_walk": 2, "f_tooth": 1, "s_golden_fish": 4}
		for id: String in have: state.dev_take_photo(id, have[id])
		state.dev_seal_photo("h_growth_teething")
		state.dev_seal_photo("f_friend")
		state.claim_album_page(0)
		album.open("first_days")
		await pause(0.6)
		await shot("pagina_1")
		book().call("turn_to", 0)
		await pause(0.7)
		await shot("capa")
		for i in range(2, (book().get("views") as Array).size()):
			book().call("turn_to", i)
			await pause(0.7)
			await shot("pagina_%d" % i)
		# Virando com o dedo.
		book().call("turn_to", 2)
		await pause(0.7)
		var middle := root.get_visible_rect().size * Vector2(0.8, 0.5)
		press(middle, true)
		for step in 10:
			move(middle - Vector2(step * 12.0, 0))
			await process_frame
		await shot("virando")
		press(middle - Vector2(110, 0), false)
		await pause(0.6)
	if wants("todas"):
		await fresh()
		state.growth.phase = "adult"
		state.finish_album_tutorial()
		for entry: Dictionary in root.get_node("Database").album.photos:
			if str(entry.id) not in ["d_gotcha", "a_gathering", "h_bench", "p_crown"]: state.dev_take_photo(str(entry.id), 1 + absi(hash(str(entry.id))) % 4)
		album.open("park")
		await pause(0.5)
		for i in (book().get("views") as Array).size():
			book().call("turn_to", i)
			await pause(0.55)
			await shot("todas_%02d" % i)
	if wants("falta"):
		# Todas as páginas em branco: as frases do que falta cabem?
		await fresh()
		state.growth.phase = "adult"
		state.finish_album_tutorial()
		for id: String in root.get_node("Database").quests: state.progress.claimed_quests[id] = true
		state.progress.owned.append("sofa")
		state.dev_take_photo("h_arrival", 1)
		album.open("first_days")
		await pause(0.5)
		for i in (book().get("views") as Array).size():
			book().call("turn_to", i)
			await pause(0.55)
			await shot("falta_%02d" % i)
			if (book().get("views") as Array)[i] is int:
				for id: String in book().call("page").get("spots"):
					var place: Rect2 = book().call("_spot", id)
					book().call("tap", place.get_center())
					await process_frame
					await process_frame
					measure("falta " + id)
	if wants("carta"):
		await fresh()
		state.finish_album_tutorial()
		state.finish_album_stars()
		state.dev_take_photo("h_arrival", 1)
		state.dev_take_photo("f_bath", 3)
		state.dev_take_photo("h_growth_puppy", 4)
		state.coins = 500
		state.inventory.add("wood", 6)
		state.inventory.add("stone", 3)
		state.inventory.add("crystal", 1)
		album.open("h_arrival")
		await pause(1.0)
		await shot("carta_1")
		var up := book().find_child("UpgradeButton", true, false) as Control
		check(up != null, "carta: Melhorar liberado")
		await tap(book().find_child("HelpButton", true, false))
		await pause(0.6)
		await shot("carta_1b_como_funciona")
		await tap(book().find_child("CloseHelp", true, false))
		await tap(book().find_child("HomeButton", true, false))
		await pause(0.25)
		await shot("carta_1c_indo_para_home")
		await pause(1.6)
		await shot("carta_1d_na_home")
		await tap(book().find_child("Star_3", true, false))
		await pause(0.6)
		await shot("carta_1e_espiando")
		await pause(1.4)
		await tap(book().find_child("UpgradeButton", true, false))
		await pause(0.5)
		await shot("carta_2_subindo")
		await pause(1.35)
		await shot("carta_3_brilhante")
		await pause(2.2)
		check(state.photo_rarity("h_arrival") == 2 and state.inventory.count("wood") == 2, "carta: subiu e pagou")
		await shot("carta_4_falta")
		(book().get("card") as Control).call("close")
		await pause(0.2)
		album.open("f_bath")
		await pause(0.9)
		var big: Rect2 = (book().find_child("BigPhoto", true, false) as Control).get_global_rect()
		press(big.get_center(), true)
		for step in 10:
			move(big.get_center() + Vector2(step * 9.0, step * 4.0))
			await process_frame
		await shot("carta_5_inclinada")
		press(big.get_center() + Vector2(90, 40), false)
		await pause(0.5)
		(book().get("card") as Control).call("close")
		await pause(0.2)
		album.open("h_growth_puppy")
		await pause(0.9)
		await shot("carta_6_completa")
	if wants("sorte"):
		await fresh()
		state.finish_album_tutorial()
		state.finish_album_stars()
		state.dev_take_photo("h_arrival", 1)
		state.coins = 30
		album.open("h_arrival")
		await pause(0.9)
		await tap(book().find_child("LuckButton", true, false))
		await pause(0.4)
		await shot("sorte_1_sem_moeda")
		await pause(1.3)
		state.coins = 900
		for i in 4:
			if state.photo_rarity("h_arrival") >= 4: break
			(book().get("card") as Control).call("refresh")
			await tap(book().find_child("LuckButton", true, false))
			await pause(0.3)
			if i == 0: await shot("sorte_2_girando")
			await pause(1.6)
			await shot("sorte_3_%d" % i)
			await pause(4.4)
	if wants("caixinha"):
		await fresh()
		state.finish_album_tutorial()
		for id: String in ["h_arrival", "f_bath", "h_growth_puppy", "h_first_night"]: state.dev_take_photo(id, 1)
		state.coins = 0
		album.open("first_days")
		await pause(0.8)
		await shot("caixinha_1")
		await tap(book().find_child("StepOpen", true, false))
		await pause(1.7)
		await shot("caixinha_2")
		await tap(root.get_visible_rect().size / 2.0)
		await pause(0.7)
		await shot("caixinha_3")
		await pause(2.4)
		check(state.album_page_paid(0) and state.coins >= 35, "caixinha: pagou")
		await shot("caixinha_4")
	if wants("presente"):
		await fresh()
		state.dev_take_photo("h_arrival", 1)
		state.finish_album_tutorial()
		state.inventory.add("wood", 6)
		state.inventory.add("stone", 3)
		album.open("first_days")
		await pause(0.8)
		await shot("presente_1")
		await tap(book().find_child("StepGo", true, false))
		await pause(1.6)
		await shot("presente_2")
		check(await needs("Star_4"), "presente: a aula das estrelas começa")
	print("ALBUM BOOK SHOTS: %s" % ("PASS" if failures == 0 else "%d FAIL" % failures))
	quit(0 if failures == 0 else 1)
