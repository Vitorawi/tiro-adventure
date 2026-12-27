extends SceneTree
## Filme e fotos da compra no próprio lugar (NÃO é teste). Rodar sem --headless:
##   godot --path game --resolution 720x1560 --disable-vsync --fixed-fps 60 -s res://tests/buy_video.gd -- --cena=casa --quadros=<pasta>
##   godot --path game --resolution 360x780 --disable-vsync --fixed-fps 60 -s res://tests/buy_video.gd -- --cena=casa --fotos=<pasta>
## Cenas: casa (falta moeda, volta com moedas, compra a geladeira), sitio (placas, setas, materiais), depois (o que já é
## seu cresce), fila (espaço fechado dentro da cozinha) e mochila (sem o lugar à vista).

var state: Node
var main: Node
var scene := "casa"
var finger: Node2D
var tap_at := Vector2.INF
var tap_age := 1.0
var folder := ""
var photos := ""
var recording := false
var count := 0
var every := 1      # --passo=2 grava um quadro sim, outro não (filme de 30 por segundo)
var tick := 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--cena="):
			scene = arg.trim_prefix("--cena=")
		if arg.begins_with("--quadros="):
			folder = arg.trim_prefix("--quadros=")
			DirAccess.make_dir_recursive_absolute(folder)
		if arg.begins_with("--fotos="):
			photos = arg.trim_prefix("--fotos=")
			DirAccess.make_dir_recursive_absolute(photos)
		if arg.begins_with("--passo="):
			every = maxi(1, int(arg.trim_prefix("--passo=")))
	seed(7)
	RenderingServer.frame_post_draw.connect(_grab)
	_run.call_deferred()


func _grab() -> void:
	if not recording or folder == "":
		return
	tick += 1
	if tick % every != 0:
		return
	root.get_texture().get_image().save_jpg("%s/%05d.jpg" % [folder, count], 0.92)
	count += 1


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func shot(title: String) -> void:
	if photos == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [photos, scene, title])


func quiet() -> void:
	main.set("_chapter_done", 0)
	main.set("_announce_pending", false)
	main.set("_modal_queue", [] as Array[Callable])
	main.set("_photo_queue", [] as Array[String])
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			node.hide()
	var intro: Variant = main.get("_intro")
	if is_instance_valid(intro) and (intro as Node).is_inside_tree():
		(intro as Node).queue_free()
	state._mark_all_seen()
	root.get_node("Events").sheet_close_requested.emit()
	var dev: Variant = main.find_child("DevButton", true, false)
	if dev is Control:
		(dev as Control).hide()


func room(world: String = "") -> Control:
	return main.find_child("World_" + (world if world != "" else str(main.find_child("WorldsScreen", true, false).get("current_world"))), true, false) as Control


## Toque de verdade, com a marca do dedo na tela.
func tap(at: Vector2) -> void:
	tap_at = at
	tap_age = 0.0
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event, true)
		await wait(0.1)


## Toca no "+" (ou na placa) de uma construção.
func tap_buy(id: String) -> void:
	var view := room()
	for sprite: Sprite2D in view.get("_objects"):
		if str(sprite.get_meta("sign_upgrade", "")) == id and sprite.visible:
			await tap(view.call("world_to_screen", sprite.position - Vector2(0, sprite.texture.get_height() * sprite.scale.y * 0.5)))
			return
	var target := view.call("buy_sprite", id) as Sprite2D
	var marker := target.get_node("PurchaseMarker") as Node2D
	await tap(marker.get_global_transform_with_canvas().origin - Vector2(0, 14))


## Leva a câmera até uma construção, como quem arrasta o mapa.
func look(id: String) -> void:
	var target := room().call("buy_sprite", id) as Sprite2D
	room().call("_tween_camera", target.position - Vector2(0, 90), room().call("zoom"), 0.7)
	await wait(0.9)


func tap_node(id: String) -> bool:
	var node := main.find_child(id, true, false) as Control
	if node == null or not node.is_visible_in_tree():
		print("SEM NO: ", id)
		return false
	await tap(node.get_global_rect().get_center())
	return true


func _build_finger() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	finger = Node2D.new()
	layer.add_child(finger)
	finger.draw.connect(func() -> void:
		if tap_at == Vector2.INF or tap_age > 0.6 or folder == "":
			return
		var t := tap_age / 0.6
		finger.draw_circle(tap_at, 17.0, Color(1, 1, 1, 0.75 * (1.0 - t)))
		finger.draw_arc(tap_at, 17.0 + 22.0 * t, 0.0, TAU, 48, Color(1, 1, 1, 0.9 * (1.0 - t)), 3.0, true))
	process_frame.connect(func() -> void:
		tap_age += root.get_process_delta_time()
		finger.queue_redraw())


func _run() -> void:
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.reset()
	state.progress.seen["intro"] = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	main.get("_notice").set("blocked", func() -> bool: return true)  # avisos dos atalhos DEV, que ninguém veria jogando
	_build_finger()
	await wait(0.5)
	quiet()
	_story_until("week_fridge" if scene in ["casa", "fila", "mochila", "cadeado"] else "main_4_materials")
	main.call("_on_world_requested", {"sitio": "farm", "niveis": "farm", "depois": "farm", "roupas": "park"}.get(scene, "house"), "")
	main.call("show_screen", &"map")
	await wait(1.2)
	quiet()
	await wait(0.5)
	await call("_scene_" + scene)
	recording = false
	print("FILME: %d quadros" % count)
	quit()


## Cumpre a história até o passo pedido ficar aberto.
func _story_until(quest: String) -> void:
	for i in 120:
		var id: String = state.progress.current_main_quest()
		if id == quest or id == "" or str(root.get_node("Database").quests[id].get("shared_with", "")) == quest:
			break
		state.dev_complete_main_step()
		state.progress.claimed_quests[id] = true if not state.progress.claimed_quests.has(id) else state.progress.claimed_quests[id]
	print("PASSO: ", state.progress.current_main_quest(), " cap ", state.progress.chapter_index())


func coins(amount: int) -> void:
	state.coins = amount
	state._changed()


func _scene_casa() -> void:
	for id: String in ["stove", "dog_bed"]:
		state.dev_grant_upgrade(id)
	state._mark_all_seen()
	coins(6)
	await wait(0.6)
	recording = true
	await wait(1.7)
	await shot("0_antes")
	await tap_buy("fridge")
	await wait(0.12)
	await shot("1_chegando")
	await wait(0.35)
	await shot("2_quase")
	await wait(1.3)
	await shot("3_falta")
	await tap(Vector2(300, 300) * root.get_visible_rect().size.x / 360.0)
	await wait(0.9)
	await shot("4_fechou")
	await wait(0.4)
	coins(52)
	await wait(0.3)
	await shot("4b_abre")
	await wait(1.7)
	await shot("4c_mais")
	await tap_buy("fridge")
	await wait(1.6)
	await shot("5_pode")
	await tap_node("BuildUpgrade")
	await wait(0.2)
	await shot("6_moedas")
	await wait(0.3)
	await shot("7_moedas")
	await wait(0.45)
	await shot("8_cai")
	await wait(0.12)
	await shot("9_poeira")
	await wait(0.4)
	await shot("a_nova")
	await wait(2.0)
	await shot("b_fim")


func _scene_fila() -> void:
	for id: String in ["stove", "dog_bed", "fridge"]:
		state.dev_grant_upgrade(id)
	state._mark_all_seen()
	coins(95)
	await wait(0.4)
	(load("res://scripts/ui/cook_panel.gd") as GDScript).call("open", room(), "stove")
	await wait(1.0)
	recording = true
	await shot("0_cozinha")
	await tap_node("Slot_1")
	await wait(1.4)
	await shot("1_balao")
	await tap_node("BuildUpgrade")
	await wait(0.35)
	await shot("2_moedas")
	await wait(0.6)
	await shot("3_abre")
	await wait(1.6)
	await shot("4_fim")
	await tap_node("Slot_2")
	await wait(1.4)
	await shot("5_trancado")


## O cadeado: brilha sozinho, balança ao toque, abre e cai na compra; e no balão, no prato, no mapa e no botão trancado.
func _scene_cadeado() -> void:
	for id: String in ["stove", "dog_bed", "fridge"]:
		state.dev_grant_upgrade(id)
	state._mark_all_seen()
	coins(95)
	await wait(0.4)
	(load("res://scripts/ui/cook_panel.gd") as GDScript).call("open", room(), "stove")
	await wait(0.7)
	recording = true
	await wait(1.6)
	await shot("0_fila")
	var dishes: Dictionary = main.find_child("CookPanel", true, false).get("_dish_nodes")
	for id: String in dishes:
		if (dishes[id] as Control).has_node("LockIcon"):
			await tap((dishes[id] as Control).get_global_rect().get_center())
			await shot("1_prato")
			break
	await wait(0.9)
	await tap_node("Slot_1")
	await wait(1.2)
	await shot("2_balao")
	await tap_node("BuildUpgrade")
	await wait(1.0)
	await shot("3_abre")
	await wait(1.6)
	await tap_node("Slot_2")
	await wait(1.7)
	await shot("4_trancado")
	await tap_node("BalloonLock")
	await wait(1.0)
	await tap(Vector2(180, 400) if main.find_child("BuyBalloon", true, false) == null else Vector2(180, 590))
	await wait(0.6)
	root.get_node("Events").sheet_close_requested.emit()
	main.find_child("CookPanel", true, false).call("close")
	await wait(0.7)
	await tap_node("MapButton")
	await wait(1.0)
	await shot("5_mundos")
	for card: Node in main.find_children("WorldCard_*", "", true, false):
		if bool(card.get("disabled")) and (card as Control).is_visible_in_tree():
			await tap((card as Control).get_global_rect().get_center())
			await shot("6_mundo_tocado")
			break
	await wait(1.4)


func _scene_mochila() -> void:
	for id: String in ["stove", "dog_bed", "fridge"]:
		state.dev_grant_upgrade(id)
	state.dev_content_day(6)
	state._mark_all_seen()
	coins(200)
	main.call("show_screen", &"bag")
	await wait(0.5)
	quiet()
	await tap_node("BagDepot_fridge")
	await wait(0.6)
	recording = true
	await shot("0_mochila")
	await tap_node("ExpandStorage")
	await wait(0.25)
	await shot("1_sobe")
	await wait(1.3)
	await shot("2_balao")
	await tap_node("BuildUpgrade")
	await wait(0.4)
	await shot("3_moedas")
	await wait(0.7)
	await shot("4_cai")
	await wait(2.0)
	await shot("5_fim")


## Um retrato de cada tipo de ampliação: falta material, trancada, último nível, caminha, moinho e a volta do mapa pela Mochila.
func _scene_estados() -> void:
	for id: String in ["stove", "dog_bed", "fridge", "silo", "silo_2", "silo_3", "warehouse", "warehouse_2", "chest", "chest_2", "chest_3", "chest_4", "mill", "stall", "stall_2"]:
		state.dev_grant_upgrade(id)
	state.progress.claimed_quests["own_business"] = true
	state._mark_all_seen()
	state.inventory.add("plank", 3)
	coins(200)
	await wait(0.6)
	quiet()
	var balloon := load("res://scripts/ui/buy_balloon.gd") as GDScript
	for id: String in ["warehouse_3", "silo_4", "chest_5", "bed_soft", "stall_3"]:
		balloon.call("open", id)
		await wait(1.6)
		await shot(id)
		balloon.call("close_current", true)
		await wait(0.3)
	root.get_node("Events").sheet_requested.emit("Armazém", (load("res://scripts/ui/sheet_builder.gd") as GDScript).call("inventory_view", "warehouse"))
	await wait(1.4)
	await shot("bolsa_no_mapa")
	await tap_node("ExpandStorage")
	await wait(1.8)
	await shot("bolsa_leva_ao_mapa")
	balloon.call("close_current", true)
	await wait(0.4)
	(load("res://scripts/ui/cook_panel.gd") as GDScript).call("open", room(), "mill")
	await wait(1.2)
	for i in [3, 2, 1]:
		if main.find_child("Slot_%d" % i, true, false) != null:
			await tap_node("Slot_%d" % i)
			break
	await wait(1.5)
	await shot("moinho")


## As ampliações: a trilha dos níveis no silo, a seta para o armazém, a compra e a marca verde do mapa.
func _scene_niveis() -> void:
	for id: String in ["stove", "dog_bed", "fridge", "silo", "warehouse", "chest", "chicken_coop"]:
		state.dev_grant_upgrade(id)
	state._mark_all_seen()
	state.inventory.add("plank", 4)
	state.inventory.add("stone", 4)
	coins(700)
	await wait(0.8)
	quiet()
	print("AMPLIAR: ", room().call("upgrade_spots"))
	await look("silo")
	recording = true
	await wait(0.5)
	await shot("0_mapa")
	var arrow := main.find_children("UpMark", "", true, false).filter(func(mark: Node) -> bool: return mark.is_visible_in_tree())
	print("SETAS NO MAPA: ", arrow.map(func(mark: Node) -> String: return mark.get_parent().name))
	var silo := room().call("buy_sprite", "silo") as Sprite2D
	var mark := silo.get_node("UpMark") as Node2D
	await tap(mark.get_global_transform_with_canvas() * (mark.get("anchor") as Vector2))
	await wait(0.45)
	await shot("1_chegando")
	await wait(1.3)
	await shot("2_silo")
	await tap(main.find_child("Level_4", true, false).get_global_rect().get_center())
	await wait(0.5)
	await shot("3_nivel4")
	await wait(2.4)
	await tap_node("BalloonNext")
	await wait(1.6)
	await shot("4_outro")
	await tap_node("BalloonPrev")
	await wait(1.6)
	await tap_node("BuildUpgrade")
	await wait(0.5)
	await shot("5_voando")
	await wait(1.1)
	await shot("6_cai")
	await wait(0.6)
	await shot("7_nivel2")
	await wait(2.6)
	await shot("8_fim")


func _scene_sitio() -> void:
	state.dev_complete_quest("main_4_bench")
	state._mark_all_seen()
	var bag: Object = state.inventory
	bag.add("plank", 1)
	bag.add("stone", 2)
	bag.add("wood", 6)
	coins(230)
	await wait(0.6)
	quiet()
	print("A VENDA: ", room().call("buy_spots"))
	recording = true
	await shot("0_sitio")
	await look("warehouse")
	await tap_buy("warehouse")
	await wait(0.3)
	await shot("1_chegando")
	await wait(1.2)
	await shot("2_falta")
	await tap_node("Slot_2")
	await wait(0.4)
	await shot("3_outro_selo")
	await tap_node("BalloonNext")
	await wait(0.25)
	await shot("4_passando")
	await wait(1.2)
	await shot("5_outra")
	bag.add("plank", 8)
	state._changed()
	(load("res://scripts/ui/buy_balloon.gd") as GDScript).call("open", "warehouse")
	await wait(1.4)
	await shot("6_pode")
	await tap_node("BuildUpgrade")
	await wait(0.4)
	await shot("7_voando")
	await wait(0.5)
	await shot("8_voando")
	await wait(0.35)
	await shot("9_cai")
	await wait(2.4)
	await shot("a_fim")


func _scene_depois() -> void:
	for id: String in ["silo", "warehouse", "workbench"]:
		state.dev_grant_upgrade(id)
	state.dev_complete_quest("main_4_bench")
	state._mark_all_seen()
	coins(400)
	await wait(0.6)
	quiet()
	recording = true
	var arrow := main.find_children("UpMark", "", true, false).filter(func(mark: Node) -> bool: return mark.is_visible_in_tree())
	print("SETAS NO MAPA: ", arrow.map(func(mark: Node) -> String: return mark.get_parent().name))
	var silo := room().call("buy_sprite", "silo") as Sprite2D
	var mark := silo.get_node("UpMark") as Node2D
	await tap(mark.get_global_transform_with_canvas() * (mark.get("anchor") as Vector2))
	await wait(1.6)
	await shot("0_silo_2")
	await tap_node("BuildUpgrade")
	await wait(0.6)
	await shot("1_moedas")
	await wait(0.6)
	await shot("2_cresce")
	await wait(0.15)
	await shot("3_cresce")
	await wait(2.4)
	await shot("4_fim")


func _scene_roupas() -> void:
	state.dev_complete_quest("nina_routes")
	state.dev_grant_upgrade("petshop")
	state._mark_all_seen()
	coins(75)
	await wait(0.8)
	quiet()
	recording = true
	await shot("0_praca")
	(load("res://scripts/ui/places.gd") as GDScript).call("open", "park", "petshop")
	await wait(1.6)
	await shot("1_primeira")
	await tap_node("BalloonNext")
	await wait(0.2)
	await shot("2_troca")
	await wait(1.2)
	await shot("3_falta")
	await tap_node("BalloonPrev")
	await wait(1.3)
	await tap_node("BuildUpgrade")
	await wait(0.5)
	await shot("4_moedas")
	await wait(0.5)
	await shot("5_veste")
	await wait(1.6)
	await shot("6_tirar")
	await tap_node("BalloonPrev")
	await wait(1.4)
	await shot("7_bolsinha")
	await tap_node("BalloonPrev")
	await wait(1.4)
	await shot("8_racao")
	await tap(Vector2(20, 300))
	await wait(0.8)
	await shot("9_fim")
