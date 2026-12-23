extends SceneTree
## Aviso de versão nova: compara o version.json do site com a versão que está rodando, e o botão
## espera o fim dos minijogos de tela cheia. O fluxo no navegador fica em tools/update_test.py.

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, text: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", text)


func _run() -> void:
	await process_frame
	var updater := root.get_node("PwaUpdater")
	var running := {"version": "aaa111", "date": "23/12 10:00", "channel": "prod"}
	var same := JSON.stringify(running)
	check(not updater.is_new_version(same, running), "mesma versão não avisa")
	check(updater.is_new_version('{"version":"bbb222","date":"23/12 15:00"}', running), "outro commit avisa")
	check(updater.is_new_version('{"version":"aaa111","date":"23/12 15:00"}', running), "mesmo commit republicado avisa")
	for odd: String in ["", "<html>404</html>", "[]", "{}", "null"]:
		check(not updater.is_new_version(odd, running), "resposta estranha não avisa: " + odd)
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var banner: Button = main.get_node("%UpdateBanner")
	check(not banner.visible, "sem versão nova, sem botão")
	main.set_hud_hidden("teste", true)
	updater._on_update_available()
	check(not banner.visible, "no minijogo o botão espera")
	main.set_hud_hidden("teste", false)
	check(banner.visible, "fora do minijogo o botão aparece")
	updater.update_ready = false
	main.queue_free()
	await process_frame
	print("PWA_UPDATER_TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures else 0)
