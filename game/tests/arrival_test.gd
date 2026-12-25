extends SceneTree
## A chegada do Tiro na caixinha (home E1b), com toques de verdade: toque, carinho, metade, pulo, fim; reabrir no
## meio; soltar a cena devolve a home. Uma volta com animação e outra com "Menos animação". Não grava o save pessoal.

var failures := 0
var state: Node
var main: Control
var mode := ""


func _initialize() -> void:
	_run.call_deferred()
	create_timer(150.0).timeout.connect(func() -> void:
		push_error("ARRIVAL: tempo excedido")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("ARRIVAL%s: %s" % [mode, message])


func wait(seconds: float = 0.1) -> void:
	await create_timer(seconds).timeout
	await process_frame


## Espera até a condição valer (no máximo `seconds`).
func until(condition: Callable, seconds: float = 6.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not condition.call() and Time.get_ticks_msec() < end:
		await process_frame
	return condition.call()


func finger(kind: String, point: Vector2) -> void:
	if kind == "move":
		var motion := InputEventMouseMotion.new()
		motion.position = point
		motion.global_position = point
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion, true)
	else:
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = kind == "press"
		button.button_mask = MOUSE_BUTTON_MASK_LEFT if kind == "press" else 0
		button.position = point
		button.global_position = point
		root.push_input(button, true)
	await process_frame


func tap(point: Vector2) -> void:
	await finger("press", point)
	await finger("release", point)


func intro() -> Control:
	var node: Variant = main.get("_intro")
	return node as Control if is_instance_valid(node) else null


func pet() -> Control:
	return main.find_child("PetScreen", true, false) as Control


func part(node_name: String) -> Control:
	return intro().find_child(node_name, true, false) as Control if intro() != null else null


func shown(node_name: String) -> bool:
	var control := part(node_name)
	return control != null and control.is_visible_in_tree()


func voice() -> String:
	var strip: Object = main.get("_hud").get("next_step")
	return str((strip.get("_voice") as Dictionary).get("text", ""))


func strip_visible() -> bool:
	var strip := main.get("_hud").get("next_step") as Control
	return strip.is_visible_in_tree() and strip.modulate.a > 0.9


## O dedo vai e vem na altura da cabeça até `done` valer; devolve falso se nunca valer.
func rub(done: Callable) -> bool:
	var centre := part("ArrivalHead").get_global_rect().get_center()
	await finger("press", centre)
	var way := 1.0
	for i in 40:
		if done.call():
			break
		await finger("move", centre + Vector2(44.0 * way, 0.0))
		way = -way
	await finger("release", centre)
	return done.call()


func open_main() -> void:
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await wait(0.6)


func close_main() -> void:
	main.queue_free()
	await wait(0.2)


func check_covered() -> void:
	var hud: Node = main.get("_hud")
	check(not (hud.get_node("TopCorner") as Control).visible, "engrenagem e rostinho à vista")
	check(bool(main.call("tabs_hidden")), "abas à vista")
	check(not (pet().get("_care") as Control).visible, "cuidados à vista")
	check(not (pet().get("_side") as Control).visible, "botões da direita à vista")
	check(is_zero_approx((pet().get("feeder") as Control).modulate.a), "comedouro à vista")
	check(bool(main.call("story_card_pending")) and bool(main.call("notice_blocked")), "cartões e avisos não esperam a chegada")


func check_home() -> void:
	var hud: Node = main.get("_hud")
	check((hud.get_node("TopCorner") as Control).visible, "canto de cima não voltou")
	# A chegada soltou a barra; com a caixinha aberta ela ainda espera o Mapa (`first_day`).
	var blockers: Array = (main.get("_tab_blockers") as Dictionary).keys()
	check(blockers == (["first_day"] if state.progress.seen.has("intro") else []), "a barra de abas: %s" % str(blockers))
	check((pet().get("_care") as Control).visible, "cuidados não voltaram")
	check((pet().get("_side") as Control).visible, "botões da direita não voltaram")
	var dog := pet().get("_dog_sprite") as Control
	check(is_equal_approx(dog.modulate.a, 1.0) and dog.scale.is_equal_approx(Vector2.ONE), "Tiro não voltou inteiro")
	check(is_equal_approx((pet().get("feeder") as Control).modulate.a, 1.0), "comedouro não voltou")
	check(pet().get("arrival") == null, "a PetScreen ainda acha que há chegada")
	check(main.find_child("ArrivalBoxArt", true, false) == null, "a caixa ficou no quarto")


func dog_alpha() -> float:
	return (pet().get("_dog_sprite") as Control).modulate.a


func play_through() -> void:
	state.call("reset")
	await open_main()
	check(intro() != null, "jogo novo não abriu a chegada")
	if intro() == null:
		return
	await wait(0.4)
	check_covered()
	check(shown("ArrivalBox") and not shown("ArrivalHead") and not shown("ArrivalTiro"), "alvos da caixa fechada")
	check(voice().contains("caixinha") and strip_visible(), "a Laís não pede o toque na faixa: " + voice())
	check(is_zero_approx(dog_alpha()), "o Tiro de verdade aparece antes da hora")
	check((part("ArrivalHand") as Control).get("kind") == "tap", "sem mãozinha de toque")
	# Toque fora da caixa (topo e rodapé): nada acontece por baixo.
	await tap(Vector2(20, 300))
	await tap(Vector2(180, root.size.y - 20))
	check(int(intro().get("state")) == 0 and main.get("_current_screen") == &"pet", "toque fora da caixa mexeu em algo")
	await tap(part("ArrivalBox").get_global_rect().get_center())
	check(int(state.get("week").tutorial.get("arrival_step", 0)) == 1, "o toque não gravou o carinho")
	check(await until(func() -> bool: return int(intro().get("state")) == 2), "a caixa não abriu")
	check(voice().contains("carinho") and shown("ArrivalHead") and not shown("ArrivalBox"), "fala e alvo do carinho")
	check(part("ArrivalHead").size.x >= 88.0, "cabeça estreita")
	check(await rub(func() -> bool: return bool(intro().get("_half"))), "o carinho não chegou à metade")
	await wait(0.2)
	check(voice().contains("Ele gostou") and int(intro().get("state")) == 2, "fala da metade: " + voice())
	check(await rub(func() -> bool: return int(intro().get("state")) == 3), "o carinho não fez ele sair")
	check(int(state.get("week").tutorial.get("arrival_step", 0)) == 2, "a saída não foi gravada")
	check(await until(func() -> bool: return shown("ArrivalTiro")), "ele não pulou para fora")
	await wait(0.2)
	var box := main.find_child("ArrivalBoxArt", true, false)
	var dog := pet().get("_dog_sprite") as Control
	check(box != null and box.get_parent() == dog.get_parent() and box.get_index() < dog.get_index(), "a caixa vazia cobre o Tiro")
	check(voice().contains("Esse é o Tiro") and is_equal_approx(dog_alpha(), 1.0), "fala do fim e Tiro de verdade")
	check(await until(func() -> bool: return intro() == null), "a chegada não terminou")
	await wait(0.4)
	check(state.get("progress").seen.has("intro") and state.get("progress").stat("arrival_box") == 1, "chegada não contada")
	check(state.get("progress").stat("home_tour") == 1, "o passeio pela casa não concluiu sozinho")
	check(state.get("week").tutorial.get("arrival", {}).get("done", false), "lição da chegada não marcada")
	check_home()
	await close_main()


func reopen(step: int) -> void:
	state.call("reset")
	state.get("week").tutorial["arrival_step"] = step
	await open_main()
	await wait(0.4)
	check(intro() != null, "não reabriu no passo %d" % step)
	if intro() == null:
		return
	check_covered()
	check(strip_visible(), "faixa escondida no passo %d" % step)
	if step == 1:
		check(int(intro().get("state")) == 2 and shown("ArrivalHead") and not shown("ArrivalBox"), "reabrir no carinho")
		check(voice().contains("carinho") and not (part("BoxLid") as Control).visible, "reabrir com a caixa aberta")
		check(is_zero_approx(dog_alpha()), "o Tiro aparece no carinho")
	else:
		check(shown("ArrivalTiro") and is_equal_approx(dog_alpha(), 1.0), "reabrir com ele fora")
		check(voice().contains("Esse é o Tiro"), "fala ao reabrir fora")
		check(await until(func() -> bool: return intro() == null), "reaberta fora, não terminou")
		await wait(0.4)
		check_home()
	await close_main()


func release_midway() -> void:
	state.call("reset")
	await open_main()
	await wait(0.4)
	await tap(part("ArrivalBox").get_global_rect().get_center())
	await wait(0.2)
	intro().queue_free()
	await wait(0.4)
	check_home()
	check(voice() == "", "a voz da chegada ficou na faixa")
	await close_main()


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	root.get_node("Events").week_tutorial_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	saver.set("_save_path", str(load("res://scripts/util/build_info.gd").call("data_dir")) + "arrival_test_descartavel.json")
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(360, 780)
	state = root.get_node("GameState")
	var motion: Script = load("res://scripts/ui/motion.gd")
	for reduced: bool in [false, true]:
		mode = " (menos animação)" if reduced else ""
		motion.set("reduced", reduced)
		await play_through()
		await reopen(1)
		await reopen(2)
		await release_midway()
	print("ARRIVAL TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
