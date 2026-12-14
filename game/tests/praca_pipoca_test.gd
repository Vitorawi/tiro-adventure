extends SceneTree
## Praça e mata, etapa 04 (correção): o caso do Vitor. A missão da Nina "Amiga da Pipoca" só aparece quando funciona
## (depois de "Mais uma volta"), e o toque real na Pipoca na Praça conhece a Pipoca; o Tiro fica tímido ali e o
## carinho no Tiro (toque) cumpre "Fazer carinho no Tiro". Também confere as outras missões `shared_with` do 12–17.
## --headless --path game -s res://tests/praca_pipoca_test.gd

const T0 := 1791957600.0

var state: Node
var main: Node
var failures := 0


func _initialize() -> void:
	root.size = Vector2i(360, 780)
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Pipoca: " + message)


func _progress() -> RefCounted:
	return state.get("progress")


func _stat(key: String) -> int:
	return int(_progress().call("stat", key))


func _advance(seconds: float) -> void:
	state.set("test_time", float(state.get("test_time")) + seconds)


func _rest() -> void:
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").updated_at = float(state.get("test_time"))


func _round(route: String) -> void:
	_rest()
	var plan: Dictionary = state.call("start_leash_walk", route)
	check(not plan.has("error"), "começa " + route + ": " + str(plan.get("error", "")))
	if plan.has("error"):
		return
	_advance(55.0)
	var report: Dictionary = (load("res://scripts/state/leash_rules.gd") as GDScript).call("report_for", plan, root.get_node("Database").get("leash"), "none", 55.0)
	state.call("leash_walk_finish", str(plan.id), report)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	state.set("test_time", T0)
	state.set("unlimited_storage", false)
	_gating()
	await _vitor_case()
	print("PRACA PIPOCA TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


## Toda missão de linha `shared_with` dos capítulos 12–17 com um passo de linha antes do dela só abre depois do passo
## principal anterior: não pode aparecer antes de a Praça/Pipoca/Guia estarem funcionando.
func _gating() -> void:
	var quests: Dictionary = root.get_node("Database").get("quests")
	for id: String in ["nina_pipoca", "nina_trick", "nina_routes", "guide_wood", "guide_pebbles", "nina_roll"]:
		check((quests[id].get("requirements", {}) as Dictionary).has("quests"), "missão de linha %s espera o passo principal" % id)
	# Praça: o goal de carinho aponta o amigo e o Ir leva até ele.
	var calm: Dictionary = {}
	for goal: Dictionary in quests.nina_pipoca.goals:
		if str(goal.key) == "calm":
			calm = goal
	check(str(calm.get("friend", "")) == "pipoca", "objetivo do carinho guarda o amigo")
	var target: Dictionary = (load("res://scripts/ui/places.gd") as GDScript).call("goal_target", calm)
	check(str(target.get("place", "")) == "friend:pipoca", "o Ir do carinho leva à Pipoca: " + str(target))


func _vitor_case() -> void:
	state.call("dev_start_teething")
	check(state.call("grow") == "", "cresce")
	check(state.call("claim_quest", "growth_3_teething") == "", "prêmio do crescimento")
	check(state.call("deliver_growth", "first_leash") == "" and _progress().claimed_quests.has("park_leash"), "coleira e passo 1 (sozinho)")
	# Antes de conhecer a Nina e passear, a missão da Pipoca NÃO pode estar ativa na linha dela.
	check(not (_progress().call("active_steps") as Dictionary).values().has("nina_pipoca"), "antes da Nina a Pipoca não é passo ativo")
	check(state.call("finish_leash_training") == "", "a ida a pé até a Praça (treino)")
	state.call("talk_to", "nina")
	check(_progress().claimed_quests.has("nina_meet") and _progress().call("current_main_quest") == "park_first_walk", "conhece a Nina; o passo agora é o primeiro passeio")
	check(not (_progress().call("active_steps") as Dictionary).values().has("nina_pipoca"), "antes do passeio a Pipoca ainda não é passo ativo")
	_round("park_loop")
	check(_progress().claimed_quests.has("park_first_walk") and _progress().claimed_quests.has("nina_walk"), "primeiro passeio entregue sozinho; fecha o capítulo 12")
	check(_progress().call("current_main_quest") == "park_pipoca", "capítulo 13 começa pela Pipoca: " + str(_progress().call("current_main_quest")))
	check(int(_progress().call("stat", "leash_walk")) == 1, "entre a Nina e a Pipoca houve um só passeio junto")
	check(str(_progress().call("current_line_quest", "nina")) == "nina_pipoca", "agora a missão da Pipoca aparece")
	check(state.call("friend_unlocked", "pipoca"), "Pipoca liberada")
	check(state.call("calm_friend_pending") == "", "sem carinho pendente antes de conhecer")

	# --- Toque real na Pipoca, na Praça ---
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _wait(0.8)
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer:
			layer.hide()
	main.call("_on_world_requested", "park", "friend:pipoca")
	await _wait(1.5)
	var room := _park_room()
	check(room != null, "sala da Praça aberta")
	if room == null:
		return
	var pipoca: Node2D = null
	for npc: Node2D in room.get("_npcs"):
		if str(npc.get("friend_id")) == "pipoca":
			pipoca = npc
	check(pipoca != null and pipoca.visible, "Pipoca na Praça")
	if pipoca == null:
		return
	var dog: Node2D = room.get("_dog")
	# O Ir já leva à Pipoca e abre o encontro (bandeja): conhece e o Tiro treme. Tocar nela de novo também funciona.
	room.call("_handle_tap", pipoca.position - Vector2(0, 10))
	await _wait(0.4)
	check(_stat("friend_met:pipoca") == 1, "tocar na Pipoca a conhece")
	var tray_script: GDScript = load("res://scripts/ui/action_tray.gd")
	check(tray_script.get("current") == null or not is_instance_valid(tray_script.get("current")), "no 1º encontro a bandeja NÃO abre (o Tiro tímido e a mão ficam à vista)")
	check(state.call("calm_friend_pending") == "pipoca", "carinho pendente depois do encontro")
	check(bool(dog.call("is_shy")), "o Tiro fica tímido e tremendo")
	check(dog.has_node("ShyMark"), "balão \"!\" sobre o Tiro")
	room.call("open_friend_tray", "pipoca")
	await _wait(0.2)
	check(tray_script.get("current") == null or not is_instance_valid(tray_script.get("current")), "com o carinho pendente a bandeja também espera")
	check(root.get_node("Database").get("week_tutorials").any(func(l: Dictionary) -> bool: return l.id == "pipoca_calm" and l.done == "calm"), "lição do carinho (pipoca_calm) termina com calm")
	check(_stat("calm") == 0, "ainda não acalmou")
	# Carinho: toque no Tiro.
	room.call("close_tray")
	room.call("_handle_tap", dog.position - Vector2(0, 14))
	await _wait(0.3)
	check(_stat("calm") == 1, "carinho no Tiro conta calm: %d" % _stat("calm"))
	check(not bool(dog.call("is_shy")) and state.call("calm_friend_pending") == "", "o Tiro relaxa")
	check(_progress().claimed_quests.has("nina_pipoca"), "missão entregue sozinha")
	check(_progress().call("current_main_quest") == "park_duo", "segue para brincar junto")


func _park_room() -> Node:
	for node: Node in root.find_children("*", "Node2D", true, false):
		pass
	for node: Node in root.find_children("*", "Control", true, false):
		if node.get_script() != null and str(node.get("world_id")) == "park" and node.get("_npcs") != null:
			return node
	return null
