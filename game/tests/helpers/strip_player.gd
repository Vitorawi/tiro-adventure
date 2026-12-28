extends RefCounted
## O que o jogador faz na faixa do alto, para os testes que só querem seguir a história:
## pegar os prêmios que esperam e abrir a caixinha. Os testes de toque tocam nos botões `Step*` de verdade.

## Pega tudo o que espera (prêmios e, se já puder, a caixinha do capítulo).
static func calma(state: Node) -> void:
	state.call("take_prizes")
	state.call("open_chapter_box")


## Botão da faixa à vista (StepGo, StepClaim, StepOpen, StepGive), ou null.
static func botao(main: Node, button_name: String) -> Button:
	for node: Node in main.find_children(button_name, "Button", true, false):
		if (node as Button).is_visible_in_tree() and not node.is_queued_for_deletion():
			return node as Button
	return null


## O Ir do pedido na faixa, como o jogador: pega o que estiver dourado, deixa passar a novidade ("A Praça abriu!" também
## tem um Ir, que leva para lá) e toca em Ir. false se o Ir não apareceu.
static func ir(tree: SceneTree, main: Node) -> bool:
	var state := tree.root.get_node("GameState")
	for i in 40:
		var news: Dictionary = state.call("news_now")
		if not news.is_empty():
			state.call("dismiss_news", str(news.key))
			await tree.create_timer(0.3).timeout
			continue
		var strip_now := main.find_child("NextStep", true, false) as Control
		if strip_now != null and bool(strip_now.call("has_notice")):  # o Ir de um aviso leva para outro lugar: espera ele passar
			await tree.create_timer(0.6).timeout
			continue
		var gold := botao(main, "StepOpen")
		if gold == null:
			gold = botao(main, "StepClaim")
		if gold != null:
			gold.pressed.emit()
		else:
			var go := botao(main, "StepGo")
			if go != null:
				go.pressed.emit()
				return true
		await tree.create_timer(0.6).timeout
	var strip := main.find_child("NextStep", true, false) as Control
	if strip != null:
		print("FAIXA sem Ir: ", strip.call("state"), " visivel=", strip.is_visible_in_tree(), " linha2=", not bool(main.call("_row2_covered")),
			" aviso=", strip.call("has_notice"), " fala=", strip.call("has_voice"), " cartao=", main.call("_card_open"), " aba=", main.get("_current_screen"),
			" bloqueios=", main.get("_row2_blockers"), " folha=", (main.get_node("Sheet") as Control).call("is_open"), " semana=", main.call("_week_card_waits_for_growth"),
			" fila=", (main.get("_modal_queue") as Array).size())
	return false


## A pessoa leu: a fala de leitura do guia segue sozinha; aqui só se adianta o tempo dela, no caminho de verdade (com um
## aviso na frente ela espera). false = não apareceu fala de leitura, ou ela não seguiu.
static func leu(tree: SceneTree, guide: Node) -> bool:
	var before := ""
	for i in 100:
		if not is_instance_valid(guide):
			return before != ""
		var now := "%s:%d:%s" % [guide.get("active"), int(guide.get("step")), guide.get("visible")]
		if before != "" and now != before:
			return true
		if before == "" and bool(guide.get("visible")) and bool(guide.call("_reading")):
			before = now
		if before != "":
			guide.set("_left", 0.0)
		await tree.create_timer(0.1).timeout
	return false
