class_name WalkResultSheet
extends WelcomeSheet
## Cartão "Voltou do passeio!" (passeio comum e Passear junto) no padrão v2: a `FrameCard` (moldura `cv_frame` com placa e X, do
## tamanho do conteúdo, entre o HUD e a barra de abas) com uma ordem fixa e a mesma pílula em tudo (`FrameCard.pill`):
##   1. cabeçalho (postal pequeno em escala inteira, nome do caminho, "Primeira vez" no Deixar);
##   2. Patinhas `ResultPaws` (três patinhas de 48 px que acendem uma a uma, pontos, recorde e combo) — só no Passear junto;
##   3. Nível `ResultLevel` (subiu: medalhão antigo -> novo, "Nível N!" e o presente; senão o nível atual e o que faltou);
##   4. Ganhos `ResultGains` (moedas, cuidados, coragem), Achados `ResultFinds`, Novidades `ResultNews` (chips pequenos);
##   5. ações: `CloseResult` "Oba!" (verde) e `AgainResult` "De novo" (amarelo, ou bloqueado com o motivo); `EnterWorld` quando o
##      passeio termina em outro mundo.
## Tudo menos as ações rola por dentro (`WalkResultScroll`) quando não cabe; os botões ficam sempre à vista. Só monta; nada aqui premia.
## Raro, lendário e roupa seguem no `ModalCard`. Nós preservados: `RewardSheet`, `WalkResultScroll`, `CloseResult`, `FirstTime`,
## `Found_<item>`, `LeashResult` (cartão das patinhas, hoje `ResultPaws`), `LeashPaws`, `Paw_<n>`, `LevelUpBanner`, `LevelUpTitle`,
## `LevelGift`, `FirstRoute`, `FriendMet_<amigo>`, `EarlyChip`, `CourageGain`, `CourageUsed`, `CourageBar`, `StoreBaggage`, `EnterWorld`.

const POST_SCALE := 0.22               # escala do NinePatch `map_frame` (só `postcard_frame`)
const POST_PAD := Vector4i(24, 26, 24, 16)
const SEC_GAP := 6.0                  # vão entre as seções
const CARD_PX := 12.0                 # folga lateral dos cartões
const CARD_PY := 10.0
const CELL_W := 58.0
const CELL_H := 70.0
const CELL_GAP := 4.0
const PAW_PX := 48.0
const SMALL_H := 34.0                 # chips pequenos (novidades, recorde, combo)
const BIG_H := 40.0                   # pílulas do presente
const GAIN_H := 36.0                  # pílulas dos ganhos
const FLOW_V := 4.0
const FLOW_H := 6.0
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


# --- Medidas e peças ------------------------------------------------------------------------------

## Largura de uma pílula com ícone opcional e texto de `px` (mesma conta de `WelcomeSheet.pill_width`, para qualquer tamanho).
static func _pill_w(text: String, has_icon: bool, px: int) -> float:
	return 12.0 + 14.0 + (38.0 if has_icon else 0.0) + _text_w(text, px)


## Pílula `FrameCard.pill` com a altura pedida (a mesma peça em tudo; só o tamanho muda).
static func _pill(text: String, icon: Texture2D, kind: String, node_name: String, px: int, height: float) -> Control:
	var pill := FrameCard.pill(text, icon, kind, node_name, Callable(), px)
	pill.custom_minimum_size.y = height
	return pill


## Fileira de pílulas que quebra por largura; a altura é calculada daqui (o `FlowContainer` sozinho não sabe antes do layout).
static func _flow(pills: Array[Control], widths: Array[float], width: float, row_h: float, node_name: String) -> Dictionary:
	var flow := HFlowContainer.new()
	flow.name = node_name
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", int(FLOW_H))
	flow.add_theme_constant_override("v_separation", int(FLOW_V))
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rows := 0
	var used := 0.0
	for i in pills.size():
		flow.add_child(pills[i])
		if rows == 0 or used + FLOW_H + widths[i] > width:
			rows += 1
			used = widths[i]
		else:
			used += FLOW_H + widths[i]
	var height := rows * row_h + maxf(0.0, rows - 1.0) * FLOW_V
	flow.custom_minimum_size = Vector2(width, height)
	return {"node": flow, "height": height}


static func _max_level() -> int:
	return int(Database.leash.get("game", {}).get("level_rewards", {}).get("max", 10))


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


## Todas as seções do cartão numa coluna de largura `w`: {node, height}. Cada seção leva a altura calculada (a coluna só soma).
func _content(result: Dictionary, leash: Dictionary, w: float) -> Dictionary:
	var parts: Array[Dictionary] = []
	parts.append(_header(result, leash, w))
	var skipped := bool(leash.get("skipped", false))
	if not leash.is_empty() and not skipped:
		parts.append(_paws_card(leash, w))
		parts.append(_level_card(leash, w))
	var gains := _gains(result, leash, w)
	if not gains.is_empty():
		parts.append(gains)
	var items: Dictionary = result.get("items", {})
	if not items.is_empty():
		parts.append(_finds_card(items, result.get("new", []), w))
	var left: Dictionary = GameState.walk_state.baggage_left()
	if not left.is_empty():
		parts.append(_leftover(left, w))
	var news := _news(leash, w)
	if not news.is_empty():
		parts.append(news)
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


## Cabeçalho: postal pequeno (1x, nítido) numa moldurinha e, ao lado, o nome do caminho (e "Primeira vez" no Deixar).
func _header(result: Dictionary, leash: Dictionary, w: float) -> Dictionary:
	var texture := WalkResult.postcard_texture(str(result.get("postcard", "")))
	var row := UiKit.hbox(10)
	row.name = "ResultHeader"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var left_w := 0.0
	var post_h := 0.0
	if texture != null:
		var size := texture.get_size()
		var card := FrameCard.card("PostcardFrame", false, 4.0, 4.0)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var picture := TextureRect.new()
		picture.name = "ResultPostcard"
		picture.texture = texture
		picture.custom_minimum_size = size
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_SCALE
		picture.texture_filter = UiKit.filter_for(texture)
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(picture)
		row.add_child(card)
		left_w = size.x + 8.0 + 10.0
		post_h = size.y + 8.0
	var name_w := maxf(80.0, w - left_w)
	var column := UiKit.vbox(6)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title := HelpUi._words(str(result.get("name", "")), 18, name_w, "ResultName", false, Palette.WOOD_INK)
	title.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	column.add_child(title)
	var text_h := title.custom_minimum_size.y
	if bool(result.get("first", false)) and leash.is_empty():
		var seal := _pill("Primeira vez", null, "ok", "FirstTime", 14, SMALL_H)
		seal.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		column.add_child(seal)
		text_h += 6.0 + SMALL_H
	if texture == null:
		column.size_flags_horizontal = Control.SIZE_FILL
	row.add_child(column)
	return {"node": row, "height": maxf(post_h, text_h)}


## Patinhas: três patinhas grandes que acendem uma a uma, "N pontos" e, embaixo, recorde (ou o selo de novo recorde) e combo.
func _paws_card(leash: Dictionary, w: float) -> Dictionary:
	var texts: Dictionary = Database.leash.get("texts", {})
	var card := FrameCard.card("ResultPaws", false, CARD_PX, CARD_PY)
	var column := UiKit.vbox(6)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(column)
	var inner := w - CARD_PX * 2.0
	var top := UiKit.hbox(12)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.custom_minimum_size.y = PAW_PX
	column.add_child(top)
	var paws := int(leash.get("paws", 1))
	var row := UiKit.hbox(6)
	row.name = "LeashPaws"
	row.set_meta("paws", paws)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(row)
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
	var score := UiKit.vbox(0)
	score.name = "ResultScoreBox"
	score.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var number := StepCardUi.wood(str(int(leash.get("score", 0))), 24, Palette.WOOD_INK)
	number.name = "ResultScore"
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score.add_child(number)
	var unit := StepCardUi.wood(str(texts.get("result_score", "%d pontos")).replace("%d", "").strip_edges(), 14, Palette.WOOD_INK)
	unit.name = "ResultScoreUnit"
	unit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score.add_child(unit)
	top.add_child(score)
	var pills: Array[Control] = []
	var widths: Array[float] = []
	var tutorial := bool(leash.get("tutorial", false))
	if bool(leash.get("new_record", false)):
		var text := str(texts.get("record", "Novo recorde!"))
		pills.append(_pill(text, UiKit.ui_icon("rare_star"), "gold", "NewRecord", 14, SMALL_H))
		widths.append(_pill_w(text, true, 14))
	elif not tutorial and int(leash.get("record", 0)) > 0:
		var text := "Recorde %d" % int(leash.record)
		pills.append(_pill(text, null, "neutral", "RecordPill", 14, SMALL_H))
		widths.append(_pill_w(text, false, 14))
	if int(leash.get("max_combo", 0)) > 1:
		var text := str(texts.get("result_combo", "Combo ×%d")) % int(leash.max_combo)
		pills.append(_pill(text, null, "neutral", "ComboPill", 14, SMALL_H))
		widths.append(_pill_w(text, false, 14))
	var height := CARD_PY * 2.0 + PAW_PX
	if not pills.is_empty():
		var flow := _flow(pills, widths, inner, SMALL_H, "ResultRecord")
		column.add_child(flow.node)
		height += 6.0 + float(flow.height)
	return {"node": card, "height": height}


## Nível: subiu (medalhão antigo -> novo, "Nível N!" e o presente) ou o nível atual com o que faltou para subir.
func _level_card(leash: Dictionary, w: float) -> Dictionary:
	var texts: Dictionary = Database.leash.get("texts", {})
	var max_level := _max_level()
	var level_new := int(leash.get("level_new", 0))
	var leveled := level_new > 0
	var after := int(leash.get("level_after", 1))
	var master := not leveled and after >= max_level
	var card := FrameCard.card("ResultLevel", leveled or master, CARD_PX, CARD_PY)
	card.set_meta("level", level_new if leveled else after)
	var column := UiKit.vbox(6)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(column)
	var inner := w - CARD_PX * 2.0
	if leveled:
		var banner := UiKit.hbox(8)
		banner.name = "LevelUpBanner"
		banner.set_meta("level", level_new)
		banner.alignment = BoxContainer.ALIGNMENT_CENTER
		banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		banner.custom_minimum_size.y = 48.0
		column.add_child(banner)
		var before := LevelUi.medal(maxi(1, level_new - 1), 34.0, "LevelOldMedal")
		before.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		before.modulate = Color(1, 1, 1, 0.75)
		banner.add_child(before)
		var arrow := UiKit.ctl("arrow", 20, Palette.WOOD_INK)
		arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		banner.add_child(arrow)
		var medal := LevelUi.medal(level_new, 48.0, "LevelUpMedal")
		medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		banner.add_child(medal)
		var title := StepCardUi.wood(str(texts.get("level_banner", "Nível %d")) % level_new + "!", 24, Palette.WOOD_INK)
		title.name = "LevelUpTitle"
		banner.add_child(title)
		if not Motion.reduced and _animate:
			medal.pivot_offset = Vector2(24.0, 24.0)
			medal.scale = Vector2.ZERO
			var tween := medal.create_tween()
			tween.tween_interval(0.5)
			tween.tween_property(medal, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var height := CARD_PY * 2.0 + 48.0
		var gift: Dictionary = leash.get("level_gift", {})
		var pills: Array[Control] = []
		var widths: Array[float] = []
		if int(gift.get("coins", 0)) > 0:
			var text := "+%d" % int(gift.coins)
			pills.append(_pill(text, UiKit.ui_icon("coin"), "gold", "GiftCoins", 18, BIG_H))
			widths.append(_pill_w(text, true, 18))
		for item_id: String in gift.get("items", {}):
			var text := "×%d" % int(gift.items[item_id])
			pills.append(_pill(text, Database.item_icon(item_id), "gold", "GiftItem_" + item_id, 18, BIG_H))
			widths.append(_pill_w(text, true, 18))
		if not pills.is_empty():
			var flow := _flow(pills, widths, inner, BIG_H, "LevelGift")
			column.add_child(flow.node)
			height += 6.0 + float(flow.height)
		if level_new >= max_level:
			var master_label := StepCardUi.wood("Mestre do caminho!", 16, Palette.GO_INK)
			master_label.name = "MasterLabel"
			master_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			master_label.custom_minimum_size.y = 22.0
			column.add_child(master_label)
			height += 6.0 + 22.0
		return {"node": card, "height": height}
	var row := UiKit.hbox(10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(row)
	var medal := LevelUi.medal(after, 44.0, "LevelMedal")
	medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(medal)
	var text_w := inner - 44.0 - 10.0
	var texts_column := UiKit.vbox(2)
	texts_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts_column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(texts_column)
	var title_text := "Mestre do caminho" if master else "Nível %d de %d" % [after, max_level]
	var title := StepCardUi.wood(title_text, 18, Palette.WOOD_INK)
	title.name = "ResultLevelName"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.custom_minimum_size.y = 24.0
	texts_column.add_child(title)
	var line := HelpUi._words(_level_line(leash, master, max_level), 14, text_w, "ResultLevelLine", false, Palette.WOOD_INK)
	texts_column.add_child(line)
	var column_h := 24.0 + 2.0 + line.custom_minimum_size.y
	return {"node": card, "height": CARD_PY * 2.0 + maxf(44.0, column_h)}


## O que dizer quando não subiu de nível: pontos que faltaram, "termine o passeio", treino ou o topo do caminho.
func _level_line(leash: Dictionary, master: bool, max_level: int) -> String:
	if master:
		return "Nível %d de %d: você chegou ao topo" % [max_level, max_level]
	if bool(leash.get("tutorial", false)):
		return "Primeira vez: o nível conta a partir do próximo"
	if bool(leash.get("early", false)):
		return "Termine o passeio para subir"
	if int(leash.get("paws", 1)) < 3:
		var thresholds: Array = Database.leash.get("game", {}).get("paws", [0.45, 0.75])
		var max_score := int(leash.get("max_score", 0))
		var need := ceili(float(thresholds[thresholds.size() - 1]) * float(max_score) - 0.0001 * float(max_score)) - int(leash.get("score", 0))
		if need > 0:
			return "Faltaram %d pontos para 3 patinhas" % need
		return "Faça 3 patinhas para subir"
	return "Passeio do nível %d completo" % int(leash.get("level", 1))


## Ganhos: uma fileira de pílulas iguais (moedas, cuidados, coragem); a régua só aparece quando a coragem mudou de degrau.
func _gains(result: Dictionary, leash: Dictionary, w: float) -> Dictionary:
	var pills: Array[Control] = []
	var widths: Array[float] = []
	var coins := int(leash.get("coins", result.get("coins", 0))) if not leash.is_empty() else int(result.get("coins", 0))
	if coins > 0:
		var text := "+%d" % coins
		pills.append(_pill(text, UiKit.ui_icon("coin"), "gold", "GainCoins", 16, GAIN_H))
		widths.append(_pill_w(text, true, 16))
	var needs: Dictionary = leash.get("needs", result.get("needs", {})) if not leash.is_empty() else result.get("needs", {})
	for need_id: String in needs:
		var amount := int(needs[need_id])
		if amount == 0:
			continue
		var text := "%+d" % amount
		pills.append(_pill(text, Database.need_icon(need_id), "ok" if amount > 0 else "missing", "Gain_" + need_id, 16, GAIN_H))
		widths.append(_pill_w(text, true, 16))
	var level_up := 0
	if not leash.is_empty() and not bool(leash.get("skipped", false)):
		var gained := int(leash.get("courage", 0))
		level_up = int(leash.get("level_up", 0))
		var text := ""
		var node_name := "CourageGain"
		var kind := "ok"
		if level_up > 0:
			text = "Agora ele é %s!" % GameState.courage_name(level_up)
			kind = "gold"
		elif gained > 0:
			text = "+%d coragem" % gained
		else:
			node_name = "CourageUsed"
			text = "Coragem já contou %s" % _period_word()
			kind = "neutral"
		pills.append(_pill(text, UiKit.ui_icon("find_paw"), kind, node_name, 16, GAIN_H))
		widths.append(_pill_w(text, true, 16))
	if pills.is_empty():
		return {}
	var box := UiKit.vbox(6)
	box.name = "ResultGains"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var flow := _flow(pills, widths, w, GAIN_H, "GainChips")
	box.add_child(flow.node)
	var height := float(flow.height)
	if level_up > 0:
		var bar := CourageUi.bar(w - 24.0, int(leash.get("courage_before", -1)))
		var holder := Control.new()
		holder.name = "CourageBarHolder"
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.custom_minimum_size = Vector2(w, CourageUi.height())
		bar.position = Vector2(12.0, 0.0)
		holder.add_child(bar)
		box.add_child(holder)
		height += 6.0 + CourageUi.height()
	return {"node": box, "height": height}


func _period_word() -> String:
	var period := GameState.leash_period_id()
	return {"dawn": "nesta madrugada", "morning": "nesta manhã", "afternoon": "nesta tarde", "night": "nesta noite"}.get(period, "neste período")


## Achados: título pequeno e uma bolinha creme por item, com "×N" embaixo e o selo "Novo!" na primeira vez.
func _finds_card(items: Dictionary, fresh: Array, w: float) -> Dictionary:
	var card := FrameCard.card("ResultFinds", false, CARD_PX, CARD_PY)
	var column := UiKit.vbox(6)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(column)
	var heading := StepCardUi.wood("Achados", 16)
	heading.name = "PanelTitle"
	heading.custom_minimum_size.y = 22.0
	column.add_child(heading)
	var inner := w - CARD_PX * 2.0
	var cols := maxi(1, floori((inner + CELL_GAP) / (CELL_W + CELL_GAP)))
	var rows := ceili(items.size() / float(cols))
	var list_h := rows * CELL_H + maxf(0.0, rows - 1.0) * CELL_GAP
	var flow := HFlowContainer.new()
	flow.name = "Found"
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", int(CELL_GAP))
	flow.add_theme_constant_override("v_separation", int(CELL_GAP))
	flow.mouse_filter = Control.MOUSE_FILTER_PASS
	flow.custom_minimum_size = Vector2(inner, list_h)
	for id: String in items:
		flow.add_child(_found_cell(id, int(items[id]), id in fresh))
	column.add_child(flow)
	return {"node": card, "height": CARD_PY * 2.0 + 22.0 + 6.0 + list_h}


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


## Novidades: chips pequenos numa linha (caminho novo, amigo que conheceu, terminou cedo). Nunca botões grandes.
func _news(leash: Dictionary, w: float) -> Dictionary:
	if leash.is_empty():
		return {}
	var pills: Array[Control] = []
	var widths: Array[float] = []
	if bool(leash.get("early", false)):
		var text := str(Database.leash.get("texts", {}).get("early", "Terminou cedo"))
		pills.append(_pill(text, UiKit.ui_icon("find_paw"), "neutral", "EarlyChip", 14, SMALL_H))
		widths.append(_pill_w(text, true, 14))
	if bool(leash.get("first_route", false)):
		pills.append(_pill("Caminho novo!", UiKit.ui_icon("find_paw"), "gold", "FirstRoute", 14, SMALL_H))
		widths.append(_pill_w("Caminho novo!", true, 14))
	for friend_id: String in leash.get("greeted", []):
		# Na 1ª vez é o encontro ("Conheceu a Pipoca!"); depois, só o cumprimento.
		var first := GameState.progress.stat("friend_greet:" + friend_id) <= 1
		var met := ("Conheceu %s %s!" % [str(GameState.friend_def(friend_id).get("article", "a")), _friend_name(friend_id)]) if first else "Cumprimentou " + _friend_name(friend_id)
		pills.append(_pill(met, _friend_face(friend_id), "ok", "FriendMet_" + friend_id, 14, SMALL_H))
		widths.append(_pill_w(met, true, 14))
	if pills.is_empty():
		return {}
	var flow := _flow(pills, widths, w, SMALL_H, "ResultNews")
	return {"node": flow.node, "height": flow.height}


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


## Rostinho do amigo (retrato pixel de 64) para a pílula; null se não houver arquivo.
static func _friend_face(id: String) -> Texture2D:
	var path := "res://assets/sprites/characters/dog_%s/portrait.png" % id
	return load(path) as Texture2D if ResourceLoader.exists(path) else null
