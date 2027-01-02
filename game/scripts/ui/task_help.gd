class_name TaskHelp
extends RefCounted
## Guia consultivo: requisitos, quantidades e próximo passo, sem alterar o estado.
## Todos os custos, fontes e tempos vêm do Database.

static func describe(kind: String, id: String, amount: int = 1, trail: Array[String] = []) -> Dictionary:
	var key := kind + ":" + id
	if key in trail or trail.size() >= 12:
		return _base("Continue a história", "Siga os passos da história.", {"screen": "tasks"}, "Missões")
	var visited: Array[String] = trail.duplicate()
	visited.append(key)
	var result: Dictionary
	match kind:
		"moments":
			return _moments(id)
		"growth_req":
			return _growth_requirement(id, visited)
		"courage":
			return _courage(id)
		"growth":
			result = _growth_phase(id)
		"stat":
			return _goal({"type": "stat", "key": id, "target": amount}, visited)
		"wish":
			var wish := GameState.wish_now() if id == GameState.wish_id() else GameState.wish_def(id)
			if wish.is_empty():
				return _base("Desejos", "Veja o balão do Tiro.", {"screen": "pet"}, "Ir")
			if wish.get("type", "") != "action":
				return describe("item", str(wish.item), amount, visited)
			var goal: Dictionary = wish.goal.duplicate()
			goal["type"] = "stat"
			goal["label"] = wish.name
			result = _goal(goal, visited)
			result.target = WishUi.go_target(wish)
		"produced":
			var source := best_source(id)
			if source.is_empty():
				return _base(Database.item_name(id), "Continue produzindo.", {"screen": "tasks"}, "Missões")
			result = describe(source.kind, source.id, maxi(1, amount - GameState.progress.stat("produce:" + id)), visited)
			result["detail"] = "Faça e pegue " + Database.item_name(id)
		"quest":
			var quest: Dictionary = Database.quests[id]
			var shortage := GameState.quest_reward_shortage(id)
			if not shortage.is_empty():
				return _base(quest.name, "Missão cumprida! Libere %d vaga(s) em %s para receber o prêmio." % [int(shortage.missing), GameState.storage_name(str(shortage.depot))], {"storage": str(shortage.depot)}, "Liberar espaço")
			if GameState.quest_error(id) == "":
				return _base(quest.name, "Tudo pronto!", {"claim": id}, "Pegar prêmio")
			var goal: Dictionary = quest.goals[0]
			for candidate: Dictionary in quest.goals:
				if GameState.goal_value(candidate) < int(candidate.get("target", 1)):
					goal = candidate
					break
			result = _goal(goal, visited)
			result["goal_title"] = str(result.get("title", ""))
			result["title"] = quest.name
			result["dialogue"] = quest.dialogue
			result["goals"] = quest.goals
			return result
		"item":
			var missing := maxi(0, amount - GameState.inventory.count(id))
			if missing == 0:
				return _base(Database.item_name(id), "Você já tem.", {"screen": "tasks"}, "Missões")
			if id == "chew_ring":
				return _base(Database.item_name(id), "O Feirante dá de presente quando a caixa chega ao nível 4.", {"world": "farm", "place": "week_cart"}, "Ir")
			var source := best_source(id)
			if source.is_empty():
				# Peça sem receita nem rota (ex.: o parafuso): vem do prêmio do passo de missão que está aberto.
				var giver := _reward_step(id)
				if giver != "":
					var step := giver
					var line := str(Database.quests[giver].get("line", ""))
					if line != "" and not GameState.quest_unlocked(giver):
						step = GameState.progress.current_line_quest(line)
					if step == "": step = giver
					result = describe("quest", step, 1, visited)
					result["title"] = Database.item_name(id)
					result["stock"] = "%d/%d" % [GameState.inventory.count(id), amount]
					result["source_text"] = reward_source_text(id, giver)
					result["detail"] = result.source_text + "\n" + ("Antes, avance até essa missão. " if step != giver else "") + str(result.detail)
					result["reward_source"] = true
					if (result.target as Dictionary).is_empty():
						result["target"] = {"screen": "tasks"}  # passo sem destino próprio (ex.: o almoço de despedida): leva às Missões
						result["action"] = "Ver missões"
					return result
				return _gift_source(id, amount, visited)
			var source_amount := missing if source.kind == "recipe" else 1
			result = describe(source.kind, source.id, source_amount, visited)
			result["title"] = Database.item_name(id)
			result["stock"] = "%d/%d" % [GameState.inventory.count(id), amount]
			return result
		"recipe":
			result = _recipe(id, amount)
		"shop":
			var pack: Dictionary = Database.progression.shop_items.get(id, {})
			var shop: Dictionary = Database.shop(str(pack.get("shop", "")))
			var closed := GameState.shop_error(str(pack.get("shop", "")))
			var locked := GameState.shop_item_locked(id)
			result = _base(str(pack.get("name", id)), "Compre na %s · %d moedas" % [str(shop.get("name", "banca")).to_lower(), int(pack.get("price", 0))],
				{"world": str(shop.get("world", "farm")), "place": "shop:" + id, "spot": str(shop.get("place", ""))}, "Comprar")
			if closed != "":
				result.detail = closed
			elif locked != "":
				result.detail = locked
			result.needs = [_need("coins", "", int(pack.get("price", 0)))]
			if locked != "":
				return result
		"walk":
			var walk := GameState.walk_def(id)
			result = _base(str(walk.get("name", id)), "Passeie na Praça e guarde os achados.", {"world": "park", "place": "walk"}, "Ir")
			var error := GameState.walk_error(id)
			if error != "":
				result.detail = error
		"upgrade":
			var upgrade: Dictionary = Database.progression.upgrades[id]
			var kit := str(upgrade.get("kit", "week_bed" if id == "dog_bed" and GameState.farm_week_active() else ""))
			if kit != "" and not GameState.has_upgrade(id):
				return describe("shop", kit, 1, visited)
			if upgrade.has("nature_unlock"):
				var site: String = upgrade.nature_unlock.site
				var level := int(upgrade.nature_unlock.level)
				var config: Dictionary = Database.progression.nature_sites[site]
				var missing := maxi(0, int(config.levels[level - 1].xp) - int(GameState.progress.nature_xp.get(site, 0)))
				result = _base(upgrade.name, "Busque em %s para ganhar XP." % config.name, {"world":"nature", "place":"place:" + site}, "Buscar")
				result.detail = "Faltam %d XP" % missing
				result.needs = _requirements({"owned":[config.level_upgrades[0]]})
				return result
			result = _base(upgrade.name, "Junte o que falta e construa.", Places.goal_target({"type": "owned", "key": id}), "Ir")
			result.needs = _requirements(upgrade.get("requirements", {}))
			result.needs.append(_need("coins", "", int(upgrade.get("cost", 0))))
			_materials(result.needs, upgrade.get("materials", {}))
		"crop":
			var crop: Dictionary = Database.crops[id]
			result = _base(Database.item_name(id), "Plante e colha · %s" % TimeText.short(int(GameState.crop_seconds(-1, id))), _focused("farm", "crop:" + id), "Ir")
			result.needs = _requirements(crop.get("requirements", {})) if GameState.content_error("crop", id, crop) != "" else []
		"orchard":
			result = _base(Database.item_name(id), "Colha no pomar do Sítio.", {"world": "farm", "place": "orchard"}, "Ir")
			var reason := GameState.orchard_harvest_error(id)
			if reason != "":
				result.detail = reason
		"route":
			var route: Dictionary = Database.progression.activities[id]
			result = _base(route.name, "Passeio de %s" % TimeText.short(int(route.seconds)), _focused("routes:" + str(route.place), "route:" + id), "Ir")
			result.needs = _requirements(route.get("requirements", {}))
			var site := Database.gathering_site(id)
			if site != "" and GameState.progress.nature_level(site) == 0:
				result.detail = "Desbloqueie %s para começar." % Database.progression.nature_sites[site].name
			elif site != "" and GameState.gathering_ready_count(site) > 0:
				result.detail = "%s Pegue no local." % Places.ready_text(GameState.gathering_ready_count(site))
			elif site != "" and GameState.gathering_free_count(site) == 0:
				result.detail = "Espaços ocupados. Aguarde ou pegue."
			elif site == "" and not GameState.progress.activity.is_empty():
				result.detail = "Já tem um passeio: " + ("pegue!" if GameState.activity_remaining() == 0 else "volta em %s" % TimeText.short(GameState.activity_remaining()))
		"order":
			var order: Dictionary = Database.progression.orders[id]
			result = _base(order.name, "Junte e entregue na sua banca." if MarketUi.is_contract(id) else "Junte e entregue no quadro da vizinhança.", _focused("contracts" if MarketUi.is_contract(id) else "orders", "order:" + id), "Ir")
			result.needs = _requirements(order.get("requirements", {}))
			_materials(result.needs, order.inputs)
			var wait := GameState.progress.cooldown_left("order:" + id, GameState.now())
			if wait > 0:
				result.detail = "Novo pedido em %s" % TimeText.short(wait)
		"project":
			result = _project(id)
		"skill":
			var skill: Dictionary = Database.progression.skills[id]
			var info := GameState.skill_info(id)
			result = _base(skill.name, "Nível %d → %d" % [info.level, amount], Places.goal_target({"type": "skill", "key": id}), "Ir")
			if id == "cooking" and not GameState.has_upgrade("stove"):
				result.needs.append(_need("upgrade", "stove", 1))
		"care":
			result = _base("Comida para o Tiro", "Dê comida na Tigela.", Places.goal_target({"type": "stat", "key": "feed"}), "Ir")
		"coins":
			var target := Places.goal_target({"type": "coins"})
			if Places.world_error(str(target.get("world", ""))) != "":
				target = Places.goal_target({"type": "stat", "key": "harvest"})
			result = _base("Juntar moedas", "Colha e venda.", target, "Ir")
		"chapter":
			result = _base("Capítulo %d" % amount, "Siga a história.", {"screen": "tasks"}, "Missões")
		_:
			result = _base("Continuar", "Siga a história.", {"screen": "tasks"}, "Missões")
	# Inclui o bloqueio do mundo antes de qualquer ingrediente.
	var world: String = result.target.get("world", "")
	if world != "" and Database.worlds.has(world):
		result.needs = _requirements(Database.worlds[world].get("requirements", {})) + result.needs
	for need: Dictionary in result.needs:
		if int(need.have) < int(need.amount) and not result.has("next"):
			var next := describe(need.kind, need.id, int(need.amount), visited)
			# O passo mais fundo da cadeia (ex.: plantar cenoura antes do petisco).
			var first: Dictionary = next.get("next_need", need)
			result["next_need"] = first
			result["next"] = str(first.label)
			result["next_target"] = next.get("next_target", next.target)
			result["next_action"] = next.get("next_action", next.action)
			break
	return result


static func _base(title: String, detail: String, target: Dictionary, action: String) -> Dictionary:
	return {"title": title, "detail": detail, "target": target, "action": action, "needs": []}


static func _goal(goal: Dictionary, trail: Array[String]) -> Dictionary:
	var type: String = goal.type
	var key: String = goal.get("key", "")
	var amount := int(goal.get("target", 1))
	if type == "stat" and key.begins_with("find:"):
		var world := key.trim_prefix("find:")
		return _base("Achados do Tiro", "%s: toque no montinho que o Tiro farejou. Os achados variam; volte para cavar outros." % Database.worlds.get(world, {}).get("name", world), Places.goal_target(goal), "Procurar achados")
	if type == "stat" and key == "find_item:%s" % str(GameState.secret_config().get("bait", "")):
		var pity := int(GameState.secret_config().get("worm_pity", 4))
		var note := GameState.goal_note(goal)
		var text := "Um montinho de terra aparece no Sítio a cada 8 min. Toque nele e o Tiro cava. A minhoca pode sair em qualquer montinho; no %dº ela sai com certeza." % pity
		return _base("Minhoca gorda", text + ("\n" + note if note != "" else ""), Places.goal_target(goal), "Ir ao Sítio")
	if type == "stat" and key == "sold:village":
		return _base("Vender ao Feirante", "Vila → Feirante: escolha um produto e toque em Vender. Vendas no Sítio não contam.", {"world": "village", "place": "market"}, "Ir ao Feirante")
	if type == "stat" and (key == "trick_learned" or key == "trick" or key.begins_with("trick:")):
		return _base(str(goal.get("label", "Truques")), "Treine 3 acertos na Praça." if key == "trick_learned" else "Peça um truque; recarga por truque.", Places.goal_target(goal), "Ir")
	if type == "stat" and key.begins_with("trick_learned:"):
		return _base(str(goal.get("label", "Truques")), "Treine na Praça com a Nina.", Places.goal_target(goal), "Ir")
	if type == "stat" and (key == "friend_level" or key.begins_with("friend_gift") or key.begins_with("friend_hearts:")):
		var id := key.get_slice(":", 1) if ":" in key else "pipoca"
		var def := GameState.friend_def(id)
		var result := _base(str(goal.get("label", "Amigos do Tiro")), "Um presente por amigo a cada 3 horas.", Places.goal_target(goal), "Ir")
		if GameState.friend_like_count(id) == 0:
			return describe("item", GameState.friend_like_item(id), 1, trail)
		return result
	if type == "stat" and key.begins_with("fish_size:"):
		return _base(str(goal.get("label", "Peixe grande")), "Na lagoa, chame o peixe maior: o tamanho é o do peixe que você vê.", Places.goal_target(goal), "Ir")
	if type == "stat" and key == "almanac_open":
		return _base(str(goal.get("label", "Almanaque")), "A vovó abre o livro e mostra cada parte.", Places.goal_target(goal), "Ir")
	if type == "stat" and key == "legend":
		return _base(str(goal.get("label", "Lendas")), "Pesca nível 5: um vulto enorme aparece às vezes, uma vez por dia. Use massa de milho ou isca artificial.", Places.goal_target(goal), "Ir")
	if type == "stat" and (key == "fish" or key.begins_with("fish:") or key.begins_with("fish_")):
		return _base(str(goal.get("label", "Pescar")), "Na lagoa do Sítio: leve a isca até o peixe e siga a patinha dourada.", Places.goal_target(goal), "Ir")
	if type == "stat" and key.begins_with("buy:") and Database.progression.shop_items.has(key.trim_prefix("buy:")):
		# A chave é o pacote da loja: mostra o nome dele ("Semente de abóbora"), nunca o código.
		var pack: String = key.trim_prefix("buy:")
		return describe("shop", pack, 1, trail)
	if type == "stat" and key.begins_with("bought:"):
		return _base(str(goal.get("label", "Comprar")), "Comprar na banca da vovó: aba Comprar, escolha o pacote e toque em Comprar.", Places.goal_target(goal), "Ir")
	match type:
		"owned": return describe("upgrade", key, 1, trail)
		"skill": return describe("skill", key, amount, trail)
		"coins", "chapter": return describe(type, "", amount, trail)
		"quest": return describe("quest", key, 1, trail)
		"project": return describe("project", key, 1, trail)
		"growth": return describe("growth", key, 1, trail)
		"courage": return describe("courage", key, amount, trail)
		"have", "deliver":
			var result := describe("item", key, amount, trail)
			if type == "deliver":
				result.detail += "\nSerá entregue ao pegar o prêmio."
			return result
		"stat":
			if key == "wish" or key.begins_with("wish:"):
				return _base("Desejo do Tiro", "Toque no balão do Tiro e faça o que ele pede. Atender rende um momento para crescer.", {"screen": "pet"}, "Ir")
			if key == "shampoo_bath":
				var result := _base("Banho com xampu", "Aba Tiro → Banho → Com xampu.", {"screen": "pet"}, "Ir")
				if GameState.inventory.count("herb_shampoo") < 1:
					result.needs.append(_need("item", "herb_shampoo", 1))
				return result
			if key.begins_with("produce:"):
				for recipe_id: String in Database.recipes:
					if Database.recipe_output(Database.recipes[recipe_id]) == key.trim_prefix("produce:"):
						return describe("recipe", recipe_id, maxi(0, amount - GameState.goal_value(goal)), trail)
			if key.begins_with("activity:"):
				return describe("route", key.trim_prefix("activity:"), 1, trail)
			if key.begins_with("order:"):
				return describe("order", key.trim_prefix("order:"), 1, trail)
			if key == "orders":
				return describe("order", _best_order(), 1, trail)
			if key == "contracts":
				return _base("Contratos da sua banca", "Vila → Minha banca: prepare os produtos e entregue um contrato.", {"world": "village", "place": "stall"}, "Ir")
			if key.begins_with("harvest:"):
				return describe("crop", key.trim_prefix("harvest:"), 1, trail)
	var target := Places.goal_target(goal)
	if key == "open:growth":
		return _base("Como o Tiro cresce", "Toque na carinha do Tiro, no alto da tela, e depois em Ver detalhes.", target, "Ir")
	if key == "album_tutorial":
		return _base("A foto da chegada", "Na aba Tiro, toque no botão do Álbum. A Laís mostra como revelar a primeira foto.", target, "Abrir Álbum")
	if key == "open:album":
		return _base("Conheça o Álbum", "Na aba Tiro, toque no botão do Álbum, logo abaixo do caderninho. As primeiras fotos dele já estão lá.", target, "Abrir Álbum")
	var hints := {"talk:lais": "Toque na Laís, na Casa.", "talk:bloblo": "Toque na vovó Bloblo, no Sítio.", "open:bag": "Toque na aba Mochila.", "feed": "Dê comida na Tigela.", "pet": "Aba Tiro → faça carinho com o dedo.", "harvest": "Plante e colha.", "water": "Toque na plantinha com a gota.", "bathe": "Aba Tiro → Banho.", "play": "Aba Tiro → Brincar.", "trade": "Venda na Vila.", "sold": "Venda na Vila.", "explore": "Faça um passeio.", "walk": "Praça → Passeio: leve o Tiro para passear. " + str(Database.leash.get("texts", {}).get("level_info", "")), "talk:nina": "Toque na Nina, na Praça.", "produce": "Cozinhe no Fogão."}
	return _base(str(goal.get("label", "Seu objetivo")), hints.get(key, ""), target, "Ir")


static func _recipe(id: String, amount: int) -> Dictionary:
	var recipe: Dictionary = Database.recipes[id]
	var station: String = recipe.station
	var target := _focused("station:" + station, "recipe:" + id)
	var result := _base(Database.item_name(Database.recipe_output(recipe)), "", target, "Ir")
	# Bloqueios orientam o próximo passo; a faixa da receita mostra só ingredientes diretos.
	result["ingredients"] = []
	var pending := 0
	var ready := 0
	var remaining := 0
	for entry: Dictionary in GameState.station(station).queue:
		if entry.recipe == id:
			pending += int(entry.get("qty", recipe.get("qty", 1)))
			if float(entry.ready_at) <= GameState.now():
				ready += int(entry.get("qty", recipe.get("qty", 1)))
			remaining = maxi(remaining, int(ceil(float(entry.ready_at) - GameState.now())))
	var batches := ceili(float(maxi(0, amount - pending)) / maxi(1, GameState.recipe_quantity(id)))
	result["batches"] = batches
	result["pending"] = pending
	result.detail = "Faça %d× · %s cada" % [batches, TimeText.short(int(GameState.recipe_seconds(id)))]
	if pending > 0:
		result.detail += " · %d na fila" % pending
	if ready > 0 or (pending >= amount and pending > 0):
		result.action = "Pegar" if ready > 0 else "Ver"
		result.detail = "%d pronto(s)!" % ready if ready > 0 else "Já está no fogo · %s" % TimeText.short(remaining)
		return result
	if not GameState.has_upgrade(station):
		result.needs.append(_need("upgrade", station, 1))
	if GameState.content_error("recipe", id, recipe) != "":
		result.needs.append_array(_requirements(recipe.get("requirements", {})))
	_materials(result.ingredients, GameState.recipe_inputs(id), batches)
	if Database.stations[station].get("kind", "") == "animal" and GameState.animal_count(station) == 0:
		result["next"] = "Compre seu primeiro animal no abrigo"
		result["next_target"] = target
		result["next_action"] = "Comprar animais"
		return result
	_materials(result.needs, GameState.recipe_inputs(id), batches)
	if GameState.station(station).queue.size() >= GameState.station_slots(station):
		result["next"] = "Fila cheia: pegue ou espere"
		result["next_target"] = target
		result["next_action"] = "Ver"
	return result


## Consulta pura de uma obra: o que falta para começar ou o material restante da fase atual.
static func _project(id: String) -> Dictionary:
	var def := Database.project(id)
	var result := _base(str(def.get("name", id)), "Entregue o material da obra.", def.get("go", {}), "Ir")
	if def.is_empty():
		return result
	if GameState.projects.is_completed(id):
		result.detail = "Obra pronta!"
		return result
	if not GameState.project_started(id):
		result.detail = "Comece a obra."
		result.needs = _requirements(def.get("requirements", {}))
		result.needs.append(_need("coins", "", int(def.get("start_coins", 0))))
		return result
	_materials(result.needs, GameState.project_stage(id).get("remaining", {}))
	return result


static func _need(kind: String, id: String, amount: int) -> Dictionary:
	var have := 0
	var label := ""
	match kind:
		"produced":
			have = GameState.progress.stat("produce:" + id)
			label = "Fazer " + Database.item_name(id)
		"item":
			have = GameState.inventory.count(id)
			label = Database.item_name(id)
		"upgrade":
			have = 1 if GameState.has_upgrade(id) else 0
			label = str(Database.progression.upgrades[id].name)
		"skill":
			have = GameState.progress.skill_level(id)
			label = "%s nível %d" % [Database.progression.skills[id].name, amount]
		"coins":
			have = GameState.coins
			label = "Moedas"
		"quest":
			have = 1 if GameState.progress.claimed_quests.has(id) else 0
			label = str(Database.quests[id].name)
		"chapter":
			have = GameState.progress.chapter_index()
			label = _chapter_name(amount)
		"courage":
			have = GameState.courage()
			label = "Coragem"
		"project":
			have = 1 if GameState.projects.is_completed(id) else 0
			label = str(Database.project(id).get("name", id))
		"growth":
			var phase_index: int = GameState.growth.phase_index(id)
			have = 1 if phase_index >= 0 and GameState.growth.phase_index() >= phase_index else 0
			label = "Quando ele for " + str(Database.growth.phases[phase_index].name) if phase_index >= 0 else "Crescimento"
		"stat":
			have = GameState.progress.stat(id)
			label = str(Database.progression.settings.stat_labels.get(id, id))
			if id.begins_with("leash_walk:"):
				var route := id.trim_prefix("leash_walk:")
				label = "Passear junto: " + str(Database.walks.walks.get(route, {}).get("name", route))
			elif Database.progression.shop_items.has(id.trim_prefix("buy:")):
				label = str(Database.progression.shop_items[id.trim_prefix("buy:")].name)
	return {"kind": kind, "id": id, "amount": amount, "have": have, "label": label}


static func _requirements(requirements: Dictionary) -> Array[Dictionary]:
	var needs: Array[Dictionary] = []
	for id: String in requirements.get("stats", {}):
		if GameState.progress.stat(id) < int(requirements.stats[id]):
			needs.append(_need("stat", id, int(requirements.stats[id])))
	for item: String in requirements.get("produced", {}):
		if GameState.progress.stat("produce:" + item) < int(requirements.produced[item]):
			needs.append(_need("produced", item, int(requirements.produced[item])))
	for id: String in requirements.get("owned", []):
		if not GameState.has_upgrade(id):
			needs.append(_need("upgrade", id, 1))
	for id: String in requirements.get("quests", []):
		if not GameState.progress.claimed_quests.has(id):
			needs.append(_need("quest", id, 1))
	for id: String in requirements.get("projects", []):
		if not GameState.projects.is_completed(id):
			needs.append(_need("project", id, 1))
	if GameState.progress.chapter_index() < int(requirements.get("chapter", 1)):
		needs.append(_need("chapter", "", int(requirements.chapter)))
	if requirements.has("growth") and int(_need("growth", str(requirements.growth), 1).have) < 1:
		needs.append(_need("growth", str(requirements.growth), 1))
	for id: String in requirements.get("skills", {}):
		if GameState.progress.skill_level(id) < int(requirements.skills[id]):
			needs.append(_need("skill", id, int(requirements.skills[id])))
	return needs


static func _materials(needs: Array, materials: Dictionary, batches: int = 1) -> void:
	for item: String in materials:
		needs.append(_need("item", item, int(materials[item]) * batches))


## Prefere uma fonte acessível; evita mandar à mina fechada quando uma trilha já rende pedra.
static func best_source(item: String) -> Dictionary:
	var best := {}
	var score := INF
	for source: Dictionary in Database.item_sources(item):
		var candidate := {}
		var requirements := {}
		var station := ""
		if str(source.key).begins_with("orchard:"):
			return {"kind": "orchard", "id": item}
		if str(source.key).begins_with("harvest:"):
			var crop: String = str(source.key).trim_prefix("harvest:")
			candidate = {"kind": "crop", "id": crop}
			requirements = Database.crops[crop].get("requirements", {})
		elif str(source.key).begins_with("produce:"):
			for id: String in Database.recipes:
				if Database.recipe_output(Database.recipes[id]) == item:
					candidate = {"kind": "recipe", "id": id}
					requirements = Database.recipes[id].get("requirements", {})
					station = Database.recipes[id].station
					break
		elif str(source.key).begins_with("activity:"):
			var route: String = str(source.key).trim_prefix("activity:")
			candidate = {"kind": "route", "id": route}
			requirements = Database.progression.activities[route].get("requirements", {})
		elif str(source.key).begins_with("find:"):
			candidate = {"kind": "stat", "id": str(source.key)}
			requirements = Database.finds.worlds.get(str(source.key).trim_prefix("find:"), {}).get("requirements", {})
		elif str(source.key).begins_with("walk:"):
			var walk_id := str(source.key).trim_prefix("walk:")
			candidate = {"kind": "walk", "id": walk_id}
			requirements = GameState.walk_def(walk_id).get("requirements", {})
		elif str(source.key).begins_with("fish:"):
			candidate = {"kind": "stat", "id": str(source.key)}  # pescar na lagoa (a vara vem da vovó)
		elif str(source.key).begins_with("shop:"):
			var pack_id := str(source.key).trim_prefix("shop:")
			candidate = {"kind": "shop", "id": pack_id}
			requirements = Database.progression.shop_items.get(pack_id, {}).get("requirements", {})
		if candidate.is_empty():
			continue
		var target := Places.goal_target(source)
		var value := float(_requirements(requirements).size() * 100)
		if station != "" and not GameState.has_upgrade(station):
			value += 100
		if target.has("world") and Places.world_error(target.world) != "":
			value += 1000
		if value < score:
			score = value
			best = candidate
	if item == "dog_food":
		return {"kind": "care", "id": "feed"}
	return best


## Prefere a missão aberta; também revela a origem de um presente futuro.
static func _reward_step(item: String) -> String:
	for quest_id: String in GameState.progress.active_steps().values():
		if int(Database.quests[quest_id].get("rewards", {}).get("items", {}).get(item, 0)) > 0:
			return quest_id
	for quest_id: String in Database.quests:
		if Database.quests[quest_id].get("kind") != "retired" and not GameState.progress.claimed_quests.has(quest_id) and int(Database.quests[quest_id].get("rewards", {}).get("items", {}).get(item, 0)) > 0:
			return quest_id
	return chapter_reward_step(item)


## O último passo principal do capítulo cujo prêmio de capítulo dá o item ("" se nenhum capítulo dá).
static func chapter_reward_step(item: String) -> String:
	var chapters: Array = Database.progression.chapters
	for index in range(chapters.size()):
		if int(chapters[index].get("rewards", {}).get("items", {}).get(item, 0)) <= 0: continue
		var steps: Array[String] = GameState.progress.main_quests(index + 1)
		if not steps.is_empty():
			return steps[steps.size() - 1]
	return ""


static func reward_source_text(item: String, giver: String = "") -> String:
	for quest_id: String in Database.quests:
		if giver != "" and giver != quest_id: continue
		var quest: Dictionary = Database.quests[quest_id]
		if quest.get("kind") == "retired": continue
		if int(quest.get("rewards", {}).get("items", {}).get(item, 0)) <= 0: continue
		var npc := str(Database.npcs.get(str(quest.get("npc", "")), {}).get("name", ""))
		var target := Places.quest_target(quest_id)
		var world := str(Database.worlds.get(str(target.get("world", "")), {}).get("in_name", ""))
		var text := "%s %s · Missão “%s”." % [npc, world, quest.name]
		var deliveries := {}
		for goal: Dictionary in quest.goals:
			if goal.type == "deliver": deliveries[str(goal.key)] = int(deliveries.get(str(goal.key), 0)) + int(goal.target)
		if not deliveries.is_empty(): text += " Entregue " + Database.describe_amounts(deliveries) + " para receber."
		return text
	if giver != "" and giver == chapter_reward_step(item):
		var last: Dictionary = Database.quests[giver]
		return "Prêmio do capítulo, ao concluir “%s”." % str(last.name)
	return ""


## Fontes sem receita: contratos repetíveis e presentes de crescimento.
static func _gift_source(item: String, amount: int, trail: Array[String]) -> Dictionary:
	var best := ""
	var score := INF
	for id: String in Database.progression.orders:
		var order: Dictionary = Database.progression.orders[id]
		if int(order.get("rewards", {}).get("items", {}).get(item, 0)) <= 0: continue
		var value := float(_requirements(order.get("requirements", {})).size() * 1000)
		for input: String in order.inputs:
			value += maxi(0, int(order.inputs[input]) - GameState.inventory.count(input))
		value += minf(100, GameState.progress.cooldown_left("order:" + id, GameState.now()))
		if value < score:
			score = value
			best = id
	var result := {}
	if best != "":
		var order: Dictionary = Database.progression.orders[best]
		result = describe("order", best, 1, trail)
		result["source_text"] = "Vila → %s: “%s”. Entregue %s para receber %d %s. Pode repetir após a espera." % ["Minha banca" if MarketUi.is_contract(best) else "Encomendas", order.name, Database.describe_amounts(order.inputs), int(order.rewards.items[item]), Database.item_name(item)]
	else:
		for phase: Dictionary in Database.growth.phases:
			if int(phase.get("rewards", {}).get("items", {}).get(item, 0)) <= 0: continue
			result = _base(Database.item_name(item), "Veja os requisitos no Crescimento.", {"growth": true}, "Ver crescimento")
			result["source_text"] = "Presente ao chegar à fase %s do Tiro." % phase.name
			if GameState.growth.phase_index() >= GameState.growth.phase_index(str(phase.id)):
				result.source_text += " Você já recebeu esse presente uma vez."
			break
		if item == "milk_tooth":
			result = _base(Database.item_name(item), "Toque no montinho que o Tiro farejou na Casa.", {"world": "house", "place": "find"}, "Ir à Casa")
			result["source_text"] = "O primeiro montinho cavado a partir de Dentinhos traz o Dentinho de leite. É uma recordação única."
			if GameState.growth.phase_index() < GameState.growth.phase_index("teething"):
				result.target = {"growth": true}
				result.action = "Ver crescimento"
				result.detail = "Primeiro, ajude o Tiro a chegar a Dentinhos."
		if item == str(Database.meals.get("secret", {}).get("bait", "")) and item != "" and GameState.secret_active():
			result = _base(Database.item_name(item), "Toque no montinho que o Tiro farejou no Sítio.", {"world": "farm", "place": "find"}, "Ir ao Sítio")
			result["source_text"] = "Com o pedido secreto da vovó aberto, o Tiro pode achar uma minhoca gorda ao cavar. Ela só serve para o peixe dourado."
	if result.is_empty():
		var past := reward_source_text(item)
		if past != "":
			result = _base(Database.item_name(item), "Você já recebeu esse prêmio único. Ele não pode ser recebido de novo.", {"screen": "tasks"}, "Ver missões")
			result["source_text"] = past
	if result.is_empty():
		var rewards := Database.week_reward_sources(item)
		if not rewards.is_empty():
			result = _base(Database.item_name(item), str(rewards[0].name), rewards[0].target, "Ir")
	if result.is_empty():
		result = _base(Database.item_name(item), "Este item não tem uma fonte disponível no catálogo.", {"screen": "tasks"}, "Ver história")
	result.title = Database.item_name(item)
	result["stock"] = "%d/%d" % [GameState.inventory.count(item), amount]
	result["reward_source"] = true
	return result


static func _best_order() -> String:
	var best := ""
	var score := INF
	for id: String in Database.progression.orders:
		if MarketUi.is_contract(id): continue
		var order: Dictionary = Database.progression.orders[id]
		var value := float(_requirements(order.get("requirements", {})).size() * 1000)
		for item: String in order.inputs:
			value += maxi(0, int(order.inputs[item]) - GameState.inventory.count(item))
		value += GameState.progress.cooldown_left("order:" + id, GameState.now())
		if value < score:
			best = id
			score = value
	return best


static func _focused(panel: String, focus: String) -> Dictionary:
	var location := Database.place_with_panel(panel)
	return {"world": location[0], "place": focus, "spot": location[1], "hint": "%s → %s" % [Database.worlds[location[0]].name, Database.worlds[location[0]].places[location[1]].name]}


## Painel "Como fazer" (botão "?" e chips de ingrediente). `history` = etapas anteriores, para voltar.
static func open(kind: String, id: String, amount: int = 1, history: Array[Dictionary] = []) -> void:
	Events.sheet_requested.emit("Como fazer", panel(kind, id, amount, history))


## Visual "madeira ilustrada" (`HelpUi`): o que é (ícone + tem/precisa), o primeiro passo com Ir e o que falta, item por item.
static func panel(kind: String, id: String, amount: int = 1, history: Array[Dictionary] = []) -> Control:
	return HelpUi.build(kind, id, amount, history)


## Ícone do que o painel explica (missão = objetivo atual).
static func icon_for(kind: String, id: String) -> Texture2D:
	match kind:
		"moments":
			return UiKit.ui_icon(str(Database.growth.pillars.get(id, {}).get("icon", "tab_pet")))
		"growth":
			return UiKit.ui_icon("tab_pet")
		"growth_req":
			for row: Dictionary in GameState.growth_info().requirements:
				if str(row.id) != id: continue
				match str(row.type):
					"deliver": return Database.item_icon(str(row.item))
					"feed":
						var food := GameState.favorite_food() if row.item == "favorite" else str(row.item)
						return Database.item_icon(food) if Database.items.has(food) else UiKit.ui_icon("need_hunger")
					"owned": return UiKit.ui_icon(Database.progression.upgrades[str(row.upgrade)].get("icon", "tab_house"))
					"moments": return UiKit.ui_icon(str(Database.growth.pillars[row.pillar].icon))
					_: return GrowthUi.week_icon(row)
			return UiKit.ui_icon("tab_pet")
		"produced":
			return Database.item_icon(id)
		"quest":
			return ProgressionUi.goal_icon(ProgressionUi.current_goal(id))
		"item", "crop":
			return Database.item_icon(id)
		"recipe":
			return Database.item_icon(Database.recipe_output(Database.recipes[id]))
		"route":
			return UiKit.ui_icon(Database.progression.activities[id].get("icon", "action_play"))
		"walk":
			return UiKit.ui_icon("action_walk")
		"shop":
			var pack: Dictionary = Database.progression.shop_items.get(id, {})
			if pack.get("items", {}).is_empty():
				return load(str(Database.fishing.get("rods", {}).get(str(pack.get("rods", [""])[0]), {}).get("icon", ""))) as Texture2D
			return Database.item_icon(str(pack.items.keys()[0]))
		"order":
			return UiKit.ui_icon("item_treat_box")
		"care":
			return UiKit.ui_icon("need_hunger")
	return need_icon({"kind": kind, "id": id})


## Ícone de um requisito (item, construção, atributo, moedas, missão).
static func need_icon(need: Dictionary) -> Texture2D:
	var id: String = need.get("id", "")
	match str(need.get("kind", "")):
		"item":
			return Database.item_icon(id)
		"upgrade":
			return UiKit.ui_icon(Database.progression.upgrades[id].get("icon", "tab_house"))
		"skill":
			return UiKit.ui_icon(Database.progression.skills[id].get("icon", "xp"))
		"coins":
			return UiKit.ui_icon("coin")
		"growth_req":
			return icon_for("growth_req", id)
		"growth":
			return icon_for("growth", id)
		"courage":
			return UiKit.ui_icon("tab_pet")
		"stat":
			if Database.progression.shop_items.has(id.trim_prefix("buy:")):
				return UiKit.ui_icon(str(Database.progression.shop_items[id.trim_prefix("buy:")].get("icon", "tab_tasks")))
	return UiKit.ui_icon("tab_tasks")


## Coragem: o que é e de onde vêm os pontos (números lidos de `courage.json`). `id` = id do degrau (ou vazio).
static func _courage(id: String) -> Dictionary:
	var sources: Dictionary = Database.courage.get("sources", {})
	var level_name := ""
	for level: Dictionary in Database.courage.get("levels", []):
		if str(level.id) == id:
			level_name = str(level.name)
	var title := "Coragem: " + level_name if level_name != "" else "Coragem"
	var lines: Array[String] = [
		"Passeie junto, uma vez por período: %d" % int(sources.get("leash_walk", 0)),
		"Caminho novo: %d" % int(sources.get("route_first", 0)),
		"Amigo novo: %d" % int(sources.get("friend_first", 0)),
		"Primeira conversa com a Nina e com o Guia: %d" % int(sources.get("npc_first", 0)),
		"Pôr a coleira: %d" % int(sources.get("first_leash", 0)),
		"Primeira bolinha a dois: %d" % int(sources.get("duo_first", 0)),
		"Truque novo: %d" % int(sources.get("trick_learned", 0)),
		"Deixar passear: %d" % int(sources.get("free_walk", 0)),
	]
	var result := _base(title, "Passeie junto (uma vez por período), conheça caminhos e amigos.
" + "
".join(lines), _walks_target(), "Ir")
	return result


## Painel Passeios na Praça (sem alvo se a Praça ainda está fechada).
static func _walks_target() -> Dictionary:
	var target := Places.goal_target({"type": "courage", "key": ""})
	return target if not target.is_empty() else {"world": "park", "hint": "Praça → portão dos passeios"}


static func _go(target: Dictionary) -> void:
	if target.has("claim"):
		var tree := Engine.get_main_loop() as SceneTree
		ProgressionUi.claim_quest_fx(str(target.claim), tree.root.get_mouse_position())
	else:
		Places.go(target)


## "1 busca" / "3 buscas" (Natureza).
static func searches(count: int) -> String:
	return "1 busca" if count == 1 else "%d buscas" % count


## Nome do capítulo N (o jogador não vê o número).
static func _chapter_name(number: int) -> String:
	var chapters: Array = Database.progression.get("chapters", [])
	return str(chapters[number - 1].name) if number >= 1 and number <= chapters.size() else "Capítulo"


## Objetivo "o Tiro chega à fase X": os requisitos da próxima fase que ainda faltam, cada um tocável.
static func _growth_phase(id: String) -> Dictionary:
	var index: int = GameState.growth.phase_index(id)
	var name := str(Database.growth.phases[index].name) if index >= 0 else "Crescimento"
	var result := _base(name, "Veja o que ele precisa para crescer.", {"growth": true}, "Ir")
	if index < 0 or GameState.growth.phase_index() >= index:
		result.detail = "Ele já cresceu!"
		return result
	var info := GameState.growth_info()
	if info.ready:
		result.detail = "Tudo pronto: toque em Crescer!"
		return result
	for row: Dictionary in info.requirements:
		if not row.done:
			result.needs.append({"kind": "growth_req", "id": str(row.id), "amount": int(row.need), "have": mini(int(row.have), int(row.need)), "label": str(row.label)})
	return result


## Cada requisito indica uma ação disponível agora; nunca conta nem entrega pela consulta.
static func _growth_requirement(id: String, trail: Array[String]) -> Dictionary:
	for row: Dictionary in GameState.growth_info().requirements:
		if row.id != id: continue
		var result := _base(str(row.label), "Continue cuidando do Tiro.", {"screen": "pet"}, "Ir")
		match str(row.type):
			"owned": result = describe("upgrade", str(row.upgrade), 1, trail)
			"project": result = describe("project", str(row.project), 1, trail)
			"quest": result = describe("quest", str(row.quest), 1, trail)
			"deliver":
				result = describe("item", str(row.item), int(row.need) - int(row.have), trail)
				if GameState.inventory.count(str(row.item)) > 0:
					result = _base(str(row.label), "Você já tem. Vá até o Tiro e toque em Dar.", {"screen": "pet"}, "Ir")
			"feed":
				result.detail = "Dê comida ao Tiro nesta fase."
				if row.item == "any":
					result.detail = "Qualquer comida conta. Casa → Tigela: escolha uma comida para dar."
					if GameState.growth.phase == "newborn":
						result.detail = "Qualquer comida conta. Casa → Tigela: dê a ração que você ganhou."
					result.target = Places.goal_target({"type": "stat", "key": "feed"})
				elif row.item == "favorite" and not GameState.favorite_found():
					result.detail = "Ele ainda não provou a favorita. Experimente comidas novas."
					for food: String in GameState.untasted_foods().slice(0, 4):
						result.needs.append(_need("item", food, 1))
				elif row.item != "any":
					var food_id := GameState.favorite_food() if row.item == "favorite" else str(row.item)
					for recipe_id: String in Database.recipes:
						if Database.recipe_output(Database.recipes[recipe_id]) == food_id:
							return _growth_food(row, food_id, recipe_id, trail)
					result = describe("item", food_id, 1, trail)
					if GameState.inventory.count(food_id) > 0:
						result = _base(str(row.label), "Tiro → Comida: dê " + Database.item_name(food_id), {"screen": "pet"}, "Ir")
			"stat":
				var counter := str(row.counter)
				if counter == "well_fed_day":
					result = _base(str(row.label), "Dia + noite = 1 patinha.", {"screen": "pet"}, "Ir")
				elif counter in ["feed", "bathe", "play"]:
					var care := {"feed": ["Dê comida: toque em Cuidar, escolha Comida e arraste até a boca.", "feed"],
						"bathe": ["Dê banho: toque em Cuidar, escolha Banho e esfregue o Tiro.", "sponge"],
						"play": ["Brinque: toque em Cuidar, escolha Brincar e jogue a bolinha para cima.", "ball"]}
					result = _base(str(row.label), str(care[counter][0]), {"screen": "pet", "care": str(care[counter][1])}, "Ir")
				elif counter in ["path_stars", "play_stars", "play_run"]:
					var guide := {
						"path_stars": "No quintal, ganhe até 3 estrelas em cada fase. Dá para jogar de novo e melhorar.",
						"play_stars": "Vale no quintal e na lagoa: cada fase e cada peixe dão até 3. Dá para tentar de novo e melhorar.",
						"play_run": "Deslize para os lados para trocar de pista, para cima para pular e para baixo para abaixar.",
					}
					if counter == "play_run" and not GameState.yard_open("run"):
						result = _base(str(row.label), "A Corrida abre no quintal, depois do primeiro portão do caminho.", {"world": "farm", "place": "week_yard"}, "Ir")
					else:
						result = _base(str(row.label), str(guide[counter]), {"world": "farm", "place": "play:run" if counter == "play_run" else "week_yard" if GameState.yard_open("ball") else "fishing"}, "Ir")
				elif counter.begins_with("together:"):
					var dish := counter.trim_prefix("together:")
					result = _base(str(row.label), "Faça %s no fogão com o Cozinhar junto." % Database.item_name(dish).to_lower(),
						{"world": "house", "place": "cookbook:recipe:" + dish, "spot": "stove"}, "Ir")
				elif counter == "trick_learned":
					result = _base(str(row.label), "Aprenda Senta, Dá a pata e Deita na Aula do Tiro, e o Fala e o Rola com a Nina.", TrickUi.lesson_target(), "Ir")
				elif counter == "leash_walk":
					result = _base(str(row.label), "Passeie junto com a Laís: painel Passeios, no portão da Praça.", _walks_target(), "Ir")
				elif counter == "routes":
					result = _base(str(row.label), "Passeie por caminhos diferentes. Cada caminho novo conta uma vez e dá coragem.", _walks_target(), "Ir")
				else:
					result = describe("stat", counter, int(row.need), trail)
			"dishes":
				result = _base(str(row.label), "Cozinhe e dê ao Tiro pratos diferentes. Estrelas não criam prato novo.", {"world": "house", "place": "stove"}, "Ir")
			"dish_types":
				result = _base(str(row.label), str(row.how) + " " + GrowthUi.missing_types(row), {"world": "house", "place": "stove"}, "Ir")
			"dish_stars":
				result = _base(str(row.label), "Cozinhe junto no fogão: o prato sai com mais estrelas.", {"world": "house", "place": "stove"}, "Ir")
			"invented_dish":
				result = _base(str(row.label), "No fogão, em Inventar, junte ingredientes num prato novo.", {"world": "house", "place": "cookbook:invent"}, "Ir")
			"dish_key":
				var group: Dictionary = Database.growth.get("key_groups", {}).get(str(row.group), {})
				result = _base(str(row.label), "Dê ao Tiro uma refeição que leve %s." % str(group.get("name", "o ingrediente")), group.get("go", {"screen": "pet"}), "Ir")
			"trick_level":
				result = _base(str(row.label), GrowthUi.trick_line(str(row.trick)), TrickUi.lesson_target(), "Ir")
			"courage":
				result = describe("courage", str(row.level), 1, trail)
				result.detail = "Passeie junto (uma vez por período), conheça caminhos e amigos. Aventureiro = %d pontos." % int(row.need)
			"friends":
				result = _base(str(row.label), "Na Praça, toque num amigo e dê o petisco que ele gosta: o primeiro petisco dá um coração.", {"world": "park", "hint": "Praça → toque no amigo"}, "Ir")
			"collection": result = _base(str(row.label), "Faça na Costura da Praça.", {"world": "park", "place": "sewing"}, "Ir")
			"moments":
				result = _moments(str(row.pillar))
				result["steps"] = growth_care_steps(row)
				for care: Dictionary in result.steps:
					if care.done: continue
					result.detail = care.hint
					result.target = care.target
					break
		result.title = str(row.label)
		if row.type == "feed" and row.has("body_level"):
			result.detail += " As %d refeições também completam o Corpo necessário para crescer." % int(row.need)
		result.detail += " (%d/%d%s)" % [mini(int(row.have), int(row.need)) if not row.done else int(row.need), row.need, " ✓" if row.done else ""]
		result.target = result.get("next_target", result.target)
		result.action = "Ir"
		result.erase("next_action")
		return result
	return _base("Crescimento", "Veja a fase atual.", {"growth": true}, "Ir")


## Receita e próximo passo juntos: o jogador sabe qual comida, onde preparar e por que está bloqueada.
static func _growth_food(row: Dictionary, food: String, recipe_id: String, trail: Array[String]) -> Dictionary:
	var recipe: Dictionary = Database.recipes[recipe_id]
	var station := str(recipe.station)
	var station_name := str(Database.stations[station].name)
	var preparation := describe("recipe", recipe_id, 1, trail)
	var stock := GameState.inventory.count(food)
	var world_name := str(Database.worlds.get(str(preparation.target.get("world", "")), {}).get("name", ""))
	var guide := {"place": world_name + " → " + station_name,
		"preparation": "%s · rende %d porções" % [TimeText.short(int(recipe.seconds)), GameState.recipe_quantity(recipe_id)],
		"status": "Prepare a comida e depois dê ao Tiro na Tigela.", "next": "",
		"action": "Preparar no " + station_name, "target": preparation.target, "inputs": [], "done": bool(row.done)}
	for input: String in GameState.recipe_inputs(recipe_id):
		var need := _need("item", input, int(GameState.recipe_inputs(recipe_id)[input]))
		var source := best_source(input)
		need["where"] = ""
		if source.get("kind", "") == "crop": need.where = "Horta"
		elif source.get("kind", "") == "recipe": need.where = str(Database.stations[Database.recipes[source.id].station].name)
		elif source.get("kind", "") == "route": need.where = str(Database.progression.activities[source.id].name)
		guide.inputs.append(need)
	if row.done:
		guide.status = "Ele já comeu todas as porções necessárias."
		guide.action = "Ver crescimento"
		guide.target = {"growth": true}
	elif stock > 0:
		guide.status = "Você já tem %d. Dê essa comida ao Tiro na Tigela." % stock
		guide.action = "Dar ao Tiro"
		guide.target = Places.goal_target({"type": "stat", "key": "feed"})
	elif int(preparation.get("pending", 0)) > 0:
		guide.status = preparation.detail
		guide.action = "Pegar no " + station_name if preparation.action == "Pegar" else "Ver preparo"
	elif preparation.has("next"):
		guide.status = "Falta conseguir os ingredientes."
		for need: Dictionary in preparation.needs:
			if int(need.have) >= int(need.amount) or need.kind == "item": continue
			guide.status = "Para preparar, falta: " + str(need.label) + "."
			break
		if str(preparation.next).begins_with("Fila cheia"):
			guide.status = "A fila do %s está cheia. Pegue o que ficou pronto ou espere uma vaga." % station_name
			guide.action = "Ver fila no " + station_name
		elif guide.status == "Falta conseguir os ingredientes.":
			guide.next = "Veja abaixo o que falta. No %s, a receita já abre selecionada." % station_name
		else:
			guide.next = "Abra a receita para ver como liberar."
	var result := _base(Database.item_name(food), "", guide.target, guide.action)
	if row.has("body_level"):
		guide.status += " Essas porções também completam o Corpo desta etapa."
	result["food_guide"] = guide
	result["progress_text"] = "Já comeu %d de %d · Você tem %d" % [mini(int(row.have), int(row.need)), int(row.need), stock]
	return result


## Um cuidado por requisito, com momentos acumulados nesta fase.
static func growth_care_steps(row: Dictionary) -> Array[Dictionary]:
	var pillar := str(row.pillar)
	var have := int(row.get("have", GameState.growth.phase_moments.get(pillar, 0)))
	var need := int(row.get("need", row.get("qty", 1)))
	var done := bool(row.get("done", have >= need))
	var hint := str(_moments(pillar).detail) + " " + str({"coat": "Dê banho quando ele pedir ou escove uma vez por dia.", "smart": "Brinque quando ele pedir ou descubra achados e truques novos.", "brave": "Faça carinho quando ele pedir, passeie ou conheça novidades."}[pillar])
	if pillar == "brave": hint += " " + str(GameState.pet_growth_info().hint)
	if pillar == "smart": hint += " " + str(GameState.play_growth_info().hint)
	var action := str({"brave": "Fazer carinho", "smart": "Brincar", "coat": "Dar banho"}[pillar])
	return [{"id": pillar, "title": str(Database.growth.pillars[pillar].name), "progress": "%d/%d momentos%s" % [have, need, " · Completo" if done else ""], "fraction": float(have) / maxi(1, need), "done": done, "hint": hint, "target": {"screen": "pet"}, "action": action}]


## Fontes do catálogo, compartilhadas com o caderninho; consulta sem conceder momentos.
static func _moments(pillar: String) -> Dictionary:
	var labels: PackedStringArray = []
	for source: Dictionary in Database.growth.moments.sources.values():
		if source.pillar == pillar and source.has("label"):
			labels.append(str(source.label))
	var name := str(Database.growth.pillars.get(pillar, {}).get("name", "Crescimento"))
	var result := _base("Momentos de " + name, "De onde vêm: " + "; ".join(labels) + ". Atender desejos também conta.", {"screen": "pet"}, "Ir")
	result["sources"] = labels
	return result
