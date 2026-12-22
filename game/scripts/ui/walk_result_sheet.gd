class_name WalkResultSheet
extends WelcomeSheet
## Cartão "Voltou do passeio!" (passeio comum e Passear junto) no padrão v2, limpo e direto: a `FrameCard` (moldura `cv_frame` com
## placa e X, do tamanho do conteúdo) com poucos blocos numa coluna centralizada, sem cartões dentro do cartão:
##   1. nome do caminho (pequeno);
##   2. herói: no Passear junto as três patinhas grandes `ResultPaws`/`LeashPaws` (acesas e apagadas); no Deixar, o postal em escala inteira;
##   3. UMA frase `ResultMessage` (subiu de nível, degrau de coragem, caminho novo, amigo, terminou cedo, faltou pouco, "Bom passeio!");
##   4. ganhos `ResultGains`: uma fileira de quadradinhos iguais (moedas `GainCoins`, coragem `CourageGain`, achados `Found_<item>`);
##   5. no máximo uma linha discreta `ResultHint` ("Mais moedas à tarde") ou o botão `StoreBaggage` quando sobrou na sacola;
##   6. ações: `CloseResult` "Oba!" (verde) e `AgainResult` "De novo" (amarelo, ou bloqueado com o motivo); `EnterWorld` quando o
##      passeio termina em outro mundo.
## Pontos, recorde, combo, nível "N de 10" e cuidados moram no menu de passeios e no Para crescer, não aqui. Tudo menos as ações
## rola por dentro (`WalkResultScroll`) quando não cabe. Só monta; nada aqui premia. Raro, lendário e roupa seguem no `ModalCard`.

const SEC_GAP := 10.0                 # vão entre os blocos
const CELL_W := 56.0
const CELL_H := 72.0
const CELL_GAP := 4.0
const DISC := 48.0
const PAW_PX := 64.0
const LevelUi := preload("res://scripts/ui/leash_level_ui.gd")


static func show_for(host_node: Node, result: Dictionary, on_close: Callable, animate: bool = true) -> WalkResultSheet:
	for child: Node in host_node.get_children():
		host_node.remove_child(child)
		child.queue_free()
	var sheet := WalkResultSheet.new()
	sheet.name = "RewardSheet"
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host_node.add_child(sheet)
	sheet._build(host_node, {"result": result, "on_close": on_close, "animate": animate})
	return sheet


# --- Montagem -------------------------------------------------------------------------------------

func _build(host_node: Node, options: Dictionary) -> void:
	host = host_node
	_on_close = options.get("on_close", Callable()) as Callable
	_animate = bool(options.get("animate", true))
	dim = FrameCard.dim(self, close)
	var result: Dictionary = options.get("result", {})
	var leash: Dictionary = result.get("leash", {})
	_width = FrameCard.panel_width()
	var cw := FrameCard.inner_width()
	var avail := FrameCard.max_content()
	var actions := _actions(leash, cw)
	var actions_h := actions.custom_minimum_size.y
	var room := avail - actions_h - SEC_GAP
	var built := _content(result, leash, cw)
	var scrolls := float(built.height) > room + 0.5
	if scrolls:
		(built.node as Node).free()
		built = _content(result, leash, cw - GUTTER)
	var scroll_h := minf(float(built.height), room)
	var total := ceilf(scroll_h + SEC_GAP + actions_h)
	frame = FrameCard.new("Voltou do passeio!", close, true)
	frame.name = "WelcomeFrame"
	add_child(frame)
	frame.fit(total)
	var plaque := frame.find_child("RibbonTitle", true, false)
	if plaque != null:
		plaque.name = "ResultTitle"
	var body := frame.body
	var area := SellUi.scrolled(built.node as Control, cw, scroll_h, scrolls, {"scroll": 0}, "WalkResultScroll", "WalkResultBar", GUTTER)
	body.add_child(area)
	SellUi.place(area, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, scroll_h)
	body.add_child(actions)
	SellUi.place(actions, 0.0, 0.0, 1.0, 0.0, 0.0, scroll_h + SEC_GAP, 0.0, scroll_h + SEC_GAP + actions_h)
	if int(leash.get("level_new", 0)) > 0:
		Haptics.success()
		_confetti()
	resized.connect(layout)
	layout.call_deferred()


## Todos os blocos do cartão numa coluna de largura `w`: {node, height}. Cada bloco leva a altura calculada (a coluna só soma).
func _content(result: Dictionary, leash: Dictionary, w: float) -> Dictionary:
	var parts: Array[Dictionary] = []
	var name_text := str(result.get("name", ""))
	if name_text != "":
		var title := HelpUi._words(name_text, 15, w, "ResultName", false, Palette.WOOD_INK)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		parts.append({"node": title, "height": title.custom_minimum_size.y})
	var cells := _cells(result, leash)
	parts.append(_hero(result, leash, w, cells.size()))
	parts.append(_message(result, leash, w))
	if not cells.is_empty():
		parts.append(_gains(cells, w))
	var left: Dictionary = GameState.walk_state.baggage_left()
	if not left.is_empty():
		parts.append(_leftover(left, w))
	elif not bool(leash.get("coins_full", true)) and int(leash.get("coins", 0)) > 0:
		var hint := HelpUi._words("Mais moedas %s" % _next_period_word(), 14, w, "ResultHint", false, Palette.WOOD_INK)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.modulate = Color(1, 1, 1, 0.8)
		parts.append({"node": hint, "height": hint.custom_minimum_size.y})
	var box := UiKit.vbox(int(SEC_GAP))
	box.name = "ResultBody"
	box.custom_minimum_size.x = w
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	var height := 0.0
	for part in parts:
		var node := part.node as Control
		node.custom_minimum_size.y = maxf(node.custom_minimum_size.y, float(part.height))
		box.add_child(node)
		height += float(part.height)
	height += maxf(0.0, parts.size() - 1.0) * SEC_GAP
	return {"node": box, "height": height}


## Herói: as três patinhas grandes (Passear junto) ou o postal em escala inteira (Deixar). Nunca os dois.
func _hero(result: Dictionary, leash: Dictionary, w: float, cell_count: int) -> Dictionary:
	if not leash.is_empty() and not bool(leash.get("skipped", false)):
		var holder := HBoxContainer.new()
		holder.name = "ResultPaws"
		holder.alignment = BoxContainer.ALIGNMENT_CENTER
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.custom_minimum_size = Vector2(w, PAW_PX)
		var paws := int(leash.get("paws", 1))
		var row := UiKit.hbox(10)
		row.name = "LeashPaws"
		row.set_meta("paws", paws)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(row)
		for i in 3:
			var paw := UiKit.icon(CourageUi.paw_texture(i < paws), int(PAW_PX))
			paw.name = "Paw_%d" % i
			paw.set_meta("earned", i < paws)
			paw.modulate = Color.WHITE if i < paws else Color(1, 1, 1, 0.55)
			paw.custom_minimum_size = Vector2(PAW_PX, PAW_PX)
			row.add_child(paw)
			if i < paws and not Motion.reduced and _animate:
				paw.scale = Vector2.ZERO
				paw.pivot_offset = Vector2(PAW_PX, PAW_PX) * 0.5
				var tween := paw.create_tween()
				tween.tween_interval(0.35 + 0.28 * i)
				tween.tween_property(paw, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return {"node": holder, "height": PAW_PX}
	var texture := WalkResult.postcard_texture(str(result.get("postcard", "")))
	var holder := HBoxContainer.new()
	holder.name = "ResultHero"
	holder.alignment = BoxContainer.ALIGNMENT_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if texture == null:
		return {"node": holder, "height": 0.0}
	# Escala inteira nítida: 2x quando sobra altura (poucos ganhos), senão 1x.
	var factor := 2.0 if cell_count <= 5 else 1.0
	var size := texture.get_size() * factor
	if size.x > w:
		size = texture.get_size()
	var picture := TextureRect.new()
	picture.name = "ResultPostcard"
	picture.texture = texture
	picture.custom_minimum_size = size
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.texture_filter = UiKit.filter_for(texture)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(picture)
	holder.custom_minimum_size = Vector2(w, size.y)
	return {"node": holder, "height": size.y}


## Dados da frase: {text, level, sub}. A primeira que valer; só "subiu" ganha uma segunda linha (o degrau de coragem).
func _message_data(result: Dictionary, leash: Dictionary) -> Dictionary:
	if leash.is_empty():
		return {"text": "Caminho novo!" if bool(result.get("first", false)) else "Bom passeio!"}
	if bool(leash.get("skipped", false)):
		return {"text": "Bom passeio!"}
	var max_level := _max_level()
	var level_new := int(leash.get("level_new", 0))
	var level_up := int(leash.get("level_up", 0))
	var courage_text := "Agora ele é %s!" % GameState.courage_name(level_up) if level_up > 0 else ""
	if level_new > 0:
		var text := "Mestre do caminho!" if level_new >= max_level else "Subiu para o nível %d!" % level_new
		return {"text": text, "level": level_new, "sub": courage_text}
	if courage_text != "":
		return {"text": courage_text}
	if bool(leash.get("first_route", false)):
		return {"text": "Caminho novo!"}
	for friend_id: String in leash.get("greeted", []):
		if GameState.progress.stat("friend_greet:" + friend_id) <= 1:
			return {"text": "Conheceu %s %s!" % [str(GameState.friend_def(friend_id).get("article", "a")), _friend_name(friend_id)]}
	if bool(leash.get("early", false)):
		return {"text": "Terminou cedo: ganhou só uma parte"}
	var after := int(leash.get("level_after", 1))
	if int(leash.get("paws", 1)) < 3 and not bool(leash.get("tutorial", false)) and after < max_level:
		var thresholds: Array = Database.leash.get("game", {}).get("paws", [0.45, 0.75])
		var route := str(leash.get("route", ""))
		if LeashCourse.has_route(route):
			thresholds = LeashCourse.paw_thresholds({"level": int(leash.get("level", 1)), "route": route})
		var need_score := float(thresholds[thresholds.size() - 1]) * float(leash.get("max_score", 0))
		var missing := ceili(need_score - 0.0001 * need_score) - int(leash.get("score", 0))
		if missing > 0 and float(missing) <= 0.15 * need_score:
			return {"text": "Faltou pouco para o nível %d!" % (after + 1)}
		return {"text": "3 patinhas sobem para o nível %d" % (after + 1)}
	return {"text": "Bom passeio!"}


## A frase: centralizada, até 2 linhas; ao subir de nível leva o medalhão ao lado (`LevelUpBanner`).
func _message(result: Dictionary, leash: Dictionary, w: float) -> Dictionary:
	var data := _message_data(result, leash)
	var level := int(data.get("level", 0))
	var column := UiKit.vbox(4)
	column.name = "ResultMessageBox"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var height := 0.0
	var line_w := w
	var row: HBoxContainer = null
	if level > 0:
		row = UiKit.hbox(8)
		row.name = "LevelUpBanner"
		row.set_meta("level", level)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var medal := LevelUi.medal(level, 40.0, "LevelUpMedal")
		medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(medal)
		line_w = minf(w - 48.0, HelpUi._text_w(str(data.text), 18) + 8.0)  # o medalhão e a frase ficam juntos, no meio
		if not Motion.reduced and _animate:
			medal.pivot_offset = Vector2(20.0, 20.0)
			medal.scale = Vector2.ZERO
			var tween := medal.create_tween()
			tween.tween_interval(0.5)
			tween.tween_property(medal, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var message := HelpUi._words(str(data.text), 18, line_w, "ResultMessage", false, Palette.WOOD_INK)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if row != null:
		row.add_child(message)
		column.add_child(row)
		height = maxf(40.0, message.custom_minimum_size.y)
		row.custom_minimum_size.y = height
	else:
		column.add_child(message)
		height = message.custom_minimum_size.y
	var sub := str(data.get("sub", ""))
	if sub != "":
		var second := HelpUi._words(sub, 15, w, "ResultSub", false, Palette.WOOD_INK)
		second.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(second)
		height += 4.0 + second.custom_minimum_size.y
	return {"node": column, "height": height}


## Quadradinhos dos ganhos, na ordem: moedas (com o presente do nível), coragem e achados (com os itens do presente).
func _cells(result: Dictionary, leash: Dictionary) -> Array[Control]:
	var cells: Array[Control] = []
	var live := not leash.is_empty() and not bool(leash.get("skipped", false))
	var coins := int(leash.get("coins", result.get("coins", 0))) if not leash.is_empty() else int(result.get("coins", 0))
	var gift: Dictionary = leash.get("level_gift", {}) if live else {}
	coins += int(gift.get("coins", 0))
	if coins > 0:
		cells.append(_cell("GainCoins", UiKit.ui_icon("coin"), "+%d" % coins, false))
	if live and int(leash.get("courage", 0)) > 0:
		cells.append(_cell("CourageGain", UiKit.ui_icon("find_paw"), "+%d" % int(leash.courage), false))
	# Ossos dourados do percurso de plataforma.
	if live and int(leash.get("bones_total", 0)) > 0:
		cells.append(_cell("BoneGain", load("res://assets/sprites/ui/leash/course/bone.png"), "%d/%d" % [int(leash.get("bones", 0)), int(leash.bones_total)], false))
	var items: Dictionary = (result.get("items", {}) as Dictionary).duplicate()
	for item_id: String in gift.get("items", {}):
		items[item_id] = int(items.get(item_id, 0)) + int(gift.items[item_id])
	var fresh: Array = result.get("new", [])
	for id: String in items:
		cells.append(_cell("Found_" + id, Database.item_icon(id), "×%d" % int(items[id]), id in fresh))
	return cells


## Uma fileira (ou duas) de quadradinhos iguais, centralizada; com mais de 2 linhas, rola por dentro.
func _gains(cells: Array[Control], w: float) -> Dictionary:
	var cols := maxi(1, floori((w + CELL_GAP) / (CELL_W + CELL_GAP)))
	var scrolls := ceili(cells.size() / float(cols)) > 2
	var inner_w := w - (GUTTER if scrolls else 0.0)
	cols = maxi(1, floori((inner_w + CELL_GAP) / (CELL_W + CELL_GAP)))
	var rows := ceili(cells.size() / float(cols))
	var full_h := rows * CELL_H + maxf(0.0, rows - 1.0) * CELL_GAP
	var flow := HFlowContainer.new()
	flow.name = "ResultGains"
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", int(CELL_GAP))
	flow.add_theme_constant_override("v_separation", int(CELL_GAP))
	flow.mouse_filter = Control.MOUSE_FILTER_PASS
	flow.custom_minimum_size = Vector2(inner_w, full_h)
	for cell in cells:
		flow.add_child(cell)
	if not scrolls:
		return {"node": flow, "height": full_h}
	var view_h := 2.0 * CELL_H + CELL_GAP
	var area := SellUi.scrolled(flow, w, view_h, true, {"scroll": 0}, "ResultGainsScroll", "ResultGainsBar", GUTTER)
	return {"node": area, "height": view_h}


## Quadradinho: ícone ~40 px num disco creme e o número embaixo; `is_new` põe o selo "Novo!".
func _cell(node_name: String, icon: Texture2D, text: String, is_new: bool) -> Control:
	var cell := Control.new()
	cell.name = node_name
	cell.custom_minimum_size = Vector2(CELL_W, CELL_H)
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate := FrameCard.disc(icon, DISC, "Plate", false, 40.0)
	cell.add_child(plate)
	SellUi.place(plate, 0.5, -DISC / 2.0, 0.5, DISC / 2.0, 0.0, 0.0, 0.0, DISC)
	var count := StepCardUi.wood(text, 16)
	count.name = "Amount"
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.add_child(count)
	SellUi.place(count, 0.0, 0.0, 1.0, 0.0, 0.0, DISC + 2.0, 0.0, DISC + 24.0)
	if is_new:
		var badge := CookV2.box(cell, "ribbon_new", Rect2(CELL_W - 46.0, -2.0, 46.0, 46.0 * 127.0 / 325.0), 0, 18.0 / 127.0, "NewBadge")
		CookV2.txt(badge, "Novo!", Rect2(8.0, 1.0, 30.0, 14.0), 12, CookV2.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 12, 1, Color(0, 0, 0, 0), 0, "NewText")
	return cell


## Quando o passeio volta a pagar cheio.
func _next_period_word() -> String:
	return {"morning": "à tarde", "afternoon": "à noite"}.get(GameState.leash_period_id(), "de manhã")


static func _max_level() -> int:
	return int(Database.leash.get("game", {}).get("level_rewards", {}).get("max", 10))


## Achados que não couberam: um botão amarelo leva ao depósito (o resto do aviso mora na dica `reason`).
func _leftover(left: Dictionary, w: float) -> Dictionary:
	var total_left := 0
	for amount: int in left.values():
		total_left += amount
	var depot := GameState.walk_baggage_depot()
	var caption := "Liberar espaço · %d na sacola" % total_left
	var go := FrameCard.button(caption, "yellow", w, "StoreBaggage", func() -> void:
		close()
		if depot != "":
			Places.go({"storage": depot})
		else:
			var at := Database.place_with_panel("walks")
			Events.world_requested.emit(str(at[0]), str(at[1])))
	go.set_meta("reason", "Sem espaço: %d ficaram na sacola" % total_left)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := UiKit.vbox(0)
	box.name = "Leftover"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(go)
	return {"node": box, "height": ACTION_H}


## Ações fixas embaixo: "Oba!" (verde) e "De novo" (amarelo, ou bloqueado com o motivo); com mundo novo, "Entrar" e "Depois".
func _actions(leash: Dictionary, cw: float) -> Control:
	var box := UiKit.vbox(8)
	box.name = "ResultActions"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var enter_world := _enter_world(leash)
	var route := str(leash.get("route", ""))
	var again := route != "" and enter_world == "" and not bool(leash.get("tutorial", false)) and not bool(leash.get("skipped", false))
	var rows := 1
	var row := UiKit.hbox(8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)
	if enter_world != "":
		row.add_child(FrameCard.button(_enter_caption(enter_world), "green", 172.0, "EnterWorld", func() -> void:
			close()
			Events.world_requested.emit(enter_world, "")))
		row.add_child(FrameCard.button("Depois", "yellow", 100.0, "CloseResult", close))
	elif again:
		var error := GameState.leash_walk_error(route)
		row.add_child(FrameCard.button("Oba!", "green", 140.0, "CloseResult", close))
		if error == "":
			row.add_child(FrameCard.button("De novo", "yellow", 120.0, "AgainResult", func() -> void:
				close()
				LeashWalk.start(route)))
		else:
			var blocked := FrameCard.locked_button(error, "AgainResult")
			if 140.0 + 8.0 + blocked.custom_minimum_size.x <= cw:
				row.add_child(blocked)
			else:
				blocked.custom_minimum_size.x = minf(blocked.custom_minimum_size.x, cw)
				box.add_child(blocked)
				rows = 2
	else:
		row.add_child(FrameCard.button("Oba!", "green", 168.0, "CloseResult", close))
	box.custom_minimum_size = Vector2(cw, rows * ACTION_H + (rows - 1.0) * 8.0)
	return box



## Faixa dourada: confete leve só ao subir de nível.
func _confetti() -> void:
	if Motion.reduced or not _animate:
		return
	var image := Image.create(5, 7, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var party := CPUParticles2D.new()
	party.name = "LevelConfetti"
	party.texture = ImageTexture.create_from_image(image)
	party.amount = 28
	party.lifetime = 1.4
	party.one_shot = true
	party.explosiveness = 0.95
	party.direction = Vector2(0, -1)
	party.spread = 60.0
	party.gravity = Vector2(0, 320)
	party.initial_velocity_min = 180.0
	party.initial_velocity_max = 320.0
	party.angular_velocity_min = -300.0
	party.angular_velocity_max = 300.0
	var colors := Gradient.new()
	colors.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	colors.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75])
	colors.colors = PackedColorArray([Palette.GO, Palette.HONEY, Palette.SKY, Palette.ALERT])
	party.color_initial_ramp = colors
	add_child(party)
	party.position = Vector2(get_viewport_rect().size.x * 0.5, get_viewport_rect().size.y * 0.5)
	party.emitting = true


## Mundo onde o passeio terminou, se for outro que o atual ("" = fica onde está).
func _enter_world(leash: Dictionary) -> String:
	var target := str(leash.get("end_world", ""))
	if target == "":
		return ""
	var screen := (Engine.get_main_loop() as SceneTree).root.find_child("WorldsScreen", true, false)
	if screen != null and screen.get("current_world") != null and str(screen.get("current_world")) == target and screen.is_visible_in_tree():
		return ""
	return target


func _enter_caption(world_id: String) -> String:
	return {"nature": "Entrar na mata", "park": "Conhecer a Praça"}.get(world_id, "Ir até lá")


static func _friend_name(id: String) -> String:
	return str(Database.friends.get("friends", {}).get(id, {}).get("name", id.capitalize()))
