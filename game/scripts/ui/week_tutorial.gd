class_name WeekTutorial
extends TutorialGuide
## Apresenta uma lição de cada vez, no controle que executa a ação do jogo: a frase vai para a faixa do topo (ou para o
## balãozinho, com folha ou painel aberto), a mãozinha mostra o gesto e nada escurece nem bloqueia o toque.

## Alvos da fileira de cuidados: quem chama a atenção é o botão pulsando, sem contorno.
const CARE_BUTTONS: Array[String] = ["FoodButton", "Care_sponge", "Care_ball", "SleepButton", "BrushTile"]
const TAB_SCREENS := {"PetTab": "pet", "MapTab": "map", "TasksTab": "tasks", "BagTab": "bag"}

var main: Control
var active := ""
var step := -1
var _shown: Dictionary = {}
var _anchor_rect := Rect2()
var _anchor_name := ""
## Algo já estava aberto quando o balão atual apareceu (não é resposta ao toque da pessoa).
var _open_when_shown := false
## Folga depois que o cuidado termina, antes da próxima lição (o Tiro volta ao descanso).
const CARE_QUIET := 0.6
var _care_quiet := 0.0
var _skip: Button
## Pausa entre o carinho que cumpre o primeiro desejo e o passo seguinte (balão de novo).
const WISH_PAUSE_MS := 2200
var _wish_ready_ms := -1
var _press_at := Vector2.INF
var _elapsed := 0.0
var _resume_pending := true
var _idle_since: Dictionary = {}


static func enrolled() -> bool:
	return GameState.week.tutorial.get("arrival", {}).get("done", false)


static func record(id: String) -> Dictionary:
	return GameState.week.tutorial.get(id, {})


static func finish(id: String, skipped: bool = false) -> void:
	if record(id).get("done", false):
		return
	var data := record(id)
	data.merge({"done": true, "skipped": skipped}, true)
	GameState.week.tutorial[id] = data
	if GameState.week.tutorial.get("resume", "") == id:
		GameState.week.tutorial.erase("resume")
	Events.week_tutorial_changed.emit()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_focus(false)
	_build_hint("WeekTutorialHint", "TutorialAccept", _accept_balloon)
	_hint.show()
	# "Pular" discreto (pílula amarela pequena, alvo 44): o único destaque da tela é a mão.
	_skip = ItemUi._action_button("Pular", true, 78.0, _skip_current)
	_skip.text = "Pular"
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color", "font_outline_color"]:
		_skip.add_theme_color_override(key, Color(0, 0, 0, 0))
	_skip.add_theme_constant_override("outline_size", 0)
	_skip.name = "TutorialSkip"
	_skip.custom_minimum_size.x = 78
	add_child(_skip)
	_build_hand(self)
	var strip := _strip_of(main)
	if strip != null:
		strip.voice_next.connect(func() -> void:
			if _voice_owner == self and visible: _accept_balloon())
	visibility_changed.connect(_on_visibility_changed)
	hide()


## Saiu de cena: a fala e o botão pulsando saem junto, na hora.
func _on_visibility_changed() -> void:
	if not visible:
		_press_at = Vector2.INF
		_hush(main)
		_guide_care("")


func _process(delta: float) -> void:
	_elapsed += delta
	# A chegada cuida de si (fala e mãozinha próprias).
	var blocked: bool = is_instance_valid(main.get("_intro")) or bool(main.call("card_waiting" if visible else "story_card_pending")) \
		or CardViewer.is_open() or AlbumTutorial.is_active() or LessonGuide.is_active() or _fishing_busy() \
		or CookTogether.current() != null  # o minigame ensina sozinho: a fala da lição não aparece por cima dele
	if blocked:
		hide()
		return
	# Depois de um cuidado (comendo, banho, bola): a próxima lição só aparece quando a animação acaba e o Tiro
	# descansa um instante. A lição que já está na tela (no meio dos passos) continua.
	# Com uma folha aberta o jogador já está agindo (ex.: "Ele já comeu?"): a lição dela aparece na hora.
	var between := (active == "" or bool(record(active).get("done", false)) or not visible) and not _sheet_open() and not _target("StoreMeal").has_area()  # a plaquinha do comedouro à vista vale o mesmo
	if between and PetAnimator.home_caring():
		_care_quiet = CARE_QUIET
		hide()
		return
	if _care_quiet > 0.0:
		_care_quiet -= delta
		if between:
			hide()
			return
	if _elapsed >= 0.08:
		_elapsed = 0.0
		_pick()
	if not visible:
		return
	if active == "fetch" and is_instance_valid(YardPlay.current) and not YardPlay.current.result.is_empty():
		finish("fetch")
		hide()
		return
	var target := _anchor_rect
	if not target.has_area():
		hide()
		return
	_layout_week(target)


func _pick() -> void:
	# A semana acaba no Dentinhos; só as lições marcadas `"late": true` (Praça e mata) seguem depois disso.
	var late_phase := GameState.growth.phase_index() >= GameState.growth.phase_index("teething")
	if not enrolled():
		hide()
		return
	if _resume_pending:
		if not main.call("notice_blocked"):
			_resume_pending = false
			_resume()
		else:
			return
	_note_map_tap()
	var day := GameState.content_day()
	for lesson: Dictionary in Database.week_tutorials:
		if lesson.day > day or lesson.get("native", false) or record(lesson.id).get("done", false):
			continue
		if late_phase and not bool(lesson.get("late", false)):
			continue
		if _action_done(lesson):
			finish(lesson.id)
			continue
		var quest := str(lesson.get("quest", ""))
		if quest != "" and not GameState.quest_unlocked(quest):
			continue
		if lesson.has("after_quest") and not GameState.progress.claimed_quests.has(str(lesson.after_quest)):
			continue
		if _purchase_seen(lesson):
			continue
		if lesson.has("idle") and not _idle_ready(lesson):
			continue  # só ajuda quem demora: o gesto já foi ensinado antes
		if lesson.id == "meal_day" and (_sheet_open() or LessonGuide.is_active() or main.call("notice_blocked")):
			continue  # o potinho só ganha a mão com a tela livre: nunca em cima da aula nem de uma folha
		if lesson.id == "feed" and (GameState.food_lesson_startable() or GameState.food_lesson_running()):
			continue  # a aula da comida cuida de arrastar a papinha (F02B)
		if lesson.has("after") and GameState.progress.stat(str(lesson.after)) < int(lesson.get("after_min", 1)):
			continue
		var data := record(lesson.id)
		if lesson.id == "name" and day > 1:
			continue
		if lesson.format == "new" and not data.get("announced", false):
			if _can_announce(lesson) and not main.call("notice_blocked") and not _sheet_open() and not _minigame() and GameState.week_card_candidates().is_empty():
				main.get("_celebration").show_week_tutorial(lesson, _card_closed.bind(lesson))
				hide()
				return
			continue
		var candidate := _locate(lesson)
		if not candidate.is_empty() and bool(lesson.get("late", false)) and _covered_by_layer(str(candidate.target)):
			continue  # lição tardia nunca aparece por cima de folha, cartão ou bandeja que não é o alvo dela: espera fechar
		if not candidate.is_empty():
			_present(lesson, candidate.step, candidate.target)
			return
	hide()


## Lição tardia no mapa: a pessoa tocou no alvo e algo abriu (bandeja, folha, canteiro, lagoa). Já viu onde fica: esse alvo
## não volta a ficar em foco quando ela fechar.
func _note_map_tap() -> void:
	if not visible or active == "" or not bool(_shown.get("late", false)) or _shown.get("sequence", false) or not _anchor_name.begins_with("@"):
		return
	# Só vale o que abriu DEPOIS que o balão apareceu (a barra da horta já aberta de antes não conta como toque).
	var opened := _map_opened()
	if not opened:
		_open_when_shown = false  # fechou: a próxima abertura é do toque
		return
	if _open_when_shown:
		return
	var data := record(active)
	var seen: Array = data.get("tapped", [])
	if _anchor_name not in seen:
		seen.append(_anchor_name)
		data.tapped = seen
		GameState.week.tutorial[active] = data


## Algo abriu por cima do mapa (folha, compra, caixa de sementes, bandeja, lagoa).
func _map_opened() -> bool:
	var opened := _sheet_open() or PurchaseCard.current() != null or SeedBox.current() != null
	for room: Node in get_tree().get_nodes_in_group("room_views"):
		if room is RoomView and room.is_visible_in_tree():
			opened = opened or ActionTray.is_open(room)
	return opened or LakeGame.running()


## Lição tardia de compra (bancada, armazém, curral): abriu a janela e fechou sem comprar (falta madeira, moedas), acabou.
## Devolve true se a lição terminou agora.
func _purchase_seen(lesson: Dictionary) -> bool:
	if not bool(lesson.get("late", false)) or not lesson.has("upgrade"):
		return false
	var data := record(lesson.id)
	var card := PurchaseCard.current()
	if card != null:
		if str(card.content.get_meta("purchase", "")) == str(lesson.upgrade):
			data.opened = true
			GameState.week.tutorial[lesson.id] = data
		return false
	if not data.get("opened", false):
		return false
	finish(lesson.id)
	return true


## Há folha, painel, cartão ou bandeja aberto e o alvo NÃO está dentro dele (a mão apontaria por baixo/por cima do errado).
func _covered_by_layer(name: String) -> bool:
	if bool(main.call("_card_open")):
		return true
	var layers: Array[Control] = []
	var sheet := main.get_node("Sheet") as Control
	if sheet.call("is_open"):
		layers.append(sheet.get_node("%Panel") as Control)
	var frame := FramePanel.current()
	if frame != null:
		layers.append(frame)
	var purchase := PurchaseCard.current()
	if purchase != null:
		layers.append(purchase)
	var album := AlbumPanel.current()
	if album != null:
		layers.append(album)
	for room: Node in get_tree().get_nodes_in_group("room_views"):
		if room is RoomView and room.is_visible_in_tree() and ActionTray.is_open(room):
			layers.append(ActionTray.current)
	if layers.is_empty():
		return false
	var node: Node = null if name.begins_with("@") else main.find_child(name, true, false)
	for layer: Control in layers:
		if not is_instance_valid(layer) or not layer.is_visible_in_tree():
			continue
		if node == null or not layer.is_ancestor_of(node):
			return true
	return false


## Primeiro desejo, pelo estado do jogo: 0 toque no balão → 1 cartão aberto (o que ele quer) → 2 carinho no Tiro
## → 3 balão de novo quando ficou pronto → 4 Pegar no cartão. Desejos que não são carinho pulam o passo 2.
func _locate_wish() -> Dictionary:
	if GameState.balloon_wish() == "":
		return {}
	var card_open := _target("WishCard").has_area()
	var data := record("wish")
	if card_open and not data.get("opened", false):
		data.opened = true
		GameState.week.tutorial["wish"] = data
	var candidate := {}
	if GameState.wish_error() == "":
		if not card_open and step == 2 and active == "wish" and _wish_ready_ms < 0:
			_wish_ready_ms = Time.get_ticks_msec()  # acabou de fazer o carinho: deixa o momento acontecer
		if _wish_ready_ms >= 0 and Time.get_ticks_msec() - _wish_ready_ms < WISH_PAUSE_MS:
			return {}
		candidate = {"step": 4, "target": "WishTake"} if card_open else {"step": 3, "target": "WishBubble"}
	elif card_open:
		candidate = {"step": 1, "target": "WishCard"}
	elif data.get("opened", false) and GameState.wish_id() == "pet":
		candidate = {"step": 2, "target": "@tiro"}
	else:
		candidate = {"step": 0, "target": "WishBubble"}
	return candidate if _target(str(candidate.target)).has_area() else {}


## A lição com `idle` (segundos) só aparece depois que o passo dela ficou parado esse tempo (quem já sabe o gesto não precisa da mão).
func _idle_ready(lesson: Dictionary) -> bool:
	var id := str(lesson.id)
	if not _idle_since.has(id):
		_idle_since[id] = Time.get_ticks_msec()
	return Time.get_ticks_msec() - int(_idle_since[id]) >= int(float(lesson.idle) * 1000.0)


func _action_done(lesson: Dictionary) -> bool:
	var stat := str(lesson.get("done", ""))
	# "owned:<melhoria>" e "growth:<fase>" não são contadores: o que vale é ter a caminha / já ser aquela fase.
	if stat.begins_with("owned:"):
		return GameState.has_upgrade(stat.trim_prefix("owned:"))
	if stat.begins_with("delivered:"):
		return GameState.goal_value({"type": "week_delivered", "key": stat.trim_prefix("delivered:")}) >= 1
	if stat.begins_with("growth:"):
		return GameState.growth.phase_index() >= GameState.growth.phase_index(stat.trim_prefix("growth:"))
	return stat != "" and GameState.progress.stat(stat) >= int(lesson.get("min_value", 1))


func _locate(lesson: Dictionary) -> Dictionary:
	var stages: Array = lesson.get("steps", [])
	if lesson.id == "garden" and GameState.progress.stat("plant:carrot") > 0:
		return {"step": 2, "target": "@harvest"} if _target("@harvest").has_area() else {}
	if lesson.id == "name" and GameState.progress.stat("yard:ball") > 0:
		return {"step": 2, "target": "YardName"} if _target("YardName").has_area() else {}
	if lesson.id == "cart" and GameState.progress.stat("cart_delivery") > 0 and _control_rect("CartShop").has_area():
		return {"step": 2, "target": "@cart_shop"}
	if lesson.id == "coop" and GameState.has_upgrade("chicken_coop") and not _target("KitAssemblyGo").has_area():
		if int(record("coop").get("step", -1)) >= 2:
			finish("coop")
		return {}
	var market_sold := false
	if lesson.id == "market":
		# Vendeu alguma coisa desde que a lição começou (ou já cumpriu as cenouras): a mão vai para a aba Comprar.
		var data := record("market")
		if not data.has("sold_base"):
			data.sold_base = GameState.progress.stat("sold:farm")
			GameState.week.tutorial["market"] = data
		market_sold = GameState.progress.stat("sold:farm") > int(data.sold_base) or GameState.progress.stat("sold:farm:carrot") >= 4
	if lesson.id == "wish" and stages.size() >= 5:
		return _locate_wish()
	if lesson.id == "wheat_plant" and _wheat_growing() and not _target("@harvest").has_area():
		return {}  # o trigo já está crescendo: sem mão até ficar pronto
	if lesson.get("sequence", false) and not stages.is_empty():
		# Passos em ordem: só o da vez aparece (avança por evento ou por "Entendi").
		var seq := int(record(lesson.id).get("seq", 0))
		if seq >= stages.size():
			return {}
		var next_target := str(stages[seq].target)
		return {"step": seq, "target": next_target} if _target(next_target).has_area() else {}
	if stages.is_empty():
		var anchor := str(lesson.get("anchor", ""))
		return {"step": 0, "target": anchor} if _target(anchor).has_area() else {}
	var tapped: Array = record(lesson.id).get("tapped", [])
	for i in range(stages.size() - 1, -1, -1):
		var target := str(stages[i].target)
		if target in tapped:
			continue  # já tocou ali uma vez: o foco não volta
		if target in ["@cart_shop", "YardName"]:
			continue
		# Botão de aba cuja tela já está aberta: o passo já foi cumprido, nunca prende o guia (ex.: "Abra a Mochila" com ela aberta).
		if TAB_SCREENS.has(target) and str(main.get("_current_screen")) == str(TAB_SCREENS[target]):
			continue
		if lesson.id == "market" and ((target == "NotebookTab_buy" and not market_sold) or (target in ["Sell_carrot", "QuantityRow"] and market_sold)):
			continue
		if target in ["@inv_slot", "@inv_picker", "@inv_cook"] and not GameState.week.tutorial.get("invent_type_chosen", false):
			continue
		# "picked:<nó>" / "unpicked:<nó>": o passo só vale com aquele cartão escolhido (ou não) na bandeja ou no painel.
		var picked_rule := str(stages[i].get("when", ""))
		if picked_rule.begins_with("picked:") or picked_rule.begins_with("unpicked:"):
			var picked_node := main.find_child(picked_rule.get_slice(":", 1), true, false)
			var is_picked: bool = is_instance_valid(picked_node) and picked_node.is_visible_in_tree() and bool(picked_node.get_meta("selected", false))
			if is_picked != picked_rule.begins_with("picked:"):
				continue
		if lesson.has("upgrade"):
			# Compra de construção (geladeira): sem moedas, só os passos "no_coins" (mostram onde comprar e explicam,
			# sem véu); com moedas, só os passos normais. Assim o guia não volta sempre ao "+" sem dizer o que falta.
			var short := str(GameState.upgrade_error(str(lesson.upgrade))).begins_with("Faltam")
			if (str(stages[i].get("when", "")) == "no_coins") != short:
				continue
			if target == "LockHint":
				var house := main.find_child("World_house", true, false) as Control
				if not (is_instance_valid(house) and house.is_visible_in_tree()):
					continue
		if lesson.id in ["coop", "market", "plots"] and (target == "BuyItem" or stages[i].has("when")):
			var kit_id: String = {"coop": "week_coop", "market": "week_pumpkin_seed", "plots": "week_plot"}[lesson.id]
			var kit := main.find_child("Buy_" + kit_id, true, false)
			var chosen: bool = is_instance_valid(kit) and bool(kit.get_meta("selected", false))
			var broke := str(GameState.buy_shop_item_error(kit_id)).begins_with("Faltam")
			match str(stages[i].get("when", "")):
				"no_coins":
					# Escolheu, mas não dá para pagar: a mão leva a Vender (sem prender a tela) em vez do Comprar.
					if not chosen or not broke or not _target("Locked_BuyItem").has_area():
						continue
				"can_buy":
					if broke:
						continue
				_:
					if not chosen:
						continue
		if _target(target).has_area():
			return {"step": i, "target": target}
	return {}


func _present(lesson: Dictionary, index: int, anchor: String) -> void:
	var seed_box := SeedBox.current()
	if seed_box != null and anchor.begins_with("Tile_"):
		seed_box.show_crop(anchor.trim_prefix("Tile_"))
	_anchor_rect = _target(anchor)
	if _anchor_name != anchor or active != lesson.id or step != index:
		_open_when_shown = _map_opened()
	_anchor_name = anchor
	if active != lesson.id or step != index or not visible:
		_reset_hand()
	if active != lesson.id or step != index:
		active = lesson.id
		step = index
		_shown = lesson
		_label.text = _say()
		var data := record(active)
		var new_step := maxi(int(data.get("step", -1)), index)
		if new_step != int(data.get("step", -1)) or GameState.week.tutorial.get("resume", "") != active:
			data.step = new_step
			if active == "garden" and index == 1 and seed_box != null:
				data.plot = seed_box.aim
			GameState.week.tutorial[active] = data
			if lesson.has("resume"):
				GameState.week.tutorial.resume = active
			Events.week_tutorial_changed.emit()
	show()


func _say() -> String:
	return str(_shown.steps[step].say) if _shown.has("steps") else str(_shown.get("say", _shown.text))


## Fala só de leitura: termina no "Entendi" (ou tocando no que ela aponta).
func _needs_ok() -> bool:
	return str(_shown.get("format", "")) == "balloon" or (_shown.has("steps") and str(_shown.steps[step].get("advance", "")) == "tap")


func _layout_week(target: Rect2) -> void:
	var screen := get_viewport_rect().size
	var tile := _anchor_name if _anchor_name in CARE_BUTTONS else ""
	# No quarto (botões de cuidado e pratos da roda) quem chama é a peça e a mãozinha, sem contorno.
	_layout_focus(Rect2() if tile != "" or _anchor_name.begins_with("Care_") else target, screen)
	_guide_care(tile)
	if (_needs_ok() and _shown.format != "balloon") or (active == "wish" and step == 1):
		_hand.rest()  # leitura (ou cartão aberto: a fala pede para tocar fora dele): sem gesto para mostrar
	else:
		_show_gesture(target)
	var bubble_rect: Rect2
	if _shown.has("steps") and bool(_shown.steps[step].get("mute", false)):
		# O próprio botão já diz tudo (ex.: "Crescer!"): só a mãozinha.
		_hush(main)
		_hint.hide()
	elif _strip_free(main):
		var strip := _strip_of(main)
		_hint.hide()
		_speak(strip, str(_shown.get("npc", "lais")), _say(), "next" if _needs_ok() else "")
		bubble_rect = strip.get_global_rect()
	else:
		_hush(main)
		bubble_rect = _place_hint(target, screen)
	_place_skip(target, bubble_rect, screen)


## O balãozinho fica perto do alvo, sem cobri-lo.
func _place_hint(target: Rect2, screen: Vector2) -> Rect2:
	_hint.show()
	_accept.visible = _needs_ok()
	var width := minf(280.0, screen.x - 28.0)
	_hint.size.x = width
	var height := _hint.get_combined_minimum_size().y
	# O balão desvia do alvo e, no desejo, do cartão inteiro (o pedido nunca fica escondido atrás da fala).
	var avoid := target
	if active == "wish":
		var wish_card := _control_rect("WishCard")
		if wish_card.has_area():
			avoid = avoid.merge(wish_card)
	# Na tábua do fogão a fala sobe para cima dela: o nome e os ingredientes do prato ficam à vista.
	if _anchor_name == "TogetherButton":
		for part: String in ["DetailName", "DetailTime"]:
			var piece := _control_rect(part)
			if piece.has_area():
				avoid = avoid.merge(piece)
	var y := avoid.position.y - height - 14.0
	if y < 58.0 or avoid.size.y > screen.y * 0.65:
		y = avoid.end.y + 14.0
	if y + height > screen.y - 74.0:
		y = clampf(avoid.position.y - height - 14.0, 64.0, screen.y - height - 74.0)
	# Nos minijogos o que importa (o Tiro, as pistas, os passos) fica ACIMA da área do gesto:
	# a fala vai embaixo dela quando cabe, para não cobrir o jogo.
	if _minigame() and target.end.y + 14.0 + height <= screen.y - 12.0:
		y = target.end.y + 14.0
	if (active.begins_with("home_") or active in ["place_stove", "bowl"]) and _sheet_open():
		# Com uma folha aberta o balão (e o Pular) ficam acima dela, sem cobrir o texto do cartão.
		var panel := main.get_node("Sheet").get_node("Panel") as Control
		y = clampf(panel.get_global_rect().position.y - height - 8.0, 64.0, y)
	# Com a janela de compra aberta o balão fica acima dela: não cobre o que ela mostra.
	var purchase := PurchaseCard.current()
	if purchase != null:
		y = clampf(purchase.frame.get_global_rect().position.y - height - 8.0, 64.0, y)
	_hint.position = Vector2(clampf(target.get_center().x - width * 0.5, 12.0, screen.x - width - 12.0), y)
	_hint.size = Vector2(width, height)
	return Rect2(_hint.position, _hint.size)


## Sem "Pular" no primeiro dia nem na aba do Tiro: lá é só fazer.
func _place_skip(target: Rect2, bubble_rect: Rect2, screen: Vector2) -> void:
	_skip.visible = int(_shown.day) != 1 and not (str(main.get("_current_screen")) == "pet" and not _sheet_open())
	if not _skip.visible:
		return
	_skip.size = _skip.get_combined_minimum_size()
	var avoid := target
	if active == "wish":
		var wish_card := _control_rect("WishCard")
		if wish_card.has_area():
			avoid = avoid.merge(wish_card)
	var faces := _control_rect("NpcRow")  # rostos de personagem (canto de cima à direita)
	var needs := _care_row_rect()  # a fileira dos cuidados
	var world_pill := _control_rect("MapButton")
	var places_button := _control_rect("PlacesButton")
	var sw := _skip.size.x
	var sh := _skip.size.y
	var right_x := screen.x - sw - 12.0
	var candidates: Array[Vector2] = [
		Vector2(right_x, bubble_rect.position.y - sh - 4.0), Vector2(right_x, bubble_rect.end.y + 4.0),
		Vector2(12.0, bubble_rect.position.y - sh - 4.0), Vector2(12.0, bubble_rect.end.y + 4.0),
		Vector2(right_x, screen.y - 74.0 - sh - 6.0), Vector2(12.0, screen.y - 74.0 - sh - 6.0),
		Vector2(screen.x * 0.5 - sw * 0.5 + 20.0, 108.0), Vector2(right_x, 100.0), Vector2(12.0, 100.0)]
	var texts := _text_rects_under_layer()
	var best := candidates[0]
	var best_hits := 9999
	for spot: Vector2 in candidates:
		var rect := Rect2(Vector2(spot.x, clampf(spot.y, 10.0, screen.y - sh - 12.0)), _skip.size)
		var hits := 0
		for blocked: Rect2 in [target, bubble_rect, avoid, faces, needs, world_pill, places_button]:
			if blocked.has_area() and blocked.grow(2.0).intersects(rect):
				hits += 3
		for text_rect: Rect2 in texts:
			if text_rect.intersects(rect):
				hits += 1
		if hits < best_hits:
			best_hits = hits
			best = rect.position
		if hits == 0:
			break
	_skip.position = Vector2(best.x, clampf(best.y, 10.0, screen.y - sh - 12.0))


func _guide_care(tile: String) -> void:
	var tray := main.find_child("CareTray", true, false)
	if tray != null:
		tray.call("set_guided", tile)


## Retângulos dos textos da folha/painel aberto (o Pular não cobre título, tempo nem nome do cartão apontado).
func _text_rects_under_layer() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	var layer: Control = null
	var sheet := main.get_node("Sheet") as Control
	if sheet.call("is_open"):
		layer = sheet.get_node("%Panel") as Control
	elif FramePanel.current() != null:
		layer = FramePanel.current()
	if layer == null:
		return rects
	for node: Node in layer.find_children("*", "Label", true, false):
		var label := node as Label
		if label.is_visible_in_tree() and label.text.strip_edges() != "":
			rects.append(label.get_global_rect())
	for node: Node in layer.find_children("*", "Button", true, false):
		var button := node as Button
		if button.is_visible_in_tree() and button.get_global_rect().size.x > 20.0:
			rects.append(button.get_global_rect())
	return rects


## A mãozinha faz o gesto do passo.
func _show_gesture(rect: Rect2) -> void:
	var center := rect.get_center()
	var style := str(_shown.steps[step].get("gesture", "tap")) if _shown.has("steps") else "tap"
	match style:
		"plot":
			var plot := _target("@plot", true)
			_guide_hand(center, plot.get_center() if plot.has_area() else center + Vector2(0, -100))
		"feed":
			var head: Rect2 = main.find_child("PetScreen", true, false).call("head_rect")  # solta a comida na cabeça dele
			_guide_hand(center, head.get_center() + Vector2(0, DragGhost.LIFT))
		"throw":
			var pet := main.find_child("PetScreen", true, false)
			_guide_hand(center, Vector2(get_viewport_rect().size.x * 0.5 + 106.0, float(pet.call("head_top")) + 120.0))
		"slide":
			if active == "fetch":
				_guide_hand(center, center + Vector2(18, -60))
			else:
				_guide_hand(center - Vector2(36, 0), center + Vector2(42, 0))
		"up": _guide_hand(center + Vector2(0, 42), center - Vector2(0, 36))
		"scrub":
			var back: Vector2 = (main.find_child("PetScreen", true, false).call("back_rect") as Rect2).get_center()
			_hand.rub(back if str(_shown.steps[step].target) == "@tiro" else center, back)
		_: _hand.tap(center)


func _target(anchor: String, behind: bool = false) -> Rect2:
	if anchor.is_empty():
		return Rect2()
	if anchor.begins_with("@"):
		return _special_target(anchor.trim_prefix("@"), behind)
	var rect := _control_rect(anchor)
	if anchor == "QuantityRow" and rect.has_area():
		var sell := _control_rect("SellSelected")
		if sell.has_area():
			rect = rect.merge(sell)
	return rect


## A fileira dos cuidados ocupa a largura toda: o foco é só o que os botões à vista cobrem.
func _care_row_rect() -> Rect2:
	var row := main.find_child("CareRow", true, false) as Control
	if row == null or not row.is_visible_in_tree():
		return Rect2()
	var rect := Rect2()
	for child: Node in row.get_children():
		var tile := child as Control
		if tile != null and tile.visible:
			rect = tile.get_global_rect() if not rect.has_area() else rect.merge(tile.get_global_rect())
	return rect


func _control_rect(node_name: String, scope: Node = null) -> Rect2:
	if scope == null:
		scope = main
	# Com um minijogo aberto (Cozinhar junto, quintal, truque), só vale o que está DENTRO dele:
	# o que ficou por trás (ex.: o tipo de prato do Inventar) não pode ganhar balão por cima do jogo.
	var game := _minigame_root()
	for node: Node in scope.find_children(node_name, "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or control.is_queued_for_deletion():
			continue
		if game != null and control != game and not game.is_ancestor_of(control):
			continue
		if control is BaseButton and control.disabled and not bool(control.get_meta("guide_ok", false)):
			continue
		var rect := control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)
		var parent := control.get_parent()
		while parent is Control and rect.has_area():
			if parent.clip_contents:
				rect = rect.intersection(parent.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, parent.size))
			parent = parent.get_parent()
		if rect.intersection(get_viewport_rect()).size.y >= 14.0:
			return rect.intersection(get_viewport_rect())
	return Rect2()


func _special_target(id: String, behind: bool) -> Rect2:
	if id in ["plot", "harvest", "coop", "orchard"]:
		if id == "orchard":
			var button := _control_rect("OrchardHarvest")
			if button.has_area():
				return button
		if id == "coop" and GameState.station("chicken_coop").ready_count(GameState.now()) == 0:
			return Rect2()
		if not behind and (_sheet_open() or _minigame()):
			return Rect2()
		var room := main.find_child("World_farm", true, false) as RoomView
		if is_instance_valid(room) and room.is_visible_in_tree():
			return room.week_tutorial_rect(id, behind)
	if id in ["buy_workbench", "buy_warehouse", "buy_cow_barn"]:
		# A placa de compra da bancada, do armazém ou do curral no Sítio (só com o mapa livre).
		if not behind and (_sheet_open() or _minigame() or _selector_open() or _modal_open()):
			return Rect2()
		var farm_room := main.find_child("World_farm", true, false) as RoomView
		if is_instance_valid(farm_room) and farm_room.is_visible_in_tree():
			return farm_room.week_tutorial_rect("buy:" + id.trim_prefix("buy_"))
	if id in ["buy_bed", "buy_stove", "buy_fridge", "buy_chest"]:
		# O "+" do presente (caminha, fogão ou baú) na Casa (só com o Mapa aberto na Casa e sem folha por cima).
		if not behind and (_sheet_open() or _minigame() or _selector_open()):
			return Rect2()
		var house := main.find_child("World_house", true, false) as RoomView
		if is_instance_valid(house) and house.is_visible_in_tree():
			return house.week_tutorial_rect({"buy_bed": "buy:dog_bed", "buy_stove": "buy:stove", "buy_fridge": "buy:fridge", "buy_chest": "buy:chest"}[id])
	if id == "tiro":
		# O Tiro na tela do Tiro (sem folha nem minigame por cima).
		if _sheet_open() or _minigame():
			return Rect2()
		var pet_screen := main.find_child("PetScreen", true, false) as Control
		if is_instance_valid(pet_screen) and pet_screen.is_visible_in_tree():
			var head: Rect2 = pet_screen.call("head_rect")
			return head.merge(pet_screen.call("back_rect"))
	if id == "dig":
		# Montinho do faro no Sítio (só com a tela livre).
		if not behind and (_sheet_open() or _minigame() or _selector_open()):
			return Rect2()
		var field := main.find_child("World_farm", true, false) as RoomView
		if is_instance_valid(field) and field.is_visible_in_tree():
			return field.week_tutorial_rect("dig")
	if id.begins_with("place_"):
		# Lugar de um mundo (portão dos passeios, trilha, pet shop, banco): só com o mapa livre.
		if not behind and (_sheet_open() or _minigame() or _selector_open() or _modal_open()):
			return Rect2()
		for room: Node in get_tree().get_nodes_in_group("room_views"):
			if room is RoomView and room.is_visible_in_tree():
				var spot: Rect2 = room.week_tutorial_rect("place:" + id.trim_prefix("place_"))
				if spot.has_area():
					return spot
		return Rect2()
	if id == "trail":
		# Portãozinho da trilha na Praça (só com a tela livre).
		if not behind and (_sheet_open() or _minigame() or _selector_open()):
			return Rect2()
		var park := main.find_child("World_park", true, false) as RoomView
		if is_instance_valid(park) and park.is_visible_in_tree():
			return park.week_tutorial_rect("trail")
	if id == "dog":
		if not behind and (_sheet_open() or _minigame()):
			return Rect2()
		var dog_room := main.find_child("World_park", true, false) as RoomView
		if is_instance_valid(dog_room) and dog_room.is_visible_in_tree() and not ActionTray.is_open(dog_room):
			return dog_room.week_tutorial_rect("dog")
	if id.begins_with("npc_dog_") and Database.npc_world(id.trim_prefix("npc_")) == "":
		# Amigo visitante da Praça (Fred, Mel, Bolota): não é personagem de mundo, o balão acompanha o `friend_id`.
		if not behind and (_sheet_open() or _minigame()):
			return Rect2()
		var friend_room := main.find_child("World_park", true, false) as RoomView
		if not behind and is_instance_valid(friend_room) and (ActionTray.is_open(friend_room) or _modal_open()):
			return Rect2()
		if is_instance_valid(friend_room) and friend_room.is_visible_in_tree():
			return friend_room.week_tutorial_rect("friend:" + id.trim_prefix("npc_dog_"))
	if id.begins_with("npc_"):
		if not behind and (_sheet_open() or _minigame()):
			return Rect2()
		var npc_id := id.trim_prefix("npc_")
		var npc_room := main.find_child("World_" + Database.npc_world(npc_id), true, false) as RoomView
		if not behind and is_instance_valid(npc_room) and (ActionTray.is_open(npc_room) or _modal_open()):
			return Rect2()  # bandeja ou cartão aberto: a lição espera fechar (nunca fica por cima nem aponta o alvo errado)
		if is_instance_valid(npc_room) and npc_room.is_visible_in_tree():
			return npc_room.week_tutorial_rect("npc:" + npc_id)
	if id in ["ball", "catch"]:
		var yard := YardPlay.current
		if is_instance_valid(yard) and yard.kind == id and yard.result.is_empty():
			return yard.tutorial_rect()
	if id.begins_with("lesson_") or id in ["meal_gesture", "show"]:
		var lesson := TrickLesson.current()
		if lesson != null:
			return lesson.tutorial_rect(id)
	if id == "feed_hens":
		var cook := _control_rect("AnimalAction")
		if not cook.has_area():
			cook = _control_rect("Cook")
		if cook.has_area():
			return cook
		var recipe := _control_rect("Tile_eggs")
		if recipe.has_area():
			return recipe
	if id == "snack":
		for item: String in ["oat_biscuit", "apple_biscuit", "carrot_snack"]:
			var rect := _control_rect("Care_" + item)
			if rect.has_area():
				return rect
	if id == "key_dish":
		var detail := _control_rect("DetailGrowBadge")
		return detail if detail.has_area() else _growth_dish_rect()
	if id == "cart_shop":
		# "À venda" e a lista embaixo dela, até onde a folha mostra (não só o título).
		var header := _control_rect("CartShop")
		var board := _control_rect("CartBoard")
		if header.has_area() and board.has_area() and board.end.y > header.end.y:
			return Rect2(Vector2(board.position.x, header.position.y), Vector2(board.size.x, board.end.y - header.position.y))
		return header
	if id in ["inv_slot", "inv_picker", "inv_cook"]:
		return _invent_target(id)
	return Rect2()


## Com a roda de comidas aberta, o prato à vista que serve para crescer (o da frente primeiro); senão, nada.
func _growth_dish_rect() -> Rect2:
	var menu := main.find_child("FoodMenu", true, false)
	if menu == null or not menu.has_method("front_item"):
		return Rect2()
	var foods := StationTray.growth_foods()
	var items: Array[String] = [str(menu.call("front_item"))]
	for card: Control in menu.call("all_cards"):
		items.append(str(card.get_meta("item", "")))
	for item: String in items:
		var dish := GameState.dish_of_item(item)
		var serves := item in foods
		for row: Dictionary in GameState.growth_info().requirements:
			if not serves and not dish.is_empty() and not bool(row.done) and str(row.type) in ["dishes", "dish_key"]:
				serves = Pantry._serves(row, dish)
		if serves:
			var rect := _control_rect("Care_" + item)
			if rect.has_area():
				return rect
	return Rect2()


## Aula do Inventar: vaga vazia → janelinha (ingredientes, depois Selecionar) → Cozinhar junto.
func _invent_target(id: String) -> Rect2:
	if _minigame():
		return Rect2()
	var view := main.find_child("InventView", true, false) as CookInvent
	if not is_instance_valid(view) or not view.is_visible_in_tree():
		return Rect2()
	var picker := view.picker
	var open := is_instance_valid(picker) and not picker.is_queued_for_deletion()
	if id == "inv_picker":
		if not open:
			return Rect2()
		var select := _control_rect("InvSelect", picker)
		return select if picker.selected != "" and select.has_area() else _control_rect("InvPickerScroll", picker)
	if open:
		return Rect2()
	# Pronto para cozinhar quando a prévia vira um prato (a 3ª vaga da papinha é opcional).
	var ready := CookInvent.card_state() not in ["empty", "incomplete", "blocked"]
	if id == "inv_cook":
		return _control_rect("InvCookButton", view) if ready else Rect2()
	if ready:
		return Rect2()
	var empty := 0
	for i in CookInvent.slot_total():
		if str(CookInvent.slot_items()[i]) == "":
			empty = i
			break
	return _control_rect("InvSlot_%d" % empty, view)


func _can_announce(lesson: Dictionary) -> bool:
	match str(lesson.id):
		"pair": return not GameState.week_routine_pairs().is_empty()
		"soup": return GameState.quest_unlocked("week_bridge")
		_: return true


func _card_closed(skipped: bool, lesson: Dictionary) -> void:
	if skipped or not lesson.has("steps"):
		finish(lesson.id, skipped)
		return
	var data := record(lesson.id)
	data.announced = true
	GameState.week.tutorial[lesson.id] = data
	Events.week_tutorial_changed.emit()


func _skip_current() -> void:
	if active != "":
		_finish_extra(_shown)
		finish(active, true)
		hide()


func _accept_balloon() -> void:
	if _shown.get("sequence", false) and _shown.has("steps"):
		_next_sequence_step()
		return
	finish(active)
	hide()


## Tocar no que uma fala de leitura aponta vale como o "Entendi" (o toque segue para o jogo).
func _input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT or not visible or not _needs_ok():
		return
	if click.pressed:
		_press_at = click.position if _anchor_rect.has_point(click.position) else Vector2.INF
	elif _press_at.is_finite():
		if click.position.distance_to(_press_at) < 12.0:
			_accept_tapped.call_deferred(active, step)
		_press_at = Vector2.INF


func _accept_tapped(id: String, at: int) -> void:
	if active == id and step == at and not record(id).get("done", false):
		_accept_balloon()


func _next_sequence_step() -> void:
	var data := record(active)
	var next := int(data.get("seq", 0)) + 1
	data.seq = next
	GameState.week.tutorial[active] = data
	if next >= _shown.steps.size():
		_finish_extra(_shown)
		finish(active)
	else:
		active = ""  # a próxima passada do `_pick` apresenta o passo seguinte
		_reset_hand()
	hide()
	Events.week_tutorial_changed.emit()
	Events.state_changed.emit()


## Lições que dão um objetivo ao terminar (ou ao pular): o passeio pela Praça e as lições do Para crescer.
func _finish_extra(lesson: Dictionary) -> void:
	match str(lesson.get("finish", "")):
		"park_tour": GameState.finish_park_tour()
		"courage_tour": GameState.finish_courage_tour()
		"growth_tour": GameState.finish_growth_tour()
		"forest_tour": GameState.finish_forest_tour()
		"growth_check": GameState.finish_growth_check()


func _go_from_tip() -> void:
	if _shown.format == "list":
		_accept_balloon()
		Places.go({"growth": true})
	else:
		Places.go(_shown.go)


## Lista de lugares (Para onde vamos?) aberta por cima do mundo.
func _selector_open() -> bool:
	var selector := main.find_child("MapView", true, false) as Control
	return is_instance_valid(selector) and selector.is_visible_in_tree()


func _sheet_open() -> bool:
	return main.get_node("Sheet").call("is_open") or FramePanel.current() != null or MissionTalk.current() != null


## Cartão grande (comemoração, compra) aberto por cima do mundo.
func _modal_open() -> bool:
	return PurchaseCard.current() != null or bool(main.call("_card_open"))


func _minigame() -> bool:
	return CookTogether.current() != null or TrickLesson.current() != null or is_instance_valid(YardPlay.current) or is_instance_valid(LeashWalk.current) or LakeGame.running()


## Trigo plantado e ainda crescendo em algum canteiro.
func _wheat_growing() -> bool:
	for plot: Dictionary in GameState.plots:
		if str(plot.get("crop", "")) == "wheat":
			return true
	return false


## A tela da lagoa está aberta (ela tem a própria ajuda): a lição da pesca espera.
func _fishing_busy() -> bool:
	return LakeGame.running()


func _minigame_root() -> Node:
	if CookTogether.current() != null:
		return CookTogether.current()
	if TrickLesson.current() != null:
		return TrickLesson.current()
	if is_instance_valid(YardPlay.current):
		return YardPlay.current
	if is_instance_valid(LeashWalk.current):
		return LeashWalk.current
	return null


func _resume() -> void:
	var id := str(GameState.week.tutorial.get("resume", ""))
	if id == "" or record(id).get("done", false):
		return
	for lesson: Dictionary in Database.week_tutorials:
		if lesson.id == id and lesson.has("resume"):
			if _action_done(lesson):
				finish(id)
				return
			if id == "garden" and record(id).get("step") == 1:
				main.call("_on_world_requested", "farm", "")
				var room := main.find_child("World_farm", true, false) as RoomView
				var plot := int(record(id).get("plot", 0))
				if is_instance_valid(room):
					room.open_plot_tray.call_deferred(maxi(0, plot), "carrot", true, false)
			elif id == "market" and int(record(id).get("step", 0)) >= 2:
				Places.go({"world": "farm", "place": "shop:week_pumpkin_seed"})
			elif id == "eggs" and int(record(id).get("step", 0)) == 1:
				Places.go({"world": "farm", "place": "chicken_coop"})
			elif id == "invent" and int(record(id).get("step", 0)) >= 1:
				RecipeBookUi.open_kitchen("invent")
			elif id == "cook" and GameState.week.tutorial.has("cooking"):
				var key := str(GameState.week.tutorial.cooking.get("key", ""))
				if key.begins_with("recipe:") or key.begins_with("dish:"):
					RecipeBookUi.open_kitchen("together:" + key)
				else:
					Places.go(lesson.resume)
			elif lesson.resume.get("care") == "feed":
				main.call("show_screen", &"pet")
				Events.care_requested.emit("feed")
			else:
				Places.go(lesson.resume)
			return


static func manual_body(model: Dictionary, refresh: Callable) -> Control:
	var box := UiKit.vbox(8)
	box.name = "WeekTutorialManual"
	var selected := str(model.get("tutorial", ""))
	if selected != "":
		var back := StepCardUi.go_button("Todos os tutoriais", func() -> void:
			model.erase("tutorial")
			model.scroll = 0
			refresh.call())
		box.add_child(back)
		for lesson: Dictionary in Database.week_tutorials:
			if lesson.id != selected:
				continue
			var card := StepCardUi.inner_card(box, "TutorialReview_" + selected)
			card.add_child(StepCardUi.wood(str(lesson.title), 20))
			var text := StepCardUi.wood(str(lesson.text), 17)
			text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			card.add_child(text)
			if selected == "food":
				card.add_child(MealReview.body())  # o desenho do dia de 24 h, o mesmo do "?" da folha Hoje
			break
		return box
	var last := GameState.week_last_chapter()  # um grupo por capítulo da semana (1 a 11) e o "Quando acontecer" (dia 0)
	for lesson: Dictionary in Database.week_tutorials:
		last = maxi(last, int(lesson.day))  # lições tardias (Praça e mata, capítulos 12 em diante) ganham o grupo do capítulo delas
	for day in range(1, last + 2):
		var chapters: Array = Database.progression.get("chapters", [])
		var title := "Quando acontecer"
		if day <= last:
			title = "Capítulo %d" % day
			if day <= chapters.size():
				title += " · " + str(chapters[day - 1].get("name", ""))
		var heading := StepCardUi.wood(title, 18)
		heading.name = "TutorialChapter_%d" % (day if day <= last else 0)
		box.add_child(heading)
		for lesson: Dictionary in Database.week_tutorials:
			if int(lesson.day) != (day if day <= last else 0):
				continue
			var id := str(lesson.id)
			var show_lesson := func() -> void:
				model.tutorial = id
				model.scroll = 0
				refresh.call()
			var button := StepCardUi.go_button(str(lesson.title), show_lesson)
			button.name = "TutorialReview_" + id
			box.add_child(button)
	return box
