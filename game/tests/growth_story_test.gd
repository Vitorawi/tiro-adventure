extends SceneTree
## Etapa 11 do plano Tiro: a história é conduzida pelo crescimento.
## Capítulo só abre depois da missão `growth_*`, objetivo reconhecido (inclusive se ele já cresceu),
## pares shared_with, saves de exemplo, liberações por fase e falas sem palavras proibidas.

const FORBIDDEN: Array[String] = ["Recolher", "Coletar", "Conclua:", " · Conclua", "Nv ", "Máx.", "capítulo %d", "x0", "Produzir"]
const GROWTH_QUESTS := {
	"growth_1_puppy": ["puppy", 1, 160],
	"growth_3_teething": ["teething", 11, 20],
	"growth_6_explorer": ["explorer", 17, 40],
	"growth_9_young": ["young", 22, 40],
	"growth_12_adult": ["adult", 25, 40],
}

var state: Node
var db: Node
var failures := 0


func _initialize() -> void:
	_run.call_deferred()
	create_timer(170).timeout.connect(func() -> void:
		print("GROWTH STORY TEST: TEMPO ESGOTADO")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("História do Tiro: " + message)


func _fresh(phase: String = "newborn") -> void:
	state.reset()
	state.growth.phase = phase


func _reload() -> void:
	state.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	state.set_script(load("res://tests/friend_clock.gd"))
	state.test_time = 1791936000.0
	_data()
	_chapter_one()
	_first_growth_care()
	_recognized()
	_pairs()
	_samples()
	_walks_before_nature()
	_unlocks()
	_task_help()
	_texts()
	print("GROWTH STORY TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


## Praça e mata (etapa 03): o capítulo 12 abre pela coleira; a Praça abre no primeiro Passear junto,
## a Natureza pela trilha e a Vila só no capítulo 18.
func _walks_before_nature() -> void:
	_fresh("teething")
	for id: String in db.quests:
		var quest: Dictionary = db.quests[id]
		if quest.get("kind", "") == "main" and int(quest.get("chapter", 0)) <= 11:
			state.progress.claimed_quests[id] = true
	state._changed()
	check(state.progress.chapter_index() == 12 and state.progress.current_main_quest() == "park_leash", "o capítulo 12 abre pela coleira")
	check(state.requirement_error(db.worlds.park.requirements) != "" and state.requirement_error(db.worlds.village.requirements) != "" and state.requirement_error(db.worlds.nature.requirements) != "", "Praça, Vila e Natureza fechadas no começo do capítulo 12")
	state.progress.claimed_quests["park_leash"] = true
	state._changed()
	check(state.requirement_error(db.worlds.park.requirements) != "", "a coleira sozinha não abre a Praça: falta a ida a pé")
	state.finish_leash_training()
	check(state.requirement_error(db.worlds.park.requirements) == "" and state.requirement_error(db.worlds.village.requirements) != "", "Praça abre com a coleira e a ida a pé; a Vila espera o capítulo 18")
	check(state.requirement_error(db.worlds.nature.requirements) != "" and not state.progress.npc_visible("guide"), "Natureza e Guia aguardam a trilha")
	check(state.progress.current_main_quest() == "park_tour", "a Praça pede o passeio guiado antes da Nina")
	state.finish_park_tour()
	check(state.progress.displayed_main_quest() == "nina_meet", "principal apresenta a Nina")
	state.talk_to("nina")
	check(state.progress.claimed_quests.has("nina_meet"), "conhece a Nina (entrega sozinha)")
	check(state.progress.current_main_quest() == "park_first_walk", "a história segue para o primeiro passeio")
	check(state.start_walk("park_loop") == "", "primeiro passeio não exige Natureza")
	state.test_time += float(db.walks.walks.park_loop.seconds) + 1.0
	check(state.return_due_walk(false), "Tiro volta do passeio")
	state.claim_walk_baggage()
	check(state.inventory.count("stick") >= 2, "passeio garante os gravetos sem madeira da Natureza")
	check(state.progress.claimed_quests.has("nina_walk"), "o passo da Nina aceita os dois jeitos: deixar passear também entrega")
	# O baú vem antes da foto (24/12/2026): os 2 gravetos dele são o prêmio do primeiro passeio, que espera o toque.
	check(state.progress.current_main_quest() == "park_chest" and state.prize_waiting("quest:nina_walk"), "depois do passeio vem o baú (%s)" % state.progress.current_main_quest())
	state.take_prizes()
	check(state.buy_upgrade("chest") == "" and state.progress.current_main_quest() == "park_photo", "o prêmio do passeio monta o baú; a foto é a próxima (%s)" % state.progress.current_main_quest())
	check(state.open_photo_card("h_first_walk") == "" and state.progress.current_main_quest() == "park_goal", "a foto fecha o capítulo; a história segue para o Para crescer")
	state.progress.stats["leash_walk:forest_trail"] = 1
	state._changed()
	check(state.requirement_error(db.worlds.nature.requirements) == "", "a trilha abre a Natureza")


func _data() -> void:
	check(db.quests.size() == 206, "206 entradas no catálogo (Praça e mata): %d" % db.quests.size())
	var mains := 0
	for id: String in db.quests:
		if db.quests[id].get("kind", "") == "main":
			mains += 1
	check(mains == 120, "120 missões principais (Praça e mata): %d" % mains)
	for id: String in GROWTH_QUESTS:
		var quest: Dictionary = db.quests[id]
		var rule: Array = GROWTH_QUESTS[id]
		check(quest.goals.any(func(g: Dictionary) -> bool: return g.type == "growth" and g.key == rule[0]), id + ": objetivo growth " + str(rule[0]))
		check(int(quest.chapter) == rule[1] and int(quest.order) == rule[2], id + ": capítulo/ordem")
		check((quest.rewards as Dictionary).is_empty(), id + ": sem prêmio extra (o presente vem da fase)")
		var last: String = str(state.progress.main_quests(int(quest.chapter)).back())
		# O Filhotinho é o passo 7 do Ato 1 (capítulo 1, depois vêm a foto e o Ato 2 com a vovó).
		var expected_last := id  # o Filhotinho voltou a fechar o capítulo 1
		check(last == expected_last, id + ": é o último passo do capítulo (último = %s)" % last)
	check(db.quests.teeth_3_ring.goals.any(func(g: Dictionary) -> bool: return g.type == "week_delivered"), "Dentinhos pede a entrega do mordedor")
	check(db.quests.explorer_6_eggs.shared_with == "main_9_eggs" and int(db.quests.explorer_6_eggs.order) == 45, "explorer_6_eggs orienta os ovos")
	check(db.quests.young_9_milk.shared_with == "main_9_flour" and int(db.quests.young_9_milk.order) == 35, "young_9_milk orienta o moinho")
	var shampoo: Dictionary = db.quests.young_8_shampoo
	check(int(shampoo.order) == 40 and int(shampoo.chapter) == 21 and shampoo.goals[0].key == "shampoo_bath" and int(shampoo.goals[0].target) == 1, "young_8_shampoo: 1 banho com xampu")
	check(db.growth.phases.size() == 6, "seis fases")
	check(str(state.growth_info().phase) == "newborn", "começa recém-chegado")


## Save novo: o Ato 1 inteiro (oito passos) vem antes do Sítio, e o capítulo 2 só abre no fim do capítulo 1.
func _chapter_one() -> void:
	_fresh()
	var ids: Array = state.progress.main_quests(1)
	check(ids.size() == 13 and ids.front() == "welcome" and ids.back() == "growth_1_puppy", "a caixa abre e o Filhotinho fecha o primeiro capítulo")
	check(ids.slice(0, 5) == ["welcome", "lais_feed", "lais_bath", "lais_play", "lais_bed"], "os passos em casa abrem o capítulo")
	state.dev_complete_quest("lais_growth")
	check(state.progress.chapter_index() == 1 and state.progress.current_main_quest() == "growth_1_puppy", "a papinha caseira e a lição antecedem o primeiro crescimento")
	check(state.quest_error("growth_1_puppy") != "", "sem crescer não conclui")
	state.growth.phase = "puppy"
	check(state.goal_value(db.quests.growth_1_puppy.goals[0]) == 1, "fase alcançada cumpre o objetivo")
	var places: Script = load("res://scripts/ui/places.gd")
	check((places.call("goal_target", db.quests.growth_1_puppy.goals[0]) as Dictionary).has("growth"), "Ir abre o crescimento")
	check(state.claim_quest("growth_1_puppy") == "", "recebe o passo Filhotinho")
	check(state.progress.chapter_index() == 2 and state.progress.current_main_quest() == "week_market", "o capítulo 2 abre no fim do capítulo 1, pela banca")
	check(state.quest_unlocked("week_market"), "o capítulo seguinte abre na hora, sem esperar o dia")


func _first_growth_care() -> void:
	_fresh()
	check(state.requirement_error(db.worlds.farm.requirements) == "", "Sítio disponível já na chegada")
	check(state.requirement_error(db.worlds.house.places.door.get("requirements", {})) == "", "a porta da Casa leva ao Sítio")
	check(state.progress.npc_visible("bloblo"), "a vovó está no Sítio no dia 1")
	check(state.accessible_plots() == 2 and state.plant_error(0, "carrot") == "", "dois canteiros emprestados")
	var help: Script = load("res://scripts/ui/task_help.gd")
	state.growth.phase = "puppy"  # a lista de pratos é a do Dentinhos
	var dishes: Dictionary = help.describe("growth_req", "dishes")
	check("pratos diferentes" in str(dishes.detail) and dishes.target.get("place", "") == "stove", "o painel explica os pratos e leva ao fogão")


## Cada `growth_*` é reconhecida quando a fase chega, inclusive se ele já cresceu antes de a missão ficar ativa.
func _recognized() -> void:
	for id: String in GROWTH_QUESTS:
		var phase: String = GROWTH_QUESTS[id][0]
		var goal: Dictionary = db.quests[id].goals.back()
		_fresh()
		var ids: Array = state.progress.main_quests(int(db.quests[id].chapter))
		var before: String = str(ids[ids.find(id) - 1]) if ids.find(id) > 0 else ""
		if before == "":
			before = "lais_bed"
		state.dev_complete_quest(before)
		if int(db.quests[id].chapter) <= 11: state.dev_week_goto(int(db.quests[id].chapter) + 1)
		if id == "growth_3_teething": state.progress.count("week_farewell", 1)
		# A fase da missão anterior (dev_complete_quest já a colocou); volta para a anterior à desta.
		var index: int = state.growth.phase_index(phase)
		state.growth.phase = db.growth.phases[index - 1].id
		check(state.progress.current_main_quest() == id, id + ": é a missão atual")
		check(state.goal_value(goal) == 0 and state.quest_error(id) != "", id + ": ainda não")
		state.growth.phase = phase
		check(state.goal_value(goal) == 1 and state.quest_error(id) == "", id + ": reconhecida ao chegar a fase")
		# Crescer antes de a missão estar ativa também vale (uma fase além).
		_fresh()
		state.dev_complete_quest(before)
		if int(db.quests[id].chapter) <= 11: state.dev_week_goto(int(db.quests[id].chapter) + 1)
		if id == "growth_3_teething": state.progress.count("week_farewell", 1)
		if index + 1 < db.growth.phases.size():
			state.growth.phase = db.growth.phases[index + 1].id
			check(state.goal_value(goal) == 1, id + ": fase além também cumpre")
		_reload()
		check(state.progress.current_main_quest() == id or state.progress.claimed_quests.has(id), id + ": sobrevive ao save")


## Pares shared_with: entrega e prêmio uma vez, só na missão do personagem.
func _pairs() -> void:
	# Ovos e farinha da vovó.
	_fresh("explorer")
	state.dev_complete_quest("main_5_bricks")
	check(state.progress.current_main_quest() == "explorer_6_eggs", "depois dos tijolos vem a ração com ovo (o ensopado agora é do capítulo 16)")
	state.dev_complete_quest("main_9_coop")
	state.progress.count("produce:egg", 2)
	var coins: int = state.coins
	check(state.claim_quest("main_9_eggs") == "", "vovó recebe os ovos")
	state.open_chapter_box()  # o prêmio do capítulo agora sai da caixinha
	check(state.progress.claimed_quests.has("explorer_6_eggs") and state.coins - coins == 35 + int(db.progression.chapters[18].rewards.coins), "ovos: 35 moedas + prêmio do capítulo 19, uma vez")
	check(state.progress.current_main_quest() == "market_day", "ovos feitos: o capítulo 19 termina (o crescer do Aventureiro é do capítulo 17)")
	_fresh("explorer")
	state.dev_complete_quest("atelier_open")
	check(state.progress.current_main_quest() == "young_9_milk", "depois do ateliê vem o mingau")
	state.dev_complete_quest("main_9_cows")
	state.dev_complete_quest("bloblo_milk")
	state.progress.count("produce:flour", 2)
	state.progress.owned["mill"] = true
	coins = state.coins
	check(state.claim_quest("main_9_flour") == "", "vovó recebe a farinha")
	check(state.progress.claimed_quests.has("young_9_milk") and state.coins - coins == 45, "farinha: 45 moedas, uma vez")
	check(state.progress.current_main_quest() == "lais_shiny_coat", "mingau feito: vem o pelo brilhante")
	state.dev_complete_quest("lais_shiny_coat")
	check(state.progress.current_main_quest() == "growth_9_young", "pelo brilhante feito: agora é crescer")
	# Banho de ervas (capítulo 8): objetivo comum, conta o xampu.
	_fresh("explorer")
	state.dev_complete_quest("main_7_greenhouse")
	check(state.progress.current_main_quest() == "young_8_shampoo", "depois da estufa vem o banho de ervas")
	check(state.quest_error("young_8_shampoo") != "", "sem banho não conclui")
	state.inventory.add("herb_shampoo", 1)
	state.bathe(true)
	check(state.quest_error("young_8_shampoo") == "", "um banho com xampu conclui")


## Saves de exemplo nos capítulos 2, 5, 8 e 11 entram na fase certa com a próxima missão certa.
func _samples() -> void:
	var cases := [
		[6, "puppy", "week_bridge"],
		[13, "teething", "park_goal"],
		[16, "teething", "farm_cow_barn"],
		[18, "explorer", "lais_village"],
		[24, "young", "community_11_garden"],
	]
	for entry: Array in cases:
		_fresh()
		state.dev_jump_to_chapter(int(entry[0]) - 1)
		check(state.progress.chapter_index() == int(entry[0]), "capítulo %d aberto" % int(entry[0]))
		check(state.growth.phase == entry[1], "capítulo %d: fase %s (veio %s)" % [int(entry[0]), entry[1], state.growth.phase])
		check(state.progress.current_main_quest() == entry[2], "capítulo %d: próxima missão %s (veio %s)" % [int(entry[0]), entry[2], state.progress.current_main_quest()])
		_reload()
		check(state.growth.phase == entry[1] and state.progress.current_main_quest() == entry[2], "capítulo %d sobrevive ao save" % int(entry[0]))
		check(str(state.growth_info().phase) == entry[1], "painel de crescimento na fase " + str(entry[1]))
	# Capítulo 12: o último passo é crescer; o final vem depois.
	_fresh()
	state.dev_jump_to_chapter(24)
	state.dev_complete_quest("community_12_memory")
	check(state.growth.phase == "young" and state.progress.current_main_quest() == "growth_12_adult", "festa feita: falta o Azul e Dourado")
	state.growth.phase = "adult"
	check(state.claim_quest("growth_12_adult") == "", "pega a última missão")
	check(state.progress.chapter_index() == db.progression.chapters.size() + 1, "história concluída")
	check(str(db.progression.final_chapter.description).contains("Guardião do Vale"), "capítulo final com a fala nova")


## Truques e passeios longos travam com "Quando ele for …".
func _unlocks() -> void:
	_fresh("newborn")
	state.dev_complete_quest("nina_pipoca")
	state.growth.phase = "newborn"  # o atalho dev também faz o Tiro crescer junto da história
	state.dev_add_courage(500)  # Praça e mata: truques e passeios também pedem Coragem; aqui só a fase conta
	var expect := {"talk": "Dentinhos", "jump": "Aventureiro", "spin": "Mocinho"}
	for trick: String in expect:
		check(state.trick_available_error(trick) == "Quando ele for " + expect[trick], "truque %s: %s (veio %s)" % [trick, expect[trick], state.trick_available_error(trick)])
	state.growth.phase = "teething"
	check(state.trick_available_error("talk") == "", "dentinhos libera Fala com a Nina")
	state.growth.phase = "explorer"
	check(state.trick_available_error("jump") == "", "aventureiro libera pula (Rola pede Coragem, não fase: Praça e mata)")
	check(state.trick_available_error("spin") == "Quando ele for Mocinho", "gira ainda trava")
	state.growth.phase = "young"
	check(state.trick_available_error("spin") == "", "mocinho libera gira")
	var walk_phase := {"creek_walk": ["explorer", "Aventureiro"], "bird_clearing": ["young", "Mocinho"], "hill_view": ["adult", "Azul e Dourado"]}
	for id: String in ["creek_walk", "bird_clearing", "hill_view"]:
		_fresh("teething")
		state.dev_unlock_everything()
		state.growth.phase = "teething"
		state.progress.stats["walk"] = 99
		state.dev_add_courage(500)
		check(state.walk_lock_error(id) == "Quando ele for " + walk_phase[id][1], "passeio %s trava (veio %s)" % [id, state.walk_lock_error(id)])
		state.growth.phase = walk_phase[id][0]
		check(state.walk_lock_error(id) == "", "passeio %s abre na fase (veio %s)" % [id, state.walk_lock_error(id)])
	check(db.progression.features.wishes.requirements.growth == "puppy", "Desejos só depois de filhotinho")
	_fresh("newborn")
	state.dev_complete_quest("lais_bed")
	check(not state.progress.feature_unlocked("wishes") or state.requirement_error(db.progression.features.wishes.requirements) != "", "Desejos esperam o Filhotinho")
	check(db.recipes.treat_box.requirements.growth == "explorer", "caixa de petiscos pelo Aventureiro")
	check(db.recipes.sew_topknot_bow.requirements.growth == "young", "lacinho pelo Mocinho")


## "Como fazer" do objetivo: mostra o que falta, cada item tocável.
func _task_help() -> void:
	var help: Script = load("res://scripts/ui/task_help.gd")
	_fresh("newborn")
	var data: Dictionary = help.call("describe", "growth", "puppy")
	check(data.title == "Filhotinho" and data.target.has("growth"), "descrição da fase aponta o painel")
	var ids: Array = (data.needs as Array).map(func(need: Dictionary) -> String: return str(need.id))
	check(ids == ["feed", "bath", "play", "bed", "home_mash"], "lista só o que falta no capítulo 1 (%s)" % str(ids))
	for need: Dictionary in data.needs:
		check(need.kind == "growth_req", "cada requisito é tocável (growth_req)")
		var detail: Dictionary = help.call("describe", need.kind, need.id, need.amount)
		check(not detail.is_empty() and detail.has("target"), "requisito %s abre o 'Como fazer'" % str(need.id))
	state.growth.phase = "puppy"
	check(str((help.call("describe", "growth", "puppy") as Dictionary).detail) == "Ele já cresceu!", "fase já alcançada")
	var goal_help: Dictionary = help.call("describe", "quest", "growth_3_teething")
	check(not goal_help.is_empty(), "descrição da missão de crescer")
	# Requisito `growth` também vira passo no "Como fazer" de um truque/passeio.
	var needs: Array = help.call("_requirements", {"growth": "explorer"})
	check(needs.size() == 1 and needs[0].kind == "growth", "requisito growth vira passo")


## Falas novas sem palavras proibidas; uma ideia, curtas.
func _texts() -> void:
	var texts: Array[String] = []
	for id: String in db.quests:
		var quest: Dictionary = db.quests[id]
		if quest.get("kind", "") == "main":
			texts.append(str(quest.get("dialogue", "")))
			texts.append(str(quest.get("name", "")))
			for goal: Dictionary in quest.goals:
				texts.append(str(goal.get("label", "")))
	texts.append(str(db.progression.final_chapter.description))
	for text: String in texts:
		for word: String in FORBIDDEN:
			check(not word in text, "palavra proibida '%s': %s" % [word, text])
		check(text.length() <= 175, "fala curta (%d): %s" % [text.length(), text])
	check(str(db.quests.community_12_memory.dialogue).contains("Smoky"), "homenagem à Smoky")
	for id: String in ["welcome", "lais_feed", "lais_bath", "lais_play", "lais_bed"]:
		check(str(db.quests[id].dialogue) != "", id + ": fala")
	check(str(db.week_story.arrival.lines[0].text).contains("caixinha"), "a Laís conta da caixinha")
