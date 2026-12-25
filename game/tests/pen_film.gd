extends "res://tests/farm_film.gd"
## O galinheiro no jogo de verdade, com o dedo. NÃO é teste. Não grava o save pessoal. Rodar SEM --headless:
##   & $env:GODOT_BIN --path game --resolution 390x844 --fixed-fps 30 -s res://tests/pen_film.gd -- --cena=completo
##   60 quadros por segundo: --resolution 720x1560 --fixed-fps 60 ... -- --cena=completo --60
##   ... -- --fotos=galinheiro      só as telas paradas, em build/screenshots/<pasta>/<largura>/
## Cenas do filme: completo (chegar, comprar, milho, ovo), quatro (casa cheia) e mapa (pegar sem entrar). Fotos: comprar, dia, quatro.

var shots := ""
var k := 1  ## quadros por passo do roteiro: 2 a 60 por segundo


## O roteiro conta em 1/30 de segundo; a 60 quadros cada passo vale dois.
func pause(frames: int) -> void:
	await step(frames * k)


func glide(to: Vector2, frames: int) -> void:
	await super(to, frames * k)


func sweep(points: Array[Vector2], frames_each: int) -> void:
	await super(points, frames_each * k)


func hide_finger(frames: int) -> void:
	await super(frames * k)


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--fotos="):
			shots = arg.trim_prefix("--fotos=")
		if arg == "--60":
			k = 2
	super()


func snap(shot: String) -> void:
	if shots == "":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var folder := ProjectSettings.globalize_path("res://../build/screenshots/%s/%d/" % [shots, root.size.x])
	DirAccess.make_dir_recursive_absolute(folder)
	root.get_texture().get_image().save_png(folder + shot + ".png")
	print("FOTO ", shot)


func pen() -> Control:
	return main.find_child("PenScreen", true, false) as Control


func yard() -> Node2D:
	return pen().get("yard") as Node2D


func on_pen(point: Vector2) -> Vector2:
	return pen().call("to_screen", point) as Vector2


func hen(i: int) -> Vector2:
	return on_pen((yard().get("hens")[i] as Node2D).call("middle") as Vector2)


## O botão da faixa do pedido (Ir ou Pegar).
func strip_button() -> Vector2:
	var strip := ((main.get("_hud") as Control).get("next_step") as Control).get("strip") as Control
	return (strip.call("button_rect") as Rect2).get_center()


func nest(i: int) -> Vector2:
	return on_pen((yard().get("spots")[i] as Node2D).position)


## Bando: "h" com fome, "g" chocando, "r" com ovo pronto.
func flock(who: Array, layout: String, corn: int, coins: int, eggs_made: int = 8) -> void:
	if pen() != null:
		pen().call("close", true)
		await step(2)
	(state.get("inventory") as RefCounted).call("from_dict", {})
	(state.get("inventory") as RefCounted).call("add", "corn", 40)
	state.set("coins", 5000)
	(state.get("stations") as Dictionary)["chicken_coop"].queue.clear()
	(state.get("animals") as Dictionary).clear()
	(state.get("progress") as Object).get("stats")["produce:egg"] = eggs_made
	for id: String in who:
		var error := str(state.call("buy_animal", id))
		if error != "":
			print("FLOCK ", id, ": ", error)
	for i in layout.length():
		if layout[i] == "h":
			continue
		state.call("cook_animal", "eggs", i)
		for entry: Dictionary in (state.get("stations") as Dictionary)["chicken_coop"].queue:
			if int(entry.get("slot", -1)) == i:
				var left := float(entry.ready_at) - float(state.call("now"))
				entry.ready_at = float(entry.ready_at) - (left + 1.0 if layout[i] == "r" else left * (0.35 + 0.2 * i))
	(state.get("inventory") as RefCounted).call("from_dict", {"corn": corn})
	state.set("coins", coins)
	state.call("_changed")
	_quiet()
	await step(20)
	_quiet()


func enter_by_tap() -> void:
	var coop := farm.call("station_sprite", "chicken_coop") as Node2D
	farm.call("_tween_camera", coop.position + Vector2(0, 10), 1.0, 0.0)
	await pause(12)
	if int((state.call("station", "chicken_coop") as RefCounted).call("ready_count", state.call("now"))) > 0:
		farm.call("open_station_tray", "chicken_coop", "", false, coop)  # com ovo pronto o toque só pega: entra pelo Ir
		return
	await tap(farm.call("world_to_screen", coop.position - Vector2(0, 50)), 12)


func finish_batches() -> void:
	for entry: Dictionary in (state.get("stations") as Dictionary)["chicken_coop"].queue:
		entry.ready_at = float(state.call("now")) + 0.1


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.call("reset")
	var progress: Object = state.get("progress")
	progress.seen["intro"] = true
	Motion.reduced = false
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	_finger = Finger.new()
	_finger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_finger)
	await step(30)
	_quiet()
	state.call("dev_content_day", 6)
	for id: String in ["farm", "chicken_coop", "stove", "silo", "fridge"]:
		state.call("_grant_upgrade", id)
	state.call("_mark_all_seen")
	progress.seen["npc_intro:bloblo"] = true
	main.call("_on_world_requested", "farm", "")
	main.call("show_screen", &"map")
	await step(75)
	_quiet()
	var dev := main.find_child("DevButton", true, false) as Control
	if dev != null:
		dev.hide()
	farm = main.find_child("World_farm", true, false)
	if shots != "":
		await _photos()
	else:
		await _film()
	quit(0)


func _photos() -> void:
	if _wants("comprar"):
		await _photos_shop()
	if _wants("dia"):
		await _photos_day()
	if _wants("quatro"):
		await _photos_four()


func _photos_shop() -> void:
	await flock([], "", 0, 60, 0)
	await enter_by_tap()
	await pause(8)
	await snap("a0_entrando")
	await pause(60)
	await snap("a1_vazio")
	await pause(60)
	await snap("a2_vazio_dica")
	await tap(nest(0))
	await pause(12)
	await snap("b0_entrando")
	await pause(50)
	await snap("b1_comprar")
	await tap(node_center("PenNext"))
	await pause(45)
	await snap("b2_outra_raca_trancada")
	await tap(node_center("PenPrev"))
	await pause(40)
	await tap(node_center("PenBuy"))
	await pause(8)
	await snap("b3_comprou")
	await pause(16)
	await snap("b4_pulo")
	await pause(90)
	await snap("b5_sem_milho")
	await tap(node_center("PenFeed"))
	await pause(20)
	await snap("b6_acabou_o_milho")


func _photos_day() -> void:
	await flock(["chicken_white", "chicken_brown"], "hh", 9, 300)
	await enter_by_tap()
	await pause(70)
	await snap("c1_com_fome")
	await tap(node_center("PenFeed"))
	for k in 6:
		await pause(9)
		await snap("c2_milho_%d" % k)
	await pause(90)
	await snap("c3_chocando")
	finish_batches()
	await pause(20)
	await snap("c4_ovo_nascendo")
	await pause(40)
	await snap("c5_ovos_prontos")
	await tap(node_center("PenBasket"))
	await pause(10)
	await snap("c6_pegando")
	await pause(20)
	await snap("c7_pegando")
	await pause(60)
	await snap("c8_depois")


func _photos_four() -> void:
	state.call("_grant_upgrade", "chicken_coop_2")
	await flock(["chicken_white", "chicken_brown", "chicken_black", "chicken_white"], "grhg", 12, 300, 40)
	await enter_by_tap()
	await pause(80)
	await snap("d1_quatro")
	await tap(node_center("PenFeed"))
	await pause(45)
	await snap("d2_uma_come")
	state.call("dev_set_phase", "teething")
	(state.get("progress") as Object).get("owned").erase("chicken_coop_2")
	await flock(["chicken_white", "chicken_brown"], "gg", 12, 300, 40)
	await enter_by_tap()
	await pause(80)
	await snap("d3_ampliar")
	await tap(on_pen((yard().get("spots")[2] as Node2D).position - Vector2(0, 40)))
	await pause(45)
	await snap("d4_ampliar_aberto")


func _film() -> void:
	if _wants("completo"):
		await _story()
	if _wants("quatro"):
		await _crowd()
	if _wants("mapa"):
		await _from_map()


## A história toda: chegar, comprar a primeira, dar milho, esperar e pegar o ovo que a vovó pediu.
func _story() -> void:
	state.call("dev_content_day", 4)
	(state.get("progress") as Object).get("claimed_quests")["week_coop"] = true
	await flock([], "", 4, 60, 0)
	_at = Vector2(300, 640)
	_begin("completo")
	await enter_by_tap()
	await hide_finger(34)
	await tap(nest(0), 12)
	await hide_finger(40)
	await tap(node_center("PenNext"), 10)
	await pause(40)
	await tap(node_center("PenPrev"), 14)
	await pause(36)
	await tap(node_center("PenBuy"), 12)
	await hide_finger(92)
	await tap(strip_button(), 14)
	await hide_finger(70)
	await tap(node_center("PenFeed"), 12)
	await hide_finger(150)
	finish_batches()
	await pause(50)
	await tap(nest(0), 13)
	await hide_finger(140)
	await tap(strip_button(), 14)
	await hide_finger(60)
	await tap(node_center("PenBack"), 12)
	await hide_finger(24)
	_end()


## Pegar do mapa sem entrar; depois entrar, dar milho e voltar pela plaquinha.
func _from_map() -> void:
	await flock(["chicken_white", "chicken_brown"], "rr", 6, 120)
	var coop := farm.call("station_sprite", "chicken_coop") as Node2D
	farm.call("_tween_camera", coop.position + Vector2(0, 60), 1.0, 0.0)
	_at = Vector2(300, 640)
	_begin("mapa")
	await hide_finger(24)
	await tap(farm.call("world_to_screen", coop.position - Vector2(0, 50)), 14)
	await snap("e1_pegou_do_mapa")
	await hide_finger(92)
	await tap(farm.call("world_to_screen", coop.position - Vector2(0, 50)), 12)
	await hide_finger(50)
	await tap(node_center("PenFeed"), 12)
	await hide_finger(130)
	await tap(node_center("PenBack"), 14)
	await hide_finger(40)
	_end()


## Casa cheia: quatro galinhas em momentos diferentes.
func _crowd() -> void:
	state.call("_grant_upgrade", "chicken_coop_2")
	await flock(["chicken_white", "chicken_brown", "chicken_black", "chicken_white"], "hhhh", 12, 300, 40)
	_at = Vector2(300, 640)
	_begin("quatro")
	await enter_by_tap()
	await hide_finger(40)
	await tap(node_center("PenFeed"), 12)
	await hide_finger(170)
	finish_batches()
	await pause(96)
	await tap(node_center("PenBasket"), 12)
	await hide_finger(120)
	_end()
