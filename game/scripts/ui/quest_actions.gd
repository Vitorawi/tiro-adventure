class_name QuestActions
extends RefCounted
## O que os botões dos pedidos fazem, igual na faixa do alto, na tela de Missões e na conversa do mapa: Ir, Dar e Ver.
## Quem valida, entrega e paga é o `GameState`; aqui só se escolhe o caminho.


## Segue o pedido e leva até o passo (−1 = o da vez). Sem um caminho só, abre o "Como fazer".
static func go(entry: Dictionary, step: int = -1) -> void:
	if entry.is_empty():
		return
	QuestBoard.follow(str(entry.key))
	var to := QuestBoard.target(entry, step)
	if to.is_empty():
		help(entry)
	else:
		Places.go(to)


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


static func give_to_tiro(item: String, origin: Vector2) -> void:
	Events.screen_requested.emit(&"pet")
	GrowthUi.give(item, origin)
