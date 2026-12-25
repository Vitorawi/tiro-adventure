extends SceneTree
## Brincadeiras do quintal ligadas a objetos: Bolinha e Chuva de petiscos abrem no capítulo 10; o Pega no ar! abre quando o
## graveto de mastigar é dado ao Tiro (passo do capítulo 15) e a Corrida com o primeiro leite (passo do capítulo 16).
## --headless --path game -s res://tests/yard_unlock_test.gd

const T0 := 1791957600.0  # 08:00 UTC

var state: Node
var db: Node
var failures := 0
var toasts: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Quintal por objetos: " + message)


func _progress() -> RefCounted:
	return state.get("progress")


func _fresh() -> void:
	state.set("test_time", T0)
	state.set("unlimited_storage", true)
	state.call("reset")


## Tudo recebido até (não incluindo) a missão `until`, na ordem da história.
func _claim_before(until: String) -> void:
	var chapter := int(db.quests[until].chapter)
	for c in range(1, chapter + 1):
		for id: String in _progress().main_quests(c):
			if id == until:
				return
			_progress().claimed_quests[id] = true


func _hint_text(menu: Node, card: String) -> String:
	var button := menu.find_child(card, true, false)
	return str(((button.find_child("Hint", true, false)) as Label).text) if button != null else "?"


func _run() -> void:
	root.get_node("SaveManager").free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	root.get_node("Events").toast_requested.connect(func(text: String) -> void: toasts.append(text))
	var rules: Dictionary = db.growth.week_play

	# 1. Dados: só Bolinha e Chuva abrem por capítulo; Pega no ar! e Corrida abrem por objeto.
	check(int(rules.days.ball) == 10 and int(rules.days.catch) == 10, "Bolinha e Chuva no capítulo 10")
	check(not rules.days.has("air") and not rules.days.has("run"), "Pega no ar! e Corrida não têm capítulo")
	check(rules.opens.air.delivered == "stick_chew" and rules.opens.run.stat == "produce:milk", "regras de abertura nos dados")
	check(rules.air.items.has("stick") and int(rules.air.items.stick) == 2, "o graveto é uma das coisas que a vovó joga (valor 2)")

	# 2. Capítulo 9 fechado, capítulo 10 abre duas.
	_fresh()
	state.call("dev_content_day", 9)
	check(not state.call("yard_open", "ball") and not state.call("yard_open", "catch"), "quintal fechado no capítulo 9")
	state.call("dev_content_day", 10)
	check(state.call("yard_open", "ball") and state.call("yard_open", "catch"), "Bolinha e Chuva abrem no capítulo 10")
	check(not state.call("yard_open", "air") and not state.call("yard_open", "run"), "as outras duas continuam trancadas")
	check(state.call("yard_error", "air") == "Dê o graveto ao Tiro", "motivo do Pega no ar!: " + str(state.call("yard_error", "air")))
	check(state.call("yard_error", "run") == "Pegue o primeiro leite", "motivo da Corrida: " + str(state.call("yard_error", "run")))
	check(state.call("yard_error", "ball") == "", "Bolinha sem erro")
	check(str(state.call("start_yard_round", "air").get("error", "")) == "Dê o graveto ao Tiro", "não começa a rodada trancada")

	# 3. O menu mostra os trancados apagados, com o motivo, e tocar explica.
	var menu: Control = load("res://scripts/ui/play_menu_ui.gd").call("yard_menu")
	root.add_child(menu)
	await process_frame
	check(_hint_text(menu, "YardAir") == "Dê o graveto ao Tiro", "cartão do Pega no ar! com o motivo: " + _hint_text(menu, "YardAir"))
	check(_hint_text(menu, "YardRun") == "Pegue o primeiro leite", "cartão da Corrida com o motivo: " + _hint_text(menu, "YardRun"))
	check(_hint_text(menu, "YardBall") != "Continue a História" and _hint_text(menu, "YardCatch") != "Continue a História", "as abertas mostram a dica da brincadeira")
	var air_card := menu.find_child("YardAir", true, false) as Button
	check(air_card != null and not air_card.disabled and str(air_card.get_meta("reason", "")) == "Dê o graveto ao Tiro", "o cartão trancado recebe o toque")
	air_card.pressed.emit()
	check(toasts.has("Dê o graveto ao Tiro"), "tocar no trancado explica")
	var hint := menu.find_child("YardAir", true, false).find_child("Hint", true, false) as Label
	check(hint.autowrap_mode != TextServer.AUTOWRAP_OFF, "o motivo quebra linha em vez de cortar")
	menu.queue_free()

	# 4. Graveto dado ao Tiro abre o Pega no ar! (a Corrida não).
	state.call("dev_set_phase", "teething")
	state.get("inventory").call("add", "stick_chew", 1)
	check(str(state.call("deliver_growth", "stick_chew")) == "", "dá o graveto ao Tiro")
	check(state.call("yard_open", "air") and state.call("yard_error", "air") == "", "Pega no ar! abriu com o graveto dado")
	check(not state.call("yard_open", "run"), "a Corrida segue trancada")
	var round_air: Dictionary = state.call("start_yard_round", "air")
	check(round_air.has("id"), "começa o Pega no ar!")
	state.call("cancel_yard_round", int(round_air.id))

	# 5. O primeiro leite abre a Corrida.
	_progress().stats["produce:milk"] = 1
	check(state.call("yard_open", "run") and state.call("yard_error", "run") == "", "Corrida abriu com o primeiro leite")

	# 6. O graveto voa no Pega no ar! com o ícone do item (pixel em escala inteira).
	var yard: Control = load("res://scripts/ui/yard_play.gd").new()
	var stick: Texture2D = yard.call("_yard_tex", "stick")
	var icon: Texture2D = db.call("item_icon", "stick_chew")
	check(stick != null and icon != null and stick.get_width() == icon.get_width() * 2, "textura do graveto = ícone em dobro exato")
	check(str(yard.call("_air_file", "stick")) == "stick", "o arremesso do graveto escolhe a textura própria")
	yard.free()

	# 7. Missões: Pega no ar! no capítulo 15 logo depois do graveto; Corrida no 16 antes do mingau.
	var quests: Dictionary = db.quests
	var list15: Array = _progress().main_quests(15)
	var list16: Array = _progress().main_quests(16)
	check(list15.find("week_hide") == list15.find("build_chew") + 1, "week_hide vem logo depois de build_chew: " + str(list15))
	check(not _progress().main_quests(10).has("week_hide"), "week_hide saiu do capítulo 10")
	check(list16.find("farm_run") == list16.find("farm_milk") + 1 and list16.find("farm_run") + 1 == list16.find("farm_milk_porridge"), "farm_run entre farm_milk e o mingau: " + str(list16))
	for id: String in ["week_hide", "farm_run"]:
		var quest: Dictionary = quests[id]
		check(not quest.get("auto_claim", false) and int(quest.rewards.coins) == 10 and int(quest.goals[0].target) == 1, id + ": o prêmio espera o toque, 10 moedas, alvo 1")
		check(quest.go.place == "week_yard", id + ": Ir leva ao quintal")
	check(quests.farm_run.goals[0].key == "play_run" and quests.week_hide.goals[0].key == "play_air", "objetivos")

	_fresh()
	state.call("dev_content_day", 15)
	_claim_before("build_chew")
	state.call("dev_set_phase", "teething")
	check(_progress().call("current_main_quest") == "build_chew", "capítulo 15 no graveto")
	_progress().stats["produce:stick_chew"] = 1
	state.get("inventory").call("add", "stick_chew", 1)
	check(not state.call("yard_open", "air"), "antes de dar o graveto o jogo segue fechado")
	check(str(state.call("deliver_growth", "stick_chew")) == "", "dá o graveto (passo)")
	check(_progress().claimed_quests.has("build_chew") and _progress().call("current_main_quest") == "week_hide", "graveto dado -> week_hide: " + str(_progress().call("current_main_quest")))
	check(state.call("yard_open", "air"), "e o Pega no ar! já está aberto")
	_progress().stats["play_air"] = 1
	state.call("_changed")
	check(_progress().claimed_quests.has("week_hide") and _progress().call("current_main_quest") == "cart_crate", "jogou -> entregou sozinho -> próximo: " + str(_progress().call("current_main_quest")))

	_fresh()
	state.call("dev_content_day", 16)
	_claim_before("farm_milk")
	_progress().stats["harvest:wheat"] = 1
	check(not state.call("yard_open", "run"), "Corrida fechada antes do leite")
	_progress().stats["produce:milk"] = 1
	state.call("_changed")
	check(state.call("yard_open", "run") and _progress().claimed_quests.has("farm_milk") and _progress().call("current_main_quest") == "farm_run", "leite -> farm_run: " + str(_progress().call("current_main_quest")))
	_progress().stats["play_run"] = 1
	state.call("_changed")
	check(_progress().claimed_quests.has("farm_run") and _progress().call("current_main_quest") == "farm_milk_porridge", "jogou -> próximo: o mingau (" + str(_progress().call("current_main_quest")) + ")")

	# 8. Para crescer: a Corrida saiu dos Dentinhos e entrou no Aventureiro.
	var teething_ids: Array = []
	var explorer_ids: Array = []
	for phase: Dictionary in db.growth.phases:
		var ids: Array = (phase.get("requirements", []) as Array).map(func(row: Dictionary) -> String: return str(row.id))
		if phase.id == "teething": teething_ids = ids
		if phase.id == "explorer": explorer_ids = ids
	check("run" not in teething_ids and "catch" in teething_ids, "Dentinhos pede a Chuva, não a Corrida")
	check("run" in explorer_ids, "Aventureiro pede a Corrida")
	var explorer_run: Dictionary = {}
	for phase: Dictionary in db.growth.phases:
		if phase.id == "explorer":
			for row: Dictionary in phase.requirements:
				if row.id == "run": explorer_run = row
	check(explorer_run.get("counter", "") == "play_run" and bool(state.call("growth_hook_live", "play_run")), "gancho play_run vivo e contado")
	check(explorer_ids.size() <= 13, "a lista do Aventureiro continua curta (%d)" % explorer_ids.size())

	# 9. Saves antigos.
	_fresh()
	state.call("dev_content_day", 17)
	_progress().claimed_quests.erase("farm_run")
	var saved: Dictionary = state.call("to_dict")
	state.call("from_dict", saved)
	check(_progress().claimed_quests.has("farm_run"), "save já adiantado: farm_run não reaparece")
	check(_progress().call("current_main_quest") != "farm_run" and _progress().call("chapter_index") >= 16, "e a história não volta de capítulo")

	_fresh()
	state.call("dev_set_phase", "teething")
	state.call("dev_content_day", 12)
	_progress().stats["play_air"] = 3
	state.get("week").play["best_air"] = 14
	state.call("from_dict", state.call("to_dict"))
	check(state.call("yard_record", "air") == 14 and int(_progress().call("stat", "play_air")) == 3, "recorde e contador do Pega no ar! preservados")
	check(not state.call("yard_open", "air") and state.call("yard_error", "air") == "Dê o graveto ao Tiro", "cap. 12: trancado até o graveto")
	check(not state.call("yard_open", "run"), "cap. 12: Corrida trancada")

	print("yard_unlock_test: ", "OK" if failures == 0 else "%d falhas" % failures)
	quit(1 if failures > 0 else 0)
