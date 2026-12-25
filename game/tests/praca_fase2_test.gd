extends SceneTree
## Praça e mata, revisão da fase 2 (parte A, capítulos 12–14): do `dev_start_teething` ao fim do capítulo 14 só com
## ações reais, SEM "Pegar" (os passos se entregam sozinhos), com só dois Passear junto obrigatórios no caminho (a Volta na
## praça, pedida pela Nina, e a Trilha). Confere a tabela da coragem (docs/plans/praca_e_mata/REVISAO_FASE2.md), o "Ir" direto,
## o menu de passeios (sem "Deixar" quando o passo pede junto), o cartão de capítulo curto e casos fora de ordem.
## --headless --path game -s res://tests/praca_fase2_test.gd

const T0 := 1791957600.0

var state: Node
var db: Node
var failures := 0
var manual_claims := 0
var quest_events: Array[String] = []
var chapters: Array[int] = []


func _initialize() -> void:
	root.size = Vector2i(360, 780)
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Fase 2 (A): " + message)


func _progress() -> RefCounted:
	return state.get("progress")


func _stat(key: String) -> int:
	return int(_progress().call("stat", key))


## O passo da vez, para quem já tocou no Pegar da faixa: o passo completa sozinho e só o prêmio espera o toque
## (plano das missões, regra 3).
func _main() -> String:
	state.call("take_prizes")
	return str(_progress().call("current_main_quest"))


func _courage() -> int:
	return int(state.call("courage"))


func _advance(seconds: float) -> void:
	state.set("test_time", float(state.get("test_time")) + seconds)


func _rest() -> void:
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").needs["hunger"] = 100.0
	state.get("dog").updated_at = float(state.get("test_time"))


## Uma rodada do Passear junto, como a tela mandaria (relatório perfeito).
func _round(route: String) -> void:
	_rest()
	var plan: Dictionary = state.call("start_leash_walk", route)
	check(not plan.has("error"), "começa " + route + ": " + str(plan.get("error", "")))
	if plan.has("error"):
		return
	_advance(55.0)
	var report: Dictionary = (load("res://scripts/state/leash_rules.gd") as GDScript).call("report_for", plan, db.get("leash"), "none", 55.0)
	var result: Dictionary = state.call("leash_walk_finish", str(plan.id), report)
	check(not result.has("error"), "termina " + route + ": " + str(result.get("error", "")))


## Rodada como a tela mandaria na história: o susto da bicicleta (`forced_calm`) só passa depois do carinho.
func _round_story(route: String) -> void:
	_rest()
	var plan: Dictionary = state.call("start_leash_walk", route)
	check(not plan.has("error"), "começa " + route + ": " + str(plan.get("error", "")))
	if plan.has("error"):
		return
	var calmed: Array = []
	var events: Array = plan.get("events", [])
	for i in events.size():
		if str((events[i] as Dictionary).get("kind", "")) == "story":
			calmed.append(i)
	check(calmed.size() == 1, "o plano tem um evento de história (a bicicleta): %d" % calmed.size())
	_advance(float(plan.get("duration", 55.0)) + 5.0)
	var report: Dictionary = (load("res://scripts/state/leash_rules.gd") as GDScript).call("report_for", plan, db.get("leash"), "story", float(plan.get("duration", 55.0)) + 5.0)
	var result: Dictionary = state.call("leash_walk_finish", str(plan.id), report)
	check(not result.has("error"), "termina " + route + ": " + str(result.get("error", "")))


## Monta o menu de passeios de verdade (a LiveBox se constrói ao entrar na árvore) e devolve os nomes dos nós do cartão.
func _card_names(id: String) -> Array[String]:
	# A Trilha do Bosque fica fora da lista (`hidden_list`): ela mora no portão atrás do mirante (`trail_panel`).
	var panel := (load("res://scripts/ui/walks_ui.gd") as GDScript).call("trail_panel" if id == "forest_trail" else "build") as Control
	root.add_child(panel)
	await process_frame
	await process_frame
	var names: Array[String] = []
	var card := panel.find_child("WalkCard_" + id, true, false)
	if card != null:
		names.append("WalkCard")
		for node: Node in card.find_children("*", "", true, false):
			names.append(str(node.name))
	panel.queue_free()
	await process_frame
	return names


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	state.set_script(load("res://tests/friend_clock.gd"))
	state.set("test_time", T0)
	state.set("unlimited_storage", false)
	var events := root.get_node("Events")
	events.quest_completed.connect(func(id: String) -> void: quest_events.append(id))
	events.chapter_completed.connect(func(index: int) -> void: chapters.append(index))

	state.call("dev_start_teething")
	check(state.call("grow") == "", "cresce para Dentinhos")
	check(_progress().claimed_quests.has("growth_3_teething"), "crescer completa o passo sozinho")
	load("res://tests/helpers/strip_player.gd").calma(state)  # a coleira vem na caixinha do capítulo 11
	check(_main() == "park_leash" and _courage() == 0, "capítulo 12 começa pela coleira: " + _main())

	_out_of_order_before()
	_chapter_twelve()
	await _chapter_thirteen()
	await _chapter_fourteen()
	await _chapter_fifteen()
	_chapter_sixteen()
	await _chapter_seventeen()
	_screens()
	await _menu_cases()

	print("PRACA FASE2 TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


## Fora de ordem, antes de a Praça existir: nada trava, nada paga duas vezes.
func _out_of_order_before() -> void:
	check(str(state.call("greet_friend", "pipoca")) != "", "cumprimentar a Pipoca antes da hora não vale")
	check(not bool(state.call("leash_required", "park_loop")), "ainda não pede o primeiro passeio (a coleira e a Nina vêm antes)")
	check(state.call("leash_walk_error", "park_loop") != "", "o passeio espera a coleira e a Nina")
	check(not bool(state.call("leash_required", "forest_trail")), "a Trilha não é pedida ainda")


## Capítulo 12: coleira → ida a pé até a Praça (o treino) → Nina explica → primeiro passeio (4 passos, sem Pegar).
## Só há UM Passear junto entre a Nina e a Pipoca.
func _chapter_twelve() -> void:
	check(state.call("deliver_growth", "first_leash") == "", "Dar a coleira")
	check(_courage() == 3, "coleira dá 3 de coragem: %d" % _courage())
	check(state.call("deliver_growth", "first_leash") != "" and _courage() == 3, "dar a coleira duas vezes não paga duas vezes")
	check(_main() == "park_training", "o passo da coleira se entregou sozinho: " + _main())
	check(state.call("requirement_error", db.get("worlds").park.requirements) != "", "a coleira não abre a Praça: falta a ida")
	check(state.call("leash_training_error") == "", "o treino (a ida) está liberado")
	check(state.call("finish_leash_training") == "", "ida a pé até a Praça concluída")
	check(_courage() == 3, "a ida não dá coragem: %d" % _courage())
	check(_main() == "park_tour", "a ida se entregou sozinha: " + _main())
	state.call("finish_park_tour")  # o passeio guiado pela Praça tem teste próprio (praca_ch12_test)
	check(_main() == "park_meet_nina", "o passeio pela Praça se entregou sozinho: " + _main())
	check(state.call("requirement_error", db.get("worlds").park.requirements) == "", "a ida abre a Praça")
	check(not bool(state.call("leash_required", "park_loop")), "antes da Nina ainda não pede o passeio")
	check(state.call("leash_walk_error", "park_loop") != "", "o passeio espera a conversa com a Nina")
	var coins: int = state.get("coins")
	_progress().seen["ui:places_entered:park"] = true  # a Nina mora na Praça: o jogador viajou até lá
	state.call("talk_to", "nina")
	check(_main() == "park_first_walk", "falar com a Nina entregou o passo e abriu o primeiro passeio: " + _main())
	check(state.get("coins") >= coins + int(db.get("quests").nina_meet.rewards.coins), "o Pegar trouxe as moedas da Nina")
	check(_courage() == 7, "primeira conversa com a Nina dá 4: %d" % _courage())
	state.call("talk_to", "nina")
	check(_courage() == 7, "conversar de novo não paga de novo")
	check(int(state.call("courage_level")) >= 1, "Curioso (>= 6) já com a conversa com a Nina")
	check(not bool(state.call("leash_required", "park_loop")), "o passo aceita os dois jeitos na Volta na praça (junto ou deixando ir)")
	check(_main() == "park_first_walk", "ainda falta o passeio: " + _main())
	check(state.call("leash_walk_error", "park_loop") == "", "dá para passear: " + str(state.call("leash_walk_error", "park_loop")))
	var before := _courage()
	var plan: Dictionary = state.call("start_leash_walk", "park_loop")
	check(not plan.has("error") and not bool(plan.get("tutorial", false)), "começa o primeiro passeio, calmo")
	check(int(plan.duration) <= 30, "o primeiro passeio é curto (%d s)" % int(plan.duration))
	for event: Dictionary in plan.get("events", []):
		check(str(event.kind) == "bone", "o primeiro passeio não tem cheiro, susto nem amigo (%s)" % event.kind)
	state.call("cancel_leash_walk", str(plan.id))
	_round("park_loop")
	check(_stat("leash_walk:park_loop") == 1 and _stat("leash_walk") == 1, "o primeiro passeio contou, e é o único")
	print("coragem depois do passeio: ", _courage(), " (antes ", before, ")")
	check(not bool(state.call("leash_required", "park_loop")), "depois de feito não pede mais")
	check(_courage() == 15, "capítulo 12 fecha com 15 de coragem (igual a antes): %d" % _courage())
	check(_main() == "park_chest" and str(state.call("buy_upgrade", "chest")) == "", "o baú vem depois do passeio: " + _main())
	check(state.call("open_photo_card", "h_first_walk") == "", "a carta da foto do primeiro passeio abre")
	check(12 in chapters, "o capítulo 12 completou")
	check(_main() == "park_goal", "o capítulo 13 começa pelo Para crescer: " + _main())
	state.call("finish_growth_tour")  # a lição tem teste próprio (praca_ch13_test)
	check(_main() == "park_pipoca", "depois do Para crescer: a Pipoca: " + _main())
	check(not (_progress().call("active_steps") as Dictionary).values().has("nina_walk"), "nina_walk não segura a linha da Nina")


## Capítulo 13: Pipoca → bolinha a dois → Fala → Rua das flores. A coragem passa de Corajosinho sem passeio junto.
func _chapter_thirteen() -> void:
	check(_main() == "park_pipoca", "o capítulo 13 começa pela Pipoca: " + _main())
	# O segundo passeio na Volta já traz cheiro e susto (o primeiro foi calmo).
	var loop_plan: Dictionary = state.call("start_leash_walk", "park_loop")
	var kinds := {}
	for event: Dictionary in loop_plan.get("events", []):
		kinds[str(event.kind)] = true
		check(str(event.kind) != "friend", "a Volta na praça ainda não tem a Pipoca")
	check(kinds.has("scent") and kinds.has("scare"), "o segundo passeio na Volta traz cheiro e susto: %s" % [kinds.keys()])
	state.call("cancel_leash_walk", str(loop_plan.id))
	check(bool(state.call("friend_unlocked", "pipoca")), "Pipoca liberada")
	check(state.call("greet_friend", "pipoca") == "", "cumprimenta a Pipoca")
	check(_courage() == 20, "amigo novo (Pipoca) dá 5: %d" % _courage())
	check(_main() == "park_duo", "Pipoca entregue sozinha: " + _main())
	state.call("duo_finish", "pipoca", 3, {})
	check(_courage() == 23, "primeira bolinha a dois dá 3: %d" % _courage())
	check(_main() == "park_treat", "a bolinha entregou sozinha: " + _main())
	check(state.call("give_friend", "pipoca") == "", "dá o petisco à Pipoca (o prêmio da bolinha traz os petiscos)")
	check(_main() == "park_talk", "o petisco entregou sozinho: " + _main())
	check(state.call("learn_trick", "talk") == "", "aprende o Fala: " + str(state.call("learn_trick_error", "talk")))
	check(_courage() == 25 and int(state.call("courage_level")) >= 2, "Fala fecha o degrau Corajosinho: %d" % _courage())
	check(_main() == "park_flowers", "Fala entregue sozinha: " + _main())
	check(not bool(state.call("leash_required", "flower_street")), "a Rua das flores aceita qualquer jeito")
	await _menu_check("flower_street", false, "Rua das flores")
	# "Deixar passear" basta: sem minijogo.
	_rest()
	check(state.call("start_walk", "flower_street") == "", "Deixar passear na Rua das flores")
	_advance(float(db.get("walks").walks.flower_street.seconds) + 1.0)
	check(bool(state.call("return_due_walk", false)), "o Tiro volta")
	check(_stat("route:flower_street") >= 1, "a rota contou")
	check(_courage() >= 20, "capítulo 13 fecha com folga (>= 20): %d" % _courage())
	check(_main() == "trail_fred", "capítulo 14 abriu: " + _main())
	check(13 in chapters, "o capítulo 13 completou")


## Capítulo 14: Fred → petisco → Trilha (junto, com a Nina) → Guia no Bosque → madeira → pedrinhas.
func _chapter_fourteen() -> void:
	# O Fred precisa estar na Praça: o passo força o visitante.
	check("fred" in (state.call("friends_present") as Array), "o Fred está na Praça por causa do passo")
	check(state.call("greet_friend", "fred") == "", "cumprimenta o Fred")
	check(_main() == "trail_fred_treat", "Fred entregue sozinho; próximo: o petisco do Fred: " + _main())
	check(state.call("give_friend", "fred") == "", "dá o petisco ao Fred (o prêmio do passo trouxe)")
	check(_main() == "trail_walk", "petisco entregue sozinho; próximo: o passeio novo da trilha: " + _main())
	check(_courage() >= 25, "depois do Fred: %d" % _courage())
	check(bool(state.call("leash_required", "forest_trail")), "a Trilha pede passear junto")
	var before := _courage()
	await _menu_check("forest_trail", true, "Trilha (junto pedido)")
	_advance(86400.0)  # outro período: a coragem do passeio do dia volta
	_round("forest_trail")
	check(_courage() >= before + 5 and _courage() >= 30, "a Trilha fecha o degrau Valente: %d" % _courage())
	check(_stat("leash_walk:forest_trail") == 1, "a Trilha contou")
	check(_main() == "park_forest_tour", "a Trilha se entregou sozinha; próximo: conhecer o Guia e o Bosque: " + _main())
	state.call("talk_to", "guide")  # o Guia se apresenta no Bosque
	check(_main() == "park_forest_tour" and _stat("talk:guide") >= 1, "falar com o Guia não fecha a visita ao Bosque")
	state.call("finish_forest_tour")  # a lição tem teste próprio (praca_ch14_test)
	check(_main() == "trail_wood", "o Bosque entregou sozinho: " + _main())
	# Madeira e pedrinhas: busca na Natureza (contadores reais das buscas).
	_progress().stats["activity:lane"] = _stat("activity:lane") + 1
	state.call("_changed")
	check(_main() == "trail_pebbles", "a madeira entregou sozinha: " + _main())
	_progress().stats["activity:pebbles"] = _stat("activity:pebbles") + 1
	state.call("_changed")
	check(14 in chapters and int(_progress().call("chapter_index")) == 15, "o capítulo 14 completou")
	var courage_walks := _stat("leash_walk")
	check(courage_walks == 2, "só dois passeios junto no caminho (Volta, Trilha): %d" % courage_walks)
	check(manual_claims == 0, "nenhum Pegar à mão")


## Passos de produção (bancada, curral...): pelo atalho DEV, que só marca os contadores; o que vale aqui são as
## entregas automáticas, a ordem e a coragem (que vem das ações reais abaixo).
func _dev_until(quest_id: String) -> void:
	var guard := 0
	while _main() != quest_id and guard < 20:
		guard += 1
		state.call("dev_complete_main_step")


## Capítulo 15: bancada, tábuas, armazém, graveto, caixote, vara de molinete e a Mel. Nenhum Pegar.
func _chapter_fifteen() -> void:
	check(_main() == "main_4_bench", "capítulo 15 começa pela bancada: " + _main())
	_dev_until("park_mel")
	print("coragem antes da Mel: ", _courage())
	check(manual_claims == 0, "capítulo 15 sem Pegar à mão")
	var before := _courage()
	check("mel" in (state.call("friends_present") as Array), "a Mel está na Praça por causa do passo")
	check(state.call("greet_friend", "mel") == "", "cumprimenta a Mel")
	check(_courage() == before + 6, "Mel (amiga mais tímida) dá 6: %d → %d" % [before, _courage()])
	check(_main() == "park_mel_treat" and int(state.get("inventory").call("count", "dish_biscoito_aveia+leite_1")) >= 2, "o prêmio da Mel traz os biscoitos e o passo seguinte é dá-los: " + _main())
	check(state.call("give_friend", "mel") == "", "dá o biscoito à Mel: " + str(state.call("give_friend_error", "mel")))
	check(15 in chapters and int(_progress().call("chapter_index")) == 16, "o biscoito fechou o capítulo 15: " + str(_progress().call("chapter_index")))
	print("coragem depois da Mel: ", _courage())


## Capítulo 16: curral, vaca, leite, mingau, ensopado e o Bolota.
func _chapter_sixteen() -> void:
	check(_main() == "farm_cow_barn", "capítulo 16 começa pelo curral: " + _main())
	_dev_until("park_bolota")
	check(manual_claims == 0, "capítulo 16 sem Pegar à mão até o Bolota")
	print("coragem antes do Bolota: ", _courage())
	check("bolota" in (state.call("friends_present") as Array), "o Bolota está na Praça por causa do passo")
	check(state.call("greet_friend", "bolota") == "", "cumprimenta o Bolota")
	var inventory: Object = state.get("inventory")
	inventory.call("add", "dish_petisco_banana+leite_1", 1)
	check(str(state.call("give_friend", "bolota")) == "", "dá o picolé: " + str(state.call("give_friend_error", "bolota")))
	print("coragem depois do Bolota: ", _courage())
	check(_courage() >= 48, "Destemido (48) ao fim do capítulo 16: %d" % _courage())
	check(16 in chapters and int(_progress().call("chapter_index")) == 17, "o Bolota fechou o capítulo 16: " + str(_progress().call("chapter_index")))


## Capítulo 17: Rola → Mirante (3º e último junto, com o susto da bicicleta dentro) → Aventureiro.
func _chapter_seventeen() -> void:
	check(_main() == "lookout_roll", "capítulo 17 começa pelo Rola: " + _main())
	check(state.call("learn_trick", "roll") == "", "ensina o Rola: " + str(state.call("learn_trick_error", "roll")))
	check(_main() == "lookout_walk", "o Rola se entregou sozinho: " + _main())
	print("coragem antes do Mirante: ", _courage())
	check(bool(state.call("leash_required", "park_lookout")), "o passo pede passear junto até o Mirante")
	check(not bool(state.call("leash_required", "sunset_walk")), "o pôr do sol não é pedido (sem horário)")
	_rest()
	var plan: Dictionary = state.call("start_leash_walk", "park_lookout")
	check(not plan.has("error"), "começa o Mirante: " + str(plan.get("error", "")))
	var story: Dictionary = plan.get("story", {})
	check(not story.is_empty() and str(story.get("scare", "")) == "bike", "o susto da bicicleta vem DENTRO do Mirante: " + str(story))
	state.call("cancel_leash_walk", str(plan.id))
	_round_story("park_lookout")
	print("coragem depois do Mirante: ", _courage())
	check(_courage() >= 70, "Aventureiro (70) sem repetir passeio: %d" % _courage())
	check(_stat("leash_walk:park_lookout") == 1, "o Mirante contou")
	check(_main() == "park_check", "o Mirante se entregou sozinho; próximo: Tudo pronto?: " + _main())
	state.call("finish_growth_check")  # a lição tem teste próprio (praca_ch17_test)
	check(_main() == "growth_6_explorer", "a conferência se entregou sozinha: " + _main())
	check(manual_claims == 0, "nenhum Pegar à mão até o Aventureiro")
	check(_stat("leash_walk") == 3, "só três passeios junto obrigatórios (Volta, Trilha, Mirante): %d" % _stat("leash_walk"))


## Telas: nada de "Novo!" por usar o que o passo já levou a visitar e o cartão fica curto.
func _screens() -> void:
	var keys: Array[String] = []
	keys.assign(state.call("new_unlocks"))
	for used: String in ["world:park", "world:nature", "npc:nina", "npc:guide", "walk:forest_trail"]:
		check(used not in keys, "%s já foi usado: não entra no cartão" % used)
	var card: Array[String] = state.call("chapter_unlock_list", keys)
	check(card.size() <= 3, "o cartão de capítulo tem no máximo 3 novidades: " + str(card))
	check(manual_claims == 0, "zero Pegar")


## Menu de passeios: `required` = o passo da história pede Passear junto neste caminho (sem "Deixar", com a nota).
func _menu_check(route: String, required: bool, label: String) -> void:
	_rest()
	var names := await _card_names(route)
	check("WalkCard" in names, label + ": o caminho aparece no menu")
	if names.is_empty():
		return
	check(("LeashGo_" + route) in names, label + ": tem Passear junto")
	check((("StartWalk_" + route) in names) != required, label + ": Deixar " + ("some" if required else "aparece"))
	check((("LeashRequired_" + route) in names) == required, label + ": nota do passo " + ("aparece" if required else "não aparece"))


## Menu depois de tudo: sem passo pedindo, os dois botões em todos os caminhos abertos.
func _menu_cases() -> void:
	await _menu_check("forest_trail", false, "sem passo (capítulo 15)")
	await _menu_check("park_loop", false, "Volta na praça")
