extends SceneTree
## Regras da pesca no `GameState`: portões, isca, entrega (tamanho, recorde, contadores, momento), geladeira cheia,
## garantias, baú de vara, save e recompensas. A pescaria é a da lagoa (`LakePlay`); o motor é testado em
## `lake_fishing_test` e o resto da lagoa (peças, almanaque, lendas, desafio) em `lake_state_test`.
## Relógio injetado (friend_clock) e sem SaveManager: nada toca o disco.

const LakePlay := preload("res://tests/helpers/lake_play.gd")

var state: Node
var db: Node
var events: Node
var failures := 0
var t := 1791979200.0
var log: Array = []  # capturas: {fish, cm, cls, previous}


func _initialize() -> void:
	_run.call_deferred()
	create_timer(120).timeout.connect(func() -> void: quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Pesca: " + message)


func _f() -> RefCounted:
	return state.get("fishing")


func _inv() -> RefCounted:
	return state.get("inventory")


func _stat(key: String) -> int:
	return state.get("progress").call("stat", key)


func _fresh(rod: String = "bamboo_rod") -> void:
	state.call("reset")
	log.clear()
	state.get("dog").sleeping = false
	if rod != "":
		state.call("dev_week_goto", 3)
		state.call("dev_content_day", 6)
		state.call("dev_give_rod", rod)  # também encerra o tutorial
		_inv().remove("bait_worm", _inv().count("bait_worm"))
		_inv().add("bait_worm", 3)


func _drain_fish() -> void:
	for id: String in db.get("fishing").fish:
		_inv().remove(id, _inv().count(id))


## Uma pescaria montada (sem sorte do robô); repõe a isca. `class` = tamanho ("" = o do plano).
func _land(species: String = "", cls: String = "", perfect: bool = false, caught: bool = true, bait: String = "bait_worm") -> Dictionary:
	if _inv().count(bait) < 2:
		_inv().add(bait, 4)
	var force := {"caught": caught, "perfect": perfect}
	if cls != "":
		force["class"] = cls
		force["quality"] = {"small": 0.3, "giant": 1.0}.get(cls, 0.7)  # o tamanho vem de como se pescou
	return LakePlay.fish(state, {"bait": bait, "species": species, "force": force})


func _near(plan: Dictionary) -> Array:
	return LakePlay.near(state, plan)


func _hook() -> String:
	var plan: Dictionary = state.call("start_lake_cast", "")
	return "sem peixe" if plan.is_empty() else state.call("lake_hook", int(_near(plan)[0].i))


func _on_caught(fish_id: String, cm: float, cls: String, previous: float) -> void:
	log.append({"fish": fish_id, "cm": cm, "cls": cls, "previous": previous})


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	events = root.get_node("Events")
	state.set_script(load("res://tests/friend_clock.gd"))
	state.set("test_time", t)
	events.connect("fish_caught", _on_caught)

	# 1. Sem vara.
	_fresh("")
	check(state.call("lake_cast_error", "") != "", "1: sem vara explica")
	check(state.call("requirement_error", {"rod": "bamboo_rod"}) != "", "1: requisito rod explica")
	state.call("dev_give_rod", "bamboo_rod")
	check(state.call("requirement_error", {"rod": "bamboo_rod"}) == "", "1: requisito rod cumprido com a vara")

	# 2. Isca: sem escolha, sem estoque, lançar não gasta, fisgar gasta, cancelar devolve.
	_fresh()
	check(state.call("lake_cast_error", "") == "Escolha a isca", "2: sem isca escolhida")
	check(state.call("choose_bait", "bait_worm") == "", "2: escolhe a minhoca")
	_inv().remove("bait_worm", 3)
	check(state.call("lake_cast_error", "") == "Sem minhoca", "2: sem isca diz 'Sem minhoca'")
	_inv().add("bait_worm", 3)
	check(not (state.call("start_lake_cast", "") as Dictionary).is_empty() and _inv().count("bait_worm") == 3, "2: lançar não gasta a isca")
	check(_hook() == "" and _inv().count("bait_worm") == 2 and str(_f().cast.state) == "fighting", "2: fisgar gasta 1 isca")
	check(state.call("lake_cast_error", "") == "Já tem uma pesca em andamento", "2: segunda linha é recusada")
	state.call("cancel_lake")
	check(_inv().count("bait_worm") == 3 and _f().cast.is_empty(), "2: sair da lagoa devolve a isca")

	# 3. Fechar o app na briga devolve a isca e não bloqueia a próxima.
	check(_hook() == "", "3: fisgou")
	var saved: Dictionary = state.call("to_dict")
	check(saved.has("fishing"), "3: o save tem a chave fishing")
	state.call("from_dict", saved)
	check(str(_f().cast.state) == "interrupted" and _inv().count("bait_worm") == 3, "3: briga interrompida devolve a isca")
	state.call("choose_bait", "bait_worm")
	check(state.call("lake_cast_error", "") == "", "3: partida interrompida não bloqueia a próxima")

	# 4. Iscas e varas.
	_fresh()
	_inv().add("bait_dough", 2)
	check(state.call("choose_bait", "bait_dough") != "", "4: vara 1 não usa massa")
	state.call("dev_give_rod", "angler_rod")
	_inv().add("bait_lure", 2)
	for bait: String in ["bait_worm", "bait_dough", "bait_lure"]:
		check(state.call("choose_bait", bait) == "" and state.call("lake_cast_error", "") == "", "4: vara 3 aceita " + bait)
	check(str(state.call("current_rod")) == "angler_rod", "4: a lagoa usa a melhor vara")

	# 5. Tamanho, quantidade, recorde e contadores.
	_fresh()
	var small := _land("fish_tilapia", "small")
	check(str(small.error) == "" and bool(small.caught) and _inv().count("fish_tilapia") == 1, "5: pegou uma tilápia pequena " + str(small))
	_land("fish_tilapia", "large")  # o gigante só vem depois de pescar bem aquela espécie
	var giant := _land("fish_tilapia", "giant", true)
	check(int(giant.qty) == 2 and _inv().count("fish_tilapia") == 4, "5: Gigante rende 2 peixes")
	var rec: Dictionary = _f().record("fish_tilapia")
	check(int(rec.count) == 3 and int(rec.gigantes) == 1 and int(rec.perfects) == 1, "5: contagem por captura " + str(rec))
	var best: float = rec.best_cm
	_land("fish_tilapia", "small")
	check(float(_f().record("fish_tilapia").best_cm) >= best and log.back().previous == best, "5: recorde só sobe e o evento traz o anterior")
	check(_stat("fish") == 4 and _stat("fish:fish_tilapia") == 4, "5: contadores fish e fish:<id>")
	check(_stat("fish_size:giant") == 1 and _stat("fish_size:large") == 1 and _stat("fish_gigante") == 1 and _stat("fish_perfect") == 1, "5: Gigante também soma em fish_size:large %s" % str([_stat("fish_size:giant"), _stat("fish_size:large"), _stat("fish_gigante"), _stat("fish_perfect")]))

	# 6. Garantia de um Grande depois de 8 sem Grande+.
	_fresh()
	for i in 8:
		_land("fish_tilapia", "small")
		_drain_fish()
	check(int(_f().since_large) == 8, "6: contador chegou a 8")
	_inv().add("bait_worm", 2)
	state.call("choose_bait", "bait_worm")
	var plan: Dictionary = state.call("start_lake_cast", "")
	check(_near(plan).any(func(row: Dictionary) -> bool: return int(row.class_index) >= 2), "6: a pescaria seguinte tem um Grande")

	# 7. Geladeira cheia: o resultado fica guardado; liberar entrega uma vez; soltar encerra.
	_fresh()
	while state.call("storage_error", {"fish_tilapia": 1}) == "":
		_inv().add("fish_cara", 1)
	var xp_before: int = _f().xp
	var full := _land("fish_tilapia", "small")
	check(str(full.full) != "" and _f().cast.has("pending_result"), "7: cheia guarda o resultado (%s)" % str(full.full))
	check(_inv().count("fish_tilapia") == 0 and _f().xp == xp_before and _stat("fish") == 0, "7: nada mudou")
	_drain_fish()
	var again: Dictionary = state.call("lake_finish")
	check(str(again.full) == "" and _inv().count("fish_tilapia") == 1 and _f().cast.is_empty() and _stat("fish") == 1, "7: com espaço, entrega uma vez")
	while state.call("storage_error", {"fish_tilapia": 1}) == "":
		_inv().add("fish_cara", 1)
	_land("fish_tilapia", "small")
	var held: int = _inv().count("fish_tilapia")
	check(state.call("release_fish") == "" and _f().cast.is_empty() and _inv().count("fish_tilapia") == held and _stat("fish") == 1, "7: soltar não dá prêmio")
	check(state.call("release_fish") != "", "7: sem peixe para soltar")

	# 8. Escapou: conta, a isca foi junto e dá um XP pequeno.
	_fresh()
	var before_bait: int = _inv().count("bait_worm")
	var escaped := _land("fish_tilapia", "", false, false)
	check(not bool(escaped.caught) and _stat("fish_escape") == 1 and _stat("fish_escape:fish_tilapia") == 1, "8: escape conta")
	check(_inv().count("bait_worm") == before_bait - 1 and _f().cast.is_empty() and _f().xp > 0, "8: a isca foi junto")

	# 9. Primeira espécie dá 1 momento de Coragem; a repetida não.
	_fresh()
	var moments: int = _stat("moment:brave")
	_land("fish_tilapia")
	check(_stat("moment:brave") == moments + 1, "9: a primeira espécie dá 1 momento")
	_land("fish_tilapia")
	check(_stat("moment:brave") == moments + 1, "9: repetida não soma")

	# 10. Tilápia garantida (depois de duas linhas com minhoca) e tutorial só de lambari.
	_fresh()
	_land("fish_lambari")
	_land("fish_lambari")
	state.call("choose_bait", "bait_worm")
	plan = state.call("start_lake_cast", "")
	check(_near(plan).any(func(row: Dictionary) -> bool: return str(row.id) == "fish_tilapia"), "10: a tilápia entra na lagoa")
	_fresh()
	_f().tutorial = {"step": 0, "done": false}
	state.call("choose_bait", "bait_worm")
	plan = state.call("start_lake_cast", "")
	check(_near(plan).all(func(row: Dictionary) -> bool: return str(row.id) == "fish_lambari"), "10: no tutorial só lambari")
	check(_hook() == "" and _inv().count("bait_worm") == 3, "10: no tutorial a minhoca não se gasta")

	# 11. Dormindo e passeando.
	_fresh()
	state.get("dog").sleeping = true
	check(state.call("fishing_error") == "Ele está dormindo" and state.call("lake_cast_error", "") != "", "11: dormindo")
	state.get("dog").sleeping = false
	state.get("walk_state").current = {"ready_at": t + 3600.0}
	check(state.call("fishing_error") == state.call("away_text"), "11: passeando")
	state.get("walk_state").current = {}
	check(state.call("fishing_error") == "", "11: livre de novo")

	# 12. Tiro animado: uma bolha de prêmio a mais na linha, só quando nada está pedindo.
	_fresh()
	state.call("choose_bait", "bait_worm")
	state.get("dog").belly_clock = false
	state.get("dog").commit(state.call("now"))
	for need: String in db.get("needs"):
		state.get("dog").needs[need] = 100.0
	check(bool(state.call("tiro_animated")), "12: necessidades cheias, Tiro animado")
	plan = state.call("start_lake_cast", "")
	check(plan.bubbles.filter(func(b: Dictionary) -> bool: return bool(b.get("animated", false)) and int(b.coins) > 0).size() == 1, "12: uma bolha a mais")
	state.call("cancel_lake")
	state.get("dog").needs["hunger"] = 0.0
	check(not bool(state.call("tiro_animated")), "12: com fome não está animado")
	plan = state.call("start_lake_cast", "")
	check(not plan.bubbles.any(func(b: Dictionary) -> bool: return bool(b.get("animated", false))), "12: sem bolha extra")

	# 13. Iscas artificiais às vezes não gastam.
	_fresh("angler_rod")
	_inv().add("bait_lure", 2)
	state.call("choose_bait", "bait_lure")
	var spent := 0
	for i in 100:
		if _inv().count("bait_lure") < 2:
			_inv().add("bait_lure", 2)
		var before: int = _inv().count("bait_lure")
		state.set("test_time", t + 10.0 * i)
		check(_hook() == "", "13: fisgou com isca artificial")
		if _inv().count("bait_lure") < before:
			spent += 1
		state.call("cancel_lake")
		state.call("choose_bait", "bait_lure")
	check(spent >= 20 and spent <= 40, "13: ≈30 de 100 linhas gastam a isca (%d)" % spent)

	# 14. Recompensa de vara, requisito de nível e catálogo.
	_fresh("")
	state.call("_apply_rewards", {"rods": ["reel_rod"]})
	check(_f().has_rod("reel_rod") and _stat("rod:reel_rod") == 1, "14: recompensa 'rods' dá a vara e conta")
	check(state.call("requirement_error", {"fishing_level": 3}) != "", "14: requisito fishing_level")
	check(state.get("progress").requirement_error({"fishing_level": 3}) != "", "14: missões também veem o nível de pesca")
	state.call("dev_fish_xp", 90)
	check(state.call("requirement_error", {"fishing_level": 3}) == "" and int(state.call("fishing_level")) == 3, "14: nível 3 cumpre")
	check((db.call("fishing_problems") as Array).is_empty(), "14: fishing_problems vazio: " + str(db.call("fishing_problems")))

	# 15. Missões da vovó sobre o novo: almanaque, peça e primeira lenda.
	_fresh()
	var quests: Dictionary = db.get("quests")
	for id: String in ["almanac_open", "almanac_legend"]:
		check(str(quests[id].line) == "almanac" and str(quests[id].npc) == "bloblo", "15: " + id + " é da linha da vovó")
		var places_script: GDScript = load("res://scripts/ui/places.gd")
		check(not (places_script.call("goal_target", quests[id].goals[0]) as Dictionary).is_empty(), "15: Ir de " + id)
	# "Pegar um peixe com a ajuda dele" saiu (o Vitor não achou óbvia): quem estava nela segue, e prêmio já ganho ainda paga.
	var old: Dictionary = state.call("to_dict")
	old.progression.claimed_quests = ["bloblo_meet", "week_fish", "almanac_open"] if old.progression.claimed_quests is Array \
			else {"bloblo_meet": true, "week_fish": true, "almanac_open": true}
	old.progression.steps["almanac"] = {"quest": "almanac_piece", "base": {}}
	state.call("from_dict", old)
	check(str(state.get("progress").current_line_quest("almanac")) == "", "15: nada preso no passo que saiu")
	state.get("prizes").add({"id": "quest:almanac_piece", "kind": "quest", "npc": "bloblo", "title": "", "quest": "almanac_piece",
			"bone": false, "main": "", "chapter": 0, "rewards": {"coins": 10}})
	var before: int = state.get("coins")
	state.call("prizes_waiting")
	(load("res://scripts/ui/quest_board.gd") as GDScript).call("requests")
	state.call("take_prizes", ["quest:almanac_piece"])
	check(int(state.get("coins")) == before + 10, "15: o prêmio que já esperava é pago")
	_fresh()
	check(_stat("almanac_open") == 0, "15: ainda não abriu")
	state.call("note_almanac_open")
	state.call("note_almanac_open")
	check(_stat("almanac_open") == 1, "15: abrir o almanaque conta uma vez")
	state.call("give_piece", "tiny_hook")
	_inv().add("bait_worm", 3)
	LakePlay.fish(state, {"bait": "bait_worm", "species": "fish_tilapia", "piece": "tiny_hook", "force": {"caught": true}})
	check(_stat("fish_piece") == 0, "15: peça que não é a do peixe não conta")
	LakePlay.fish(state, {"bait": "bait_worm", "species": "fish_lambari", "piece": "tiny_hook", "force": {"caught": true}})
	check(_stat("fish_piece") == 1, "15: peixe com a peça dele conta")

	print("FISHING TEST: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
