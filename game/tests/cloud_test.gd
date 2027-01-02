extends SceneTree
## Nuvem sem servidor: anota os passos certos, guarda no aparelho, não atrapalha o jogo e troca de save sem misturar.
## Com servidor de verdade: servidor/test/jogo.test.mjs (usa tests/cloud_live.gd).
var failures := 0
var state: Node
var saver: Node
var cloud: Node

func _initialize() -> void: _run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("CLOUD: " + message)

func last_step() -> Array:
	return cloud.recorder.steps.back() if not cloud.recorder.steps.is_empty() else []

func _run() -> void:
	OS.set_environment("TIRO_TEST_TAG", "cloud")
	state = root.get_node("GameState")
	saver = root.get_node("SaveManager")
	cloud = root.get_node("Cloud")
	check(not cloud.on and not state.count_tap.is_valid(), "nos testes e no editor a nuvem nasce desligada")
	check(not cloud.is_processing_input(), "desligada não olha os toques")
	saver.set("_save_path", saver.call("slot_path", 1))
	DirAccess.make_dir_recursive_absolute("user://test_cloud/cloud")
	saver.call("delete_save")
	_wipe()
	# Porta fechada: é o aparelho sem internet.
	cloud.start("http://127.0.0.1:9", {"first_send": 9999, "keep_every": 9999})
	check(cloud.on and str(cloud.card.device).length() == 32, "ligou com a ficha do aparelho")
	_steps()
	_rhythm()
	_disk()
	await _offline()
	_swap()
	_adopt()
	cloud.stop()
	check(not state.count_tap.is_valid(), "desligou de verdade")
	_wipe()
	print("PASS cloud_test" if failures == 0 else "FAIL cloud_test (%d)" % failures)
	quit(1 if failures > 0 else 0)

func _wipe() -> void:
	var folder := "user://test_cloud/cloud/"
	for name: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder + name)

func _steps() -> void:
	var rec: Object = cloud.recorder
	state.inventory.add("carrot", 5)
	state.call("_changed")
	check(last_step()[2] == "sem_motivo" and last_step()[6].get("carrot") == 5, "item que aparece sem contador fica marcado: %s" % str(last_step()))
	var n: int = rec.n
	state.call("_changed")
	check(rec.n == n, "mudança vazia não é passo")
	var coins: int = state.coins
	check(state.call("sell", "carrot", 2) == "", "vendeu")
	var sold := last_step()
	check(rec.n == n + 1, "uma venda é um passo só")
	check(sold[2] == "sold" and sold[6] == {"coins": state.coins - coins, "carrot": -2}, "venda com o que entrou e saiu: %s" % str(sold))
	check(sold[5] == state.coins and sold[7].get("sold") == 2, "saldo e contadores")
	state.call("dev_grant_upgrade", "silo")
	check(rec.steps.any(func(s: Array) -> bool: return s[6] is Dictionary and s[6].get("own:silo") == 1), "construção nova entra como posse")
	# O livro fecha: saldo de abertura mais tudo o que entrou e saiu é o que a pessoa tem.
	var sum: Dictionary = rec.opening.duplicate()
	for s: Array in rec.steps:
		if s[6] is Dictionary:
			for key: String in s[6]:
				sum[key] = int(sum.get(key, 0)) + int(s[6][key])
	check(int(sum.coins) == state.coins and int(sum.carrot) == state.inventory.count("carrot"), "o livro bate com o jogo")

func _rhythm() -> void:
	var rec: Object = cloud.recorder
	var clock: Callable = rec.clock
	var t := [100000]
	rec.clock = func() -> int: return t[0]
	state.note_play("open", "bolinha", {"nivel": 3})
	t[0] += 35000
	state.note_play("end", "bolinha", {"estrelas": 2, "pontos": 640})
	var round := last_step()
	check(round[2] == "jogo" and round[3] == "bolinha" and round[8].nivel == 3 and round[8].estrelas == 2 and is_equal_approx(round[8].s, 35.0) and round[8].cap >= 1, "a partida vira um passo com nível, estrelas e tempo: %s" % str(round))
	var n: int = rec.n
	state.note_play("quit", "bolinha")
	check(rec.n == n, "sair depois do fim não conta outra partida")
	state.note_play("open", "pesca")
	state.note_play("quit", "pesca")
	check(last_step()[8].get("desistiu") == 1, "sair no meio fica marcado")
	rec.clock = clock
	# A missão diz de quem é, em que capítulo e quanto tempo ficou aberta; o capítulo, tudo o que já se fez.
	state.progress.steps["main"] = {"quest": "welcome", "base": {}, "at": int(state.call("now")) - 90, "t": state.played_s - 60.0}
	state.call("_note_mission", "welcome", 1)
	var mission := last_step()
	check(mission[3] == "missao:welcome" and mission[8].cap == 1 and mission[8].quem == "lais" and mission[8].aberta in [90, 91] and mission[8].jogo in [60, 61], "missão com tempo: %s" % str(mission))
	state.progress.stats["harvest:carrot"] = 7
	state.call("_note_chapter", 1)
	var chapter := last_step()
	check(chapter[3] == "capitulo:1" and chapter[8].feito.get("harvest:carrot") == 7 and chapter[8].moedas == state.coins, "capítulo com o que se colheu: %s" % str(chapter))

func _disk() -> void:
	cloud._keep()
	var file := "user://test_cloud/cloud/s_%s.json" % cloud._session.sessao.uid
	var kept: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	check(kept is Dictionary and kept.passos.size() == cloud.recorder.steps.size() and kept.jogo.uid == state.game_id, "o que falta mandar está no aparelho")

func _offline() -> void:
	var before: int = cloud.recorder.steps.size()
	await cloud.send()
	check(cloud._fails == 1 and cloud.recorder.steps.size() == before, "sem internet nada se perde")
	check(await cloud.sign_in("a@b.cc", "12345678") == "Sem internet agora.", "frase pronta quando não há internet")

func _swap() -> void:
	var game: String = state.game_id
	var session: String = cloud._session.sessao.uid
	var slot: int = saver.call("new_slot")
	check(slot > 1 and state.game_id != game, "jogo novo, identidade nova")
	check(cloud._session.sessao.uid != session and cloud._session.jogo.uid == state.game_id, "jogo novo abre outra sessão")
	check(cloud.recorder.steps.size() == 1 and cloud.recorder.steps[0][2] == "abriu", "o jogo novo não herda passo do outro")
	var old: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://test_cloud/cloud/s_%s.json" % session))
	check(old is Dictionary and old.sessao.fim and old.jogo.uid == game, "a sessão antiga fechou e espera a vez")
	saver.call("switch_slot", 1)
	check(state.game_id == game, "a identidade volta com o save")
	saver.call("delete_slot", slot)
	check(cloud._outbox.gone().any(func(g: Dictionary) -> bool: return int(g.lugar) == slot and JSON.parse_string(g.save).state.game_id == g.uid), "o save excluído espera para mandar a última cópia")
	check(not cloud.is_gone(state.game_id), "o jogo em uso segue na lista")

func _adopt() -> void:
	state.coins = 777
	saver.call("save_game")
	var text: String = saver.last_text
	var game: String = state.game_id
	state.coins = 1
	saver.call("save_game")
	check(saver.call("adopt", "{}", game) != "", "texto quebrado é recusado")
	check(saver.call("adopt", text.replace("\"save_version\":47", "\"save_version\":99"), game).begins_with("Atualize"), "progresso de versão mais nova não é apagado")
	check(saver.call("adopt", text, game) == "" and state.coins == 777 and saver.active_slot == 1, "o jogo da nuvem volta no mesmo espaço")
	# De outro aparelho: vai para um espaço livre e o daqui continua guardado.
	var other := "ab".repeat(16)
	check(saver.call("adopt", text.replace(game, other), other) == "" and state.game_id == other and saver.active_slot == 2, "jogo de outro aparelho ocupa um espaço livre")
	check(FileAccess.file_exists(saver.call("slot_path", 1)), "o jogo daqui não foi coberto")
	saver.call("delete_slot", 2)
