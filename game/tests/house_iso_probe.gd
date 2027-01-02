extends SceneTree
## Raio-x da Casa (NÃO é teste): fotos do começo ao completo, chão andável por cima e o andar do Tiro medido quadro a
## quadro. Rodar sem --headless:
##   $env:TIRO_TEST_TAG="casa"; godot --path game --resolution 360x780 -s res://tests/house_iso_probe.gd -- --out=casa_hoje
## Saída: build/screenshots/<out>/*.png e walk.csv (tempo, x, y, animação, quadro).

var state: Node
var main: Node
var out := "casa_hoje"
var part := "estados"


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--parte="):
			part = arg.trim_prefix("--parte=")
	_run.call_deferred()
	create_timer(125, true, false, true).timeout.connect(func() -> void: quit(1))


func _folder() -> String:
	var folder := ProjectSettings.globalize_path("res://../build/screenshots/%s/" % out)
	DirAccess.make_dir_recursive_absolute(folder)
	return folder


func shot(id: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder() + id + ".png")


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


func room() -> Control:
	return main.find_child("World_house", true, false) as Control


func enter() -> void:
	main.call("_on_world_requested", "house", "")
	main.call("show_screen", &"map")
	await create_timer(0.8).timeout
	quiet()
	await create_timer(0.3).timeout


## Chão andável por cima da cena: verde = livre, vermelho = dentro do piso, mas bloqueado.
func overlay(on: bool) -> void:
	var view := room()
	var world: Node2D = view.get("_world")
	var old := world.get_node_or_null("NavOverlay")
	if old != null:
		old.free()
	if not on:
		return
	var layer := Node2D.new()
	layer.name = "NavOverlay"
	layer.z_index = 4
	var free_cells := {}
	for cell: Vector2i in view.get("_walkable"):
		free_cells[cell] = true
	var data: Dictionary = view.get("_room")
	var floor_poly := PackedVector2Array()
	for p: Array in data.floor:
		floor_poly.append(Vector2(p[0], p[1]))
	layer.draw.connect(func() -> void:
		for x in 125:
			for y in 113:
				var center := Vector2(x * 8 + 4, y * 8 + 4)
				if free_cells.has(Vector2i(x, y)):
					layer.draw_rect(Rect2(center - Vector2(3, 3), Vector2(6, 6)), Color(0.1, 0.9, 0.3, 0.55))
				elif Geometry2D.is_point_in_polygon(center, floor_poly):
					layer.draw_rect(Rect2(center - Vector2(3, 3), Vector2(6, 6)), Color(1.0, 0.1, 0.1, 0.4)))
	world.add_child(layer)


func area(tag: String) -> void:
	var view := room()
	var data: Dictionary = view.get("_room")
	var floor_poly := PackedVector2Array()
	for p: Array in data.floor:
		floor_poly.append(Vector2(p[0], p[1]))
	var inside := 0
	for x in 125:
		for y in 113:
			if Geometry2D.is_point_in_polygon(Vector2(x * 8 + 4, y * 8 + 4), floor_poly):
				inside += 1
	print("CASA %s: piso %d células, andável %d (%.0f%%), zoom %.3f" % [tag, inside, (view.get("_walkable") as Array).size(), 100.0 * (view.get("_walkable") as Array).size() / inside, float(view.get("_zoom"))])


## Leva o Tiro por um roteiro fixo (pela mesma porta das reações do jogo) e grava cada quadro em tempo real.
func record_walk() -> void:
	var view := room()
	var dog: Node2D = view.get("_dog")
	var file := FileAccess.open(_folder() + "walk.csv", FileAccess.WRITE)
	file.store_line("ms,x,y,anim,frame,flip,trecho,facing,speed,cruise,dt,free")
	# Na Casa quem desenha é o boneco (`_figure`); nos outros mundos, o sprite.
	var sprite: Variant = dog.get("_sprite")
	var figure: Variant = dog.get("_figure")
	var route: Array[Vector2] = [Vector2(330, 620), Vector2(640, 600), Vector2(470, 700), Vector2(420, 470), Vector2(560, 560)]
	var start := Time.get_ticks_msec()
	for leg: int in route.size():
		dog.call("react_at", &"happy", route[leg])
		var goal: Vector2 = view.call("nearest_floor_point", route[leg])
		var leg_start := Time.get_ticks_msec()
		while dog.position.distance_to(goal) > 1.0 and Time.get_ticks_msec() - leg_start < 9000:
			await process_frame
			# Colunas do andar novo (vazias no andar antigo, que não tinha `mover`).
			var mover: Variant = dog.get("mover")
			var extra := ["", 0.0, 0.0]
			if mover != null:
				extra = [mover.facing, mover.speed(), mover.cruise]
			var free := view.call("segment_free", dog.position, dog.position) as bool if view.has_method("segment_free") else true
			file.store_line("%d,%.3f,%.3f,%s,%d,%s,%d,%s,%.3f,%.3f,%.5f,%s" % [Time.get_ticks_msec() - start, dog.position.x, dog.position.y, figure.current_pose() if figure != null else sprite.animation, 0 if figure != null else sprite.frame, false if figure != null else sprite.flip_h, leg, extra[0], extra[1], extra[2], dog.get_process_delta_time(), free])
	file.close()
	print("CASA: andar gravado em %.1f s" % ((Time.get_ticks_msec() - start) / 1000.0))


func _run() -> void:
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.reset()
	state.progress.seen["intro"] = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.0).timeout
	quiet()
	await enter()
	match part:
		"estados":
			await part_states()
		"camera":
			await part_camera()
		"vida":
			await part_life()
		"compras":
			await part_shopping()
		"inteira":
			await part_whole()
	quit(0)


func part_states() -> void:
	area("começo")
	await shot("a_comeco")
	for id: String in ["dog_bed", "stove", "fridge"]:
		state.dev_grant_upgrade(id)
	await create_timer(0.4).timeout
	quiet()
	area("com cama, fogão e geladeira")
	await shot("b_meio")
	await unlock()
	area("tudo comprado")
	await shot("c_tudo")
	overlay(true)
	await shot("c_tudo_chao")
	overlay(false)
	if "--walk" in OS.get_cmdline_user_args():
		await record_walk()


func unlock() -> void:
	state.dev_unlock_everything()
	await create_timer(0.6).timeout
	quiet()


## Centraliza um ponto da sala, sem animação, no zoom dado.
func look(point: Vector2, zoom: float = -1.0) -> void:
	var view := room()
	view.call("_tween_camera", point, float(view.get("_zoom")) if zoom < 0.0 else zoom, 0.0)
	await create_timer(0.35).timeout


## Parede de lembranças cheia: 3 fotos penduradas, a da moldura e as 4 lembranças entregues.
func memories() -> void:
	var db := root.get_node("Database")
	state.growth.phase = "adult"
	for id: String in ["h_arrival", "f_bath", "h_growth_puppy", "h_first_trick"]:
		state.dev_take_photo(id, 2)
	for i in 45:
		var id := str(db.album.photos[i].id)
		if not state.album.has_photo(id):
			state.album.photos[id] = {"at": 0.0, "seen": true, "rarity": 1}
	var given := {}
	for entry: Dictionary in db.house.shelf:
		given[str(entry.id)] = 1
	state.growth.delivered = {"teething": given}
	for id: String in ["h_arrival", "f_bath", "h_growth_puppy"]:
		state.hang_photo(id)
	state.set_main_photo("h_first_trick")
	state.call("_changed")
	await create_timer(0.6).timeout
	quiet()
	print("CASA lembranças: ", state.keepsakes_delivered(), " parede ", state.album.wall)


func part_camera() -> void:
	await unlock()
	await memories()
	var view := room()
	view.call("_zoom_at", view.size / 2.0, 0.0)
	await create_timer(0.3).timeout
	print("CASA zoom mínimo ", view.get("_zoom"), " tela ", view.size)
	await shot("d_afastado")
	view.call("_show_whole_room")
	print("CASA abertura ", view.get("_zoom"))
	await look(Vector2(230, 450))
	await shot("e_porta")
	await look(Vector2(790, 430))
	await shot("f_lembrancas")
	await look(Vector2(720, 640))
	await shot("g_sofa")


func dog_sleeps() -> void:
	await create_timer(1.0).timeout
	state.dog.needs["energy"] = 10.0
	state.dog.commit(state.now())
	state.dog.needs["energy"] = 10.0
	state.set_sleeping(true)
	quiet()
	room().call("refresh_sleep_points")
	var dog: Node2D = room().get("_dog")
	for i in 90:
		if dog.get("_on_sofa"):
			break
		await create_timer(0.2).timeout
	await create_timer(0.8).timeout
	quiet()
	print("CASA dorme em ", dog.get("sleep_spot"), " ", dog.position, " no lugar ", dog.get("_on_sofa"), " dormindo ", state.dog.sleeping)


func part_life() -> void:
	await unlock()
	await dog_sleeps()
	await look(Vector2(360, 570))
	await shot("h_caminha")
	state.set_sleeping(false)
	for id: String in ["dog_bed", "bed_soft", "bed_luxe"]:
		state.progress.owned.erase(id)
	state.call("_changed")
	await create_timer(0.3).timeout
	await dog_sleeps()
	await look(Vector2(660, 620))
	await shot("h2_sofa")
	state.set_sleeping(false)
	state.progress.owned["dog_bed"] = true
	var db := root.get_node("Database")
	var queued := {}
	for id: String in db.recipes:
		var station := str(db.recipes[id].get("station", ""))
		if station in ["stove", "blender"] and not queued.has(station) and not bool(db.recipes[id].get("hidden", false)):
			queued[station] = true
			state.station(station).enqueue(id, 600.0, state.now())
	state.call("_changed")
	quiet()
	room().call("_show_whole_room")
	await create_timer(1.8).timeout
	await shot("i_fogao_aceso")
	await look(Vector2(430, 360), 1.6)
	await shot("i_fogao_perto")
	var visit: Dictionary = state.friend_state.entry("pipoca")
	visit.visit_pending = true
	state.friend_state.friends["pipoca"] = visit
	state.call("_changed")
	room().call("_sync_friends")
	quiet()
	room().call("_show_whole_room")
	await create_timer(2.5).timeout
	await shot("j_visita")
	for npc: Node2D in room().get("_npcs"):
		print("CASA npc ", npc.get("npc_id"), " amigo ", npc.get("friend_id"), " ", npc.position, " visível ", npc.visible, " a ", npc.modulate.a, " figura ", npc.get("_figure"))


func part_shopping() -> void:
	await unlock()
	for id: String in ["stove", "fridge", "dog_bed", "bed_soft", "bed_luxe", "chest", "blender", "sofa"]:
		state.progress.owned.erase(id)
	state.call("_changed")
	await create_timer(0.6).timeout
	quiet()
	await shot("k_mais")
	await unlock()
	var view := room()
	view.call("point_at", "place:stove", 20.0)
	await create_timer(0.9).timeout
	await shot("l_alfinete")
	view.call("point_at", "place:door", 20.0)
	await create_timer(0.9).timeout
	await shot("l2_alfinete_porta")
	view.call("clear_pointer")
	var stove: Sprite2D = view.find_child("stove", true, false)
	view.call("_on_object_tapped", "place:stove", stove)
	await create_timer(0.9).timeout
	quiet_modals()
	await shot("m_cozinha")


func quiet_modals() -> void:
	for member: String in ["_celebration", "_welcome"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			node.hide()


## A sala inteira sem HUD, para mostrar o tamanho dela (rode deitado: --resolution 1648x1440). Imprime também o pedaço que
## um celular de 360 px mostra ao abrir, em unidades da sala.
func part_whole() -> void:
	await unlock()
	await memories()
	var view := room()
	main.call("set_hud_hidden", "foto", true)
	main.call("set_tabs_hidden", "foto", true)
	(main.find_child("WorldBar", true, false) as CanvasItem).hide()
	(view.get("_dog") as Node2D).position = Vector2(560, 610)
	await look(Vector2(500, 480), 0.0)
	print("CASA inteira: zoom %.3f, canto %s, fim %s" % [view.get("_zoom"), view.call("screen_to_world", Vector2.ZERO), view.call("screen_to_world", view.size)])
	await create_timer(0.6).timeout
	for spark: CanvasItem in (view.get("_sparks") as Dictionary).values():
		spark.hide()
	for id: String in ["TopNotice", "MomentNotice", "RecenterButton"]:
		var extra := main.find_child(id, true, false) as CanvasItem
		if extra != null:
			extra.modulate.a = 0.0
	await shot("inteira")
