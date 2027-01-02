extends SceneTree
## Peso da nuvem no jogo, com um save rico (não é teste): tempo por passo, por batida e por pacote, e tamanhos.
func _initialize() -> void: _run.call_deferred()

func ms(c: Callable, n: int) -> float:
	var t := Time.get_ticks_usec()
	for i in n: c.call()
	return float(Time.get_ticks_usec() - t) / 1000.0 / n

func _run() -> void:
	OS.set_environment("TIRO_TEST_TAG", "cloud_weight")
	var state := root.get_node("GameState")
	var saver := root.get_node("SaveManager")
	var cloud := root.get_node("Cloud")
	saver.set("_save_path", "user://test_cloud_weight.json")
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	for i in 10: await process_frame
	state.call("reset")
	state.call("dev_start_praca")
	state.call("dev_give_ingredients", 9)
	state.coins = 500
	for i in 10: await process_frame
	var sell := func() -> void:
		state.inventory.add("carrot", 1)
		state.call("sell", "carrot", 1)
	var off := ms(sell, 200)
	cloud.start("http://127.0.0.1:9", {"first_send": 9999, "keep_every": 9999})
	var on := ms(sell, 200)
	saver.call("save_game")
	var text: String = saver.last_text
	cloud._watch_screen()
	var letter: Dictionary = cloud._letter().duplicate(true)
	letter.passos = letter.passos.slice(0, 120)
	letter["save"] = {"rev_base": 0}
	var out := {
		"acao_sem_nuvem_ms": off, "acao_com_nuvem_ms": on,
		"fechar_passo_ms": ms(func() -> void: cloud.recorder.close(), 500),
		"batida_de_1s_ms": ms(func() -> void: cloud._beat(), 300),
		"guardar_no_disco_ms": ms(func() -> void: cloud._keep(), 20),
		"save_do_jogo_ms": ms(func() -> void: saver.call("save_game"), 20),
		"compactar_120_passos_e_save_ms": ms(func() -> void: cloud.pack(letter, text), 20),
		"compactar_120_passos_ms": ms(func() -> void: cloud.pack(letter, ""), 20),
		"save_kb": text.length() / 1024.0,
		"pacote_com_save_kb": cloud.pack(letter, text).size() / 1024.0, "pacote_kb": cloud.pack(letter, "").size() / 1024.0,
		"tela": cloud._screen,
	}
	cloud.stop()
	print("PESO " + JSON.stringify(out, "  "))
	quit()
