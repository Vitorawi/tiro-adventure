extends "res://tests/course_test.gd"
## Treino do passeio (motor): correndo e fazendo cada gesto exatamente na parada (`world.lessons`), passa sem tropeçar,
## inclusive a 2ª parada no ar do pulo duplo; pega os 3 cheiros necessários; sem apertar nada, o percurso ainda termina.
##   godot --headless --path game -s res://tests/course_tutorial_test.gd


## Treino guiado: em cada parada aperta o botão e só solta depois de `until_x`; nos obstáculos repetidos (sem parada)
## repete o gesto na mesma distância do obstáculo.
func _guided(plan: Dictionary, world: Dictionary) -> Object:
	var run: Object = course.call("new_run", plan, world)
	var lessons: Array = world.lessons
	var at := 0
	var release_x := -1.0
	var ducking := false
	var solo: Array = _solo_gestures(world)
	var next_solo := 0
	var steps := 0
	while not run.done and steps < 20000:
		if release_x >= 0.0 and run.x >= release_x:
			if ducking:
				run.release_duck()
			else:
				run.release_jump()
			release_x = -1.0
		while at < lessons.size() and run.x >= float(lessons[at].x):
			var lesson: Dictionary = lessons[at]
			at += 1
			match str(lesson.need):
				"jump", "hold", "tap":
					run.release_jump()
					run.press_jump()
					release_x = float(lesson.until_x)
					ducking = false
				"double":
					run.release_jump()
					run.press_jump()
					release_x = float(lesson.until_x)
					ducking = false
				"duck":
					run.press_duck()
					release_x = float(lesson.until_x)
					ducking = true
		while next_solo < solo.size() and run.x >= float(solo[next_solo].x):
			var gesture: Dictionary = solo[next_solo]
			next_solo += 1
			if gesture.a == "pd":
				run.press_duck()
				ducking = true
				release_x = float(gesture.until)
			else:
				run.release_jump()
				run.press_jump()
				ducking = false
				release_x = float(gesture.until)
		run.step()
		for event: Dictionary in run.out:
			if str(event.kind) in ["hurt", "splash"]:
				var here: Array = world.chunks.filter(func(c: Dictionary) -> bool: return run.x >= float(c.x0))
				print("  %s em %s col %.1f" % [event.kind, here[-1].id, (run.x - float(here[-1].x0)) / float(here[-1].tile)])
		steps += 1
	return run


## Gestos sozinhos (a repetição sem parada), no mesmo ponto relativo ao obstáculo da versão guiada.
func _solo_gestures(world: Dictionary) -> Array:
	var out: Array = []
	for chunk: Dictionary in world.chunks:
		var x0 := float(chunk.x0)
		var t := float(chunk.tile)
		match str(chunk.id):
			"tut_pular":
				out.append({"x": x0 + 16.3 * t, "until": x0 + 18.6 * t, "a": "pj"})
			"tut_alto":
				out.append({"x": x0 + 15.3 * t, "until": x0 + 18.0 * t, "a": "pj"})
			"tut_agachar":
				out.append({"x": x0 + 14.6 * t, "until": x0 + 17.8 * t, "a": "pd"})
			"tut_toldo":
				out.append({"x": x0 + 5.4 * t, "until": x0 + 5.5 * t, "a": "pj"})
			"tut_duplo":
				out.append({"x": x0 + 17.4 * t, "until": x0 + 18.8 * t, "a": "pj"})
				out.append({"x": x0 + 19.2 * t, "until": x0 + 20.0 * t, "a": "pj"})
	return out


func _run() -> void:
	_setup()
	var plan: Dictionary = course.call("training_plan")
	check(bool(plan.training) and str(plan.id) == "training" and plan.has("course"), "plano de treino com percurso")
	var world: Dictionary = course.call("world", plan)
	var needs: Array = world.lessons.map(func(l: Dictionary) -> String: return str(l.need))
	for need: String in ["none", "jump", "hold", "duck", "double", "tap"]:
		check(need in needs, "lição %s" % need)
	for lesson: Dictionary in world.lessons:
		check(str(lesson.text).length() <= 34, "texto curto: %s" % lesson.text)
	print("treino: %.1f s correndo, %d lições, paradas %d" % [float(plan.course.seconds), world.lessons.size(), world.lessons.filter(func(l: Dictionary) -> bool: return bool(l.stop)).size()])
	check(float(plan.course.seconds) > 35.0 and float(plan.course.seconds) < 60.0, "cerca de 45 s")
	var run := _guided(plan, world)
	check(run.done, "chega ao fim")
	check(run.hurts == 0 and run.splashes == 0, "guiado passa sem tropeçar (%d/%d)" % [run.hurts, run.splashes])
	check(run.bones >= 1, "o toldo leva ao osso")
	check(run.trails >= 1, "o treino do cheiro acha o tesouro (%d trilhas)" % run.trails)
	# Sem apertar nada: impossível perder (tropeça, é resgatado e termina).
	var idle: Object = course.call("new_run", plan, world)
	var steps := 0
	while not idle.done and steps < 20000:
		idle.step()
		steps += 1
	check(idle.done, "sem apertar nada também chega")
	_finish()
