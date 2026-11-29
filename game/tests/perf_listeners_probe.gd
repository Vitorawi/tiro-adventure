extends SceneTree
## Sonda (não é teste): mede o que o celular paga a cada ação e a cada segundo, no PC, e compara com a linha de base
## de antes da otimização (29/11/2026, mesmo estado: capítulo 10, Sítio aberto, sem gravar).
## --path game --resolution 360x780 -s res://tests/perf_listeners_probe.gd
##   partes do selo · ouvintes do state_changed · tempo de cada timer de 1 s · montar a sala do Sítio · painéis.

## Medidas ANTES (ms, HEAD de 29/11/2026): nome -> valor.
const BEFORE := {
	"ready_quest_count": 209.7, "world_ready_counts": 6.1,
	"PetScreen._refresh": 285.5, "Main._refresh_guide": 231.7, "WorldsScreen._refresh_header": 103.2,
	"Npc_bloblo._refresh_badge": 85.1, "Npc_lais._refresh_badge": 67.2, "emit state_changed": 843.4,
	"sala farm (_ready)": 901.0,
}

func _initialize() -> void:
	_run.call_deferred()

func _t(c: Callable, n: int = 5) -> float:
	var t := Time.get_ticks_usec()
	for i in n: c.call()
	return float(Time.get_ticks_usec() - t) / 1000.0 / n

func _row(name: String, now: float) -> void:
	var before: float = BEFORE.get(name, -1.0)
	if before >= 0.0:
		print("%-34s antes %8.1f  depois %8.2f ms" % [name, before, now])
	else:
		print("%-34s %24.2f ms" % [name, now])

func _run() -> void:
	OS.set_environment("TIRO_TEST_TAG", "perf_probe")
	var gs: Node = root.get_node("GameState")
	var events: Node = root.get_node("Events")
	var rec: Node = root.get_node("PerfRecorder")
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	for i in 10: await process_frame
	gs.call("dev_jump_to_chapter", 10)
	for id in ["silo", "warehouse", "chicken_coop", "cow_barn", "workbench", "mill"]:
		gs.call("dev_grant_upgrade", id)
	for i in 10: await process_frame
	events.world_requested.emit("farm", "")
	for i in 60: await process_frame
	print("--- partes do selo (ms) ---")
	_row("world_ready_counts", _t(func(): gs.call("world_ready_counts")))
	_row("ready_quest_count", _t(func(): gs.call("ready_quest_count")))
	_row("ready_routine_count", _t(func(): gs.call("ready_routine_count")))
	_row("AlbumScreen.has_new", _t(func(): load("res://scripts/ui/album_screen.gd").call("has_new")))
	_row("PetNotebook.has_new", _t(func(): load("res://scripts/ui/pet_notebook.gd").call("has_new")))
	print("--- ouvintes do state_changed (ms; só os > 0,1) ---")
	var rows: Array = []
	for con: Dictionary in events.state_changed.get_connections():
		var c: Callable = con.callable
		var obj: Object = c.get_object()
		var name := "%s.%s" % [(obj as Node).name if obj is Node else str(obj), c.get_method()]
		if c.get_method() == "_schedule_save": continue
		rows.append([_t(c, 3), name])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	for r: Array in rows:
		if r[0] > 0.1: _row(str(r[1]), float(r[0]))
	var total := Time.get_ticks_usec()
	events.state_changed.emit()
	_row("emit state_changed", float(Time.get_ticks_usec() - total) / 1000.0)
	total = Time.get_ticks_usec()
	gs.call("_changed")
	_row("_changed completo", float(Time.get_ticks_usec() - total) / 1000.0)
	print("--- timers de 1 s (cada disparo, ms) ---")
	var timers_sum := 0.0
	for node: Node in main.find_children("*", "Timer", true, false):
		var timer := node as Timer
		if timer.wait_time > 1.0 or timer.one_shot: continue
		for con: Dictionary in timer.timeout.get_connections():
			var c: Callable = con.callable
			var ms := _t(c, 3)
			if timer.wait_time >= 1.0: timers_sum += ms
			if ms > 0.1: print("%-34s %8.2f ms (a cada %.1f s)" % [("%s.%s" % [timer.get_parent().name, c.get_method()]), ms, timer.wait_time])
	for con: Dictionary in gs.get_child(0).timeout.get_connections() if gs.get_child_count() > 0 and gs.get_child(0) is Timer else []:
		var ms := _t(con.callable, 3)
		timers_sum += ms
		print("%-34s %8.2f ms (a cada 1 s)" % ["GameState.tick", ms])
	print("soma dos timers de 1 s: %.2f ms" % timers_sum)
	print("--- entrar no Sítio e abrir painéis ---")
	var scene: PackedScene = load("res://scenes/levels/room/room.tscn")
	rec.call("start_recording")
	rec.get("_sec_stats").clear()
	# Primeira entrada de verdade: sem as máscaras de navegação já guardadas por outra sala (o Sítio da casca).
	(load("res://scenes/levels/room/room.gd") as GDScript).set("_nav_masks", {})
	var room: Control = scene.instantiate()
	room.set("room_id", "farm")
	room.set("world_id", "farm")
	var t := Time.get_ticks_usec()
	main.add_child(room)
	_row("sala farm (_ready)", float(Time.get_ticks_usec() - t) / 1000.0)
	var stats: Dictionary = rec.get("_sec_stats")
	for k: String in stats:
		if str(k).begins_with("room.") and float(stats[k][1]) > 2000.0:
			print("   %-32s %8.1f ms (x%d)" % [k, float(stats[k][1]) / 1000.0, stats[k][0]])
	room.queue_free()
	rec.call("stop_recording")
	_row("TrickUi.panel (Caderno de truques)", _t(func(): var p: Control = load("res://scripts/ui/trick_ui.gd").call("panel"); main.add_child(p); p.queue_free(), 2))
	_row("YardPlay.menu (Quintal do Tiro)", _t(func(): var p: Control = load("res://scripts/ui/yard_play.gd").call("menu"); main.add_child(p); p.queue_free(), 2))
	quit(0)
