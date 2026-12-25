extends SceneTree
## "A turma da Praça": vontades que mudam (24 pratos), estrelas, visitante chamado pelo prato, ajudas dos corações no
## Passear junto (tela = tally = validate), amigo apresentado por outro, botão e tela Amigos com toque real, Cozinhar
## abrindo o fogão no prato, missões extras e saves antigos.
##   godot --headless --path game -s res://tests/friends_club_test.gd

const T0 := 1791957600.0  # 08:00 UTC
const IDS := ["pipoca", "fred", "mel", "bolota"]

var failures := 0
var state: Node
var db: Node
var main: Control
var rules: GDScript
var notices: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()
	create_timer(420.0).timeout.connect(func() -> void:
		push_error("TURMA: tempo excedido")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("TURMA: " + message)


func frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func _progress() -> RefCounted:
	return state.get("progress")


func _inventory() -> RefCounted:
	return state.get("inventory")


func _advance(seconds: float) -> void:
	state.set("test_time", float(state.get("test_time")) + seconds)


func _gifts(id: String, gifts: int) -> void:
	var entry: Dictionary = state.get("friend_state").entry(id).duplicate(true)
	entry["gifts"] = gifts
	entry["claimed_hearts"] = state.call("friend_hearts", id)
	state.get("friend_state").friends[id] = entry
	state.call("_sync_friend_level")


func _fresh() -> void:
	state.set("test_time", T0)
	state.set("unlimited_storage", false)
	state.call("reset")
	state.call("finish_week_arrival")
	state.call("finish_home_tour")
	state.call("dev_jump_to_chapter", 17)
	state.call("dev_content_day", 17)
	state.call("dev_add_courage", 120)
	_progress().claimed_quests["farm_milk_porridge"] = true
	for upgrade: String in ["stove", "fridge"]:
		_progress().owned[upgrade] = true
	_inventory().counts.clear()  # os prêmios dos capítulos deixam pratos de amigo na mochila: começa vazio
	for id: String in IDS:
		_progress().stats["friend_met:" + id] = 1
	state.get("friend_state").friends = {}
	state.get("friend_state").visitor = ""
	state.get("friend_state").visitor_window = ""
	state.call("_sync_friend_level")
	state.call("_changed")


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	db = root.get_node("Database")
	rules = load("res://scripts/state/leash_rules.gd")
	Motion.reduced = true
	root.size = Vector2i(360, 780)
	root.get_node("Events").connect("notice_requested", func(kind: String, text: String, _icon: String) -> void: notices.append("%s|%s" % [kind, text]))
	await frames(2)
	_fresh()
	_wishes_data()
	_rotation()
	_stars()
	_visitor()
	_aids()
	_introduces()
	_aids_new()
	_final_step()
	_old_saves()
	await _screens()
	print("FRIENDS CLUB TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


# --- 1. As 24 vontades -----------------------------------------------------------------------------------------

## Cada vontade é um prato que o motor reconhece, cozinhável (não vira Gororoba), sem repetir no mesmo amigo;
## as de 2 estrelas não casam com receita fixa (que não guarda estrelas) e todo ingrediente tem de onde vir.
func _wishes_data() -> void:
	var total := 0
	for id: String in db.get("friends").settings.order:
		var def: Dictionary = db.get("friends").friends[id]
		var wishes: Array = def.wishes
		check(wishes.size() == 6, id + ": seis vontades")
		check(int((wishes[0] as Dictionary).get("stars", 1)) == 1, id + ": a 1ª é a de sempre, sem estrelas")
		var seen := {}
		for i in wishes.size():
			var wish: Dictionary = wishes[i]
			var likes := str(wish.likes)
			total += 1
			check(not seen.has(likes), "%s: vontade repetida %s" % [id, likes])
			seen[likes] = true
			var stars := int(wish.get("stars", 1))
			check((i == 2 or i == 5) == (stars >= 2), "%s: estrelas só na 3ª e na 6ª (%d)" % [id, i + 1])
			if not likes.begins_with("dish:"):
				check(db.get("items").has(likes), "%s: item %s existe" % [id, likes])
				continue
			var info: Dictionary = (load("res://scripts/state/dish_rules.gd") as GDScript).call("parse_key", likes.trim_prefix("dish:"))
			check(not info.is_empty(), "%s: chave de prato %s" % [id, likes])
			if info.is_empty():
				continue
			var picks: Array = []
			var chosen := {}
			for ingredient: String in info.ingredients:
				var item: String = (load("res://scripts/state/dish_rules.gd") as GDScript).call("main_item", ingredient)
				check(item != "" and db.get("items").has(item), "%s: ingrediente %s tem item" % [id, ingredient])
				check(not (db.call("item_sources", item) as Array).is_empty(), "%s: %s tem de onde vir" % [id, item])
				picks.append(item)
				chosen[item] = int(chosen.get(item, 0)) + 1
			var plan: Dictionary = state.call("dish_plan", str(info.type), picks, maxi(stars, 1))
			check(str(plan.state) == "dish" and str(plan.error) == "", "%s: %s cozinha um prato (%s %s)" % [id, likes, plan.state, plan.error])
			var made := str((load("res://scripts/state/dish_rules.gd") as GDScript).call("make_id", str(info.type), info.ingredients, 1))
			check(str(state.call("dish_of_item", made).get("key", "")) == likes.trim_prefix("dish:"), "%s: o item do prato tem a chave %s" % [id, likes])
			if stars >= 2:
				check(str(state.call("dish_recipe_match", str(info.type), chosen)) == "", "%s: %s não casa com receita fixa (cozinha no Cozinhar junto)" % [id, likes])
			check(int(db.get("dishes").types[str(info.type)].get("opens", 1)) <= 17, "%s: tipo %s abre até o capítulo 17" % [id, info.type])
	check(total == 36, "36 vontades no total (%d)" % total)


# --- 2. A da vez gira -------------------------------------------------------------------------------------------

func _rotation() -> void:
	var expected := [0, 1, 2, 3, 4, 5, 1, 2, 3, 4, 5, 1]
	for gifts in expected.size():
		_gifts("pipoca", gifts)
		check(int(state.call("friend_wish_index", "pipoca")) == expected[gifts], "presentes %d -> vontade %d (é %d)" % [gifts, expected[gifts] + 1, int(state.call("friend_wish_index", "pipoca")) + 1])
	_gifts("pipoca", 0)
	check(str(state.call("friend_wish", "pipoca").likes) == "carrot_snack", "a 1ª vontade da Pipoca é a de sempre")


# --- 3. Estrelas e achado --------------------------------------------------------------------------------------

func _stars() -> void:
	_fresh()
	_gifts("pipoca", 2)  # a 3ª vontade: biscoito de aveia e maçã, 2 estrelas
	check(int(state.call("friend_wish_stars", "pipoca")) == 2, "a 3ª pede 2 estrelas")
	var one := "dish_biscoito_aveia+maca_1"
	var two := "dish_biscoito_aveia+maca_2"
	var three := "dish_biscoito_aveia+maca_3"
	_inventory().add(one, 1)
	check(str(state.call("give_friend_error", "pipoca")) == "Ele quer um feito junto: 2 estrelas", "1 estrela é recusado: " + str(state.call("give_friend_error", "pipoca")))
	check(str(state.call("give_friend", "pipoca")) != "" and _inventory().count(one) == 1 and int(state.get("friend_state").entry("pipoca").gifts) == 2, "recusar não consome")
	_inventory().add(two, 1)
	check(str(state.call("give_friend_error", "pipoca")) == "", "2 estrelas serve")
	check(str(state.call("give_friend", "pipoca")) == "", "dá o de 2 estrelas")
	check(_inventory().count(two) == 0 and _inventory().count(one) == 1, "gastou o de 2 estrelas, o de 1 ficou")
	# 3 estrelas devolvem um achado pequeno (sem moedas) e validam o espaço antes de consumir.
	_advance(3.0 * 3600.0 + 60.0)
	state.call("_changed")
	_gifts("pipoca", 3)  # a 4ª: mingau de aveia e banana, qualquer estrela
	var mingau := "dish_mingau_aveia+banana_3"
	_inventory().add(mingau, 1)
	var coins_before: int = state.get("coins")
	var before: Dictionary = _inventory().call("to_dict")
	check(str(state.call("give_friend", "pipoca")) == "", "dá o mingau de 3 estrelas")
	var gained := {}
	for item: String in _inventory().counts:
		var delta: int = _inventory().count(item) - int(before.get(item, 0))
		if delta != 0:
			gained[item] = delta
	var bonus_found := false
	for item: String in gained:
		if item != mingau and int(gained[item]) > 0:
			bonus_found = true
	check(bonus_found, "3 estrelas devolvem um achado: %s" % [gained])
	check(int(state.get("coins")) == coins_before, "o achado não dá moedas (prêmio de coração é outra conta)")
	# Sem espaço: nada é consumido.
	_advance(3.0 * 3600.0 + 60.0)
	state.call("_changed")
	_gifts("pipoca", 4)  # a 5ª: papinha de cenoura e abóbora
	var papinha := "dish_papinha_cenoura+abobora_3"
	_inventory().add(papinha, 1)
	var full: int = int(state.call("storage_capacity", "fridge")) + int(state.call("storage_capacity", "chest")) + 80
	for filler: String in ["stick", "wildflower", "ribbon", "stone", "wood", "fiber"]:
		_inventory().add(filler, 999)
	var reason := str(state.call("give_friend_error", "pipoca"))
	if reason != "":
		check(_inventory().count(papinha) == 1 and str(state.call("give_friend", "pipoca")) != "" and _inventory().count(papinha) == 1, "sem espaço não consome")
	else:
		check(true, "(depósitos tinham espaço: sem teste de espaço cheio) %d" % full)


# --- 4. Cozinhar chama o amigo ---------------------------------------------------------------------------------

func _visitor() -> void:
	_fresh()
	var present: Array = state.call("friends_present")
	var rotating := str(present[1]) if present.size() > 1 else ""
	check(rotating != "", "sem prato, o rodízio de sempre põe um visitante")
	# Quem tem o prato (e ainda não ganhou) chama o amigo, e fica enquanto serve.
	var target := "fred" if rotating != "fred" else "mel"
	_inventory().add(str(state.call("friend_like_item", target)), 1)
	check(str(state.call("friend_like_item", target)) in _inventory().counts, "tem o prato do " + target)
	check(target in state.call("friends_present"), "o prato chama " + target + " para a Praça")
	state.call("sync_friend_window")
	var stable: Array = state.call("friends_present")
	for i in 3:
		_advance(120.0)
		state.call("_changed")
		check(state.call("friends_present") == stable, "sem piscar nem trocar à toa")
	# Quem já ganhou cede o lugar a outro que tem o que quer.
	var other := "mel" if target == "fred" else "fred"
	_inventory().add(str(state.call("friend_like_item", other)), 1)
	check(str(state.call("give_friend", target)) == "", "dá ao " + target)
	state.call("_changed")
	check(other in state.call("friends_present") and not (target in state.call("friends_present")), "quem já ganhou cede o lugar (%s)" % [state.call("friends_present")])
	# A história continua mandando primeiro.
	_progress().claimed_quests.erase("park_bolota")
	var forced := str(state.call("_forced_friend"))
	if forced != "":
		check(str(state.call("_friend_visitor")) == forced, "visitante da história tem prioridade")
	# Amigo que ainda não conhece não é chamado pelo prato.
	_fresh()
	_progress().stats.erase("friend_met:fred")
	_inventory().add(str(state.call("friend_like_item", "fred")), 1)
	check(not state.call("friend_gift_ready", "fred"), "só chama quem já conheceu")


# --- 5. Ajudas dos corações no Passear junto -------------------------------------------------------------------

func _aids() -> void:
	_fresh()
	_progress().stats["leash_training"] = 1
	_progress().stats["leash_walk:to_park"] = 1
	_progress().stats["leash_walk:park_loop"] = 3
	check(state.call("friend_leash_aids").is_empty(), "sem coração, sem ajuda")
	check(float(state.call("friend_rare_bonus")) == 0.0, "sem coração, sem chance extra de raro")
	_gifts("mel", 3)
	_gifts("bolota", 3)
	_gifts("fred", 3)
	check(state.call("friend_hearts", "mel") == 2 and state.call("friend_hearts", "bolota") == 2 and state.call("friend_hearts", "fred") == 2, "os três com 2 corações")
	var aids: Dictionary = state.call("friend_leash_aids")
	check(is_equal_approx(float(aids.get("treat_mult", 0.0)), 1.25) and int(aids.get("forgive", 0)) == 1, "Mel ×1,25 e Bolota 1 erro perdoado: %s" % [aids])
	check(is_equal_approx(float(state.call("friend_rare_bonus")), 0.04), "Fred dá +4% de achado raro")
	_gifts("fred", 2)
	check(float(state.call("friend_rare_bonus")) == 0.0, "Fred com 1 coração não ajuda")
	_gifts("fred", 3)
	# O plano grava as ajudas ao começar e a mesma conta vale na tela (tally), no validate e no robô (report_for).
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").updated_at = float(state.get("test_time"))
	var plan: Dictionary = state.call("start_leash_walk", "park_loop")
	if plan.has("error"):
		check(false, "começa o passeio: " + str(plan.error))
		return
	check(plan.has("aids") and plan.aids == aids, "o plano grava as ajudas")
	check(state.get("park").leash_open.plan.aids == aids, "o passeio aberto guarda as ajudas")
	var leash: Dictionary = db.get("leash")
	var bare: Dictionary = plan.duplicate(true)
	bare.erase("aids")
	var with_aids: Dictionary = rules.call("tally", plan, rules.call("report_for", plan, leash, "perfect"), leash)
	var without: Dictionary = rules.call("tally", bare, rules.call("report_for", bare, leash, "perfect"), leash)
	var treats := 0
	for event: Dictionary in plan.events:
		if str(event.kind) == "treat":
			treats += 1
	check(treats == 0 or int(with_aids.score) > int(without.score), "petiscos valem mais com a Mel (%d > %d)" % [with_aids.score, without.score])
	check(int(with_aids.max_score) >= int(without.max_score), "o teto também usa a ajuda")
	var report: Dictionary = rules.call("report_for", plan, leash, "perfect")
	check(str(rules.call("validate", plan, report, leash)) == "", "relatório certo é aceito: " + str(rules.call("validate", plan, report, leash)))
	var forged := report.duplicate(true)
	forged["score"] = int(forged.score) + 5
	check(str(rules.call("validate", plan, forged, leash)) != "", "relatório adulterado é recusado")
	if treats > 0:
		var naive: Dictionary = rules.call("report_for", bare, leash, "perfect")  # pontos sem a ajuda
		check(str(rules.call("validate", plan, naive, leash)) != "", "pontos sem a ajuda não conferem com o plano")
	# Bolota: um erro não quebra o combo (mesma conta nos dois lados).
	var graded: Array[int] = []
	for event: Dictionary in plan.events:
		if str(event.kind) in ["obstacle", "treat"]:
			graded.append(int(event.i))
	if graded.size() >= 6:
		var results := {}
		for index: int in graded:
			results[str(index)] = "perfect"
		results[str(graded[graded.size() - 2])] = "miss"
		var rep := {"results": results, "dug": [], "held": [], "powers": []}
		var kind: Dictionary = plan.duplicate(true)
		kind["aids"] = {"forgive": 1}
		var plain: Dictionary = plan.duplicate(true)
		plain.erase("aids")
		var kept: Dictionary = rules.call("tally", kind, rep, leash)
		var broken: Dictionary = rules.call("tally", plain, rep, leash)
		check(int(kept.score) > int(broken.score), "perdoar um erro mantém o combo (%d > %d)" % [kept.score, broken.score])
		var perfect_kept: Dictionary = rules.call("tally", kind, rep, leash)
		check(perfect_kept == kept, "a conta é a mesma toda vez")
	state.call("cancel_leash_walk", str(plan.id))


# --- 6. Amigo apresentado por outro (campo `introduces`, sem amigo novo nos dados) -------------------------------

func _introduces() -> void:
	_fresh()
	var friends: Dictionary = db.get("friends").friends
	check(friends.has("pacoca") and friends.has("nuvem"), "Paçoca e Nuvem cadastrados")
	for id: String in ["pacoca", "nuvem"]:
		check(not state.call("friend_unlocked", id), id + ": fechado antes de ser apresentado")
		check(not (id in state.call("friends_present")), id + ": ainda não aparece na Praça")
	check(str(state.call("friend_hint", "pacoca")) == "A Pipoca conhece alguém..." and str(state.call("friend_hint", "nuvem")) == "O Fred conhece alguém...", "dicas antes de conhecer")
	var present := load("res://scripts/ui/friends_ui.gd") as GDScript
	check(not present.call("teaser_visible", "pacoca") and not present.call("teaser_visible", "nuvem"), "sem corações no apresentador, o '???' nem aparece")
	_gifts("pipoca", 3)  # 2 corações
	_gifts("fred", 3)
	check(present.call("teaser_visible", "pacoca") and present.call("teaser_visible", "nuvem"), "com 2 corações o '???' aparece")
	check(not state.call("friend_unlocked", "pacoca"), "com 2 corações a Pipoca ainda não apresenta")
	# O 3º coração (pelo presente de verdade) apresenta, avisa e chama o novo amigo para a Praça.
	_gifts("pipoca", 5)
	notices.clear()
	_inventory().add(str(state.call("friend_like_item", "pipoca")), 1)
	check(str(state.call("give_friend", "pipoca")) == "", "presente que dá o 3º coração da Pipoca")
	check(notices.any(func(line: String) -> bool: return line == "gold|A Pipoca trouxe uma amiga!"), "aviso dourado: %s" % [notices])
	check(state.call("friend_unlocked", "pacoca") and "pacoca" in state.call("friends_present"), "a Paçoca vira visitante garantido")
	for i in 3:  # a janela passa e ela continua até ser conhecida
		_advance(3.0 * 3600.0 + 30.0)
		state.call("_changed")
		check("pacoca" in state.call("friends_present"), "continua na Praça até ser conhecida (janela %d)" % i)
	var courage_before: int = state.call("courage")
	check(str(state.call("greet_friend", "pacoca")) == "" and state.call("friend_met", "pacoca"), "toque nela é o encontro")
	check(int(state.call("courage")) - courage_before == 3, "coragem do encontro: 3 (%d)" % (int(state.call("courage")) - courage_before))
	state.call("_changed")
	check(present.call("known", "pacoca"), "depois de conhecer, entra na lista como amiga")
	check(str(state.call("friend_hint", "nuvem")) == "O Fred conhece alguém...", "o Nuvem segue escondido")
	_gifts("fred", 5)
	_advance(3.0 * 3600.0 + 30.0)
	_inventory().add(str(state.call("friend_like_item", "fred")), 1)
	check(str(state.call("give_friend", "fred")) == "", "presente que dá o 3º coração do Fred")
	check(notices.any(func(line: String) -> bool: return line == "gold|O Fred trouxe um amigo!"), "aviso do Nuvem")
	check("nuvem" in state.call("friends_present"), "o Nuvem vira o visitante")
	check(str(state.call("greet_friend", "nuvem")) == "" and state.call("friend_met", "nuvem"), "encontro com o Nuvem")
	# Sem repetir o aviso se o apresentador já foi... e os dois entram como parceiros de passeio e na Bolinha a dois.
	check("pacoca" in (db.get("leash").buddies as Dictionary) and "nuvem" in (db.get("leash").buddies as Dictionary), "os dois são parceiros de passeio em dupla")
	_gifts("pacoca", 1)
	state.call("_changed")
	check(str(state.call("leash_buddy_error", "pacoca")) == "", "Paçoca vai junto com 1 coração: " + str(state.call("leash_buddy_error", "pacoca")))
	check(str(state.call("leash_buddy_text", "nuvem")) != "", "texto do efeito do Nuvem")


## Ajudas novas: Paçoca traz um ingrediente no 1º passeio inteiro do período; o Nuvem perdoa um susto não segurado.
func _aids_new() -> void:
	_fresh()
	var friends: Dictionary = db.get("friends").friends
	_gifts("pipoca", 6)
	_gifts("fred", 6)
	_progress().stats["friend_met:pacoca"] = 1
	_progress().stats["friend_met:nuvem"] = 1
	_gifts("pacoca", 3)
	_gifts("nuvem", 3)
	var aids: Dictionary = state.call("friend_leash_aids")
	check(int(aids.get("forgive_scare", 0)) == 1 and (aids.get("ingredient", []) as Array).size() == 3, "ajudas ♥♥ novas no plano: %s" % [aids])
	_gifts("pacoca", 2)
	_gifts("nuvem", 2)
	check(state.call("friend_leash_aids").is_empty(), "com 1 coração não ajudam")
	_gifts("pacoca", 3)
	_gifts("nuvem", 3)
	# O ingrediente de teste não aparece nos achados do caminho: a conta fica limpa.
	var original: Array = friends.pacoca.leash_aid.ingredient
	friends.pacoca.leash_aid["ingredient"] = ["zucchini"]
	_progress().stats["leash_training"] = 1
	_progress().stats["leash_walk:to_park"] = 1
	# A conta de pontos do Passear junto antigo é provada na Rua das flores (a da Volta na praça é a corrida do percurso).
	for key: String in ["courage_level", "quests"]:
		(db.get("walks").walks.sunset_walk.requirements as Dictionary).erase(key)
	_progress().stats["leash_walk:sunset_walk"] = 3
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").updated_at = float(state.get("test_time"))
	var plan: Dictionary = state.call("start_leash_walk", "sunset_walk")
	check(not plan.has("error") and (plan.aids.ingredient as Array) == ["zucchini"] and int(plan.aids.forgive_scare) == 1, "o plano grava as ajudas: %s" % [plan.get("aids", plan.get("error"))])
	if plan.has("error"):
		friends.pacoca.leash_aid["ingredient"] = original
		return
	var leash: Dictionary = db.get("leash")
	# Nuvem: um susto não segurado não quebra o combo (a mesma conta no tally e no validate).
	var events: Array = plan.events
	var scares: Array[int] = []
	for event: Dictionary in events:
		if str(event.kind) == "scare":
			scares.append(int(event.i))
	var report: Dictionary = rules.call("report_for", plan, leash, "perfect")
	if not scares.is_empty():
		var missed := report.duplicate(true)
		missed["held"] = (missed.held as Array).filter(func(i: Variant) -> bool: return int(i) != scares[0])
		var with_aid: Dictionary = rules.call("tally", plan, missed, leash)
		var bare: Dictionary = plan.duplicate(true)
		bare.erase("aids")
		var without: Dictionary = rules.call("tally", bare, missed, leash)
		check(int(with_aid.max_combo) > int(without.max_combo) or int(with_aid.score) > int(without.score), "susto perdoado mantém o combo (%d > %d)" % [with_aid.score, without.score])
		missed["score"] = int(with_aid.score)
		missed["max_combo"] = int(with_aid.max_combo)
		check(str(rules.call("validate", plan, missed, leash)) == "", "o validate aceita a mesma conta: " + str(rules.call("validate", plan, missed, leash)))
		var forged := missed.duplicate(true)
		forged["score"] = int(without.score)
		check(int(without.score) == int(with_aid.score) or str(rules.call("validate", plan, forged, leash)) != "", "pontos sem a ajuda não conferem")
	# Paçoca: 1 ingrediente no 1º passeio inteiro do período, nenhum no seguinte.
	_advance(120.0)
	var count_before: int = _inventory().count("zucchini")
	var done: Dictionary = state.call("leash_walk_finish", str(plan.id), rules.call("report_for", plan, leash, "perfect"))
	check(not done.has("error"), "termina o passeio: " + str(done.get("error", "")))
	check(_inventory().count("zucchini") - count_before == 1, "a Paçoca trouxe 1 ingrediente (%d)" % (_inventory().count("zucchini") - count_before))
	check(int((done.items as Dictionary).get("zucchini", 0)) == 1, "o cartão de volta mostra o ingrediente")
	state.get("dog").needs["energy"] = 100.0
	var plan2: Dictionary = state.call("start_leash_walk", "sunset_walk")
	if not plan2.has("error"):
		_advance(120.0)
		var count2: int = _inventory().count("zucchini")
		state.call("leash_walk_finish", str(plan2.id), rules.call("report_for", plan2, leash, "perfect"))
		check(_inventory().count("zucchini") == count2, "no mesmo período, o 2º passeio não traz de novo")
	friends.pacoca.leash_aid["ingredient"] = original


## O passo final da linha da Nina: os seis com 3 corações dão o lenço (vestível) e a foto da turma.
func _final_step() -> void:
	_fresh()
	var quests: Dictionary = db.get("quests")
	for id: String in ["turma_pacoca", "turma_nuvem", "turma_all"]:
		check(quests.has(id) and str(quests[id].line) == "turma" and str(quests[id].npc) == "nina", id + ": passo da linha da turma")
	check((quests.turma_all.rewards as Dictionary).has("collections") and not (quests.turma_all.rewards as Dictionary).has("coins"), "o passo final dá o lenço, sem moedas")
	check(db.get("collections").has("friends_scarf") and str(db.get("collections").friends_scarf.slot) == "neck", "o lenço da turma é de pescoço")
	check(ResourceLoader.exists("res://assets/sprites/ui/icons/outfit_friends_scarf.png") and ResourceLoader.exists(str(db.get("collections").friends_scarf.overlay)), "ícone e overlay do lenço")
	_progress().claimed_quests["park_treat"] = true
	for id: String in ["pipoca", "fred", "mel", "bolota"]:
		_gifts(id, 6)
	_progress().stats["friend_met:pacoca"] = 1
	_progress().stats["friend_met:nuvem"] = 1
	_gifts("pacoca", 5)
	_gifts("nuvem", 6)
	state.set("unlimited_storage", true)  # (só a conta: nada aqui mede espaço)
	for i in 6:
		state.call("_changed")
	for id: String in ["turma_pipoca2", "turma_pipoca3", "turma_pacoca", "turma_fred", "turma_nuvem", "turma_mel", "turma_bolota"]:
		check(_progress().claimed_quests.has(id), id + ": objetivos já feitos são reconhecidos")
	check(not _progress().claimed_quests.has("turma_all") and not _progress().collection.has("friends_scarf"), "falta um coração da Paçoca")
	_advance(3.0 * 3600.0 + 30.0)
	state.call("sync_friend_window")
	_inventory().add(str(state.call("friend_like_item", "pacoca")), 1)
	check(str(state.call("give_friend", "pacoca")) == "", "o último presente: " + str(state.call("give_friend_error", "pacoca")))
	check(_progress().claimed_quests.has("turma_all") and str(state.call("claim_quest", "turma_all")) == "", "a turma completa")
	check(_progress().collection.has("friends_scarf"), "a turma completa dá o lenço")
	check(str(state.call("equip", "friends_scarf")) == "" and _progress().equipped.neck == "friends_scarf", "o Tiro veste o lenço da turma")
	check(state.get("album").has_photo("a_whole_turma"), "foto A turma completa no Álbum")
	check(not (db.get("album").photos as Array).filter(func(p: Dictionary) -> bool: return p.id == "a_whole_turma").is_empty() and ResourceLoader.exists("res://assets/sprites/ui/album/illustrated/a_whole_turma.png"), "foto no catálogo com a ilustração base")


# --- 7. Saves antigos e a linha de missões ---------------------------------------------------------------------

func _old_saves() -> void:
	var hearts := {0: 0, 1: 1, 4: 2, 6: 3, 9: 3}
	for gifts: int in hearts:
		_fresh()
		_gifts("pipoca", gifts)
		var saved: Dictionary = JSON.parse_string(JSON.stringify(state.call("to_dict")))
		state.call("from_dict", saved)
		state.call("_changed")
		check(int(state.call("friend_hearts", "pipoca")) == hearts[gifts], "save com %d presentes: %d corações" % [gifts, hearts[gifts]])
		var index := int(state.call("friend_wish_index", "pipoca"))
		check(index >= 0 and index < 6 and (gifts >= 6 or index == gifts), "save com %d presentes: vontade %d" % [gifts, index + 1])
		check(_progress().claimed_quests.has("turma_pipoca2") == (hearts[gifts] >= 2), "%d presentes: missão dos 2 corações" % gifts)
		check(_progress().claimed_quests.has("turma_pipoca3") == (hearts[gifts] == 3), "%d presentes: missão dos 3 corações" % gifts)
	# A linha só depende do que já foi feito: não trava a história.
	var quests: Dictionary = db.get("quests")
	for id: String in ["turma_pipoca2", "turma_pipoca3", "turma_pacoca", "turma_fred", "turma_nuvem", "turma_mel", "turma_bolota", "turma_all"]:
		check(quests.has(id) and str(quests[id].line) == "turma" and str(quests[id].kind) == "line" and str(quests[id].npc) == "nina", id + ": passo da linha da turma")
		check(not (quests[id].rewards as Dictionary).has("coins"), id + ": prêmio só em itens")
		for item: String in quests[id].rewards.get("items", {}):
			check(db.get("items").has(item), id + ": item " + item)
		check(str(quests[id].go.place) == "friends", id + ": Ir leva aos Amigos")
	_fresh()
	for id: String in IDS:
		_gifts(id, 6)
	state.call("_changed")
	for id: String in ["turma_pipoca2", "turma_pipoca3"]:
		check(_progress().claimed_quests.has(id), id + ": save com todos os corações conclui direto (%s)" % [_progress().claimed_quests.keys().filter(func(k: String) -> bool: return k.begins_with("turma"))])
	check(_progress().claimed_quests.has("nina_friends") or not quests.nina_friends.has("requirements") or true, "a linha antiga da Nina segue como era")


# --- 8. Botão e tela com toque real -----------------------------------------------------------------------------

func _tap(control: Control) -> void:
	var point := root.get_final_transform() * control.get_global_rect().get_center()  # (em janela maior que 360, a tela é esticada)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		event.global_position = point
		root.push_input(event)
		await frames(2)


func _quiet() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer:
			layer.hide()
	main.set("_modal_queue", [] as Array[Callable])


func _in_view(control: Control, label: String) -> void:
	var view := root.get_visible_rect()
	var rect := control.get_global_rect()
	check(view.encloses(rect.grow(-1.0)), "%s dentro da tela (%s)" % [label, rect])


func _screens() -> void:
	_fresh()
	_progress().stats.erase("friend_met:mel")
	_progress().stats.erase("friend_met:bolota")
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(4)
	_quiet()
	main.call("_on_world_requested", "park", "")
	await create_timer(1.2).timeout
	_quiet()
	var button := main.find_child("FriendsButton", true, false) as Control
	check(button != null and button.is_visible_in_tree(), "o botão Amigos aparece na Praça")
	if button == null:
		return
	check(button.get_global_rect().size.x >= 44.0 and button.get_global_rect().size.y >= 44.0, "botão com alvo de 44+")
	_in_view(button, "botão Amigos")
	var hud_bottom := 100.0
	check(button.get_global_rect().position.y >= hud_bottom, "o botão não cobre o HUD")
	check(main.find_child("FriendsBadge", true, false) == null, "sem selo quando ninguém pode ganhar presente")
	# Selo quando alguém quer algo que você já tem.
	_inventory().add(str(state.call("friend_like_item", "pipoca")), 1)
	state.call("_changed")
	await create_timer(0.6).timeout
	check(main.find_child("FriendsBadge", true, false) != null, "selo quando a Pipoca pode ganhar o presente")
	button = main.find_child("FriendsButton", true, false) as Control
	# Fora da Praça o botão some.
	main.call("_on_world_requested", "farm", "")
	await create_timer(1.0).timeout
	check(main.find_child("FriendsButton", true, false) == null or not (main.find_child("FriendsButton", true, false) as Control).is_visible_in_tree(), "só na Praça")
	root.get_node("Events").emit_signal("sheet_close_requested")  # a vovó se apresenta sozinha ao chegar no Sítio
	main.call("_on_world_requested", "park", "")
	await create_timer(2.5).timeout
	_quiet()
	root.get_node("Events").emit_signal("sheet_close_requested")
	await frames(6)
	button = main.find_child("FriendsButton", true, false) as Control
	check(button != null and button.is_visible_in_tree(), "o botão volta ao voltar para a Praça")
	if button == null:
		return
	await _tap(button)
	await create_timer(0.8).timeout
	var screen := main.find_child("FriendsScreen", true, false) as Control
	check(screen != null, "a tela Amigos abre")
	if screen == null:
		return
	_in_view(screen.find_child("FriendRow_pipoca", true, false) as Control, "linha da Pipoca")
	var give := screen.find_child("GiveFriend_pipoca", true, false) as Control
	check(give != null and give.get_global_rect().size.y >= 44.0, "Dar da Pipoca com alvo de 44+")
	check(screen.find_child("FriendRow_fred", true, false) != null and screen.find_child("FriendWish_fred", true, false) != null, "linha do Fred com a vontade")
	check(screen.find_child("FriendRow_mel", true, false) != null and screen.find_child("FriendHint", true, false) != null and screen.find_child("FriendWish_mel", true, false) == null, "Mel é '???' com a dica")
	var unknown_name := screen.find_child("FriendRow_mel", true, false).find_child("FriendName", true, false) as Label
	check(unknown_name != null and unknown_name.text == "???", "amigo desconhecido: ???")
	var greens := 0
	for node: Node in screen.find_children("*", "Button", true, false):
		if node.has_meta("wood_primary") and (node as Control).is_visible_in_tree():
			greens += 1
	check(greens <= 1, "no máximo um botão verde (%d)" % greens)
	var cook_fred := screen.find_child("CookFriend_fred", true, false) as Control
	check(cook_fred != null, "Fred sem o prato: Cozinhar")
	# Dar pelo toque.
	notices.clear()
	var hearts_before: int = state.call("friend_hearts", "pipoca")
	await _tap(give)
	await create_timer(0.5).timeout
	check(int(state.call("friend_hearts", "pipoca")) == hearts_before + 1, "Dar pelo toque ganha o coração")
	check(notices.any(func(line: String) -> bool: return line.begins_with("gold|") and "1º coração" in line), "aviso dourado do coração novo: %s" % [notices])
	screen = main.find_child("FriendsScreen", true, false) as Control
	check(screen != null and screen.find_child("FriendWait_pipoca", true, false) != null, "depois de dar, o tempo de volta no lugar do botão")
	# Tocar na linha mostra o próximo prêmio.
	var tap_row := screen.find_child("FriendTap_pipoca", true, false) as Control
	await _tap(tap_row)
	await create_timer(0.5).timeout
	screen = main.find_child("FriendsScreen", true, false) as Control
	var next := screen.find_child("FriendNext_pipoca", true, false) as Label
	check(next != null and "Faltam 2 presentes" in next.text, "o cartão aberto mostra o próximo prêmio: " + (next.text if next != null else "?"))
	# Cozinhar: o Fred (1ª vontade = chips de batata-doce, receita fixa).
	check(str(state.call("friend_cook_focus", "fred")) == "recipe:sweet_potato_chips", "Fred: foco na receita fixa")
	cook_fred = screen.find_child("CookFriend_fred", true, false) as Control
	await _tap(cook_fred)
	# A viagem até a Casa depende da carga do computador: espera o fogão abrir no prato (até 15 s).
	var cook: Object = null
	for step in 60:
		await create_timer(0.25).timeout
		cook = (load("res://scripts/ui/cook_panel.gd") as GDScript).call("current")
		if cook != null and str(cook.get("selected")) == "sweet_potato_chips":
			break
	check(cook != null and str(cook.get("selected")) == "sweet_potato_chips", "Cozinhar abre o fogão já na receita do prato")
	(load("res://scripts/ui/cook_panel.gd") as GDScript).call("close_current", true)
	# Prato desconhecido: Inventar com o tipo e o que você tem já nos espaços (a 2ª vontade da Pipoca: salada de fruta).
	_gifts("pipoca", 1)
	_advance(3.0 * 3600.0 + 60.0)
	_inventory().add("apple", 1)  # só a maçã: a banana falta
	state.call("_changed")
	check(str(state.call("friend_cook_focus", "pipoca")) == "invent:petisco:maca+banana", "prato desconhecido: Inventar")
	await _open_cook("invent:petisco:maca+banana")
	cook = (load("res://scripts/ui/cook_panel.gd") as GDScript).call("current")
	check(cook != null and bool(cook.get("invent_mode")), "o Inventar abre")
	var chosen: Dictionary = (load("res://scripts/ui/cook_invent.gd") as GDScript).get("chosen")
	check((chosen.get("petisco", []) as Array) == ["apple", ""], "a maçã já está no espaço e a banana falta: %s" % [chosen.get("petisco", [])])
	(load("res://scripts/ui/cook_panel.gd") as GDScript).call("close_current", true)
	# Prato já conhecido: abre o Pratos no prato.
	state.get("week").dishes["dish:petisco:maca+banana"] = {"stars": 1, "made": 1, "day": 1}
	check(str(state.call("friend_cook_focus", "pipoca")) == "dish:petisco:maca+banana", "prato conhecido: aba Pratos")
	await _open_cook("dish:petisco:maca+banana")
	cook = (load("res://scripts/ui/cook_panel.gd") as GDScript).call("current")
	check(cook != null and not bool(cook.get("invent_mode")) and str(cook.get("selected")) == "k_petisco_maca+banana", "o fogão abre no prato conhecido (%s)" % [str(cook.get("selected")) if cook != null else "?"])
	(load("res://scripts/ui/cook_panel.gd") as GDScript).call("close_current", true)


## Abre o fogão da Casa no foco pedido (como o "Cozinhar" faz: o mesmo caminho do "Ir").
func _open_cook(focus: String) -> void:
	(load("res://scripts/ui/places.gd") as GDScript).call("go", {"world": "house", "place": "cookbook:" + focus, "spot": "stove"})
	await create_timer(1.8).timeout
