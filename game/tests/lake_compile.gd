extends SceneTree
## Os scripts da pesca abrem? (só compila; usado enquanto a tela é montada) NÃO é teste da suíte.

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var bad := 0
	for dir: String in ["res://scripts/ui/", "res://scripts/state/", "res://autoload/", "res://tests/helpers/"]:
		for file in DirAccess.get_files_at(dir):
			if not file.ends_with(".gd"):
				continue
			var script := load(dir + file) as GDScript
			if script == null or not script.can_instantiate():
				bad += 1
				print("RUIM ", dir + file)
	print("COMPILA ", "PASS" if bad == 0 else "FAIL %d" % bad)
	quit(0 if bad == 0 else 1)
