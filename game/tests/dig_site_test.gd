extends SceneTree
## O montinho do faro no mapa (`DigSite`): o achado é da pessoa já no toque, a dança só mostra; o balão vem uma vez,
## no fim, e nada se perde ao sair da sala no meio, com o Tiro dormindo ou com "Menos animação".
var failures := 0
var state: Node
var main: Node
var farm: Control
var shown: Array[Dictionary] = []


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Montinho: " + message)


func _pass_time(seconds: float) -> void:
	await create_timer(seconds).timeout


## Espera até `ready` valer (ou o limite acabar) e devolve quanto demorou.
func _until(ready: Callable, limit: float) -> float:
	var waited := 0.0
	while not bool(ready.call()) and waited < limit:
		await create_timer(0.1).timeout
		waited += 0.1
	return waited


func _new_site() -> Node2D:
	state.get("finds").worlds.farm.pending = 1
	farm.call("_refresh_find")
	return farm.get("_dig_spot")


func _dug() -> int:
	return int(state.get("progress").stat("find"))


func _run() -> void:
	root.size = Vector2i(360, 780)
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.call("reset")
	for id: String in ["welcome", "lais_bed", "bloblo_meet", "bloblo_more_crops"]:
		state.get("progress").claimed_quests[id] = true
	state.get("progress").seen["intro"] = true
	state.get("progress").seen["npc_intro:bloblo"] = true
	root.get_node("Events").find_discovered.connect(func(result: Dictionary) -> void: shown.append(result))
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await _pass_time(0.3)
	main.call("show_screen", &"map")
	main.call("_on_world_requested", "farm", "")
	await _pass_time(2.0)
	farm = main.get_node("%WorldsScreen").get("_views")["farm"]

	# À vista e do tamanho de um dedo.
	var site := _new_site()
	check(site != null, "o montinho aparece no Sítio")
	var zoom := float(farm.get("_zoom"))
	check(bool(site.call("touched", site.position + Vector2(0, -20), zoom)), "tocar nele vale")
	check(site.get("WIDTH") * site.scale.x * zoom >= 60.0, "tem pelo menos 60 px na tela")

	# Toque: o achado entra na hora e o balão só vem depois da dança, uma vez.
	farm.call("_dig_find")
	check(_dug() == 1, "o achado é da pessoa já no toque")
	check(shown.is_empty() and bool(state.get("find_waiting")), "o balão espera a dança")
	check(farm.get("_dig_spot") == null, "tocar de novo não cava outra vez")
	var took := await _until(func() -> bool: return not shown.is_empty(), 9.0)
	check(shown.size() == 1, "o balão veio uma vez (%d)" % shown.size())
	check(took <= 7.5, "a dança não demora (%.1f s)" % took)
	check(not bool(state.get("find_waiting")), "ninguém mais espera")
	var bubble := main.find_child("FindBubble", true, false) as Control
	check(bubble != null, "o balão está na tela")
	if bubble != null:
		await _pass_time(0.5)
		var card: Rect2 = (bubble.find_child("FindCard", true, false) as Control).get_global_rect()
		check(card.position.x >= 0.0 and card.end.x <= 360.0 and card.end.y <= 690.0, "o balão cabe na tela %s" % card)
	await _pass_time(2.8)
	check(not is_instance_valid(site), "o buraco se fecha sozinho")

	# Saiu do mapa no meio: nada se perde e o achado é mostrado do mesmo jeito.
	shown.clear()
	_new_site()
	farm.call("_dig_find")
	await _pass_time(0.2)
	main.call("show_screen", &"tiro")
	await _until(func() -> bool: return not bool(state.get("find_waiting")), 2.0)
	check(_dug() == 2 and not bool(state.get("find_waiting")), "sair do mapa termina a dança")
	main.call("show_screen", &"map")
	await _pass_time(0.6)

	# Dormindo ele não vem: a terra se abre sozinha.
	shown.clear()
	state.get("dog").sleeping = true
	_new_site()
	farm.call("_dig_find")
	await _until(func() -> bool: return not bool(state.get("find_waiting")), 6.0)
	check(_dug() == 3 and shown.size() <= 1 and not bool(state.get("find_waiting")), "com ele dormindo também sai")
	state.get("dog").sleeping = false

	# Menos animação: tudo na hora.
	var motion: GDScript = load("res://scripts/ui/motion.gd")
	motion.set("reduced", true)
	_new_site()
	farm.call("_dig_find")
	await _pass_time(0.2)
	check(_dug() == 4 and not bool(state.get("find_waiting")), "com Menos animação é na hora")
	motion.set("reduced", false)

	print("PASS" if failures == 0 else "FALHAS: %d" % failures)
	quit(1 if failures > 0 else 0)
