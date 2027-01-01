extends SceneTree
## Tela da pesca com toque de verdade (`push_input`): abrir pelo mapa, descer a isca, chamar, fisgar, brigar, cartão, pescar
## de novo, sair no meio, a caixa de iscas, a folha das ajudas, a primeira pescaria com a vovó, sem isca, a minhoca gorda, o
## teste da versão DEV, o peixe que escapa, a geladeira cheia e o livro. As regras são do `lake_state_test`; o motor, do
## `lake_fishing_test` e do `lake_port_test`.
## --headless --path game -s res://tests/lake_game_test.gd [-- --only=catch,bench]

const LakeBot := preload("res://tests/helpers/lake_bot.gd")
const GAME := "res://scripts/ui/lake_game.gd"
const ALMANAC := "res://scripts/ui/fish_almanac.gd"
const STEPS: Array[String] = ["catch", "exit", "bench", "helps", "tutorial", "no_bait", "golden", "escape", "full_fridge", "almanac", "trial"]
const STEP := 1.0 / 60.0

var failures := 0
var state: Node
var main: Control
var farm: Control
var game: Control
var player: Object


## O dedo do robô, com eventos de toque de verdade na janela.
class Touch:
	extends LakeBot.Finger
	var window: Window
	var screen: Control

	func touch(kind: String) -> void:
		window.push_input(LakeTouch.event(kind, screen.call("to_screen", at)), true)


class LakeTouch:
	static func event(kind: String, point: Vector2, index := 0) -> InputEvent:
		if kind == "move":
			var drag := InputEventScreenDrag.new()
			drag.index = index
			drag.position = point
			return drag
		var touch := InputEventScreenTouch.new()
		touch.index = index
		touch.pressed = kind == "down"
		touch.position = point
		return touch


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("LAGOA: " + message)


func _frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func _lake() -> Control:
	return (load(GAME) as GDScript).get("current") as Control


func _running() -> bool:
	return bool((load(GAME) as GDScript).call("running"))


func _fishing() -> RefCounted:
	return state.get("fishing")


func _inventory() -> RefCounted:
	return state.get("inventory")


func _count(item: String) -> int:
	return int(_inventory().call("count", item))


func _fish_total() -> int:
	var total := 0
	for id: String in root.get_node("Database").fishing.fish:
		total += _count(id)
	return total


func _phase() -> String:
	return str(game.get("phase"))


func _scene() -> Object:
	return game.get("scene")


func _run_of() -> Object:
	return game.get("run")


func _advance(seconds: float = STEP) -> void:
	game.call("advance", seconds)
	if player != null and (game.get("robot") as Callable).is_valid():
		player.thaw(_scene())


# --- Toque de verdade -----------------------------------------------------------------------------------------------

func _touch(kind: String, at: Vector2, index := 0) -> void:
	root.push_input(LakeTouch.event(kind, game.call("to_screen", at), index), true)


func _tap(at: Vector2) -> void:
	_touch("down", at)
	_advance(0.05)
	_touch("up", at)
	_advance(0.05)


## Encosta na água e empurra o joystick para baixo (fica com o dedo na tela).
func _sink() -> void:
	_touch("down", Vector2(180, 460))
	_advance(0.05)
	for i in range(1, 5):
		_touch("move", Vector2(180, 460 + i * 10))
		_advance()
	_advance(1.2)


## Um botão da interface, com o clique que o toque do celular vira.
func _click(node_name: String) -> bool:
	var button := game.find_child(node_name, true, false) as BaseButton
	if button == null or not button.is_visible_in_tree():
		check(false, "botão ausente: " + node_name)
		return false
	var at := button.get_global_rect().get_center()
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		event.device = InputEvent.DEVICE_ID_EMULATION
		root.push_input(event, true)
	return true


## Um lugar da caixa de iscas ("bait_dough", "help", "golden"), achado pelo próprio toque dela.
func _spot(id: String) -> Vector2:
	for y in range(int(_scene().height) - 170, int(_scene().height) - 4, 4):
		for x in range(6, 356, 5):
			if str(_scene().bench.at(Vector2(x, y))) == id and str(_scene().bench.at(Vector2(x + 5, y + 8))) == id:
				return Vector2(x + 5, y + 8)
	check(false, "a caixa não tem " + id)
	return Vector2.ZERO


# --- Passos ---------------------------------------------------------------------------------------------------------

func _reset(worms: int = 10) -> void:
	if _running():
		_lake().call("cancel")
	await _frames()
	state.call("cancel_lake")
	state.call("reset")
	state.get("growth").set("taste_seed", 11)
	state.get("progress").seen["intro"] = true
	state.call("_mark_all_seen")
	state.call("finish_fishing_tutorial")
	state.call("dev_week_goto", 3)
	state.call("dev_week_hour", 14)
	state.call("dev_content_day", 6)
	state.call("dev_give_rod", "bamboo_rod")
	_inventory().call("from_dict", {"bait_worm": worms} if worms > 0 else {})


func _open() -> bool:
	if _running():
		_lake().call("cancel")
	await _frames()
	farm.call("open_fishing")
	await _frames()
	game = _lake()
	check(game != null and _running(), "tocar na lagoa abre a tela")
	if game == null:
		return false
	# Relógio na mão do teste.
	game.set("manual", true)
	game.set_process(false)
	_advance(0.1)
	return true


## Põe o robô no dedo.
func _bot(profile: String, fight := "") -> void:
	var hand := Touch.new()
	hand.scene = _scene()
	hand.window = root
	hand.screen = game
	player = LakeBot.new(profile)
	player.hand = hand
	player.fight = fight
	game.set("robot", func(run: Object) -> void: player.think(run))


## Anda até a condição valer (ou o tempo de jogo acabar).
func _until(done: Callable, seconds: float = 150.0) -> bool:
	for i in int(seconds / STEP):
		if done.call():
			return true
		_advance()
	return done.call()


func _hook() -> bool:
	var ok := _until(func() -> bool: return str(_run_of().state) == "fight")
	check(ok, "um peixe mordeu e foi fisgado")
	return ok


func _until_card() -> bool:
	var ok := _until(func() -> bool: return _phase() == "card")
	check(ok, "a pescaria termina no cartão (%s)" % _phase())
	return ok


func _closed(why: String) -> void:
	await _frames()
	check(not _running(), why + ": a lagoa fechou")
	check((main.get("_hud") as Control).visible and not bool(main.call("tabs_hidden")), why + ": o HUD e as abas voltaram")
	check((main.get_node("Layout/Screens") as Control).visible and not bool(main.call("minigame_running")), why + ": a tela de trás voltou")
	check((_fishing().get("cast") as Dictionary).is_empty(), why + ": nada pendurado")


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	root.size = Vector2i(360, 780)
	state = root.get_node("GameState")
	# Aqui é a pescaria em si; o mapa das estrelas, que abre antes dela, é do `lake_map_test`.
	(load("res://scripts/state/lake_stars.gd") as GDScript).call("data")["active"] = false
	(load("res://scripts/ui/motion.gd") as GDScript).set("reduced", true)
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("_mark_all_seen")
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(4)
	main.call("_on_world_requested", "farm", "")
	main.call("show_screen", &"map")
	await _frames(4)
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	farm = main.find_child("World_farm", true, false)

	# `-- --only=golden,no_bait` roda só esses passos.
	var only: PackedStringArray = []
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	for step in STEPS:
		if only.is_empty() or step in only:
			await call("_test_" + step)

	if _running():
		_lake().call("cancel")
	await _frames()
	print("LAKE_GAME_TEST: %s" % ("PASS" if failures == 0 else "%d FALHAS" % failures))
	quit(1 if failures else 0)


## Uma pescaria inteira pelo dedo: gasta uma isca, entrega uma vez, e "Pescar de novo" traz outra.
func _test_catch() -> void:
	await _reset()
	if not await _open():
		return
	check(not (main.get("_hud") as Control).visible and bool(main.call("tabs_hidden")), "o HUD e as abas somem na lagoa")
	check(str(_run_of().lake.phase) == "air", "começa com a isca fora d'água")
	# Só o primeiro dedo leva a isca.
	_touch("down", Vector2(180, 480))
	_touch("down", Vector2(60, 400), 1)
	_touch("move", Vector2(20, 300), 1)
	_advance(0.3)
	check(bool(_scene().lagoon.joy_on) and (_scene().lagoon.joy_at as Vector2).distance_to(Vector2(180, 480)) < 2.0, "o joystick nasce embaixo do primeiro dedo")
	_touch("up", Vector2(60, 400), 1)
	_touch("up", Vector2(180, 480))
	_advance(0.1)
	check(not bool(_scene().lagoon.joy_on), "soltou: o joystick some")
	var baits := _count("bait_worm")
	var before := _fish_total()
	_bot("bom")
	if not _hook():
		return
	check(_count("bait_worm") == baits - 1, "a fisgada gasta uma isca")
	if not _until_card():
		return
	var out: Dictionary = game.get("outcome")
	check(bool(out.caught) and _fish_total() == before + int(out.qty) and int(out.qty) >= 1, "o peixe entra uma vez (%s)" % str(out.caught))
	for node_name: String in ["ResultFish", "ResultName", "ResultCm", "ResultPaws", "ResultAgain"]:
		check(game.find_child(node_name, true, false) != null, "cartão sem " + node_name)
	_advance(2.0)
	check(_fish_total() == before + int(out.qty) and _phase() == "card", "o cartão aberto não entrega de novo")
	game.set("robot", Callable())
	_click("ResultAgain")
	await _frames()
	_advance(0.2)
	check(_phase() == "play" and str(_run_of().state) == "lake" and game.find_child("LakeResult", true, false) == null, "Pescar de novo: outra pescaria")
	_click("LakeExit")
	await _closed("X na lagoa")


## No meio da briga o X pergunta; continuar segue, sair devolve a isca. Fora por outro caminho ("Ir") também devolve.
func _test_exit() -> void:
	await _reset()
	if not await _open():
		return
	_bot("bom")
	if not _hook():
		return
	_advance(0.8)
	var baits := _count("bait_worm")
	_click("LakeExit")
	await _frames()
	check(game.find_child("LakeConfirm", true, false) != null and bool(game.get("confirming")), "sair na briga pergunta")
	var time := float(_run_of().duel.time)
	_advance(1.0)
	check(is_equal_approx(float(_run_of().duel.time), time), "a pergunta para o tempo")
	_click("ConfirmKeep")
	await _frames()
	_advance(0.2)
	check(_running() and not bool(game.get("confirming")) and float(_run_of().duel.time) > time, "Continuar segue a briga")
	_click("LakeExit")
	await _frames()
	_click("ConfirmEnd")
	await _closed("sair na briga")
	check(_count("bait_worm") == baits + 1, "desistir devolve a isca")
	if not await _open():
		return
	_bot("bom")
	if not _hook():
		return
	_lake().call("cancel")
	await _closed("sair por fora")
	check(_count("bait_worm") == baits + 1, "sair por fora também devolve")


## A caixa: tocar num cartão troca a isca na hora, sem descer a linha; o que não dá explica.
func _test_bench() -> void:
	await _reset()
	state.call("dev_give_rod", "reel_rod")
	_inventory().call("add", "bait_dough", 3)
	if not await _open():
		return
	var worms := _count("bait_worm")
	_tap(_spot("bait_dough"))
	_advance(0.5)
	check(str(_fishing().get("bait")) == "bait_dough" and str(_run_of().lake.bait_id) == "bait_dough", "tocar na massa troca a isca")
	check(str(_run_of().lake.phase) == "air" and _run_of().lake.fish.all(func(f: Object) -> bool: return str(_run_of().plan.fish[f.plan].band) in ["raso", "meio", "fundo"]), "trocar não desce a linha")
	_tap(_spot("bait_lure"))
	_advance(0.2)
	check(str(_fishing().get("bait")) == "bait_dough" and bool(_scene().bench.telling()), "isca que a vara não leva: explica e não troca")
	_tap(_spot("bait_worm"))
	_advance(0.5)
	check(str(_fishing().get("bait")) == "bait_worm" and _count("bait_worm") == worms and _count("bait_dough") == 3, "trocar não gasta nada")
	_sink()
	check(str(_run_of().lake.phase) != "air", "empurrar o joystick para baixo desce a isca")
	_touch("up", Vector2(180, 500))
	_lake().call("cancel")
	await _closed("caixa")


## A folha das ajudas: escolhe e fecha, tira, fecha no X; a lagoa espera e o toque não atravessa.
func _test_helps() -> void:
	await _reset()
	state.call("give_piece", "float")
	check(str(_fishing().get("piece")) == "float", "a primeira ajuda já vai na linha")
	state.call("choose_piece", "")
	if not await _open():
		return
	_tap(_spot("help"))
	await _frames(4)
	check(game.find_child("LakeHelps", true, false) != null, "tocar em Ajuda abre a folha")
	var steps := int(_run_of().steps)
	_advance(0.5)
	_touch("down", Vector2(180, 120))
	_touch("up", Vector2(180, 120))
	check(int(_run_of().steps) == steps and str(_run_of().lake.phase) == "air", "a lagoa espera a folha")
	if game.find_child("LakeHelps", true, false) == null:  # tocar fora também fecha
		_tap(_spot("help"))
		await _frames(4)
	_click("Help_sinker")
	await create_timer(0.4).timeout
	check(game.find_child("LakeHelps", true, false) != null and str(_run_of().piece) == "", "ajuda que não tem não é escolhida")
	_click("Help_float")
	await create_timer(0.5).timeout
	_advance(0.6)
	check(game.find_child("LakeHelps", true, false) == null, "escolheu: a folha fecha")
	check(str(_run_of().piece) == "float" and str(_fishing().get("piece")) == "float" and str(_run_of().lake.help) == "float", "a boinha vai na linha")
	_tap(_spot("help"))
	await _frames(4)
	_click("HelpNone")
	await create_timer(0.5).timeout
	check(str(_run_of().piece) == "" and str(_fishing().get("piece")) == "", "Ir sem ajuda tira")
	_tap(_spot("help"))
	await _frames(4)
	_click("HelpsClose")
	await create_timer(0.4).timeout
	check(game.find_child("LakeHelps", true, false) == null and _running(), "o X fecha só a folha")
	_lake().call("cancel")
	await _closed("ajudas")


## Primeira pescaria: a vovó chama, só há lambari, até quem joga mal pega e a isca não se gasta.
func _test_tutorial() -> void:
	await _reset()
	_fishing().set("tutorial", {"step": 0, "done": false})
	_fishing().set("lessons", {})
	if not await _open():
		return
	var balloon := game.find_child("GuideBalloon", true, false) as Control
	check(bool(game.get("tutorial")) and balloon != null and balloon.is_visible_in_tree(), "o balão da vovó aparece")
	_sink()
	check(str(_run_of().lake.phase) != "air" and not balloon.visible, "a isca entrou na água: o balão sai")
	_touch("up", Vector2(180, 500))
	var baits := _count("bait_worm")
	_bot("iniciante")
	if not _until_card():
		return
	var out: Dictionary = game.get("outcome")
	check(bool(out.caught) and str(out.fish) == "fish_lambari", "a primeira não falha (%s)" % str(out.fish))
	check(_count("bait_worm") == baits and bool(state.call("fishing_tutorial_done")), "sem gastar isca, e a aula termina")
	for key: String in ["dropped", "called", "blue_lake", "fought"]:
		check(state.call("lake_lesson", key, null) != null, "a lição ficou anotada: " + key)
	game.set("robot", Callable())
	_click("ResultAgain")
	await _frames()
	_advance(0.2)
	check(not bool(game.get("tutorial")) and _phase() == "play", "a segunda já é uma pescaria comum")
	_lake().call("cancel")
	await _closed("primeira pescaria")


## Sem isca nenhuma a lagoa fica de vitrine: nada desce, e a caixa diz onde conseguir.
func _test_no_bait() -> void:
	await _reset(0)
	if not await _open():
		return
	_sink()
	_touch("up", Vector2(180, 500))
	check(str(_run_of().lake.phase) == "air" and bool(_scene().bench.telling()), "sem isca nada desce, e a caixa explica")
	_advance(3.0)
	_tap(_spot("bait_worm"))
	check(bool(_scene().bench.telling()) and _running(), "tocar na isca vazia diz onde conseguir")
	_click("LakeExit")
	await _closed("sem isca")


## O peixe dourado já mordeu hoje: a lagoa abre assim mesmo, com outra isca; a gorda só volta amanhã.
func _test_golden() -> void:
	await _reset(4)
	var week: RefCounted = state.get("week")
	_inventory().call("add", "golden_worm", 2)
	check(str(state.call("choose_bait", "golden_worm")) == "", "antes da mordida a minhoca gorda pode ser escolhida")
	if not await _open():
		return
	check(str(_run_of().plan.bait) == "golden_worm" and str(_run_of().plan.fish[int(_run_of().plan.front.raso[0])].id) == "fish_golden", "com ela só o dourado nada no raso")
	week.set("golden_day", state.call("week_day"))
	game.call("new_round")
	_advance(0.2)
	check(_phase() == "play" and str(_fishing().get("bait")) == "bait_worm" and str(_run_of().lake.bait_id) == "bait_worm", "depois da mordida entra a minhoca comum")
	_tap(_spot("golden"))
	_advance(0.2)
	check(_running() and str(_fishing().get("bait")) == "bait_worm" and bool(_scene().bench.telling()), "a gorda explica quando volta")
	check(_count("golden_worm") == 2 and _count("bait_worm") == 4, "trocar não gasta nada")
	week.set("golden_day", int(state.call("week_day")) - 1)
	_tap(_spot("golden"))
	await _frames()
	_advance(0.3)
	check(str(_fishing().get("bait")) == "golden_worm" and str(_run_of().lake.bait_id) == "golden_worm" and _phase() == "play", "no outro dia ela vale de novo")
	week.set("golden_day", -1)
	_lake().call("cancel")
	await _closed("minhoca gorda")


## Escapou: o cartão diz o motivo, sugere uma ajuda que a pessoa tem, e o botão já volta com ela.
func _test_escape() -> void:
	await _reset()
	for id: String in ["float", "sinker", "tiny_hook", "glow", "swivel", "steel_line"]:
		state.call("give_piece", id)
	state.call("choose_piece", "")
	if not await _open():
		return
	_bot("bom", "so_segura")
	if not _until_card():
		return
	var out: Dictionary = game.get("outcome")
	check(not bool(out.caught) and str(out.reason) != "" and str(out.help) != "", "escapou com motivo e ajuda (%s, %s)" % [out.get("reason", ""), out.get("help", "")])
	check(game.find_child("ResultAgain", true, false) != null and game.find_child("ResultPaws", true, false) == null, "o cartão é o de quem escapou")
	game.set("robot", Callable())
	if game.find_child("ResultTry", true, false) == null:
		check(false, "sem o botão da ajuda sugerida")
	else:
		_click("ResultTry")
	await _frames()
	_advance(0.2)
	check(_phase() == "play" and str(_run_of().piece) == str(out.help), "volta a pescar com a ajuda (%s)" % str(_run_of().piece))
	_lake().call("cancel")
	await _closed("escapou")


## Geladeira cheia: o peixe espera; soltar não entrega nada e a pesca segue.
func _test_full_fridge() -> void:
	await _reset()
	_inventory().call("add", "fish_cara", 999)
	if not await _open():
		return
	var before := _fish_total()
	_bot("bom")
	if not _until_card():
		return
	if not bool((game.get("outcome") as Dictionary).caught):
		check(false, "o robô bom devia ter pegado")
		return
	check(game.find_child("ResultRoom", true, false) != null and _fish_total() == before, "geladeira cheia: abrir espaço ou soltar")
	game.set("robot", Callable())
	_click("ResultRelease")
	await _frames()
	_advance(0.2)
	check(not (_fishing().get("cast") as Dictionary).has("pending_result") and _fish_total() == before and _phase() == "play", "soltar não entrega e segue pescando")
	_lake().call("cancel")
	await _closed("geladeira cheia")


## O livro por cima: a lagoa para, e fechando volta de onde estava.
func _test_almanac() -> void:
	await _reset()
	if not await _open():
		return
	_advance(0.3)
	_click("LakeBook")
	await _frames(4)
	var almanac := load(ALMANAC) as GDScript
	check(almanac.call("current") != null and bool(game.call("almanac_open")), "o almanaque abre por cima da lagoa")
	var steps := int(_run_of().steps)
	_touch("down", Vector2(180, 460))
	_advance(0.5)
	_touch("up", Vector2(180, 460))
	check(int(_run_of().steps) == steps, "com o livro aberto a lagoa para")
	almanac.call("close")
	await _frames(4)
	_advance(0.3)
	check(almanac.call("current") == null and _running() and int(_run_of().steps) > steps, "fechou: a lagoa volta a andar")
	check(not (main.get("_hud") as Control).visible and bool(main.call("tabs_hidden")), "o HUD e as abas seguem escondidos")
	_lake().call("cancel")
	await _closed("almanaque")


## DEV → Pesca → "Testar um peixe": cada peixe vem na hora, num save sem vara nem isca, e nada é gasto.
func _test_trial() -> void:
	await _reset(0)
	_fishing().call("reset")
	state.call("dev_content_day", 1)
	var before := JSON.stringify([_fishing().call("to_dict"), _inventory().call("to_dict"), state.get("coins")])
	var panel := load("res://scripts/ui/dev_panel.gd") as GDScript
	panel.set("_page", "fishing")
	var db: Node = root.get_node("Database")
	var ids: Array = db.fishing.fish.keys() + db.fishing.legends.keys()
	for hooked: bool in [true, false]:
		for id: String in (ids if hooked else ["fish_tambaqui", "fish_golden", "legend_vovo"]):
			root.get_node("Events").emit_signal("sheet_requested", "Ferramentas DEV", panel.call("panel"))
			await _frames()
			var mode := main.find_child("TrialHooked" if hooked else "TrialBait", true, false) as Button
			check(mode != null, "modo do teste")
			mode.pressed.emit()
			await _frames()
			var button := main.find_child("Try_" + id, true, false) as Button
			check(button != null, "a lista tem " + id)
			if button == null:
				continue
			button.pressed.emit()
			await _frames()
			game = _lake()
			check(game != null and _running(), "o teste abre a lagoa: " + id)
			if game == null:
				continue
			game.set("manual", true)
			game.set_process(false)
			var run := _run_of()
			check(run.plan.fish.all(func(row: Dictionary) -> bool: return str(row.id) == id), "só ele na água: " + id)
			check(str(run.state) == ("fight" if hooked else "lake"), "%s começa certo (%s)" % [id, run.state])
			_advance(0.5)
			if id == "fish_tambaqui" and hooked:
				for caught: bool in [false, true]:
					run = _run_of()
					run.duel.state = "won" if caught else "lost"
					run.duel.last_fail = "off"
					run.duel.emit("won" if caught else "lost")
					run.state = "caught" if caught else "escaped"
					_until(func() -> bool: return _phase() == "card", 6.0)
					check(_phase() == "card" and bool((game.get("outcome") as Dictionary).trial), "o cartão do teste (%s)" % _phase())
					await _frames()
					_click("ResultAgain")
					await _frames()
					_advance(0.1)
					check(_run_of() != run and str(_run_of().state) == "fight" and str(_run_of().plan.fish[0].id) == id, "vem outro igual")
			game.call("leave")
			await _frames()
			check(main.find_child("Try_" + id, true, false) != null, "sair volta para a lista")
	var after := JSON.stringify([_fishing().call("to_dict"), _inventory().call("to_dict"), state.get("coins")])
	check(after == before, "nada foi gasto nem guardado:\n%s\n%s" % [before, after])
	root.get_node("Events").emit_signal("sheet_close_requested")
	await _frames()
