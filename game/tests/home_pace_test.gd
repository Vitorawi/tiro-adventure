extends SceneTree
## O compasso do começo (`HomePace`): uma coisa de cada vez. Dá a papinha, o banho e a bolinha pelas ações reais e confere
## que o botão seguinte, a lição, a estrela e a barra de abas só chegam quando o Tiro termina a animação; que dois cuidados
## seguidos tocam os dois; e que ninguém fica preso (outra aba, Filhotinho em diante). Não grava o save pessoal.

var failures := 0
var state: Node
var main: Control
var pet: Control
var pace: GDScript


func _initialize() -> void:
	_run.call_deferred()
	create_timer(120.0).timeout.connect(func() -> void:
		push_error("HOME PACE: tempo excedido")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("HOME PACE: " + message)


func frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func shown(node_name: String) -> bool:
	var control := main.find_child(node_name, true, false) as Control
	return control != null and control.is_visible_in_tree()


func tabs() -> bool:
	return shown("MapTab") and not bool(main.call("tabs_hidden"))


func holding() -> bool:
	return pace.call("holding")


func voice() -> String:
	return str((main.get("_hud").get("next_step").get("strip").get("_content") as Dictionary).get("text", ""))


func animator() -> Object:
	return pet.get("_animator")


## Espera ele terminar, conferindo a cada quadro que nada novo entrou; devolve os clipes que tocaram.
func enjoy(what: String, next: Array[Callable]) -> Array[String]:
	var clips: Array[String] = []
	var start := Time.get_ticks_msec()
	var star_early := false
	var early := false
	var praise := ""
	while holding() and Time.get_ticks_msec() - start < 20000:
		var clip := str(animator().get("_clip"))
		if clip not in clips: clips.append(clip)
		var left := float(animator().call("care_left"))
		if left > 0.0:
			early = early or next.any(func(piece: Callable) -> bool: return piece.call())
			var star := main.get("_hud").get("_star") as Control
			star_early = star_early or (left > 2.5 and star != null and star.visible)
			if praise == "" and Time.get_ticks_msec() - start > 1200: praise = voice()
		await process_frame
	check(not early, what + ": a próxima coisa apareceu com ele no meio")
	check(not star_early, what + ": a estrela saiu cedo")
	check(not holding(), what + ": ficou preso")
	check(praise in (root.get_node("Database").week_story.pace[{"comida": "feed", "banho": "bathe", "bolinha": "play"}[what]] as Array), "%s: a Laís comenta (%s)" % [what, praise])
	return clips


func _run() -> void:
	root.size = Vector2i(360, 780)
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	pace = load("res://scripts/ui/home_pace.gd")
	state = root.get_node("GameState")
	state.call("reset")
	state.call("finish_week_arrival")
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(8)
	pet = main.find_child("PetScreen", true, false)
	state.call("finish_home_tour")
	await create_timer(1.5).timeout
	check(not holding(), "abrir o jogo não segura nada")
	var next: Array[Callable] = [shown.bind("Care_sponge"), shown.bind("HudAvatar")]

	# Comida: o Banho e o rostinho só depois de comer tudo.
	check(state.call("feed", "puppy_mash"), "dá a papinha")
	check(holding() and state.progress.claimed_quests.has("lais_feed"), "o passo fecha na hora, a tela espera")
	next = [shown.bind("Care_sponge")]
	var clips := await enjoy("comida", next)
	check(clips.has("eat_enter") and clips.has("eat_loop") and clips.has("eat_exit"), "comeu até o fim: " + str(clips))
	await frames()
	check(shown("Care_sponge") and shown("HudAvatar"), "o Banho e o rostinho chegaram")

	# Banho e, no meio dele, a bolinha: os dois tocam até o fim; Mapa e Caderninho esperam.
	check(state.call("bathe"), "dá banho")
	next = [shown.bind("Care_ball"), tabs, shown.bind("ManualButton")]
	await create_timer(0.5).timeout
	check(state.call("play"), "joga a bolinha no meio do banho")
	clips = await enjoy("banho", next)
	check(clips.has("bath") and clips.has("play_ball"), "nada se perde: " + str(clips))
	await frames()
	check(shown("Care_ball") and tabs(), "a Bolinha e a barra com o Mapa chegaram")
	check(not shown("ManualButton"), "o Caderninho vem por último")
	await create_timer(2.0).timeout
	check(shown("ManualButton"), "o Caderninho chegou")

	# O que já estava à vista não some quando ele ganha outro cuidado, e ir para outra aba não prende ninguém.
	state.call("dev_set_need", "hygiene", 20.0)
	check(state.call("bathe"), "outro banho")
	await frames()
	check(holding() and shown("Care_ball") and tabs() and shown("ManualButton"), "o que já tinha chegado continua")
	main.call("show_screen", &"map")
	await create_timer(1.0).timeout
	check(not holding(), "noutra aba a próxima coisa não fica presa")

	# De Filhotinho em diante o jogo segue no ritmo de sempre.
	main.call("show_screen", &"pet")
	state.growth.phase = "puppy"
	check(int(state.growth.call("phase_index")) == 1, "agora é Filhotinho")
	state.call("dev_set_need", "hygiene", 20.0)
	check(state.call("bathe"), "banho do Filhotinho")
	check(not holding(), "Filhotinho não segura nada")
	print("HOME PACE: %d falhas" % failures)
	quit(1 if failures else 0)
