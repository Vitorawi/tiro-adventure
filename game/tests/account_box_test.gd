extends SceneTree
## Telas da conta com um servidor de mentira: cada caminho, o que aparece quando dá errado, e tudo inteiro na tela, com e sem teclado.
## Fotos: `-- --shots=<pasta>` (sem --headless, com --resolution).
const KEYBOARD := 300.0
var failures := 0
var main: Control
var state: Node
var fake: Node
var box_class: Script
var field_class: Script
var folder := ""

func _initialize() -> void: _run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("ACCOUNT: " + message)

func wait(seconds: float) -> void: await create_timer(seconds).timeout

func box() -> Control: return box_class.call("current")

func at(name: String) -> Control: return box().find_child(name, true, false) as Control if box() != null else null

func write(values: Dictionary) -> void:
	for name: String in values: at(name).set("text", values[name])

func tap(name: String) -> void:
	var target := at(name)
	check(target != null, "existe " + name)
	if target == null: return
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = target.get_global_rect().get_center()
		root.push_input(event, true)
	await wait(0.35)

func error() -> String: return (at("AccountError") as Label).text

func _run() -> void:
	OS.set_environment("TIRO_TEST_TAG", "account")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): folder = arg.trim_prefix("--shots=")
	if folder == "": root.size = Vector2i(360, 780)
	var saver := root.get_node("SaveManager")
	saver.set("_save_path", saver.call("slot_path", 1))
	state = root.get_node("GameState")
	box_class = load("res://scripts/ui/account_box.gd")
	field_class = load("res://scripts/ui/account_field.gd")
	fake = (load("res://tests/helpers/fake_cloud.gd") as Script).new()
	root.add_child(fake)
	box_class.set("stand_in", fake)
	state.call("reset")
	state.call("mark_seen", ["intro"] as Array[String])
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await wait(1.2)
	check(load("res://scripts/ui/settings_panel.gd").call("panel").find_child("OpenAccount", true, false) == null, "desligada, as configurações não falam em conta")
	box_class.call("open")
	await wait(0.5)
	await _sign_in()
	await _password()
	await _account()
	await _create()
	await _conflict()
	box_class.set("stand_in", null)
	if folder == "": print("PASS account_box_test" if failures == 0 else "FAIL account_box_test (%d)" % failures)
	fake.queue_free()
	main.queue_free()
	await process_frame
	quit(1 if failures > 0 else 0)

## Confere a tela como ela está e, pedindo foto, grava.
func look(name: String) -> void:
	await wait(0.35)
	var screen: Vector2 = main.get_viewport_rect().size
	var key: float = maxf(0.0, field_class.get("fake_keyboard"))
	var panel: Rect2 = box().get("frame").get_global_rect()
	check(panel.position.y >= 0.0 and panel.end.y <= screen.y - key + 1.0, "%s: a caixa cabe na tela (%s de %s)" % [name, panel, screen.y - key])
	var scroll := at("AccountScroll") as ScrollContainer
	check(scroll.get_v_scroll_bar().max_value <= scroll.size.y + 1.0 or name.begins_with("seus"), "%s: cabe sem rolar (%d de %d)" % [name, scroll.get_v_scroll_bar().max_value, scroll.size.y])
	for node: Node in box().find_children("*", "", true, false):
		if node is Label and (node as Label).text != "":
			check((node as Label).get_theme_font_size("font_size") >= 14, "%s: letra pequena em '%s'" % [name, (node as Label).text])
		if node is Button and (node as Button).is_visible_in_tree():
			check((node as Button).size.y >= 44.0, "%s: botão %s baixo" % [name, node.name])
			check(panel.grow(1.0).encloses((node as Button).get_global_rect()) or node.name in ["CloseButton", "AccountBack"] or name.begins_with("seus"), "%s: %s dentro da caixa" % [name, node.name])
	if folder != "":
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(folder)
		root.get_texture().get_image().save_png("%s/%s.png" % [folder, name])

func keyboard(on: bool) -> void:
	field_class.set("fake_keyboard", KEYBOARD if on else -1.0)
	await wait(0.3)

func _sign_in() -> void:
	check(at("SignIn") != null, "sem conta, abre em Entrar")
	await look("entrar")
	await tap("SignIn")
	check(error() == "Confira o e-mail.", "e-mail vazio: diz o que fazer")
	write({"Email": "lia@exemplo.com", "Password": "errada"})
	(at("Password").get("_edit") as LineEdit).grab_focus()
	await keyboard(true)
	await look("entrar_teclado")
	(at("Password").get("_edit") as LineEdit).text_submitted.emit("errada")
	await wait(0.3)
	check(error() == "E-mail ou senha não conferem.", "senha errada: a frase do servidor (%s)" % error())
	check((at("SignIn") as Button).text == "Entrar", "o botão volta a dizer Entrar")
	await look("entrar_erro")
	main.get_viewport().gui_release_focus()
	await keyboard(false)
	await tap("Eye")
	check(not (at("Password").get("_edit") as LineEdit).secret, "o olhinho mostra a senha")
	fake.set("online", false)
	await tap("SignIn")
	check(error() == "Sem internet agora.", "sem internet: avisa e não perde nada")
	check(at("Password").get("text") == "errada", "o que foi escrito continua ali")
	fake.set("online", true)

func _password() -> void:
	await tap("ForgotPassword")
	check(at("Email").get("text") == "lia@exemplo.com", "o e-mail já vem escrito")
	await look("esqueci")
	await tap("AccountBack")
	check(at("SignIn") != null, "a seta volta para Entrar")
	await tap("ForgotPassword")
	await tap("SendCode")
	check(at("Code") != null, "pede o código")
	write({"Code": "12"})
	await tap("ChangePassword")
	check(error() == "O código tem 6 números.", "código curto")
	write({"Code": "999999", "Password": "novasenha1"})
	(at("Code").get("_edit") as LineEdit).grab_focus()
	await keyboard(true)
	await look("codigo_teclado")
	main.get_viewport().gui_release_focus()
	await keyboard(false)
	await look("codigo")
	await tap("ChangePassword")
	check(error() == "Código errado ou vencido.", "código errado")
	await tap("SendAgain")
	check(error() == "Mandamos outro código.", "manda outro")
	var now := Time.get_unix_time_from_system() * 1000.0
	fake.set("rows", [{"uid": state.get("game_id"), "rev": 3, "visto_em": now, "resumo": {}},
		{"uid": "b".repeat(32), "rev": 9, "visto_em": now - 86400000.0, "resumo": {"capitulo": 7, "fase": "puppy", "moedas": 214}}])
	write({"Code": "123456"})
	await tap("ChangePassword")
	check(box().get("step") == "jogos", "a senha nova já entra, e com outro jogo na conta pergunta qual continua")
	check(at("Play_bbbbbbbb") != null, "mostra o jogo da nuvem")
	await look("qual_jogo")
	await tap("Play_bbbbbbbb")
	check(error() == "Atualize o jogo para abrir este progresso", "se o jogo não abre, diz por quê")
	await tap("KeepHere")
	check(box() == null, "continuar o deste celular fecha")

func _account() -> void:
	box_class.call("open")
	await wait(0.6)
	check(box().get("step") == "conta", "com conta, abre Minha conta")
	await look("minha_conta")
	await tap("GoDelete")
	await look("apagar")
	write({"Password": "errada"})
	await tap("DeleteAccount")
	check(error() == "A senha não confere.", "apagar pede a senha certa")
	await tap("AccountBack")
	await tap("SignOut")
	check(at("SignIn") != null and not fake.get("signed"), "sair volta para Entrar")

func _create() -> void:
	await tap("GoCreate")
	write({"Email": "tem@conta.com", "Password": "curta"})
	await tap("CreateAccount")
	check(error() == "A senha precisa de 8 letras ou mais.", "senha curta")
	write({"Password": "cenoura123"})
	await look("criar")
	await tap("CreateAccount")
	check(error() == "Este e-mail já tem conta. Toque em Entrar.", "e-mail repetido")
	write({"Email": "bia@exemplo.com"})
	fake.set("rows", [])
	await tap("CreateAccount")
	await wait(0.4)
	check(box().get("step") == "conta" and fake.get("signed"), "criou e mostra a conta")
	await look("conta_nova")
	await tap("CloseButton")
	check(box() == null, "o X fecha")

func _conflict() -> void:
	fake.set("conflict", {"rev": 12, "salvo_em": Time.get_unix_time_from_system() * 1000.0 - 3600000.0, "resumo": {"capitulo": 9, "fase": "puppy", "moedas": 388}})
	box_class.call("open", "escolher")
	await wait(0.5)
	await look("dois_celulares")
	await tap("KeepHere")
	check("keep" in fake.get("calls") and box() == null, "fica o jogo deste celular")
	box_class.call("open")
	await wait(0.4)
	main.call("close_panels")
	check(box() == null, "trocar de aba fecha a caixa")
