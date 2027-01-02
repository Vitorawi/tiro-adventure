extends SceneTree
## Roupas no Dentinhos ilustrado: as 23 aparecem na home, presas a cada quadro, e o provador da loja usa o mesmo Tiro.
##   godot --headless --path game -s res://tests/dentinhos_wear_test.gd   (com vídeo e `-- --shots`: prancha em build/screenshots/dentinhos_wear/)

var fails := 0


func check(ok: bool, text: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", text)


func _initialize() -> void:
	create_timer(100.0).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()


func _run() -> void:
	var state: Node = root.get_node("GameState")
	var collections: Dictionary = root.get_node("Database").get("collections")
	state.call("reset")
	state.call("dev_start_praca")
	var main: Control = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	for i: int in 6: await process_frame
	var pet: Control = main.find_child("PetScreen", true, false)
	var dog: Node = pet.get("_animator")
	dog.set_process(false)
	var target: TextureRect = pet.get("_dog_sprite")
	var wear: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dog_wear_dentinhos.json"))
	var clips: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dog_home_dentinhos.json")).clips
	for clip: String in clips:
		var info: Dictionary = wear.clips[clip]
		var points: Array = (wear.clips[info.same] if info.has("same") else info).points
		for i: int in clips[clip].order: check(i < points.size(), clip + ": ponto de cada quadro")
	var equipped: Dictionary = state.get("progress").equipped
	var count := 0
	for id: String in collections:
		if str(collections[id].get("overlay", "")) == "": continue
		count += 1
		check(wear.items.has(id), id + " tem desenho")
		equipped.head = ""
		equipped.neck = ""
		equipped.body = ""
		equipped[str(collections[id].slot)] = id
		var layer: TextureRect = dog.get("_clothes")[str(collections[id].slot)]
		for clip: String in ["idle_breathe", "head_tilt", "sad", "lick_paw", "pet_head", "eat_loop", "play_ball"]:
			dog.call("_play", StringName(clip), 1)
			check(layer.visible and str(layer.texture.resource_path).contains("/wear/" + id), id + " aparece em " + clip)
			check(is_equal_approx(layer.scale.x, layer.scale.y), id + " não estica")
			check(Rect2(Vector2.ZERO, target.size).grow(6).has_point(layer.position + layer.pivot_offset), id + " no lugar")
		dog.call("_play", &"belly_loop", 1)
		check(layer.visible == (wear.items[id].part != "body"), id + " de barriga para cima")
		dog.call("_play", &"sleep_loop", 1)
		check(layer.visible == (wear.items[id].part == "head"), id + " dormindo")
	check(count == 23, "23 roupas")
	# a peça acompanha a cabeça
	equipped.head = "explorer_hat"
	dog.call("_play", &"head_tilt", 1)
	var hat: TextureRect = dog.get("_clothes").head
	var before := hat.rotation
	dog.set("_frame", 20)
	dog.call("_show")
	check(hat.rotation > before + 0.4, "o chapéu vira com a cabeça")
	# provador da loja
	var portrait: Control = (load("res://scripts/ui/pet_animator.gd") as GDScript).call("portrait", 200)
	root.add_child(portrait)
	await process_frame
	var fitting: Node
	for child: Node in portrait.get_children():
		if child.has_method("play_lesson_pose"): fitting = child
	fitting.set("try_on", {"neck": "red_scarf"})
	check(str(fitting.get("_target").texture.atlas.resource_path).contains("dentinhos"), "provador com o Tiro novo")
	check((fitting.get("_clothes").neck as TextureRect).visible, "provador veste")
	# as outras fases seguem com as roupas de antes
	state.call("dev_set_phase", "adult")
	for i: int in 3: await process_frame
	equipped.neck = "red_scarf"
	dog.call("_play", &"idle_breathe", 1)
	var neck: TextureRect = dog.get("_clothes").neck
	check(neck.visible and neck.material == null and neck.rotation == 0.0, "adulto como antes")
	if "--shots" in OS.get_cmdline_user_args():
		state.call("dev_set_phase", "teething")
		await _sheet(portrait, fitting, collections, equipped)
	print("DENTINHOS_WEAR_TEST: ", "PASS" if fails == 0 else "FAIL %d" % fails)
	quit(0 if fails == 0 else 1)


func _sheet(portrait: Control, fitting: Node, collections: Dictionary, equipped: Dictionary) -> void:
	var folder := ProjectSettings.globalize_path("res://../build/screenshots/dentinhos_wear/")
	DirAccess.make_dir_recursive_absolute(folder)
	for slot: String in equipped: equipped[slot] = ""
	var back := ColorRect.new()
	back.color = Color("cfe0bd")
	back.size = Vector2(360, 780)
	back.z_index = 100
	root.add_child(back)
	portrait.z_index = 101
	portrait.move_to_front()
	portrait.position = Vector2(80, 300)
	fitting.set_process(false)
	for id: String in collections:
		if str(collections[id].get("overlay", "")) == "": continue
		fitting.set("try_on", {str(collections[id].slot): id})
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().get_region(Rect2i(Vector2i(80, 290), Vector2i(200, 240))).save_png(folder + id + ".png")
