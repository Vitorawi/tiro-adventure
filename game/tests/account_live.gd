extends SceneTree
## As telas da conta tocadas de verdade contra um servidor de verdade (`-- --cloud=http://... --code=<arquivo com o código do e-mail>`).
## Quem roda e confere é servidor/test/conta.test.mjs.
var out := {}
var main: Control

func _initialize() -> void: _run.call_deferred()

func box() -> Control: return load("res://scripts/ui/account_box.gd").call("current")

func at(name: String) -> Node: return box().find_child(name, true, false) if box() != null else null

## Espera a tela chegar em `step` (ou fechar, com ""), até 8 segundos.
func until(step: String) -> bool:
	for i: int in 160:
		if (box() == null and step == "") or (box() != null and box().get("step") == step and not box().get("busy")):
			return true
		await create_timer(0.05).timeout
	return false

func press(name: String, values: Dictionary = {}) -> void:
	for field: String in values: at(field).set("text", values[field])
	(at(name) as BaseButton).pressed.emit()
	await create_timer(0.1).timeout

func phrase() -> String:
	for i: int in 160:
		if not box().get("busy"): break
		await create_timer(0.05).timeout
	return (at("AccountError") as Label).text

func start() -> void:
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	await create_timer(1.0).timeout
	load("res://scripts/ui/account_box.gd").call("open")

func _run() -> void:
	OS.set_environment("TIRO_TEST_TAG", "account_live")
	var args := {}
	for arg: String in OS.get_cmdline_user_args(): args[arg.get_slice("=", 0)] = arg.substr(arg.find("=") + 1)
	var state := root.get_node("GameState")
	var saver := root.get_node("SaveManager")
	var cloud := root.get_node("Cloud")
	for name: String in DirAccess.get_files_at("user://test_account_live/cloud/"):
		DirAccess.remove_absolute("user://test_account_live/cloud/" + name)
	# Sobra de uma rodada anterior: com os espaços cheios, o jogo da nuvem não teria onde entrar.
	for slot: int in range(1, 6):
		DirAccess.remove_absolute(saver.call("slot_path", slot))
	saver.call("delete_save")
	cloud.start(args["--cloud"], {"first_send": 9999, "save_every": 0})
	state.coins = 77
	state.call("mark_seen", ["intro"] as Array[String])
	saver.call("save_game")
	await start()
	await until("entrar")
	await press("GoCreate")
	await press("CreateAccount", {"Email": "lia@exemplo.test", "Password": "cenoura123"})
	out["created"] = await until("conta")
	await cloud.send()
	var game: String = state.game_id
	# Outro aparelho, com um jogo novo.
	main.queue_free()
	await create_timer(0.3).timeout
	cloud.stop()
	saver.call("delete_save")
	state.call("mark_seen", ["intro"] as Array[String])
	saver.call("save_game")
	cloud.card = {}
	DirAccess.remove_absolute("user://test_account_live/cloud/cloud.json")
	cloud.start(args["--cloud"], {"first_send": 9999, "save_every": 0})
	out["new_game"] = state.game_id != game
	await start()
	await until("entrar")
	await press("SignIn", {"Email": "lia@exemplo.test", "Password": "esqueci-tudo"})
	out["wrong"] = await phrase()
	await press("ForgotPassword")
	await press("SendCode")
	out["asked"] = await until("trocar")
	var code := ""
	for i: int in 100:
		if FileAccess.file_exists(args["--code"]):
			code = FileAccess.get_file_as_string(args["--code"]).strip_edges()
			if code.length() == 6: break
		await create_timer(0.05).timeout
	await press("ChangePassword", {"Code": "111111" if code != "111111" else "222222", "Password": "cachorro456"})
	out["bad_code"] = await phrase()
	await press("ChangePassword", {"Code": code})
	out["choose"] = await until("jogos")
	await press("Play_" + game.left(8))
	await create_timer(2.0).timeout
	out["brought"] = state.game_id == game and state.coins == 77
	out["restarted"] = is_instance_valid(current_scene) and box() == null
	load("res://scripts/ui/account_box.gd").call("open")
	await until("conta")
	await press("SignOut")
	out["left"] = await until("entrar")
	await press("SignIn", {"Email": "lia@exemplo.test", "Password": "cachorro456"})
	out["back"] = await until("conta")
	await press("GoDelete")
	await press("DeleteAccount", {"Password": "errada-123"})
	out["bad_delete"] = await phrase()
	await press("DeleteAccount", {"Password": "cachorro456"})
	out["deleted"] = await until("")
	out["still_here"] = state.coins == 77
	cloud.stop()
	print("RESULT " + JSON.stringify(out))
	quit()
