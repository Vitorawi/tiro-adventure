extends SceneTree
## Sonda (não é teste): conta nós/objetos/órfãos depois de repetir telas e viagens (procura vazamento).
## --path game --resolution 360x780 -s res://tests/perf_leak_probe.gd
func _initialize() -> void:
	_run.call_deferred()
func _snap(tag: String) -> void:
	for i in 4: await process_frame
	print("%-22s nós=%d objetos=%d órfãos=%d recursos=%d memória=%.1f MB" % [tag, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_COUNT)), int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])
func _run() -> void:
	OS.set_environment("TIRO_TEST_TAG", "perf_probe")
	var gs: Node = root.get_node("GameState")
	var events: Node = root.get_node("Events")
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	for i in 10: await process_frame
	gs.call("dev_jump_to_chapter", 10)
	for id in ["silo", "warehouse", "chicken_coop", "cow_barn", "workbench", "mill", "stove"]:
		gs.call("dev_grant_upgrade", id)
	for i in 10: await process_frame
	for w in ["farm", "park", "village", "house"]:
		events.world_requested.emit(w, "")
		for i in 40: await process_frame
	await _snap("base")
	for round in 4:
		for screen in [&"tasks", &"bag", &"pet", &"map"]:
			main.call("show_screen", screen)
			for i in 20: await process_frame
		for w in ["farm", "village", "house"]:
			events.world_requested.emit(w, "")
			for i in 30: await process_frame
		events.sheet_requested.emit("Teste", load("res://scripts/ui/sheet_builder.gd").call("item_detail", "carrot"))
		for i in 10: await process_frame
		events.sheet_close_requested.emit()
		for i in 10: await process_frame
		gs.call("dev_jump_to_chapter", 10)
		await _snap("rodada %d" % (round + 1))
	quit(0)
