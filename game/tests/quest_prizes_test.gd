extends SceneTree
## Missões novas (M1): o passo completa sozinho e o prêmio espera o toque (`PrizeQueue`), Hoje, caixinha e novidades.

var failures := 0
var state: Node
var db: Node


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error("QUEST PRIZES · " + message)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	for case: Callable in [_story_step, _quiet_step, _together, _shared, _deliver, _given, _no_room, _save_load,
			_old_save, _fresh, _chapter_box, _today, _others, _news, _dev, _midday_update]:
		case.call()
	print("QUEST PRIZES TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


# --- Ajudas -------------------------------------------------------------------

func fresh() -> void:
	state.reset()
	state._changed()


## Cumpre os objetivos sem avisar o jogo (quem chama roda `_changed`).
func satisfy(id: String) -> void:
	var line: String = state.progress.quest_line(id)
	for goal: Dictionary in db.quests[id].goals:
		var key := str(goal.get("key", ""))
		var target := int(goal.get("target", 1))
		match str(goal.type):
			"stat":
				var base := 0
				if goal.get("fresh", false):
					base = int(state.progress.steps.get(line, {}).get("base", {}).get(key, state.progress.stat(key)))
				state.progress.stats[key] = maxi(state.progress.stat(key), base + target)
			"owned": state._grant_upgrade(key)
			"week_delivered": state.growth.delivered["puppy"] = {key: target}
			"week_plots": state.unlocked_plots = target
			"quest": satisfy(key)
			"deliver", "have": state.inventory.add(key, target)
			"growth": state.growth.phase = key
			"courage": state.progress.stats["courage"] = target
			"cart_dish": state.inventory.add(str(db.recipes[goal.recipe].output), target)
			_: check(false, "%s: objetivo que o teste não sabe cumprir (%s)" % [id, goal.type])


func finish(id: String) -> void:
	satisfy(id)
	state._changed()


## Atalho DEV até o passo (sem completá-lo) e sem nada esperando.
func reach(chapter: int, id: String) -> void:
	fresh()
	state.dev_jump_to_chapter(chapter - 1)
	for previous: String in state.progress.main_quests(chapter):
		if previous == id:
			break
		state.dev_complete_quest(previous)
	state.take_prizes()


func waiting_ids() -> Array:
	return state.prizes_waiting().map(func(entry: Dictionary) -> String: return str(entry.id))


func coins_of(id: String) -> int:
	return int(db.quests[id].rewards.get("coins", 0))


func reload() -> void:
	state.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))


# --- Casos --------------------------------------------------------------------

func _story_step() -> void:
	reach(2, "week_market")
	var coins: int = state.coins
	finish("week_market")
	check(state.progress.claimed_quests.has("week_market"), "1: passo recebido na hora")
	check(state.progress.current_main_quest() != "week_market", "1: próximo passo ativo")
	check(state.coins == coins, "1: moedas não mudam antes do toque")
	var entry: Dictionary = state.prizes.find("quest:week_market")
	check(not entry.is_empty() and entry.bone and entry.main == "week_market" and int(entry.chapter) == 2, "1: na lista com ossinho")
	check(state.quest_error("week_market") == "" and state.ready_quest_count() >= 1, "1: conta como pronto para tocar")
	check(state.claim_quest("week_market") == "" and state.coins == coins + coins_of("week_market"), "1: pegar soma uma vez")
	check(state.take_prizes(["quest:week_market"]).is_empty(), "1: pegar de novo não faz nada")
	check(state.claim_quest("week_market") != "" and state.coins == coins + coins_of("week_market"), "1: claim repetido recusa")


func _quiet_step() -> void:
	fresh()
	finish("welcome")
	state.take_prizes()
	finish("lais_feed")
	check(state.progress.claimed_quests.has("lais_feed"), "2: passo quieto completa")
	check(not state.prize_waiting("quest:lais_feed") and state.economy.granted.has("quest:lais_feed"), "2: paga na hora, sem lista")


func _together() -> void:
	fresh()
	state.dev_jump_to_chapter(12)
	state.dev_set_phase("teething")
	state.take_prizes()
	var main_id: String = state.progress.current_main_quest()
	var line_id := ""
	for id: String in state.progress.active_steps().values():
		var quest: Dictionary = db.quests[id]
		if quest.kind == "line" and coins_of(id) > 0 and quest.goals.all(func(g: Dictionary) -> bool: return g.type == "stat"):
			line_id = id
			break
	var today: Dictionary = state.today_request()
	check(line_id != "" and not today.is_empty() and int(today.done) == 0, "3: há pedido e Hoje")
	if line_id == "" or today.is_empty():
		return
	var coins: int = state.coins
	satisfy(main_id)
	satisfy(line_id)
	for row: Dictionary in today.rows:
		var goal: Dictionary = db.routines.daily.missions[row.id].goal
		state.progress.count(str(goal.key), int(row.target))
	state._changed()
	var ids := waiting_ids()
	check("quest:" + main_id in ids and "quest:" + line_id in ids and "today:" + str(today.key) in ids, "3: os três esperam: %s" % str(ids))
	var total: Dictionary = state.prizes_total()
	var sum := 0
	for entry: Dictionary in state.prizes_waiting():
		sum += int(entry.rewards.get("coins", 0))
	check(int(total.coins) == sum and sum > 0, "3: total é a soma")
	var result: Dictionary = state.take_prizes()
	check(state.coins == coins + sum and result.entries.size() == ids.size(), "3: pegar tudo paga os três")
	check(state.prizes_waiting().is_empty() and state.today_request().paid, "3: lista vazia e Hoje pago")


func _shared() -> void:
	reach(12, "park_meet_nina")
	finish("nina_meet")
	var ids := waiting_ids()
	check(state.progress.claimed_quests.has("park_meet_nina"), "4: o passo da história fecha junto")
	check(ids.count("quest:nina_meet") == 1 and not "quest:park_meet_nina" in ids, "4: um prêmio só: %s" % str(ids))
	var entry: Dictionary = state.prizes.find("quest:nina_meet")
	check(not entry.is_empty() and entry.bone and entry.main == "park_meet_nina" and int(entry.chapter) == 12, "4: ossinho e passo principal")


func _deliver() -> void:
	fresh()
	state.dev_jump_to_chapter(2)
	for id: String in state.progress.line_quests("bloblo"):
		if id == "bloblo_stew":
			break
		state.dev_complete_quest(id)
	state.take_prizes()
	state.inventory.add("vegetable_soup", 1 - state.inventory.count("vegetable_soup"))
	var coins: int = state.coins
	state._changed()
	check(not state.progress.claimed_quests.has("bloblo_stew"), "5: entrega não completa sozinha")
	check(state.quest_error("bloblo_stew") == "" and state.ready_quest_count() >= 1, "5: pronta para entregar")
	check(state.claim_quest("bloblo_stew") == "", "5: entrega")
	check(state.inventory.count("vegetable_soup") == 0 and state.coins == coins + coins_of("bloblo_stew"), "5: tira os itens e paga")
	check(state.progress.claimed_quests.has("bloblo_stew") and not state.prize_waiting("quest:bloblo_stew"), "5: completa e sem sobra")


func _given() -> void:
	reach(12, "park_leash")
	if state.inventory.count("first_leash") == 0:
		state.inventory.add("first_leash")
	var coins: int = state.coins
	check(state.deliver_growth("first_leash") == "", "6: dar a coleira")
	check(state.progress.claimed_quests.has("park_leash") and not state.prize_waiting("quest:park_leash"), "6: passo pago na mesma chamada")
	check(state.coins == coins + coins_of("park_leash"), "6: moedas da coleira")


func _no_room() -> void:
	fresh()
	state._queue_prize({"id": "quest:week_market", "rewards": {"items": {"carrot": 999}}})
	var result: Dictionary = state.take_prizes()
	check(not result.is_empty() and state.economy.pending.has("quest:week_market"), "7: o que não cabe vira presente")
	check(int(state.economy.pending["quest:week_market"].items.carrot) + state.inventory.count("carrot") == 999, "7: nada se perde")


func _save_load() -> void:
	reach(2, str(state.progress.main_quests(2).back()))
	state.news.append("npc:artisan")
	finish(str(state.progress.main_quests(2).back()))
	var ids: Array = state.prizes.ids(true)
	var news: Array = state.news.duplicate()
	check("chapter:2" in ids and ids.size() == 2, "8: lista e caixinha: %s" % str(ids))
	reload()
	reload()
	check(state.prizes.ids(true) == ids and state.news == news, "8: carregar duas vezes não duplica: %s %s" % [str(state.prizes.ids(true)), str(state.news)])
	var coins: int = state.coins
	var total := int(state.prizes_total().coins)
	state.take_prizes()
	state.take_prizes()
	check(state.coins == coins + total, "8: paga uma vez depois de carregar")


func _old_save() -> void:
	reach(2, "week_market")
	satisfy("week_market")
	var data: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	data.erase("prizes")
	data.erase("news")
	state.from_dict(data)
	check(state.progress.claimed_quests.has("week_market") and state.prize_waiting("quest:week_market"), "9: completa ao carregar")


func _fresh() -> void:
	fresh()
	state.dev_jump_to_chapter(1)
	var line: Array = state.progress.line_quests("bloblo")
	var at := line.find("bloblo_sell_surplus")
	for i in at - 1:
		state.dev_complete_quest(line[i])
	state.take_prizes()
	var previous := str(line[at - 1])
	state.progress.stats["sold:farm"] = 10
	finish(previous)
	if not state.progress.claimed_quests.has(previous):
		check(state.claim_quest(previous) == "", "10: passo anterior " + previous)
	check(str(state.progress.active_steps().get("bloblo", "")) == "bloblo_sell_surplus", "10: o seguinte está ativo")
	var goal: Dictionary = db.quests.bloblo_sell_surplus.goals[0]
	check(state.goal_value(goal) == 0, "10: conta desde que o anterior completou")
	state.progress.count("sold:farm", 6)
	state._changed()
	check(state.progress.claimed_quests.has("bloblo_sell_surplus"), "10: completa sem pegar o anterior")


func _chapter_box() -> void:
	var last := ""
	fresh()
	last = str(state.progress.main_quests(2).back())
	reach(2, last)
	var steps: int = state.progress.main_quests(2).size()
	var road: Dictionary = state.story_road()
	check(int(road.chapter) == 2 and int(road.need) == steps and int(road.have) == steps - 1 and not road.box, "11: trilha antes: %s" % str(road))
	finish(last)
	road = state.story_road()
	check(int(road.chapter) == 2 and int(road.have) == steps - 1, "11: ossinho esperando não conta: %s" % str(road))
	check(state.chapter_box().is_empty() and state.open_chapter_box().is_empty(), "11: caixinha espera o último ossinho")
	state.take_prizes()
	road = state.story_road()
	check(not state.chapter_box().is_empty() and road.box and int(road.chapter) == 2 and int(road.have) == steps, "11: caixinha liberada: %s" % str(road))
	state.news.clear()
	var result: Dictionary = state.open_chapter_box()
	check(int(result.chapter) == 2 and result.opens.text == "O Tiro tem um desejo!", "11: abre com a novidade: %s" % str(result))
	check(state.open_chapter_box().is_empty() and state.economy.granted.has("chapter:2"), "11: paga uma vez")
	var item: Dictionary = state.news_now()
	check(item.get("key", "") == "chapter:2" and item.text == "O Tiro tem um desejo!" and str(item.icon).ends_with("open_desejo.png") and item.go.is_empty(), "11: news_now: %s" % str(item))
	road = state.story_road()
	check(int(road.chapter) == 3 and int(road.have) == 0 and not road.box, "11: trilha depois: %s" % str(road))


## Semana do filhote no fim do Ato 2, com as três coisas do dia sorteadas.
func _week(after_ato2: bool) -> void:
	fresh()
	if after_ato2:
		state.dev_jump_to_chapter(1)
		state.dev_grant_upgrade("stove")
	state.progress.stats["arrival_box"] = 1
	state.week.food_lesson = true
	state._changed()
	state.take_prizes()


func _day() -> int:
	return state._routine_day_number()


func _do_row(index: int) -> void:
	var day := _day()
	var rows: Array = state.week_daily_rows()
	var record: Dictionary = state._week_routine_day(day, true)
	var id := str(rows[index].id)
	if index < 2:
		if not state.week.days.has(str(day)):
			state.week.days[str(day)] = {}
		state.week.days[str(day)][id] = {"on_time": true}
	else:
		if not record.has("counts"):
			record["counts"] = {}
		record.counts[db.week_routine.daily_counters[id]] = int(rows[index].target)


func _row_coins(index: int) -> int:
	return int(state.week_daily_rows()[index].rewards.get("coins", 0))


func _today_prizes() -> Array:
	return state.prizes_waiting().filter(func(entry: Dictionary) -> bool: return entry.kind == "today")


func _today() -> void:
	_week(true)
	var sum := _row_coins(0) + _row_coins(1) + _row_coins(2)
	for i in 3:
		_do_row(i)
		state._changed()
	var list := _today_prizes()
	check(list.size() == 1 and int(list[0].rewards.coins) == sum and list[0].title == "", "12: três feitas somam: %s" % str(list))
	var request: Dictionary = state.today_request()
	check(request.paid and int(request.done) == 3 and int(request.rewards.coins) == sum, "12: today_request: %s" % str(request))
	_week(true)
	var two := _row_coins(0) + _row_coins(1)
	_do_row(0)
	_do_row(1)
	state._changed()
	check(_today_prizes().is_empty(), "12: duas não pagam no dia")
	state.dev_week_goto(state.week_day() + 1)
	list = _today_prizes()
	check(list.size() == 1 and list[0].title == "Prêmio de ontem!" and int(list[0].rewards.coins) == two, "12: virou o dia: %s" % str(list))
	_week(true)
	state.dev_week_goto(state.week_day() + 1)
	check(_today_prizes().is_empty(), "12: nada feito, nada")
	_week(false)
	for i in 3:
		_do_row(i)
		state._changed()
	check(_today_prizes().is_empty() and state.today_request().is_empty(), "12: antes do Ato 2 não paga")


func _others() -> void:
	# Semanal.
	fresh()
	state.dev_jump_to_chapter(12)
	state.dev_set_phase("teething")
	state.take_prizes()
	var ids: Array = state.routine_ids("weekly")
	check(not ids.is_empty(), "13: há semanais")
	var id := str(ids[0])
	state.progress.count(str(db.routines.weekly.missions[id].goal.key), state.routine_target("weekly", id))
	state._changed()
	var prize := "weekly:%s:%s" % [state.progress.routines.weekly.period, id]
	var entry: Dictionary = state.prizes.find(prize)
	check(not entry.is_empty() and entry.kind == "weekly" and entry.npc == db.routines.weekly.missions[id].npc, "13: semanal com dono: %s" % str(entry))
	check(state.routine_error("weekly", id) == "" and state.ready_routine_count() == 0, "13: routine_error da semanal")
	check(state.claim_routine("weekly", id) == "" and not state.prize_waiting(prize), "13: claim_routine pega")
	# Ingrediente do dia, desafio e medalha.
	_week(true)
	state.dev_content_day(9)
	for day in range(state.week_day(), state.week_day() + 3):
		state.dev_week_goto(day)
		if not state.recipe_ingredient_day().is_empty():
			break
	state.take_prizes()
	var daily: Dictionary = state.recipe_ingredient_day()
	if not daily.is_empty():
		state._note_daily_ingredient([daily.id], true)
		state._changed()
		var recipe: Dictionary = state.prizes.find("recipe:%d" % daily.day)
		check(not recipe.is_empty() and recipe.kind == "recipe" and recipe.npc == "bloblo", "13: ingrediente do dia")
	else:
		check(false, "13: sem ingrediente do dia para testar")
	var challenge: Dictionary = state.week_challenge()
	state.week.story_challenge = {"day": state.week_day(), "count": int(challenge.target)}
	state._changed()
	var reward: Dictionary = state.prizes.find("week_challenge:%d" % state.week_day())
	check(not reward.is_empty() and reward.kind == "challenge" and reward.npc == "bloblo" and state.week_challenge().paid, "13: desafio")
	state.week.routine["sets"] = {"flavors": {"a": true, "b": true, "c": true}, "pairs": {"x:y": true}}
	state.dev_content_day(11)
	var badge: Dictionary = state.prizes.find("week_line:flavors")
	check(not badge.is_empty() and badge.kind == "badge" and badge.npc == "bloblo" and badge.title == "Três sabores!", "13: medalha: %s" % str(badge))
	check(not state.prize_waiting("week_line:pair") and state.economy.granted.has("week_line:pair"), "13: medalha sem prêmio vira recibo")


func _news() -> void:
	fresh()
	state.news.clear()
	state.progress.seen.clear()
	state.dev_jump_to_chapter(1)
	check(state.news.is_empty(), "14: atalho DEV não anuncia")
	state.progress.seen.erase("npc:artisan")
	state.progress.seen.erase("feature:dress")
	state._news_signature = ""
	var keys: Array = state.progress.unlocked_keys()
	state.progress.claimed_quests.clear()
	state.progress.stats["arrival_box"] = 0
	state.dev_unlock_everything()
	state.news.clear()
	state.progress.seen.clear()
	state._news_signature = ""
	state._changed()
	var texts: Dictionary = db.progression.news.text
	var all: Array = state._visible_unlock_keys()
	check(state.news.size() >= 2 and state.news.all(func(key: String) -> bool: return texts.has(key)), "14: só as da tabela: %s" % str(state.news))
	check(all.all(func(key: String) -> bool: return state.progress.seen.has(key)), "14: o resto vira visto")
	var first: Dictionary = state.news_now()
	check(first.text == texts[first.key] and first.icon == "" and first.go.is_empty(), "14: uma por vez: %s" % str(first))
	state.dismiss_news(first.key)
	check(state.news_now().get("key", "") != first.key, "14: dismiss passa à próxima")
	var left: int = state.news.size()
	state._changed()
	check(state.news.size() == left, "14: não volta a anunciar")


func _dev() -> void:
	fresh()
	state.dev_complete_main_step()
	check(state.prizes.ids(true).is_empty(), "15: DEV paga na hora")
	state.dev_jump_to_chapter(4)
	check(state.prizes.ids(true).is_empty() and state.news.is_empty(), "15: sem caixinha nem novidade: %s %s" % [str(state.prizes.ids(true)), str(state.news)])


func _midday_update() -> void:
	_week(true)
	var civil: int = state.week.started_day + _day() - 1
	var rows: Array = state.week_daily_rows()
	state.economy.granted["week_daily:%d:%s" % [civil, rows[0].id]] = true
	var others := _row_coins(1) + _row_coins(2)
	state.week.routine.erase("today")
	for i in 3:
		_do_row(i)
	state._changed()
	var list := _today_prizes()
	check(list.size() == 1 and int(list[0].rewards.coins) == others, "16: paga só as outras duas: %s" % str(list))
