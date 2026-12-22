extends "res://tests/leash_run_shots.gd"
## Capturas dos estados da interface do passeio (05_INTERFACE.md). Não é teste. Rodar SEM --headless:
##   godot --path game --resolution 360x780 -s res://tests/leash_run_ui_shots.gd -- --out=ui_passeio
## `<largura>x<altura>_<estado>.png`: normal, apertado, duplo, susto, trilha, ultimo_osso, chegada, confirmar_x.


func _moments() -> void:
	# Passeio da praça: normal (com biscoitos e medalhas), Pular apertado, pulo duplo, trilha + poder e chegada.
	var walk := await _open(IDS)
	var inputs := _solve(walk)
	var cursor := [0]
	var run: RefCounted = walk.get("run")
	var taken := {}
	var guard := 0
	while guard < 9000 and str(walk.get("state")) != "ending":
		guard += 1
		_apply(walk, inputs, cursor)
		_tick(walk)
		var want := ""
		if not taken.has("normal") and run.treats > 25 and run.grounded:
			want = "normal"
		elif not taken.has("apertado") and run.treats > 30 and run.jump_held:
			want = "apertado"
		elif not taken.has("duplo") and run.t > 6.0 and not run.grounded and run.air_jumps > 0:
			want = "duplo"
		elif not taken.has("trilha") and bool((walk.get("_scent_row") as Control).visible) and run.puffs_got[int(walk.get("_hud_trail")) / 10] >= 2:
			want = "trilha"
			run.magnet_left = maxf(run.magnet_left, 0.6)
			run.shield = true
			_tick(walk)
		elif run.bones > int(taken.get("bones", 0)) and (walk.get("_flying") as Array).is_empty():
			taken["bones"] = run.bones
			await save("ultimo_osso")
		if want != "":
			taken[want] = true
			await save(want)
		if guard % 6 == 0:
			await process_frame
	for i in 40:
		_tick(walk)
		if i % 4 == 0:
			await process_frame
	await save("chegada")
	await _close(walk)

	# Confirmação do X.
	walk = await _open(IDS)
	for i in 240:
		_tick(walk)
	walk.call("finish_early")
	for i in 4:
		await process_frame
	await save("confirmar_x")
	await _close(walk)

	# Susto (regador na rua): Segurar vermelho com o anel enchendo.
	var plan: Dictionary = course.call("plan_from_ids", "flower_street", ["rua_basico", "rua_regador", "rua_caixotes"], 5, {"seed": 3})
	plan["id"] = "shots"
	plan["route"] = "flower_street"
	walk = (load("res://scripts/ui/leash_run.gd") as GDScript).new()
	walk.set("route", "flower_street")
	walk.set("plan", plan)
	walk.set("manual", true)
	walk.name = "LeashWalk"
	main.add_child(walk)
	for i in 3:
		await process_frame
	walk.set_process(false)
	inputs = _solve(walk)
	cursor = [0]
	run = walk.get("run")
	guard = 0
	var held := 0
	while guard < 9000 and str(walk.get("state")) != "ending":
		guard += 1
		if walk.get("_scaring"):
			if not run.duck_held:
				walk.call("duck_press")
		else:
			_apply(walk, inputs, cursor)
		_tick(walk)
		if walk.get("_scaring") and run.duck_held:
			held += 1
			if held == 18:
				await save("susto")
				break
		if guard % 6 == 0:
			await process_frame
	await _close(walk)
	print("estados: ", taken.keys(), " ossos=", taken.get("bones", 0), " susto=", held)


func _rescue() -> void:
	pass
