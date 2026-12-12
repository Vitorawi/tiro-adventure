class_name WalkResultSheet
extends WelcomeSheet
## Cartão "Voltou do passeio!" (passeio comum) no visual "madeira ilustrada", no molde da `WelcomeSheet` (herda a moldura, a
## placa, o X, a entrada e a saída): o postal na moldura de madeira do seletor de mundos (pixel em escala INTEIRA, nítido),
## o nome do caminho, o selo "Primeira vez!", os achados em pratinhos bege com "×N" e "Novo!", os ganhos em chips de madeira
## (negativos em vermelho suave) e UM botão verde ("Oba!"). Os achados já foram guardados sozinhos pelo `GameState`; se algo
## não coube, uma linha com cadeado avisa e um botão amarelo leva até o depósito. Raro, lendário e roupa seguem no ModalCard.
## Só monta; nada aqui premia. Nós preservados: `RewardSheet` (esta folha), `WalkResultScroll`, `CloseResult`, `FirstTime`,
## `Found_<item>`; novos: `ResultPostcard`, `ResultName`, `ResultChips`, `LeftoverNote`, `StoreBaggage` (Liberar espaço).

const POST_SCALE := 0.22               # escala do NinePatch `map_frame`
const POST_PAD := Vector4i(24, 26, 24, 16)  # madeira + folga até o postal (esq, topo, dir, base)
const RES_GAP := 6.0                  # vão entre os blocos da janela (a lista de achados rola; os botões nunca saem da tela)
const CELL_W := 58.0
const CELL_H := 70.0
const CELL_GAP := 4.0
const PAWS_H := 40.0
const GAIN_H := 22.0
const PAW_PX := 34.0
const LEVEL_H := 56.0                 # faixa dourada de "Nível N!" (substitui a linha de pontos e a de "Primeira vez!")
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


## Moldura de madeira + postal no dobro exato (128x80 -> 256x160, NEAREST). Nó `ResultPostcard` é o postal.
static func postcard_frame(texture: Texture2D, node_name: String = "ResultPostcard", factor: float = 2.0) -> Control:
	var frame := Control.new()
	frame.name = "PostcardFrame"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var art := NinePatchRect.new()
	art.name = "Frame"
	art.texture = load(HomeUi.DIR + "map_frame.png") as Texture2D
	art.patch_margin_left = 190
	art.patch_margin_top = 210
	art.patch_margin_right = 190
	art.patch_margin_bottom = 200
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.scale = Vector2.ONE * POST_SCALE
	frame.add_child(art)
	var size := Vector2(128, 80) * factor
	if texture != null:
		size = texture.get_size() * factor
	var outer := size + Vector2(POST_PAD.x + POST_PAD.z, POST_PAD.y + POST_PAD.w)
	frame.custom_minimum_size = outer
	art.size = outer / POST_SCALE
	var picture := TextureRect.new()
	picture.name = node_name
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.texture_filter = UiKit.filter_for(picture.texture)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.position = Vector2(POST_PAD.x, POST_PAD.y)
	picture.size = size
	frame.add_child(picture)
	return frame


static func _pill(text: String, node_name: String) -> Control:
	var pill := FrameCard.pill(text, null, "gold", node_name, Callable(), 16)
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return pill


func _build(host_node: Node, options: Dictionary) -> void:
	host = host_node
	_on_close = options.get("on_close", Callable()) as Callable
	_animate = bool(options.get("animate", true))
	dim = FrameCard.dim(self, close)
	var result: Dictionary = options.get("result", {})
	var items: Dictionary = result.get("items", {})
	var fresh: Array = result.get("new", [])
	var left: Dictionary = GameState.walk_state.baggage_left()
	_width = FrameCard.panel_width()
	var cw := FrameCard.inner_width()
	var avail := FrameCard.max_content()
	var texture := WalkResult.postcard_texture(str(result.get("postcard", "")))
	var factor := 2.0
	var post_size := Vector2.ZERO
	# Ganhos (pílulas v2) e quantas fileiras ocupam.
	var chips: Array[Control] = []
	var widths: Array[float] = []
	if int(result.get("coins", 0)) > 0:
		var text := "+%d" % int(result.coins)
		chips.append(FrameCard.pill(text, UiKit.ui_icon("coin"), "gold", "GainCoins"))
		widths.append(pill_width(text, true))
	var needs: Dictionary = result.get("needs", {})
	for need_id: String in needs:
		var amount := int(needs[need_id])
		var text := "%+d" % amount
		chips.append(FrameCard.pill(text, Database.need_icon(need_id), "ok" if amount > 0 else "missing", "Gain_" + need_id))
		widths.append(pill_width(text, true))
	# Passear junto: selo de caminho novo e quem ele cumprimentou entram junto das pílulas de ganho.
	var leash: Dictionary = result.get("leash", {})
	if not leash.is_empty():
		if bool(leash.get("early", false)):
			var early_text := str(Database.leash.get("texts", {}).get("early", "Terminou cedo"))
			chips.append(FrameCard.pill(early_text, UiKit.ui_icon("find_paw"), "neutral", "EarlyChip"))
			widths.append(pill_width(early_text, true))
		if bool(leash.get("first_route", false)):
			chips.append(FrameCard.pill("Caminho novo!", UiKit.ui_icon("find_paw"), "gold", "FirstRoute"))
			widths.append(pill_width("Caminho novo!", true))
		for friend_id: String in leash.get("greeted", []):
			# Na 1ª vez é o encontro ("Conheceu a Pipoca!"); depois, só o cumprimento.
			var first := GameState.progress.stat("friend_greet:" + friend_id) <= 1
			var met := ("Conheceu %s %s!" % [str(GameState.friend_def(friend_id).get("article", "a")), _friend_name(friend_id)]) if first else "Cumprimentou " + _friend_name(friend_id)
			chips.append(FrameCard.pill(met, _friend_face(friend_id), "ok", "FriendMet_" + friend_id))
			widths.append(pill_width(met, true))
	# Ao subir de nível, a linha da coragem vai para o lado das patinhas (a faixa dourada ocupa o lugar dela).
	var gain_h := 0.0 if int(leash.get("level_new", 0)) > 0 else 4.0 + GAIN_H
	var leash_h := (PAWS_H + gain_h + CourageUi.height() + RES_GAP) if not leash.is_empty() else 0.0
	var enter_world := _enter_world(leash)
	var chip_rows := 0
	var used := 0.0
	for width in widths:
		if chip_rows == 0 or used + 6.0 + width > cw:
			chip_rows += 1
			used = width
		else:
			used += 6.0 + width
	var chips_h := chip_rows * PILL_H + maxf(0.0, chip_rows - 1.0) * 4.0
	var first := bool(result.get("first", false))
	var leveled := int(leash.get("level_new", 0)) > 0
	var up_h := (LEVEL_H + RES_GAP) if leveled else 0.0
	var name_h := 26.0 + (4.0 + 22.0 if first and not leveled else 0.0)
	var leftover_h := 0.0
	if not left.is_empty():
		leftover_h = ACTION_H  # um botão só: o aviso "N ficaram na sacola" mora no texto dele
	var count := items.size()
	var min_panel := HEAD_H + ROW_SEP + CELL_H + 20.0
	for attempt in 2:
		post_size = (texture.get_size() * factor if texture != null else Vector2(128, 80) * factor) + Vector2(POST_PAD.x + POST_PAD.z, POST_PAD.y + POST_PAD.w)
		var base := post_size.y + RES_GAP + name_h + leash_h + up_h + ACTION_H + (RES_GAP + chips_h if not chips.is_empty() else 0.0) + (RES_GAP + leftover_h if leftover_h > 0.0 else 0.0)
		if factor <= 1.0 or count == 0 or base + RES_GAP + min_panel <= avail:
			break
		factor = 1.0  # postal em escala inteira: se o dobro não cabe com o painel de achados, usa o tamanho original
	var fixed := post_size.y + RES_GAP + name_h + leash_h + up_h + RES_GAP + ACTION_H
	if not chips.is_empty():
		fixed += RES_GAP + chips_h
	if leftover_h > 0.0:
		fixed += RES_GAP + leftover_h
	# Cartão de achados: altura natural; se não couber, só ele rola por dentro.
	var cols := maxi(1, floori((cw - CARD_PAD_X * 2.0 - GUTTER) / CELL_W))
	var rows := ceili(count / float(cols))
	var list_h := rows * CELL_H + maxf(0.0, rows - 1.0) * CELL_GAP
	var panel_h := 0.0
	var scrolls := false
	if count > 0:
		panel_h = HEAD_H + ROW_SEP + CARD_PAD_Y * 2.0 + list_h
		var room := avail - fixed - RES_GAP
		if panel_h > room + 0.5:
			scrolls = true
			panel_h = maxf(room, HEAD_H + ROW_SEP + CARD_PAD_Y * 2.0 + CELL_H)
		fixed += RES_GAP + panel_h
	var total := ceilf(fixed)
	frame = FrameCard.new("Voltou do passeio!", close, true)
	frame.name = "WelcomeFrame"
	add_child(frame)
	frame.fit(total)
	var plaque := frame.find_child("RibbonTitle", true, false)
	if plaque != null:
		plaque.name = "ResultTitle"
	var body := frame.body
	var y := 0.0
	var post := postcard_frame(texture, "ResultPostcard", factor)
	body.add_child(post)
	SellUi.place(post, 0.5, -post_size.x / 2.0, 0.5, post_size.x / 2.0, 0.0, y, 0.0, y + post_size.y)
	y += post_size.y + RES_GAP
	var names := UiKit.vbox(4)
	names.name = "ResultNames"
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := StepCardUi.wood(str(result.get("name", "")), 19)
	title.name = "ResultName"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.clip_text = true
	title.custom_minimum_size.y = 26.0
	names.add_child(title)
	if first and not leveled:
		var first_label := StepCardUi.wood("Primeira vez!", 17, Palette.GO_INK)
		first_label.name = "FirstTime"
		first_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		first_label.custom_minimum_size.y = 22.0
		names.add_child(first_label)
	body.add_child(names)
	SellUi.place(names, 0.0, 0.0, 1.0, 0.0, 0.0, y, 0.0, y + name_h)
	y += name_h + RES_GAP
	if leveled:
		if first:
			# "Primeira vez!" vira um seloinho no canto do postal.
			var seal := FrameCard.pill("Primeira vez!", null, "ok", "FirstTime", Callable(), 14)
			seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
			seal.custom_minimum_size.y = 28.0
			body.add_child(seal)
			SellUi.place(seal, 0.5, post_size.x / 2.0 - 112.0, 0.5, post_size.x / 2.0 - 20.0, 0.0, 22.0, 0.0, 50.0)
		var banner := _level_banner(leash)
		body.add_child(banner)
		SellUi.place(banner, 0.0, 0.0, 1.0, 0.0, 0.0, y, 0.0, y + LEVEL_H)
		y += up_h
		Haptics.success()
		_confetti()
	if not leash.is_empty():
		var block := _leash_block(leash, cw)
		body.add_child(block)
		SellUi.place(block, 0.0, 0.0, 1.0, 0.0, 0.0, y, 0.0, y + leash_h - RES_GAP)
		y += leash_h
	if count > 0:
		var panel := _finds_panel(items, fresh, cw, panel_h, list_h, cols, scrolls)
		body.add_child(panel)
		SellUi.place(panel, 0.0, 0.0, 1.0, 0.0, 0.0, y, 0.0, y + panel_h)
		y += panel_h + RES_GAP
	if not chips.is_empty():
		var flow := UiKit.flow(6)
		flow.name = "ResultChips"
		flow.alignment = FlowContainer.ALIGNMENT_CENTER
		flow.add_theme_constant_override("v_separation", 4)
		flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for chip in chips:
			flow.add_child(chip)
		body.add_child(flow)
		SellUi.place(flow, 0.0, 0.0, 1.0, 0.0, 0.0, y, 0.0, y + chips_h)
		y += chips_h + RES_GAP
	if leftover_h > 0.0:
		var box := UiKit.vbox(6)
		box.name = "Leftover"
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var total_left := 0
		for amount: int in left.values():
			total_left += amount
		var depot := GameState.walk_baggage_depot()
		var caption := "Liberar espaço · %d na sacola" % total_left
		var go := FrameCard.button(caption, "yellow", FrameCard.inner_width(), "StoreBaggage", func() -> void:
			close()
			if depot != "":
				Places.go({"storage": depot})
			else:
				var at := Database.place_with_panel("walks")
				Events.world_requested.emit(str(at[0]), str(at[1])))
		go.set_meta("reason", "Sem espaço: %d ficaram na sacola" % total_left)
		go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(go)
		body.add_child(box)
		SellUi.place(box, 0.0, 0.0, 1.0, 0.0, 0.0, y, 0.0, y + leftover_h)
		y += leftover_h + RES_GAP
	if enter_world != "":
		# O passeio terminou em outro mundo: o verde leva até lá (com as nuvens) e o amarelo só fecha.
		var enter := FrameCard.button(_enter_caption(enter_world), "green", 172.0, "EnterWorld", func() -> void:
			close()
			Events.world_requested.emit(enter_world, ""))
		var later := FrameCard.button("Depois", "yellow", 100.0, "CloseResult", close)
		var row_w := enter.custom_minimum_size.x + 8.0 + later.custom_minimum_size.x
		body.add_child(enter)
		body.add_child(later)
		SellUi.place(enter, 0.5, -row_w / 2.0, 0.5, -row_w / 2.0 + enter.custom_minimum_size.x, 0.0, y, 0.0, y + ACTION_H)
		SellUi.place(later, 0.5, row_w / 2.0 - later.custom_minimum_size.x, 0.5, row_w / 2.0, 0.0, y, 0.0, y + ACTION_H)
	else:
		var closing := FrameCard.button("Oba!", "green", 168.0, "CloseResult", close)
		body.add_child(closing)
		SellUi.place(closing, 0.5, -84.0, 0.5, 84.0, 0.0, y, 0.0, y + ACTION_H)
	resized.connect(layout)
	layout.call_deferred()


## Faixa dourada de "Subiu de nível": medalhão novo, "Nível N!" grande e o presente (moedas e achado).
func _level_banner(leash: Dictionary) -> Control:
	var n := int(leash.get("level_new", 0))
	var card := FrameCard.card("LevelUpBanner", true, 10.0, 6.0)
	card.set_meta("level", n)
	var row := UiKit.hbox(8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(row)
	row.add_child(LevelUi.medal(n, 40.0, "LevelUpMedal"))
	var title := StepCardUi.wood(str(Database.leash.get("texts", {}).get("level_banner", "Nível %d")) % n + "!", 24, Palette.WOOD_INK)
	title.name = "LevelUpTitle"
	row.add_child(title)
	var gift: Dictionary = leash.get("level_gift", {})
	var chips := UiKit.hbox(4)
	chips.name = "LevelGift"
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if int(gift.get("coins", 0)) > 0:
		chips.add_child(StepCardUi.wood_chip(UiKit.ui_icon("coin"), "+%d" % int(gift.coins), "gold"))
	for item_id: String in gift.get("items", {}):
		chips.add_child(StepCardUi.wood_chip(Database.item_icon(item_id), "×1", ""))
	row.add_child(chips)
	if not Motion.reduced and _animate:
		card.pivot_offset = Vector2(FrameCard.inner_width() * 0.5, LEVEL_H * 0.5)
		card.scale = Vector2(0.8, 0.8)
		var tween := card.create_tween()
		tween.tween_property(card, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return card


## Confete leve só ao subir de nível.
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


## Rostinho do amigo (retrato pixel de 64) para a pílula; null se não houver arquivo.
static func _friend_face(id: String) -> Texture2D:
	var path := "res://assets/sprites/characters/dog_%s/portrait.png" % id
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## Bloco do Passear junto: patinhas (entram uma a uma), "+N de coragem" e a régua que anima do valor de antes.
func _leash_block(leash: Dictionary, cw: float) -> Control:
	var block := Control.new()
	block.name = "LeashResult"
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paws := int(leash.get("paws", 1))
	var row := UiKit.hbox(6)
	row.name = "LeashPaws"
	row.set_meta("paws", paws)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	block.add_child(row)
	SellUi.place(row, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, PAWS_H)
	for i in 3:
		var paw := UiKit.icon(CourageUi.paw_texture(i < paws), int(PAW_PX))
		paw.name = "Paw_%d" % i
		paw.set_meta("earned", i < paws)
		paw.modulate = Color.WHITE if i < paws else Color(1, 1, 1, 0.7)
		paw.custom_minimum_size = Vector2(PAW_PX, PAW_PX)
		row.add_child(paw)
		if i < paws and not Motion.reduced and _animate:
			paw.scale = Vector2.ZERO
			paw.pivot_offset = Vector2(PAW_PX, PAW_PX) * 0.5
			var tween := paw.create_tween()
			tween.tween_interval(0.35 + 0.28 * i)
			tween.tween_property(paw, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if not bool(leash.get("skipped", false)) and int(leash.get("level_new", 0)) == 0:
		# Linha compacta ao lado das patinhas (não cresce o cartão): pontos, combo e recorde.
		var texts: Dictionary = Database.leash.get("texts", {})
		var line := str(texts.get("result_score", "%d pontos")) % int(leash.score)
		var record_text := ""
		var gold := false
		var max_level := int(Database.leash.get("game", {}).get("level_rewards", {}).get("max", 10))
		if int(leash.get("level_new", 0)) > 0:
			record_text = str(texts.get("level_up", "Subiu para o nível %d!")) % int(leash.level_new)
			gold = true
		elif bool(leash.get("new_record", false)):
			record_text = str(texts.get("record", "Novo recorde!"))
			gold = true
		elif not bool(leash.get("early", false)) and not bool(leash.get("tutorial", false)) and int(leash.get("level_after", 1)) < max_level:
			record_text = str(texts.get("level_hint", "")) if bool(leash.get("level_hint", false)) else str(texts.get("level_next", "3 patinhas para o nível %d")) % (int(leash.get("level_after", 1)) + 1)
		elif int(leash.get("max_combo", 0)) > 1:
			record_text = str(texts.get("result_combo", "Combo ×%d")) % int(leash.max_combo)
		var score_label := StepCardUi.wood(line + ("\n" + record_text if record_text != "" else ""), 12, Palette.GO_INK if gold else Palette.WOOD_INK)
		score_label.name = "ScoreLine"
		score_label.set_meta("record", bool(leash.get("new_record", false)))
		score_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		score_label.custom_minimum_size = Vector2(128.0, PAWS_H)
		score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		score_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		score_label.clip_text = true
		score_label.add_theme_constant_override("line_spacing", -3)
		row.add_child(score_label)
	var gained := int(leash.get("courage", 0))
	var level_up := int(leash.get("level_up", 0))
	var text := ""
	var node_name := "CourageGain"
	if level_up > 0:
		text = "Agora ele é %s!" % GameState.courage_name(level_up)
	elif gained > 0:
		text = "+%d de coragem" % gained
	elif bool(leash.get("skipped", false)):
		node_name = "CourageUsed"
		text = str(Database.leash.get("texts", {}).get("skipped", "Passeio pulado"))
	else:
		node_name = "CourageUsed"
		text = "Coragem já contou %s" % _period_word()
	var label := StepCardUi.wood(text, 17 if gained > 0 or level_up > 0 else 14, Palette.GO_INK if gained > 0 or level_up > 0 else Palette.WOOD_INK)
	label.name = node_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.clip_text = true
	var leveled := int(leash.get("level_new", 0)) > 0
	if leveled:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_child(label)
	else:
		block.add_child(label)
		SellUi.place(label, 0.0, 0.0, 1.0, 0.0, 0.0, PAWS_H + 4.0, 0.0, PAWS_H + 4.0 + GAIN_H)
	var bar := CourageUi.bar(cw - 24.0, int(leash.get("courage_before", -1)))
	bar.position = Vector2(12.0, PAWS_H + (0.0 if leveled else 4.0 + GAIN_H))
	block.add_child(bar)
	return block


func _period_word() -> String:
	var period := GameState.leash_period_id()
	return {"dawn": "nesta madrugada", "morning": "nesta manhã", "afternoon": "nesta tarde", "night": "nesta noite"}.get(period, "neste período")


## Cartão "Achados": uma bolinha creme por item, com "×N" embaixo e o selo "Novo!" na primeira vez.
func _finds_panel(items: Dictionary, fresh: Array, cw: float, height: float, list_h: float, cols: int, scrolls: bool) -> Control:
	var panel := Control.new()
	panel.name = "ResultFinds"
	panel.custom_minimum_size = Vector2(cw, height)
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var heading := StepCardUi.wood("Achados", 16)
	heading.name = "PanelTitle"
	panel.add_child(heading)
	SellUi.place(heading, 0.0, 4.0, 1.0, -4.0, 0.0, 0.0, 0.0, HEAD_H)
	var card := FrameCard.card_panel("FindsCard")
	panel.add_child(card)
	var card_h := height - HEAD_H - ROW_SEP
	SellUi.place(card, 0.0, 0.0, 1.0, 0.0, 0.0, HEAD_H + ROW_SEP, 0.0, height)
	var area_h := card_h - CARD_PAD_Y * 2.0
	var flow := HFlowContainer.new()
	flow.name = "Found"
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", int(CELL_GAP))
	flow.add_theme_constant_override("v_separation", int(CELL_GAP))
	flow.mouse_filter = Control.MOUSE_FILTER_PASS
	flow.custom_minimum_size.x = cols * CELL_W + (cols - 1) * CELL_GAP
	flow.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for id: String in items:
		flow.add_child(_found_cell(id, int(items[id]), id in fresh))
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.add_child(flow)
	var inner_w := cw - CARD_PAD_X * 2.0
	var area := SellUi.scrolled(center, inner_w, area_h if scrolls else list_h, scrolls, {"scroll": 0}, "WalkResultScroll", "WalkResultBar", GUTTER)
	card.add_child(area)
	SellUi.place(area, 0.0, CARD_PAD_X, 0.0, CARD_PAD_X + inner_w, 0.0, CARD_PAD_Y, 0.0, CARD_PAD_Y + (area_h if scrolls else list_h))
	return panel


func _found_cell(id: String, amount: int, is_new: bool) -> Control:
	var cell := Control.new()
	cell.name = "Found_" + id
	cell.custom_minimum_size = Vector2(CELL_W, CELL_H)
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate := FrameCard.disc(Database.item_icon(id), 46.0, "Plate")
	cell.add_child(plate)
	SellUi.place(plate, 0.5, -23.0, 0.5, 23.0, 0.0, 0.0, 0.0, 46.0)
	var count := StepCardUi.wood("×%d" % amount, 16)
	count.name = "Amount"
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.add_child(count)
	SellUi.place(count, 0.0, 0.0, 1.0, 0.0, 0.0, 47.0, 0.0, 69.0)
	if is_new:
		var badge := CookV2.box(cell, "ribbon_new", Rect2(CELL_W - 46.0, -2.0, 46.0, 46.0 * 127.0 / 325.0), 0, 18.0 / 127.0, "NewBadge")
		CookV2.txt(badge, "Novo!", Rect2(8.0, 1.0, 30.0, 14.0), 12, CookV2.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 12, 1, Color(0, 0, 0, 0), 0, "NewText")
	return cell
