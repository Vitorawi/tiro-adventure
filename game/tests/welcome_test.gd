extends SceneTree
## Presente do dia, nível com presente e a volta ao jogo sem a janela "bem-vindo de volta", sem gravar o save pessoal.
## O caminho inteiro (fechar, passar o dia e abrir) está em `home_return_test`.

var failures: int = 0
var state: Node


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Welcome: " + message)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.call("reset")
	var progress: RefCounted = state.get("progress")
	# Antes de lais_bed não há presente nem cartão.
	check(state.call("daily_gift_error") != "", "Sem presente antes de lais_bed")
	var card_script: Script = load("res://scenes/ui/welcome_back/welcome_back.gd")
	check(not card_script.call("has_content"), "Cartão não abre antes de lais_bed")
	state.call("dev_complete_quest", "lais_bed")
	check(state.call("daily_gift_error") == "", "Presente liberado depois de lais_bed")
	# Presente do dia: uma vez por dia; o ciclo anda só em dia jogado.
	var cycle: Array = root.get_node("Database").get("progression").daily_gift
	var first: Dictionary = state.call("daily_gift_rewards")
	check(first == cycle[0], "Primeiro dia = primeira entrada do ciclo")
	var food_before: int = state.get("inventory").count("dog_food")
	check(state.call("claim_daily_gift") == "", "Recebe o presente")
	check(state.get("inventory").count("dog_food") == food_before + 3, "Presente entra na mochila")
	check(state.call("claim_daily_gift") == "Já pegou hoje", "Só uma vez por dia")
	check(int(progress.daily_gift.count) == 1, "Contador avançou uma vez")
	var saved: Dictionary = state.call("to_dict")
	state.call("from_dict", saved)
	check(state.call("daily_gift_error") == "Já pegou hoje", "Save preserva o presente recebido")
	progress = state.get("progress")
	progress.daily_gift.period = "2000-01-01"
	var coins: int = state.get("coins")
	check(state.call("claim_daily_gift") == "" and state.get("coins") == coins + 15, "Dia seguinte: segunda entrada (15 moedas)")
	# Faltar dias não zera nem pula: o ciclo continua de onde parou.
	progress.daily_gift.period = "1999-01-01"
	check(state.call("daily_gift_rewards") == cycle[2], "Ciclo continua depois de faltar dias")
	for i in cycle.size():
		progress.daily_gift.period = ""
		state.call("claim_daily_gift")
	check(int(progress.daily_gift.count) == 2 + cycle.size(), "Ciclo dá a volta sem zerar")
	# Lista do que ficou pronto: canteiro pronto aparece.
	progress.owned["farm"] = true
	state.call("plant", 0, "carrot")
	state.get("plots")[0]["ready_at"] = float(state.call("now")) - 1.0
	var lines: Array = state.call("welcome_ready_lines")
	check(lines.any(func(line: Dictionary) -> bool: return line.kind == "ready" and line.world == "farm" and int(line.count) == 1 and line.icon == "carrot"), "Canteiro pronto vira linha do mundo com ícone e número")
	check(card_script.call("has_content") == true, "Cartão abre com algo pronto")
	# XP interno não paga presentes e o nível permanece congelado, inclusive ao recarregar.
	var events: Node = root.get_node("Events")
	var got: Array = []
	events.connect("level_up", func(level: int, rewards: Dictionary) -> void: got.append([level, rewards]))
	state.set("xp", 0)
	state.set("level", 1)
	coins = state.get("coins")
	state.call("_add_player_xp", 1300)
	check(state.get("level") == 1 and got.is_empty(), "XP não sobe nível nem emite level_up")
	check(state.get("coins") == coins, "XP não paga moedas")
	var persisted: Dictionary = state.call("to_dict")
	state.call("from_dict", persisted)
	check(state.get("level") == 1 and state.get("xp") == 1300, "Save mantém contador interno e nível congelado")
	# Tela: voltar depois de um tempo não abre janela; o presente espera na faixa do alto e um Pegar entrega.
	state.call("reset")
	state.call("dev_complete_quest", "lais_bed")
	# Algo pronto enquanto estava fora: um canteiro e uma sopa no fogão.
	state.get("progress").owned["farm"] = true
	state.get("progress").owned["stove"] = true
	state.call("plant", 0, "carrot")
	state.get("plots")[0]["ready_at"] = float(state.call("now")) - 1.0
	state.call("station", "stove").call("enqueue", "vegetable_soup", 1.0, float(state.call("now")) - 10.0)
	state.get("progress").seen["intro"] = true
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var welcome: Node = main.get("_welcome")
	main.call("_maybe_welcome", 60.0)
	check(state.call("daily_gift_error") == "", "Um minuto fora não oferece nada")
	food_before = state.get("inventory").count("dog_food")
	main.call("_maybe_welcome", 3600.0)
	main.call("_maybe_welcome", 3600.0)
	await create_timer(0.5).timeout
	check(not welcome.visible and (main.get("_modal_queue") as Array).is_empty(), "Voltar não abre janela, mesmo com coisa pronta")
	check(state.call("daily_gift_error") == "Já pegou hoje" and state.get("prizes").list.size() == 1, "O presente espera na fila, uma vez")
	var claim: Button = null
	for i in 60:
		claim = main.find_child("StepClaim", true, false) as Button
		if claim != null and claim.is_visible_in_tree():
			break
		await create_timer(0.05).timeout
	check(claim != null and claim.is_visible_in_tree(), "A faixa mostra o Pegar")
	_shot("welcome_back")
	if claim != null:
		claim.pressed.emit()
	for i in 60:
		if state.get("prizes").list.is_empty():
			break
		await create_timer(0.05).timeout
	check(state.get("prizes").list.is_empty() and state.get("inventory").count("dog_food") == food_before + 3, "Pegar entrega uma vez")
	print("WELCOME TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)


func _shot(name: String) -> void:
	if not "--screenshots" in OS.get_cmdline_user_args():
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../build/screenshots"))
	root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../build/screenshots/%s.png" % name))
