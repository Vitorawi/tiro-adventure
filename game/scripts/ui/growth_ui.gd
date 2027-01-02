class_name GrowthUi
extends RefCounted
## O crescimento em palavras e desenhos: o que cada pedido pede, a frase, o desenho e para onde o botão leva
## (`step_view`, `step_art`, `how`, `recommended`), a entrega de presentes (`give`) e a Caderneta (`history`).
## A tela é a `GrowthPage`; toda regra continua no GameState.


## `select` = id do pedido que já abre em destaque (a aula da comida e o "Ver" de uma missão usam).
static func open(select: String = "") -> void:
	GameState.note_screen_opened("growth")  # conta `open:growth` (passo 6 do Ato 1)
	# O resumo do avatar (popover) não fica aberto por cima da tela.
	var tree := Engine.get_main_loop() as SceneTree
	var catcher := tree.root.find_child("PopoverCatcher", true, false)
	if catcher != null:
		catcher.queue_free()
	var page := GrowthPage.new()
	page.selected = select
	page.lesson = LessonGuide.growth_lesson_due()
	FramePanel.open({"name": "GrowthScreen", "page": page})


static func missing(info: Dictionary) -> int:
	return info.requirements.filter(func(row: Dictionary) -> bool: return not row.done).size()


## Quanto da próxima fase está pronto: requisito cumprido vale 1; momentos parciais valem a fração deles.
static func fraction(info: Dictionary) -> float:
	var rows: Array = info.requirements
	if rows.is_empty():
		return 1.0
	var sum := 0.0
	for row: Dictionary in rows:
		if row.done: sum += 1.0
		elif row.type == "moments": sum += clampf(float(row.have) / maxf(1.0, float(row.need)), 0.0, 1.0)
	return sum / rows.size()


const PILLAR_SHORT := {"brave": "Carinho", "smart": "Brincar", "coat": "Banho"}
const PILLAR_ACTION_ICON := {"brave": "action_pet", "smart": "action_play", "coat": "action_bathe"}
const PILLAR_NEED := {"brave": "happiness", "smart": "happiness", "coat": "hygiene"}


## Um passo para crescer em forma de ação: ícone, quantidade, dica de uma linha e o que o botão faz.
## Consulta pura: nunca conta nem entrega nada.
static func step_view(req: Dictionary) -> Dictionary:
	var need := int(req.need)
	var have := need if req.done else mini(int(req.have), need)
	var view := {"id": str(req.id), "type": str(req.type), "title": str(req.label), "short": str(req.label),
		"pillar": str(req.get("pillar", "")), "item": str(req.get("item", "")),
		"have": have, "need": need, "done": bool(req.done), "unit": "", "hint": "", "hint_good": false,
		"action": "Ir", "callback": TaskHelp.open.bind("growth_req", str(req.id)), "give": "",
		"icon": TaskHelp.icon_for("growth_req", str(req.id))}
	match str(req.type):
		"moments":
			view.short = str(PILLAR_SHORT.get(view.pillar, req.label))
			view.title = str({"brave": "Carinho", "smart": "Brincadeiras", "coat": "Banho e escova"}.get(view.pillar, req.label))
			view.icon = UiKit.ui_icon(str(PILLAR_ACTION_ICON.get(view.pillar, "action_pet")))
		"feed":
			view.unit = "refeições"
			var food := GameState.favorite_food() if req.item == "favorite" else str(req.item)
			view.short = "Favorita" if req.item == "favorite" else ("Comer" if req.item == "any" else Database.item_name(food).get_slice(" ", 0))
			if req.item == "any": view.title = "Dar comida"
			elif req.item == "favorite" and not GameState.favorite_found(): view.title = "Comida favorita"
			else: view.title = Database.item_name(food)
		"deliver":
			view.short = Database.item_name(view.item).get_slice(" ", 0)
			view.unit = "entregue"
		"stat":
			if str(req.get("counter", "")) == "walk":
				view.short = "Passeios"
				view.title = "Passear"
				view.unit = "passeios"
				view.icon = UiKit.ui_icon("action_walk")
			else:
				_week_view(view, req)
		"dishes", "dish_types", "dish_stars", "invented_dish", "dish_key", "trick_level", "courage", "friends":
			_week_view(view, req)
		"owned":
			view.short = str(Database.progression.upgrades[str(req.upgrade)].name).get_slice(" ", 0)
		"collection":
			view.short = str(req.label).get_slice(" ", 0)
			view.icon = UiKit.ui_icon(str(Database.collections.get(str(req.collection), {}).get("icon", "action_sew")))
	if req.done: return view
	var help := TaskHelp.describe("growth_req", str(req.id))
	var go := TaskHelp._go.bind(help.target)
	match str(req.type):
		"moments":
			var pillar := str(view.pillar)
			view.action = str({"brave": "Fazer carinho", "smart": "Brincar", "coat": "Dar banho"}.get(pillar, "Ir"))
			view["action_short"] = str({"brave": "Carinho", "smart": "Brincar", "coat": "Banho"}.get(pillar, "Ir"))
			view.callback = TaskHelp._go.bind({"screen": "pet"})
			var asking := GameState.asking_need()
			if asking != "" and asking == PILLAR_NEED.get(pillar, "") and GameState.need_pillar(asking) == pillar:
				view.hint = "Ele está pedindo agora!"
				view.hint_good = true
			else:
				view.hint = "Quando pedir ou escovar" if pillar == "coat" else "Quando ele pedir"
		"feed":
			var food := GameState.favorite_food() if req.item == "favorite" else str(req.item)
			if help.has("food_guide"):
				var guide: Dictionary = help.food_guide
				var stock := GameState.inventory.count(food)
				view.callback = TaskHelp._go.bind(guide.target)
				if stock > 0:
					view.hint = "Você tem %d · dê na Tigela" % stock
					view.hint_good = true
					view.action = "Dar comida"
				elif str(guide.action).begins_with("Pegar"):
					view.hint = "Pronta para pegar"
					view.hint_good = true
					view.action = "Pegar"
				elif str(guide.status).begins_with("Para preparar, falta: "):
					view.hint = "Falta: " + str(guide.status).trim_prefix("Para preparar, falta: ").get_slice(".", 0)
					view.action = "Ver como"
					view.callback = TaskHelp.open.bind("growth_req", str(req.id))
				elif str(guide.status).begins_with("Falta conseguir"):
					view.hint = "Faltam ingredientes"
					view.action = "Ver o que falta"
					view["action_short"] = "Ver"
					view.callback = TaskHelp.open.bind("growth_req", str(req.id))
				elif str(guide.status).begins_with("A fila"):
					view.hint = "Fila cheia"
					view.action = "Ver fila"
				else:
					view.hint = "Prepare em " + str(guide.place)
					view.action = "Preparar"
			elif req.item == "favorite" and not GameState.favorite_found():
				view.hint = "Prove comidas novas"
				view.action = "Ver como"
			else:
				view.hint = "Qualquer comida conta" if req.item == "any" else "Dê na Tigela"
				view.action = "Dar comida"
				view.callback = go
		"deliver":
			if GameState.deliver_growth_error(view.item) == "":
				view.hint = "Você já tem!"
				view.hint_good = true
				view.action = "Dar"
				view.give = view.item
				view.callback = _deliver.bind(view.item)
			else:
				view.hint = _source_hint(view.item)
				if view.hint.begins_with("Faça"): view.action = "Fazer"
				view.callback = go
		"stat":
			if str(req.get("counter", "")) == "walk":
				view.hint = "Pelo portão da Praça"
				view.action = "Passear"
			else:
				_week_hint(view, req)
			view.callback = go
			if str(req.get("counter", "")) == "well_fed_day" and GameState.food_clock_on():
				view.callback = MealUi.open_today  # "Ver Hoje" abre mesmo a folha Hoje
		"dishes", "dish_types", "dish_stars", "invented_dish", "dish_key", "trick_level", "courage", "friends":
			_week_hint(view, req)
			view.callback = go
		"owned":
			view.hint = "Compre para ele"
			view.callback = go
		"collection":
			view.hint = "Faça na Costura da Praça"
			view.action = "Fazer"
			view.callback = go
		_:
			view.callback = go
	return view


## Desenho grande de cada pedido (os mesmos das Missões).
static func step_art(req: Dictionary) -> Texture2D:
	# Os itens que ainda são de pixel ganham aqui o desenho no traço da tela.
	var drawn := str({"soft_brush": "growth/thing_brush", "courage_medal": "courage/courage_medal_5",
		"topknot_bow": "growth/thing_bow"}.get(str(req.get("item", req.get("collection", ""))), ""))
	if drawn != "": return load(QuestArt.DIR + drawn + ".png")
	var file := ""
	match str(req.get("type", "")):
		"dishes": file = "home/food_vegetable_soup"
		"dish_types": file = "missions/plate"
		"dish_stars": file = "missions/star"
		"invented_dish": file = "missions/invent"
		"dish_key": file = str({"egg": "missions/egg", "fish": "missions/fish", "fruit": "missions/apple", "milk": "missions/milk"}.get(str(req.group), "missions/plate"))
		"trick_level": return DogArt.trick_icon(str(req.trick))
		"courage": file = "courage/courage_medal_3"
		"friends": file = "leash/friend_pipoca_sit"
		"moments": file = str({"brave": "missions/heart", "smart": "missions/ball", "coat": "missions/bath"}.get(str(req.pillar), "missions/heart"))
		"owned": file = "missions/bed" if str(req.upgrade) == "dog_bed" else ""
		"deliver": return QuestArt.item(str(req.item))
		"collection": return QuestArt.item(str(req.collection))
		"feed":
			var food := GameState.favorite_food() if req.item == "favorite" and GameState.favorite_found() else str(req.item)
			if food in ["any", "favorite"]: file = "home/taste_favorite" if food == "favorite" else "home/bowl_full"
			else: return QuestArt.item(food)
		"stat":
			var counter := str(req.get("counter", ""))
			if counter.begins_with("together:"): return QuestArt.item(counter.trim_prefix("together:"))
			file = str({"well_fed_day": "day/paw_gold", "feed": "home/bowl_full", "bathe": "missions/bath", "play": "missions/ball",
				"path_stars": "missions/star", "play_stars": "missions/star", "play_run": "missions/frisbee", "trick_learned": "missions/trophy", "walk": "missions/leash",
				"leash_walk": "missions/leash", "routes": "missions/sign"}.get(counter, ""))
		_: # os do pelo de seda não têm tipo
			file = str({"coat": "missions/bath", "brush_days": "growth/thing_brush", "shampoo": "missions/shampoo"}.get(str(req.get("id", "")), ""))
	var path := QuestArt.DIR + file + ".png"
	return load(path) as Texture2D if file != "" and ResourceLoader.exists(path) else step_view(req).icon


## O que fazer, numa frase curta (`how` do growth.json); quando o jogo sabe algo melhor (já tem o item, falta um
## ingrediente, ele está pedindo), vale a dica do momento.
static func how(req: Dictionary, step: Dictionary) -> String:
	var hint := str(step.get("hint", ""))
	if hint != "" and (bool(step.get("hint_good", false)) or str(req.get("type", "")) in ["deliver", "feed"]):
		return hint
	var text := str(req.get("how", ""))
	if text == "":
		return hint if hint != "" else explain_text(req)
	match str(req.get("type", "")):
		"dish_types": return text + " " + missing_types(req)
		"trick_level": return trick_line(str(req.trick))
	return text.replace("{need}", str(int(req.get("need", 1))))


## "Falta um mingau." / "Faltam sopinha e mingau."
static func missing_types(req: Dictionary) -> String:
	var missing: Array = req.get("missing", [])
	if missing.is_empty(): return ""
	var names := missing.map(func(type: String) -> String: return str(DishRules.type_def(type).get("name", type)).to_lower())
	if names.size() == 1:
		return "Falta %s %s." % ["uma" if str(names[0]).ends_with("a") else "um", names[0]]
	return "Faltam %s e %s." % [", ".join(PackedStringArray(names.slice(0, -1))), names[-1]]


## Em que nível o truque está e o que falta para subir, na conta que a aula mostra (as estrelas dela).
static func trick_line(id: String) -> String:
	var at := GameState.trick_progress(id)
	if at.top: return "Nível %d, o mais alto!" % int(at.level)
	var stars := "Falta 1 estrela" if int(at.left) == 1 else "Faltam %d estrelas" % int(at.left)
	return ("Está no nível %d. " % int(at.level) if int(at.level) > 0 else "") + "%s da aula para o nível %d." % [stars, int(at.level) + 1]


## Ícone do requisito da semana do filhote (patinha, prato, brincadeira...). Patinha e pratos são provisórios (E16).
static func week_icon(req: Dictionary) -> Texture2D:
	match str(req.type):
		"dishes", "dish_types": return Database.item_icon("puppy_mash")
		"dish_stars": return Database.item_icon("apple_biscuit")
		"invented_dish": return Database.item_icon("carrot_snack")
		"dish_key":
			var group: Dictionary = Database.growth.get("key_groups", {}).get(str(req.get("group", "")), {})
			var item := DishRules.main_item(str(group.get("ingredient", "")))
			if item == "": item = "apple" if str(group.get("category", "")) == "fruta" else ""
			return Database.item_icon(item) if item != "" else UiKit.ui_icon("need_hunger")
		"trick_level": return UiKit.ui_icon(str(Database.progression.tricks.get(str(req.trick), {}).get("icon", "trick_paw")))
		"courage": return UiKit.ui_icon("find_paw")
		"friends": return UiKit.ui_icon("heart")
		"stat":
			match str(req.get("counter", "")):
				"leash_walk": return UiKit.ui_icon("action_walk")
				"routes": return UiKit.ui_icon("tab_map")
				"play", "play_run", "path_stars", "play_stars": return UiKit.ui_icon("action_play")
				"feed": return UiKit.ui_icon("need_hunger")
				"bathe": return UiKit.ui_icon("action_sponge")
				"trick_learned": return UiKit.ui_icon("trick_paw")
			if str(req.get("counter", "")).begins_with("together:"):
				return Database.item_icon(str(req.counter).trim_prefix("together:"))
	return UiKit.ui_icon("tab_pet")


## Nome curto, unidade e ícone dos requisitos novos da primeira semana.
static func _week_view(view: Dictionary, req: Dictionary) -> void:
	view.icon = week_icon(req)
	match str(req.type):
		"dishes":
			view.short = "Pratos"
			view.unit = "pratos"
		"dish_types":
			view.short = "Tipos"
			view.unit = "tipos"
		"dish_stars":
			view.short = "2 estrelas"
		"invented_dish":
			view.short = "Inventar"
		"dish_key":
			view.short = str(Database.growth.get("key_groups", {}).get(str(req.group), {}).get("name", "Prato")).capitalize()
		"trick_level":
			view.short = "Senta"
		"courage":
			view.short = "Coragem"
			view.unit = "pontos"
		"friends":
			view.short = "Amigos"
			view.unit = "amigos"
		"stat":
			match str(req.get("counter", "")):
				"leash_walk":
					view.short = "Junto"
					view.unit = "passeios"
				"routes":
					view.short = "Caminhos"
					view.unit = "caminhos"
				"well_fed_day":
					view.short = "Patinhas"
					view.unit = "patinhas"
					view.title = "Patinhas"
				"play":
					view.short = "Brincar"
					view.unit = "brincadeiras"
				"feed":
					view.short = "Comer"
					view.unit = "refeições"
				"bathe": view.short = "Banho"
				"path_stars", "play_stars":
					view.short = "Estrelas"
					view.unit = "estrelas"
				"play_run": view.short = "Corrida"
				"trick_learned": view.short = "Truques"
				_ when str(req.get("counter", "")).begins_with("together:"):
					view.short = Database.item_name(str(req.counter).trim_prefix("together:")).get_slice(" ", 0)


## Dica de uma linha e ação do botão Ir dos requisitos novos.
static func _week_hint(view: Dictionary, req: Dictionary) -> void:
	match str(req.type):
		"dishes":
			view.action = "Cozinhar"
			view.hint = "Cada prato novo conta"
		"dish_types":
			view.action = "Cozinhar"
			view.hint = missing_types(req)
		"dish_stars":
			view.action = "Cozinhar junto"
			view["action_short"] = "Cozinhar"
			view.hint = "Cozinhe junto no fogão"
		"invented_dish":
			view.action = "Inventar"
			view.hint = "Aba Inventar do fogão"
		"dish_key":
			view.action = "Ir"
			view.hint = "Refeição com " + str(Database.growth.get("key_groups", {}).get(str(req.group), {}).get("name", "o ingrediente"))
		"trick_level":
			view.action = "Treinar"
			view.hint = trick_line(str(req.trick))
		"courage":
			view.action = "Passear"
			view.hint = "Passeie junto, uma vez por período"
		"friends":
			view.action = "Ir à Praça"
			view.hint = "Um petisco dá o coração"
		"stat":
			match str(req.get("counter", "")):
				"leash_walk":
					view.action = "Passear junto"
					view["action_short"] = "Passear"
					view.hint = "Painel Passeios, na Praça"
				"routes":
					view.action = "Passear"
					view.hint = "Cada caminho novo conta"
				"well_fed_day":
					view.action = "Ver"
					view.hint = "De dia e de noite" if GameState.star_paw_error() != "" else "Dá para trocar %d estrelas" % GameState.star_paw_price()
				"play":
					view.action = "Brincar"
					view.hint = "Cuidar → Brincar"
				_ when str(req.get("counter", "")).begins_with("together:"):
					view.action = "Cozinhar junto"
					view["action_short"] = "Cozinhar"
					view.hint = "No fogão, com a vovó"
				"feed":
					view.action = "Dar comida"
					view.hint = "Cuidar → Comida"
				"bathe":
					view.action = "Dar banho"
					view.hint = "Cuidar → Banho"
				"path_stars", "play_stars":
					view.action = "Jogar"
					view.hint = "No quintal ou na lagoa"
				"play_run":
					view.action = "Brincar"
					view.hint = "Corrida no quintal" if GameState.yard_open("run") else "Abre no primeiro portão"
				"trick_learned":
					view.action = "Treinar"
					view.hint = "Aula do Tiro"


## Onde nasce a lembrança, numa linha: quem dá, qual estação faz ou onde se acha.
static func _source_hint(item: String) -> String:
	if item == "chew_ring" and GameState.farm_week_active():
		return "Presente do Feirante no nível 4."
	var giver := TaskHelp.reward_source_text(item)
	if giver != "": return giver.split(" · ")[0]
	var source := TaskHelp.best_source(item)
	match str(source.get("kind", "")):
		"recipe": return "Faça na " + str(Database.stations[str(Database.recipes[str(source.id)].station)].name)
		"crop": return "Colha na Horta"
		"route": return "Busque em " + str(Database.progression.activities[str(source.id)].name)
	return "Veja onde conseguir"


## O pedido que vale fazer primeiro: lembrança já na mão, cuidado que ele está pedindo, a comida
## (começo concreto) e, por fim, o primeiro que falta.
static func recommended(info: Dictionary) -> Dictionary:
	var pending: Array = info.requirements.filter(func(row: Dictionary) -> bool: return not row.done and row.type != "given")
	if pending.is_empty(): return {}
	for req: Dictionary in pending:
		if req.type == "deliver" and GameState.deliver_growth_error(str(req.item)) == "": return req
	for req: Dictionary in pending:
		if req.type == "moments" and bool(step_view(req).hint_good): return req
	if MealUi.asking_period() != "":  # hora de comer: a patinha de hoje está esperando
		for req: Dictionary in pending:
			if str(req.get("counter", "")) == "well_fed_day": return req
	for req: Dictionary in pending:
		if req.type == "feed": return req
	for req: Dictionary in pending:
		if req.type != "deliver": return req  # presente que ainda não está na mão fica por último
	return pending[0]


## Texto que explica o requisito: `explain` do growth.json (com {need} e {types}) ou, na falta, um genérico do tipo.
static func explain_text(req: Dictionary) -> String:
	var text := str(req.get("explain", ""))
	if text == "":
		match str(req.type):
			"moments": text = "Cuidar do Tiro rende momentos. Junte {need}."
			"feed": text = "Dê {need} refeições ao Tiro: Cuidar, Comida."
			"deliver": text = "Consiga este item e dê ao Tiro."
			"owned": text = "Compre isto para o Tiro."
			"collection": text = "Faça esta peça para o Tiro."
			"stat": text = "Faça isto {need} vez(es) com o Tiro."
			_: text = "Cumpra este passo com o Tiro."
	return text.replace("{need}", str(int(req.get("need", req.get("qty", 1)))))


static func history() -> void:
	var book := SheetBuilder.LiveBox.new(_build_history)
	book.name = "GrowthHistory"
	book.set_meta("sheet_wood", true)
	book.set_meta("sheet_size", "tall")
	book.set_meta("sheet_back", func() -> void: open())
	Events.sheet_requested.emit("Caderneta", book)


## Linha de texto pequena e calma da caderneta.
static func _note(text: String) -> Label:
	var result := StepCardUi.wood(text, 14, Color(Palette.WOOD_INK, 0.8))
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return result


static func _build_history(box: VBoxContainer) -> void:
	var info := GameState.growth_info()
	var silk := GameState.silk_info()
	box.add_theme_constant_override("separation", 8)
	var personality := PillarUi.personality_title()
	box.add_child(personality)
	for phase: Dictionary in info.phases:
		var card := StepCardUi.inner_card(box, "GrowthCard_" + str(phase.id), Vector4i(14, 10, 14, 12))
		card.add_theme_constant_override("separation", 4)
		var row := UiKit.hbox(8)
		var ceremony_photo := "h_growth_" + str(phase.id)
		if phase.visited and GameState.album.has_photo(ceremony_photo):
			# Foto oficial da cerimônia (álbum): o corpo e o pelo do dia em que ele cresceu.
			var polaroid := PhotoCard.make(ceremony_photo, 72.0)
			polaroid.name = "CeremonyPhoto_" + str(phase.id)
			row.add_child(polaroid)
		elif phase.visited:
			var photo := UiKit.icon(load(DogArt.head(str(phase.id))), 48)
			if not DogLook.is_illustrated(photo.texture):
				photo.material = DogLook.material()
				(photo.material as ShaderMaterial).set_shader_parameter("coat", float(phase.coat))
			row.add_child(photo)
		else:
			row.add_child(silhouette(phase, 0, false, "Future_" + str(phase.id), 64))
		var phase_name := StepCardUi.wood(str(phase.name), 20)
		phase_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(phase_name)
		card.add_child(row)
		if phase.visited:
			card.add_child(_note(str(phase.age) + " · " + str(phase.weight)))
			card.add_child(_note(_date(float(phase.at))))
			if phase.id == info.phase:
				var values: PackedStringArray = []
				for id: String in info.pillars: values.append("%s %d" % [info.pillars[id].title, info.pillars[id].total])
				card.add_child(_note(" · ".join(values)))
			card.add_child(_note(str(phase.facts[0])))
		else:
			card.add_child(_note(str(phase.teaser)))
			card.add_child(StepCardUi.lock_note("Cap. %d" % int(phase.get("chapter", 0))))
	for n in silk.level:
		var def: Dictionary = Database.growth.silk.levels[n]
		var card := StepCardUi.inner_card(box, "SilkCard_%d" % (n + 1), Vector4i(14, 10, 14, 12))
		card.add_theme_constant_override("separation", 4)
		card.add_child(StepCardUi.wood(str(def.name), 20))
		card.add_child(_note("Brilho %d de %d" % [n + 1, silk.max]))


static func silk_step(req: Dictionary) -> Dictionary:
	var id := str(req.id)
	var icon := str({"coat": "pillar_coat", "brush_days": "action_brush", "shampoo": "item_herb_shampoo"}[id])
	var hint := str({"coat": "Banho e escova quando ele pedir.", "brush_days": "Escove o pelo dele em dias diferentes.", "shampoo": "Dê banho com o xampu de ervas."}[id])
	return {"id": id, "type": "silk", "hint": hint, "hint_good": false, "give": "", "action": "Cuidar", "callback": TaskHelp._go.bind({"screen": "pet"}), "short": str({"coat": "Pelagem", "brush_days": "Escovar", "shampoo": "Xampu"}[id]),
		"title": str({"coat": "Banho e escova", "brush_days": "Escovar o pelo", "shampoo": "Xampu de ervas"}[id]), "have": mini(int(req.have), int(req.need)), "need": int(req.need), "done": bool(req.done), "icon": UiKit.ui_icon(icon)}


static func _center(text: String, variation: StringName = &"") -> Label:
	var result := UiKit.label(text, variation)
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return result


static func _date(at: float) -> String:
	if at <= 0: return "Primeira chegada"
	var date := Time.get_date_dict_from_unix_time(int(at) + int(Time.get_time_zone_from_system().bias) * 60)
	return "Desde %02d/%02d/%d" % [date.day, date.month, date.year]


static func _deliver(item: String) -> void:
	give(item)


## Caminho ÚNICO de entrega de um presente do crescimento (painel, Mochila, botão "Dar" da tela do Tiro e cartão).
## `from` (opcional) = de onde o ícone sai; sem ele, usa o controle focado ou o Tiro.
static func give(item: String, from: Vector2 = Vector2.ZERO) -> void:
	# Origem e destino do ícone são lidos antes: o painel se refaz quando o item é entregue.
	var root := Engine.get_main_loop().root as Window
	var focus := root.gui_get_focus_owner() if root != null else null
	if from == Vector2.ZERO and focus != null: from = focus.get_global_rect().get_center()
	var step := GameState.progress.displayed_main_quest()
	var error := GameState.deliver_growth(item)
	if error != "":
		Events.toast_requested.emit(error)
		return
	Haptics.tap()
	_fly_to_tiro(root, Database.item_icon(item), from)
	if root != null:
		var pet := root.find_child("PetScreen", true, false)
		if pet != null and pet.has_method("gift_reaction"): pet.call("gift_reaction")
	Events.keepsake_given.emit(item, GameState.progress.displayed_main_quest() != step)


## O ícone entregue voa até o Tiro do painel ou da tela do Tiro (some na hora com "Menos animação" ou sem Tiro à vista).
static func _fly_to_tiro(root: Window, icon: Texture2D, from: Vector2) -> void:
	if root == null or Motion.reduced or icon == null: return
	var dog := root.find_child("CurrentDog", true, false) as Control
	if dog == null or not dog.is_inside_tree() or not dog.is_visible_in_tree():
		var pet := root.find_child("PetScreen", true, false) as Control
		if pet == null or not pet.is_visible_in_tree(): return
		var target: Rect2 = pet.call("head_rect")
		if from == Vector2.ZERO: from = target.get_center() + Vector2(0, 140)
		_fly_token(root, icon, from, target.get_center())
		return
	if from == Vector2.ZERO: from = dog.get_global_rect().get_center() + Vector2(0, 160)
	_fly_token(root, icon, from, dog.get_global_rect().get_center())


static func _fly_token(root: Window, icon: Texture2D, from: Vector2, to: Vector2) -> void:
	var token := DragGhost.make_token(icon)
	token.name = "FlyingKeepsake"
	token.z_index = 200
	root.add_child(token)
	var half := token.size / 2.0
	token.global_position = from - half
	var tween := token.create_tween()
	tween.tween_property(token, "global_position", to - half, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(token.queue_free)


## Enquadra os pixels opacos sem alterar UVs/partes do shader ou a arte.
static func _fit_static(image: TextureRect, px: int) -> void:
	var bounds := Rect2(image.texture.get_image().get_used_rect())
	if not bounds.has_area(): return
	var area := Vector2(px, px)
	var factor := minf((px - 8.0) / bounds.size.x, (px - 8.0) / bounds.size.y)
	image.custom_minimum_size = Vector2.ZERO
	image.size = image.texture.get_size() * factor
	image.position = (area - bounds.size * factor) * 0.5 - bounds.position * factor


static func silhouette(phase: Dictionary, completed: int, ready: bool, node_name: String, px: int, filled_hero: bool = false) -> Control:
	var holder := Control.new()
	holder.name = node_name
	holder.custom_minimum_size = Vector2(px, px if filled_hero else px + 20)
	holder.clip_contents = filled_hero
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var own := DogArt.stage(str(phase.id)).has("clips")   # ilustrado da fase: sombra inteira, sem acender partes
	var image := UiKit.icon(load(DogArt.front(str(phase.id))) if own else DogLook.pose_texture(str(phase.body)), px)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var material := ShaderMaterial.new()
	material.shader = load("res://assets/shaders/silhouette.gdshader")
	material.set_shader_parameter("tint", Palette.INK)
	material.set_shader_parameter("outline", Palette.INK)
	material.set_shader_parameter("stage", completed)
	material.set_shader_parameter("ready", ready)
	material.set_shader_parameter("reduced", Motion.reduced)
	var regions: Array[Vector4] = []
	for part: String in ([] if own else ["ears", "tail", "legs"]):
		for rect: Array in phase.art.parts.get(part, []):
			var scale := Vector2(3, 3) if str(phase.body) == "puppy" else Vector2.ONE
			regions.append(Vector4(rect[0]*scale.x, rect[1]*scale.y, rect[2]*scale.x, rect[3]*scale.y))
	material.set_shader_parameter("ear_count", 0 if own else phase.art.parts.get("ears", []).size())
	material.set_shader_parameter("part_count", regions.size())
	regions.resize(8)
	material.set_shader_parameter("parts", regions)
	image.material = material
	holder.add_child(image)
	if filled_hero:
		image.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_fit_static(image, px)
	else:
		var question := _center("?", &"TitleLabel")
		question.mouse_filter = Control.MOUSE_FILTER_IGNORE
		question.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		question.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		question.add_theme_color_override("font_color", Palette.INK if completed == 0 else (Palette.HONEY if phase.id == "adult" else Palette.INK))
		holder.add_child(question)
	return holder
