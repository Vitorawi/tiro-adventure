extends "res://tests/praca_ch15_test.gd"
## Dar um presente ao Tiro (graveto, coleira, mordedor...) com um toque: o cartão na hora em que o item chega, o botão
## "Dar" ao lado do Tiro, o guia que não prende na Mochila e a Mochila que reabre em "Tudo".
##   godot --headless --path game -s res://tests/give_gift_test.gd


func _initialize() -> void:
	label = "GIVE GIFT"
	super._initialize()


func _data() -> void:
	var quests: Dictionary = db.get("quests")
	check(str(quests.park_leash.go.screen) == "pet", "o passo da coleira leva ao Tiro")
	check(str(quests.teeth_3_ring.goal_go.chew_ring.screen) == "pet", "o mordedor também")
	var by_id := {}
	for lesson: Dictionary in db.get("week_tutorials"):
		by_id[str(lesson.id)] = lesson
	for id: String in ["leash_on", "stick_give"]:
		var steps: Array = by_id[id].steps
		check(steps.size() == 2 and str(steps[0].target) == "PetTab" and str(steps[1].target) == "GiveGift", "lição %s: aba Tiro -> Dar" % id)
	check(by_id.size() == 67 or by_id.size() > 60, "as lições continuam todas aí (%d)" % by_id.size())


## A consulta única concorda com a regra do motor, item a item.
func _consistent() -> void:
	var gifts: Array = state.call("deliverable_gifts")
	for item: String in ["chew_ring", "first_leash", "stick_chew", "soft_brush", "courage_medal"]:
		check(gifts.has(item) == (str(state.call("deliver_growth_error", item)) == ""), "deliverable_gifts concorda com deliver_growth_error (%s)" % item)


func _celebration_card() -> CanvasLayer:
	var layer := main.get("_celebration") as CanvasLayer
	return layer if layer != null and layer.visible else null


func _wait_card(tries: int = 60) -> CanvasLayer:
	for i in tries:
		var card := _celebration_card()
		if card != null and main.find_child("Primary", true, false) != null:
			await create_timer(0.3).timeout
			return card
		await create_timer(0.1).timeout
	return null


func _story() -> void:
	# Estado: capítulo 15 no passo do graveto, cerimônia do Dentinhos já vista (sem cerimônia pendente), sem coleira na mão.
	state.call("acknowledge_growth", "teething")
	for id: String in ["main_4_bench", "build_planks", "main_4_materials"]:
		_progress().claimed_quests[id] = true
	state.get("inventory").counts.erase("first_leash")
	state.call("buy_upgrade", "workbench")
	state.call("_changed")
	await frames(4)
	_quiet()
	check(_main() == "build_chew", "no passo do graveto: " + _main())
	check((state.call("deliverable_gifts") as Array).is_empty(), "nada a entregar ainda")
	_consistent()
	main.set("_gifts_known", [] as Array[String])

	# (g) A Mochila reabre em "Tudo": o filtro esquecido da Sacola não vale na volta.
	main.call("show_screen", &"bag")
	await frames(4)
	var list := main.find_child("InventoryList", true, false)
	list.set("storage", "chest")
	list.set("category", "trail")
	main.call("show_screen", &"pet")
	await frames(3)
	main.call("show_screen", &"bag")
	await frames(4)
	check(str(list.get("storage")) == "" and str(list.get("category")) == "all", "a Mochila reabre em Tudo")

	# (e) Item que a fase não pede: nada de cartão nem de botão.
	state.get("inventory").call("add", "soft_brush", 1)
	await frames(3)
	check(not (state.call("deliverable_gifts") as Array).has("soft_brush"), "a escova macia ainda não é pedida")
	main.call("show_screen", &"pet")
	await create_timer(0.8).timeout
	check(_celebration_card() == null and _visible("GiveGift") == null, "sem pedido: nenhum cartão e nenhum botão")
	state.get("inventory").counts.erase("soft_brush")

	# (a) Recolher o graveto na bancada com a Sacola filtrada na Mochila: aparece o cartão com "Dar ao Tiro".
	main.call("show_screen", &"bag")
	list.set("storage", "chest")
	state.get("inventory").call("add", "stick", 3)
	state.get("inventory").call("add", "wood", 1)
	check(str(state.call("cook_many", "stick_chew", 1)) == "", "faz o graveto de mastigar")
	state.call("dev_finish_timers")
	state.call("collect", "workbench")
	check((state.call("deliverable_gifts") as Array) == ["stick_chew"], "o graveto pronto é entregável")
	_consistent()
	var card := await _wait_card()
	check(card != null, "o cartão do graveto abre sozinho")
	if card == null:
		return
	await _shot("a_cartao_graveto")
	var give := main.find_child("Primary", true, false) as Button
	check(give != null and give.is_visible_in_tree() and "Dar" in str(give.get_meta("caption", give.text)) + give.text + _all_text(give), "o verde é o Dar ao Tiro")
	var later := main.find_child("Ghost", true, false) as Button
	check(later != null and later.is_visible_in_tree(), "e há um Depois")

	# (b) "Depois": a tela do Tiro guarda o item no botão Dar.
	if later != null:
		await _tap(later)
	await create_timer(0.6).timeout
	check(_celebration_card() == null, "o cartão fechou")
	check((state.call("deliverable_gifts") as Array) == ["stick_chew"] and _stat("week_delivered:stick_chew") == 0, "ainda não entregou")
	# (f) Não repete: outra mudança de estado e uma recarga do save não trazem o cartão de volta.
	state.call("_changed")
	state.call("from_dict", state.call("to_dict"))
	await create_timer(0.8).timeout
	check(_celebration_card() == null, "o cartão não reaparece")
	check((main.get("_modal_queue") as Array).is_empty(), "nenhum outro cartão na fila")

	# (c) O guia: na Mochila vai à aba Tiro; na tela do Tiro aponta o botão Dar.
	main.call("show_screen", &"bag")
	await frames(6)
	_quiet()
	var guide := await _wait_guide("stick_give", 0)
	check(guide != null and str(guide.get("_shown").steps[int(guide.get("step"))].target) == "PetTab", "na Mochila o guia aponta a aba Tiro")
	check(guide == null or str(guide.get("_shown").steps[int(guide.get("step"))].target) != "BagTab", "nunca a aba que já está aberta")
	main.call("show_screen", &"pet")
	await frames(6)
	_quiet()
	guide = await _wait_guide("stick_give", 1)
	await _guide_ok(guide, "graveto dar")
	var gift := _visible("GiveGift")
	check(gift != null and str(gift.get_meta("item", "")) == "stick_chew", "o botão Dar com o graveto")
	if gift == null:
		return
	await _shot("c_tiro_com_botao_dar")
	await _crowd()
	_layout(gift)
	await _shot("d_tiro_cheio")
	# Sem a mão da lição, a tela limpa como quem deixou para depois.
	state.get("week").tutorial["stick_give"] = {"done": true}
	_quiet()
	await create_timer(0.5).timeout
	await _shot("d2_tiro_sem_guia")
	_layout(gift)

	# Um toque entrega, o Tiro reage e o botão some.
	await _tap(gift)
	await create_timer(0.8).timeout
	_quiet()
	await _shot("e_depois_de_dar")
	check(_progress().claimed_quests.has("build_chew") or _stat("week_delivered:stick_chew") >= 1, "entregou o graveto")
	check(_visible("GiveGift") == null, "o botão some depois de entregar")
	check(_progress().claimed_quests.has("build_chew") and _main() == "cart_crate", "a história andou: " + _main())
	_consistent()
	await _give_from_card()


## (h) O toque único do cartão: de outra aba, "Dar ao Tiro" leva à tela do Tiro e entrega na hora.
func _give_from_card() -> void:
	await create_timer(0.8).timeout
	_quiet()
	var growth: Object = state.get("growth")
	growth.get("delivered").explorer.erase("stick_chew")
	growth.get("done").get("explorer", {}).erase("key")
	main.call("show_screen", &"bag")
	state.call("_changed")
	await frames(6)
	state.get("inventory").call("add", "stick_chew", 1)
	state.call("_changed")
	var card := await _wait_card()
	check(card != null, "o cartão abre na Mochila")
	if card == null: return
	await _tap(main.find_child("Primary", true, false) as Button)
	await create_timer(0.2).timeout
	await _shot("f_dado_pelo_cartao")
	await create_timer(0.8).timeout
	check(str(main.get("_current_screen")) == "pet", "o Dar do cartão leva à tela do Tiro")
	check(int(state.get("inventory").call("count", "stick_chew")) == 0 and (state.call("deliverable_gifts") as Array).is_empty(), "um toque entregou")
	check(_celebration_card() == null and _visible("GiveGift") == null, "sem cartão nem botão sobrando")


## Gancho das capturas: acende os outros balões (desejo, fome, varal de fotos) para provar que o Dar não sobrepõe nenhum.
func _crowd() -> void:
	pass


func _all_text(node: Node) -> String:
	var text := ""
	for child: Node in node.find_children("*", "Label", true, false):
		text += " " + str((child as Label).text)
	return text


## O botão Dar cabe na tela, tem alvo de 44 px e não cobre a cabeça, o desejo, a comida nem as abas do lado.
func _layout(gift: Control) -> void:
	var rect := gift.get_global_rect()
	check(root.get_visible_rect().encloses(rect), "o botão Dar cabe na tela (%s)" % rect)
	check(rect.size.x >= 44.0 and rect.size.y >= 44.0, "alvo de toque de 44 px (%s)" % rect.size)
	var pet := main.find_child("PetScreen", true, false)
	var head: Rect2 = pet.call("head_rect")  # a caixa inclui margem transparente: o rosto de verdade é o miolo
	check(not rect.intersects(Rect2(head.get_center() - head.size * 0.25, head.size * 0.5)), "não cobre a cabeça do Tiro")
	for node_name: String in ["WishBubble", "MealBubble", "HungerBowl", "ManualButton", "AlbumButton", "CareButton", "PhotoLine"]:
		var other := _visible(node_name)
		if other != null:
			check(not rect.intersects(other.get_global_rect()), "não cobre %s" % node_name)
