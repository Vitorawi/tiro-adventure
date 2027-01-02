extends SceneTree
## Home do Dentinhos: as animações ilustradas da fase tocam nos carinhos, no sono e nos cuidados, e as outras fases não mudam.
##   godot --headless --path game -s res://tests/dentinhos_home_test.gd

var fails := 0
var dog: Node
var state: Node


func check(ok: bool, text: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", text)


func clip() -> String:
	return str(dog.get("_clip"))


## Anda o tempo dele até trocar de clipe (ou até o limite).
func finish(limit: float = 12.0) -> void:
	var from := clip()
	while limit > 0.0 and clip() == from:
		dog.call("_process", 0.05)
		limit -= 0.05


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()


func _run() -> void:
	state = root.get_node("GameState")
	state.call("reset")
	state.call("dev_start_praca")
	var main: Control = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	for i: int in 6: await process_frame
	var pet: Control = main.find_child("PetScreen", true, false)
	dog = pet.get("_animator")
	dog.set_process(false)
	check(state.get("growth").phase == "teething", "o atalho abre no Dentinhos")
	var target: TextureRect = pet.get("_dog_sprite")
	# o rostinho dele (missões, pedidos, conversas, caderneta) é sempre o da fase, nunca o pixel antigo
	var art: GDScript = load("res://scripts/ui/dog_art.gd")
	var look: Dictionary = state.call("dog_look")
	var faces := {"missões": load("res://scripts/ui/quest_art.gd").call("face", "tiro"), "alto da tela": load("res://scripts/ui/home_ui.gd").call("head_texture"),
		"cabeça": art.call("head"), "de frente": art.call("front"), "retrato": look.portrait, "de frente na ficha": look.idle_front}
	for place: String in faces:
		var face: Texture2D = load(faces[place]) if faces[place] is String else faces[place]
		var file: Texture2D = (face as AtlasTexture).atlas if face is AtlasTexture else face
		check(file != null and file.resource_path.begins_with("res://assets/sprites/dogs/tiro/dentinhos/"), "rostinho da fase em " + place)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dog_home_dentinhos.json"))
	for id: String in data.clips:
		dog.call("_play", StringName(id), 1)
		check(clip() == id, id + " toca")
		var frames: Array = dog.call("_clip_frames")
		check(frames.size() == (data.clips[id].order as Array).size(), id + " tem todos os quadros")
		var sheet: Texture2D = (target.texture as AtlasTexture).atlas
		check(str(sheet.resource_path).begins_with(str(data.dir)), id + " usa o desenho da fase")
		for frame: AtlasTexture in frames:
			check(Rect2(Vector2.ZERO, sheet.get_size()).encloses(frame.region), id + ": recorte dentro da folha")
			check(absf(frame.get_size().aspect() - 1016.0 / 857.0) < 0.01, id + ": mesmo quadro virtual")
	# carinho na cabeça: toca uma vez, continua enquanto o dedo passa, sem recomeçar
	dog.call("_play", &"idle_breathe", 1)
	dog.call("stroke", &"head", 0.1)
	check(clip() == "pet_head", "carinho na cabeça")
	dog.set("_frame", 6)
	dog.call("stroke", &"head", 0.1)
	check(int(dog.get("_frame")) == 6, "o dedo passando não recomeça o carinho")
	# barriga: deita, fica enquanto há carinho e levanta quando solta
	dog.call("_play", &"idle_breathe", 1)
	dog.call("stroke", &"belly", 0.1)
	check(clip() == "belly_enter", "barriga: começa a deitar")
	finish()
	check(clip() == "belly_loop", "barriga para cima")
	dog.call("end_stroke")
	finish()
	check(clip() == "belly_exit", "solta e ele levanta")
	finish()
	check(clip() == "idle_breathe", "volta a respirar")
	# os cuidados têm desenho próprio, e ele volta ao descanso
	for action: StringName in [&"feed", &"bathe", &"play"]:
		dog.call("react", action)
		check(clip() in ["eat_enter", "bath", "play_ball"], "%s tem desenho: %s" % [action, clip()])
		for i: int in 3:
			if clip() != "idle_breathe": finish()
		check(clip() == "idle_breathe" and not bool(dog.call("caring")) or clip() == "idle_breathe", "%s termina" % action)
	# sono
	dog.call("set_sleeping", true)
	check(clip() == "sleep_enter", "fecha os olhinhos")
	finish()
	check(clip() == "sleep_loop", "dorme")
	dog.call("set_sleeping", false)
	check(clip() == "sleep_exit", "acorda")
	finish()
	check(clip() == "idle_breathe", "acordado")
	check(str((load("res://scripts/ui/home_ui.gd").call("head_texture") as Texture2D).resource_path).begins_with(str(data.dir)), "o rostinho do alto é o da fase")
	# as outras fases seguem como eram
	state.call("dev_set_phase", "explorer")
	for i: int in 3: await process_frame
	check((dog.get("_set") as Dictionary).is_empty() and not bool(dog.call("_animaref_enabled")), "Aventureiro não usa o desenho do Dentinhos")
	check((dog.call("_clip_frames") as Array).size() > 0, "Aventureiro tem desenho")
	state.call("dev_set_phase", "puppy")
	for i: int in 3: await process_frame
	check((dog.get("_set") as Dictionary).is_empty() and bool(dog.call("_animaref_enabled")), "Filhotinho continua no dele")
	check((dog.call("_clip_frames") as Array).size() == 36, "Filhotinho tem os 36 quadros")
	print("DENTINHOS_HOME ", "PASS" if fails == 0 else "FAIL %d" % fails)
	quit(1 if fails else 0)
