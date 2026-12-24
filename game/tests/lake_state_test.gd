extends SceneTree
## Lagoa viva no `GameState`: isca, entrega, contadores, geladeira cheia, conhecimento, peças, almanaque, lenda uma
## vez por dia, desafio do dia, boias e save. Relógio injetado e sem SaveManager: nada toca o disco.

var state: Node
var db: Node
var motor: GDScript
var bot: GDScript
var failures := 0
var t := 1791979200.0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Lagoa/estado: " + message)


func _f() -> RefCounted:
	return state.get("fishing")


func _count(id: String) -> int:
	return state.get("inventory").call("count", id)


func _stat(key: String) -> int:
	return state.get("progress").call("stat", key)


func _coins() -> int:
	return state.get("coins")


func _drain() -> void:
	for id: String in db.get("fishing").fish:
		state.get("inventory").call("remove", id, _count(id))
	# As pescarias repetidas não podem parar por falta de isca (quantas saem depende da semente do save).
	var bait := str(_f().bait)
	if bait != "" and _count(bait) < 5:
		state.get("inventory").call("add", bait, 20)


func _fresh(level: int = 2, rod: String = "bamboo_rod", bait: String = "bait_worm", piece: String = "", legend: String = "") -> void:
	state.call("reset")
	state.call("dev_week_goto", 3)
	state.call("dev_lake_ready", level, rod, bait, piece, legend)


## Lança, joga com o robô (chamando `lake_hook` como a tela faz) e devolve a `Run` terminada (ou null).
func _play(skill: String, seed_value: int, piece: String = "", stop_at_hook: bool = false) -> Object:
	var plan: Dictionary = state.call("start_lake_cast", piece)
	if plan.is_empty():
		return null
	var run: Object = motor.call("new_run", plan)
	var brain: Object = bot.Brain.new(skill, bot.SKILLS, seed_value)
	var hooked := false
	while not run.finished() and run.time < 200.0:
		brain.think(run)
		run.step()
		run.events.clear()
		if not hooked and run.hooked >= 0:
			hooked = true
			check(state.call("lake_hook", run.hooked) == "", "lake_hook falhou")
			if stop_at_hook:
				return run
	return run if hooked and run.finished() else null


## Uma pescaria até o fim, pelo relatório (o `GameState` refaz pelos toques). {} se não fisgou.
func _catch(skill: String, seed_value: int, piece: String = "") -> Dictionary:
	var run := _play(skill, seed_value, piece)
	if run == null:
		state.call("cancel_lake")
		return {}
	return state.call("lake_finish", JSON.parse_string(JSON.stringify(run.report())))


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	motor = load("res://scripts/state/lake_fishing.gd")
	bot = load("res://tests/helpers/lake_bot.gd")
	state.set_script(load("res://tests/friend_clock.gd"))
	state.set("test_time", t)
	check((db.call("fishing_problems") as Array).is_empty(), "dados: " + str(db.call("fishing_problems")))
	check((db.call("shop_problems") as PackedStringArray).is_empty(), "lojas: " + str(db.call("shop_problems")))

	# 1. Sem vara não abre.
	state.call("reset")
	check(state.call("lake_open_error") != "" and (state.call("start_lake_cast", "") as Dictionary).is_empty(), "1: sem vara")

	# 2. Lançar não gasta; fisgar gasta a isca, grava o peixe e o caderno passa a conhecer.
	_fresh()
	var baits := _count("bait_worm")
	var run := _play("good", 2, "", true)
	check(run != null, "2: fisgou")
	var id: String = run.fish[run.hooked].id
	check(_count("bait_worm") == baits - 1, "2: isca gasta na fisgada")
	check(bool(_f().cast.get("lake", false)) and str(_f().cast.fish) == id, "2: peixe gravado")
	check(int(state.call("fish_known", id)) == 1 and _stat("fish_hook") == 1, "2: caderno e contador")
	check(state.call("lake_cast_error", "") != "", "2: uma linha por vez")
	check((state.call("lake_finish", run.report()) as Dictionary).is_empty(), "2: briga em andamento não fecha")
	# Sair devolve a isca e zera a sequência.
	_f().streak = 4
	state.call("cancel_lake")
	check(_count("bait_worm") == baits and _f().cast.is_empty() and _f().streak == 0, "2: cancelar devolve a isca")

	# 3. Pegar pelo relatório: mesma entrega da pesca antiga.
	_fresh()
	var out := {}
	for n in 6:
		out = _catch("good", 30 + n)
		if not out.is_empty():
			break
	check(not out.is_empty() and bool(out.caught), "3: pegou " + str(out))
	id = str(out.fish)
	check(_count(id) == int(out.qty) and int(out.qty) >= 1, "3: peixe no inventário")
	check(_stat("fish") == 1 and _stat("fish:" + id) == 1 and _stat("fish_size:" + str(out["class"])) >= 1, "3: contadores")
	check(bool(out.first) and bool(out.record) and int(out.streak) == 1 and int(out.xp) > 0, "3: resultado " + str(out))
	check(float(_f().records[id].best_cm) == float(out.cm), "3: recorde é o tamanho do peixe visto")
	check(int(state.call("fish_known", id)) == (3 if bool(out.perfect) else 2), "3: conhecimento 2/3")
	check(bool(out.perfect) == (int(out.paws) == 3) and (not bool(out.perfect) or _stat("fish_perfect") == 1), "3: três patinhas = perfeito")
	check(_f().cast.is_empty(), "3: linha fechada")

	# 4. Escapar: isca vai junto, XP pequeno, sequência zera.
	_fresh()
	var escaped := {}
	for n in 12:
		_f().streak = 2
		var before := _count("bait_worm")
		var xp: int = _f().xp
		out = _catch("holder", 40 + n)
		if not out.is_empty() and not bool(out.caught):
			escaped = out
			check(_count("bait_worm") == before - 1 and _f().xp == xp + 2 and _f().streak == 0, "4: escapou")
			check(_stat("fish_escape") >= 1 and _stat("fish_escape:" + str(out.fish)) >= 1, "4: contador de fuga")
			check(int(state.call("fish_known", str(out.fish))) >= 1, "4: escapar também ensina")
			break
		_drain()
	check(not escaped.is_empty(), "4: quem só segura perde algum peixe")

	# 5. Geladeira cheia: guarda o resultado, sobrevive ao save, entrega depois ou solta.
	for release: bool in [false, true]:
		_fresh()
		var filler := "fish_tambaqui"
		for n in 600:
			if state.call("storage_error", {filler: 1}) != "":
				break
			state.get("inventory").call("add", filler, 1)
		out = {}
		for n in 8:
			out = _catch("good", 50 + n)
			if not out.is_empty() and bool(out.caught):
				break
		check(str(out.get("full", "")) != "" and _f().cast.has("pending_result"), "5: geladeira cheia " + str(out))
		var saved: Dictionary = JSON.parse_string(JSON.stringify(state.call("to_dict")))
		state.call("from_dict", saved)
		check(_f().cast.has("pending_result"), "5: pendente no save")
		check((state.call("lake_finish", {}) as Dictionary).full != "", "5: continua cheia")
		state.call("cancel_lake")
		check(_f().cast.has("pending_result"), "5: sair não perde o peixe guardado")
		if release:
			check(state.call("release_fish") == "" and _f().cast.is_empty(), "5: soltar")
		else:
			_drain()
			var again: Dictionary = state.call("lake_finish", {})
			check(str(again.full) == "" and bool(again.caught) and _count(str(again.fish)) == int(again.qty) and _f().cast.is_empty(), "5: entregue depois")

	# 6. App fechado no meio da briga: a isca volta.
	_fresh()
	baits = _count("bait_worm")
	check(_play("good", 61, "", true) != null and _count("bait_worm") == baits - 1, "6: fisgou antes de fechar")
	var mid: Dictionary = JSON.parse_string(JSON.stringify(state.call("to_dict")))
	state.call("from_dict", mid)
	check(_count("bait_worm") == baits and str(_f().cast.get("state", "")) == "interrupted", "6: isca devolvida ao carregar")
	check(state.call("lake_cast_error", "") == "", "6: dá para lançar de novo")

	# 7. Peças: loja, bancada, requisito e uso.
	_fresh()
	state.set("coins", 100)
	check(state.call("buy_shop_item", "piece_tiny_hook", 1, -1, false) == "", "7: comprar o anzol " + str(state.call("buy_shop_item_error", "piece_tiny_hook")))
	check(bool(state.call("has_piece", "tiny_hook")) and _coins() == 75, "7: anzol na vara")
	check(state.call("buy_shop_item_error", "piece_tiny_hook") != "", "7: só uma vez")
	check(state.call("requirement_error", {"piece": "tiny_hook"}) == "" and state.call("requirement_error", {"piece": "glow"}) != "", "7: requisito")
	check(state.call("choose_piece", "glow") != "" and state.call("choose_piece", "") == "" and state.call("choose_piece", "tiny_hook") == "", "7: escolher")
	check(state.call("start_lake_cast", "glow").is_empty(), "7: peça que não tem")
	state.call("give_rod", "reel_rod")
	state.call("_grant_upgrade", "workbench")
	state.get("inventory").call("add", "stone", 3)
	state.get("inventory").call("add", "fiber", 1)
	check(state.call("cook_many", "piece_sinker", 1) == "", "7: fazer a chumbada " + str(state.call("cook_many_error", "piece_sinker", 1)))
	check(state.call("cook_many_error", "piece_sinker", 1) == "Já está sendo feita", "7: uma por vez")
	state.set("test_time", t + 4000.0)
	var got: Dictionary = state.call("collect", "workbench")
	check(got.has("sinker") and bool(state.call("has_piece", "sinker")), "7: recolher entrega a peça " + str(got))
	check(state.call("cook_many_error", "piece_sinker", 1) == "Você já tem", "7: já tem")
	check(db.call("item_name", "sinker") == "Chumbada" and db.call("item_icon", "sinker") != null, "7: nome e ícone")
	state.set("test_time", t)

	# 8. Almanaque: fundo completo paga uma vez e libera a boia.
	_fresh()
	var info: Dictionary = state.call("almanac_info")
	check(info.total == 18 and info.raso.total == 6 and info.meio.total == 6 and info.fundo.total == 6 and info.lendas.total == 3 and info.caught == 0, "8: vazio " + str(info.total))
	for fish_id: String in db.get("fishing").fish:
		if str(db.get("fishing").fish[fish_id].zone) == "raso" and not bool(db.get("fishing").fish[fish_id].get("secret", false)):
			_f().known[fish_id] = 2
	var coins := _coins()
	out = {}
	for n in 8:
		out = _catch("good", 80 + n)
		if not out.is_empty() and bool(out.caught):
			break
		_drain()
	check(out.get("almanac", []) == ["raso"] and _coins() >= coins + 60, "8: prêmio do Raso " + str(out))
	check(state.call("use_lake_float", "lily") == "" and state.call("lake_float") == "lily", "8: boia do Raso")
	check(state.call("use_lake_float", "frog") != "" and (state.call("lake_floats") as Array).size() == 8, "8: 8 boias")
	state.call("see_lake_floats")
	check((state.call("lake_floats") as Array).all(func(row: Dictionary) -> bool: return not bool(row.new)), "8: vistas")
	_drain()
	out = {}
	for n in 8:
		out = _catch("good", 90 + n)
		if not out.is_empty() and bool(out.caught):
			break
		_drain()
	check(out.get("almanac", ["x"]) == [], "8: só uma vez")

	# 9. Lenda: foto e moedas, sem item; no máximo uma por dia, do nível 5.
	_fresh(5, "reel_rod", "bait_dough", "", "legend_barriguda")
	var legend := {}
	for n in 60:
		var before := _coins()
		out = _catch("good", 100 + n)
		if not out.is_empty() and bool(out.legend) and bool(out.caught):
			legend = out
			check(_coins() - before >= 150 and int(out.qty) == 0 and bool(out.first), "9: 150 na primeira " + str(out))
			break
		_drain()
	check(not legend.is_empty() and int(_f().legends.legend_barriguda.count) == 1 and _stat("legend:legend_barriguda") == 1, "9: lenda registrada")
	check(state.call("almanac_info").lendas.caught == 1, "9: no almanaque")
	for n in 20:
		var before := _coins()
		out = _catch("good", 130 + n)
		if not out.is_empty() and bool(out.legend) and bool(out.caught):
			var extra := int(out.coins)
			check(extra >= 60 and extra < 150 and not bool(out.first), "9: 60 depois (%d)" % extra)
			break
		_drain()
	state.set("_dev_lake_legend", "")
	_drain()
	for n in 30:
		var plan: Dictionary = state.call("start_lake_cast", "")
		check(str(plan.get("legend", "?")) == "", "9: só uma lenda por dia " + str(state.call("lake_cast_error", "")))
	state.set("test_time", t + 86400.0 * 2)
	var again_seen := 0
	for n in 60:
		var plan: Dictionary = state.call("start_lake_cast", "")
		again_seen += int(str(plan.get("legend", "")) == "legend_barriguda")
	check(again_seen > 0, "9: volta outro dia")
	_f().xp = 0
	for n in 30:
		check(str(state.call("start_lake_cast", "").get("legend", "?")) == "", "9: só do nível 5")
	state.set("test_time", t)

	# 10. Desafio do dia: 10 moedas e um selo, uma vez; 6 tipos.
	_fresh()
	check(motor.call("data").challenge.list.size() == 6, "10: seis tipos")
	var challenge: Dictionary = state.call("lake_challenge")
	_f().challenge.kind = "fish"
	challenge = state.call("lake_challenge")
	check(int(challenge.need) == 3 and not bool(challenge.done), "10: desafio " + str(challenge))
	var caught := 0
	var bonus := 0
	for n in 40:
		out = _catch("good", 200 + n)
		if not out.is_empty() and bool(out.caught):
			caught += 1
			bonus += int(bool(out.challenge.done_now))
			_drain()
		if caught >= 5:
			break
	challenge = state.call("lake_challenge")
	check(caught >= 5 and bonus == 1 and bool(challenge.done) and int(challenge.seals) == 1, "10: cumprido uma vez %s" % str(challenge))
	state.set("test_time", t + 86400.0)
	check(not bool(state.call("lake_challenge").done) and int(state.call("lake_challenge").seals) == 1, "10: outro dia")
	state.set("test_time", t)

	# 11. Missão pede o peixe: ele está sempre na lagoa. Tutorial: só lambari e a isca não se gasta.
	_fresh()
	_f().tutorial["done"] = false
	baits = _count("bait_worm")
	var tutorial: Dictionary = state.call("start_lake_cast", "")
	check(bool(tutorial.tutorial), "11: plano de tutorial")
	state.call("cancel_lake")
	out = _catch("holder", 7)
	check(bool(out.get("caught", false)) and str(out.fish) == "fish_lambari" and _count("bait_worm") == baits, "11: tutorial não falha " + str(out))
	check(bool(state.call("fishing_tutorial_done")), "11: tutorial concluído")

	# 12. Save ida e volta; save antigo sem os campos.
	_fresh()
	state.call("give_piece", "tiny_hook")
	state.call("dev_know_all_fish")
	_f().streak = 2
	state.call("lake_challenge")
	var full: Dictionary = JSON.parse_string(JSON.stringify(state.call("to_dict")))
	var before_fields: Dictionary = (_f().to_dict() as Dictionary).duplicate(true)
	state.call("from_dict", full)
	for key: String in ["pieces", "piece", "known", "streak", "legends", "floats", "float_id", "challenge"]:
		check(JSON.stringify(JSON.parse_string(JSON.stringify(_f().to_dict()[key]))) == JSON.stringify(JSON.parse_string(JSON.stringify(before_fields[key]))), "12: campo " + key)
	check(state.call("almanac_info").caught == 18 and state.call("almanac_info").gold == 18, "12: dev conhece tudo")
	var old: Dictionary = full.duplicate(true)
	for key: String in ["pieces", "piece", "known", "streak", "legends", "floats", "float_id", "challenge"]:
		old.fishing.erase(key)
	state.call("from_dict", old)
	check(_f().pieces.is_empty() and _f().known.is_empty() and int(state.call("fish_known", "fish_cara")) == 3, "12: save antigo pelos recordes")
	check(state.call("lake_float") == "cork", "12: boia padrão")

	# 13. Dicas antes de pegar e ajuda pela tentativa.
	_fresh()
	var tips: Dictionary = state.call("fish_tips", "fish_cara")
	check(tips.call == "" and tips.fight == "" and tips.last == "", "13: nada antes de ver %s" % str(tips))
	state.call("note_fish_sighted", "fish_cara")
	tips = state.call("fish_tips", "fish_cara")
	check(tips.call != "" and tips.fight == "" and int(state.call("fish_known", "fish_cara")) == 0, "13: ver abre o chamar %s" % str(tips))
	state.call("note_fish_tried", "fish_cara")
	check(state.call("fish_tips", "fish_cara").fight != "", "13: tentar abre o vencer")
	_f().met["fish_cara"] = {"seen": true, "tried": 3, "lost": 3, "why": "side"}
	check(str(state.call("fish_tips", "fish_cara").last) != "", "13: da última vez")
	var help: Dictionary = state.call("_lake_help")
	check(int(help.fish_cara.knots) == 2 and absf(float(help.fish_cara.warn) - 1.3) < 0.01, "13: ajuda até +2 nós e +30%% %s" % str(help))
	_f().records["fish_cara"] = {"best_cm": 10.0, "best_class": "small", "count": 1, "gigantes": 0, "perfects": 0, "first_at": 0.0}
	check(not state.call("_lake_help").has("fish_cara"), "13: já pego não tem ajuda")
	var kept: Dictionary = _f().to_dict()
	_f().from_dict(JSON.parse_string(JSON.stringify(kept)))
	check(int(_f().met.fish_cara.lost) == 3 and str(_f().met.fish_cara.why) == "side", "13: met salvo")

	# 14. Sorte que acumula: cada lançamento sem raro conta; apareceu um, zera; vai no save.
	_fresh()
	var seen_reset := false
	var last := 0
	for n in 30:
		var plan: Dictionary = state.call("start_lake_cast", "")
		var now_wait := int(_f().get("rare_wait"))
		check(now_wait == (0 if bool(plan.rare) else last + 1), "14: sorte %d depois de %d" % [now_wait, last])
		seen_reset = seen_reset or bool(plan.rare)
		last = now_wait
		state.call("cancel_lake")
	_f().set("rare_wait", 7)
	_f().from_dict(JSON.parse_string(JSON.stringify(_f().to_dict())))
	check(int(_f().get("rare_wait")) == 7, "14: sorte salva")

	print("LAKE_STATE " + ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(0 if failures == 0 else 1)
