extends "res://tests/leash_run_shots.gd"
## Capturas do treino na tela do passeio de plataforma. Não é teste de regra. Rodar SEM --headless:
##   godot --path game --resolution 360x780 -s res://tests/leash_run_tutorial_shots.gd -- --out=leash_run [--gif]
## `<largura>x<altura>_t_<nome>.png` (cada parada e item), 24 quadros em <out>/q_tutorial_<largura>/ e, com `--gif`,
## quadros em <out>/gif_tutorial/.


func _moments() -> void:
	var leash: GDScript = load("res://scripts/ui/leash_walk.gd")
	state.get("progress").stats.erase("leash_training")
	var width := root.size.x
	var walk: Control = leash.call("start_training")
	walk.set("manual", true)
	walk.set_process(false)
	for i in 5:
		await process_frame
	var run: RefCounted = walk.get("run")
	var guard := 0
	var held := 0
	var stop := 0
	var shown := {}
	var sheet := 0
	var movie := 0
	var total := int(float((walk.call("world_data") as Dictionary).seconds) * 60.0)
	var solo: Array = _solo(walk.call("world_data"))
	var next_solo := 0
	var solo_until := -1.0
	var solo_kind := ""
	var steps := 0
	while guard < 9000 and str(walk.get("state")) != "training_done":
		guard += 1
		var mode := str(walk.get("state"))
		if mode == "tutorial":
			held += 1
			if held == 40:
				stop += 1
				await save("t_%02d_parada_%s" % [stop, str(walk.get("_tut_wait"))])
			if held >= 60:
				walk.call("duck_press" if str(walk.get("_tut_wait")) == "duck" else "jump_press")
				held = 0
		else:
			held = 0
			while next_solo < solo.size() and run.x >= float(solo[next_solo][0]):
				solo_kind = str(solo[next_solo][2])
				solo_until = float(solo[next_solo][1])
				walk.call(solo_kind + "_press")
				next_solo += 1
			if solo_until >= 0.0 and run.x >= solo_until:
				walk.call(solo_kind + "_release")
				solo_until = -1.0
		_tick(walk)
		if mode == "walk":
			steps += 1
		var panel := walk.get("_tut_panel") as Control
		var label := walk.get("_tut_label") as Label
		if mode == "walk" and panel.visible and not shown.has(label.text):
			shown[label.text] = 1
		elif mode == "walk" and panel.visible and shown[label.text] < 41:
			shown[label.text] += 1
			if shown[label.text] == 40:
				await save("t_item_%d" % shown.size())
		if guard % 4 == 0:
			await process_frame
		if guard >= int((sheet + 0.5) * (total + 420) / 24.0) and sheet < 24:
			await save("q_%02d" % sheet, "q_tutorial_%d" % width)
			sheet += 1
		if gif and guard % 3 == 0 and guard > 300 and movie < 280:
			await save("f_%04d" % movie, "gif_tutorial")
			movie += 1
	for i in 90:
		_tick(walk)
		if i % 4 == 0:
			await process_frame
	await save("t_fim")
	print("treino: %d tropeços, %d quedas, %d ossos, %d trilhas" % [run.hurts, run.splashes, run.bones, run.trails])
	walk.call("cancel")
	await process_frame


## Os gestos sozinhos do treino (sem parada), como no teste do motor: [x, soltar em x, botão].
func _solo(world: Dictionary) -> Array:
	var out: Array = []
	var plan := {"tut_pular": [[16.3, 18.6, "jump"]], "tut_alto": [[15.3, 18.0, "jump"]], "tut_agachar": [[14.6, 17.8, "duck"]],
			"tut_toldo": [[5.4, 5.5, "jump"]], "tut_duplo": [[17.4, 18.8, "jump"], [19.2, 20.0, "jump"]]}
	for chunk: Dictionary in world.chunks:
		for spot: Array in plan.get(str(chunk.id), []):
			out.append([float(chunk.x0) + float(spot[0]) * float(chunk.tile), float(chunk.x0) + float(spot[1]) * float(chunk.tile), spot[2]])
	return out


func _rescue() -> void:
	pass


## Com `--gif` o roteiro base chama `_gif`: aqui é o mesmo treino, que grava os próprios quadros.
func _gif() -> void:
	await _moments()
