class_name WeekTutorial
extends TutorialGuide
## Apresenta uma lição de cada vez, no controle que executa a ação do jogo: a frase vai para a faixa do topo (ou para o
## balãozinho, com folha ou painel aberto), a mãozinha mostra o gesto e nada escurece nem bloqueia o toque.
## Não há "Pular" nem "Entendi": a fala de leitura segue sozinha, e a de um gesto dá o lugar de volta ao pedido depois de
## `VOICE_MAX` (a mãozinha fica). O alvo `@ir` é o "Ir" da faixa, só enquanto ela mostra o pedido da própria lição.

## Alvos da fileira de cuidados: quem chama a atenção é o botão pulsando, sem contorno.
const CARE_BUTTONS: Array[String] = ["FoodButton", "Care_sponge", "Care_ball", "SleepButton", "BrushTile"]
const TAB_SCREENS := {"PetTab": "pet", "MapTab": "map", "TasksTab": "tasks", "BagTab": "bag"}

var main: Control
var active := ""
var step := -1
var _shown: Dictionary = {}
var _anchor_rect := Rect2()
var _brought := ""  # último passo que chamou a câmera (`_bring_place`)
var _anchor_name := ""
## O painel de cima neste quadro (`_top_layer`) e o controle que `_control_rect` achou por último.
var _top: Control
var _top_frame := -1
var _seen_node: Control
## Algo já estava aberto quando o balão atual apareceu (não é resposta ao toque da pessoa).
var _open_when_shown := false
## Folga depois que o cuidado termina, antes da próxima lição (o Tiro volta ao descanso).
const CARE_QUIET := 0.6
var _care_quiet := 0.0
## A fala de um passo com gesto fica na faixa no máximo isto (s); depois a linha volta, com o Ir.
const VOICE_MAX := 9.0
## Alvos sem contorno: quem chama é a própria peça (o botão da faixa, o balão dele) e a mãozinha.
const NO_OUTLINE: Array[String] = ["@ir", "GrowBubble"]
var _spoken := 0.0  # há quanto tempo a frase deste passo está na faixa
var _left := 0.0    # quanto falta para a fala de leitura seguir sozinha (só conta com ela à vista)
var _quest := ""    # a missão da lição que se está procurando (o `@ir` só vale para o pedido dela)
var _press_at := Vector2.INF
var _elapsed := 0.0
var _resume_pending := true
var _idle_since: Dictionary = {}
var _box_sign := ""   # como a caixa do Feirante estava e desde quando (a dica só se oferece a quem parou)
var _box_since := 0
var _shown_at := 0    # quando a fala deste passo entrou (um toque na hora não a pula)
var _more: Panel      # "Toque para continuar", nas falas de leitura do Feirante


static func enrolled() -> bool:
	return GameState.week.tutorial.get("arrival", {}).get("done", false)


static func record(id: String) -> Dictionary:
	return GameState.week.tutorial.get(id, {})


## A pessoa tocou no balão do desejo: a lição dele passa ao carinho.
static func note_wish() -> void:
	var data := record("wish")
	data.opened = true
	GameState.week.tutorial["wish"] = data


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
	_build_hint("WeekTutorialHint")
	_hint.show()
	_build_hand(self)
	visibility_changed.connect(_on_visibility_changed)
	hide()


## Saiu de cena: a fala e o botão pulsando saem junto, na hora.
func _on_visibility_changed() -> void:
	if not visible:
		_press_at = Vector2.INF
		_hush(main)
		_quiet_host()
		_guide_care("")


func _process(delta: float) -> void:
	_process_more.call_deferred()
	_elapsed += delta
	# A chegada cuida de si (fala e mãozinha próprias).
	var blocked: bool = is_instance_valid(main.get("_intro")) or bool(main.call("card_waiting" if visible else "story_card_pending")) \
		or AlbumScreen.is_open() or LessonGuide.is_active() or _fishing_busy() \
		or HomePace.holding() or _on_the_way() \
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
	_count_time(delta)


## No meio da viagem entre dois mundos (as nuvens ainda na tela): a lição de lá espera chegar.
func _on_the_way() -> bool:
	return bool((main.get_node("%WorldsScreen") as Control).call("is_traveling"))


## A fala de leitura acaba sozinha; a de um gesto só marca há quanto tempo está na faixa. Aviso na frente, dedo na tela ou
## cartão aberto: o tempo espera.
func _count_time(delta: float) -> void:
	var strip := _strip_of(main)
	var on_strip := _voice_owner == self and strip != null and strip.has_voice() and strip.voice_fits() and strip.is_visible_in_tree()
	if on_strip:
		_spoken += delta
	if _host_reads():
		return  # o Feirante explica no ritmo de quem joga: a fala só passa com um toque
	if not _reading() or not (on_strip or _hint.visible) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return
	_left -= delta
	if _left <= 0.0:
		_accept_balloon()


func _pick() -> void:
	var strip := _strip_of(main)
	if strip != null and strip.waiting_at().is_finite():
		hide()  # o que se colheu está a caminho do pedido: a lição seguinte espera a conta andar
		return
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
			if PetAnimator.home_caring():
				hide()  # fez agora mesmo: a próxima lição espera ele terminar de curtir
				return
			continue
		var quest := str(lesson.get("quest", ""))
		if quest != "" and not GameState.quest_unlocked(quest):
			continue
		if lesson.get("asked", false) and not record(lesson.id).get("asked", false):
			continue  # só quando a pessoa pede (o "?" da caixa)
		if lesson.has("after_quest") and not GameState.progress.claimed_quests.has(str(lesson.after_quest)):
			continue
		if bool(lesson.get("after_prize", false)) and _items_waiting():
			continue  # o petisco ainda está no prêmio da faixa: primeiro o Pegar
		if _purchase_seen(lesson):
			continue
		if lesson.has("idle") and not _idle_ready(lesson):
			continue  # só ajuda quem demora: o gesto já foi ensinado antes
		if str(lesson.format) == "balloon" and (not _strip_free(main) or LessonGuide.is_active() or main.call("notice_blocked") \
				or bool((main.get_node("%WorldsScreen") as Control).call("is_opening_place"))):
			continue  # apresentar uma aba ou as tigelas: só com a tela livre, nunca em cima da aula, de um painel ou do lugar que o Ir vai abrir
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
		var candidate := {} if _on_board() else _locate(lesson)  # a página de Missões já tem a fala e o botão: lição calada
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
	var opened := _sheet_open() or PurchaseCard.current() != null or BuyBalloon.current() != null or SeedBox.current() != null or PlayBox.current() != null
	for room: Node in get_tree().get_nodes_in_group("room_views"):
		if room is RoomView and room.is_visible_in_tree():
			opened = opened or ActionTray.is_open(room)
	return opened or LakeGame.running() or PenScreen.current() != null


## Lição tardia de compra (bancada, armazém, curral): abriu a janela e fechou sem comprar (falta madeira, moedas), acabou.
## Devolve true se a lição terminou agora.
func _purchase_seen(lesson: Dictionary) -> bool:
	if not bool(lesson.get("late", false)) or not lesson.has("upgrade"):
		return false
	var data := record(lesson.id)
	var card := BuyBalloon.current()
	if card != null:
		if card.offer == str(lesson.upgrade):
			data.opened = true
			GameState.week.tutorial[lesson.id] = data
		return false
	if not data.get("opened", false):
		return false
	finish(lesson.id)
	return true


## Painéis, folhas, bandejas e cartões abertos. O que está atrás deles não ganha fala, anel nem mãozinha.
func _open_layers() -> Array[Control]:
	var found: Array[Control] = [BoxGuide.board(get_tree()), FramePanel.current(), MarketStall.current(), PurchaseCard.current(), BuyBalloon.current(), PlayBox.current(), WalkBox.current(), BagPage.overlay(), AlbumBook.current(), NotebookScreen.current(), RecipeBookPanel.current(), CookPanel.current(),
		MissionTalk.current(), PenScreen.current(), main.get_node_or_null("StoryBook") as Control]
	var sheet := main.get_node("Sheet") as Control
	if sheet.call("is_open"):
		found.append(sheet.get_node("%Panel") as Control)
	for room: Node in get_tree().get_nodes_in_group("room_views"):
		if room is RoomView and room.is_visible_in_tree() and ActionTray.is_open(room):
			found.append(ActionTray.current)
	return found.filter(func(layer: Control) -> bool: return is_instance_valid(layer) and layer.is_visible_in_tree() and not layer.is_queued_for_deletion())


## O painel de cima (o que a pessoa está vendo), ou null.
func _top_layer() -> Control:
	if _top_frame == Engine.get_process_frames():
		return _top if is_instance_valid(_top) else null
	_top_frame = Engine.get_process_frames()
	_top = null
	var best := Vector2i(-99999, -1)
	for layer: Control in _open_layers():
		var child: Node = layer
		while child.get_parent() != main and child.get_parent() != null:
			child = child.get_parent()
		var at := Vector2i((child as CanvasItem).z_index if child is CanvasItem else 0, child.get_index())
		if at > best:
			best = at
			_top = layer
	return _top


## O alvo está atrás do que está aberto? A lição só fala do que está DENTRO do painel de cima; senão cala e volta quando
## ele fechar. `node` null = coisa do mapa ou do quarto. O minijogo tem a sua própria regra (`_control_rect`).
func _behind_layer(node: Node) -> bool:
	if _minigame_root() != null:
		return false
	var top := _top_layer()
	return bool(main.call("_card_open")) or (top != null and (node == null or (top != node and not top.is_ancestor_of(node))))


## Primeiro desejo: 0 toque no balão → 1 carinho no Tiro. Depois disso o desejo conta sozinho.
func _locate_wish() -> Dictionary:
	# Dormindo o balão some: sem isto o primeiro desejo ficava parado, sem nada na tela dizendo o que fazer.
	if GameState.dog.sleeping:
		return {"step": 2, "target": "WakeButton"} if _target("WakeButton").has_area() else {}
	if GameState.balloon_wish() == "" or GameState.wish_error() == "":
		return {}
	var told: bool = record("wish").get("opened", false) and GameState.wish_id() == "pet"
	var candidate := {"step": 1, "target": "@tiro"} if told else {"step": 0, "target": "WishBubble"}
	return candidate if _target(str(candidate.target)).has_area() else {}


## Há prêmio com itens esperando o Pegar?
func _items_waiting() -> bool:
	for prize: Dictionary in GameState.prizes_waiting():
		if not (prize.rewards.get("items", {}) as Dictionary).is_empty():
			return true
	return false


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
	_quest = str(lesson.get("quest", ""))
	var stages: Array = lesson.get("steps", [])
	if lesson.id == "garden":
		return _locate_garden()
	if lesson.id == "name" and GameState.progress.stat("yard:ball") > 0:
		return {"step": 2, "target": "YardName"} if _target("YardName").has_area() else {}
	if lesson.get("box", false):
		return _locate_box(lesson)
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
	if lesson.id == "wish":
		return _locate_wish()
	if lesson.id == "wheat_plant" and _wheat_growing() and not _target("@harvest").has_area():
		return {}  # o trigo já está crescendo: sem mão até ficar pronto
	if lesson.get("sequence", false) and not stages.is_empty():
		# Passos em ordem: só o da vez aparece (avança sozinho ou tocando no que ele aponta).
		var seq := int(record(lesson.id).get("seq", 0))
		if seq >= stages.size():
			# A lição encolheu desde que a pessoa parou nela: já leu tudo o que ficou, então acabou.
			_finish_extra(lesson)
			finish(lesson.id)
			return {}
		var next_target := str(stages[seq].target)
		if _target(next_target).has_area():
			return {"step": seq, "target": next_target}
		if next_target.begins_with("@place_"):
			_bring_place(next_target.trim_prefix("@place_"), "%s:%d" % [lesson.id, seq])
		return {}
	if stages.is_empty():
		var anchor := str(lesson.get("anchor", ""))
		return {"step": 0, "target": anchor} if _target(anchor).has_area() else {}
	var tapped: Array = record(lesson.id).get("tapped", [])
	for i in range(stages.size() - 1, -1, -1):
		var target := str(stages[i].target)
		if target in tapped:
			continue  # já tocou ali uma vez: o foco não volta
		if target == "YardName":
			continue
		# Botão de aba cuja tela já está aberta: o passo já foi cumprido, nunca prende o guia (ex.: "Abra a Mochila" com ela aberta).
		if TAB_SCREENS.has(target) and str(main.get("_current_screen")) == str(TAB_SCREENS[target]):
			continue
		if lesson.id == "market" and ((target == "NotebookTab_buy" and not market_sold) or (target in ["Sell_carrot", "SellSelected"] and market_sold)):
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


## A caixa do Feirante: o passo sai do estado dela, não de uma ordem fixa (`BoxGuide`).
func _locate_box(lesson: Dictionary) -> Dictionary:
	var board := BoxGuide.board(get_tree())
	var box := {}
	if board != null:
		box = (board.call("guide_state") as Dictionary).duplicate()
		box.after = GameState.progress.stat("box_closed") > 0
		box.closed = GameState.progress.stat("box_closed")
	box.made = GameState.box_made().size()
	box.tipped = GameState.progress.stat("box_tip") > 0
	var sign := var_to_str(box)
	if sign != _box_sign:
		_box_sign = sign
		_box_since = Time.get_ticks_msec()
	var still := (Time.get_ticks_msec() - _box_since) / 1000.0
	var at := BoxGuide.step_for(lesson, box, record(lesson.id).get("read", []), still,
		func(target: String) -> bool: return _target(target).has_area())
	return {"step": at, "target": str(lesson.steps[at].target)} if at >= 0 else {}


func _box_target(id: String) -> Rect2:
	var board := BoxGuide.board(get_tree())
	if board == null or _minigame():
		return Rect2()
	_seen_node = board
	return Rect2() if _behind_layer(board) else board.call("tutorial_rect", "@" + id)


## A primeira horta: a cenoura, a batata logo em seguida (ela demora mais) e, quando algo ficar pronto, colher.
## Lugar do passo fora da tela (mapa maior que o celular): a câmera desliza até ele, uma vez por passo.
func _bring_place(place: String, key: String) -> void:
	if _brought == key or _sheet_open() or _minigame() or _selector_open() or _modal_open():
		return
	for room: Node in get_tree().get_nodes_in_group("room_views"):
		if room is RoomView and room.is_visible_in_tree() and room.show_place("place:" + place):
			_brought = key
			return


func _locate_garden() -> Dictionary:
	var crop := ""
	if GameState.progress.stat("plant:carrot") == 0:
		crop = "carrot"
	elif GameState.progress.stat("plant:potato") == 0 and range(GameState.plots.size()).any(func(i: int) -> bool: return GameState.plot_status(i) == "empty"):
		crop = "potato"
	var candidate := {"step": 3, "target": "@harvest"}
	if crop != "":
		candidate = {"step": 0, "target": "@plot"} if SeedBox.current() == null else {"step": 1 if crop == "carrot" else 2, "target": "Tile_" + crop}
	return candidate if _target(str(candidate.target)).has_area() else {}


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
		_spoken = 0.0
		_left = reading_seconds(_say())
		_shown_at = Time.get_ticks_msec()
		var data := record(active)
		var new_step := maxi(int(data.get("step", -1)), index)
		if new_step != int(data.get("step", -1)) or GameState.week.tutorial.get("resume", "") != active:
			data.step = new_step
			if active == "garden" and index in [1, 2] and seed_box != null:
				data.plot = seed_box.aim
			GameState.week.tutorial[active] = data
			if lesson.has("resume"):
				GameState.week.tutorial.resume = active
			Events.week_tutorial_changed.emit()
	show()


func _say() -> String:
	if _shown.get("box", false):
		return BoxGuide.fill(str(_shown.steps[step].say))
	return str(_shown.steps[step].say) if _shown.has("steps") else str(_shown.get("say", _shown.text))


## Fala só de leitura: segue sozinha (ou tocando no que ela aponta).
func _reading() -> bool:
	return str(_shown.get("format", "")) == "balloon" or (_shown.has("steps") and str(_shown.steps[step].get("advance", "")) == "tap")


func _layout_week(target: Rect2) -> void:
	var screen := get_viewport_rect().size
	var tile := _anchor_name if _anchor_name in CARE_BUTTONS else ""
	# No quarto (botões de cuidado e pratos da roda) quem chama é a peça e a mãozinha, sem contorno.
	_layout_focus(Rect2() if tile != "" or _box_points() or _anchor_name.begins_with("Care_") or _anchor_name in NO_OUTLINE else target, screen)
	_guide_care(tile)
	if _reading() and _anchor_name in ["@inv_types", "@inv_goods", "@inv_tip"]:
		_show_gesture(target)  # o bilhete é pequeno: a mãozinha mostra de que linha ele fala
	elif _reading() and _shown.format != "balloon":
		_hand.rest()  # leitura: sem gesto para mostrar
	else:
		_show_gesture(target)
	if _shown.has("steps") and bool(_shown.steps[step].get("mute", false)):
		# O próprio botão já diz tudo: só a mãozinha.
		_hush(main)
		_hint.hide()
		_quiet_host()
	elif _strip_free(main):
		_hint.hide()
		_quiet_host()
		if _spoken < VOICE_MAX or _reading():
			_speak(_strip_of(main), str(_shown.get("npc", "lais")), _say())
		else:
			_hush(main)  # já falou o bastante: a faixa volta a mostrar o pedido, com o Ir
	else:
		_hush(main)
		var host := _host_on_screen()
		if host != null and (not _reading() or _shown.get("box", false)):
			_hint.hide()
			if host.has_method("guide_point"):
				host.call("guide_point", _anchor_name)
			host.call("guide_say", _say())  # na banca, na carroça e na bancada quem fala é quem está na cena
			return
		_place_hint(target, screen)


## Na caixa do Feirante a própria peça se mexe, sem contorno em volta (a aba Comprar fica fora da caixa e leva o contorno).
func _box_points() -> bool:
	if Motion.reduced or not _anchor_name.begins_with("@box_") or _anchor_name == "@box_buy":
		return false
	var host := _host_on_screen()
	return host != null and host.has_method("guide_point")


## A tela aberta que já tem alguém falando num balão próprio (banca, carroça, bancada, caixa de sementes): a lição usa essa voz.
func _host_on_screen() -> Control:
	var board := BoxGuide.board(get_tree())
	if board != null and not _behind_layer(board):
		return board
	var kitchen := CookPanel.current() as KitchenPanel
	if kitchen != null and kitchen.from_box and not kitchen.closing:
		return kitchen  # a banca continua aberta por trás dela
	if MarketStall.current() != null:
		return MarketStall.current()
	if SeedBox.current() != null:
		return SeedBox.current()
	var bench := CookPanel.current()
	return bench if bench != null and bench.can_guide() else null


## Fala de leitura dita pelo próprio Feirante, no balão dele.
func _host_reads() -> bool:
	return bool(_shown.get("box", false)) and _host_on_screen() != null


func _quiet_host() -> void:
	var host := _host_on_screen()
	if host != null:
		host.call("guide_hush")


## A página de Missões à vista já tem a fala da pessoa e o botão (Ir, Dar): ali a lição não mostra nada, nem a mãozinha
## (sobre a aba ela encostava nos rostos da bandeja).
func _on_board() -> bool:
	return main.get("_current_screen") == &"tasks" and not _sheet_open() and not _modal_open()


## O balãozinho fica perto do alvo, sem cobri-lo.
func _place_hint(target: Rect2, screen: Vector2) -> void:
	_hint.show()
	var width := minf(280.0, screen.x - 28.0)
	_hint.size.x = width
	var height := _hint.get_combined_minimum_size().y
	var avoid := target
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
		# Com uma folha aberta o balão fica acima dela, sem cobrir o texto do cartão.
		var panel := main.get_node("Sheet").get_node("Panel") as Control
		y = clampf(panel.get_global_rect().position.y - height - 8.0, 64.0, y)
	# Com a janela de compra aberta o balão fica acima dela: não cobre o que ela mostra.
	var purchase := PurchaseCard.current()
	if purchase != null:
		y = clampf(purchase.frame.get_global_rect().position.y - height - 8.0, 64.0, y)
	# Painel de moldura (passeios...): a fala vai no vão entre o topo e a placa, para não cobrir os cartões.
	var framed := FramePanel.current()
	if framed != null and purchase == null:
		y = maxf(Hud.ROW2_TOP - height - 6.0, 58.0)
	# Caixa dos passeios: a fala fica acima do título, no pedaço de Praça que aparece.
	if WalkBox.current() != null and purchase == null:
		y = maxf(WalkBox.current().screen_top() - height - 6.0, 58.0)
	_hint.position = Vector2(clampf(target.get_center().x - width * 0.5, 12.0, screen.x - width - 12.0), y)
	_hint.size = Vector2(width, height)


func _guide_care(tile: String) -> void:
	var tray := main.find_child("CareTray", true, false)
	if tray != null:
		tray.call("set_guided", tile)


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
		"box":
			var place := _target("@box_slot")
			_guide_hand(center, place.get_center() if place.has_area() else center + Vector2(0, -160))
		"up": _guide_hand(center + Vector2(0, 42), center - Vector2(0, 36))
		"scrub":
			var back: Vector2 = (main.find_child("PetScreen", true, false).call("back_rect") as Rect2).get_center()
			_hand.rub(back if str(_shown.steps[step].target) == "@tiro" else center, back)
		_: _hand.tap(rect.position + rect.size * Vector2(0.5, 0.86) if _anchor_name == "@ir" else center)  # embaixo, para não tapar as letras


func _target(anchor: String, behind: bool = false) -> Rect2:
	if anchor.is_empty():
		return Rect2()
	_seen_node = null
	var rect := _special_target(anchor.trim_prefix("@"), behind) if anchor.begins_with("@") else _control_rect(anchor)
	return Rect2() if rect.has_area() and not behind and _seen_node == null and _behind_layer(null) else rect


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
		if game == null and scope == main and _behind_layer(control):
			continue  # há outro com o mesmo nome no painel aberto? É esse que vale
		var rect := control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)
		var parent := control.get_parent()
		while parent is Control and rect.has_area():
			if parent.clip_contents:
				rect = rect.intersection(parent.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, parent.size))
			parent = parent.get_parent()
		if rect.intersection(get_viewport_rect()).size.y >= 14.0:
			_seen_node = control
			return rect.intersection(get_viewport_rect())
	return Rect2()


func _special_target(id: String, behind: bool) -> Rect2:
	if id.begins_with("box_"):
		return _box_target(id)
	if id == "ir":
		var strip := _strip_of(main)
		return strip.go_rect(_quest) if strip != null else Rect2()
	if id in ["plot", "harvest", "coop", "orchard"]:
		if id == "orchard":
			for button_name: String in ["Pick_apple", "Pick_banana", "OrchardHarvest"]:
				var button := _control_rect(button_name)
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
	if id in ["ball", "catch", "run"]:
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
	if id.begins_with("inv_"):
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
			if not serves and not dish.is_empty() and not bool(row.done) and str(row.type) in ["dishes", "dish_types", "dish_key"]:
				serves = Pantry._serves(row, dish)
		if serves:
			var rect := _control_rect("Care_" + item)
			if rect.has_area():
				return rect
	return Rect2()


## Aula do Inventar: um ingrediente da caixa, mais um que combina e, quando o prato sai, o botão Junto.
func _invent_target(id: String) -> Rect2:
	var kitchen := CookPanel.current() as KitchenPanel
	if kitchen == null or not kitchen.visible or _minigame():
		return Rect2()
	_seen_node = kitchen  # o alvo é da tela aberta: não é "algo por trás dela"
	return kitchen.tutorial_rect(id)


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


func _accept_balloon() -> void:
	if _shown.get("box", false):
		var data := record(active)
		var read: Array = data.get("read", [])
		if not step in read:
			read.append(step)
		data.read = read
		GameState.week.tutorial[active] = data
		if _shown.get("once", false) and _all_read(_shown.steps, read):
			finish(active)
		active = ""
		_reset_hand()
		Events.week_tutorial_changed.emit()
		_pick()  # a fala seguinte entra na hora, sem ele voltar à frase de sempre no meio
		return
	if _shown.get("sequence", false) and _shown.has("steps"):
		_next_sequence_step()
		return
	finish(active)
	hide()


func _all_read(stages: Array, read: Array) -> bool:
	return range(stages.size()).all(func(i: int) -> bool: return str(stages[i].get("advance", "")) != "tap" or i in BoxGuide._ints(read))


## Altura da barra de baixo da tela de quem fala (banca ou cozinha).
func _bar_room() -> float:
	var kitchen := CookPanel.current() as KitchenPanel
	if kitchen != null and kitchen.is_visible_in_tree():
		return get_viewport_rect().size.y - (kitchen._bar_box as Control).global_position.y
	var stall := MarketStall.current()
	return get_viewport_rect().size.y - (stall._bar as Control).global_position.y if stall != null else 92.0


## O "?" da caixa continua valendo no meio de uma fala (recomeça a explicação).
func _on_help(at: Vector2) -> bool:
	var button := main.find_child("BoxHelp", true, false) as Control
	return button != null and button.is_visible_in_tree() and button.get_global_rect().has_point(at)


## A pílula "Toque para continuar": aparece depois de um instante, no pé da tela, enquanto o Feirante explica.
func _process_more() -> void:
	var wanted := visible and _reading() and _host_reads() and Time.get_ticks_msec() - _shown_at > 900
	if _more == null:
		if not wanted:
			return
		_more = HomeUi.patch(self, Rect2(0, 0, 196, 32), Color(Palette.WOOD_INK, 0.92), 16)
		_more.name = "BoxTapHint"
		_more.mouse_filter = Control.MOUSE_FILTER_IGNORE
		HomeUi.text(_more, "Toque para continuar", Rect2(0, 0, 196, 31), 16, Palette.WOOD_CREAM)
		_more.pivot_offset = _more.size / 2.0
	_more.visible = wanted
	if wanted:
		var screen := get_viewport_rect().size
		_more.position = Vector2((screen.x - _more.size.x) / 2.0, screen.y - maxf(_bar_room(), 20.0) - 40.0)  # a barra da banca desce na festa; o aviso fica na tela
		_more.scale = Vector2.ONE * (1.0 if Motion.reduced else 1.0 + 0.03 * sin(Time.get_ticks_msec() / 260.0))


## Tocar no que uma fala de leitura aponta já passa para a próxima (o toque segue para o jogo).
func _input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT or not visible or not _reading():
		return
	if click.pressed:
		_press_at = click.position if _anchor_rect.has_point(click.position) or _host_reads() else Vector2.INF
		if _host_reads():
			# Na caixa do Feirante qualquer toque passa a fala, e só isso (nada é jogado sem querer). A barra de baixo segue valendo.
			if click.position.y > get_viewport_rect().size.y - _bar_room() or _on_help(click.position):
				_press_at = Vector2.INF
				return
			get_viewport().set_input_as_handled()
			if Time.get_ticks_msec() - _shown_at < 450:
				_press_at = Vector2.INF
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


## Lições que dão um objetivo ao terminar: o passeio pela Praça e as lições do Para crescer.
func _finish_extra(lesson: Dictionary) -> void:
	match str(lesson.get("finish", "")):
		"park_tour":
			GameState.finish_park_tour()
			var park := main.find_child("World_park", true, false) as RoomView
			if _brought != "" and is_instance_valid(park) and park.is_visible_in_tree():
				park.recenter()  # a câmera foi mostrar a trilha: volta para a praça, onde a Nina chega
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
	return main.get_node("Sheet").call("is_open") or BoxGuide.board(get_tree()) != null or FramePanel.current() != null or WalkBox.current() != null or MarketStall.current() != null or BagPage.overlay() != null or MissionTalk.current() != null


## Cartão grande (comemoração, compra) aberto por cima do mundo.
func _modal_open() -> bool:
	return PurchaseCard.current() != null or BuyBalloon.current() != null or PlayBox.current() != null or bool(main.call("_card_open"))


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
			if id == "garden" and int(record(id).get("step", 0)) in [1, 2]:
				main.call("_on_world_requested", "farm", "")
				var room := main.find_child("World_farm", true, false) as RoomView
				var plot := int(record(id).get("plot", 0))
				if is_instance_valid(room):
					room.open_plot_tray.call_deferred(maxi(0, plot), "potato" if GameState.progress.stat("plant:carrot") > 0 else "carrot", true, false)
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
