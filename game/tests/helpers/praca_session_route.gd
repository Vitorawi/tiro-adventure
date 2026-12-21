extends "res://tests/helpers/week_session_route.gd"
## Plano "Praça e mata", etapa 11: depois da semana (capítulos 1 a 11, o mesmo robô por sessões da F05) o robô
## segue pela Praça e pela mata até o Aventureiro. Só ações reais do GameState: sem dev_*, sem depósito ilimitado,
## sem ready_at forçado. O Passear junto joga a rodada inteira (o relógio injetado anda a duração do passeio) e manda
## um relatório que o motor valida. Perfis: muito (5 sessões, 3 passeios por sessão, relatório perfeito),
## regular (2 sessões, 1 passeio, relatório médio) e perde_dia (regular sem jogar no 3º dia da fase).

## Qualidade do relatório por perfil: fração dos cheiros cheirados, dos sustos segurados e razão de verde.
const QUALITY := {
	"muito": {"walks": 3, "green": 0.9, "sniff": 1.0, "hold": 1.0, "greet": true},
	"regular": {"walks": 1, "green": 0.65, "sniff": 0.5, "hold": 0.5, "greet": true},
	"perde_dia": {"walks": 1, "green": 0.65, "sniff": 0.5, "hold": 0.5, "greet": true},
}
## Dia (1 = dia em que os Dentinhos começam) em que o perfil perde a sessão.
const LOST_PRACA_DAY := 3

var q: Dictionary = {}
var praca_start_day := 1
var praca_milestones := {}
var praca_claim_day := {}
var courage_day := {}
var walk_log: Array = []
var stuck_log: Array = []
var coin_need := {}
var wait_courage_days := 0
var walks_junto := 0
var last_courage := -1
var tick_count := 0
var duo_done := 0
var session_walks := 0
var sess_log: Array = []


## Depois da semana, um tropeço de uma ação (falta de ingrediente, fila cheia) não encerra a medida: vai para o diário do robô.
func ok(result: String, action: String) -> void:
	if praca_start_day > 1 and result != "":
		stuck_log.append("falhou %s · %s" % [action, result])
		return
	super.ok(result, action)


func pday() -> int:
	return cal_day(state.now()) - praca_start_day + 1


func mark(name: String) -> void:
	if not praca_milestones.has(name):
		praca_milestones[name] = {"day": pday(), "cal": cal_day(state.now()),
			"hour": snappedf(fposmod(state.now() - initial_midnight, 86400.0) / 3600.0, 0.1)}


func observe(changed: bool = true) -> void:
	super.observe(changed)
	if praca_start_day <= 1 or not changed:
		return
	var level: int = state.courage_level()
	if level != last_courage:
		last_courage = level
		courage_day[str(level)] = pday()
	for id: String in state.progress.claimed_quests:
		if not praca_claim_day.has(id):
			praca_claim_day[id] = pday()


# ---------------------------------------------------------------- passeio

func sleep_a_bit() -> void:
	# Energia baixa: o Tiro dorme e o robô volta na próxima sessão marcada.
	if not state.dog.sleeping:
		state.set_sleeping(true)
	leave_until(state.now() + 2.0 * 3600.0)
	if state.dog.sleeping:
		state.set_sleeping(false)


## Relatório de uma pessoa: pula bem uma parte dos obstáculos (`green` = a habilidade), cava parte dos cheiros, segura parte
## dos sustos e cumprimenta quem aparece. A pontuação sai do `LeashRules.tally`, como na tela.
func report_for(plan: Dictionary) -> Dictionary:
	var rules: GDScript = load("res://scripts/state/leash_rules.gd")
	var results := {}
	var dug: Array = []
	var held: Array = []
	var powers: Array = []
	var n_scent := 0
	var n_scare := 0
	for event: Dictionary in plan.events:
		var kind := str(event.kind)
		var i := int(event.i)
		if kind == "power":
			if float((i * 53) % 100) / 100.0 < float(q.green):
				powers.append(i)
		elif kind in ["obstacle", "treat", "bone"]:
			var roll := float((i * 37) % 100) / 100.0
			var skill := float(q.green)
			var grade := "perfect" if roll < skill * 0.6 else ("good" if roll < skill else "miss")
			if kind == "bone" and grade == "miss":
				continue  # o osso dourado nunca tem nota "miss": quem erra deixa o osso sem nota
			results[str(i)] = grade
		elif kind == "scent":
			n_scent += 1
			if float(n_scent) <= ceil(float(q.sniff) * 10.0) and (q.sniff >= 1.0 or n_scent % 2 == 1):
				dug.append(i)
		elif kind == "story":
			held.append(i)
		elif kind == "scare":
			n_scare += 1
			if q.hold >= 1.0 or n_scare % 2 == 1:
				held.append(i)
	var greeted: Array = []
	if bool(q.greet):
		greeted = _plan_friends(plan)
	var report := {"elapsed": float(plan.duration) + 2.0, "results": results, "dug": dug, "held": held, "powers": powers, "greeted": greeted, "level": int(plan.get("level", 1))}
	var total: Dictionary = rules.call("tally", plan, report, rules_data())
	report["score"] = int(total.score)
	report["max_combo"] = int(total.max_combo)
	return report


func rules_data() -> Dictionary:
	return db.leash


func _plan_friends(plan: Dictionary) -> Array:
	var rules: GDScript = load("res://scripts/state/leash_rules.gd")
	return rules.call("plan_friends", plan)


## Uma rodada do Passear junto. Devolve o resultado ({} se não deu para começar).
func walk(route: String, buddy: String = "", filler: bool = false) -> Dictionary:
	if filler and session_walks >= int(q.walks):
		return {}
	var error: String = state.leash_walk_error(route)
	if error != "" and ("cansado" in error or "dormindo" in error):
		sleep_a_bit()
		error = state.leash_walk_error(route)
	if error != "":
		stuck_log.append("passeio %s: %s" % [route, error])
		return {}
	action("passeio")
	var plan: Dictionary = state.start_leash_walk(route, buddy)
	if plan.has("error"):
		stuck_log.append("começar %s: %s" % [route, str(plan.error)])
		return {}
	state.advance_clock(float(plan.duration) + 1.0)
	action("passeio")
	var result: Dictionary = state.leash_walk_finish(str(plan.id), report_for(plan))
	if result.has("error"):
		errors.append("Passeio %s · %s" % [route, str(result.error)])
		state.cancel_leash_walk(str(plan.id))
		return {}
	walks_junto += 1
	session_walks += 1
	walk_log.append("d%d %s +%d ♥%d%s" % [pday(), route, int(result.courage), state.courage(), " ★" + str(result.level_up) if int(result.level_up) > 0 else ""])
	return result


## Caminho que o objetivo/missão pede (o primeiro aberto que serve ao que falta).
func route_for_friend(id: String) -> String:
	for route: String in db.walks.walks:
		var block: Dictionary = db.walks.walks[route].get("leash", {})
		if str(block.get("friend", "")) == id and state.leash_walk_error(route) in ["", "Tiro está cansado: deixe ele dormir", "Tiro está dormindo"]:
			return route
	return ""


func story_route(quest: String) -> String:
	for id: String in db.leash.story_events:
		var event_quest := str(db.leash.story_events[id].quest)
		if event_quest == quest or str(db.quests.get(event_quest, {}).get("shared_with", "")) == quest:
			return str(db.leash.story_events[id].route)
	return ""


## Rota do dia a dia: uma aberta que ainda não deu um caminho novo (caminho novo = coragem + conta para o Aventureiro).
func best_route() -> String:
	var order := ["park_lookout", "sunset_walk", "forest_trail", "flower_street", "park_loop"]
	var unseen := ""
	for route in order:
		if state.leash_walk_error(route) in ["", "Tiro está cansado: deixe ele dormir", "Tiro está dormindo"]:
			if state.progress.stat("route:" + route) == 0 and unseen == "":
				unseen = route
	if unseen != "":
		return unseen
	for route in order:
		if state.leash_walk_error(route) in ["", "Tiro está cansado: deixe ele dormir", "Tiro está dormindo"]:
			return route
	return "park_loop"


## Passeia `n` vezes na sessão (a 1ª rodada de cada período paga a coragem cheia).
func walks_session(route: String) -> void:
	for i in int(q.walks):
		if walk(route).is_empty():
			break


# ---------------------------------------------------------------- recursos

func collect(station: String) -> String:
	var queue: Array = state.station(station).queue
	if queue.is_empty():
		return ""
	var job: Dictionary = queue.back()
	wait_for_work(maxf(0.0, float(job.ready_at) - state.now()) + 1.0)
	var item := str(job.job.output)
	for entry: Dictionary in queue:
		make_space({str(entry.job.output): int(entry.job.qty) + 1})
	action("produção")
	var got: Dictionary = state.collect(station)
	if not got.has(item) and state.station(station).queue.has(job):
		stuck_log.append("recolher %s agora=%s pronto=%s erro=%s geladeira=%s/%s" % [item, str(state.now()), str(job.ready_at), state.storage_error({item: int(job.job.qty)}), state.storage_used("fridge"), state.storage_capacity("fridge")])
	return item

const KEEPN := {"wood": 6, "stone": 3, "plank": 6, "stick": 4, "milk": 2, "wheat": 2}
const KEEP := ["stick_chew", "first_leash", "crate", "stool", "fishing_line", "growth_kibble", "fish_stew",
	"carrot_snack", "golden_stew", "dog_food", "bait_worm", "bait_dough", "shiny_pebble", "brick", "golden_worm", "fish_golden"]


## Abre espaço vendendo o que sobra no depósito (nunca o que a história, a carroça ou o Tiro vão usar).
func make_space(gain: Dictionary) -> void:
	var shortage: Dictionary = state.storage_shortage(gain)
	for guard in 40:
		if shortage.is_empty():
			break
		var sold := false
		var items: Array = state.inventory.counts.keys()
		items.sort_custom(func(a: String, b: String) -> bool: return state.inventory.count(a) > state.inventory.count(b))
		for item: String in items:
			var keep: int = 3 if item in ["carrot", "potato", "corn", "oat", "egg"] else (999 if item in KEEP else int(KEEPN.get(item, held.get(item, 0))))
			if gain.has(item):
				keep = maxi(keep, 3)
			if state.storage_of(item) != shortage.depot or state.inventory.count(item) <= keep:
				continue
			action("banca")
			if state.sell(item, mini(state.inventory.count(item) - keep, 4), "farm") == "":
				sold = true
				break
		if not sold:
			break
		shortage = state.storage_shortage(gain)
	if not shortage.is_empty():
		var contents := {}
		for item: String in state.inventory.counts:
			if state.storage_of(item) == shortage.depot and state.inventory.count(item) > 0:
				contents[item] = state.inventory.count(item)
		stuck_log.append("cheio %s para %s: %s guardados %s" % [str(shortage.depot), str(gain), str(contents), str(held)])
		return

## Garante moedas para uma compra, registrando quanto tempo faltaram (a história não trava: o robô vende a horta).
func need_coins(amount: int, label: String) -> bool:
	if state.coins >= amount:
		if coin_need.has(label) and not coin_need[label].has("ok"):
			coin_need[label]["ok"] = pday()
		return true
	if not coin_need.has(label):
		coin_need[label] = {"first": pday(), "short": amount - state.coins}
	# vende o excedente do que o jogador já tem (nunca o que a história pede)
	for item in ["potato", "carrot", "pumpkin", "corn", "egg", "oat_biscuit"]:
		var surplus: int = state.inventory.count(item) - 4
		if surplus > 0 and state.coins < amount:
			action("banca")
			state.sell(item, mini(surplus, 6), "farm")
	if state.coins >= amount:
		coin_need[label]["ok"] = pday()
		return true
	return false


## Colhe uma horta de renda: planta tudo e vende o que sobra (o dinheiro da semana nunca acaba para quem planta).
func farm_round() -> void:
	crop("carrot", maxi(4, state.inventory.count("carrot") + 4))
	if state.progress.claimed_quests.has("farm_cow_barn"):
		pass


func gather(activity: String) -> bool:
	if not state.progress.activity.is_empty() and state.collect_activity_error() == "":
		action("natureza")
		state.collect_activity()
	var gain: Dictionary = db.progression.activities[activity].rewards.get("items", {})
	if not state.storage_shortage(gain).is_empty():
		stuck_log.append("sem espaço para %s: %s" % [str(gain), str(state.inventory.counts)])
		return false
	var error: String = state.start_activity(activity)
	if error != "":
		stuck_log.append("atividade %s: %s" % [activity, error])
		return false
	action("natureza")
	wait_for_work(maxf(float(state.progress.activity.ready_at) - state.now(), 0.0) + 1.0)
	action("natureza")
	return state.collect_activity() == ""


## Madeira, gravetos e pedra da mata (a rota `lane` dá madeira em 2 min, `woodcutting` mais, `pebbles` pedra).
func get_material(item: String, qty: int) -> bool:
	for guard in 14:
		if state.inventory.count(item) >= qty:
			return true
		var activity := "pebbles" if item == "stone" else "lane"
		if item == "wood" and qty - state.inventory.count("wood") >= 4:
			activity = "woodcutting"
		if not gather(activity):
			return false
	return state.inventory.count(item) >= qty


## Pesca na lagoa até o nível pedido (a vara de molinete exige nível 2).
func level_fishing(level: int) -> void:
	for guard in 30:
		if state.requirement_error({"fishing_level": level}) == "":
			return
		if state.inventory.count("bait_worm") == 0:
			buy("worm_pack")
		catch_fish()


func make(recipe_id: String, qty: int = 1) -> bool:
	var def: Dictionary = db.recipes[recipe_id]
	if def.get("requirements", {}).has("fishing_level"):
		level_fishing(int(def.requirements.fishing_level))
	if state.requirement_error(def.get("requirements", {})) != "":
		return false
	for i in qty:
		for item: String in def.get("inputs", {}):
			var need: int = int(def.inputs[item])
			if state.inventory.count(item) < need:
				if item in ["wood", "stone"]:
					if not get_material(item, need):
						return false
				elif db.crops.has(item):
					crop(item, need)
				elif item == "plank":
					if not make("plank", need - state.inventory.count(item)):
						return false
				elif item == "stick":
					if not make("cut_sticks", ceili(float(need - state.inventory.count(item)) / 2.0)):
						return false
				elif item == "fishing_line":
					if not need_coins(60, "carretel"):
						return false
					buy("fishing_line_pack")
				else:
					stuck_log.append("falta %s para %s" % [item, recipe_id])
					return false
		var station := str(def.station)
		if not state.station(station).queue.is_empty():
			collect(station)
		action("produção")
		var error: String = state.cook_many(recipe_id, 1, 1, false) if not def.has("output_rod") else state.cook_many(recipe_id, 1)
		if error != "":
			stuck_log.append("receita %s: %s" % [recipe_id, error])
			return false
		if def.has("output_rod"):
			wait_for_work(float(def.seconds) + 1.0)
			action("produção")
			state.collect(station)
		else:
			collect(station)
	return true


func ensure_item(item: String, need: int) -> bool:
	if item in ["wood", "stone"]:
		return get_material(item, need)
	if item == "stick":
		return make("cut_sticks", ceili(float(need - state.inventory.count(item)) / 2.0))
	if db.crops.has(item):
		crop(item, need)
		return true
	for rid: String in db.recipes:
		if str(db.recipes[rid].get("output", "")) == item and not bool(db.recipes[rid].get("hidden", false)):
			return make(rid, ceili(float(need - state.inventory.count(item)) / float(db.recipes[rid].get("qty", 1))))
	return false


func buy_build(id: String) -> bool:
	if state.has_upgrade(id):
		return true
	var def: Dictionary = db.progression.upgrades[id]
	if state.upgrade_error(id) == "" or str(state.upgrade_error(id)).begins_with("Falt"):
		for item: String in def.get("materials", {}):
			var need: int = int(def.materials[item])
			if state.inventory.count(item) < need:
				ensure_item(item, need)
		if not need_coins(int(def.cost), "obra:" + id):
			return false
		action("sítio")
		var error: String = state.buy_upgrade(id)
		if error != "":
			stuck_log.append("obra %s: %s" % [id, error])
			return false
		return true
	stuck_log.append("obra %s: %s" % [id, state.upgrade_error(id)])
	return false


# ---------------------------------------------------------------- objetivos

func active_ids() -> Array[String]:
	var ids: Array[String] = []
	var main: String = state.progress.current_main_quest()
	if main == "":
		return ids
	ids.append(main)
	var shared := str(db.quests[main].get("shared_with", ""))
	if shared != "":
		var line := str(db.quests[shared].get("line", ""))
		var active := str(state.progress.active_steps().get(line, ""))
		if active != "" and active not in ids:
			ids.append(active)
	return ids


func claim_ready() -> bool:
	var did := false
	for id in active_ids():
		if "espaço" in state.quest_error(id):
			make_space(db.quests[id].get("rewards", {}).get("items", {}))
		if state.quest_error(id) == "" and not state.progress.claimed_quests.has(id):
			action("história")
			ok(state.claim_quest(id), id)
			did = true
	return did


func goal_done(goal: Dictionary) -> bool:
	return state.goal_value(goal) >= int(goal.get("target", 1))


## Tenta adiantar um objetivo; devolve true se fez alguma coisa.
func pursue(goal: Dictionary, qid: String) -> bool:
	var key := str(goal.get("key", ""))
	var type := str(goal.get("type", ""))
	match type:
		"week_delivered":
			if state.inventory.count(key) > 0:
				action("crescimento")
				return state.deliver_growth(key) == ""
			return false
		"owned":
			return buy_build(key)
		"courage":
			return not walk(best_route(), "", true).is_empty()
		"quest", "growth":
			return false
	# stat
	if key in ["play_air", "play_run"]:
		var arcade_kind := key.trim_prefix("play_")
		action("quintal")
		var arcade_round: Dictionary = state.start_yard_round(arcade_kind)
		if arcade_round.has("error"):
			stuck_log.append("quintal %s: %s" % [arcade_kind, str(arcade_round.error)])
			return false
		state.advance_clock(float(state.yard_arcade_rules(arcade_kind).seconds))
		return bool(state.yard_arcade_finish(int(arcade_round.get("id", -1)), 20).get("done", false))
	if key == "leash_training":
		action("treino na coleira")
		return state.finish_leash_training() == ""
	if key == "park_tour":
		action("praça")
		state.finish_park_tour()
		return true
	if key == "growth_tour":
		action("crescimento")
		state.finish_growth_tour()
		return true
	if key == "forest_tour":
		action("bosque")
		state.finish_forest_tour()
		return true
	if key == "growth_check":
		action("crescimento")
		state.finish_growth_check()
		return true
	if key.begins_with("photo_open:"):
		var photo := key.get_slice(":", 1)
		if state.photo_sealed(photo) > 0:
			action("álbum")
			return state.open_photo_card(photo) == ""
		stuck_log.append("foto %s ainda não chegou" % photo)
		return false
	if key.begins_with("leash_walk:"):
		return not walk(key.get_slice(":", 1)).is_empty()
	if key.begins_with("route:"):
		return not walk(key.get_slice(":", 1)).is_empty()
	if key.begins_with("talk:"):
		action("praça")
		state.talk_to(key.get_slice(":", 1))
		return true
	if key.begins_with("friend_met:"):
		var friend := key.get_slice(":", 1)
		if friend in state.friends_present() and state.greet_friend_error(friend) == "":
			action("praça")
			return state.greet_friend(friend) == ""
		var route := route_for_friend(friend)
		if route == "":
			stuck_log.append("amigo %s sem caminho aberto" % key)
			return false
		return not walk(route).is_empty()
	if key == "calm":
		var route := story_route(qid)
		if route == "":
			route = best_route()
		return not walk(route).is_empty()
	if key.begins_with("play_duo:"):
		return duo(key.get_slice(":", 1))
	if key.begins_with("trick_learned:"):
		action("praça")
		var error: String = state.learn_trick(key.get_slice(":", 1))
		if error != "":
			stuck_log.append("truque %s: %s" % [key, error])
		return error == ""
	if key.begins_with("activity:"):
		return gather(key.get_slice(":", 1))
	if key.begins_with("produce:"):
		return produce(key.get_slice(":", 1))
	if key == "cart_item:crate":
		return cart_wood("cart_wood_crate")
	if key == "buy_animal:cow_barn":
		return cow()
	if key == "harvest:wheat":
		if state.requirement_error(db.crops.wheat.get("requirements", {})) != "":
			return false
		crop("wheat", 2)
		return true
	if key == "rod:reel_rod":
		return make("reel_rod")
	if key == "fish_big":
		return big_fish()
	if key.begins_with("cook_named:") or key.begins_with("feed_named:"):
		return milk_porridge()
	if key.begins_with("feed:"):
		return feed_item(key.get_slice(":", 1))
	if key == "friend_level":
		return gift_round(3)
	if key.begins_with("friend_gift:"):
		return gift(key.get_slice(":", 1))
	stuck_log.append("objetivo sem ação: %s %s (%s)" % [type, key, qid])
	return false


func produce(item: String) -> bool:
	for rid: String in db.recipes:
		var def: Dictionary = db.recipes[rid]
		if str(def.get("output", "")) == item and not bool(def.get("hidden", false)):
			if item == "milk":
				return milk()
			if item == "fish_stew":
				return fish_stew()
			return make(rid)
	stuck_log.append("sem receita para %s" % item)
	return false


func cart_wood(order: String) -> bool:
	var def: Dictionary = db.progression.cart_catalog[order]
	for item: String in def.items:
		if state.inventory.count(item) < int(def.items[item]):
			var rid := item
			if not db.recipes.has(rid) or str(db.recipes[rid].get("output", "")) != item:
				rid = ""
				for r: String in db.recipes:
					if str(db.recipes[r].get("output", "")) == item:
						rid = r
						break
			if rid == "" or not make(rid, int(def.items[item]) - state.inventory.count(item)):
				return false
	if order not in state.cart_order_ids():
		stuck_log.append("pedido %s não está na carroça de hoje" % order)
		return false
	action("carroça")
	var error: String = state.fulfill_order(order)
	if error != "":
		stuck_log.append("pedido %s: %s" % [order, error])
	return error == ""


## Algum gasto da fase está esperando moedas (o robô só aceita pedidos de madeira de graça quando precisa do dinheiro).
func coin_pressure() -> bool:
	for label: String in coin_need:
		if not coin_need[label].has("ok"):
			return true
	return false


## Pedidos de madeira de hoje na carroça, do mais barato de fazer (gravetos, caixote, banquinho...) ao mais caro.
func wood_orders() -> void:
	if in_service or state.shop_error("week_cart") != "":
		return
	for id: String in state.cart_order_ids():
		var def: Dictionary = db.progression.cart_catalog[id]
		if str(def.get("kind", "")) != "wood" or state.cart_order_delivered(id):
			continue
		if state.requirement_error(def.get("requirements", {})) != "":
			continue
		var cheap := true
		for item: String in def.items:
			var rid := ""
			for r: String in db.recipes:
				if str(db.recipes[r].get("output", "")) == item:
					rid = r
			if rid != "" and state.requirement_error(db.recipes[rid].get("requirements", {})) != "":
				cheap = false
		if cheap:
			cart_wood(id)


func cow() -> bool:
	if not state.has_upgrade("cow_barn"):
		return buy_build("cow_barn")
	if not need_coins(state.animal_price("cow_white"), "vaca"):
		return false
	action("curral")
	return state.buy_animal("cow_white") == ""


func milk() -> bool:
	if state.animal_count("cow_barn") == 0:
		return cow()
	if state.requirement_error(db.crops.wheat.get("requirements", {})) != "":
		return false
	crop("wheat", 2)
	if not state.station("cow_barn").queue.is_empty():
		collect("cow_barn")
		return true
	action("curral")
	var error: String = state.cook_many("milk", 1)
	if error != "":
		stuck_log.append("leite: " + error)
		return false
	collect("cow_barn")
	return true


func milk_porridge() -> bool:
	if state.inventory.count("milk") == 0:
		return milk()
	var item := ""
	if state.progress.stat("cook_named:mingau_aveia_leite") == 0:
		banana("mingau")
		dish("mingau", {"oat": 1, "banana": 1, "milk": 1})
	for id: String in state.inventory.counts:
		if state.inventory.count(id) > 0 and id.begins_with("dish_mingau") and "leite" in id:
			item = id
			break
	if item == "":
		return false
	action("cuidar")
	return bool(state.feed(item))


## Peixe grande (capítulo 16): vara de molinete e massa de milho, tudo pelas ações reais da pesca.
func big_fish() -> bool:
	if state.current_rod() != "reel_rod":
		return make("reel_rod")
	for guard in 6:
		if int(state.progress.stat("fish_big")) > 0:
			return true
		action("lagoa")
		if state.inventory.count("bait_dough") == 0:
			buy("dough_pack")
		if state.cast("bait_dough", 2, false) != "":
			return false
		wait_for_work(float(state.fishing.cast.get("wait", 0.0)) + 0.1)
		action("lagoa")
		if state.hook() != "":
			state.miss_bite()
			continue
		state.finish_fishing({"caught": true, "score": 0.9, "perfect": false, "chest": false})
	return int(state.progress.stat("fish_big")) > 0


func fish_stew() -> bool:
	if state.current_rod() != "reel_rod":
		return make("reel_rod")
	for guard in 6:
		for fish in ["fish_carp", "fish_pacu", "fish_tambaqui"]:
			if state.inventory.count(fish) > 0:
				crop("carrot", 1)
				crop("potato", 1)
				action("fogão")
				var rid: String = "fish_stew_" + fish.trim_prefix("fish_")
				if state.cook_many(rid, 1) == "":
					collect("stove")
					return true
		action("lagoa")
		var bait := "bait_dough" if state.inventory.count("bait_dough") > 0 else "bait_worm"
		if state.inventory.count(bait) == 0:
			buy("worm_pack")
		if state.cast(bait, 2, false) != "":
			return false
		wait_for_work(float(state.fishing.cast.get("wait", 0.0)) + 0.1)
		action("lagoa")
		if state.hook() != "":
			state.miss_bite()
			continue
		state.finish_fishing({"caught": true, "score": 0.9, "perfect": false, "chest": false})
	return false


func feed_item(item: String) -> bool:
	if item == "fish_stew":
		if state.inventory.count("fish_stew") == 0 and not fish_stew():
			return false
	elif state.inventory.count(item) == 0:
		return false
	action("cuidar")
	return bool(state.feed(item))


## Faz o petisco favorito do amigo (o que o robô sabe fazer), só quando ele já está na Praça.
func friend_treat(friend: String) -> void:
	match friend:
		"pipoca":
			if state.inventory.count("carrot_snack") == 0:
				make("carrot_snack")
		"mel":
			if state.friend_like_count(friend) == 0:
				if state.inventory.count("milk") == 0 and not milk():
					return
				dish("biscoito", {"oat": 1, "milk": 1})
		"fred":
			if state.friend_like_count(friend) == 0:
				make("sweet_potato_chips")
		"bolota":
			if state.friend_like_count(friend) == 0:
				if state.inventory.count("milk") == 0 and not milk():
					return
				banana("bolota")
				dish("petisco", {"banana": 1, "milk": 1})


func gift(friend: String) -> bool:
	if friend not in state.friends_present():
		return false
	if state.give_friend_error(friend).begins_with("Falta"):
		friend_treat(friend)
	if state.give_friend_error(friend) != "":
		stuck_log.append("petisco %s: %s" % [friend, state.give_friend_error(friend)])
		return false
	action("praça")
	return state.give_friend(friend) == ""


## Um petisco para cada amigo presente que ainda não tem `hearts` corações (só quem o robô sabe agradar).
func gift_round(hearts: int) -> bool:
	var did := false
	for f: String in ["pipoca", "mel", "bolota", "fred"]:
		if f in state.friends_present() and state.friend_unlocked(f) and state.friend_hearts(f) < hearts:
			did = gift(f) or did
	return did


func duo(friend: String) -> bool:
	var plan: Dictionary = state.start_duo(friend)
	if plan.has("error"):
		stuck_log.append("duo %s: %s" % [friend, str(plan.error)])
		return false
	for i in int(state.yard_rules().throws):
		action("quintal")
		state.yard_throw(int(plan.id), Vector2(8.0, -45.0))
		state.advance_clock(1.6)
		state.yard_finish_throw(int(plan.id), false)
	duo_done += 1
	return true


## Pedidos do Aventureiro que não vêm da história: peça a peça, só ações reais.
func grow_reqs() -> bool:
	var info: Dictionary = state.growth_info()
	if info.next.is_empty() or str(info.next.id) != "explorer":
		return false
	var did := false
	for row: Dictionary in info.requirements:
		if bool(row.done):
			continue
		var id := str(row.id)
		match id:
			"leash":
				if state.inventory.count("first_leash") > 0:
					action("crescimento")
					did = state.deliver_growth("first_leash") == "" or did
			"key":
				if state.inventory.count("stick_chew") > 0:
					action("crescimento")
					did = state.deliver_growth("stick_chew") == "" or did
			"walks", "routes", "courage":
				if state.courage_level() >= 1 or state.leash_walk_error("park_loop") == "":
					did = not walk(best_route(), "", true).is_empty() or did
			"friends":
				did = gift_round(1) or did
			"tricks":
				for trick in ["talk", "roll"]:
					if not bool(state.progress.tricks.get(trick, false)) and state.learn_trick_error(trick) == "":
						action("praça")
						did = state.learn_trick(trick) == "" or did
			"meals":
				if state.inventory.count("growth_kibble") == 0 and state.has_upgrade("chicken_coop"):
					eggs(1)
					did = make("growth_kibble") or did
				if state.inventory.count("growth_kibble") > 0:
					action("cuidar")
					did = bool(state.feed("growth_kibble")) or did
			"milk_meal":
				did = milk_porridge() or did
			"fish_meal":
				did = feed_item("fish_stew") or did
	return did


func daily_extras() -> void:
	var before := errors.size()
	super.daily_extras()
	while errors.size() > before:
		stuck_log.append("extras: " + str(errors.pop_back()))


func is_walk_goal(goal: Dictionary) -> bool:
	var key := str(goal.get("key", ""))
	return str(goal.get("type", "")) == "courage" or key.begins_with("leash_walk:") or key.begins_with("route:") or key == "calm" or key.begins_with("friend_met:")


func praca_tick(walks_only: bool = false) -> bool:
	tick_count += 1
	var did := claim_ready()
	if state.growth.phase == "teething" and state.grow_error() == "":
		action("crescimento")
		ok(state.grow(), "Virar Aventureiro")
		mark("aventureiro")
		claim_ready()
		return true
	var ids := active_ids()
	for qid in ids:
		for goal: Dictionary in db.quests[qid].goals:
			if goal_done(goal) or (walks_only and not is_walk_goal(goal)):
				continue
			if pursue(goal, qid):
				did = true
				break
		if did:
			break
	if not did and not walks_only:
		did = grow_reqs()
	if claim_ready():
		did = true
	return did


var in_hook := false


## O Passear junto abre cada sessão (a coragem cheia é uma por período): primeiro os que a história pede, depois os da rotina.
func walk_hook() -> void:
	if in_hook or in_service or state.growth.phase == "explorer" or praca_start_day <= 1:
		return
	in_hook = true
	session_walks = 0
	for i in 6:
		if state.growth.phase == "explorer" or not praca_tick(true):
			break
	while session_walks < int(q.walks) and state.growth.phase != "explorer":
		if walk(best_route(), "", true).is_empty():
			break
	# Quem vem à Praça ganha o petisco favorito (corações viram requisito do Aventureiro e missão da Nina).
	if coin_pressure():
		wood_orders()
	var friends_goal: bool = state.growth.phase == "teething" and state.friends_with_hearts(1) < 3
	if friends_goal:
		gift_round(1)
	in_hook = false


func start_session() -> void:
	if praca_start_day > 1 and state.dog.sleeping:
		state.set_sleeping(false)
	super.start_session()
	walk_hook()


## Antes de sair o jogador põe o Tiro para dormir quando a energia está baixa (é o que devolve a energia do próximo passeio).
func close_session() -> void:
	if active_session and praca_start_day > 1 and not state.dog.sleeping and state.dog.get_need("energy", state.now()) < 70.0:
		state.set_sleeping(true)
	super.close_session()


func praca_session() -> void:
	var info: Dictionary = state.growth_info()
	var left: Array = []
	if not info.next.is_empty():
		for row: Dictionary in info.requirements:
			if not bool(row.done):
				left.append(str(row.id))
	sess_log.append("d%d %.1fh main %s falta %s" % [pday(), fposmod(state.now() - initial_midnight, 86400.0) / 3600.0, state.progress.current_main_quest(), str(left)])
	daily_extras()
	var count := 0
	var empty := 0
	while count < 60:
		count += 1
		if not praca_tick():
			empty += 1
			if empty >= 2:
				break
		else:
			empty = 0
		if state.growth.phase == "explorer" or errors.size() > 0:
			break
	# passeios extras da sessão (o jogador gosta de passear): coragem do período e caminhos novos
	if state.growth.phase != "explorer" and q.walks > 1:
		while session_walks < int(q.walks):
			if walk(best_route(), "", true).is_empty():
				break


func chapter_eleven() -> void:
	super.chapter_eleven()
	if not errors.is_empty():
		return
	praca_start_day = cal_day(state.now())
	praca_milestones.clear()
	mark("dentinhos")
	last_courage = state.courage_level()
	walk_hook()
	if profile == "perde_dia":
		skip_days.append(praca_start_day + LOST_PRACA_DAY - 1)
	var last_phase_day := 0
	for iteration in 600:
		praca_session()
		if state.growth.phase == "explorer" or not errors.is_empty():
			break
		if state.courage_level() >= 2:
			mark("degrau2")
		if state.courage_level() >= 4:
			mark("degrau4")
		if state.progress.claimed_quests.has("farm_cow_barn"):
			mark("curral")
		if pday() > 40:
			errors.append("Praça: passou de 40 dias sem virar Aventureiro")
			break
		leave_until(maxf(state.now() + 60.0, next_slot(state.now() + 60.0)))
	if state.growth.phase == "explorer":
		mark("aventureiro")


func goals_now() -> Array:
	var out: Array = []
	for qid in active_ids():
		for goal: Dictionary in db.quests[qid].goals:
			out.append("%s %s %s/%s err=%s" % [qid, str(goal.get("key", "")), str(state.goal_value(goal)), str(goal.get("target", 1)), state.quest_error(qid)])
	return out


func measure_praca(name: String) -> Dictionary:
	q = QUALITY[name]
	var result := measure_sessions(name)
	var missing: Array = []
	var info: Dictionary = state.growth_info()
	if not info.next.is_empty():
		for row: Dictionary in info.requirements:
			if not bool(row.done):
				missing.append("%s %s/%s" % [str(row.id), str(row.get("have", "")), str(row.get("need", ""))])
	result["praca"] = {"milestones": praca_milestones, "claim_day": praca_claim_day, "courage_level_day": courage_day,
		"courage": state.courage(), "walks": walks_junto, "walk_log": walk_log, "stuck": stuck_log.slice(0, 60), "sessions": sess_log, "stuck_tail": stuck_log.slice(-12), "coin_need": coin_need,
		"duos": duo_done, "missing": missing, "ticks": tick_count, "chapter": state.progress.chapter_index(),
		"main": state.progress.current_main_quest(), "praca_days": pday(), "coins": state.coins, "goals_now": goals_now()}
	return result
