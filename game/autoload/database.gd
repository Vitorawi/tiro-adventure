extends Node
## Conteúdo do jogo, lido de game/data/*.json (autoload "Database").
##
## Itens, receitas, necessidades, ações e valores iniciais vivem nos JSON.
## Para adicionar conteúdo, edite os JSON — não o código dos sistemas.

var items: Dictionary = {}
var recipes: Dictionary = {}
var needs: Dictionary = {}
## Proteção da ausência (config.json "offline"): fração da taxa e teto de horas de queda por ausência contínua.
var offline: Dictionary = {}
## Relógio de refeições do filhote (config.json "meals"): janelas de almoço/jantar, opções de horário e metas do dia.
var meals: Dictionary = {}
var actions: Dictionary = {}
var stations: Dictionary = {}
var animals: Dictionary = {}
## Plantas da horta (data/crops.json): tempo, colheita e sprite da planta madura.
var crops: Dictionary = {}
## Sítio: nome, quantidade de canteiros e sprite do broto (config.json "farm").
var farm: Dictionary = {}
var xp: Dictionary = {}
var start: Dictionary = {}
## Versão publicada (commit + data), gravada pelo deploy em data/version.json.
var version: Dictionary = {}
var progression: Dictionary = {}
var quests: Dictionary = {}
var week_tutorials: Array = []
var week_story: Dictionary = {}
var week_routine: Dictionary = {}
var codex: Dictionary = {}  # Caderno do Tiro: os lugares, os grupos, quem dá e as falas
var npcs: Dictionary = {}
var collections: Dictionary = {}
## Mundos (casa, sítio, vila...): lugares, personagens e requisitos (data/worlds.json).
var worlds: Dictionary = {}
## Missões diárias e semanais (data/routines.json): modelos sorteados a cada período.
var routines: Dictionary = {}
## Desejos do Tiro (data/wishes.json): configurações e modelos de pedidos.
var wishes: Dictionary = {}
## Achados, sorteios e conjuntos do faro.
var finds: Dictionary = {}
## Passeios do Tiro (data/walks.json): configurações e caminhos.
var walks: Dictionary = {}
var friends: Dictionary = {}
## Pesca (data/fishing.json): catálogo de varas, iscas, peixes, peças e lendas (o motor lê lake_fishing.json).
var fishing: Dictionary = {}
## Desenho da horta (data/farm_art.json, gerado por tools/horta_art.py): fases e medidas de cada planta.
var farm_art: Dictionary = {}
## Telas dos abrigos (data/pens.json): lugares, ração e produto de cada uma. Abrigo fora daqui usa a bandeja antiga.
var pens: Dictionary = {}
## Coragem do Tiro (data/courage.json): degraus, fontes de pontos e avisos.
var courage: Dictionary = {}
## Passear junto (data/leash.json): regras do minijogo, sustos e eventos de história.
var leash: Dictionary = {}
## Passeio de plataforma (data/leash_course.json): percursos, física e trechos (motor em `LeashCourse`).
var leash_course: Dictionary = {}
## Bolinha "Vai buscar!" (data/yard_ball.json): física, cenas, níveis (motor em `YardBall`, que lê o mesmo arquivo).
var yard_ball: Dictionary = {}
## Obras comunitárias (data/projects.json): fases, taxa, prêmio. Vazio até as etapas 20–22.
var projects: Dictionary = {}
## Aba Inventar do fogão (data/invent.json): tipos de espaço, ingredientes, tipos de prato e o prato inventado.
var invent: Dictionary = {}
## Minigame Cozinhar junto (data/cooking.json): números dos gestos, estrelas, corte de tempo e cores.
var cooking: Dictionary = {}
## Pratos montados por peças (data/dish_art.json): cores, lugares e sombra; quem lê é o `DishArt`.
var dish_art: Dictionary = {}
## Cenas com personagem no topo das estações, da carroça e da banca (data/stage.json): fundo, personagem, falas.
var stage: Dictionary = {}
## Desenho grande de cada objetivo e prêmio dos pedidos (data/quest_art.json); quem lê é o `QuestArt`.
var quest_art: Dictionary = {}
## Lugares da tela do crescer e nome curto de cada pedido (data/growth_places.json); quem lê é o `GrowthPlaces`.
var growth_places: Dictionary = {}
## Frase curta e ganho de cada compra (data/buy.json); quem lê é o `BuyInfo`.
var buy: Dictionary = {}
## Motor de pratos (data/dishes.json): ingredientes, tipos, duplas, pratos com nome. Regras em `DishRules`.
var dishes: Dictionary = {}
var recipe_book: Dictionary = {}
var merchant_box: Dictionary = {}
var growth: Dictionary = {}
## Álbum de recordações (data/album.json): fotos, cenários e adereços.
var album: Dictionary = {}
var mood: Dictionary = {}
var album_config: Dictionary = {}
## A Casa que cresce (data/house.json): objetos que chegam, prateleira, brinquedos e bônus.
var house: Dictionary = {}
## Tabelas congeladas antes da R1 (data/legacy_r0.json): capacidades, rendimentos, mapa de missões. Só a migração lê.
var legacy: Dictionary = {}


## Foto do álbum ({} se o id não existe).
func photo(id: String) -> Dictionary:
	for entry: Dictionary in album.get("photos", []):
		if str(entry.id) == id:
			return entry
	return {}


## Seções que já aparecem para o jogador (as outras ficam escondidas até a etapa delas).
func album_sections() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for section: Dictionary in album.get("sections", []):
		if str(section.id) in album.get("active_sections", []):
			result.append(section)
	return result


func album_problems() -> Array[String]:
	var problems: Array[String] = []
	if int(album.get("schema", 0)) != 1:
		problems.append("album: schema inválido")
	var sections: Array[String] = []
	for section: Dictionary in album.get("sections", []):
		sections.append(str(section.get("id", "")))
	for active: Variant in album.get("active_sections", []):
		if str(active) not in sections:
			problems.append("album: seção ativa desconhecida " + str(active))
	var seen := {}
	for entry: Dictionary in album.get("photos", []):
		var id := str(entry.get("id", ""))
		if id == "" or seen.has(id):
			problems.append("album: id vazio ou repetido " + id)
		seen[id] = true
		if str(entry.get("section", "")) not in sections:
			problems.append(id + ": seção desconhecida")
		for event: Variant in AlbumRules.events_of(entry):
			if str(event) not in AlbumRules.EVENTS:
				problems.append(id + ": evento desconhecido " + str(event))
		var when: Variant = entry.get("when")
		if not when is Dictionary:
			problems.append(id + ": 'when' ausente")
		else:
			if when.size() > 3:
				problems.append(id + ": mais de 3 condições")
			for key: String in when:
				if key not in AlbumRules.CONDITIONS:
					problems.append(id + ": condição desconhecida " + key)
		var photo_def: Dictionary = entry.get("photo", {})
		if not album.get("scenes", {}).has(str(photo_def.get("scene", ""))):
			problems.append(id + ": cenário desconhecido")
		if str(photo_def.get("pose", {}).get("clip", "")) == "":
			problems.append(id + ": pose ausente")
		var active_entry: bool = str(entry.get("section", "")) in album.get("active_sections", [])
		for prop: Variant in photo_def.get("props", []):
			var def: Dictionary = album.get("props", {}).get(str(prop), {})
			if active_entry and (def.is_empty() or not ResourceLoader.exists(str(def.get("image", "")))):
				problems.append(id + ": adereço inexistente " + str(prop))
		for ref: Variant in [photo_def.get("compare", "")]:
			if str(ref) != "" and photo(str(ref)).is_empty():
				problems.append(id + ": foto de comparação inexistente " + str(ref))
		if str(entry.get("section", "")) in ["tricks", "sleep"] and str(entry.get("hint", "")) == "":
			problems.append(id + ": dica ausente")
		# Na foto a lápis e na faixa cabem frases curtas.
		var words: Dictionary = entry.get("album", {})
		if str(words.get("todo", "")) == "" or str(words.todo).length() > 34 or str(words.get("say", "")) == "" or str(words.say).length() > 48:
			problems.append(id + ": 'album.todo' ou 'album.say' ausente ou comprido")
		if not npcs.has(str(words.get("who", ""))):
			problems.append(id + ": 'album.who' desconhecido")
		if str(entry.get("title", "")).length() > 19:
			problems.append(id + ": título comprido para a foto")
	# Cada foto mora numa página só.
	var placed := {}
	for page: Dictionary in album.get("pages", []):
		if not (page.get("photos", []) as Array).size() in [4, 5, 6]:
			problems.append("album: página %s precisa de 4 a 6 fotos" % str(page.get("id", "")))
		if not (page.get("requirements", {}) as Dictionary).is_empty() and str(page.get("opens", "")) == "":
			problems.append("album: página %s não diz quando abre" % str(page.get("id", "")))
		for id: Variant in page.get("photos", []):
			if placed.has(str(id)) or not seen.has(str(id)):
				problems.append("album: foto repetida ou desconhecida nas páginas " + str(id))
			placed[str(id)] = true
	if placed.size() != seen.size():
		problems.append("album: %d fotos, mas %d nas páginas" % [seen.size(), placed.size()])
	return problems


func house_problems() -> Array[String]:
	var problems: Array[String] = []
	if int(house.get("schema", 0)) != 1:
		problems.append("house: schema inválido")
	for id: String in house.get("items", {}):
		var rule: Dictionary = house.items[id].get("rule", {})
		if rule.is_empty():
			problems.append("house: " + id + " sem regra")
		if rule.has("upgrade") and not progression.upgrades.has(str(rule.upgrade)):
			problems.append("house: " + id + " melhoria inexistente")
		if rule.has("growth") and growth.phases.filter(func(p: Dictionary) -> bool: return str(p.id) == str(rule.growth)).is_empty():
			problems.append("house: " + id + " fase inexistente")
	for entry: Dictionary in house.get("shelf", []):
		if photo(str(entry.get("photo", ""))).is_empty():
			problems.append("house: prateleira " + str(entry.get("id", "")) + " sem foto")
	for item: Variant in house.get("toys", []):
		if not bool(items.get(str(item), {}).get("toy", false)):
			problems.append("house: " + str(item) + " não é brinquedo")
	return problems


## Pesca: peixes com item e isca existente; iscas e varas coerentes; classes e níveis crescentes.
func fishing_problems() -> Array[String]:
	var problems: Array[String] = []
	if int(fishing.get("schema", 0)) != 1:
		problems.append("fishing: schema inválido")
	var baits: Dictionary = fishing.get("baits", {})
	for bait_id: String in baits:
		if not items.has(bait_id):
			problems.append("fishing: isca sem item " + bait_id)
	var fish: Dictionary = fishing.get("fish", {})
	for fish_id: String in fish:
		var def: Dictionary = fish[fish_id]
		if not items.has(fish_id):
			problems.append("fishing: peixe sem item " + fish_id)
		if not baits.has(str(def.get("bait", ""))):
			problems.append("fishing: isca inexistente em " + fish_id)
		var cm: Array = def.get("cm", [])
		if cm.size() != 2 or float(cm[0]) >= float(cm[1]):
			problems.append("fishing: faixa de cm inválida em " + fish_id)
	var rods: Dictionary = fishing.get("rods", {})
	for rod_id: String in rods:
		for bait_id: Variant in rods[rod_id].get("baits", []):
			if not baits.has(str(bait_id)):
				problems.append("fishing: isca inexistente na vara " + rod_id)
	var last := -1.0
	for cls: Dictionary in fishing.get("classes", []):
		if float(cls.get("min", 0.0)) <= last:
			problems.append("fishing: classes fora de ordem")
		last = float(cls.get("min", 0.0))
	var last_xp := -1
	for xp_needed: Variant in fishing.get("levels", []):
		if int(xp_needed) <= last_xp:
			problems.append("fishing: níveis fora de ordem")
		last_xp = int(xp_needed)
	_lake_problems(problems)
	problems.append_array(LakeStars.problems(fishing))
	var source: String = str(fishing.get("moment_first", {}).get("source", ""))
	if source != "" and not growth.get("moments", {}).get("sources", {}).has(source):
		problems.append("fishing: fonte de momento inexistente " + source)
	return problems


## Lagoa viva: textos e fundo de cada peixe, a dança e a briga de cada um no motor, ajudas e lendas.
func _lake_problems(problems: Array[String]) -> void:
	var lake := LakeFishing.data()
	var pieces: Dictionary = fishing.get("pieces", {})
	var helps: Dictionary = lake.get("helps", {})
	var dances: Dictionary = lake.get("call", {}).get("fish", {})
	var fights: Dictionary = lake.get("duel", {}).get("fish", {})
	var fish: Dictionary = fishing.get("fish", {})
	var legends: Dictionary = fishing.get("legends", {})
	for id: String in fish.keys() + legends.keys():
		if not dances.has(id):
			problems.append("lake_fishing: sem dança para " + id)
		if (fights.get(id, {}).get("rounds", []) as Array).is_empty():
			problems.append("lake_fishing: sem briga para " + id)
	for fish_id: String in fish:
		var def: Dictionary = fish[fish_id]
		for key: String in ["nick", "tip_call", "tip_fight", "says", "fact"]:
			if str(def.get(key, "")) == "":
				problems.append("fishing: %s sem %s" % [fish_id, key])
		if str(def.get("zone", "")) not in LakeFishing.BANDS:
			problems.append("fishing: fundo inválido em " + fish_id)
		if str(def.get("hour", "")) not in ["any", "morning", "night"]:
			problems.append("fishing: hora inválida em " + fish_id)
		if str(def.get("piece", "")) != "" and not pieces.has(str(def.piece)):
			problems.append("fishing: peça inexistente em " + fish_id)
		if str(dances.get(fish_id, {}).get("band", "")) != str(def.get("zone", "")):
			problems.append("lake_fishing: fundo diferente do catálogo em " + fish_id)
		if int(def.get("rarity", -1)) not in [0, 1, 2, 3]:
			problems.append("fishing: raridade inválida em " + fish_id)
	if (lake.get("rarity", {}).get("weights", []) as Array).size() != 4:
		problems.append("lake_fishing: a raridade pede quatro pesos")
	for piece_id: String in pieces:
		if not fishing.get("rods", {}).has(str(pieces[piece_id].get("rod", ""))):
			problems.append("fishing: ajuda sem vara " + piece_id)
		if not helps.has(piece_id) or str(helps[piece_id].name) != str(pieces[piece_id].get("name", "")):
			problems.append("lake_fishing: ajuda diferente do catálogo " + piece_id)
	for legend_id: String in legends:
		if not fish.has(str(legends[legend_id].get("species", ""))):
			problems.append("fishing: lenda sem espécie " + legend_id)
		for key: String in ["nick", "tip_call", "tip_fight", "says"]:
			if str(legends[legend_id].get(key, "")) == "":
				problems.append("fishing: %s sem %s" % [legend_id, key])
	if (lake.get("levels", []) as Array).size() != (fishing.get("levels", []) as Array).size():
		problems.append("lake_fishing: níveis diferentes do catálogo")


## Coragem: degraus em ordem crescente com nome, fontes não negativas.
func courage_problems() -> Array[String]:
	var problems: Array[String] = []
	if int(courage.get("schema", 0)) != 1:
		problems.append("courage: schema inválido")
	var last := -1
	for level: Dictionary in courage.get("levels", []):
		if str(level.get("name", "")) == "" or str(level.get("id", "")) == "":
			problems.append("courage: degrau sem id ou nome")
		if int(level.get("points", -1)) <= last:
			problems.append("courage: degraus fora de ordem em " + str(level.get("id", "")))
		last = int(level.get("points", -1))
	if (courage.get("levels", []) as Array).size() < 2:
		problems.append("courage: poucos degraus")
	for key: String in courage.get("sources", {}):
		if int(courage.sources[key]) < 0:
			problems.append("courage: fonte negativa " + key)
	return problems


## Passeio de plataforma: trechos bem formados e rotas que só citam trechos que existem.
func leash_course_problems() -> Array[String]:
	var problems: Array[String] = []
	if int(leash_course.get("schema", 0)) != 1:
		problems.append("leash_course: schema inválido")
	var ids := {}
	var roles := {}
	for chunk: Dictionary in leash_course.get("chunks", []):
		var id := str(chunk.get("id", ""))
		var width := int(chunk.get("w", 0))
		if id == "" or ids.has(id):
			problems.append("leash_course: trecho sem id ou repetido " + id)
		ids[id] = true
		roles[str(chunk.get("role", ""))] = true
		if str(chunk.get("ground", "")).length() != width:
			problems.append("leash_course: %s com chão fora da largura" % id)
		for key: String in chunk.get("rows", {}):
			var line := str(chunk.rows[key])
			if line.length() != width:
				problems.append("leash_course: %s fileira %s fora da largura" % [id, key])
			for c in line:
				if c not in ".o:B^hbT!FvV":
					problems.append("leash_course: %s com símbolo desconhecido %s" % [id, c])
		for arc: Array in chunk.get("arcs", []):
			if arc.size() != 3 or str(arc[2]) not in ["tap", "full", "double", "bounce", "launch", "glide"]:
				problems.append("leash_course: %s com arco inválido" % id)
		if chunk.has("scent") and ((chunk.scent as Array).size() != 5 or not chunk.has("dig")):
			problems.append("leash_course: %s com trilha sem 5 patinhas ou sem montinho" % id)
	var themes: Dictionary = leash_course.get("themes", {})
	for chunk: Dictionary in leash_course.get("chunks", []):
		if str(chunk.get("role", "")) != "tutorial" and str(chunk.get("role", "")) not in ["start", "rest"] and (int(chunk.get("d", 0)) < 1 or int(chunk.d) > 5):
			problems.append("leash_course: %s com dificuldade fora de 1 a 5" % chunk.id)
		for wind: Array in chunk.get("winds", []):
			if wind.size() != 3:
				problems.append("leash_course: %s com vento inválido" % chunk.id)
	var training: Dictionary = leash_course.get("training", {})
	if not leash_course.get("routes", {}).has(str(training.get("route", ""))):
		problems.append("leash_course: treino sem caminho")
	for id: String in training.get("chunks", []):
		if not ids.has(id):
			problems.append("leash_course: treino cita trecho inexistente " + id)
	for route: String in leash_course.get("routes", {}):
		if not themes.has(str(leash_course.routes[route].get("theme", ""))):
			problems.append("leash_course: %s sem tema" % route)
	for role: String in ["start", "final", "rest", "play", "bone", "friend", "scare", "find"]:
		if not roles.has(role):
			problems.append("leash_course: falta trecho do tipo " + role)
	for route: String in leash_course.get("routes", {}):
		if not walks.get("walks", {}).has(route):
			problems.append("leash_course: rota inexistente " + route)
		var cfg: Dictionary = leash_course.routes[route]
		if (cfg.get("speed", []) as Array).size() != 2 or float(cfg.get("seconds", 0)) < 20.0:
			problems.append("leash_course: %s sem speed/seconds" % route)
		for id: String in cfg.get("first", []):
			if not ids.has(id):
				problems.append("leash_course: %s cita trecho inexistente %s" % [route, id])
	if (leash_course.get("levels", []) as Array).size() != 10:
		problems.append("leash_course: precisa de 10 níveis")
		return problems
	# A novidade de cada nível tem um trecho próprio em cada caminho.
	for route: String in leash_course.get("routes", {}):
		var own: Array = leash_course.routes[route].get("levels", [])
		for i in 10:
			var level: Dictionary = leash_course.levels[i]
			if i < own.size():
				level = level.merged(own[i] as Dictionary, true)
			if (level.get("mix", []) as Array).size() != 5 or str(level.get("text", "")).length() > 26:
				problems.append("leash_course: %s nível %d com mix ou texto inválido" % [route, i + 1])
			var intro := str(level.get("new", ""))
			if intro != "" and not (leash_course.chunks as Array).any(func(c: Dictionary) -> bool:
					return str(c.get("intro", "")) == intro and int(c.get("from", 1)) <= i + 1 and (not c.has("routes") or route in (c.routes as Array))):
				problems.append("leash_course: %s sem trecho para a novidade %s" % [route, intro])
	return problems


## Passear junto: caminhos com bloco `leash` citam sustos e achados que existem; eventos de história
## cujo passo ainda não está em quests.json são ignorados (a etapa 03 cria as missões), sem erro.
func yard_ball_problems() -> Array[String]:
	var problems: Array[String] = []
	if int(yard_ball.get("schema", 0)) != 1:
		problems.append("yard_ball: schema inválido")
		return problems
	var targets: Dictionary = yard_ball.targets
	var levels: Array = yard_ball.levels
	if levels.size() != 10:
		problems.append("yard_ball: precisa de 10 níveis")
	for row: Dictionary in levels:
		var text := str(row.get("text", ""))
		if text == "" or text.length() > 28:
			problems.append("yard_ball: texto do nível %d vazio ou longo" % int(row.level))
		if float(row.tramp) <= 0.0 or (row.paws as Array).size() != 2 or float(row.paws[0]) >= float(row.paws[1]):
			problems.append("yard_ball: nível %d sem trampolim ou patinhas em ordem" % int(row.level))
	var ids := {}
	var covered := 0
	for band: Dictionary in yard_ball.bands:
		covered += int(band.to) - int(band.from) + 1
		if (band.scenes as Array).size() < 6:
			problems.append("yard_ball: faixa %d com menos de 6 cenas" % int(band.from))
		for scene: Dictionary in band.scenes:
			if ids.has(scene.id):
				problems.append("yard_ball: cena repetida " + str(scene.id))
			ids[scene.id] = true
			# Perto: no máximo um grupo, na beirada (ou a galinha). Meio: anda. Fundo: 3 coisas ou mais sempre.
			var near := 0
			var mid := 0
			var far := 0
			for item: Array in scene.items:
				var kind := str(item[0])
				var lane := int(item[1])
				if not targets.has(kind) or lane < 1 or lane > 3:
					problems.append("yard_ball: %s com item inválido %s" % [scene.id, kind])
					continue
				if lane == 1:
					near += 1
					if absf(float(item[2])) < 140.0 or kind not in ["blocks", "bear"]:
						problems.append("yard_ball: %s com %s na frente do trampolim" % [scene.id, kind])
				elif lane == 2 and kind in ["ducks", "train"]:
					mid += 1
				elif lane == 3 and kind != "star":
					far += 1
			if near > 1:
				problems.append("yard_ball: %s com mais de um grupo perto" % scene.id)
			if mid < 1 or far < 3 or far > 5:
				problems.append("yard_ball: %s sem movimento no meio ou com o fundo vazio" % scene.id)
	if covered != 10:
		problems.append("yard_ball: faixas não cobrem os 10 níveis")
	return problems


func leash_problems() -> Array[String]:
	var problems: Array[String] = []
	if int(leash.get("schema", 0)) != 2:
		problems.append("leash: schema inválido")
	for key: String in ["duration", "min_seconds", "energy"]:
		if float(leash.get(key, 0)) <= 0.0:
			problems.append("leash: %s inválido" % key)
	var scares: Dictionary = leash.get("scares", {})
	for id: String in walks.get("walks", {}):
		var block: Dictionary = walks.walks[id].get("leash", {})
		if block.is_empty():
			continue
		if int(block.get("scents", -1)) < 0 or int(block.get("scare_count", -1)) < 0:
			problems.append("leash: %s sem scents/scare_count" % id)
		if block.has("duration") and (float(block.duration) < 15.0 or float(block.duration) > float(leash.get("duration", 50)) * 2.0):
			problems.append("leash: %s com duration fora de 15 s e do dobro do padrão" % id)
		for scare: String in block.get("scares", []):
			if not scares.has(scare):
				problems.append("leash: %s cita susto inexistente %s" % [id, scare])
		if int(block.get("scare_count", 0)) > 0 and (block.get("scares", []) as Array).is_empty():
			problems.append("leash: %s tem sustos mas nenhum tipo" % id)
		for entry: Array in block.get("finds", []):
			if str(entry[0]) != "" and not items.has(str(entry[0])):
				problems.append("leash: %s cita item inexistente %s" % [id, entry[0]])
		if str(block.get("friend", "")) != "" and not friends.get("friends", {}).has(str(block.friend)) and not leash.get("buddies", {}).has(str(block.friend)):
			problems.append("leash: %s cita amigo inexistente %s" % [id, block.friend])
	for id: String in leash.get("story_events", {}):
		var event: Dictionary = leash.story_events[id]
		if not scares.has(str(event.get("scare", ""))):
			problems.append("leash: evento %s cita susto inexistente" % id)
		if not walks.get("walks", {}).has(str(event.get("route", ""))):
			problems.append("leash: evento %s cita caminho inexistente" % id)
	for buddy_id: String in leash.get("buddies", {}):
		var buddy: Dictionary = leash.buddies[buddy_id]
		if not friends.get("friends", {}).has(buddy_id):
			problems.append("leash: parceiro %s não é amigo" % buddy_id)
		if str(buddy.get("effect", "")) not in ["more_scents", "early_scents", "double_scent_finds", "longer_warn"]:
			problems.append("leash: parceiro %s com efeito desconhecido" % buddy_id)
	# Corrida sem paradas: trechos em batidas e níveis com batida/vão (o plano e o robô dependem disso).
	var game: Dictionary = leash.get("game", {})
	var seg_ids := {}
	for segment: Dictionary in game.get("segments", []):
		seg_ids[str(segment.get("id", ""))] = true
		if float(segment.get("length", 0.0)) <= 0.0 or (segment.get("items", []) as Array).is_empty():
			problems.append("leash: trecho %s sem length/items" % segment.get("id", "?"))
		for item: Dictionary in segment.get("items", []):
			if str(item.get("kind", "")) not in ["obstacle", "treat", "bone", "scent"]:
				problems.append("leash: trecho %s com item de tipo desconhecido" % segment.get("id", "?"))
			if str(item.get("kind", "")) == "obstacle" and str(item.get("fam", "")) not in ["low", "high", "air", "wide"]:
				problems.append("leash: trecho %s com família desconhecida" % segment.get("id", "?"))
	for needed: String in ["find_solo", "hop", "slide"]:
		if not seg_ids.has(needed):
			problems.append("leash: falta o trecho %s" % needed)
	for lv: Dictionary in game.get("levels", []):
		if float(lv.get("beat", 0.0)) <= 0.0 or (lv.get("gap_beats", []) as Array).size() != 2:
			problems.append("leash: nível sem beat/gap_beats")
	for route_id: String in game.get("themes", {}):
		for need: String in ["low", "high", "air", "wide", "fast_low", "fast_air"]:
			if (game.themes[route_id].get(need, []) as Array).is_empty():
				problems.append("leash: tema %s sem %s" % [route_id, need])
	var tutorial_route := str(leash.get("tutorial", {}).get("route", ""))
	if tutorial_route != "" and walks.get("walks", {}).get(tutorial_route, {}).get("leash", {}).is_empty():
		problems.append("leash: tutorial aponta para caminho sem leash")
	return problems


func growth_problems() -> Array[String]:
	var problems: Array[String] = []
	if int(growth.get("schema", 0)) != 1:
		problems.append("growth: schema inválido")
	for pillar: String in ["body", "coat", "smart", "brave"]:
		if not growth.get("pillars", {}).has(pillar):
			problems.append("growth: pilar ausente " + pillar)
	var moments: Dictionary = growth.get("moments", {})
	if int(moments.get("period_cap", 0)) <= 0: problems.append("growth: teto de período inválido")
	var starts: Array = []
	var period_ids := {}
	for period: Dictionary in moments.get("periods", []):
		starts.append(int(period.get("start", -1)))
		var period_id := str(period.get("id", ""))
		if period_id == "" or period_ids.has(period_id): problems.append("growth: período inválido")
		period_ids[period_id] = true
	if starts != [0, 6, 12, 18]: problems.append("growth: horários de período inválidos")
	var ids := {}
	var phases: Variant = growth.get("phases", [])
	if not phases is Array or phases.size() != 6:
		problems.append("growth: seis fases")
		return problems
	for value: Variant in phases:
		if not value is Dictionary:
			problems.append("growth: fase inválida")
			continue
		var phase: Dictionary = value
		var id := str(phase.get("id", ""))
		if id == "" or ids.has(id):
			problems.append("growth: fase duplicada ou vazia " + id)
		ids[id] = true
		var req_ids := {}
		for entry: Variant in phase.get("requirements", []):
			if not entry is Dictionary:
				problems.append(id + ": requisito inválido")
				continue
			var req: Dictionary = entry
			var req_id := str(req.get("id", ""))
			if req_id == "" or req_ids.has(req_id):
				problems.append(id + ": requisito duplicado ou vazio")
			req_ids[req_id] = true
			if str(req.get("type", "")) != "given":
				var seat: Dictionary = growth_places.get("steps", {}).get(id, {}).get(req_id, growth_places.get("steps", {}).get("*", {}).get(req_id, {}))
				if str(seat.get("name", "")) == "" or not growth_places.get("places", {}).has(str(seat.get("place", ""))):
					problems.append("%s: pedido %s sem lugar ou nome em growth_places.json" % [id, req_id])
			if req.has("hook") and not growth.get("hooks", {}).has(str(req.hook)):
				problems.append(id + ": gancho desconhecido " + str(req.hook))
			var ref := ""
			var catalog := {}
			match str(req.get("type", "")):
				"given": pass
				"stat":
					if str(req.get("counter", "")) == "":
						problems.append(id + ": contador vazio")
				"moments":
					if str(req.get("pillar", "")) not in ["brave", "smart", "coat"] or int(req.get("qty", 0)) <= 0:
						problems.append(id + ": momento inválido")
				"dishes", "dish_types", "dish_stars", "invented_dish":
					if int(req.get("qty", 0)) <= 0:
						problems.append(id + ": quantidade de pratos inválida")
					if str(req.type) == "dish_types" and int(req.get("qty", 0)) > (req.get("type_pool", []) as Array).size():
						problems.append(id + ": tipos de prato inválidos")
				"dish_key":
					if not growth.get("key_groups", {}).has(str(req.get("group", ""))):
						problems.append(id + ": grupo de prato-chave desconhecido")
				"trick_level":
					if str(req.get("trick", "")) == "" or int(req.get("level", 0)) <= 0:
						problems.append(id + ": truque ou nível inválido")
				"courage":
					var points := -1
					for step: Dictionary in courage.get("levels", []):
						if str(step.id) == str(req.get("level", "")):
							points = int(step.points)
					if points < 0 or int(req.get("qty", 0)) != points:
						problems.append(id + ": degrau de coragem inválido ou pontos diferentes de qty")
				"friends":
					if int(req.get("hearts", 0)) <= 0 or int(req.get("qty", 0)) <= 0 or int(req.qty) > friends.get("friends", {}).size():
						problems.append(id + ": amigos ou corações inválidos")
				"deliver", "feed":
					ref = str(req.get("item", ""))
					catalog = items
					if str(req.type) == "feed" and ref in ["any", "favorite"]:
						ref = ""
				"owned":
					ref = str(req.get("upgrade", ""))
					catalog = progression.get("upgrades", {})
				"quest":
					ref = str(req.get("quest", ""))
					catalog = quests
				"project":
					ref = str(req.get("project", ""))
					catalog = projects.get("projects", {})
				"collection":
					ref = str(req.get("collection", ""))
					catalog = collections
				_: problems.append(id + ": tipo de requisito desconhecido")
			if str(req.get("type", "")) in ["deliver", "feed", "owned", "quest", "project", "collection"] and ref == "" and not (str(req.get("type", "")) == "feed" and str(req.get("item", "")) in ["any", "favorite"]):
				problems.append(id + ": referência vazia")
			if ref != "" and not catalog.has(ref):
				problems.append(id + ": referência inexistente " + ref)
			if str(req.get("type", "")) in ["feed", "deliver", "stat"] and int(req.get("qty", 0)) <= 0:
				problems.append(id + ": quantidade inválida")
		for item: String in phase.get("rewards", {}).get("items", {}):
			if not items.has(item):
				problems.append(id + ": presente inexistente " + item)
	for item: String in items:
		var food: Dictionary = items[item].get("growth", {})
		for phase: String in food.get("phases", []):
			if not ids.has(phase): problems.append(item + ": fase da comida inválida")
	for pooled: Variant in growth.get("tastes", {}).get("favorite_pool", []):
		if not items.get(str(pooled), {}).has("feed"): problems.append("favorita inválida " + str(pooled))
	for source: String in moments.get("sources", {}):
		var rule: Dictionary = moments.sources[source]
		if str(rule.get("pillar", "")) not in ["brave", "smart", "coat"] or int(rule.get("qty", 0)) <= 0:
			problems.append(source + ": fonte de momento inválida")
	return problems


func _init() -> void:
	# Carrega no _init para estar pronto antes do _ready dos outros autoloads.
	items = _load("res://data/items.json")
	recipes = _load("res://data/recipes.json")
	crops = _load("res://data/crops.json")
	var config := _load("res://data/config.json")
	mood = config.get("mood", {})
	album_config = config.get("album", {})
	needs = config.get("needs", {})
	offline = config.get("offline", {})
	meals = config.get("meals", {})
	actions = config.get("actions", {})
	stations = config.get("stations", {})
	animals = config.get("animals", {})
	farm = config.get("farm", {})
	xp = config.get("xp", {})
	start = config.get("start", {})
	version = _load("res://data/version.json")
	progression = _load("res://data/progression.json")
	quests = _load("res://data/quests.json")
	week_tutorials = _load("res://data/week_tutorials.json").get("tutorials", [])
	week_story = _load("res://data/week_story.json")
	week_routine = _load("res://data/week_routine.json")
	codex = _load("res://data/codex.json")
	npcs = _load("res://data/npcs.json")
	collections = _load("res://data/collections.json")
	worlds = _load("res://data/worlds.json")
	routines = _load("res://data/routines.json")
	wishes = _load("res://data/wishes.json")
	finds = _load("res://data/finds.json")
	walks = _load("res://data/walks.json")
	friends = _load("res://data/friends.json")
	fishing = _load("res://data/fishing.json")
	farm_art = _load("res://data/farm_art.json")
	pens = _load("res://data/pens.json")
	courage = _load("res://data/courage.json")
	leash = _load("res://data/leash.json")
	leash_course = _load("res://data/leash_course.json")
	yard_ball = _load("res://data/yard_ball.json")
	projects = _load("res://data/projects.json")
	invent = _load("res://data/invent.json")
	dishes = _load("res://data/dishes.json")
	recipe_book = _load("res://data/recipe_book.json")
	merchant_box = _load("res://data/merchant_box.json")
	cooking = _load("res://data/cooking.json")
	dish_art = _load("res://data/dish_art.json")
	stage = _load("res://data/stage.json")
	quest_art = _load("res://data/quest_art.json")
	buy = _load("res://data/buy.json")
	_register_invented_recipe()
	growth = _load("res://data/growth.json")
	for phase: Dictionary in growth.get("phases", []):
		phase["body"] = str(DogArt.stage(str(phase.id)).home)
	growth_places = _load("res://data/growth_places.json")
	album = _load("res://data/album.json")
	house = _load("res://data/house.json")
	legacy = _load("res://data/legacy_r0.json")


## Mundo onde o personagem mora ("" se nenhum).
## Personagem em mais de um mundo (o Guia fica na Praça e na Natureza): vale o primeiro mundo já aberto.
func npc_world(npc_id: String) -> String:
	var first := ""
	for id: String in worlds:
		if npc_id in worlds[id].get("npcs", []):
			if first == "":
				first = id
			if GameState.requirement_error(worlds[id].get("requirements", {})) == "":
				return id
	return first


func gathering_site(route_id: String) -> String:
	var group: String = progression.activities.get(route_id, {}).get("place", "")
	for id: String in progression.get("nature_sites", {}):
		if group in progression.nature_sites[id].groups:
			return id
	return ""


## Lugar do mundo que abre um painel (ex.: "station:stove" -> "stove" na casa). Devolve [mundo, lugar].
## Um lugar pode juntar painéis: "stations:stove+oven" atende "station:stove" e "station:oven";
## "market:<aba>" atende "sell" e "orders"; "routes:walk+mine" atende "routes:walk" e "routes:mine".
func place_with_panel(panel: String) -> Array[String]:
	# Um objeto com painel próprio é destino melhor que um agrupamento de estações.
	for world_id: String in worlds:
		for place_id: String in worlds[world_id].get("places", {}):
			if worlds[world_id].places[place_id].get("panel", "") == panel:
				return [world_id, place_id]
	for world_id: String in worlds:
		var places: Dictionary = worlds[world_id].get("places", {})
		for place_id: String in places:
			if panel in panel_parts(places[place_id].get("panel", "")):
				return [world_id, place_id]
	return ["", ""]


## Painéis simples que um painel de lugar atende (ver place_with_panel).
func panel_parts(panel: String) -> PackedStringArray:
	var kind := panel.get_slice(":", 0)
	var args := panel.get_slice(":", 1).split("+") if ":" in panel else PackedStringArray()
	match kind:
		"petshop":
			return PackedStringArray(["petshop"])
		"stations":
			var parts: PackedStringArray = []
			for id in args:
				parts.append("station:" + id)
			return parts
		"market":
			return PackedStringArray(["sell", "orders"])
		"sell":
			return PackedStringArray(["sell", "market:sell"])
		"orders":
			return PackedStringArray(["orders", "market:orders"])
		"routes", "nature":
			var parts: PackedStringArray = []
			for id in args:
				parts.append("routes:" + id)
			return parts
	return PackedStringArray([panel])


## Lugar onde se compra a construção: o que a tem como "upgrade" (ou na lista "upgrades").
func place_of_upgrade(upgrade_id: String) -> Array[String]:
	for world_id: String in worlds:
		var places: Dictionary = worlds[world_id].get("places", {})
		for place_id: String in places:
			var place: Dictionary = places[place_id]
			if place.get("upgrade", "") == upgrade_id or upgrade_id in place.get("upgrades", []):
				return [world_id, place_id]
	for world_id: String in worlds:
		var places: Dictionary = worlds[world_id].get("places", {})
		for place_id: String in places:
			if "station:" + upgrade_id in panel_parts(places[place_id].get("panel", "")):
				return [world_id, place_id]
	return ["", ""]


## Layout de um ambiente (fundo, piso, móveis, pontos): game/data/rooms/<id>.json
func room(id: String) -> Dictionary:
	return _load("res://data/rooms/%s.json" % id)


## O que se mexe numa sala com `life` (peças, matinhos, pedaços do fundo): só é lido quando ela abre.
func room_life(id: String) -> Dictionary:
	return _load("res://data/%s.json" % id)


func item_name(id: String) -> String:
	if not items.has(id) and not collections.has(id) and fishing.get("rods", {}).has(id):
		return str(fishing.rods[id].get("name", id))
	if not items.has(id) and not collections.has(id) and fishing.get("pieces", {}).has(id):
		return str(fishing.pieces[id].get("name", id))
	return items.get(id, collections.get(id, {})).get("name", id)


## Ícone do item (campo "icon" em items.json); null se não tiver.
func item_icon(id: String) -> Texture2D:
	if collections.has(id):
		return _texture("res://assets/sprites/ui/icons/%s.png" % str(collections[id].get("icon", "")))
	if not items.has(id) and fishing.get("rods", {}).has(id):
		return _texture(str(fishing.rods[id].get("icon", "")))
	if not items.has(id) and fishing.get("pieces", {}).has(id):
		return _texture(str(fishing.pieces[id].get("icon", "")))
	var dish := DishArt.texture(id)  # prato montado por peças
	return dish if dish != null else _texture(items.get(id, {}).get("icon", ""))


## Saída comum para receitas de inventário, de roupas e de varas (estas nunca viram itens).
func recipe_output(recipe: Dictionary) -> String:
	return str(recipe.get("output_collection", recipe.get("output_rod", recipe.get("output_piece", recipe.get("output", "")))))


## Receita que entrega algo único (roupa da coleção ou vara de pesca): sem item, uma por vez.
func recipe_unique(recipe: Dictionary) -> bool:
	return recipe.has("output_collection") or recipe.has("output_rod") or recipe.has("output_piece")


func station_upgrade(id: String) -> String:
	if id == "":
		return ""
	for key: String in progression.get("upgrades", {}):
		if progression.upgrades[key].get("station", "") == id:
			return key
	return id


func need_icon(id: String) -> Texture2D:
	return _texture(needs.get(id, {}).get("icon", ""))


func need_color(id: String) -> Color:
	return Color.from_string(needs.get(id, {}).get("color", ""), Color(0.45, 0.8, 0.4))


## Planta no canteiro numa das quatro fases (1 a 4) e o legume inteiro, já colhido.
func crop_stage_texture(crop_id: String, stage: int) -> Texture2D:
	return _texture("res://assets/sprites/areas/farm/horta/p_%s_%d.png" % [crop_id, clampi(stage, 1, 4)])


func produce_texture(crop_id: String) -> Texture2D:
	return _texture("res://assets/sprites/ui/horta/v_%s.png" % crop_id)


## Toda cultura do jogo precisa de desenho e medidas na horta.
func farm_art_problems() -> Array[String]:
	var result: Array[String] = []
	for crop_id: String in crops:
		var data: Dictionary = farm_art.get("crops", {}).get(crop_id, {})
		if data.is_empty():
			result.append("farm_art: sem medidas para " + crop_id)
			continue
		for key: String in ["stages", "base", "lip"]:
			if (data.get(key, []) as Array).size() != 4:
				result.append("farm_art: %s sem as quatro fases em %s" % [crop_id, key])
		for stage in range(1, 5):
			if crop_stage_texture(crop_id, stage) == null:
				result.append("farm_art: falta o desenho %s fase %d" % [crop_id, stage])
		if produce_texture(crop_id) == null:
			result.append("farm_art: falta o legume " + crop_id)
	return result


func _texture(path: String) -> Texture2D:
	return load(path) if path != "" and ResourceLoader.exists(path) else null


func recipes_for(station_id: String) -> Array[String]:
	var result: Array[String] = []
	for id: String in recipes:
		if recipes[id].get("station") == station_id and not bool(recipes[id].get("hidden", false)):
			result.append(id)
	return result


## De onde vem um item (para o detalhe da Mochila): culturas, receitas, rotas, recompensas.
func sources_of(item_id: String) -> PackedStringArray:
	var lines: PackedStringArray = []
	if farm.get("orchard_fruit", {}).has(item_id):
		lines.append("Colher no pomar do Sítio")
	for id: String in crops:
		if crops[id].get("yield", {}).has(item_id):
			lines.append("Plantar e colher no Sítio")
			break
	for id: String in recipes:
		if recipe_output(recipes[id]) == item_id:
			lines.append("%s: %s" % [stations.get(recipes[id].station, {}).get("name", ""), describe_amounts(recipes[id].get("inputs", {}))])
	for id: String in progression.get("activities", {}):
		if progression.activities[id].get("rewards", {}).get("items", {}).has(item_id):
			lines.append("Rota: " + str(progression.activities[id].name))
	for entry: Dictionary in shops_selling(item_id):
		lines.append("%s · %d moedas" % [str(shop(str(entry.shop)).get("name", "")), int(entry.price)])
	for id: String in quests:
		if quests[id].get("rewards", {}).get("items", {}).has(item_id):
			lines.append("Missão: " + str(quests[id].name))
	if fishing.get("fish", {}).has(item_id):
		lines.append("Pesca: lagoa do Sítio")
	if item_id == "dog_food":
		lines.append("A Bloblo ajuda quando a comida acaba (Tigela)")
	return lines


## Onde um item é usado: receitas, construções, encomendas e entregas de missão.
func uses_of(item_id: String) -> PackedStringArray:
	var lines: PackedStringArray = []
	for id: String in recipes:
		if recipes[id].get("inputs", {}).has(item_id):
			lines.append("%s: %s" % [stations.get(recipes[id].station, {}).get("name", ""), item_name(recipe_output(recipes[id]))])
	for id: String in progression.get("upgrades", {}):
		if progression.upgrades[id].get("materials", {}).has(item_id):
			lines.append("Construir: " + str(progression.upgrades[id].name))
	for id: String in progression.get("orders", {}):
		if progression.orders[id].get("inputs", {}).has(item_id):
			lines.append("Encomenda: " + str(progression.orders[id].name))
	for id: String in quests:
		for goal: Dictionary in quests[id].get("goals", []):
			if goal.get("type", "") == "deliver" and goal.get("key", "") == item_id:
				lines.append("Missão: " + str(quests[id].name))
	if items.get(item_id, {}).has("feed"):
		lines.append("Comida para o Tiro")
	if item_id == "herb_shampoo":
		lines.append("Tiro → Banho → Com xampu")
	for id: String in friends.get("friends", {}):
		for wish: Dictionary in friends.friends[id].get("wishes", []):
			if str(wish.get("likes", "")) == item_id:
				lines.append("Petisco favorito: " + str(friends.friends[id].name))
				break
	return lines


## Texto "2x Cenoura, 1x Batata" a partir de um dicionário item -> quantidade.
func describe_amounts(amounts: Dictionary) -> String:
	var parts: PackedStringArray = []
	for id: String in amounts:
		parts.append("%dx %s" % [int(amounts[id]), item_name(id)])
	return ", ".join(parts)


func _load(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Database: falha ao ler %s" % path)
		return {}
	return parsed

## Definição de um projeto ({} se o id não existe).
func project(id: String) -> Dictionary:
	return projects.get("projects", {}).get(id, {})


## Ids dos projetos do catálogo.
func project_ids() -> Array:
	return projects.get("projects", {}).keys()


## Por que o projeto não pode existir para o jogador ("" = definição válida e sem pendência quebrada):
## fase sem id/repetida/sem material, item ou quantidade inválidos, requisito de projeto ausente ou cíclico.
func project_issue(id: String) -> String:
	return _project_issue(id, [])


func _project_issue(id: String, trail: Array) -> String:
	var def := project(id)
	if def.is_empty():
		return "Projeto desconhecido: " + id
	if id in trail:
		return "Requisito cíclico: " + " > ".join(trail) + " > " + id
	var phases: Array = def.get("phases", [])
	if phases.is_empty():
		return id + ": sem fases"
	var seen := {}
	for phase: Dictionary in phases:
		var phase_id := str(phase.get("id", ""))
		if phase_id == "" or seen.has(phase_id):
			return id + ": fase sem id ou repetida"
		seen[phase_id] = true
		var wanted: Dictionary = phase.get("items", {})
		if wanted.is_empty():
			return "%s/%s: fase sem material" % [id, phase_id]
		for item: String in wanted:
			if not self.items.has(item) or int(wanted[item]) <= 0 or float(wanted[item]) != float(int(wanted[item])):
				return "%s/%s: material inválido %s" % [id, phase_id, item]
	var gathering: Dictionary = def.get("gathering", {})
	if not gathering.is_empty():
		if float(gathering.get("hours", 0)) <= 0.0 or gathering.get("items", {}).is_empty():
			return id + ": encontro sem intervalo ou sem material"
		for item: String in gathering.items:
			if not self.items.has(item) or int(gathering.items[item]) <= 0:
				return "%s/encontro: material inválido %s" % [id, item]
	var next_trail := trail.duplicate()
	next_trail.append(id)
	for required: String in def.get("requirements", {}).get("projects", []):
		var reason := _project_issue(required, next_trail)
		if reason != "":
			return reason
	return ""


## Todos os problemas do catálogo (lista vazia = esquema coerente). Usado por testes e conteúdo.
func project_problems() -> Array[String]:
	var problems: Array[String] = []
	for id: String in project_ids():
		var reason := project_issue(id)
		if reason != "":
			problems.append(reason)
	return problems


## Receita "escondida" que só serve de suporte para a fila do fogão guardar os pratos do motor (`DishRules`): quem manda no que
## sai (item, tempo e estrelas) é o `job` do lote; nunca entra nas listas de pratos (`recipes_for` pula `hidden`).
func _register_invented_recipe() -> void:
	var data: Dictionary = invent.get("carrier", {})
	if data.is_empty():
		return
	recipes[dish_recipe_id()] = {
		"station": "stove", "inputs": {}, "output": str(dishes.get("gororoba", {}).get("item", "gororoba")), "qty": 1,
		"seconds": int(data.get("seconds", 60)), "hidden": true,
	}


func dish_recipe_id() -> String:
	return str(invent.get("carrier", {}).get("recipe", "dish_batch"))


## Item que um lote da fila entrega: o do `job` (pratos do motor) ou o da receita.
func entry_output(entry: Dictionary) -> String:
	var output := str(entry.get("job", {}).get("output", ""))
	return output if output != "" else recipe_output(recipes.get(str(entry.get("recipe", "")), {}))


## Duração do lote da fila: a do `job` (pratos do motor) ou a da receita.
func entry_seconds(entry: Dictionary) -> float:
	var seconds := float(entry.get("job", {}).get("seconds", 0.0))
	return seconds if seconds > 0.0 else float(recipes.get(str(entry.get("recipe", "")), {}).get("seconds", 1))


## Registra em `items` o item de um prato dinâmico (`dish_<tipo>_<ingredientes>_<estrelas>`). Devolve true se o id
## existe como item (já era conhecido ou acabou de ser registrado). Idempotente; ids que não são pratos devolvem false.
func ensure_dish(id: String) -> bool:
	if items.has(id):
		return true
	if not id.begins_with(DishRules.PREFIX):
		return false
	var def := DishRules.item_def(id)
	if def.is_empty():
		return false
	items[id] = def
	return true


## Problemas do dishes.json (lista vazia = coerente): itens, ordem, regras, duplas e pratos com nome.
## Problemas das frases e donos das missões (lista vazia = coerente): o que cada caixinha abre, as novidades
## anunciadas, o dono das semanais e das medalhas e o destino dos desafios da vovó.
func mission_problems() -> Array[String]:
	var problems: Array[String] = []
	var chapters: Array = progression.get("chapters", [])
	for index in mini(17, chapters.size()):
		var opens: Dictionary = chapters[index].get("opens", {})
		var text := str(opens.get("text", ""))
		if text == "" or text.length() > 22:
			problems.append("chapters[%d].opens: texto vazio ou com mais de 22 letras" % index)
		if not ResourceLoader.exists(str(opens.get("icon", ""))):
			problems.append("chapters[%d].opens: ícone inexistente %s" % [index, opens.get("icon", "")])
	var texts: Dictionary = progression.get("news", {}).get("text", {})
	if texts.is_empty():
		problems.append("news.text vazio")
	for key: String in texts:
		var kind := key.get_slice(":", 0)
		var id := key.get_slice(":", 1)
		var known := false
		match kind:
			"place": known = worlds.get(id.get_slice("/", 0), {}).get("places", {}).has(id.get_slice("/", 1))
			"walk": known = walks.get("walks", {}).has(id)
			"npc": known = npcs.has(id)
			"feature": known = progression.get("features", {}).has(id)
			"personality": known = id == "revealed"
		if not known:
			problems.append("news.text: chave desconhecida " + key)
	for id: String in quests:
		if not quests[id].has("opens"):
			continue
		var opens: Dictionary = quests[id].opens
		if str(quests[id].get("kind", "")) != "main" or str(opens.get("text", "")) == "" or str(opens.text).length() > 22:
			problems.append("quests.%s.opens: só na história, com texto de até 22 letras" % id)
		if not ResourceLoader.exists(str(opens.get("icon", ""))):
			problems.append("quests.%s.opens: ícone inexistente %s" % [id, opens.get("icon", "")])
	for id: String in routines.get("weekly", {}).get("missions", {}):
		if not npcs.has(str(routines.weekly.missions[id].get("npc", ""))):
			problems.append("routines.weekly.%s: npc desconhecido" % id)
	for id: String in week_routine.get("lines", {}):
		var npc := str(week_routine.lines[id].get("npc", ""))
		if npc != "tiro" and not npcs.has(npc):
			problems.append("week_routine.lines.%s: npc desconhecido" % id)
	for entry: Dictionary in week_story.get("days", []):
		if int(entry.get("chapter", 0)) < 1 or (entry.get("go", {}) as Dictionary).is_empty():
			problems.append("week_story.days (%s): falta chapter ou go" % entry.get("counter", ""))
	return problems


## Problemas do stage.json (lista vazia = coerente): arquivos de arte e falas mínimas de cada cena.
func stage_problems() -> Array[String]:
	var problems: Array[String] = []
	if int(stage.get("schema", 0)) != 1:
		problems.append("stage: schema inválido")
	var scenes: Dictionary = stage.get("scenes", {})
	for id: String in scenes:
		var def: Dictionary = scenes[id]
		var dir := "res://assets/sprites/ui/stage/"
		if not ResourceLoader.exists(dir + "scene_%s.png" % str(def.get("scene", ""))):
			problems.append("stage: cena %s sem fundo" % id)
		if bool(def.get("front", false)) and not ResourceLoader.exists(dir + "scene_%s_front.png" % str(def.get("scene", ""))):
			problems.append("stage: cena %s sem balcão" % id)
		if not ResourceLoader.exists(dir + "%s.png" % str(def.get("char", ""))):
			problems.append("stage: cena %s sem personagem" % id)
		if not (def.get("lines", {}) as Dictionary).has("idle"):
			problems.append("stage: cena %s sem fala idle" % id)
	for group: String in ["stations", "screens"]:
		var map: Dictionary = stage.get(group, {})
		for key: String in map:
			if not scenes.has(str(map[key])):
				problems.append("stage: %s/%s aponta para cena inexistente" % [group, key])
	return problems


## Problemas do dish_art.json (lista vazia = coerente): cor de cada ingrediente, lugares e todas as peças.
func dish_art_problems() -> Array[String]:
	var problems: Array[String] = []
	if int(dish_art.get("schema", 0)) != 1:
		problems.append("dish_art: schema inválido")
	var names: Array[String] = ["shadow"]
	for id: String in dishes.get("ingredients", {}):
		var def: Dictionary = dish_art.get("ingredients", {}).get(id, {})
		if (def.get("color", []) as Array).size() != 3 or float(def.get("weight", 0.0)) <= 0.0:
			problems.append("dish_art: ingrediente %s sem cor" % id)
		names.append("ing_%s_wet" % id)
		names.append("ing_%s_dry" % id)
	var types: Array = dishes.get("types", {}).keys()
	types.append(DishArt.GOROROBA)
	for type: String in types:
		if (dish_art.get("food_rects", {}).get(type, []) as Array).size() != 4:
			problems.append("dish_art: %s sem área da comida" % type)
		names.append("base_" + type)
		names.append("mask_" + type)
		var max_count := int(dishes.get("types", {}).get(type, {}).get("max", 0))
		var table: String = "wet" if type in dish_art.get("wet_types", []) else "dry"
		for count in range(1, max_count + 1):
			if (dish_art.get("spots", {}).get(table, {}).get(str(count), []) as Array).size() != count:
				problems.append("dish_art: %s sem lugares para %d" % [type, count])
	for name: String in names:
		if not ResourceLoader.exists(DishArt.DIR + name + ".png"):
			problems.append("dish_art: peça %s.png faltando" % name)
	return problems


## Problemas do cooking.json (lista vazia = coerente).
func cooking_problems() -> Array[String]:
	var problems: Array[String] = []
	if int(cooking.get("schema", 0)) != 1:
		problems.append("cooking: schema inválido")
	for stars: String in ["1", "2", "3"]:
		if not cooking.get("time_cut", {}).has(stars):
			problems.append("cooking: sem corte de tempo para %s estrela(s)" % stars)
	var colors: Dictionary = cooking.get("colors", {})
	for id: String in dishes.get("ingredients", {}):
		if not colors.has(id):
			problems.append("cooking: ingrediente %s sem cor" % id)
	return problems + cook_play_problems()


## Problemas do merchant_box.json (a caixa do Feirante): níveis em ordem, prêmios que existem e quem pede.
func merchant_box_problems() -> Array[String]:
	var problems: Array[String] = []
	var levels: Array = merchant_box.get("levels", [])
	if int(merchant_box.get("schema", 0)) != 1 or levels.is_empty():
		return ["merchant_box: schema inválido"]
	for index in levels.size():
		var level: Dictionary = levels[index]
		if int(level.ways[0]) < 1 or int(level.ways[1]) < int(level.ways[0]) or int(level.max) not in [1, 2, 3]:
			problems.append("merchant_box: nível %d com limites errados" % (index + 1))
		if (int(level.up) <= 0) != (index == levels.size() - 1):
			problems.append("merchant_box: estrelas do nível %d" % (index + 1))
		if index > 0 and int(level.ways[1]) >= int(levels[index - 1].ways[1]):
			problems.append("merchant_box: o nível %d não aperta" % (index + 1))
		for id: String in level.get("rewards", {}).get("items", {}):
			if not items.has(id):
				problems.append("merchant_box: item desconhecido " + id)
	for client: Dictionary in merchant_box.get("clients", []):
		if not npcs.has(str(client.npc)):
			problems.append("merchant_box: quem pede não existe: " + str(client.npc))
	return problems


## Problemas do cook_play.json (minigame "Capricha, chef!"): gesto conhecido, tiras de corte e peças com arte.
func cook_play_problems() -> Array[String]:
	var problems: Array[String] = []
	var cfg := CookPlay.data()
	if int(cfg.get("schema", 0)) != 1:
		problems.append("cook_play: schema inválido")
		return problems
	for item: String in cfg.ingredients:
		var entry: Dictionary = cfg.ingredients[item]
		if str(entry.get("gesture", "")) not in ["slice", "pumpkin", "egg", "corn", "hold"]:
			problems.append("cook_play: gesto de %s desconhecido" % item)
		if str(entry.get("gesture", "")) == "slice" and not (cfg.strips as Dictionary).has(str(int(entry.hits))):
			problems.append("cook_play: %s sem tira de %d cortes" % [item, int(entry.hits)])
	for id: String in cfg.design_defs:
		for slot: Dictionary in (cfg.design_defs[id].slots as Array) + (cfg.design_defs[id].extras as Array):
			if not (cfg.art as Dictionary).has(str(slot.img)):
				problems.append("cook_play: desenho %s usa arte desconhecida %s" % [id, slot.img])
	for key: String in cfg.designs:
		if not (cfg.design_defs as Dictionary).has(str(cfg.designs[key])):
			problems.append("cook_play: desenho %s não existe" % cfg.designs[key])
	return problems


func dish_problems() -> Array[String]:
	var problems: Array[String] = []
	if int(dishes.get("schema", 0)) != 1:
		problems.append("dishes: schema inválido")
	var ingredients: Dictionary = dishes.get("ingredients", {})
	for id: String in ingredients:
		var def: Dictionary = ingredients[id]
		if (def.get("items", []) as Array).is_empty():
			problems.append("dishes: %s sem item" % id)
		for item: Variant in def.get("items", []):
			if not items.has(str(item)):
				problems.append("dishes: %s usa item inexistente %s" % [id, item])
		if not dishes.get("categories", {}).has(str(def.get("category", ""))):
			problems.append("dishes: %s com categoria inválida" % id)
		if not dishes.get("tastes", {}).has(str(def.get("taste", ""))):
			problems.append("dishes: %s com sabor inválido" % id)
		for key: String in dishes.get("nutrients", {}):
			if not (def.get("n", {}) as Dictionary).has(key):
				problems.append("dishes: %s sem o nutriente %s" % [id, key])
	for type: String in dishes.get("types", {}):
		var type_def: Dictionary = dishes.types[type]
		if not items.has(str(type_def.get("icon_item", ""))):
			problems.append("dishes: tipo %s sem ícone" % type)
		if int(type_def.get("min", 1)) > int(type_def.get("max", 1)):
			problems.append("dishes: tipo %s com min > max" % type)
		if "_" in type or "+" in type:
			problems.append("dishes: id de tipo inválido " + type)
	for duple: Dictionary in dishes.get("duples", []):
		if not ingredients.has(str(duple.get("a", ""))) or not ingredients.has(str(duple.get("b", ""))):
			problems.append("dishes: dupla %s com ingrediente inexistente" % duple.get("id", ""))
	var seen := {}
	for entry: Dictionary in dishes.get("named", []):
		var key := "%s|%s" % [entry.get("type", ""), ",".join(DishRules.canon(entry.get("ingredients", [])))]
		if seen.has(key):
			problems.append("dishes: prato com nome repetido " + str(entry.get("id", "")))
		seen[key] = true
		if str(DishRules.evaluate(str(entry.get("type", "")), entry.get("ingredients", [])).get("state", "")) != "dish":
			problems.append("dishes: %s não forma o prato do tipo" % entry.get("id", ""))
		if entry.has("icon_item") and not items.has(str(entry.icon_item)):
			problems.append("dishes: %s com ícone inexistente" % entry.get("id", ""))
	if not items.has(str(dishes.get("gororoba", {}).get("item", ""))):
		problems.append("dishes: item da Gororoba inexistente")
	problems.append_array(RecipeTitles.problems())
	return problems


## Problemas do invent.json (lista vazia = coerente): ids de itens, tipos de espaço e pratos existem.
func invent_problems() -> Array[String]:
	var problems: Array[String] = []
	var kinds: Dictionary = invent.get("slot_kinds", {})
	for id: String in invent.get("items", {}):
		if not items.has(id):
			problems.append("invent: item inexistente " + id)
		for kind: String in invent.items[id]:
			if not kinds.has(kind):
				problems.append("invent: tipo de espaço inexistente %s em %s" % [kind, id])
	for kind: String in invent.get("recommended", {}):
		if not kinds.has(kind):
			problems.append("invent: recomendados de tipo inexistente " + kind)
		for id: String in invent.recommended[kind]:
			if not items.has(id):
				problems.append("invent: recomendado inexistente " + id)
	for def: Dictionary in invent.get("dish_types", []):
		if not items.has(str(def.get("dish", ""))):
			problems.append("invent: prato inexistente em " + str(def.get("id", "")))
		var count: int = (def.get("slots", []) as Array).size()
		if not dishes.get("types", {}).has(str(def.get("id", ""))):
			problems.append("invent: %s não é um tipo de dishes.json" % def.get("id", ""))
		elif count < int(dishes.types[str(def.id)].get("min", 1)) or count > int(dishes.types[str(def.id)].get("max", 4)):
			problems.append("invent: %s com número de espaços fora de dishes.json" % def.get("id", ""))
		if count < 1 or count > 4:
			problems.append("invent: %s tem %d espaços (1 a 4)" % [def.get("id", ""), count])
		for kind: String in def.get("slots", []):
			if not kinds.has(kind):
				problems.append("invent: espaço inexistente %s em %s" % [kind, def.get("id", "")])
	if not recipes.has(dish_recipe_id()):
		problems.append("invent: receita de suporte dos pratos do motor inexistente")
	return problems


func shop(id: String) -> Dictionary:
	return progression.get("shops", {}).get(id, {})


## Loja que fica no lugar (mundo + lugar) ou "" se não houver.
func shop_of_place(world_id: String, place_id: String) -> String:
	var shops: Dictionary = progression.get("shops", {})
	for id: String in shops:
		if str(shops[id].get("world", "")) == world_id and str(shops[id].get("place", "")) == place_id:
			return id
	return ""


## Lojas que vendem o item: [{shop, id (pacote), price, qty}].
func shops_selling(item_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var items: Dictionary = progression.get("shop_items", {})
	for id: String in items:
		if items[id].get("items", {}).has(item_id) and str(items[id].get("shop", "")) != "petshop":
			result.append({"shop": str(items[id].shop), "id": id, "price": int(items[id].price), "qty": int(items[id].items[item_id])})
	return result


func shop_problems() -> PackedStringArray:
	var problems: PackedStringArray = []
	var shops: Dictionary = progression.get("shops", {})
	var items: Dictionary = progression.get("shop_items", {})
	for id: String in items:
		var data: Dictionary = items[id]
		if not shops.has(str(data.get("shop", ""))):
			problems.append("shop_items.%s: loja inexistente" % id)
		for item: String in data.get("items", {}):
			if not self.items.has(item):
				problems.append("shop_items.%s: item %s inexistente" % [id, item])
		for item: String in data.get("materials", {}):
			if not self.items.has(item):
				problems.append("shop_items.%s: material %s inexistente" % [id, item])
		for rod: String in data.get("rods", []):
			if not fishing.get("rods", {}).has(rod):
				problems.append("shop_items.%s: vara %s inexistente" % [id, rod])
		for entry: Dictionary in data.get("rotation", []):
			if entry.get("items", {}).is_empty() or int(entry.get("price", 0)) <= 0:
				problems.append("shop_items.%s: entrada da rotação sem itens ou preço" % id)
			for item: String in entry.get("items", {}):
				if not self.items.has(item):
					problems.append("shop_items.%s: item %s da rotação inexistente" % [id, item])
		var upgrade := str(data.get("upgrade", ""))
		if upgrade != "" and not progression.upgrades.has(upgrade):
			problems.append("shop_items.%s: construção inexistente" % id)
		var collection := str(data.get("collection", ""))
		if collection != "" and not collections.has(collection):
			problems.append("shop_items.%s: apetrecho inexistente" % id)
		if data.has("crop") and not crops.has(str(data.crop)):
			problems.append("shop_items.%s: planta inexistente" % id)
		for piece: String in data.get("pieces", []):
			if not fishing.get("pieces", {}).has(piece):
				problems.append("shop_items.%s: peça %s inexistente" % [id, piece])
		if collection == "" and not data.has("crop") and data.get("items", {}).is_empty() and data.get("rods", []).is_empty() and data.get("pieces", []).is_empty() and data.get("rotation", []).is_empty() and upgrade == "" and not data.get("plot", false):
			problems.append("shop_items.%s: sem produto" % id)
		if int(data.get("price", 0)) <= 0 and data.get("rotation", []).is_empty():
			problems.append("shop_items.%s: preço inválido" % id)
		if data.has("max") and int(data.max) < 1:
			problems.append("shop_items.%s: max < 1" % id)
		if data.has("daily") and int(data.daily) < 1:
			problems.append("shop_items.%s: daily < 1" % id)
	return problems


## Fontes como objetivos, compartilhadas pela navegação das missões.
func item_sources(item_id: String) -> Array[Dictionary]:
	var sources: Array[Dictionary] = []
	if farm.get("orchard_fruit", {}).has(item_id):
		sources.append({"type": "stat", "key": "orchard:" + item_id})
	for entry: Dictionary in shops_selling(item_id):
		sources.append({"type": "stat", "key": "shop:" + str(entry.id)})
	for id: String in crops:
		if crops[id].get("yield", {}).has(item_id):
			sources.append({"type": "stat", "key": "harvest:" + id})
	for id: String in recipes:
		if recipe_output(recipes[id]) == item_id:
			sources.append({"type": "stat", "key": "produce:" + item_id})
	for id: String in progression.activities:
		if progression.activities[id].get("rewards", {}).get("items", {}).has(item_id):
			sources.append({"type": "stat", "key": "activity:" + id})
	if fishing.get("fish", {}).has(item_id):
		sources.append({"type": "stat", "key": "fish:" + item_id})  # pescado na lagoa do Sítio
	if item_id == "dog_food":
		sources.append({"type": "stat", "key": "feed"})
	# Achados (pedaços do mapa...): onde o Tiro cava no mundo que os garante ou sorteia.
	for world: String in (finds.get("worlds", {}) if items.get(item_id, {}).get("category", "") == "find" else {}):
		var entries: Array = finds.worlds[world].get("guaranteed", []) + finds.worlds[world].get("table", [])
		if entries.any(func(entry: Dictionary) -> bool: return entry.get("items", {}).has(item_id)):
			sources.append({"type": "stat", "key": "find:" + world})
	for id: String in (walks.get("walks", {}) if items.get(item_id, {}).get("category", "") == "trail" else {}):
		var loot: Dictionary = walks.walks[id].get("loot", {})
		var found: bool = loot.get("first", {}).get("items", {}).has(item_id)
		for entry: Dictionary in loot.get("table", []):
			found = found or entry.get("items", {}).has(item_id)
		if found:
			sources.append({"type": "stat", "key": "walk:" + id})
	return sources


func week_reward_sources(item_id: String) -> Array[Dictionary]:
	var sources: Array[Dictionary] = []
	for daily: Dictionary in week_routine.daily.values():
		if daily.rewards.get("items", {}).has(item_id):
			sources.append({"kind": "week_daily", "id": item_id, "name": week_routine.text.daily_source,
				"target": {"screen": "tasks"}})
			break
	for line: Dictionary in week_routine.lines.values():
		for step: Dictionary in line.steps:
			if step.get("rewards", {}).get("items", {}).has(item_id):
				sources.append({"kind": "week_line", "id": step.id, "name": "%s · %s" % [line.title, step.name],
					"target": {"notebook": "missions"}})
	return sources
