extends SceneTree
## O Álbum na tela (`AlbumBook`), por toques de verdade: a aula sem atalho para outra foto, revelar com o dedo, virar a
## página, o que falta com Ir, Melhorar, Sorte, caixinha, capa, saves de antes e a casca de volta ao fechar.

var state: Node
var main: Control
var failures := 0
var gone: Array = []


func _initialize() -> void:
	_run.call_deferred()
	create_timer(110).timeout.connect(func() -> void:
		print("ALBUM BOOK TEST: TIMEOUT")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Álbum: " + message)


func album() -> GDScript:
	return load("res://scripts/ui/album_screen.gd")


func book() -> Control:
	return main.get_node_or_null("AlbumScreen") as Control


func node(id: String) -> Control:
	return book().find_child(id, true, false) as Control if book() != null else null


## À vista e atendendo (os botões da barra que agora não servem ficam pálidos no lugar).
func shown(id: String) -> bool:
	var one := node(id)
	return one != null and one.is_visible_in_tree() and not (one is BaseButton and (one as BaseButton).disabled)


func pause(seconds: float) -> void:
	await create_timer(seconds).timeout


func until(done: Callable, seconds := 6.0) -> bool:
	var left := seconds
	while left > 0.0:
		if done.call(): return true
		await pause(0.05)
		left -= 0.05
	return bool(done.call())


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


func tap(point: Vector2) -> void:
	press(point, true)
	await process_frame
	press(point, false)
	await process_frame


func tap_node(id: String) -> void:
	check(shown(id), id + " na tela")
	if shown(id): await tap(node(id).get_global_rect().get_center())


func tap_photo(id: String) -> void:
	await tap((book().call("_spot", id) as Rect2).get_center())


func rub() -> void:
	var area := node("Film").get_global_rect()
	press(area.position + area.size * 0.1, true)
	for row in 5:
		for step in 7:
			move(area.position + area.size * Vector2(0.08 + 0.14 * (step if row % 2 == 0 else 6 - step), 0.12 + row * 0.19))
			await process_frame
	press(area.get_center(), false)


func card() -> Control:
	return book().get("card") as Control


## A aula chegou no toque em `button`?
func needs(button: String) -> bool:
	return await until(func() -> bool: return str(card().get("_need")) == button and shown(button), 14.0)


func text() -> String:
	return str((node("StepText") as Label).text).replace("\n", " ")


func fresh() -> void:
	album().call("close")
	await process_frame
	state.dev_reset_album()
	state.economy.granted.clear()
	state.inventory.counts.clear()
	state.coins = 0
	state.growth.phase = "newborn"


func _run() -> void:
	root.size = Vector2i(360, 780)
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.reset()
	state.progress.seen["intro"] = true
	# Casca de mentira: o Álbum não depende dela (esconder o HUD e devolver a tela estão no `home_care_test`).
	printerr("pronto %d ms" % Time.get_ticks_msec())
	main = Control.new()
	main.name = "Main"
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(main)
	await process_frame
	root.get_node("Events").world_requested.connect(func(world: String, place: String) -> void: gone.append([world, place]))
	# `-- --only=_pages,_card` roda só essas partes.
	var only := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="): only = arg.trim_prefix("--only=")
	for part: Callable in [_lesson, _half_lesson, _old_save, _pages, _card, _luck_and_cover, _box]:
		if only != "" and str(part.get_method()) not in only.split(","):
			load("res://scripts/ui/motion.gd").set("reduced", true)
			continue
		await part.call()
		printerr("%s ok %d ms" % [part.get_method(), Time.get_ticks_msec()])
		load("res://scripts/ui/motion.gd").set("reduced", true)  # a aula roda com as animações; o resto, sem elas
	print("ALBUM BOOK TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _lesson() -> void:
	await fresh()
	for id: String in ["h_arrival", "f_bath", "h_growth_puppy"]: state.dev_seal_photo(id)
	album().call("open", "f_bath")
	await pause(0.3)
	check(str(book().get("lesson")) == "pick" and not shown("CloseAlbum") and not shown("NextPage"), "a aula começa, qualquer que seja a entrada")
	check(text() == "Tirei fotos dele! Toque nesta.", "a Laís aponta a foto: " + text())
	for id: String in ["f_bath", "h_growth_puppy"]:
		await tap_photo(id)
		await pause(0.1)
	press(Vector2(300, 400), true)
	move(Vector2(200, 400))
	move(Vector2(60, 400))
	press(Vector2(60, 400), false)
	await pause(0.1)
	book().call("back")
	album().call("open", "h_growth_puppy")
	await pause(0.2)
	check(state.photo_rarity("f_bath") == 0 and state.photo_rarity("h_growth_puppy") == 0 and not shown("AlbumCard") and str(book().get("lesson")) == "pick",
		"nenhuma outra foto se abre na aula")
	await tap_photo("h_arrival")
	check(await until(func() -> bool: return shown("Film")), "o filme cobre a foto")
	await pause(0.5)
	check(state.photo_rarity("h_arrival") == 0 and text() == "Ela está escondida! Passe o dedo na foto.", "tocar não revela: é passar o dedo")
	check(shown("RubTip") and await until(func() -> bool: return shown("RubHand")), "a foto diz Passe o dedo e a mãozinha mostra")
	await tap(node("Film").get_global_rect().get_center())
	check(state.photo_rarity("h_arrival") == 0 and not shown("RubHand"), "um toque só não revela e a mão sai da frente")
	check(await until(func() -> bool: return shown("RubHand") and shown("RubTip"), 2.0), "e volta logo a mostrar")
	await rub()
	check(state.photo_rarity("h_arrival") == 1 and not shown("RubTip"), "o dedo revelou a foto (1 estrela)")
	check(await needs("Star_4") and await until(func() -> bool: return text().contains("até 4")), "a Laís pede para espiar: " + text())
	await tap_node("Star_2")
	check(str(card().get("_need")) == "Star_4" and int(card().get("_level")) == 1, "outro toque não atrapalha")
	await tap_node("Star_4")
	check(await until(func() -> bool: return int(card().get("_level")) == 4) and state.photo_rarity("h_arrival") == 1, "espia a holográfica sem ganhar nada")
	check(await needs("UpgradeButton") and shown("UpgradeButton") and not shown("LuckButton"), "agora só o Melhorar")
	check(int(card().get("_level")) == 1, "a foto voltou a ser como é")
	await tap_node("UpgradeButton")
	check(await needs("LuckButton") and state.photo_rarity("h_arrival") == 2 and state.coins == 0, "Melhorar de presente: 2 estrelas, sem cobrar")
	check(shown("LuckButton") and not shown("UpgradeButton"), "agora só a Sorte")
	await tap_node("LuckButton")
	check(await until(func() -> bool: return state.photo_rarity("h_arrival") == 3) and state.coins == 0, "Sorte de presente: 3 estrelas")
	check(await until(func() -> bool: return str(book().get("lesson")) == "", 14.0) and not state.album_stars_pending(), "a aula acaba sozinha")
	check(state.album_tutorial_done() and state.album_unlocked(), "aula cumprida, fotos liberadas")
	await until(func() -> bool: return shown("StepOpen"))
	check(shown("CloseAlbum") and shown("StepOpen") and text().contains("2 fotos novas"), "agora a faixa chama as outras: " + text())
	await tap_node("StepOpen")
	check(await until(func() -> bool: return shown("Film")), "e o botão Revelar abre a próxima")
	await pause(0.5)
	await tap_node("CloseCard")
	await pause(0.2)
	check(state.photo_rarity("f_bath") == 0 and state.photo_sealed("f_bath") == 1 and not shown("AlbumCard"), "fechar no meio não gasta a foto")
	album().call("close")
	await process_frame
	check(not album().call("is_open") and book() == null, "fechar tira o Álbum da tela")


## O app fechou com a foto da chegada já revelada: a aula não trava nem repete.
func _half_lesson() -> void:
	await fresh()
	for id: String in ["h_arrival", "f_bath"]: state.dev_seal_photo(id)
	state.open_photo_card("h_arrival")
	check(not state.album_tutorial_done(), "aula no meio")
	album().call("open")
	await pause(0.2)
	check(state.album_tutorial_done() and str(book().get("lesson")) == "" and shown("CloseAlbum"), "abre normal, sem repetir o gesto")
	album().call("open", "first_days")
	state.open_photo_card("f_bath")
	await until(func() -> bool: return text() == "Quer deixar uma foto mais bonita?")
	check(text() == "Quer deixar uma foto mais bonita?", "a aula das estrelas fica no convite: " + text())
	await tap_node("StepGo")
	check(await needs("Star_4") and shown("CloseCard") and not shown("HomeButton"), "e continua na foto grande, com o X à vista")
	await tap_node("Star_4")
	check(await needs("UpgradeButton"), "espiou")
	await tap_node("UpgradeButton")
	check(await needs("LuckButton"), "melhorou")
	# O jogo fecha no meio: a volta só falta a Sorte.
	album().call("close")
	await process_frame
	check(state.photo_rarity("h_arrival") == 2 and state.album_stars_pending(), "parou na metade")
	album().call("open", "h_arrival")
	check(await needs("LuckButton") and not shown("UpgradeButton"), "a volta pula o que já foi")
	await tap_node("LuckButton")
	check(await until(func() -> bool: return shown("CloseCard") and shown("UpgradeButton") or shown("FetchButton"), 9.0), "no fim fica o painel de sempre")
	check(state.photo_rarity("h_arrival") == 3 and not state.album_stars_pending() and state.coins == 0, "3 estrelas, tudo de presente")


## Quem já tinha terminado a aula antiga (save de antes do Álbum novo): nada tranca, o convite é opcional, dá para sair
## no meio, e fechar o jogo depois do presente não dá outro.
func _old_save() -> void:
	await fresh()
	for id: String in ["h_arrival", "f_bath"]: state.dev_take_photo(id, 1)
	var old: Dictionary = state.to_dict()
	old.album.tutorial = {"step": 6, "done": true, "more_step": 0, "more_done": false}
	state.from_dict(JSON.parse_string(JSON.stringify(old)))
	check(state.album_unlocked() and state.album_tutorial_done(), "save antigo: as fotos continuam livres")
	album().call("open", "f_bath")
	check(await until(func() -> bool: return shown("UpgradePanel") and shown("CloseCard")), "outra foto abre no painel de sempre")
	check(not card().get("lesson") and not card().get("busy"), "sem aula nenhuma")
	await pause(0.5)
	await tap_node("CloseCard")
	await pause(0.3)
	check(text() == "Quer deixar uma foto mais bonita?", "a aula é só um convite: " + text())
	await tap_photo("h_arrival")
	check(await needs("Star_4") and shown("CloseCard"), "a foto da chegada mostra a aula, com o X")
	await tap_node("CloseCard")
	await pause(0.4)
	check(not shown("AlbumCard") and album().call("is_open") and shown("CloseAlbum") and not card().get("lesson"), "o X sai no meio da aula")
	await tap_photo("h_arrival")
	check(await needs("Star_4"), "e ela recomeça quando quiser")
	await tap_node("Star_4")
	check(await needs("UpgradeButton") and shown("CloseCard"), "o X volta a cada espera")
	await tap_node("UpgradeButton")
	check(await needs("LuckButton") and state.photo_rarity("h_arrival") == 2, "melhorou de presente")
	album().call("close")
	await process_frame
	state.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	check(not state.photo_upgrade_free("h_arrival") and state.photo_luck_free("h_arrival"), "depois de reabrir o jogo só falta a Sorte")
	old = state.to_dict()
	old.album.tutorial = {"step": 6, "done": true, "more_step": 6, "more_done": true}
	state.from_dict(JSON.parse_string(JSON.stringify(old)))
	album().call("open", "h_arrival")
	check(await until(func() -> bool: return shown("UpgradePanel") and shown("CloseCard") and not card().get("lesson")), "quem fez as duas partes não vê aula")
	album().call("close")
	await process_frame


func _pages() -> void:
	await fresh()
	state.finish_album_tutorial()
	state.finish_album_stars()
	state.growth.phase = "puppy"
	state.dev_take_photo("h_arrival", 2)
	state.dev_take_photo("h_first_trick", 1)
	album().call("open")
	await pause(0.3)
	var views: Array = book().get("views")
	check(str(views[0]) == "cover" and str(views[-1]) == "lock" and views.has(0) and views.has(1), "capa, páginas abertas e a próxima fechada: " + str(views))
	check(book().get("cur") == 0 and node("AlbumTab_first_days") != null, "abre na capa, com o índice")
	await tap(node("AlbumTab_farm").get_global_rect().get_center())
	check(await until(func() -> bool: return book().get("cur") == 2), "o índice leva à página")
	await pause(0.1)
	await tap_node("StartPage")
	check(await until(func() -> bool: return book().get("cur") == 0) and bool(node("StartPage").get_meta("selected", false)), "Capa volta para a capa")
	await pause(0.1)
	await tap(node("AlbumTab_farm").get_global_rect().get_center())
	await until(func() -> bool: return book().get("cur") == 2)
	await pause(0.1)
	# Virar com o dedo: um pouquinho volta, bastante vira.
	for pair: Array in [[40.0, 2], [170.0, 1]]:
		press(Vector2(80, 420), true)
		for step in 8:
			move(Vector2(80 + float(pair[0]) * (step + 1) / 8.0, 420))
			await pause(0.03)
		await pause(0.12)
		move(Vector2(80 + float(pair[0]), 420))
		press(Vector2(80 + float(pair[0]), 420), false)
		await pause(0.6)
		check(book().get("cur") == pair[1], "arrastar %d: folha %s" % [pair[0], book().get("cur")])
	# O que falta: a faixa diz e o Ir leva.
	check(text() == state.photo_hint("f_bath").text, "a primeira que falta: " + text())
	await tap_photo("h_first_night")
	await pause(0.5)
	check(text() == state.photo_hint("h_first_night").text, "tocar noutra troca a frase: " + text())
	var asked := [""]
	root.get_node("Events").care_requested.connect(func(kind: String) -> void: asked[0] = kind, CONNECT_ONE_SHOT)
	await tap_node("StepGo")
	await pause(0.2)
	check(not album().call("is_open") and asked[0] == "sleep", "Ir fecha o Álbum e leva para dormir")
	album().call("open", "feats")
	await pause(0.2)
	check(not views.has(3) or str((book().get("views") as Array)[book().get("cur")]) == "cover", "página ainda fechada: abre a capa")


func _card() -> void:
	await fresh()
	state.finish_album_tutorial()
	state.finish_album_stars()
	state.dev_take_photo("h_arrival", 1)
	state.inventory.add("wood", 4)
	state.inventory.add("stone", 2)
	state.coins = 100
	album().call("open", "h_arrival")
	check(await until(func() -> bool: return shown("UpgradePanel")), "a foto abre grande")
	await pause(0.5)
	check(shown("FetchButton") and not shown("UpgradeButton") and str(node("FetchButton").get_meta("missing")) == "stone", "falta pedra: o botão busca pedra")
	state.inventory.add("stone", 1)
	state._changed()
	await pause(0.5)
	check(shown("UpgradeButton"), "com tudo na mão vira Melhorar")
	await tap_node("UpgradeButton")
	check(await until(func() -> bool: return state.photo_rarity("h_arrival") == 2), "subiu uma estrela")
	check(state.coins == 70 and state.inventory.count("wood") == 0 and state.inventory.count("stone") == 0, "cobrou o preço certo")
	check(await until(func() -> bool: return shown("CloseCard")), "volta para o painel")
	await pause(0.5)
	check(int(node("Star_2").get_meta("has")) == 1 and int(node("Star_3").get_meta("has")) == 0, "duas estrelas acesas")
	await tap_node("Star_1")
	check(state.photo_shown_rarity("h_arrival") == 1, "tocar na primeira estrela mostra a foto daquele jeito")
	check(shown("AlbumCard") and shown("LevelName") and (node("LevelName") as Label).text == "Comum", "a foto continua aberta, com o nome do jeito dela")
	await tap_node("Star_4")
	check(int(card().get("_level")) == 4 and state.photo_shown_rarity("h_arrival") == 1, "estrela que falta: só espia")
	check(await until(func() -> bool: return int(card().get("_level")) == 1), "e a foto volta a ser como é")
	await tap_node("HelpButton")
	check(shown("AlbumHelp") and shown("Level_4"), "o ? explica")
	await tap_node("CloseHelp")
	check(not shown("AlbumHelp") and shown("AlbumCard"), "e fecha sem fechar a foto")


func _luck_and_cover() -> void:
	await pause(0.3)
	state.coins = 39
	await tap_node("LuckButton")
	await pause(0.1)
	check(state.coins == 39 and str((node("LevelWord") as Label).text).contains("Faltam 1"), "sem moeda, a Sorte só avisa")
	state.coins = 40
	await tap_node("LuckButton")
	check(await until(func() -> bool: return state.coins == 0), "a Sorte cobra 40")
	check(state.photo_rarity("h_arrival") >= 2, "e nunca tira estrela")
	check(await until(func() -> bool: return shown("CloseCard"), 9.0), "volta para o painel")
	await tap_node("HomeButton")
	check(state.featured_photos() == ["h_arrival"] and bool(node("HomeButton").get_meta("on")), "foi para a Home")
	check(shown("AlbumCard"), "sem fechar a foto")
	await tap_node("CloseCard")
	await pause(0.2)
	check(not shown("AlbumCard") and album().call("is_open"), "o X da foto volta para a página")


func _box() -> void:
	await fresh()
	state.finish_album_tutorial()
	for id: String in ["h_arrival", "f_bath", "h_growth_puppy", "h_first_night"]: state.dev_take_photo(id, 1)
	state.coins = 0
	check(album().call("has_new"), "caixinha esperando acende o botão do Álbum")
	album().call("open", "first_days")
	await pause(0.4)
	check(text() == "Página cheia!", "a faixa chama a caixinha: " + text())
	await tap_node("StepOpen")
	await pause(1.0)
	check(node("MissionBox") != null and state.coins == 0, "a caixinha vem e espera o toque")
	await tap(Vector2(180, 400))
	check(state.coins == 35 and state.album_page_paid(0), "aberta: 35 moedas")
	check(await until(func() -> bool: return book().get("_box") == null), "e vai embora sozinha")
	await pause(0.5)
	check(shown("StepText") and shown("CloseAlbum"), "a página volta")
	album().call("close")
	await process_frame
