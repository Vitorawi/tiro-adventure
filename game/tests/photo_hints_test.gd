extends SceneTree
## O que falta em cada foto do Álbum: frase curta, quem pede, ícone, destino do Ir que existe e contador. Consulta pura.
var failures := 0
var state: Node
var db: Node
var destinations: Array[Dictionary] = []


func _initialize() -> void:
	_run.call_deferred()
	create_timer(60).timeout.connect(func() -> void:
		print("PHOTO HINTS TEST: TIMEOUT")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Pistas: " + message)


func _run() -> void:
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	var places := load("res://scripts/ui/places.gd")
	state.reset()
	state.progress.seen["intro"] = true
	state.dev_unlock_everything()
	state.dev_reset_album()
	var events := root.get_node("Events")
	events.sheet_requested.connect(func(_title: String, content: Control) -> void: content.queue_free())
	events.world_requested.connect(func(world: String, place: String) -> void: destinations.append({"world": world, "place": place}))
	events.screen_requested.connect(func(screen: StringName) -> void: destinations.append({"screen": str(screen)}))
	var before: String = JSON.stringify(state.to_dict())
	for entry: Dictionary in db.album.photos:
		var id := str(entry.id)
		var hint: Dictionary = state.photo_hint(id)
		check(str(hint.todo) != "" and str(hint.text) != "" and db.npcs.has(str(hint.who)), id + ": frase e quem pede")
		check(ResourceLoader.exists("res://assets/sprites/ui/icons/" + str(hint.icon) + ".png"), id + ": ícone")
		var go: Dictionary = hint.go
		if go.is_empty() or go.has("growth"): continue
		if go.has("world"):
			check(db.worlds.has(str(go.world)), id + ": mundo existe")
			var place := str(go.get("place", ""))
			check(place in ["", "find"] or db.worlds[go.world].places.has(place), id + ": lugar existe")
		elif go.has("screen"):
			check(str(go.screen) in ["pet", "tasks", "bag", "worlds"], id + ": aba existe")
		else:
			check(go.get("notebook", "") == "missions", id + ": caderninho")
	check(JSON.stringify(state.to_dict()) == before, "consultar não muda nada")
	for entry: Dictionary in db.album.photos:
		var go: Dictionary = state.photo_hint(str(entry.id)).go
		if go.is_empty() or go.has("growth"): continue
		var count := destinations.size()
		places.call("go", go)
		check(destinations.size() > count, str(entry.id) + ": o Ir leva a algum lugar")
	check(state.photo_hint("inexistente").is_empty(), "foto que não existe")
	# Contador de verdade, com teto na meta.
	for pair: Array in [[3, 3], [18, 18], [24, 20]]:
		state.progress.stats["order:snacks"] = pair[0]
		var hint: Dictionary = state.photo_hint("a_bloblo_helper")
		check(hint.have == pair[1] and hint.need == 20, "encomendas %d de 20" % pair[1])
	check(state.photo_hint("d_month").need == 0, "data não inventa contador")
	print("PHOTO HINTS TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
