class_name QuestBoard
extends RefCounted
## O quadro de pedidos: uma leitura só do que está aberto, de quem pede e do que falta. A faixa do alto, a tela de Missões e
## a conversa no mapa mostram a mesma coisa porque leem daqui. Nunca muda o jogo e não conhece desenhos (`QuestArt`).
##
## Pedido: {key, kind, npc, quest, title, bone, steps, now, rewards, talk, give, clock}
##   key    "quest:<id>", "today", "recipe", "challenge" ou "weekly:<id>"
##   kind   "story", "extra", "today", "recipe", "challenge" ou "weekly"
##   bone   fecha um passo da história (leva um ossinho para a trilha)
##   steps  [{index, text, have, need, done, goal, go}]; `now` = índice do primeiro por fazer
##   give   tudo na mão: o botão é Dar
##   clock  segundos que faltam (0 = sem prazo)

## Ordem dos rostos; quem não está na lista vem antes do Tiro.
const PEOPLE: Array[String] = ["lais", "bloblo", "nina", "merchant", "guide", "artisan", "tiro"]
const TALK_MAX := 95  # letras por pedaço de fala (quatro linhas do balão)
const DAY := 86400.0

static var _following := ""  # pedido que a pessoa escolheu seguir (só nesta sessão)


static func requests() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var first := story()
	if not first.is_empty():
		result.append(first)
	var give: Array[Dictionary] = []
	var others: Array[Dictionary] = []
	for id: String in GameState.progress.active_steps().values():
		if first.get("quest", "") == id or str(Database.quests[id].get("kind", "")) == "main":
			continue
		var entry := _quest(id, "extra")
		(give if entry.give else others).append(entry)
	result.append_array(give)
	result.append_array(others)
	for entry: Dictionary in [_recipe(), _challenge()] + _weeklies() + [_today()]:
		if not entry.is_empty():
			result.append(entry)
	return result


## Quem tem pedido aberto, na ordem dos rostos.
static func people() -> Array[String]:
	var found: Array[String] = []
	for entry: Dictionary in requests():
		if entry.npc not in found:
			found.append(entry.npc)
	found.sort_custom(func(a: String, b: String) -> bool: return _place(a) < _place(b))
	return found


static func of(npc: String) -> Array[Dictionary]:
	return requests().filter(func(entry: Dictionary) -> bool: return entry.npc == npc)


static func request(key: String) -> Dictionary:
	for entry: Dictionary in requests():
		if entry.key == key:
			return entry
	return {}


## O passo da história, dito por quem pede (a missão do personagem quando as duas andam juntas).
static func story() -> Dictionary:
	var id := GameState.progress.displayed_main_quest()
	if not Database.quests.has(id):
		id = GameState.progress.current_main_quest()  # a missão do personagem ainda não abriu: fica o passo da história
	return _quest(id, "story") if Database.quests.has(id) else {}


## O pedido da vez: o seguido; o desafio (ou Hoje) quando a história só espera as patinhas; a história; o que dá para
## entregar; o primeiro.
static func current() -> Dictionary:
	var list := requests()
	for entry: Dictionary in list:
		if _following != "" and entry.key == _following:
			return entry
	_following = ""
	if list.is_empty():
		return {}
	if list[0].kind == "story":
		if str(list[0].steps[list[0].now].goal.get("type", "")).begins_with("growth") and GameState.only_paws_left():
			for key: String in ["challenge", "today"]:
				for entry: Dictionary in list:
					if entry.key == key:
						return entry
		return list[0]
	for entry: Dictionary in list:
		if entry.give:
			return entry
	return list[0]


## Seguir um pedido ("" volta para a história). Quando ele termina, a história volta sozinha.
static func follow(key: String) -> void:
	_following = key


static func following() -> String:
	return _following


## Para onde o Ir leva (−1 = o passo da vez). Vazio = não há um caminho só: quem chama abre o "Como fazer".
static func target(entry: Dictionary, step: int = -1) -> Dictionary:
	if entry.is_empty():
		return {}
	var row: Dictionary = entry.steps[entry.now if step < 0 else step]
	if not (row.go as Dictionary).is_empty():
		return row.go
	if entry.quest == "":
		return Places.goal_target(row.goal)
	var place := Places.quest_target(entry.quest, row.goal)
	return place if not place.is_empty() else _direct_help(row.goal)


## Presente que o crescimento pede, já na mão, e que não é o do pedido da vez ("" = nenhum).
static func gift() -> String:
	var now := current()
	var asked := ""
	if not now.is_empty() and now.give:
		asked = str(now.steps[now.now].goal.get("key", ""))
	for item: String in GameState.deliverable_gifts():
		if item != asked:
			return item
	return ""


## A novidade da vez: {key, text, icon (Texture2D), go} ou {}.
static func news() -> Dictionary:
	var found := GameState.news_now()
	if found.is_empty():
		return {}
	var key := str(found.key)
	var story_news := key.begins_with("chapter:") or key.begins_with("step:")
	var view := {} if story_news else Places.unlock_view(key)
	var file := str(found.icon)
	var icon: Texture2D = load(file) if file != "" and ResourceLoader.exists(file) else view.get("icon")
	var go: Dictionary = found.go
	if go.is_empty():
		go = target(story()) if story_news else view.get("target", {})
	return {"key": key, "text": str(found.text), "icon": icon, "go": go}


## A coisa da vez, na ordem que vale para a faixa e para a tela: caixinha, prêmios, presente do Tiro, novidade, pedido.
## {state: "box" | "prize" | "gift" | "news" | "request" | "", ...} com o que aquele estado precisa.
## A tela de Missões passa `gifts` falso: presente que ninguém está pedindo é assunto da faixa.
static func line(gifts: bool = true) -> Dictionary:
	var box := GameState.chapter_box()
	if not box.is_empty():
		return {"state": "box", "key": str(box.id), "npc": str(box.npc), "box": box}
	var prizes := GameState.prizes_waiting()
	if not prizes.is_empty():
		return {"state": "prize", "key": "prizes", "npc": str(prizes[0].npc), "prizes": prizes}
	# A papinha já foi, mas a aula da comida só acaba na tela Dia e noite: a história espera por ela.
	var lesson: Dictionary = Database.week_story.get("food_lesson", {})
	if GameState.food_lesson_running() and GameState.progress.claimed_quests.has(str(lesson.get("quest", ""))):
		return {"state": "lesson", "key": "lesson:food", "npc": str(lesson.npc), "text": str(lesson.bowls), "go": {"meal": true}}
	var item := gift() if gifts else ""
	if item != "":
		return {"state": "gift", "key": "gift:" + item, "npc": "tiro", "item": item}
	var found := news()
	if not found.is_empty():
		return {"state": "news", "key": "news:" + str(found.key), "npc": "", "news": found}
	var entry := current()
	if not entry.is_empty():
		return {"state": "request", "key": str(entry.key), "npc": str(entry.npc), "request": entry}
	return {"state": "", "key": "", "npc": ""}


## Fala partida em pedaços que cabem no balão: frases inteiras juntas até o limite; frase maior quebra na vírgula mais
## perto do meio (ou num espaço). Nunca corta palavra.
static func talk(text: String) -> Array[String]:
	var pieces: Array[String] = []
	var current_piece := ""
	for sentence: String in _sentences(text):
		var left := sentence
		while left.length() > TALK_MAX:
			var at := _break_at(left)
			if current_piece != "":
				pieces.append(current_piece)
				current_piece = ""
			pieces.append(left.left(at).strip_edges())
			left = left.substr(at).strip_edges()
		if current_piece != "" and current_piece.length() + 1 + left.length() <= TALK_MAX:
			current_piece += " " + left
		else:
			if current_piece != "":
				pieces.append(current_piece)
			current_piece = left
	if current_piece != "":
		pieces.append(current_piece)
	return pieces


# --- montagem ----------------------------------------------------------------------

## Segundos até a virada do dia do Tiro (6h).
static func _day_left() -> int:
	return ceili(DAY - fposmod(GameState._game_seconds(), DAY))


static func _place(npc: String) -> int:
	var at := PEOPLE.find(npc)
	return at if at >= 0 else PEOPLE.size() - 2


static func _step(index: int, text: String, have: int, need: int, goal: Dictionary, go: Dictionary = {}) -> Dictionary:
	return {"index": index, "text": text, "have": mini(have, need), "need": need, "done": have >= need, "goal": goal, "go": go}


static func _entry(key: String, kind: String, npc: String, title: String, steps: Array[Dictionary], rewards: Dictionary, clock: int) -> Dictionary:
	var now := steps.size() - 1
	for step: Dictionary in steps:
		if not step.done:
			now = step.index
			break
	return {"key": key, "kind": kind, "npc": npc, "quest": "", "title": title, "bone": false, "steps": steps, "now": now,
		"rewards": rewards, "talk": "", "give": false, "clock": clock}


static func _quest(id: String, kind: String) -> Dictionary:
	var quest: Dictionary = Database.quests[id]
	var steps: Array[Dictionary] = []
	var delivers := false
	for goal: Dictionary in quest.goals:
		delivers = delivers or str(goal.get("type", "")) == "deliver"
		var text := str(goal.get("label", quest.name))
		if goal.has("prep") and Places.goal_needs_prep(id, goal):
			text = str(goal.prep)
		var missing := _growth_missing(goal) if str(goal.get("type", "")) == "growth" else {}
		if missing.is_empty():
			steps.append(_step(steps.size(), text, GameState.goal_value(goal), int(goal.get("target", 1)), goal))
		else:
			steps.append(_step(steps.size(), str(missing.get("ask", missing.label)), int(missing.have), int(missing.need),
				{"type": "growth_req", "key": str(missing.id), "req": missing}, {"meal": true} if str(missing.get("counter", "")) == "well_fed_day" else TaskHelp.describe("growth_req", str(missing.id)).target))
	var npc := str(quest.get("npc", ""))
	var entry := _entry("quest:" + id, kind, npc if npc != "" else "tiro", str(quest.name), steps, quest.get("rewards", {}), 0)
	entry["quest"] = id
	entry["talk"] = str(quest.get("dialogue", ""))
	if kind == "story":
		var main := GameState.progress.current_main_quest()
		entry["bone"] = main == id or str(Database.quests.get(main, {}).get("shared_with", "")) == id
	var goal: Dictionary = steps[entry.now].goal
	entry["give"] = (delivers and GameState.quest_objectives_error(id) == "") \
		or (str(goal.get("type", "")) == "week_delivered" and str(goal.get("key", "")) in GameState.deliverable_gifts())
	return entry


## "Virar Dentinhos" diz o que falta, um pedido por vez: o que dá para fazer agora primeiro; as patinhas só na hora de comer
## ou quando só faltam elas. Vazio = tudo pronto (o passo volta a ser crescer) ou não é a próxima fase.
static func _growth_missing(goal: Dictionary) -> Dictionary:
	var info := GameState.growth_info()
	if info.next.is_empty() or str(info.next.get("id", "")) != str(goal.key):
		return {}
	var pending: Array = info.requirements.filter(func(row: Dictionary) -> bool: return not row.done and str(row.type) != "given")
	if pending.is_empty():
		return {}
	var paws: Array = pending.filter(func(row: Dictionary) -> bool: return str(row.get("counter", "")) == "well_fed_day")
	if not paws.is_empty() and (MealUi.asking_period() != "" or pending.size() == paws.size()):
		return paws[0]
	for row: Dictionary in pending:
		if row not in paws and str(row.type) != "deliver":
			return row
	return pending[0]


static func _today() -> Dictionary:
	var today := GameState.today_request()
	if today.is_empty() or today.paid:
		return {}
	var steps: Array[Dictionary] = []
	var puppy_week := str(today.key).begins_with("w:")
	for row: Dictionary in today.rows:
		var id := str(row.id)
		var goal := {"type": "stat", "key": id}
		if puppy_week and id in ["sun", "moon"]:
			goal = {"type": "meal", "key": id}
		elif not puppy_week:
			goal = {"type": "stat", "key": str(GameState.routine_data("daily", id).get("goal", {}).get("key", id))}
		steps.append(_step(steps.size(), str(row.label), int(row.value), int(row.target), goal, row.go))
	return _entry("today", "today", "tiro", "Hoje", steps, today.rewards,
		_day_left() if puppy_week else GameState.routine_seconds_left("daily"))


static func _recipe() -> Dictionary:
	var daily := GameState.recipe_ingredient_day()
	if daily.is_empty() or int(GameState.week.recipe_book.get("daily", {}).get("day", 0)) == int(daily.day):
		return {}
	var go := {"world": "house", "place": "cookbook:invent" if GameState.invent_open() else "stove", "spot": "stove"}
	var steps: Array[Dictionary] = [_step(0, "Prato novo com %s" % str(daily.name).to_lower(), 0, 1, {"type": "stat", "key": "ingredient_of_day"}, go)]
	return _entry("recipe", "recipe", "bloblo", "Ingrediente do dia", steps, {"coins": int(daily.coins)}, _day_left())


static func _challenge() -> Dictionary:
	if not GameState.week_challenge_open():
		return {}
	var challenge := GameState.week_challenge()
	if challenge.paid:
		return {}
	var steps: Array[Dictionary] = [_step(0, str(challenge.label), int(challenge.count), int(challenge.target),
		{"type": "stat", "key": str(challenge.counter)}, challenge.get("go", {}))]
	return _entry("challenge", "challenge", "bloblo", "Desafio da vovó", steps, challenge.get("rewards", {}), _day_left())


static func _weeklies() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not GameState.routines_unlocked("weekly"):
		return result
	for id: String in GameState.routine_ids("weekly"):
		if GameState.routine_claimed("weekly", id):
			continue
		var data := GameState.routine_data("weekly", id)
		var goal := {"type": "stat", "key": str(data.goal.key)}
		var steps: Array[Dictionary] = [_step(0, str(data.get("label", data.name)), GameState.routine_value("weekly", id),
			GameState.routine_target("weekly", id), goal)]
		result.append(_entry("weekly:" + id, "weekly", str(data.get("npc", "tiro")), str(data.name), steps, data.get("rewards", {}),
			GameState.routine_seconds_left("weekly")))
	return result


## O passo não tem lugar próprio, mas a ajuda dele tem um caminho só (sem ingrediente nem etapa antes): vai direto.
static func _direct_help(goal: Dictionary) -> Dictionary:
	var help: Dictionary = TaskHelp._goal(goal, [] as Array[String])
	for part: String in ["food_guide", "steps", "source_text", "next_target"]:
		if help.has(part):
			return {}
	for need: Dictionary in help.get("ingredients", help.get("needs", [])):
		if int(need.get("have", 0)) < int(need.get("amount", 1)):
			return {}
	var place: Dictionary = help.get("target", {})
	return {} if str(place.get("screen", "")) == "tasks" else place


static func _sentences(text: String) -> Array[String]:
	var result: Array[String] = []
	var from := 0
	for i in text.length():
		var ends := text[i] in [".", "!", "?", "…"] and (i + 1 >= text.length() or text[i + 1] == " ")
		if ends:
			result.append(text.substr(from, i + 1 - from).strip_edges())
			from = i + 1
	var rest := text.substr(from).strip_edges()
	if rest != "":
		result.append(rest)
	return result


## Onde quebrar uma frase comprida: depois da vírgula mais perto do meio (que caiba), senão no último espaço que cabe.
static func _break_at(text: String) -> int:
	var best := -1
	var middle := text.length() / 2
	for i in mini(text.length(), TALK_MAX):
		if text[i] in [",", ";", ":"] and (best < 0 or absi(i + 1 - middle) < absi(best - middle)):
			best = i + 1
	return best if best > 0 else maxi(1, text.rfind(" ", TALK_MAX - 1))
