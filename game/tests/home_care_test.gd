extends SceneTree
## Home nova, parte 2: fileira de cuidados (toque e arrasto reais), um pedido por vez no balão, noite e quadro.
## Sem SaveManager nem save pessoal.

var failures := 0
var state: Node
var main: Control
var pet: Control
var tray: Control


func _initialize() -> void:
	_run.call_deferred()
	create_timer(280.0).timeout.connect(func() -> void:
		push_error("HOME CARE: tempo excedido")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("HOME CARE: " + message)


func frames(count: int = 4) -> void:
	for i in count:
		await process_frame


func node(node_name: String) -> Control:
	return main.find_child(node_name, true, false) as Control


func shown(node_name: String) -> bool:
	var control := node(node_name)
	return control != null and control.is_visible_in_tree()


func center(node_name: String) -> Vector2:
	return node(node_name).get_global_rect().get_center()


## Dedo de verdade: o evento entra pela janela, como o mouse emulado do celular.
func finger(kind: String, point: Vector2) -> void:
	if kind == "move":
		var motion := InputEventMouseMotion.new()
		motion.position = point
		motion.global_position = point
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion, true)
	else:
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = kind == "press"
		button.button_mask = MOUSE_BUTTON_MASK_LEFT if kind == "press" else 0
		button.position = point
		button.global_position = point
		root.push_input(button, true)
	await process_frame


func tap(point: Vector2) -> void:
	await finger("press", point)
	await finger("release", point)
	await frames()


func drag(points: Array) -> void:
	await finger("press", points[0])
	for i in range(1, points.size()):
		await finger("move", points[i])
		await create_timer(0.02).timeout
	await finger("release", points[-1])
	await frames()


func stat(id: String) -> int:
	return int(state.get("progress").stat(id))


## Tira da frente cartões, guia e a fala (que fica 3,5 s no lugar do balão).
func quiet() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		var modal: Variant = main.get(member)
		if modal is CanvasLayer:
			(modal as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	var guide := node("WeekTutorial")
	if guide != null:
		guide.set_process(false)
		guide.hide()
	node("MoodBubble").hide()
	pet.call("_sync_ask")
	await frames(2)


func asked() -> Array[String]:
	node("MoodBubble").hide()
	pet.call("_sync_ask")
	var result: Array[String] = []
	for id: String in ["GrowBubble", "GiveGift", "MealBubble", "NeedBubble", "WishBubble", "CollectWalk"]:
		if shown(id):
			result.append(id)
	return result


func needs(value: float, extra: Dictionary = {}) -> void:
	for id: String in ["hunger", "happiness", "energy", "hygiene"]:
		state.call("dev_set_need", id, float(extra.get(id, value)))


func close_layers() -> void:
	root.get_node("Events").sheet_close_requested.emit()
	for child: Node in main.get_children():
		if str(child.name).begins_with("Popover"):
			child.queue_free()
	load("res://scripts/ui/frame_panel.gd").call("close_current")
	load("res://scripts/ui/album_screen.gd").call("close")
	await frames()


func _run() -> void:
	root.size = Vector2i(360, 780)
	var saver := root.get_node("SaveManager")
	saver.get_parent().remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	load("res://scripts/ui/home_pace.gd").set("enabled", false)  # aqui a história anda sem esperar o Tiro (o compasso tem o home_pace_test)
	state.call("reset")
	state.call("dev_belly_clock", false)
	state.get("progress").seen.intro = true
	state.get("inventory").call("from_dict", {"dog_food": 8})
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await frames(8)
	pet = main.find_child("PetScreen", true, false)
	tray = pet.find_child("CareTray", true, false)
	await _row()
	await _cares()
	await _night()
	await _requests()
	await _photo()
	await _room(Vector2i(360, 780))
	await _room(Vector2i(438, 780))
	await _locked()
	print("HOME CARE: %d falhas" % failures)
	quit(1 if failures else 0)


func _row() -> void:
	needs(60.0, {"hunger": 20.0})
	await frames()
	var ids: Array[String] = ["FoodButton", "Care_sponge", "Care_ball", "SleepButton"]
	var left := 9999.0
	var right := 0.0
	for id: String in ids:
		check(shown(id), "botão à vista: " + id)
		var rect := node(id).get_global_rect()
		check(rect.size.x >= 44.0 and rect.size.y >= 44.0, "alvo >= 44: " + id)
		left = minf(left, rect.position.x)
		right = maxf(right, rect.end.x)
	check(absf((left + right) / 2.0 - 180.0) <= 2.0, "fileira centrada (%.0f a %.0f)" % [left, right])
	check(absf(float(node("FoodButton").get("level")) - 20.0) < 1.0, "nível da comida")
	check(not shown("BrushTile"), "sem escovinha, sem botão")
	state.get("inventory").call("add", "basic_brush", 1)
	state.call("_changed")
	await create_timer(0.7).timeout
	check(shown("BrushTile"), "escovinha entra na fileira")
	for id: String in ids + ["BrushTile"]:
		var rect := node(id).get_global_rect()
		check(rect.position.x >= 0.0 and rect.end.x <= 360.0, "cinco cabem: " + id + str(rect))


func _cares() -> void:
	var dog: Control = pet.find_child("DogSprite", true, false)
	var body: Vector2 = (pet.call("dog_rect") as Rect2).get_center()
	check(dog.visible, "Tiro na tela")
	# Toque na Comida abre; arrastar o prato até a cabeça alimenta.
	await tap(center("FoodButton"))
	check(shown("FoodMenu"), "toque abre a comida")
	await create_timer(0.8).timeout
	var head: Rect2 = pet.call("head_rect")  # com a faixa aberta o quarto sobe
	var before := stat("feed")
	await drag([center("Care_dog_food"), center("Care_dog_food") + Vector2(0, -60), head.get_center() + Vector2(0, 40.0), head.get_center() + Vector2(0, 40.0)])
	await create_timer(0.4).timeout
	check(stat("feed") == before + 1, "arrastar a comida até a cabeça alimenta")
	tray.call("close_food_menu")
	await create_timer(0.4).timeout
	# Esponja: soltar no canto não faz nada; esfregar dá banho.
	needs(30.0)
	await create_timer(0.4).timeout
	before = stat("bathe")
	await drag([center("Care_sponge"), center("Care_sponge") + Vector2(0, -90), Vector2(20, 220)])
	await create_timer(0.4).timeout
	check(stat("bathe") == before and pet.find_child("Ghost", true, false) == null, "soltar fora devolve a esponja")
	var scrub: Array = [center("Care_sponge")]
	for i in 14:
		scrub.append(body + Vector2(-70 if i % 2 == 0 else 70, 40.0))
	await drag(scrub)
	check(stat("bathe") == before + 1, "esfregar dá banho")
	check(node("Care_sponge").get("level") > 40.0, "o medidor do banho enche")
	before = stat("bathe")
	await tap(center("Care_sponge"))
	var plain := main.find_child("FoodGive", true, false) as Control
	if plain != null and plain.is_visible_in_tree():
		await tap(plain.get_global_rect().get_center())
	await frames()
	check(stat("bathe") == before + 1, "toque na esponja dá banho")
	tray.call("close_food_menu")
	# Bolinha: toque e arremesso.
	needs(60.0)
	await create_timer(0.3).timeout
	before = stat("play")
	await tap(center("Care_ball"))
	var ball := main.find_child("PlayBall", true, false) as Button
	if ball != null and ball.is_visible_in_tree():
		ball.pressed.emit()
	await frames()
	check(stat("play") == before + 1, "toque na bolinha brinca")
	tray.call("close_food_menu")
	before = stat("play")
	var from := center("Care_ball")
	await drag([from, from + Vector2(0, -40), from + Vector2(0, -130), from + Vector2(0, -230)])
	check(stat("play") == before + 1, "jogar a bolinha para cima brinca")
	# Escova: um toque e a mãozinha da bandeja escova sozinha.
	needs(60.0)
	await create_timer(0.3).timeout
	before = stat("brush")
	await tap(center("BrushTile"))
	await create_timer(3.0).timeout
	check(stat("brush") == before + 1, "tocar na escova escova sozinho")


func _night() -> void:
	needs(60.0, {"energy": 20.0})
	await create_timer(0.6).timeout
	await tap(center("SleepButton"))
	check(state.get("dog").sleeping, "toque na lua faz dormir")
	await create_timer(1.8).timeout
	check(shown("WakeButton") and shown("Night") and asked().is_empty(), "noite: Acordar, véu azul e nenhum pedido " + str(asked()))
	await tap(center("WakeButton"))
	check(not state.get("dog").sleeping, "Acordar acorda")
	await create_timer(1.8).timeout
	check(not shown("WakeButton") and not shown("Night"), "de manhã o Acordar e o véu somem")
	check(shown("FoodButton") and node("FoodButton").get_global_rect().end.y <= 780.0, "os botões voltam")
	var rest := node("FoodButton").global_position.y
	# Dormir e acordar logo em seguida: nada fica preso no meio do caminho.
	state.call("set_sleeping", true)
	await create_timer(0.3).timeout
	state.call("set_sleeping", false)
	await create_timer(1.6).timeout
	check(is_zero_approx(float(pet.get("night"))) and not shown("Night") and not shown("WakeButton"), "dormiu e acordou: dia claro (%s)" % pet.get("night"))
	for id: String in ["FoodButton", "Care_sponge", "Care_ball", "SleepButton"]:
		var drop := node(id).get("_drop") as Control
		check(shown(id) and absf(node(id).global_position.y - rest) < 1.0 and (drop == null or (absf(drop.position.y) < 1.0 and drop.modulate.a > 0.99)), "dormiu e acordou: botão no lugar " + id)
	state.call("set_sleeping", true)
	await create_timer(1.8).timeout
	state.call("set_sleeping", false)
	await create_timer(0.3).timeout
	state.call("set_sleeping", true)
	await create_timer(1.6).timeout
	check(is_equal_approx(float(pet.get("night")), 1.0) and shown("Night") and shown("WakeButton"), "acordou e dormiu: noite (%s)" % pet.get("night"))
	for id: String in ["FoodButton", "Care_sponge", "Care_ball", "SleepButton"]:
		var drop := node(id).get("_drop") as Control
		check(drop == null or drop.modulate.a < 0.01, "acordou e dormiu: só o Acordar " + id)
	state.call("set_sleeping", false)
	await create_timer(1.8).timeout


func _requests() -> void:
	# Menos animação: tudo troca na hora, o que deixa a ordem fácil de conferir.
	Motion.reduced = true
	state.call("reset")
	state.call("dev_start_teething")
	state.call("dev_belly_clock", false)
	await close_layers()
	main.call("show_screen", &"pet")
	await frames(8)
	needs(90.0)
	await quiet()
	check(asked() == ["GrowBubble"], "1º crescer: " + str(asked()))
	check(str(state.call("grow_error")) == "", "o balão Crescer só com o botão liberado")
	await quiet()
	await tap(center("GrowBubble"))
	check(main.find_child("GrowthScreen", true, false) != null, "Crescer abre o Para crescer")
	await close_layers()
	var growth: Object = state.get("growth")
	(growth.get("delivered") as Dictionary).get("teething", {}).erase("chew_ring")
	(growth.get("done") as Dictionary).get("teething", {}).erase("key")
	(state.get("inventory") as Object).call("add", "chew_ring", 1)
	needs(90.0, {"hunger": 10.0, "hygiene": 10.0})
	await frames(8)
	check(asked() == ["GiveGift"], "2º o presente: " + str(asked()))
	await quiet()
	await tap(center("GiveGift"))
	await create_timer(0.3).timeout
	check((state.call("deliverable_gifts") as Array).is_empty(), "Dar entrega o presente")
	await close_layers()
	main.call("show_screen", &"pet")
	await frames(8)
	needs(90.0, {"hunger": 10.0, "hygiene": 5.0})
	await frames(8)
	if bool(state.call("growth_info").ready):
		state.call("dev_set_phase", "teething")
		await frames(8)
	check(asked() == ["MealBubble"], "3º a comida: " + str(asked()))
	check(node("FoodButton").get("hot") and not node("Care_sponge").get("hot"), "só a Comida pulsa")
	await quiet()
	await tap(center("MealBubble"))
	check(shown("FoodMenu"), "o balão abre a comida")
	tray.call("close_food_menu")
	needs(90.0, {"hygiene": 10.0, "happiness": 20.0})
	await frames(8)
	check(asked() == ["NeedBubble"] and node("Care_sponge").get("hot"), "depois a necessidade mais baixa: " + str(asked()))
	var before := stat("bathe")
	await quiet()
	await tap(center("NeedBubble"))
	var plain := main.find_child("FoodGive", true, false) as Control
	if plain != null and plain.is_visible_in_tree():
		await tap(plain.get_global_rect().get_center())
	await frames(8)
	check(stat("bathe") == before + 1, "o balão do banho dá banho")
	tray.call("close_food_menu")
	needs(95.0)
	await frames(8)
	if str(state.call("balloon_wish")) == "":
		state.call("dev_refresh_wishes")
		await frames(8)
	if str(state.call("balloon_wish")) != "" and str(state.call("asking_need")) == "":
		check(asked() == ["WishBubble"], "4º o desejo: " + str(asked()))
		await quiet()
		await tap(center("WishBubble"))
		check(main.find_child("WishCard", true, false) == null, "o desejo não abre cartão")
		await close_layers()
		tray.call("clear_pointer")
		main.call("show_screen", &"pet")
		await frames(8)
	else:
		check(false, "sem desejo para conferir (%s / %s)" % [state.call("balloon_wish"), state.call("asking_need")])
	state.get("wishes").done_count = 1  # sem nenhum atendido, o primeiro (carinho) volta sempre
	state.get("wishes").current = {}
	var walk: Object = state.get("walk_state")
	walk.set("current", {"id": "park_loop", "ready_at": 9999999999.0, "seed": 42})
	state.call("_changed")
	await frames(8)
	check(asked().is_empty() and not shown("CareRow"), "passeando: sem pedido nem botões " + str(asked()))
	walk.set("current", {})
	var asked_world: Array[String] = []
	root.get_node("Events").world_requested.connect(func(world: String, _place: String) -> void: asked_world.append(world))
	(state.get("inventory") as Object).call("add", "stick", 500)  # sacola cheia: os achados esperam
	walk.set("pending_return", {"id": "park_loop", "left": {"stick": 2}, "result_shown": true})
	state.call("_changed")
	await frames(8)
	if bool(state.call("walk_ready")):
		check(asked() == ["CollectWalk"], "5º os achados: " + str(asked()))
		await quiet()
		await tap(center("CollectWalk"))
		check(not asked_world.is_empty(), "sem espaço, o balão leva aos passeios")
	else:
		check(false, "não consegui montar os achados do passeio")


func _photo() -> void:
	state.call("reset")
	state.get("progress").seen.intro = true
	await close_layers()
	main.call("show_screen", &"pet")
	await frames(8)
	check(not shown("AlbumButton"), "sem foto, só o Caderninho")
	state.call("dev_take_photo", "h_arrival", 1)
	await frames(8)
	check(shown("AlbumButton") and str(node("AlbumButton").get_meta("photo", "")) == "h_arrival", "foto aberta na capa")
	state.call("dev_take_photo", "f_bath", 2)
	check(str(state.call("feature_photo", "h_arrival")) == "", "pôr na capa")
	check(str(state.call("feature_photo", "f_bath")) == "" and state.call("featured_photos") == ["f_bath"], "a nova troca direto")
	await frames(8)
	check(str(node("AlbumButton").get_meta("photo", "")) == "f_bath", "a capa mostra a escolhida")
	state.call("reset")
	state.get("progress").seen.intro = true
	state.call("dev_seal_photo", "h_arrival")
	await frames(8)
	check(shown("AlbumButton") and str(node("AlbumButton").get_meta("photo", "x")) == "", "carta fechada mostra o desenho do álbum")
	await close_layers()
	main.call("show_screen", &"pet")
	await frames(8)
	await quiet()
	await tap(center("ManualButton"))
	check(main.find_child("NotebookScreen", true, false) != null, "o Caderninho abre")
	load("res://scripts/ui/notebook/notebook_screen.gd").call("close_current", true)
	await frames(8)
	await quiet()
	await tap(center("AlbumButton"))
	check(main.find_child("AlbumScreen", true, false) != null, "o botão abre o Álbum")
	load("res://scripts/ui/album_screen.gd").call("close")
	await frames(8)


## Quadro, caderninho e comedouro no quarto: dentro da tela, atrás do Tiro, estados e o guardar.
func _side(label: String, view: Rect2) -> void:
	var manual := node("ManualButton").get_global_rect()
	var album := node("AlbumButton").get_global_rect()
	var head: Rect2 = pet.call("head_rect")
	check(_on_fur(Rect2(head.get_center(), Vector2(8, 8))), label + "a medida acha o pelo dele")
	for id: String in ["ManualButton", "AlbumButton"]:
		var button := node(id)
		var rect := button.get_global_rect()
		check(shown(id) and view.encloses(rect) and rect.size.x >= 44.0 and rect.size.y >= 44.0, label + "botão à vista, inteiro e com alvo de toque: " + id + str(rect))
		var caption := button.find_child("Caption", true, false) as Label
		var font := caption.get_theme_font("font")
		var wide := font.get_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, caption.get_theme_font_size("font_size")).x
		check(wide <= caption.size.x and caption.size.x <= 84.0 and view.encloses(caption.get_global_rect()), label + "nome inteiro: " + caption.text + " " + str(wide))
		for other: String in ["SpeakerStrip", "NextStep", "GrowBubble", "GiveGift", "MealBubble", "NeedBubble", "WishBubble"]:
			if shown(other):
				check(not rect.intersects(node(other).get_global_rect()), label + id + " não cruza " + other)
		check(not _on_fur(rect.grow(3.0)), label + id + " não cobre a cabeça dele " + str(rect))
	check(is_equal_approx(manual.position.x, album.position.x) and manual.end.y <= album.position.y, label + "alinhados, Caderninho em cima")


## Há pelo do Tiro (pixel opaco do quadro que está na tela) dentro de `area`?
func _on_fur(area: Rect2) -> bool:
	var sprite: TextureRect = pet.get("_dog_sprite")
	var image := sprite.texture.get_image()
	if image.is_compressed(): image.decompress()
	var margin := (sprite.texture as AtlasTexture).margin.position if sprite.texture is AtlasTexture else Vector2.ZERO
	var box := sprite.get_global_rect()
	var whole := sprite.texture.get_size()  # com a folga transparente do quadro, que a imagem recortada não tem
	var zoom := minf(box.size.x / whole.x, box.size.y / whole.y)
	var corner := box.get_center() - whole * zoom / 2.0 + margin * zoom
	var cut := area.intersection(Rect2(corner, Vector2(image.get_size()) * zoom))
	for x in range(ceili(cut.position.x), floori(cut.end.x), 2):
		for y in range(ceili(cut.position.y), floori(cut.end.y), 2):
			if image.get_pixelv(Vector2i((Vector2(x, y) - corner) / zoom)).a > 0.5: return true
	return false


## Passeando: o postal fica todo abaixo da coluna.
func _walk(label: String) -> void:
	var walk: Object = state.get("walk_state")
	walk.set("current", {"id": "park_loop", "ready_at": 9999999999.0, "seed": 42})
	state.call("_changed")
	await frames(8)
	var frame := node("AwayFrame").get_global_rect()
	check(shown("ManualButton") and shown("AlbumButton"), label + "no passeio os botões continuam")
	check(frame.position.y >= node("AlbumButton").get_global_rect().end.y, label + "o postal fica abaixo da coluna " + str(frame))
	check(node("AwayTimePill").get_global_rect().end.y <= root.get_visible_rect().size.y - 104.0, label + "o tempo do passeio fica acima das abas")
	walk.set("current", {})
	state.call("_changed")
	await frames(8)


## Roda aberta: os botões somem; abrir e fechar no mesmo quadro não prende a barra.
func _wheel(label: String) -> void:
	tray.call("open_food_menu")
	await create_timer(0.8).timeout
	check(not shown("ManualButton") and not shown("AlbumButton"), label + "com a roda aberta os botões somem")
	tray.call("close_food_menu")
	await create_timer(0.8).timeout
	check(shown("ManualButton") and shown("AlbumButton"), label + "fechada a roda, eles voltam")
	tray.call("open_food_menu")
	tray.call("close_food_menu")
	await create_timer(1.2).timeout
	check(is_zero_approx(float(main.get("_bar_down"))) and is_zero_approx(float(main.get("_buttons_down"))), label + "abrir e fechar no mesmo instante não prende a barra")
	check((main.find_child("TabBar", true, false) as Control).is_visible_in_tree() and shown("FoodButton"), label + "a barra e os cuidados à vista")


func _room(screen: Vector2i) -> void:
	root.size = screen
	state.call("reset")
	state.call("dev_start_teething")
	state.call("dev_belly_clock", false)
	state.call("dev_week_hour", 12)
	# O atalho DEV dá uma papinha de verdade na hora do relógio do computador: entre 6h e 16h o ✓ do dia já vinha aceso
	# e "vazio: nada aceso" falhava conforme a hora. Aqui o almoço começa sempre por dar.
	state.get("week").days.erase(str(state.call("_routine_day_number")))
	state.call("finish_album_tutorial")
	state.call("update_week")
	state.call("dev_take_photo", "h_arrival", 1)
	await close_layers()
	main.call("show_screen", &"pet")
	await frames(8)
	await create_timer(0.6).timeout
	var label := "%d: " % screen.x
	var things := node("RoomThings")
	var dog: Control = pet.find_child("DogSprite", true, false)
	check(things != null and things.get_index() < dog.get_index(), label + "o Tiro passa na frente das coisas do quarto")
	var view := Rect2(Vector2.ZERO, Vector2(screen))
	_side(label, view)
	await _walk(label)
	await _wheel(label)
	for id: String in ["MealDay"]:
		check(shown(id), label + "à vista: " + id)
		var rect := node(id).get_global_rect()
		check(view.encloses(rect) and rect.size.x >= 44.0 and rect.size.y >= 44.0, label + "%s na tela com alvo de toque %s" % [id, rect])
	var feeder: Control = pet.get("feeder")
	check(node("MealDay").get_global_rect().end.y < float(pet.call("paws_y")), label + "comedouro acima das patas")
	for phrase: String in ["Era isso que eu queria!", "Momento de Esperteza!", "Sobremesa! Não vale patinha.", "Ama carinho na barriga!"]:
		pet.call("say", phrase)
		await frames(6)
		var talk := node("MoodLabel") as Label
		var bubble := node("MoodBubble").get_global_rect()
		check(talk.get_visible_line_count() == talk.get_line_count(), label + "fala inteira (%d de %d linhas): %s" % [talk.get_visible_line_count(), talk.get_line_count(), phrase])
		check(view.encloses(bubble) and bubble.end.y <= (pet.call("head_rect") as Rect2).position.y, label + "fala na tela, acima da cabeça " + str(bubble))
		check(not bubble.intersects(node("MealDay").get_global_rect()), label + "a fala não cobre o comedouro " + str(bubble))
		for side: String in ["ManualButton", "AlbumButton"]:
			check(not bubble.intersects(node(side).get_global_rect()), label + "a fala não cruza " + side)
	await quiet()
	await frames(2)
	await tap(center("MealDay"))
	check(main.find_child("TodayScreen", true, false) != null, label + "tocar no comedouro abre Hoje")
	await close_layers()
	await quiet()
	# Os quatro estados: nada, medalhão (comeu), paninho (guardado) e os dois.
	var on := func(id: String) -> bool: return (feeder.find_child(id, true, false) as Control).visible
	check(not on.call("Lit_sun") and not on.call("Cloth_moon") and str(feeder.find_child("Disc_sun", true, false).get_meta("state")) == "open", label + "vazio: nada aceso")
	state.get("inventory").call("add", "puppy_mash", 3)
	check(state.call("feed", "puppy_mash"), label + "come de dia")
	await frames()
	check(on.call("Lit_sun") and str(feeder.find_child("Disc_sun", true, false).get_meta("state")) == "done", label + "medalhão do sol aceso")
	feeder.call("offer", "puppy_mash")
	await frames()
	check(shown("StoreMeal") and view.encloses(node("StoreMeal").get_global_rect()) and node("StoreMeal").size.y >= 44.0, label + "plaquinha Guardar na tela " + str(node("StoreMeal").get_global_rect()))
	check(node("MealDay").get_global_rect().has_point(feeder.call("bowl_center", "moon")), label + "centro da tigela dentro do comedouro")
	var half := str(state.call("meal_next_target").period)
	feeder.call("store", "puppy_mash", Vector2(screen) * 0.7)
	await create_timer(0.8).timeout
	check(not state.call("stored_meal").is_empty() and on.call("Cloth_" + half) and on.call("Lit_sun"), label + "guardado: paninho na tigela da vez e sol aceso")
	check(not shown("StoreMeal"), label + "a plaquinha some")
	state.call("cancel_stored_meal", "")
	await create_timer(0.6).timeout
	check(not on.call("Cloth_" + half), label + "sem comida guardada o paninho sai")


## Nada é pedido sem o botão liberado pela história.
func _locked() -> void:
	state.call("reset")
	state.call("dev_start_week") if state.has_method("dev_start_week") else null
	state.get("progress").seen.intro = true
	state.get("progress").stats["arrival_box"] = 1
	needs(5.0)
	await frames(8)
	var food_open: bool = state.get("progress").feature_unlocked("care_food")
	var bath_open: bool = state.get("progress").feature_unlocked("care_bath")
	check(not bath_open, "começo da história: o banho ainda está fechado")
	check(not shown("Care_sponge") and not shown("SleepButton"), "botões fechados não aparecem")
	check(shown("FoodButton"), "o passeio pela casa mostra a Comida")
	if not food_open:
		check(asked().is_empty(), "nada é pedido sem o botão: " + str(asked()))
