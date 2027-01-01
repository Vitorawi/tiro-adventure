extends "res://tests/helpers/week_economy_route.gd"

## O robô entra e sai em horários do perfil, espera a produção dentro da sessão só quando é curta
## (senão sai e volta na próxima sessão), dá as refeições ao vivo na janela e usa a tigela de dois
## lugares antes de sair. Só ações reais do GameState: sem dev_*, sem depósito ilimitado, sem ready_at forçado.

## Perfis: horas de entrada, minutos de jogo por sessão (depois da primeira), dias de calendário que faltam.
const PROFILES := {
	"muito": {"hours": [8, 11, 14, 17, 20], "cap": 30.0, "skip": []},
	"regular": {"hours": [8.5, 19.5], "cap": 45.0, "skip": []},
	"perde_dia": {"hours": [8.5, 19.5], "cap": 45.0, "skip": [4]},
}
## Espera de até quatro minutos fica dentro da sessão (o jogador faz outra coisa); mais que isso, ele sai.
const STAY := 240.0
## Tempo de leitura e de gesto de uma pessoa (o robô é instantâneo): segundos extras por tipo de painel, além dos 3 s por toque.
const READ := {"chegada": 150.0, "história": 35.0, "crescimento": 45.0, "álbum": 90.0, "cuidar": 8.0, "mapa": 15.0, "sítio": 10.0,
	"horta": 6.0, "banca": 10.0, "fogão": 20.0, "produção": 6.0, "aula": 8.0, "quintal": 6.0, "lagoa": 15.0, "carroça": 15.0,
	"show": 8.0, "almoço": 20.0, "pomar": 6.0, "livro": 30.0, "cuidado": 8.0, "desejo": 15.0, "galinheiro": 8.0, "casa": 10.0, "montinho": 15.0}

var hours: Array = []
var cap_minutes := 30.0
var skip_days: Array = []
var protect := true
var in_service := false
var sess_acc := 0.0
var wait_in := 0.0
var max_wait := 0.0
var chap_cum := {}
var phase_cum := {}
var min_coins := 999999
var full_hits := {"silo": 0, "fridge": 0, "warehouse": 0, "chest": 0}
var first_session_min := 0.0
var secret_log := {"worm": 0, "fish": 0, "stew": 0, "extra_paws": 0}
var long_waits: Array = []
## Etapa B da economia da semana: pratos reservados para a carroça (o serviço de refeições não os come),
## compras do robô com o caixa (id -> dia de calendário da primeira compra), renda por fonte e moedas que faltaram.
var held := {}
var cart_mode := false
var bought := {}
var income_src := {"carroça": 0, "banca": 0, "história": 0, "outros": 0}
var income_other := {}
var funds_calls := 0
var funds_short := 0
var cart_done := 0
var grandma_done: Array = []
var depot_full_days := {"silo": [], "fridge": []}


func cal_day(t: float) -> int:
	return int(floor((t - initial_midnight) / 86400.0)) + 1


func next_slot(t: float, honor_skips: bool = true) -> float:
	var number := cal_day(t)
	for step in 400:
		var n := number + step
		if honor_skips and n in skip_days:
			continue
		for h in hours:
			var at_time := initial_midnight + float(n - 1) * 86400.0 + float(h) * 3600.0
			if at_time >= t - 1.0:
				return at_time
	return t


func sess_total() -> float:
	return sess_acc + (state.now() - session_start if active_session else 0.0)


func close_session() -> void:
	if active_session:
		day.sessions_seconds += state.now() - session_start
		sess_acc += state.now() - session_start
		active_session = false


func start_session() -> void:
	while rows.size() < cal_day(state.now()):
		open_day(rows.size() + 1)
	day.sessions += 1
	session_start = state.now()
	active_session = true
	serve_live()
	if not off.contains("buy"):
		buy_extras()  # quem entra com dinheiro no bolso já compra o que queria


func observe(changed: bool = true) -> void:
	var before := last_balance
	var buying := collecting_purchase
	super.observe(changed)
	var gained: int = state.coins - before
	if changed and not buying and gained > 0:
		var source := last_panel if last_panel in ["carroça", "banca", "história"] else "outros"
		income_src[source] += gained
		var detail := "outros:" + last_panel
		if source == "outros":
			income_other[detail] = int(income_other.get(detail, 0)) + gained
		var by_day: Dictionary = day.get("income_src", {})
		by_day[source] = int(by_day.get(source, 0)) + gained
		day["income_src"] = by_day
	min_coins = mini(min_coins, state.coins)
	var cal := cal_day(state.now())
	var chapter: int = state.progress.chapter_index()
	for n in range(1, chapter):
		if not chap_cum.has(str(n)):
			chap_cum[str(n)] = {"day": cal, "touch": touch_total, "wait": wait_in, "sess": sess_total(), "coins": state.coins}
	var phase: String = state.growth.phase
	if phase != "newborn" and not phase_cum.has(phase):
		phase_cum[phase] = {"day": cal, "hour": snappedf(fposmod(state.now() - initial_midnight, 86400.0) / 3600.0, 0.1)}
	for depot in ["silo", "fridge", "warehouse", "chest"]:
		if state.storage_used(depot) >= state.storage_capacity(depot):
			full_hits[depot] += 1


## Esperar a produção: curta, fica na sessão; longa (ou sessão já cheia), sai e volta na próxima entrada depois do pronto.
func wait_for_work(seconds: float) -> void:
	max_wait = maxf(max_wait, seconds)
	var over: bool = active_session and not protect and (state.now() - session_start) >= cap_minutes * 60.0
	if in_service or protect or (seconds <= STAY and not over):
		day.wait_seconds += seconds
		wait_in += seconds
		state.advance_clock(seconds)
		return
	long_waits.append("c%d:%.0f" % [int(state.progress.chapter_index()), seconds / 60.0])
	leave_until(state.now() + seconds)


func time_action(panel: String, touches: int) -> void:
	if active_session and not in_service and not protect and (state.now() - session_start) >= cap_minutes * 60.0:
		leave_until(state.now())
	super.time_action(panel, touches)
	var extra: float = float(READ.get(panel, 0.0)) + (40.0 if panel == "fogão" and cooking_stars > 1 else 0.0)
	touch_total += extra
	day.touch_seconds += extra
	state.advance_clock(extra)
	if not in_service and active_session:
		serve_live()


## Sai (guarda a refeição na tigela), passa o tempo fora do jogo e entra na primeira sessão marcada depois de `ready`.
func leave_until(ready: float) -> void:
	if in_service:
		state.advance_clock(maxf(0.0, ready - state.now()))
		return
	var target := next_slot(ready)
	serve_live()
	fill_bowl(next_slot(ready, false))  # quem perde um dia não sabia que ia perder: a tigela segue o combinado normal
	close_session()
	state.begin_absence(state.now())
	state.advance_clock(maxf(0.0, target - state.now()))
	state.end_absence()
	state.update_week()
	start_session()


# ---------------------------------------------------------------- refeições

func best_meal() -> String:
	if profile == "muito" and state.inventory.count("golden_stew") > 0 and state.secret_bonus_total() < 2:
		return "golden_stew"
	var owned: Array[String] = free_meals()
	owned.sort_custom(func(a: String, b: String) -> bool: return state.inventory.count(a) > state.inventory.count(b))
	return owned[0] if not owned.is_empty() else ""


## Refeições que o robô pode dar ao Tiro: o que está reservado para a carroça ou para a vovó fica de fora.
func free_meals() -> Array[String]:
	var list: Array[String] = []
	for id: String in state.meal_items_owned():
		if state.inventory.count(id) > int(held.get(id, 0)):
			list.append(id)
	return list


func meal_item() -> String:
	var item := best_meal()
	if item == "" and state.station("stove").queue.is_empty():
		item = recipe("puppy_mash")
	return item


## Janela aberta e ainda sem a refeição dela: dá ao vivo.
func serve_live() -> void:
	state._store_waiting_prizes()  # o relógio do jogo: o prêmio que não coube entra assim que abre espaço
	# Antes de abrir a caixinha `food_lesson_done()` vale (save sem a chegada): o robô só come depois dela.
	if in_service or not state.progress.seen.has("intro") or not state.food_lesson_done():
		return
	var info: Dictionary = state.meal_info()
	var period := str(info.period)
	if state.inventory.count("golden_stew") > 0 and secret_log.size() < 12:
		secret_log["dbg" + str(secret_log.size())] = "%s|%s|%s|%s" % [period, str(info.done), state.meal_error("golden_stew"), str(state.week_hour())]
	if bool(info.done.get(period, {}).get("on_time", false)):
		return
	if bool(info.arrival) and int(info.on_time) >= int(info.needed):
		return
	in_service = true
	var item := meal_item()
	if item != "" and state.meal_error(item) == "":
		action("cuidar")
		state.feed(item)
		if item == "golden_stew":
			secret_log.extra_paws = state.secret_bonus_total()
	in_service = false


## Tigela de dois lugares: guarda uma refeição para cada metade do dia que começa antes de ele voltar.
func fill_bowl(back_at: float) -> void:
	if in_service or not state.food_lesson_done():
		return
	in_service = true
	for i in 2:
		var target: Dictionary = state.meal_next_target()
		if target.is_empty() or state.week.stored.size() >= 2:
			break
		var ends: float = state.half_end_time(int(target.day), str(target.period))
		if ends > back_at:  # ele volta antes de a metade acabar: dá ao vivo (a tigela é só para a metade que ele perderia)
			break
		var item := ""
		for id: String in free_meals():
			if id != "golden_stew" and id != "dog_food":
				item = id
				break
		if item == "" and state.station("stove").queue.is_empty():
			item = recipe("puppy_mash")
		if item == "" or state.store_meal(item) != "":
			break
		action("cuidar")
	in_service = false


# ---------------------------------------------------------------- economia: carroça, pedidos da vovó, compras

func funds(amount: int) -> void:
	if state.coins < amount:
		funds_calls += 1
		funds_short += amount - state.coins
	super.funds(amount)


## Dentro do modo carroça os pratos saem com as estrelas do perfil (Cozinhar junto), como um jogador que capricha.
func recipe(id: String, stars: int = 1, together: bool = false) -> String:
	if not in_service:
		action("fogão")  # o serviço de refeições (papinha) roda aqui e não pode comer os ingredientes depois de colhidos
	if cart_mode and stars == 1 and cooking_stars > 1:
		return super.recipe(id, cooking_stars, true)
	return super.recipe(id, stars, together)


func cart_dish(line: Dictionary) -> String:
	var item := super.cart_dish(line)
	if item != "":
		held[item] = int(held.get(item, 0)) + 1
	return item


## Pedido que a história exige (comum no capítulo 4, especial no 9): cozinha e entrega; se o dia da carroça virar no
## meio do preparo (ovos levam 30 minutos), recomeça com os pedidos do dia novo, aproveitando os pratos reservados.
func cart(special: bool, limit: int = 1) -> void:
	cart_mode = true
	var delivered := 0
	for attempt in 4:
		var key: int = state.cart_day()
		var again := false
		var ids: Array[String] = state.cart_order_ids()
		ids.sort_custom(func(x: String, y: String) -> bool: return order_effort(x) < order_effort(y))  # o mais fácil primeiro
		for id: String in ids:
			var def: Dictionary = db.progression.cart_catalog[id]
			if not def.has("dishes"):
				continue
			if bool(def.special) != special or delivered >= limit or state.cart_order_delivered(id):
				continue
			for line: Dictionary in def.dishes:
				for i in int(line.get("count", 1)):
					cart_dish(line)
			if state.cart_day() != key:
				again = true
				break
			action("carroça")
			ok(state.fulfill_order(id), "Encomenda " + id)
			cart_done += 1
			delivered += 1
		if not again:
			break
	cart_mode = false
	held.clear()


## Entrega os pedidos da carroça de HOJE que o robô consegue cozinhar na hora. `story` = o pedido que a história exige
## (comum no capítulo 4, especial no 9) e falha de verdade se não sair; os demais são opcionais e só valem se o dia da
## carroça não virou no meio do preparo (pratos de 30 minutos de ovos mandam o robô para casa).
func daily_cart(story_special: bool = false) -> void:
	if state.shop_error("week_cart") != "" or in_service:
		return
	var key: int = state.cart_day()
	var ids: Array[String] = state.cart_order_ids()
	for id: String in ids:
		if state.cart_day() != key or state.cart_order_delivered(id):
			continue
		var def: Dictionary = db.progression.cart_catalog[id]
		if not def.has("dishes"):
			continue  # pedido de madeira (Praça e mata): quem entrega é o robô da Praça
		if int(def.get("requirements", {}).get("story_day", 0)) > done_chapter or done_chapter < 3:
			continue
		if not in_stock(def):
			continue
		cart_mode = true
		for line: Dictionary in def.dishes:
			for i in int(line.get("count", 1)):
				if state.cart_day() != key:
					break
				cart_dish(line)
		cart_mode = false
		if state.cart_day() != key:
			held.clear()
			return
		action("carroça")
		var error: String = state.fulfill_order(id)
		if error != "":
			errors.append("Encomenda " + id + " · " + error)
		else:
			cart_done += 1
		held.clear()


## Ingredientes de um prato do pedido (a receita que o robô sabe fazer para a linha); {} = o robô não faz sem pescar.
func line_needs(line: Dictionary) -> Dictionary:
	var type := str(line.get("type", ""))
	var key := str(line.get("with", ""))
	if key == "peixe":
		return {"fish_tilapia": 1, "potato": 1}
	if type == "mingau":
		return {"oat": 1, "banana": 1}
	if type == "biscoito":
		return {"oat": 1, "carrot": 1}
	if type == "petisco":
		return {"banana": 1}
	if type == "sopinha" and key == "ovo":
		return {"carrot": 1, "potato": 1, "egg": 1}
	if type == "sopinha":
		return {"carrot": 2, "potato": 1}
	if key == "ovo":
		return {"egg": 1, "potato": 1}
	if type == "papinha" and key == "abobora":
		return {"pumpkin": 1, "potato": 1}
	return {"carrot": 1, "potato": 1}


## Esforço de um pedido para quem escolhe o mais fácil: ovos e peixe esperam (30 min e pescaria), banana depende do pomar.
func order_effort(id: String) -> float:
	var total := 0.0
	for line: Dictionary in db.progression.cart_catalog[id].get("dishes", []):
		var weight := 1.0
		var per := line_needs(line)
		if per.has("egg") or per.has("fish_tilapia"):
			weight = 4.0
		elif per.has("banana"):
			weight = 2.0
		total += weight * float(line.get("count", 1))
	return total


## O pedido só sai se tudo já está na mochila (o robô não espera plantação, pescaria nem ovos só por um pedido opcional).
func in_stock(def: Dictionary) -> bool:
	var need := {}
	for line: Dictionary in def.dishes:
		var count := int(line.get("count", 1))
		var batches := ceili(float(count) / 3.0) if str(line.get("type", "")) == "biscoito" else count
		var per := line_needs(line)
		for item: String in per:
			need[item] = int(need.get(item, 0)) + int(per[item]) * batches
	for item: String in need:
		if relaxed and item != "fish_tilapia":
			continue  # esperando as patinhas o robô está livre: planta e cozinha o que faltar (peixe só se já pescou)
		if state.inventory.count(item) - int(held.get(item, 0)) < int(need[item]):
			return false
	return true


## Pedidos da vovó: pega o prêmio do passo ativo quando está pronto e cumpre os que saem quase de graça.
func grandma_line() -> void:
	if in_service:
		return
	take()
	for guard in 8:
		var id := str(state.progress.active_steps().get("bloblo", ""))
		if id == "":
			return
		if state.quest_error(id) == "":
			action("história")
			ok(state.claim_quest(id), id)
			held.erase("vegetable_soup")
			take()
			continue
		if not cheap_grandma(id):
			return


func cheap_grandma(id: String) -> bool:
	match id:
		"bloblo_dig":
			state.update_finds()
			if state.dig_error("farm") != "":
				return false
			action("montinho")
			return not state.dig("farm").is_empty()
		"bloblo_stew":
			if state.inventory.count("vegetable_soup") == 0:
				if state.inventory.count("carrot") < 2 or state.inventory.count("potato") < 1:
					return false
				cart_mode = false
				held["vegetable_soup"] = 1
				recipe("vegetable_soup")
				return state.inventory.count("vegetable_soup") > 0
		"bloblo_fruit":
			for fruit in ["apple", "banana"]:
				if state.inventory.count(fruit) < 3:
					make_space({fruit: 3})
					for i in 3:
						action("pomar")
						if state.harvest_orchard(fruit) != "":
							break
			return state.quest_error(id) == ""
		"bloblo_sell_surplus":
			var surplus := 0
			for item in ["potato", "carrot"]:
				surplus += state.inventory.count(item)
			if surplus < 12:
				return false
			var sold := 0
			for item in ["potato", "carrot"]:
				while sold < 6 and state.inventory.count(item) > 3:
					action("banca")
					if state.sell(item, 1, "farm") != "":
						break
					sold += 1
			return state.quest_error(id) == ""
		"bloblo_three_fish":
			if tried_three >= 4 or state.inventory.count("bait_worm") == 0:
				return false
			tried_three += 1
			catch_fish()
			return state.quest_error(id) == ""
		"bloblo_big_tilapia":
			return big_tilapia()
	return false


## Uma tilápia Grande: até três lances (uma minhoca cada), só se a isca de minhoca existe. Para no primeiro sucesso.
func big_tilapia() -> bool:
	if tried_big >= 3 or state.inventory.count("bait_worm") == 0:
		return false
	tried_big += 1
	action("lagoa")
	var out: Dictionary = LakePlay.fish(state, {"bait": "bait_worm", "species": "fish_tilapia"})
	if str(out.error) != "":
		return false
	wait_for_work(float(out.seconds))
	action("lagoa")
	return state.quest_error("bloblo_big_tilapia") == ""


var tried_big := 0
var tried_three := 0
## Último capítulo cujos passos o robô já cumpriu (ele só faz o que já aprendeu: pedidos e compras dependem disso).
var done_chapter := 1


## Compras com o caixa, por prioridade, só com o que sobra depois da reserva da história (o robô nunca deixa a história sem moeda).
var buying_extras := false
## Esperando só as patinhas dos Dentinhos (nada mais a fazer na história): pedidos opcionais não precisam estar no estoque.
var relaxed := false


func buy_extras() -> void:
	if in_service or buying_extras or done_chapter < 3:
		return
	buying_extras = true
	spend_extras()
	buying_extras = false


func spend_extras() -> void:
	var reserve := 40
	var cal := cal_day(state.now())
	for depot in ["silo", "fridge"]:
		if state.storage_used(depot) * 4 >= state.storage_capacity(depot) * 3 and not depot_full_days[depot].has(cal):
			depot_full_days[depot].append(cal)
	for step in [["silo_2", "silo"], ["fridge_2", "fridge"]]:
		var upgrade := str(step[0])
		var depot := str(step[1])
		if state.has_upgrade(upgrade) or state.upgrade_error(upgrade) != "":
			continue
		var cost := int(db.progression.upgrades[upgrade].cost)
		var crowded: bool = state.storage_used(depot) * 4 >= state.storage_capacity(depot) * 3
		if (crowded and state.coins >= cost + reserve) or state.coins >= cost + reserve + 80:  # sobra de caixa também compra espaço
			action("sítio")
			ok(state.buy_upgrade(upgrade), "Comprar " + upgrade)
			bought[upgrade] = cal
	# Está juntando para o depósito: nada de gastar o que falta para ele antes.
	for step in [["silo_2", "silo"], ["fridge_2", "fridge"]]:
		if not state.has_upgrade(str(step[0])) and state.upgrade_error(str(step[0])).begins_with("Faltam") 				and state.storage_used(str(step[1])) * 4 >= state.storage_capacity(str(step[1])) * 3:
			return
	if done_chapter >= 8 and not state.has_upgrade("farm") and state.upgrade_error("farm") == "" and state.coins >= 220 + reserve:
		action("sítio")
		ok(state.buy_upgrade("farm"), "Comprar a escritura")
		bought["farm"] = cal
	var next_plot: int = state.unlocked_plots
	var plot_open: bool = next_plot < int(db.farm.week_extra_until) or state.has_upgrade("farm")
	if plot_open and next_plot < int(db.farm.corn_plot) and state.plot_cost(next_plot) > 0 and state.coins >= state.plot_cost(next_plot) + reserve:
		action("horta")
		ok(state.buy_plot(next_plot), "Comprar canteiro")
		bought["plot_%d" % next_plot] = cal
	if done_chapter >= 4 and state.has_upgrade("chicken_coop") and state.animal_count("chicken_coop") == 1 and state.coins >= state.animal_price("chicken_brown") + reserve:
		action("galinheiro")
		if state.buy_animal("chicken_brown") == "":  # a segunda variedade pede ovos já recolhidos: sem erro se ainda não pode
			bought["hen_2"] = cal
	if done_chapter >= 4:
		for good in ["cart_bow", "cart_ball"]:
			if state.progress.stat("bought:" + good) == 0 and not bought.has(good) and state.coins >= int(db.progression.shop_items[good].price) + reserve:
				action("banca")
				if state.buy_shop_item(good) == "":
					bought[good] = cal
	if not state.has_upgrade("stove_queue") and state.upgrade_error("stove_queue") == "" and state.coins >= 80 + reserve:
		action("fogão")
		ok(state.buy_upgrade("stove_queue"), "Segundo espaço do fogão")
		bought["stove_queue"] = cal


## Depuração da calibração: WEEK_OFF=cart,grandma,buy,over desliga partes do robô (vazio = tudo ligado).
var off: String = OS.get_environment("WEEK_OFF")


func daily_extras() -> void:
	if in_service:
		return
	take()
	if not off.contains("cart"):
		daily_cart()
	if not off.contains("grandma"):
		grandma_line()
	if not off.contains("buy"):
		buy_extras()


# ---------------------------------------------------------------- horta em paralelo

## Colhe o que já está maduro (sobras de plantios maiores que o pedido), vendendo o que for preciso para caber.
func harvest_ready() -> void:
	for index in state.usable_plot_indices():
		if state.harvest_error(index) != "":
			continue
		var crop_id := str(state.plot(index).get("crop", ""))
		if crop_id == "" or not db.crops.has(crop_id):
			continue
		make_space(db.crops[crop_id].yield)
		action("horta")
		state.harvest(index)


## Planta todos os canteiros livres de uma vez e espera uma vez só (como uma pessoa faria).
func crop(id: String, qty: int) -> void:
	for attempt in range(8):
		harvest_ready()
		var have: int = state.inventory.count(id)
		if have >= qty:
			return
		var per := int(db.crops[id].yield.get(id, 1))
		var batches := ceili(float(qty - have) / float(per))
		if id in ["carrot", "potato"] and done_chapter >= 2 and not off.contains("over") and state.storage_used("silo") * 4 < state.storage_capacity("silo") * 3:
			batches = maxi(batches, state.usable_plot_indices().size())  # um canteiro livre é desperdício: planta todos  # o canteiro livre custa o mesmo tempo: sobra para a carroça
		var planted: Array[int] = []
		var longest := 0.0
		for index in state.usable_plot_indices():
			if planted.size() >= batches:
				break
			if state.plant_error(index, id) != "":
				continue
			make_space({id: per * (planted.size() + 1)})
			action("horta")
			ok(state.plant(index, id), "Plantar " + id)
			planted.append(index)
			longest = maxf(longest, float(state.crop_seconds(index, id)))
		if planted.is_empty():
			wait_for_work(60.0)
			continue
		wait_for_work(longest + 1.0)
		for index in planted:
			action("horta")
			state.harvest(index)
	verify.call(false, "Estoque de " + id)


## Caixas do Feirante: cozinha de verdade três pratos por caixa (um de cada tipo), até o total de caixas que um
## jogador médio leva para chegar ao nível pedido, e recebe 5 moedas por estrela (média de 5,5 estrelas).
const BOXES := {1: 1, 2: 2, 3: 3, 4: 5}

func box(level: int) -> void:
	while int(state.progress.stats.get("box_closed", 0)) < int(BOXES[level]):
		in_service = true  # o serviço de refeições não come o que é da caixa
		var items: Array[String] = [dish("papinha", {"potato": 1, "carrot": 1}), recipe("vegetable_soup"), dish("petisco", {"potato": 2})]
		for item in items:
			action("carroça")
			ok("" if state.inventory.remove(item, 1) else "sem " + item, "Prato da caixa")
		for step in 6:
			action("carroça")  # pensar em como encaixar
		state.coins += 27
		in_service = false
		serve_live()
		cart_done += 1
		super.box(level if int(state.progress.stats.get("box_closed", 0)) + 1 >= int(BOXES[level]) else 1)


# ---------------------------------------------------------------- capítulos

func chapter_two() -> void:
	crop("carrot", 4)
	action("banca")
	ok(state.sell("carrot", 4, "farm"), "Venda de quatro cenouras")
	buy("week_pumpkin_seed")
	buy("week_oat")
	claim("week_market")
	action("horta")
	funds(60)  # as moedas das missões da semana caem pela metade: o robô vende colheita para os canteiros
	ok(state.buy_plot(2), "Terceiro canteiro")
	buy("week_plot")
	action("horta")
	ok(state.plant(0, "pumpkin"), "Plantar abóbora")
	wait_for_work(float(state.crop_seconds(0, "pumpkin")) + 1.0)
	action("horta")
	state.harvest(0)
	claim("week_plots")
	funds(30)
	ok(state.buy_upgrade("silo"), "Montar o silo")
	claim("week_silo")
	action("álbum")
	state.finish_album_tutorial()
	claim("lais_photo")  # a foto da chegada: depois dos canteiros, com algum dinheiro
	funds(40)
	ok(state.buy_upgrade("fridge"), "Comprar a geladeira")
	claim("week_fridge")
	var soup := recipe("vegetable_soup")
	claim("week_soup")
	serve(soup)


func chapter_three() -> void:
	for attempt in 4:
		state.update_wishes()
		if not state.wish_now().is_empty():
			break
		wait_for_work(3600.0)
	first_wish()
	first_cart()


func chapter_four() -> void:
	funds(60)
	buy("week_coop")
	claim("week_coop")
	hen()
	eggs(2)
	claim("week_eggs")
	serve(recipe("egg_mash"))
	claim("week_egg_dish")


func chapter_five() -> void:
	path(3)
	claim("week_fetch")
	recipe("week_oat_biscuit")
	claim("week_biscuits")
	lesson("sit")
	claim("week_sit")
	serve("oat_biscuit")


func chapter_six() -> void:
	state.note_week_pier()
	claim("week_bridge")
	catch_fish()
	catch_fish()
	claim("week_fish")
	state.call("_dev_lake", "lake_place:juncos", 1)  # o mapa da lagoa tem teste próprio
	claim("week_fish_well")
	claim("week_reeds")
	state.inventory.add("fish_tilapia", 1)  # a pescaria do robô sorteia qualquer peixe; a papinha pede tilápia
	serve(recipe("fish_mash"))
	claim("week_fish_dish")


func chapter_seven() -> void:
	make_space({"apple": 2, "banana": 2})
	action("pomar")
	ok(state.harvest_orchard("apple"), "Colher maçãs")
	action("pomar")
	ok(state.harvest_orchard("banana"), "Colher bananas")
	claim("week_orchard")
	serve(recipe("banana_mash"))
	claim("week_fruit_dish")
	box(2)
	claim("week_box_2")


func chapter_eight() -> void:
	action("livro")
	state.note_screen_opened("recipes")
	claim("week_book")
	path(5)
	claim("week_rope")
	lesson("paw")
	lesson("sit")
	claim("week_paw")


func chapter_nine() -> void:
	box(3)
	claim("week_box_3")
	state.call("_dev_lake", "lake_place:toca", 1)
	claim("week_den")
	funds(30)
	buy("cart_shampoo")
	action("cuidado")
	ok("" if state.bathe(true) else "banho", "Banho com xampu")
	claim("week_bath")


func chapter_ten() -> void:
	lesson("lie_down")
	lesson("sit")
	claim("week_down")
	path(5, 8)
	verify.call(not state.open_yard_gate(0).has("error"), "Abre o portão do quintal")
	claim("week_gate")
	serve(recipe("puppy_mash"))
	action("show")
	for i in 10:
		action("show")
	verify.call(TrickRound.show(state).has("paws"), "Faz o show")
	claim("week_show")


func chapter_eleven() -> void:
	box(4)
	action("crescimento")
	ok(state.deliver_growth("chew_ring"), "Entrega do mordedor")
	claim("teeth_3_ring")
	in_service = true  # os três pratos do almoço não podem ser comidos pelo serviço de refeições
	var grandma := recipe("puppy_mash")
	var lais := recipe("puppy_mash")
	var tiro := dish("papinha", {"potato": 2})
	action("almoço")
	ok(state.serve_week_farewell("bloblo", grandma), "Prato da vovó")
	action("almoço")
	ok(state.serve_week_farewell("lais", lais), "Prato da Laís")
	action("almoço")
	ok(state.serve_week_farewell("tiro", tiro), "Prato do Tiro")
	in_service = false
	# O que resta para os Dentinhos são as patinhas: o robô só segue as refeições dos dias.
	relaxed = true
	for i in 40:
		if state.grow_error() == "":
			break
		secret_if_open()
		daily_extras()
		for row: Dictionary in state.growth_info().requirements:
			if str(row.id) == "stars" and not bool(row.done):
				path(10, int(row.need))
		leave_until(state.now() + 600.0)
	action("crescimento")
	ok(state.grow(), "Virar Dentinhos")
	claim("growth_3_teething")
	# Plano Praça e mata: a semana termina no capítulo 12 (`park_leash`); a Vila só abre no capítulo 18.
	check(state.progress.current_main_quest() == "park_leash", "Fim da semana no capítulo 12")


## Missão secreta (só o perfil `muito`): minhoca gorda no montinho, peixe dourado Perfeito, Ensopado Dourado 3 estrelas.
func secret_if_open() -> void:
	if profile != "muito" or not state.secret_open() or in_service:
		return
	state.update_finds()
	if state.inventory.count("golden_worm") == 0 and state.inventory.count("fish_golden") == 0 and state.inventory.count("golden_stew") == 0:
		if state.dig_error("farm") == "":
			action("montinho")
			if state.dig("farm").get("items", {}).has("golden_worm"):
				secret_log.worm += 1
	if state.inventory.count("golden_worm") > 0 and not state.golden_bitten_today():
		action("lagoa")
		var out: Dictionary = LakePlay.fish(state, {"bait": "golden_worm", "force": {"caught": true, "perfect": true}})
		if str(out.error) == "":
			wait_for_work(float(out.seconds))
			action("lagoa")
			secret_log.fish += 1
	if state.inventory.count("fish_golden") > 0 and state.secret_bonus_total() < 2:
		crop("pumpkin", 1)
		eggs(1)
		action("fogão")
		if state.cook_many("golden_stew", 1, 3, true) == "":
			var got := collect("stove")
			secret_log.stew += 1
			secret_log["got"] = got + ":" + str(state.inventory.count("golden_stew"))


func measure_sessions(name: String) -> Dictionary:
	profile = name
	var plan: Dictionary = PROFILES[name]
	hours = plan.hours
	cap_minutes = float(plan.cap)
	skip_days = plan.skip
	on_action = time_action
	first_dish_stars = 3 if name == "muito" else 2
	cooking_stars = {"muito": 3, "regular": 2, "perde_dia": 2}[name]
	verify = check
	# Pedidos da vovó completam sozinhos: a contagem sai do sinal, não do toque.
	state.get_node("/root/Events").quest_completed.connect(func(id: String) -> void:
		if str(db.quests[id].get("line", "")) == "bloblo":
			grandma_done.append(id))
	origin = state.now()
	initial_midnight = state.now() - fposmod(state.now() + state.zone_bias, 86400.0)
	last_balance = state.coins
	open_day(1)
	var events := state.get_node("/root/Events")
	events.state_changed.connect(observe)
	active_session = true
	session_start = state.now()
	# Primeira sessão (Ato 1 + Ato 2): sem corte por tempo.
	verify.call(not state.progress.seen.has("intro") and state.progress.current_main_quest() == "welcome", "Save novo começa na caixa")
	action("chegada", 4)
	state.finish_week_arrival()
	state.finish_home_tour()
	claim("welcome")
	ato_one()
	ato_two(first_dish_stars, false)
	first_session_min = snappedf(sess_total() / 60.0, 0.1)
	protect = false
	var steps: Array[Callable] = [chapter_two, chapter_three, chapter_four, chapter_five, chapter_six,
		chapter_seven, chapter_eight, chapter_nine, chapter_ten, chapter_eleven]
	for step in steps:
		if not errors.is_empty():
			break
		secret_if_open()
		step.call()
		done_chapter += 1
		daily_extras()
	close_session()
	observe(false)
	events.state_changed.disconnect(observe)
	for row in rows:
		check(row.opening + row.income - row.expense == row.ending, "Conservação do saldo")
	check(not state.unlimited_storage and state.week.clock_offset == 0, "Depósitos e relógio de produção")
	var chapters_out := {}
	for key: String in chap_cum:
		var c: Dictionary = chap_cum[key]
		var previous: Dictionary = chap_cum.get(str(int(key) - 1), {"touch": 0.0, "wait": 0.0, "sess": 0.0})
		chapters_out[key] = {"day": c.day, "coins": c.coins,
			"session_min": snappedf((c.sess - previous.sess) / 60.0, 0.1),
			"wait_min": snappedf((c.wait - previous.wait) / 60.0, 0.1),
			"touch_min": snappedf((c.touch - previous.touch) / 60.0, 0.1)}
	return {"profile": profile, "chapters": chapters_out, "phases": phase_cum, "days": rows, "errors": errors,
		"phase": state.growth.phase, "village": state.progress.claimed_quests.has("lais_village"),
		"paws": state.well_fed_days(), "first_session_min": first_session_min,
		"session_min_total": snappedf(sess_total() / 60.0, 0.1), "touch_min_total": snappedf(touch_total / 60.0, 0.1),
		"wait_min_in_session": snappedf(wait_in / 60.0, 0.1), "max_wait_min": snappedf(max_wait / 60.0, 0.1),
		"long_waits_min": long_waits, "min_coins": min_coins, "full_hits": full_hits, "secret": secret_log,
			"income_src": income_src, "income_other": income_other, "bought": bought, "funds_calls": funds_calls, "funds_short": funds_short,
			"cart_done": cart_done, "grandma_done": grandma_done, "depot_75_days": depot_full_days, "end_coins": state.coins,
		"last_day": cal_day(state.now())}
