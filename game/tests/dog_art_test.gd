extends SceneTree
## Os desenhos do cachorro: toda ficha de `dogs.json` aponta para arquivo que existe, e nenhuma tela escreve o caminho por conta própria.

const HOMES := ["res://assets/sprites/dogs/", "characters/tiro_pet_puppy", "characters/tiro_world_puppy", "tirinho_", "part_tiro", "taste_liked", "arrival_pup"]
const KEYS := ["clips", "portrait", "front", "growth", "growth_pencil", "parts", "clip_fallback"]

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", what)


func _run() -> void:
	await process_frame
	var art: GDScript = load("res://scripts/ui/dog_art.gd")
	var lost: Array = art.call("problems")
	check(lost.is_empty(), "arquivos que faltam: " + str(lost))
	var database := root.get_node("Database")
	for phase: Dictionary in database.get("growth").phases:
		var body := str(phase.body)
		check(art.call("has_body", body), "fase %s sem corpo" % phase.id)
		for key: String in KEYS:
			check((art.call("body", body).home as Dictionary).has(key), "%s sem %s" % [body, key])
		check(art.call("still", body) is Texture2D, body + " sem desenho principal")
	# Crescer troca os desenhos sozinho.
	var state := root.get_node("GameState")
	var before: String = state.get("growth").phase
	for phase: Dictionary in database.get("growth").phases:
		state.get("growth").phase = str(phase.id)
		check(str(art.get("phase")) == str(phase.id), "o DogArt não soube da fase %s" % phase.id)
		check(str(art.call("game_body")) == str(art.call("stage", str(phase.id)).game), "joguinhos da fase %s" % phase.id)
	state.get("growth").phase = before
	for frame: int in int(art.call("mini_frames")):
		check(ResourceLoader.exists(str(art.call("mini", frame))), "Tirinho %d" % frame)
	check(art.call("is_illustrated", str(art.call("home", "puppy", "reference"))), "o principal do filhote é ilustrado")
	check(not art.call("is_illustrated", str(art.call("home", "adult", "portrait"))), "o adulto ainda é pixel")
	for folder: String in ["res://scripts", "res://scenes", "res://autoload"]:
		_scan(folder)
	print("DOG_ART_TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)


## Caminho de desenho do cachorro escrito fora do DogArt.
func _scan(folder: String) -> void:
	for sub: String in DirAccess.get_directories_at(folder):
		_scan(folder + "/" + sub)
	for file: String in DirAccess.get_files_at(folder):
		if not file.ends_with(".gd") or file == "dog_art.gd":
			continue
		var text := FileAccess.get_file_as_string(folder + "/" + file)
		for piece: String in HOMES:
			check(not text.contains(piece), "%s escreve um caminho do cachorro (%s)" % [file, piece])
