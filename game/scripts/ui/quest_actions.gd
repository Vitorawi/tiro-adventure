class_name QuestActions
extends RefCounted
## O que os botões dos pedidos fazem, igual na faixa do alto, na tela de Missões e na conversa do mapa: Ir, Dar e Ver.
## Quem valida, entrega e paga é o `GameState`; aqui só se escolhe o caminho.


## Segue o pedido e leva até o passo (−1 = o da vez). Sem um caminho só, abre o "Como fazer".
static func go(entry: Dictionary, step: int = -1) -> void:
	if entry.is_empty():
		return
	if str(entry.kind) == "story":
		_collect_story()
	QuestBoard.follow(str(entry.key))
	var to := QuestBoard.target(entry, step)
	if _is_there(to):
		var nearer := Places.goal_target(entry.steps[entry.now if step < 0 else step].goal)
		if not nearer.is_empty():
			to = nearer
	if to.is_empty():
		help(entry)
	else:
		Places.go(to)


## A pessoa já está nesse mundo, e o destino é só ele: tocar em Ir de novo leva à coisa em si, em vez de não fazer nada.
static func _is_there(to: Dictionary) -> bool:
	if not to.has("world") or str(to.get("place", "")) != "":
		return false
	var screen := (Engine.get_main_loop() as SceneTree).root.find_child("WorldsScreen", true, false) as Control
	return screen != null and screen.is_visible_in_tree() and str(screen.get("current_world")) == str(to.world)


## O que falta e como conseguir. Pedido sem missão (as coisas do dia) leva ao Tiro.
static func help(entry: Dictionary) -> void:
	if str(entry.get("quest", "")) != "":
		TaskHelp.open("quest", str(entry.quest))
	else:
		Events.screen_requested.emit(&"pet")


## Entrega o que o pedido quer e já recebe o prêmio (Dar é o toque). O presente do Tiro é dado a ele, na tela dele.
static func give(entry: Dictionary, origin: Vector2) -> void:
	if entry.is_empty():
		return
	var goal: Dictionary = entry.steps[entry.now].goal
	if str(goal.get("type", "")) == "week_delivered":
		give_to_tiro(str(goal.key), origin)
		return
	ProgressionUi.claim_quest_fx(str(entry.quest), origin)


## Dar, na faixa ou na tela: o que ele quer voa até ele, o `GameState` entrega e paga, e o prêmio sai na mesma dança.
static func deliver(entry: Dictionary, stage: MissionDance.Stage) -> void:
	if entry.is_empty():
		return
	var step: Dictionary = entry.steps[entry.now]
	if str(step.goal.get("type", "")) == "week_delivered":
		give_to_tiro(str(step.goal.key), stage.chest())
		return
	var id := str(entry.quest)
	var error := GameState.quest_error(id)
	if error != "":
		Events.notice_requested.emit("error", error, "")
		return
	var prize := {"id": "quest:" + id, "kind": "quest", "npc": str(entry.npc), "title": "", "quest": id, "bone": bool(entry.bone),
		"rewards": (Database.quests[id].get("rewards", {}) as Dictionary).duplicate(true)}
	MissionDance.of(stage.owner).give(stage, QuestArt.goal(step.goal), int(step.need), int(prize.rewards.get("coins", 0)), func() -> Dictionary:
		if GameState.claim_quest(id) != "":
			return {}
		var paid := PrizeQueue.total([prize])
		paid["entries"] = [prize]
		return paid)


static func give_to_tiro(item: String, origin: Vector2) -> void:
	Events.screen_requested.emit(&"pet")
	GrowthUi.give(item, origin)


## O prêmio do passo anterior pode ser o material deste (os gravetos do baú): ninguém vai para lá de mãos vazias.
static func _collect_story() -> void:
	var ids: Array = []
	for prize: Dictionary in GameState.prizes_waiting():
		if bool(prize.bone):
			ids.append(prize.id)
	if ids.is_empty():
		return
	var result := GameState.take_prizes(ids)
	Events.items_gained.emit(result.items, int(result.coins), Vector2(-1.0, -1.0))
