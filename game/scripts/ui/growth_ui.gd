class_name GrowthUi
extends RefCounted
## Consulta do crescimento. Toda ação continua no GameState; o painel atualiza sem fechar.
## Visual: folha de madeira ilustrada (Sheet em modo `sheet_wood`), peças de `StepCardUi`/`CodexUi`/`WelcomeSheet`.

const PLATE := 68.0
const NAME_W := 76.0  # coluna do nome da fase sob o retrato (cabe "Recém-chegado" em duas linhas)  # pratinho do retrato (agora → depois)
const TILE_H := 72.0  # quadradinho de um passo


## `select` = id do passo que já abre escolhido (a aula da comida abre na linha das patinhas: "days").
static func open(select: String = "") -> void:
	GameState.note_screen_opened("growth")  # conta `open:growth` (passo 6 do Ato 1)
	# O resumo do avatar (popover) não fica aberto por cima da folha.
	var tree := Engine.get_main_loop() as SceneTree
	var catcher := tree.root.find_child("PopoverCatcher", true, false)
	if catcher != null:
		catcher.queue_free()
	var box := panel()
	if select != "":
		box.set_meta("selected", select)
		box.set_meta("auto_open", select)
	var actions := _header_actions()  # (i) à esquerda da placa, caderneta à direita
	FramePanel.open({"name": "GrowthScreen", "title": "Crescimento", "content": box, "left": [actions[0]], "right": [actions[1]]})


## Entrega o passo pendente (sem o cartão "Passo concluído", que só repetiria o crescimento) e cresce.
static func _claim_and_grow(pending: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	# O prêmio voa como nos outros caminhos de pegar (`claim_quest_fx` já avisa se não deu).
	var error := ProgressionUi.claim_quest_fx(pending, tree.root.get_mouse_position())
	if error != "":
		return
	var main := tree.root.get_node_or_null("Main")
	if main != null and main.has_method("drop_quest_reward"):
		main.call("drop_quest_reward", pending)
	error = GameState.grow_error()
	if error == "":
		error = GameState.grow()
	if error != "":
		Events.toast_requested.emit(error)


static func panel() -> Control:
	var box := SheetBuilder.LiveBox.new(_build)
	box.name = "GrowthPanel"
	box.set_meta("tick_refresh", false)
	box.add_theme_constant_override("separation", 4)
	box.set_meta("sheet_wood", true)
	box.set_meta("sheet_fit_content", true)
	box.set_meta("sheet_actions", _header_actions)
	return box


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


## Resumo do avatar: só o que falta, com a ação de cada passo (toque leva a fazer).
static func compact_steps(info: Dictionary) -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	for req: Dictionary in info.requirements:
		if req.done or req.type == "given": continue
		var step := step_view(req)
		step["title"] = step.short
		steps.append(step)
	return steps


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
			view.short = "Refeições"
			view.unit = "refeições"
			var food := GameState.favorite_food() if req.item == "favorite" else str(req.item)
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
		"dishes", "dish_stars", "invented_dish", "dish_key", "trick_level", "courage", "friends":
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
		"dishes", "dish_stars", "invented_dish", "dish_key", "trick_level", "courage", "friends":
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


## Ícone do requisito da semana do filhote (patinha, prato, brincadeira...). Patinha e pratos são provisórios (E16).
static func week_icon(req: Dictionary) -> Texture2D:
	match str(req.type):
		"dishes": return Database.item_icon("puppy_mash")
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
				"play", "play_catch", "play_run": return UiKit.ui_icon("action_play")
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
				"play_catch": view.short = "Petiscos"
				"play_run": view.short = "Corrida"
				"trick_learned": view.short = "Truques"
				_ when str(req.get("counter", "")).begins_with("together:"):
					view.short = Database.item_name(str(req.counter).trim_prefix("together:")).get_slice(" ", 0)


## Dica de uma linha e ação do botão Ir dos requisitos novos.
static func _week_hint(view: Dictionary, req: Dictionary) -> void:
	match str(req.type):
		"dishes":
			view.action = "Cozinhar"
			view.hint = "Pratos de tipos diferentes" if req.has("types_need") and int(req.types_have) < int(req.types_need) and int(req.get("dishes_have", 0)) >= int(req.need) else "Cada prato novo conta"
			if req.has("types_need"): view.hint = "Tipos %d/%d · " % [int(req.types_have), int(req.types_need)] + str(view.hint)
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
			view.hint = "Aula do Tiro"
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
					view.action = "Ver Hoje"
					view.hint = "De dia e de noite"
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
				"play_catch":
					view.action = "Brincar"
					view.hint = "Chuva de petiscos no quintal"
				"play_run":
					view.action = "Brincar"
					view.hint = "Corrida no quintal" if GameState.yard_open("run") else "Abre com o primeiro leite"
				"trick_learned":
					view.action = "Treinar"
					view.hint = "Aula do Tiro"


## Onde nasce a lembrança, numa linha: quem dá, qual estação faz ou onde se acha.
static func _source_hint(item: String) -> String:
	if item == "chew_ring" and GameState.farm_week_active():
		return "Na banca" if GameState.shop_item_locked("week_teether") != "" else "Compre na banca"
	var giver := TaskHelp.reward_source_text(item)
	if giver != "": return giver.split(" · ")[0]
	var source := TaskHelp.best_source(item)
	match str(source.get("kind", "")):
		"recipe": return "Faça na " + str(Database.stations[str(Database.recipes[str(source.id)].station)].name)
		"crop": return "Colha na Horta"
		"route": return "Busque em " + str(Database.progression.activities[str(source.id)].name)
	return "Veja onde conseguir"


## O passo que vale fazer primeiro: lembrança já na mão, cuidado que ele está pedindo, a comida
## (começo concreto) e, por fim, o primeiro que falta.
static func recommended(info: Dictionary) -> Dictionary:
	var pending: Array = info.requirements.filter(func(row: Dictionary) -> bool: return not row.done and row.type != "given")
	if pending.is_empty(): return {}
	for req: Dictionary in pending:
		if req.type == "deliver" and GameState.deliver_growth_error(str(req.item)) == "": return req
	for req: Dictionary in pending:
		if req.type == "moments" and bool(step_view(req).hint_good): return req
	for req: Dictionary in pending:
		if req.type == "feed": return req
	return pending[0]


## Barra em segmentos: um por passo, verde quando feito.
static func progress_strip(done: int, total: int, height: int = 10) -> HBoxContainer:
	var strip := UiKit.hbox(4)
	strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in maxi(1, total):
		var piece := Panel.new()
		piece.name = "Segment_%d" % i
		piece.custom_minimum_size = Vector2(0, height)
		piece.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := UiKit.surface(Palette.GO if i < done else Palette.SUNKEN, height / 2)
		piece.add_theme_stylebox_override("panel", style)
		piece.set_meta("filled", i < done)
		strip.add_child(piece)
	return strip


## Anel com o ícone do passo: enche conforme a quantidade.
static func step_ring(step: Dictionary, px: int) -> RingProgress:
	var ring := RingProgress.new()
	ring.custom_minimum_size = Vector2(px, px)
	ring.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ring.color = Palette.HONEY
	ring.thickness = 4.0
	# Ícone 40 independente do cálculo geométrico do RingProgress genérico.
	var half := mini(40, px) / 2
	var image := UiKit.icon(step.icon, half * 2)
	image.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	image.offset_left = -half
	image.offset_top = -half
	image.offset_right = half
	image.offset_bottom = half
	ring.add_child(image)
	ring.progress = float(step.have) / maxf(1.0, float(step.need))
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return ring


## Grupos de passos: o tipo do requisito (e, nos "stat", o contador) decide a gaveta. O que não casa vai para "Outros".
const GROUPS := [
	{"id": "food", "name": "Comida", "icon": "need_hunger"},
	{"id": "care", "name": "Cuidados", "icon": "heart"},
	{"id": "play", "name": "Brincar", "icon": "action_play"},
	{"id": "walks", "name": "Passeios", "icon": "action_walk"},
	{"id": "tricks", "name": "Truques", "icon": "trick_paw"},
	{"id": "gifts", "name": "Presentes", "icon": "item_bed_gift"},
	{"id": "other", "name": "Outros", "icon": "rare_star"}]
const ROW_H := 46.0
const GROUP_OPEN_MAX := 3  # com mais pendências que isto, só a gaveta do passo recomendado abre sozinha


static func group_of(req: Dictionary) -> String:
	var counter := str(req.get("counter", ""))
	match str(req.type):
		"feed", "dishes", "dish_stars", "invented_dish", "dish_key":
			return "food"
		"moments":
			return "care"
		"courage", "friends":
			return "walks"
		"trick_level":
			return "tricks"
		"deliver", "owned", "collection":
			return "gifts"
		"stat":
			if counter in ["well_fed_day", "feed"] or counter.begins_with("together:"): return "food"
			if counter in ["leash_walk", "walk", "routes"]: return "walks"
			if counter == "bathe": return "care"
			if counter == "trick_learned": return "tricks"
			if counter in ["play", "play_catch", "play_run"]: return "play"
	return "other"


## Passos agrupados na ordem de `GROUPS`; dentro de cada grupo, os pendentes primeiro (a ordem do JSON se mantém em cada metade).
static func grouped(steps: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for group: Dictionary in GROUPS:
		var pending: Array = []
		var done: Array = []
		for req: Dictionary in steps:
			if group_of(req) != str(group.id): continue
			(done if req.done else pending).append(req)
		if pending.is_empty() and done.is_empty(): continue
		result.append({"id": group.id, "name": group.name, "icon": group.icon, "pending": pending, "done": done,
			"total": pending.size() + done.size()})
	return result


## A frase do herói muda com o estado: quanto falta, "falta só um" ou pronto.
static func phrase(info: Dictionary, missing_steps: int, story_wait: String) -> String:
	if info.ready:
		return "Pronto para crescer!" if story_wait == "" else "Tudo pronto! Falta só a história."
	if missing_steps == 1:
		return "Falta só 1 passo!"
	var next_name := str(info.next.name)
	if next_name.length() > 12:  # nome comprido (Azul e Dourado) cabe melhor sob a silhueta; a frase fica curta
		return "Faltam %d passos" % missing_steps
	return "Faltam %d passos para %s" % [missing_steps, next_name]


static func _build(box: VBoxContainer) -> void:
	var info := GameState.growth_info()
	var silk := GameState.silk_info()
	box.set_meta("phase", info.phase)
	box.add_theme_constant_override("separation", 8)
	var first := not box.has_meta("intro_done")
	var entering: Array = []
	var visible_steps: Array = info.requirements.filter(func(req: Dictionary) -> bool: return req.type != "given")
	var complete: int = visible_steps.filter(func(req: Dictionary) -> bool: return req.done).size()
	var story_wait := GameState.week_growth_error(str(info.next.id)) if not info.next.is_empty() else ""
	var hero := _hero(info, complete, visible_steps.size(), story_wait)
	box.add_child(hero)
	entering.append(hero)
	if not info.next.is_empty():
		if info.ready and story_wait == "":
			var grow := StepCardUi.go_button("Crescer!", func() -> void:
				var error := GameState.grow()
				if error != "": Events.toast_requested.emit(error))
			grow.name = "GrowButton"
			grow.set_meta("wood_primary", true)
			grow.custom_minimum_size.y = 52.0
			box.add_child(grow)
			entering.append(grow)
		elif info.ready and story_wait != "":
			var pending := GameState.progress.current_main_quest()
			if pending != "" and GameState.quest_error(pending) == "":
				# O passo da história anterior está pronto e só falta pegar: o mesmo toque entrega o passo e cresce.
				var claim := StepCardUi.go_button("Crescer!", func() -> void: _claim_and_grow(pending))
				claim.name = "ClaimStep"
				claim.set_meta("wood_primary", true)
				claim.custom_minimum_size.y = 52.0
				box.add_child(claim)
				entering.append(claim)
			else:
				box.add_child(StepCardUi.lock_note(story_wait))
		else:
			var rec := recommended(info)
			if not rec.is_empty():
				var next_card := _next_card(step_view(rec), rec)
				box.add_child(next_card)
				entering.append(next_card)
		var steps := _steps(box, info, visible_steps)
		entering.append_array(steps)
	elif silk.adult and not silk.next.is_empty():
		_silk_requirements(box, silk)
		if silk.ready:
			var shine := StepCardUi.go_button("Mais brilho!", func() -> void:
				var error := GameState.brighten()
				if error != "": Events.toast_requested.emit(error))
			shine.name = "SilkButton"
			shine.set_meta("wood_primary", true)
			box.add_child(shine)
		else:
			var lacking: Dictionary = silk.requirements.filter(func(row: Dictionary) -> bool: return not row.done)[0]
			var wait := StepCardUi.lock_note("Falta: " + str(lacking.label), Callable(), _silk_step(lacking).icon)
			wait.name = "SilkLock"
			box.add_child(wait)
	else:
		var done := StepCardUi.wood("Ele cresceu com você. Continue cuidando do Tiro!", 18)
		done.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		done.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(done)
	if first:
		box.set_meta("intro_done", true)
		Motion.stagger_in(entering, 0.06)
		var meter := box.find_child("GrowthProgress", true, false) as Control
		if meter != null:
			_animate_bar.call_deferred(meter)


## A barra do herói enche de zero até o valor quando o painel abre (só na primeira montagem; Menos animação pula).
static func _animate_bar(target_meter: Variant) -> void:
	# Chamada adiada: o painel pode ter sido refeito/liberado antes (um objeto liberado não converte para `Control`).
	if Motion.reduced or not is_instance_valid(target_meter):
		return
	var meter := target_meter as Control
	if meter == null or not meter.is_inside_tree():
		return
	var fill := meter.find_child("Fill", true, false) as Control
	if fill == null or not fill.visible:
		return
	var target := fill.size.x
	var floor_w := StepCardUi.FILL_H
	if target <= floor_w:
		return
	fill.size.x = floor_w
	meter.create_tween().tween_property(fill, "size:x", target, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

## A folha recebe os controles de consulta no título (botões redondos de madeira); o herói fica só com as fases.
static func _header_actions() -> Array[Control]:
	var details := NpcFace.wood_button("info", func() -> void:
		var care := PillarUi.panel()
		Events.sheet_requested.emit("Cuidados do Tiro", care))
	details.name = "GrowthDetails"
	var book := NpcFace.wood_button("list", history)
	book.name = "GrowthHistoryButton"
	for button: Button in [details, book]:
		button.custom_minimum_size = Vector2(44, 44)
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return [details, book]


## Coloca `inner` (centralizado, no tamanho mínimo dele) dentro de um pratinho de madeira.
static func _plated(inner: Control, plate_name: String) -> Control:
	var plate: Control = WelcomeSheet._plate(PLATE, null, plate_name)
	plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	plate.add_child(inner)
	inner.set_anchors_preset(Control.PRESET_CENTER)
	var half := inner.custom_minimum_size / 2.0
	inner.offset_left = -half.x
	inner.offset_right = half.x
	inner.offset_top = -half.y
	inner.offset_bottom = half.y
	return plate


## Agora → depois: retratos do mesmo tamanho em pratinhos de madeira, com nomes abaixo.
## Herói: o Tiro de hoje, a silhueta da próxima fase e, no meio, a frase do momento com a barra de passos.
static func _hero(info: Dictionary, complete: int, total: int, story_wait: String) -> Control:
	var inner_px := PLATE - 16.0
	var silk := GameState.silk_info()
	var card := MissionUi.card("card", Vector4i(10, 10, 10, 10), "GrowthHeroCard", 10)
	var column := UiKit.vbox(6)
	MissionUi.body(card).add_child(column)
	var hero := UiKit.hbox(6)
	hero.name = "GrowthHero"
	hero.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(hero)
	var now := UiKit.vbox(2)
	var dog := PetAnimator.portrait(int(inner_px))
	dog.custom_minimum_size = Vector2(inner_px, inner_px)
	dog.name = "CurrentDog"
	now.add_child(_plated(dog, "CurrentPlate"))
	now.add_child(_phase_name(str(info.current.name)))
	now.custom_minimum_size.x = NAME_W
	hero.add_child(now)
	var silk_next: bool = silk.adult and not silk.next.is_empty()
	# Centro: frase + barra + n/m (some quando não há mais o que cumprir).
	var center := UiKit.vbox(4)
	center.name = "GrowthSummary"
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	var words := ""
	var fraction_done := 1.0
	var counts := ""
	if not info.next.is_empty():
		words = phrase(info, total - complete, story_wait)
		fraction_done = float(complete) / maxf(1.0, float(total))
		counts = "%d/%d" % [complete, total]
	elif silk_next:
		var rows: Array = silk.requirements
		var silk_done: int = rows.filter(func(row: Dictionary) -> bool: return row.done).size()
		words = "Pronto para brilhar!" if silk.ready else "Faltam %d passos" % (rows.size() - silk_done)
		fraction_done = float(silk_done) / maxf(1.0, float(rows.size()))
		counts = "%d/%d" % [silk_done, rows.size()]
	else:
		words = "Ele cresceu com você!"
	var phrase_label := StepCardUi.wood(words, 15)
	phrase_label.name = "GrowthPhrase"
	phrase_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	phrase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	phrase_label.custom_minimum_size.x = 60.0
	phrase_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.add_child(phrase_label)
	hero.add_child(center)
	if not info.next.is_empty():
		var then := UiKit.vbox(2)
		then.custom_minimum_size.x = NAME_W
		var shadow := silhouette(info.next, maxi(1, info.requirements.size() - missing(info)), info.ready, "NextSilhouette", int(inner_px), true)
		then.add_child(_plated(shadow, "NextPlate"))
		var name_label := _phase_name(str(info.next.name))
		name_label.add_theme_color_override("font_color", Color(Palette.WOOD_INK, 0.6))
		then.add_child(name_label)
		hero.add_child(then)
	elif silk_next:
		var then := UiKit.vbox(2)
		then.custom_minimum_size.x = NAME_W
		var preview_holder := Control.new()
		preview_holder.name = "SilkSilhouette"
		preview_holder.custom_minimum_size = Vector2(inner_px, inner_px)
		preview_holder.clip_contents = true
		var preview := UiKit.icon(load(str(info.current.art.dir.pet) + "idle_breathe/frame_00.png"), 0)
		preview.material = DogLook.material()
		(preview.material as ShaderMaterial).set_shader_parameter("sheen", float(silk.next.sheen))
		preview_holder.add_child(preview)
		_fit_static(preview, int(inner_px))
		then.add_child(_plated(preview_holder, "NextPlate"))
		then.add_child(_phase_name(str(silk.next.name)))
		hero.add_child(then)
	if counts != "":
		var meter_row := UiKit.hbox(8)
		meter_row.name = "GrowthMeter"
		meter_row.alignment = BoxContainer.ALIGNMENT_CENTER
		var meter := StepCardUi.bar(fraction_done, 18.0, "GrowthProgress")
		meter_row.add_child(meter)
		var count_label := StepCardUi.wood(counts, 18)
		count_label.name = "GrowthCount"
		meter_row.add_child(count_label)
		column.add_child(meter_row)
	if not info.next.is_empty():
		var unlocks := _unlocks(info)
		column.add_child(unlocks)
	return card

## Nunca parte uma palavra: quando a maior palavra não cabe na largura do rótulo, reduz a fonte até `min_px`.
static func fit_words(label: Label, min_px: int) -> void:
	var base_px: int = label.get_theme_font_size("font_size")
	var refit := func() -> void:
		if not is_instance_valid(label):
			return
		var width: float = label.size.x
		if width < 20.0:
			return
		var font: Font = label.get_theme_font("font")
		var px := base_px
		while px > min_px:
			var widest := 0.0
			for word in label.text.replace("-", " ").split(" ", false):
				widest = maxf(widest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
			if widest <= width:
				break
			px -= 1
		label.add_theme_font_size_override("font_size", px)
	label.resized.connect(refit)
	refit.call_deferred()


## Nome da fase sob o retrato: uma linha só, na fonte da madeira.
static func _phase_name(text: String) -> Label:
	var result := StepCardUi.wood(text, 15)
	fit_words(result, 12)
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result.custom_minimum_size.x = 60.0
	return result


## O passo recomendado em destaque: ícone, nome, o que fazer, progresso e a ação (verde). Some quando tudo está pronto.
static func _next_card(step: Dictionary, req: Dictionary) -> Control:
	var card := MissionUi.card("card", Vector4i(12, 10, 12, 12), "GrowthNextCard", 10)
	var body := UiKit.vbox(6)
	MissionUi.body(card).add_child(body)
	var caption := StepCardUi.wood("Próximo passo", 14, Color(Palette.WOOD_INK, 0.65))
	caption.name = "GrowthNextCaption"
	body.add_child(caption)
	var detail := _step_detail(step, true, req, 0.0)
	var action := detail.find_child("GrowthNextAction", true, false) as Control
	if action == null:
		body.add_child(detail)
		return card
	# Texto à esquerda, o botão verde AO LADO (à direita), centrado na altura.
	action.get_parent().remove_child(action)
	var line := UiKit.hbox(10)
	line.name = "GrowthNextLine"
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(detail)
	action.custom_minimum_size = Vector2(124, 48)
	action.size_flags_horizontal = Control.SIZE_SHRINK_END
	action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(action)
	body.add_child(line)
	return card


## As gavetas de passos. Cada grupo é um cartão com cabeçalho (ícone, nome, n/m e barrinha): o que tem pendência fica aberto com
## os pendentes primeiro; o completo fica recolhido numa linha com ✓ (tocar abre e fecha). Os quadradinhos existem sempre
## (recolhidos só ficam escondidos); a escolha do passo e das gavetas mora nas metas da caixa e sobrevive às reconstruções.
static func _steps(box: VBoxContainer, info: Dictionary, visible_steps: Array) -> Array:
	var views: Dictionary = {}
	var tiles: Dictionary = {}
	var reqs: Dictionary = {}
	var first_id := str(recommended(info).get("id", ""))
	for req: Dictionary in visible_steps:
		views[str(req.id)] = step_view(req)
		reqs[str(req.id)] = req
	var overrides: Dictionary = box.get_meta("open_groups", {})
	var seen_done: Array = box.get_meta("done_ids", [])
	var fresh_done: Array = []
	var list := UiKit.vbox(8)
	list.name = "GrowthSteps"
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(list)
	var open_step := func(id: String) -> void:
		box.set_meta("selected", id)
		_open_step(tiles, views[id], reqs[id], id == first_id, tiles[id])
	var cards: Array = []
	# Poucos passos: toda gaveta com pendência abre. Muitos (lista longa): abre só a do passo recomendado e a do escolhido;
	# as outras ficam numa linha com n/m e barrinha, e tocar abre (a escolha de quem toca vale nas reconstruções).
	var pending_total: int = visible_steps.filter(func(req: Dictionary) -> bool: return not req.done).size()
	var focus: Array[String] = []
	for key: String in [first_id, str(box.get_meta("selected", ""))]:
		if reqs.has(key): focus.append(group_of(reqs[key]))
	for group: Dictionary in grouped(visible_steps):
		var gid := str(group.id)
		var all_done: bool = group.pending.is_empty()
		var lesson_open: bool = not bool(GameState.week.tutorial.get("growth_lesson", {}).get("done", false))  # a aula aponta passos feitos
		var is_open: bool = bool(overrides.get(gid, lesson_open or (not all_done and (pending_total <= GROUP_OPEN_MAX or focus.has(gid)))))
		var card := MissionUi.card("card", Vector4i(10, 6, 10, 8), "GrowthGroup_" + gid, 10)
		var body := UiKit.vbox(4)
		MissionUi.body(card).add_child(body)
		var done_count: int = group.done.size()
		var head := _group_head(group, done_count, is_open, func() -> void:
			var map: Dictionary = box.get_meta("open_groups", {}).duplicate()
			map[gid] = not is_open
			box.set_meta("open_groups", map)
			(box as SheetBuilder.LiveBox).refresh())
		body.add_child(head)
		var rows := UiKit.vbox(4)
		rows.name = "GroupRows_" + gid
		rows.visible = is_open
		rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for req: Dictionary in group.pending + group.done:
			var id := str(req.id)
			var tile := _step_tile(views[id])
			tile.pressed.connect(open_step.bind(id))
			tile.set_meta("recommended", id == first_id)
			_style_tile(tile, false)
			tiles[id] = tile
			rows.add_child(tile)
			if bool(req.done) and not seen_done.is_empty() and not seen_done.has(id):
				fresh_done.append(tile)
		body.add_child(rows)
		list.add_child(card)
		cards.append(card)
	var done_ids: Array = []
	for req: Dictionary in visible_steps:
		if req.done: done_ids.append(str(req.id))
	box.set_meta("done_ids", done_ids if not done_ids.is_empty() else [""])
	for tile: Control in fresh_done:
		_glow.call_deferred(tile)
	# A aula da comida abre já a janelinha do passo pedido.
	var auto := str(box.get_meta("auto_open", ""))
	if auto != "" and tiles.has(auto):
		box.remove_meta("auto_open")
		var timer := (Engine.get_main_loop() as SceneTree).create_timer(Motion.SHEET_IN + 0.1)
		timer.timeout.connect(func() -> void:
			if is_instance_valid(tiles[auto]) and (tiles[auto] as Control).is_visible_in_tree():
				open_step.call(auto))
	return cards


## Brilho rápido (uma vez) no passo que acabou de ser concluído.
static func _glow(tile: Control) -> void:
	if Motion.reduced or not is_instance_valid(tile) or not tile.is_inside_tree():
		return
	tile.modulate = Color(1.7, 1.5, 0.9)
	tile.create_tween().tween_property(tile, "modulate", Color.WHITE, 0.9).set_trans(Tween.TRANS_SINE)


## Cabeçalho da gaveta: ícone, nome, n/m (ou ✓ quando completa) e a setinha que abre/fecha. O cabeçalho todo é o botão.
static func _group_head(group: Dictionary, done_count: int, is_open: bool, on_toggle: Callable) -> Button:
	var head := BagUi.plain_button(on_toggle)
	head.name = "GrowthGroupHead_" + str(group.id)
	head.custom_minimum_size = Vector2(0, 44)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.set_meta("open", is_open)
	var line := UiKit.hbox(8)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(line)
	StepCardUi.stretch(line)
	line.offset_left = 2
	line.offset_right = -2
	var icon := UiKit.icon(UiKit.ui_icon(str(group.icon)), 32)
	icon.texture_filter = UiKit.filter_for(icon.texture)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(icon)
	var title := StepCardUi.wood(str(group.name), 19)
	title.name = "GroupName"
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(title)
	# Barra fina entre o nome e o n/m: o que falta e o que já foi, numa linha só.
	var meter := StepCardUi.bar(float(done_count) / maxf(1.0, float(group.total)), 12.0, "GroupBar_" + str(group.id))
	meter.custom_minimum_size = Vector2(36, 12)
	line.add_child(meter)
	if group.pending.is_empty():
		var medal := StepCardUi.done_medal(26.0, "GroupDone")
		medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(medal)
	else:
		var count := StepCardUi.wood("%d/%d" % [done_count, group.total], 17)
		count.name = "GroupCount"
		count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(count)
	var chevron := UiKit.ctl("down" if is_open else "chev", 18, Palette.WOOD_INK)
	chevron.name = "GroupChevron"
	chevron.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(chevron)
	return head


## Linha de um passo: anel com o ícone, nome (até duas linhas) e, à direita, n/m, bolinhas do pilar ou o ✓ de feito.
static func _step_tile(step: Dictionary) -> Button:
	var tile := BagUi.plain_button(func() -> void: pass)
	tile.name = "GrowthReq_" + str(step.id)
	tile.custom_minimum_size = Vector2(0, ROW_H)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.set_meta("done", bool(step.done))
	var art := Panel.new()
	art.name = "Frame"
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(art)
	StepCardUi.stretch(art)
	var line := UiKit.hbox(8)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(line)
	StepCardUi.stretch(line)
	line.offset_left = 8
	line.offset_right = -8
	line.offset_top = 3
	line.offset_bottom = -3
	var ring := step_ring(step, 36)
	ring.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(ring)
	var name_label := StepCardUi.wood(str(step.title), 15, Color(Palette.WOOD_INK, 0.65) if step.done else Palette.WOOD_INK)
	name_label.name = "StepName"
	fit_words(name_label, 12)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_label.custom_minimum_size.x = 40.0
	line.add_child(name_label)
	if step.done:
		var check := StepCardUi.done_medal(24.0, "StepCheck")
		check.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(check)
	elif step.type == "moments":
		var dots := PillarUi.dots(int(step.have), int(step.need))
		dots.name = "GrowthDots_" + str(step.pillar)
		dots.alignment = BoxContainer.ALIGNMENT_END
		dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(dots)
	else:
		var count := StepCardUi.wood("%d/%d" % [step.have, step.need], 17)
		count.name = "StepCount"
		count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(count)
	return tile


## Fundo da linha: feito = verde claro; o recomendado = contorno mel; o escolhido (janelinha aberta) = contorno laranja.
static func _style_tile(tile: Button, selected: bool) -> void:
	var frame := tile.find_child("Frame", true, false) as Panel
	if frame == null:
		return
	var done := bool(tile.get_meta("done", false))
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(12)
	style.bg_color = Palette.GO_SOFT if done else Palette.PAPER
	style.border_color = Color("c9935f")
	style.set_border_width_all(2)
	if done:
		style.border_color = Color("9bcf9e")
	elif selected:
		style.border_color = Palette.WOOD_PICK
		style.set_border_width_all(3)
	elif bool(tile.get_meta("recommended", false)):
		style.border_color = Palette.HONEY
		style.set_border_width_all(3)
	frame.add_theme_stylebox_override("panel", style)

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
	return text.replace("{need}", str(int(req.get("need", req.get("qty", 1))))).replace("{types}", str(int(req.get("types_need", req.get("types", 0)))))


## Fecha a janelinha do passo (se houver) na hora.
static func _close_pop() -> void:
	var catcher := (Engine.get_main_loop() as SceneTree).root.find_child("PopoverCatcher", true, false)
	if catcher != null and catcher.get_parent() != null:
		catcher.get_parent().remove_child(catcher)
		catcher.queue_free()


## Abre a janelinha de madeira do passo, ancorada no quadradinho. O escolhido leva a moldura laranja enquanto ela está aberta.
static func _open_step(tiles: Dictionary, step: Dictionary, req: Dictionary, highlight: bool, anchor: Control) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var host := tree.root.get_node_or_null("Main") as Control
	if host == null:
		host = tree.current_scene as Control
	if host == null:
		return
	var card := _step_pop(step, req, highlight)
	var pop := Popover.open(host, anchor, card, 0.0, host.size.y - 96.0)
	var restyle := func(selected_id: String) -> void:
		for key: String in tiles:
			if is_instance_valid(tiles[key]):
				_style_tile(tiles[key], key == selected_id)
	restyle.call(str(step.id))
	var catcher := pop.get_parent()
	catcher.tree_exited.connect(func() -> void:
		if tree.root.find_child("PopoverCatcher", true, false) == null: restyle.call(""))


## Janelinha do passo: título + "?", o que precisa (explicação), progresso, caminho, estado e a ação.
static func _step_pop(step: Dictionary, req: Dictionary, highlight: bool) -> Control:
	var width := minf(320.0, StepCardUi.card_width())
	var card := MissionUi.card("card", Vector4i(12, 10, 12, 10), "GrowthStepPop", 10)
	card.set_meta("popover_bare", true)
	card.custom_minimum_size.x = width
	MissionUi.body(card).add_child(_step_detail(step, false, req, width - 24.0))
	return card


## `compact` = a versão do cartão de próximo passo (sem "?", cartela de patinhas nem caminho: isso fica na janelinha).
static func _step_detail(step: Dictionary, compact: bool, req: Dictionary, inner_width: float = 296.0) -> Control:
	var highlight := compact
	var detail := UiKit.vbox(6)
	detail.name = "GrowthNextStep" if compact else "GrowthDetail_" + str(step.id)
	if inner_width > 0.0:
		detail.custom_minimum_size.x = inner_width
	# Linha das patinhas: o "?" reabre a aula da comida e a cartela mostra os carimbos (F02B).
	var paws: bool = str(req.get("counter", "")) == "well_fed_day" and GameState.food_clock_on()
	var head := UiKit.hbox(8)
	var icon := UiKit.icon(step.icon, 32)
	icon.name = "StepIcon"
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(icon)
	var title := StepCardUi.wood(str(step.title), 20)
	title.name = "StepTitle"
	fit_words(title, 14)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size.x = 40.0
	head.add_child(title)
	if (not step.done or paws) and not compact:
		var help := StepCardUi.help_button(func() -> void:
			_close_pop()
			if paws: MealReview.open()
			else: TaskHelp.open("growth_req", str(step.id)))
		help.name = "GrowthHelp"
		head.add_child(help)
	detail.add_child(head)
	var explain := StepCardUi.wood(explain_text(req), 15)
	explain.name = "GrowthExplain_" + str(step.id)
	explain.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	explain.custom_minimum_size.x = maxf(inner_width, 40.0)
	detail.add_child(explain)
	# Progresso: barra com n/m; completo = medalhão "Feito!".
	var progress := UiKit.hbox(8)
	progress.name = "StepProgress"
	if step.done:
		progress.add_child(StepCardUi.done_medal(24.0, "StepDone"))
		var done_label := StepCardUi.wood("Corpo completo" if req.type == "feed" and req.has("body_level") else "Feito!", 17, Palette.GO_INK)
		done_label.name = "GrowthHint_" + str(step.id)
		progress.add_child(done_label)
	else:
		if int(step.need) > 1 or not compact:
			progress.add_child(StepCardUi.bar(float(step.have) / maxf(1.0, float(step.need)), 18.0, "StepBar"))
		progress.add_child(StepCardUi.wood("%d/%d" % [step.have, step.need], 17))
		if int(step.need) <= 1 and compact:
			progress.visible = false
	detail.add_child(progress)
	if paws and not compact:
		detail.add_child(PawCard.build("PawCard"))
	var teether_shop: bool = step.item == "chew_ring" and step.give == "" and GameState.farm_week_active()
	if not step.done and not teether_shop and not compact:
		var target: Dictionary = TaskHelp.describe("growth_req", str(step.id)).target
		var path := _step_path(target, step)
		if path != null: detail.add_child(path)
	if step.done:
		return detail
	var hint := StepCardUi.wood(str(step.hint), 15, Palette.GO_INK if step.hint_good else Color(Palette.WOOD_INK, 0.75))
	hint.name = "GrowthSource_" + str(step.item) if step.type == "deliver" and step.give == "" else "GrowthHint_" + str(step.id)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = maxf(inner_width, 40.0)
	hint.visible = str(step.hint) != ""
	detail.add_child(hint)
	var callback: Callable = step.callback
	var button := StepCardUi.go_button(str(step.action), func() -> void:
		_close_pop()
		callback.call())
	button.name = "GrowthNextAction" if highlight else "GrowthAct_" + str(step.id)
	button.set_meta("growth_action", true)
	button.set_meta("wood_primary", true)
	if step.give != "":
		button.name = "GiveGrowth_" + str(step.give)  # mesmo nome do Dar da Mochila
	detail.add_child(button)
	return detail


## O que muda quando ele crescer: dá vontade de completar.
static func _unlocks(info: Dictionary) -> Control:
	var row := UiKit.vbox(4)
	row.name = "GrowthUnlocks"
	row.tooltip_text = "Ao crescer"
	var lead := StepCardUi.wood("Ao crescer:", 14, Color(Palette.WOOD_INK, 0.7))
	lead.name = "UnlocksLead"
	lead.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(lead)
	var prizes := HFlowContainer.new()
	prizes.name = "NextUnlocks"
	prizes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prizes.add_theme_constant_override("h_separation", 4)
	prizes.add_theme_constant_override("v_separation", 4)
	for text: String in info.next.get("unlocks_text", []):
		for prize: String in text.split(" · "):
			prizes.add_child(StepCardUi.wood_chip(UiKit.ui_icon("rare_star"), prize))
	row.add_child(prizes)
	row.visible = prizes.get_child_count() > 0
	return row


## Caminho visual derivado do destino já usado pela ajuda, sem inventar destino ou regra.
static func _step_path(target: Dictionary, step: Dictionary) -> Control:
	var row := HFlowContainer.new()  # quebra de linha: dois chips longos não cabem lado a lado na janelinha
	row.add_theme_constant_override("h_separation", 4)
	row.add_theme_constant_override("v_separation", 4)
	row.name = "GrowthPath_" + str(step.id)
	var world: Dictionary = Database.worlds.get(str(target.get("world", "")), {})
	var place := str(target.get("spot", target.get("place", ""))).trim_prefix("place:")
	var data: Dictionary = world.get("places", {}).get(place, {})
	if target.get("screen", "") == "pet":
		row.add_child(StepCardUi.wood_chip(UiKit.ui_icon("tab_pet"), "Tiro"))
	elif not world.is_empty():
		row.add_child(StepCardUi.wood_chip(UiKit.ui_icon(str(world.get("icon", ""))), str(world.name)))
	else:
		row.free()
		return null
	if not data.is_empty():
		row.add_child(StepCardUi.wood("›", 20))
		row.add_child(StepCardUi.wood_chip(UiKit.ui_icon(str(data.get("icon", ""))), str(data.name)))
	return row

static func history() -> void:
	var book := SheetBuilder.LiveBox.new(_build_history)
	book.name = "GrowthHistory"
	book.set_meta("sheet_wood", true)
	book.set_meta("sheet_size", "tall")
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
	box.add_child(WelcomeSheet._button("Voltar ao crescimento", false, 250.0, "BackToGrowth", open))
	var personality := PillarUi.personality_title()
	box.add_child(personality)
	var heading := StepCardUi.wood("Caderneta", 22)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(heading)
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
			var photo := UiKit.icon(load(str(phase.art.portrait)), 48)
			if str(phase.body) != "puppy":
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


static func _silk_step(req: Dictionary) -> Dictionary:
	var id := str(req.id)
	var icon := str({"coat": "pillar_coat", "brush_days": "action_brush", "shampoo": "item_herb_shampoo"}[id])
	return {"id": id, "type": "silk", "short": str({"coat": "Pelagem", "brush_days": "Escovar", "shampoo": "Xampu"}[id]),
		"title": str(req.label), "have": mini(int(req.have), int(req.need)), "need": int(req.need), "done": bool(req.done), "icon": UiKit.ui_icon(icon)}


static func _silk_requirements(box: VBoxContainer, silk: Dictionary) -> void:
	var card := MissionUi.card("card", Vector4i(10, 8, 10, 8), "SilkRequirements", 10)
	var list := UiKit.vbox(4)
	MissionUi.body(card).add_child(list)
	for req: Dictionary in silk.requirements:
		var step := _silk_step(req)
		var tile := _step_tile(step)
		tile.name = "SilkReq_" + str(req.id)
		_style_tile(tile, false)
		list.add_child(tile)
	box.add_child(card)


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
	var image := UiKit.icon(DogLook.pose_texture(str(phase.body)), px)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var material := ShaderMaterial.new()
	material.shader = load("res://assets/shaders/silhouette.gdshader")
	material.set_shader_parameter("tint", Palette.INK)
	material.set_shader_parameter("outline", Palette.INK)
	material.set_shader_parameter("stage", completed)
	material.set_shader_parameter("ready", ready)
	material.set_shader_parameter("reduced", Motion.reduced)
	var regions: Array[Vector4] = []
	for part: String in ["ears", "tail", "legs"]:
		for rect: Array in phase.art.parts.get(part, []):
			var scale := Vector2(3, 3) if str(phase.body) == "puppy" else Vector2.ONE
			regions.append(Vector4(rect[0]*scale.x, rect[1]*scale.y, rect[2]*scale.x, rect[3]*scale.y))
	material.set_shader_parameter("ear_count", phase.art.parts.get("ears", []).size())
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
