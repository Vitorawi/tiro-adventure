class_name WalkMenuUi
extends RefCounted
## Menu "Passeios" e detalhe de cada caminho no visual v2 (a casca `FramePanel`, igual às lojas): lista de cartões `cv_card` que
## rola (`CookLane`) com a régua de coragem, o status do passeio, o parceiro, o treino e UM cartão por caminho (foto com o medalhão
## do nível, barra de 10 níveis, objetivo "3 patinhas → próximo nível" com o presente e as ações). Tocar no cartão abre o detalhe do
## caminho por cima da lista, dentro da mesma moldura: trilha dos 10 níveis, o que muda em cada um, como subir, números e achados.
## Só monta; as regras e os números moram no `GameState` e em `leash.json`.
##
## Nós preservados (o guia e os testes usam): `WalksBoard`/`TrailBoard`, `WalkCard_<id>`, `LeashGo_<id>`, `StartWalk_<id>`,
## `Locked_LeashGo_<id>`, `Locked_StartWalk_<id>`, `LevelMedal_<id>`, `CourageStrip`, `WalkStatus`, `WalkSlot`, `WalkTime`,
## `CancelWalk`, `CollectWalk`, `BaggageChips`/`Baggage_<item>`, `BaggageBlocked`, `GoDepot`, `WalkDiaryButton`, `WalksInfo`,
## `LeashBuddy`/`LeashBuddy_<id>`, `TrainingCard`/`TrainingGo`, `WalkFinds_<id>`/`WalkExclusives`, `LeashRequired_<id>`.
## Novos: `RouteDetail_<id>`, `RouteDetailClose`, `LevelPath`, `Level_<n>`, `LevelInfo`, `LevelHow`, `RouteStats`,
## `LevelTrack_<id>`, `LevelGoal_<id>`, `RouteLeashGo_<id>`, `RouteWalkGo_<id>`.

const LevelUi := preload("res://scripts/ui/leash_level_ui.gd")

const INK := CookV2.INK
const SOFT := CookV2.INK_SOFT
const NONE := Color(0, 0, 0, 0)
const HONEY := Color8(232, 163, 58)
const HONEY_DEEP := Color8(246, 190, 70)
const EDGE := Color8(124, 76, 38)
const TRACK_OFF := Color8(222, 200, 164)
const PHOTO_BACK := Color8(107, 68, 35)
const PHOTO_EDGE := Color8(185, 122, 69)

const PAD := 8.0
const BTN_H := 40.0
const PHOTO := Vector2(96, 60)
const PHOTO_B := 3.0
const TOP_H := 66.0           # foto + moldurinha
const COL_X := 120.0          # coluna do nome (à direita da foto)
const GOAL_H := 34.0
const LEVELS := 10


# --- Entrada ----------------------------------------------------------------------------------------------------------

## O corpo (LiveBox) para o `FramePanel`. `only` = só o cartão desse caminho (a Trilha); `detail` = abre já no detalhe dele.
static func board(only: String = "", detail: String = "") -> Control:
	var model := {"scroll": 0, "detail": detail, "level": 0, "dmodel": {"scroll": 0}}
	var live := SheetBuilder.LiveBox.new(func(box: VBoxContainer) -> void:
		var body := ShopV2.body(box, "WalksBoard" if only == "" else "TrailBoard")
		# O tempo do passeio anda: só refaz a cada segundo enquanto o Tiro está fora e o detalhe fechado.
		box.set_meta("tick_refresh", only == "" and GameState.walk_state.active() and str(model.detail) == "")
		_fill(box, body, model, only))
	ShopV2.mount(live, "WalksScreen" if only == "" else "TrailScreen")
	live.set_meta("frame_left", _info_buttons)
	live.set_meta("sheet_actions", _info_buttons)  # sem a casca (teste isolado) o (i) vai no cabeçalho da folha
	return live


## (i) redondo ao lado da placa: abre o "Como fazer" dos passeios.
static func _info_buttons() -> Array[Control]:
	var info := NpcFace.wood_button("info", func() -> void: TaskHelp.open("stat", "walk"))
	info.name = "WalksInfo"
	info.custom_minimum_size = Vector2(44, 44)
	return [info]


static func _noop() -> void:
	pass


## Abre o menu já no detalhe do caminho (troca o painel aberto, se houver).
static func open_detail(route: String) -> void:
	Events.sheet_requested.emit("Passeios", board("", route))


# --- Plano da lista -------------------------------------------------------------------------------------------------------

static func _plan(only: String, hide_green: bool) -> Dictionary:
	var lists := WalksUi._lists()
	if only != "":
		var ok := GameState.walk_lock_error(only) == ""
		lists = {"open": [only] if ok else [], "closed": [] if ok else [only]}
	var ordered: Array = (lists.open as Array).duplicate()
	if WalksUi.focus_route in ordered:
		ordered.erase(WalksUi.focus_route)
		ordered.push_front(WalksUi.focus_route)
	# O único verde da tela: o caminho pedido; senão o primeiro caminho NOVO onde dá para Passear junto; senão o primeiro em que dá.
	var green_id := ""
	if not ordered.is_empty():
		green_id = str(ordered[0])
		if WalksUi.focus_route == "" or not WalksUi.focus_route in ordered:
			for fresh_only: bool in [true, false]:
				var found := false
				var candidates: Array = ordered.duplicate()
				if fresh_only:
					candidates.reverse()
				for candidate: String in candidates:
					if (Database.walks.walks[candidate].get("leash", {}) as Dictionary).is_empty() or GameState.leash_walk_error(candidate) != "":
						continue
					if fresh_only and GameState.progress.stat("leash_walk:" + candidate) > 0:
						continue
					green_id = candidate
					found = true
					break
				if found:
					break
	return {"ordered": ordered, "closed": lists.closed, "green": "" if hide_green else green_id}


static func _fill(box: Control, body: Control, model: Dictionary, only: String) -> void:
	var cw := body.size.x - ShopV2.SIDE * 2.0
	var rect := Rect2(ShopV2.SIDE, 2.0, cw, body.size.y - 2.0 - 10.0)
	var detail := str(model.detail)
	if detail != "" and (not Database.walks.walks.has(detail) or GameState.walk_lock_error(detail) != ""):
		model.detail = ""
		detail = ""
	var plan := _plan(only, detail != "")
	var live := box as SheetBuilder.LiveBox
	var refresh := func() -> void: live.refresh()
	var open := func(id: String) -> void:
		model.detail = id
		model.level = 0
		model.dmodel = {"scroll": 0}
		live.set_meta("tick_refresh", false)
		refresh.call()
	var list := ShopV2.lane(body, rect, 64.0, "Walks", model)
	var w := ShopV2.lane_width(rect.size.x)
	var holder := ShopV2.plain(list.content, "WalksList", Rect2(4, 4, w, 10))
	var y := 0.0
	if only == "":
		y += _courage(holder, y, w) + ShopV2.CARD_GAP
	if only == "":
		if GameState.walk_ready():
			y += _status_baggage(holder, y, w) + ShopV2.CARD_GAP
		elif GameState.walk_state.active():
			y += _status_active(holder, y, w) + ShopV2.CARD_GAP
		var buddy := _buddy(holder, y, w)
		if buddy > 0.0:
			y += buddy + ShopV2.CARD_GAP
		if GameState.leash_training_done() and not (plan.ordered as Array).is_empty():
			y += _training(holder, y, w) + ShopV2.CARD_GAP
	for id: String in plan.ordered:
		y += _walk_card(holder, id, y, w, false, str(plan.green) == id, open.bind(id)) + ShopV2.CARD_GAP
	for id: String in plan.closed:
		y += _walk_card(holder, id, y, w, true, false, open.bind(id)) + ShopV2.CARD_GAP
	if only == "":
		var foot := _footer(holder, y, w)
		if foot > 0.0:
			y += foot + ShopV2.CARD_GAP
	holder.size.y = y
	ShopV2.finish_lane(list, y + 8.0, model)
	if detail != "":
		_detail(body, model, detail, refresh)


# --- Peças pequenas -------------------------------------------------------------------------------------------------------

## Pílula `cv_pill_*` com ícone (16 px) e texto, da largura que o texto pede; devolve o nó (`size.x` = largura).
static func chip(parent: Node, pos: Vector2, icon: Texture2D, text: String, tone: String = "neutral", node_name: String = "Chip", px: int = 12, h: float = 24.0, extra: float = 0.0) -> Control:
	var tw := CookPanel.text_width(text, px) + 1.0
	var icon_w := 16.0 if icon != null else 0.0
	var w := ceilf(10.0 + (icon_w + 4.0 if icon != null else 0.0) + tw + extra + 10.0)
	var piece: String = {"have": "pill_ok", "missing": "pill_missing", "gold": "pill_gold"}.get(tone, "pill_neutral")
	var holder := ShopV2.plain(parent, node_name, Rect2(pos, Vector2(w, h)))
	CookV2.box(holder, piece, Rect2(Vector2.ZERO, holder.size), 38, h / 77.0, "Art")
	var x := 10.0
	if icon != null:
		CookV2.picture(holder, icon, Vector2(x + 8.0, h / 2.0), Vector2(16, 16), "Icon")
		x += 20.0
	var color: Color = CookV2.WHITE if tone in ["have", "missing"] else INK
	var outline: Color = Color(0.1, 0.25, 0.1, 1.0) if tone == "have" else (Color(0.45, 0.1, 0.05, 1.0) if tone == "missing" else NONE)
	CookV2.txt(holder, text, Rect2(x, 0, tw + 2.0, h), px, color, HORIZONTAL_ALIGNMENT_LEFT, 12, 1, outline, 2 if outline.a > 0.0 else 0, "Text")
	return holder


static func clock_icon() -> Texture2D:
	return load(HomeUi.DIR + "station_clock.png") as Texture2D


## Foto do caminho numa moldurinha de madeira (escala uniforme; pixel em escala inteira fica nítido).
static func photo(parent: Node, pos: Vector2, path: String, size: Vector2, node_name: String = "Photo") -> Control:
	var holder := ShopV2.plain(parent, node_name, Rect2(pos, size + Vector2.ONE * PHOTO_B * 2.0))
	var back := Panel.new()
	back.name = "Back"
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = PHOTO_BACK
	style.border_color = PHOTO_EDGE
	style.set_border_width_all(int(PHOTO_B))
	style.set_corner_radius_all(7)
	back.add_theme_stylebox_override("panel", style)
	back.size = holder.size
	holder.add_child(back)
	var picture := TextureRect.new()
	picture.name = "Postcard"
	picture.texture = WalkResult.postcard_texture(path)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if size.x >= 128.0 else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.position = Vector2.ONE * PHOTO_B
	picture.size = size
	holder.add_child(picture)
	return holder


## Três patinhas (`lit` acesas, as outras só o contorno) lado a lado; meta `paws`.
static func paws(parent: Node, pos: Vector2, lit: int, px: float, node_name: String = "Paws", gap: float = 2.0) -> Control:
	var row := ShopV2.plain(parent, node_name, Rect2(pos, Vector2(3.0 * px + 2.0 * gap, px)))
	row.set_meta("paws", lit)
	for i in 3:
		CookV2.picture(row, CourageUi.paw_texture(i < lit), Vector2(i * (px + gap) + px / 2.0, px / 2.0), Vector2(px, px), "Paw_%d" % i, 1.0 if i < lit else 0.8)
	return row


## Barra de 10 segmentos: feitos em mel, o atual mais forte e pulsando, os futuros apagados.
static func level_track(parent: Node, rect: Rect2, level: int, node_name: String) -> Control:
	var holder := ShopV2.plain(parent, node_name, rect)
	holder.set_meta("level", level)
	var gap := 2.0
	var seg := (rect.size.x - gap * float(LEVELS - 1)) / float(LEVELS)
	var max_level := LEVELS
	for n in range(1, max_level + 1):
		var cell := Panel.new()
		cell.name = "Seg_%d" % n
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(3)
		var state := "done" if n < level else ("current" if n == level else "next")
		match state:
			"done":
				style.bg_color = HONEY
			"current":
				style.bg_color = HONEY_DEEP
				style.border_color = EDGE
				style.set_border_width_all(2)
			_:
				style.bg_color = TRACK_OFF
		cell.add_theme_stylebox_override("panel", style)
		cell.set_meta("state", state)
		cell.position = Vector2((n - 1) * (seg + gap), 0)
		cell.size = Vector2(seg, rect.size.y)
		holder.add_child(cell)
		if state == "current":
			cell.pivot_offset = cell.size / 2.0
			Motion.pulse(cell)
	return holder


## Texto de uma linha/duas para o botão (testes leem `Button.text`); o desenho vem do `Text` da peça.
static func _texted(button: Button, caption: String) -> Button:
	button.text = caption
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color", "font_outline_color"]:
		button.add_theme_color_override(key, NONE)
	button.add_theme_constant_override("outline_size", 0)
	return button


## Botão da linha de ações: verde (o único da tela) ou amarelo; `reason` ≠ "" vira o botão bloqueado com cadeado e motivo.
static func button(parent: Node, node_name: String, caption: String, rect: Rect2, action: Callable, primary: bool, in_lane: bool, reason: String = "", icon: Texture2D = null) -> Button:
	var result: Button
	if reason != "":
		result = ShopV2.green(parent, node_name, caption, rect, action, reason, icon)
		if in_lane:
			result.mouse_filter = Control.MOUSE_FILTER_IGNORE
			result.set_meta("on_tap", action)
	elif primary:
		result = ShopV2.green(parent, node_name, caption, rect, action)
		result.set_meta("wood_primary", true)
		if in_lane:
			result.mouse_filter = Control.MOUSE_FILTER_IGNORE
			result.set_meta("on_tap", action)
	else:
		result = ShopV2.yellow(parent, node_name, caption, rect, action, false, in_lane)
	return _texted(result, caption)


## Rótulo comum de uma linha (nome dado, até `lines` linhas).
static func lbl(parent: Node, value: String, rect: Rect2, px: int, node_name: String, color: Color = INK, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, lines: int = 1, min_px: int = 12) -> Label:
	return ShopV2.label(parent, value, rect, px, node_name, color, align, lines, min_px)


# --- Régua de coragem, status, parceiro, treino ---------------------------------------------------------------------------------

static func _courage(parent: Control, y: float, w: float) -> float:
	var holder := ShopV2.plain(parent, "CourageStrip", Rect2(0, y, w, CourageUi.height() + 4.0))
	var bar := CourageUi.bar(w - 8.0)
	bar.position = Vector2(4.0, 2.0)
	holder.add_child(bar)
	return holder.size.y


static func _status_active(parent: Control, y: float, w: float) -> float:
	var entry: Dictionary = GameState.walk_state.current
	var id := str(entry.id)
	var remaining := GameState.walk_remaining()
	var seconds := maxf(1.0, float(entry.ready_at) - float(entry.started_at))
	var h := 120.0
	var card := ShopV2.plain(parent, "WalkStatus", Rect2(0, y, w, h))
	ShopV2.card_art(card, Rect2(0, 0, w, h), true)
	photo(card, Vector2(PAD, PAD), GameState.walk_postcard(id), Vector2(72, 45))
	var x := PAD + 76.0 + 10.0 + 2.0
	lbl(card, str(GameState.walk_def(id).get("name", "")), Rect2(x, PAD - 2.0, w - x - PAD, 22), 16, "WalkName", INK, HORIZONTAL_ALIGNMENT_LEFT, 1, 13)
	var slot := ShopV2.plain(card, "WalkSlot", Rect2(x, 32, 36, 36))
	var ring := RingProgress.new()
	ring.thickness = 4.0
	ring.color = HONEY
	ring.track = TRACK_OFF
	ring.progress = clampf(1.0 - remaining / seconds, 0.0, 1.0)
	ring.size = Vector2(36, 36)
	slot.add_child(ring)
	CookV2.picture(slot, clock_icon(), Vector2(18, 18), Vector2(18, 18), "Clock")
	lbl(card, TimeText.short(remaining), Rect2(x + 44.0, 32, w - x - 44.0 - PAD, 36), 20, "WalkTime", INK, HORIZONTAL_ALIGNMENT_LEFT, 1, 16)
	var armed := GameState.now() < WalksUi._armed_until()
	var holder_ref: Array[Button] = []
	var press := func() -> void:
		if GameState.now() < WalksUi._armed_until():
			WalksUi._arm(0.0)
			GameState.cancel_walk()
			Events.toast_requested.emit("Tiro voltou para casa")
		else:
			WalksUi._arm(GameState.now() + 4.0)
			var call_back_now := holder_ref[0]
			var caption := call_back_now.find_child("Text", true, false) as Label
			if caption != null:
				caption.text = "Toque de novo"
			call_back_now.text = "Toque de novo"
			Events.toast_requested.emit("Sem prêmio se voltar agora. Toque de novo.")
	holder_ref.append(button(card, "CancelWalk", "Toque de novo" if armed else "Chamar de volta", Rect2(PAD, 72, w - PAD * 2.0, BTN_H), press, false, true))
	return h


## O Tiro já voltou: a bagagem espera (o que não cabe fica seguro; entra sozinho quando houver espaço).
static func _status_baggage(parent: Control, y: float, w: float) -> float:
	var view := GameState.walk_result_view()
	var left: Dictionary = GameState.walk_state.baggage_left()
	var error := GameState.walk_baggage_error()
	var hint := GameState.walk_baggage_hint() if error == "" else ""
	var depot := GameState.walk_baggage_depot() if error != "" else ""
	var inner := w - PAD * 2.0
	# Fichas dos achados em linhas (largura pelo texto).
	var rows: Array = [[]]
	var row_w := 0.0
	var specs: Array[Dictionary] = []
	for item_id: String in left:
		var label := "×%d" % int(left[item_id])
		var cw := ceilf(10.0 + 20.0 + CookPanel.text_width(label, 12) + 1.0 + 10.0)
		specs.append({"id": item_id, "label": label, "w": cw})
	var line := 0
	for spec: Dictionary in specs:
		if row_w > 0.0 and row_w + 4.0 + float(spec.w) > inner:
			rows.append([])
			line += 1
			row_w = 0.0
		(rows[line] as Array).append(spec)
		row_w += float(spec.w) + (4.0 if row_w > 0.0 else 0.0)
	var chips_h := rows.size() * 24.0 + (rows.size() - 1) * 4.0
	var h := PAD + 49.0 + 6.0 + chips_h + 6.0 + BTN_H
	if error == "" and hint != "":
		h += 6.0 + 16.0
	if error != "" and depot != "":
		h += 6.0 + BTN_H
	h += PAD
	var card := ShopV2.plain(parent, "WalkStatus", Rect2(0, y, w, h))
	ShopV2.card_art(card, Rect2(0, 0, w, h), true)
	photo(card, Vector2(PAD, PAD), str(view.get("postcard", "")), Vector2(72, 45))
	var x := PAD + 76.0 + 10.0 + 2.0
	lbl(card, str(view.get("name", "")), Rect2(x, PAD - 2.0, w - x - PAD, 22), 16, "WalkName", INK, HORIZONTAL_ALIGNMENT_LEFT, 1, 13)
	var slot := ShopV2.plain(card, "WalkSlot", Rect2(x, 34, 10, 24))
	var done := chip(slot, Vector2.ZERO, UiKit.ui_icon("action_walk"), "Voltou!", "have", "Done")
	slot.size = done.size
	var cy := PAD + 49.0 + 6.0
	var strip := ShopV2.plain(card, "BaggageChips", Rect2(PAD, cy, inner, chips_h))
	for r in rows.size():
		var cx := 0.0
		for spec: Dictionary in rows[r]:
			var one := chip(strip, Vector2(cx, r * 28.0), Database.item_icon(str(spec.id)), str(spec.label), "neutral", "Baggage_" + str(spec.id))
			cx += one.size.x + 4.0
	cy += chips_h + 6.0
	if error == "":
		var store := button(card, "CollectWalk", "Guardar achados", Rect2(PAD, cy, inner, BTN_H), func() -> void: GameState.claim_walk_baggage(), true, true)
		store.name = "CollectWalk"
		if hint != "":
			lbl(card, hint, Rect2(PAD, cy + BTN_H + 4.0, inner, 18), 12, "BaggageHint", SOFT, HORIZONTAL_ALIGNMENT_CENTER, 1, 12)
	else:
		var lock := button(card, "BaggageBlocked", error, Rect2(PAD, cy, inner, BTN_H), func() -> void: Events.toast_requested.emit(error), false, true, error)
		lock.name = "BaggageBlocked"
		if depot != "":
			var data: Dictionary = Database.progression.storage[depot]
			var go := button(card, "GoDepot", "Abrir " + GameState.storage_name(depot), Rect2(PAD, cy + BTN_H + 6.0, inner, BTN_H), func() -> void:
				Events.sheet_close_requested.emit()
				Events.world_requested.emit(str(data.get("world", "house")), str(data.get("place", ""))), false, true)
			go.name = "GoDepot"
	return h


## Treino na coleira para repetir quando quiser: sem energia, sem prêmio, impossível perder.
static func _training(parent: Control, y: float, w: float) -> float:
	var h := 68.0
	var card := ShopV2.plain(parent, "TrainingCard", Rect2(0, y, w, h))
	ShopV2.card_art(card, Rect2(0, 0, w, h), false)
	var btn_w := 100.0
	lbl(card, str(Database.leash.get("training", {}).get("head", "Treino")) + " na coleira", Rect2(PAD + 2.0, 6, w - btn_w - PAD * 3.0, 22), 16, "TrainingTitle", INK, HORIZONTAL_ALIGNMENT_LEFT, 1, 13)
	lbl(card, "Pular, agachar e pulo duplo. Sem energia.", Rect2(PAD + 2.0, 28, w - btn_w - PAD * 3.0, 34), 12, "TrainingNote", SOFT, HORIZONTAL_ALIGNMENT_LEFT, 2, 12)
	button(card, "TrainingGo", "Treinar", Rect2(w - btn_w - PAD, (h - BTN_H) / 2.0, btn_w, BTN_H), func() -> void: LeashWalk.start_training(), false, true)
	return h


## Parceiro do passeio (degrau 4): rostos dos amigos; o escolhido leva o contorno dourado e o efeito vem escrito.
static func _buddy(parent: Control, y: float, w: float) -> float:
	var ids := GameState.leash_buddies()
	if ids.is_empty():
		return 0.0
	var chosen := WalksUi.chosen_buddy()
	var h := 48.0 + 4.0 + 18.0
	var box := ShopV2.plain(parent, "LeashBuddy", Rect2(0, y, w, h))
	box.set_meta("chosen", chosen)
	var widths: Array[float] = [68.0]
	for i in ids.size():
		widths.append(48.0)
	var total := 0.0
	for width in widths:
		total += width
	total += 6.0 * float(widths.size() - 1)
	var x := (w - total) / 2.0
	for index in widths.size():
		var friend := "" if index == 0 else ids[index - 1]
		var selected := chosen == friend
		var rect := Rect2(x, 0, widths[index], 48)
		var node_name := "LeashBuddy_none" if friend == "" else "LeashBuddy_" + friend
		var pick := func() -> void: WalksUi.choose_buddy(friend if chosen != friend else "")
		var face_button := ShopV2.tap(box, node_name, rect, pick, true)
		face_button.set_meta("selected", selected)
		_texted(face_button, "Sozinho" if friend == "" else "")
		var face := face_button.get_node("Face") as Control
		CookV2.box(face, "card_on" if selected else "card", Rect2(Vector2.ZERO, rect.size), 40, 0.3, "Art")
		if selected:
			ShopV2.plain(face, "BuddyRing", Rect2(Vector2.ZERO, rect.size))
		if friend == "":
			lbl(face, "Sozinho", Rect2(2, 0, rect.size.x - 4.0, rect.size.y), 14, "Caption", INK, HORIZONTAL_ALIGNMENT_CENTER, 1, 12)
		else:
			var portrait := CookV2.picture(face, load(str(GameState.friend_def(friend).portrait)) as Texture2D, rect.size / 2.0, Vector2(38, 38), "Portrait")
			portrait.texture_filter = UiKit.filter_for(portrait.texture)
		x += rect.size.x + 6.0
	var line := GameState.leash_buddy_text(chosen) if chosen != "" else "Escolha quem vai junto"
	lbl(box, line, Rect2(0, 52, w, 18), 14, "LeashBuddyText", INK, HORIZONTAL_ALIGNMENT_CENTER, 1, 12)
	return h


## Bônus ativos (Pipoca, bolsinha) e o Diário; nada disso aparece antes de existir.
static func _footer(parent: Control, y: float, w: float) -> float:
	var bonuses: Array[String] = []
	if GameState.friend_walk_bonus() > 0:
		bonuses.append("Com Pipoca · +1")
	if GameState.has_upgrade("walk_bag"):
		bonuses.append("Bolsinha · +1")
	var diary := GameState.progress.feature_unlocked("walk_diary")
	if bonuses.is_empty() and not diary:
		return 0.0
	var h := BTN_H
	var row := ShopV2.plain(parent, "WalksHeader", Rect2(0, y, w, h))
	var x := 4.0
	for line in bonuses:
		var piece := chip(row, Vector2(x, (h - 24.0) / 2.0), UiKit.ui_icon("action_walk"), line, "have")
		x += piece.size.x + 4.0
	if diary:
		button(row, "WalkDiaryButton", "Diário", Rect2(w - 100.0 - 4.0, 0, 100, BTN_H), func() -> void:
			Events.sheet_requested.emit("Diário de passeios", ProgressionUi.walk_diary()), false, true)
	return h


# --- Um cartão por caminho -------------------------------------------------------------------------------------------------------

static func _requirement_chips(requirements: Dictionary) -> Array[Dictionary]:
	var chips: Array[Dictionary] = []
	for key: String in requirements.get("stats", {}):
		var need := int(requirements.stats[key])
		var label := "%d/%d" % [mini(GameState.progress.stat(key), need), need]
		chips.append({"icon": UiKit.ui_icon("action_walk"), "text": label + " passeios" if key == "walk" else label})
	for upgrade: String in requirements.get("owned", []):
		var built: Dictionary = Database.progression.upgrades.get(upgrade, {})
		chips.append({"icon": UiKit.ui_icon(str(built.get("icon", "tab_map"))), "text": str(built.get("name", upgrade)).trim_prefix("Desbloquear ")})
	if requirements.has("hours"):
		chips.append({"icon": clock_icon(), "text": "%dh" % int(requirements.hours[0])})
	if requirements.has("quests") and not requirements.has("stats"):
		chips.append({"icon": UiKit.ui_icon("tab_tasks"), "text": "Missão"})
	return chips


## Presente do nível `n`: moeda (+N) e, se houver, o ícone do achado. Devolve a largura usada.
static func gift_chips(parent: Node, pos: Vector2, route: String, n: int, node_name: String = "LevelGift") -> Control:
	var gift := GameState.leash_level_gift(route, n)
	var holder := ShopV2.plain(parent, node_name, Rect2(pos, Vector2(10, 24)))
	var piece := chip(holder, Vector2.ZERO, StepCardUi.tex("coin"), "+%d" % int(gift.coins), "gold", "Coins")
	var x := piece.size.x
	for item_id: String in gift.get("items", {}):
		var item_chip := chip(holder, Vector2(x + 4.0, 0), Database.item_icon(item_id), "×1", "neutral", "GiftItem_" + item_id)
		x += 4.0 + item_chip.size.x
	holder.size.x = x
	return holder


## Quanto o cartão pede de altura (a conta é a mesma de `_walk_card`).
static func _walk_card(parent: Control, id: String, y: float, w: float, locked: bool, primary: bool, open_detail_call: Callable) -> float:
	var data: Dictionary = Database.walks.walks[id]
	var leash_here := not (data.get("leash", {}) as Dictionary).is_empty()
	var error := "" if locked else GameState.walk_error(id)
	var junto_error := GameState.leash_walk_error(id) if leash_here and not locked else ""
	var required := leash_here and not locked and GameState.leash_required(id)
	var master := leash_here and not locked and GameState.leash_master(id)
	var has_goal := leash_here and not locked
	var h := PAD + TOP_H + 4.0
	if has_goal:
		h += GOAL_H + 4.0
	if required:
		h += 18.0
	h += BTN_H + PAD
	var button_card := ShopV2.tap(parent, "WalkCard_" + id, Rect2(0, y, w, h), open_detail_call if not locked else _noop, true)
	var face := button_card.get_node("Face") as Control
	ShopV2.card_art(face, Rect2(0, 0, w, h), master, locked)
	photo(face, Vector2(PAD, PAD), GameState.walk_postcard(id), PHOTO)
	var level := GameState.leash_level(id)
	if has_goal:
		var medal := LevelUi.medal(level, 40.0, "LevelMedal_" + id)
		medal.custom_minimum_size = Vector2(44, 44)
		medal.size = Vector2(44, 44)
		medal.position = Vector2(30.0, 54.0) - Vector2(22, 22)
		face.add_child(medal)
	var name_w := w - COL_X - PAD
	lbl(face, str(data.name), Rect2(COL_X, PAD - 2.0, name_w, 22), 16, "WalkName", INK, HORIZONTAL_ALIGNMENT_LEFT, 1, 13)
	var cx := COL_X
	if locked:
		var shown := 0
		for spec: Dictionary in _requirement_chips(data.get("requirements", {})):
			var piece := chip(face, Vector2(cx, 30), spec.icon as Texture2D, str(spec.text))
			cx += piece.size.x + 4.0
			shown += 1
			if shown >= 2:
				break
	else:
		var time_chip := chip(face, Vector2(cx, 30), clock_icon(), TimeText.short(int(data.seconds)))
		cx += time_chip.size.x + 4.0
		chip(face, Vector2(cx, 30), Database.need_icon("energy"), str(int(data.get("energy", 0))))
	var y_next := PAD + TOP_H + 4.0
	if has_goal:
		var label_w := 54.0
		lbl(face, "Nível %d" % level, Rect2(COL_X, 58, label_w, 18), 13, "LevelName", INK, HORIZONTAL_ALIGNMENT_LEFT, 1, 12)
		level_track(face, Rect2(COL_X + label_w, 62, maxf(40.0, name_w - label_w), 10), level, "LevelTrack_" + id)
		var goal := ShopV2.plain(face, "LevelGoal_" + id, Rect2(PAD, y_next, w - PAD * 2.0, GOAL_H))
		var gw := goal.size.x
		if master:
			lbl(goal, str(Database.leash.get("texts", {}).get("level_max", "Mestre do caminho!")), Rect2(2, 0, gw - 110.0, GOAL_H), 14, "LevelGoalText", HONEY.darkened(0.35), HORIZONTAL_ALIGNMENT_LEFT, 2, 12)
			var record := GameState.leash_record(id)
			var best := chip(goal, Vector2(0, (GOAL_H - 24.0) / 2.0), UiKit.ui_icon("find_paw"), "Recorde %d" % record, "gold", "LevelRecordChip")
			best.position.x = gw - best.size.x
		else:
			paws(goal, Vector2(2, (GOAL_H - 20.0) / 2.0), 0, 20.0, "GoalPaws", 1.0)
			var gift := gift_chips(goal, Vector2.ZERO, id, level + 1)
			gift.position = Vector2(gw - gift.size.x, (GOAL_H - 24.0) / 2.0)
			var text_x := 2.0 + 3.0 * 20.0 + 2.0 + 8.0
			lbl(goal, "→ Nível %d" % (level + 1), Rect2(text_x, 0, gift.position.x - text_x - 6.0, GOAL_H), 14, "LevelGoalText", INK, HORIZONTAL_ALIGNMENT_LEFT, 1, 12)
		y_next += GOAL_H + 4.0
	if required:
		var note := lbl(face, "Este passo pede passear junto.", Rect2(PAD, y_next, w - PAD * 2.0, 16), 13, "LeashRequired_" + id, INK, HORIZONTAL_ALIGNMENT_CENTER, 1, 12)
		note.set_meta("required", true)
		y_next += 18.0
	_actions(face, id, Rect2(PAD, y_next, w - PAD * 2.0, BTN_H), locked, primary, true, false, error, junto_error, required, leash_here, level)
	return h


## Linha de ações (Passear junto + Deixar) de um cartão ou do pé do detalhe (`route_row`: `RouteLeashGo_<id>`/`RouteWalkGo_<id>`).
## Qualquer bloqueio vira o botão bloqueado com cadeado e motivo (o toque abre o "Como fazer").
static func _actions(parent: Control, id: String, rect: Rect2, locked: bool, primary: bool, in_lane: bool, route_row: bool, error: String, junto_error: String, required: bool, leash_here: bool, level: int) -> void:
	var data: Dictionary = Database.walks.walks[id]
	var help := TaskHelp.open.bind("walk", id)
	var junto_name := ("RouteLeashGo_" if route_row else "LeashGo_") + id
	var walk_name := ("RouteWalkGo_" if route_row else "StartWalk_") + id
	if locked:
		var reason := GameState.leash_walk_error(id) if leash_here else GameState.walk_lock_error(id)
		button(parent, "Locked_" + junto_name if leash_here else "Locked_Walk_" + id, reason, rect, help, false, in_lane, reason)
		return
	# Quem aparece: Passear junto (se o caminho tem) e Deixar (some quando o passo da história pede Passear junto).
	var slots: Array[String] = []
	if leash_here:
		if junto_error == "":
			slots.append("junto")
		elif junto_error != error or required:
			slots.append("junto_lock")
	if not required:
		slots.append("deixar" if error == "" else "deixar_lock")
	if slots.is_empty():
		return
	var gap := 8.0
	var widths: Array[float] = []
	if slots.size() == 2:
		var first := floorf((rect.size.x - gap) * 0.52) if slots[0] == "junto" else floorf((rect.size.x - gap) * 0.5)
		widths = [first, rect.size.x - gap - first]
	else:
		widths = [rect.size.x]
	var x := rect.position.x
	for index in slots.size():
		var slot_rect := Rect2(x, rect.position.y, widths[index], rect.size.y)
		x += widths[index] + gap
		match slots[index]:
			"junto":
				# O nível já aparece no cartão e no detalhe: o botão fica curto e com letra grande.
				var caption := "Passear junto"
				var go := button(parent, junto_name, caption, slot_rect, func() -> void: LeashWalk.start(id, WalksUi.chosen_buddy()), primary and leash_here, in_lane)
				if GameState.leash_courage_ready():
					var paw := UiKit.icon(CourageUi.ready_texture(), 26)
					paw.name = "CourageReady"
					paw.mouse_filter = Control.MOUSE_FILTER_IGNORE
					paw.position = Vector2(slot_rect.size.x - 22.0, -10.0)
					paw.size = Vector2(26, 26)
					(go.get_node("Face") as Control).add_child(paw)
			"junto_lock":
				button(parent, "Locked_" + junto_name, junto_error, slot_rect, help, false, in_lane, junto_error)
			"deixar":
				var caption := ("Deixar · " + TimeText.short(int(data.seconds))) if leash_here else "Passear"
				button(parent, walk_name, caption, slot_rect, func() -> void:
					var failure := GameState.start_walk(id)
					if failure != "":
						Events.toast_requested.emit(failure)
					else:
						Events.sheet_close_requested.emit(), primary and not leash_here, in_lane)
			"deixar_lock":
				var tired := float(GameState.dog.needs.energy) < int(data.get("energy", 0))
				button(parent, "Locked_" + walk_name, error, slot_rect, help, false, in_lane, error, Database.need_icon("energy") if tired else null)


# --- Detalhe do caminho ---------------------------------------------------------------------------------------------------------

static func _detail(body: Control, model: Dictionary, id: String, refresh: Callable) -> void:
	var data: Dictionary = Database.walks.walks[id]
	var leash_here := not (data.get("leash", {}) as Dictionary).is_empty()
	var close := func() -> void:
		model.detail = ""
		model.dmodel = {"scroll": 0}
		refresh.call()
	var dim := ColorRect.new()
	dim.name = "RouteDim"
	dim.color = Color8(60, 30, 10, 90)
	dim.size = body.size
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	UiKit.on_tap(dim, close)
	body.add_child(dim)
	var cw := body.size.x - ShopV2.SIDE * 2.0
	var plank_rect := Rect2(ShopV2.SIDE, 2.0, cw, body.size.y - 2.0 - 10.0)
	var sheet := ShopV2.plain(body, "RouteDetail_" + id, plank_rect)
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	CookV2.box(sheet, "plank", Rect2(Vector2.ZERO, plank_rect.size), 48, CookV2.Geo.PLANK_K, "Panel")
	var pad := CookV2.Geo.P_IN
	var x0 := pad
	var x1 := plank_rect.size.x - pad
	lbl(sheet, str(data.name), Rect2(x0, pad - 2.0, x1 - x0 - 34.0, 30), 18, "RouteTitle", INK, HORIZONTAL_ALIGNMENT_LEFT, 1, 14)
	var close_rect := Rect2(x1 - 28.0, pad, 28, 28)
	var close_node := CookV2.button(sheet, "RouteDetailClose", close_rect, close)
	CookV2.contained(close_node, "close", close_rect.size / 2.0, 28.0, "Art")
	# Ações fixas no pé.
	var level := GameState.leash_level(id)
	var error := GameState.walk_error(id)
	var junto_error := GameState.leash_walk_error(id) if leash_here else ""
	var required := leash_here and GameState.leash_required(id)
	var act_y := plank_rect.size.y - pad - BTN_H
	_actions(sheet, id, Rect2(x0, act_y, x1 - x0, BTN_H), false, true, false, true, error, junto_error, required, leash_here, level)
	# Lista que rola com o resto.
	var lane_rect := Rect2(x0 - 2.0, pad + 34.0, x1 - x0 + 4.0, act_y - 6.0 - (pad + 34.0))
	var dmodel: Dictionary = model.dmodel
	var list := ShopV2.lane(sheet, lane_rect, 64.0, "Route", dmodel)
	var w := ShopV2.lane_width(lane_rect.size.x)
	var holder := ShopV2.plain(list.content, "RouteContent", Rect2(4, 4, w, 10))
	var y := 0.0
	var selected := int(model.level) if int(model.level) > 0 else level
	selected = clampi(selected, 1, LEVELS)
	y += _hero(holder, y, w, id, leash_here, level) + 10.0
	if leash_here:
		y += _path(holder, y, w, id, level, selected, func(n: int) -> void:
			model.level = n
			refresh.call()) + 8.0
		y += _level_info(holder, y, w, id, level, selected) + 8.0
		y += _how(holder, y, w, id, level) + 8.0
	y += _stats(holder, y, w, id, leash_here) + 8.0
	var finds := _finds_block(holder, y, w, id)
	if finds > 0.0:
		y += finds + 8.0
	holder.size.y = y
	ShopV2.finish_lane(list, y + 6.0, dmodel)


## Foto + medalhão grande com "Nível N de 10" (sem nível: só a foto e o tempo/energia).
static func _hero(parent: Control, y: float, w: float, id: String, leash_here: bool, level: int) -> float:
	var data: Dictionary = Database.walks.walks[id]
	var size := Vector2(128, 80)
	var hero_h := size.y + PHOTO_B * 2.0
	var box := ShopV2.plain(parent, "RouteHero", Rect2(0, y, w, hero_h))
	photo(box, Vector2.ZERO, GameState.walk_postcard(id), size)
	var col_x := size.x + PHOTO_B * 2.0 + 10.0
	var col_w := w - col_x
	if leash_here:
		var medal := LevelUi.medal(level, 52.0, "LevelMedal_" + id)
		medal.custom_minimum_size = Vector2(56, 56)
		medal.size = Vector2(56, 56)
		medal.position = Vector2(col_x + (col_w - 56.0) / 2.0, 2.0)
		box.add_child(medal)
		var headline := "Mestre do caminho" if GameState.leash_master(id) else "Nível %d de %d" % [level, LEVELS]
		lbl(box, headline, Rect2(col_x, 62, col_w, 22), 15, "LevelHeadline", INK, HORIZONTAL_ALIGNMENT_CENTER, 1, 12)
	else:
		var time_chip := chip(box, Vector2(col_x, 14), clock_icon(), TimeText.short(int(data.seconds)))
		chip(box, Vector2(col_x, 46), Database.need_icon("energy"), str(int(data.get("energy", 0))))
		time_chip.name = "TimeChip"
	return hero_h


## Trilha dos 10 níveis em duas fileiras de cinco (cada nível é um alvo de 44 px ou mais): feito (check), atual (maior e pulsando) e
## próximos (apagados); em cima do medalhão, o ícone do presente de achado; embaixo, a moeda do presente.
static func _path(parent: Control, y: float, w: float, id: String, level: int, selected: int, pick: Callable) -> float:
	var title_h := 18.0
	var row_h := 64.0
	var box := ShopV2.plain(parent, "LevelPath", Rect2(0, y, w, title_h + 2.0 + 2.0 * row_h + 4.0))
	lbl(box, "Níveis do caminho", Rect2(2, 0, w - 4.0, title_h), 13, "LevelPathTitle", SOFT, HORIZONTAL_ALIGNMENT_LEFT, 1, 12)
	var per_row := LEVELS / 2
	var cell_w := w / float(per_row)
	var top := title_h + 2.0
	# Fio que liga os níveis de cada fileira (mel até o atual).
	for r in 2:
		var cy := top + r * (row_h + 4.0) + 24.0
		var base := ShopV2.plain(box, "PathLine_%d" % r, Rect2(cell_w / 2.0, cy - 2.0, w - cell_w, 4))
		var strip := ColorRect.new()
		strip.color = TRACK_OFF
		strip.size = base.size
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		base.add_child(strip)
		var filled := clampi(level - (r * per_row + 1), 0, per_row - 1)
		if filled > 0:
			var honey := ColorRect.new()
			honey.color = HONEY
			honey.size = Vector2(float(filled) * cell_w, 4)
			honey.mouse_filter = Control.MOUSE_FILTER_IGNORE
			base.add_child(honey)
	for n in range(1, LEVELS + 1):
		var r := (n - 1) / per_row
		var c := (n - 1) % per_row
		var cell := Rect2(c * cell_w, top + r * (row_h + 4.0), cell_w, row_h)
		var state := "done" if n < level else ("current" if n == level else "next")
		var tap_button := ShopV2.tap(box, "Level_%d" % n, cell, pick.bind(n), true)
		tap_button.set_meta("state", state)
		tap_button.set_meta("selected", n == selected)
		var face := tap_button.get_node("Face") as Control
		var px := 44.0 if state == "current" else 36.0
		var center := Vector2(cell_w / 2.0, 24.0)
		if n == selected:
			var ring := Panel.new()
			ring.name = "Selected"
			ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var edge := StyleBoxFlat.new()
			edge.bg_color = Color(HONEY.r, HONEY.g, HONEY.b, 0.18)
			edge.border_color = EDGE
			edge.set_border_width_all(2)
			edge.set_corner_radius_all(int((px + 12.0) / 2.0))
			ring.add_theme_stylebox_override("panel", edge)
			ring.size = Vector2(px + 12.0, px + 12.0)
			ring.position = center - ring.size / 2.0
			face.add_child(ring)
		var medal := LevelUi.medal(n, px, "LevelMedal_%d" % n)
		medal.custom_minimum_size = Vector2(px, px)
		medal.size = Vector2(px, px)
		medal.position = center - medal.size / 2.0
		if state == "next":
			medal.modulate.a = 0.55
		face.add_child(medal)
		if state == "current":
			var glow := Panel.new()
			glow.name = "CurrentRing"
			glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var glow_style := StyleBoxFlat.new()
			glow_style.bg_color = NONE
			glow_style.border_color = HONEY_DEEP
			glow_style.set_border_width_all(3)
			glow_style.set_corner_radius_all(int((px + 6.0) / 2.0))
			glow.add_theme_stylebox_override("panel", glow_style)
			glow.size = Vector2(px + 6.0, px + 6.0)
			glow.position = center - glow.size / 2.0
			glow.pivot_offset = glow.size / 2.0
			face.add_child(glow)
			Motion.pulse(glow)
		if state == "done":
			CookV2.contained(face, "check", center + Vector2(px * 0.36, px * 0.36), 15.0, "Done")
		var gift := GameState.leash_level_gift(id, n)
		for item_id: String in gift.get("items", {}):
			var badge := ShopV2.plain(face, "GiftItem_" + item_id, Rect2(center + Vector2(px * 0.28, -px * 0.62) - Vector2(1, 0), Vector2(18, 18)))
			var back := Panel.new()
			back.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var back_style := StyleBoxFlat.new()
			back_style.bg_color = Color8(250, 232, 200)
			back_style.border_color = EDGE
			back_style.set_border_width_all(1)
			back_style.set_corner_radius_all(9)
			back.add_theme_stylebox_override("panel", back_style)
			back.size = badge.size
			badge.add_child(back)
			CookV2.picture(badge, Database.item_icon(item_id), badge.size / 2.0, Vector2(14, 14), "Icon")
		if n == 1:
			lbl(face, "Início", Rect2(0, 46, cell_w, 16), 12, "LevelGiftText", SOFT, HORIZONTAL_ALIGNMENT_CENTER, 1, 12)
		else:
			var value := "+%d" % int(gift.coins)
			var tw := CookPanel.text_width(value, 12) + 1.0
			var total := 13.0 + 3.0 + tw
			var start := (cell_w - total) / 2.0
			ShopV2.coin(face, Vector2(start + 6.5, 54.0), 13.0, "GiftCoin")
			lbl(face, value, Rect2(start + 16.0, 46, tw + 4.0, 16), 12, "LevelGiftText", SOFT, HORIZONTAL_ALIGNMENT_LEFT, 1, 12)
	return box.size.y


## Cartão do nível escolhido: o nome, o estado, o presente e o que muda.
static func _level_info(parent: Control, y: float, w: float, id: String, level: int, n: int) -> float:
	var texts: Dictionary = Database.leash.get("texts", {})
	var state := "done" if n < level else ("current" if n == level else "next")
	var state_text := "Feito" if state == "done" else ("Você está aqui" if state == "current" else ("Próximo" if n == level + 1 else "Mais adiante"))
	var tone := "have" if state == "done" else ("gold" if state == "current" else "neutral")
	var change := str(texts.get("level_start", "Começo")) + " do caminho" if n == 1 else LevelUi.change_line(n)
	if LeashCourse.has_route(id):  # percurso de plataforma: a novidade de cada nível vem dos textos dele
		change = str(LeashCourse.level_cfg(n, LeashCourse.data(), id).get("text", change))
	var inner := w - 20.0
	var lines := CookV2.line_count(change, inner, 13)
	var h := 10.0 + 24.0 + 6.0 + (24.0 + 6.0 if n >= 2 else 0.0) + float(lines) * 17.0 + 10.0
	var card := ShopV2.plain(parent, "LevelInfo", Rect2(0, y, w, h))
	card.set_meta("level", n)
	ShopV2.card_art(card, Rect2(0, 0, w, h), state == "current")
	var master := n >= LEVELS
	var title := str(texts.get("level_banner", "Nível %d")) % n + (" · " + str(texts.get("level_master", "Mestre")) if master else "")
	var tag := chip(card, Vector2.ZERO, null, state_text, tone, "LevelState")
	tag.position = Vector2(w - 10.0 - tag.size.x, 10.0)
	lbl(card, title, Rect2(10, 10, tag.position.x - 14.0, 24), 16, "LevelInfoTitle", INK, HORIZONTAL_ALIGNMENT_LEFT, 1, 13)
	var cy := 10.0 + 24.0 + 6.0
	if n >= 2:
		gift_chips(card, Vector2(10, cy), id, n)
		cy += 24.0 + 6.0
	lbl(card, change, Rect2(10, cy, inner, float(lines) * 17.0), 13, "LevelChange_%d" % n, INK, HORIZONTAL_ALIGNMENT_LEFT, lines, 12)
	return h


## Como subir de nível: o que vale cada patinha.
static func _how(parent: Control, y: float, w: float, id: String, level: int) -> float:
	var cuts: Array = Database.leash.get("game", {}).get("paws", [0.45, 0.75])
	if LeashCourse.has_route(id):
		cuts = LeashCourse.paw_thresholds({"level": level, "route": id})
	var two := int(round(float(cuts[0]) * 100.0))
	var three := int(round(float(cuts[1]) * 100.0))
	var rows: Array[Array] = [
		[1, "Termine o passeio"],
		[2, "Faça %d%% dos pontos" % two],
		[3, "Faça %d%% dos pontos: sobe de nível" % three],
	]
	if GameState.leash_master(id):
		rows[2][1] = "Faça %d%% dos pontos" % three
	var h := 10.0 + 20.0 + 4.0 + 3.0 * 32.0 + 18.0 + 8.0
	var card := ShopV2.plain(parent, "LevelHow", Rect2(0, y, w, h))
	ShopV2.card_art(card, Rect2(0, 0, w, h), false)
	lbl(card, "Como subir de nível", Rect2(10, 8, w - 20.0, 22), 14, "LevelHowTitle", INK, HORIZONTAL_ALIGNMENT_LEFT, 1, 13)
	var cy := 10.0 + 20.0 + 4.0
	for index in rows.size():
		var lit := int(rows[index][0])
		paws(card, Vector2(10, cy + (32.0 - 20.0) / 2.0), lit, 20.0, "HowPaws_%d" % lit, 1.0)
		var step := lbl(card, str(rows[index][1]), Rect2(10.0 + 3.0 * 20.0 + 2.0 + 10.0, cy, w - 10.0 - 72.0 - 10.0 - 10.0, 32), 13, "HowStep_%d" % lit, INK, HORIZONTAL_ALIGNMENT_LEFT, 2, 12)
		step.set_meta("paws", lit)
		cy += 32.0
	lbl(card, "Terminar antes não sobe de nível.", Rect2(10, cy + 2.0, w - 20.0, 16), 12, "LevelHowNote", SOFT, HORIZONTAL_ALIGNMENT_LEFT, 1, 12)
	return h


## Seus números: recorde, melhor combo, melhores patinhas e quantos passeios.
static func _stats(parent: Control, y: float, w: float, id: String, leash_here: bool) -> float:
	var texts: Dictionary = Database.leash.get("texts", {})
	var record: Dictionary = GameState.park.leash_record.get(id, {})
	var runs := GameState.progress.stat("walk:" + id) + GameState.progress.stat("leash_walk:" + id)
	var box := ShopV2.plain(parent, "RouteStats", Rect2(0, y, w, 24))
	var pen := {"x": 0.0, "line": 0}
	var row_h := 28.0
	var specs: Array[Dictionary] = []
	if leash_here:
		# Sem passeio junto ainda, recorde e combo em zero não dizem nada: somem.
		if int(record.get("score", 0)) > 0:
			specs.append({"icon": UiKit.ui_icon("find_paw"), "text": str(texts.get("level_record", "Recorde %d")) % int(record.get("score", 0)), "tone": "gold", "name": "LevelRecord"})
		if int(record.get("combo", 0)) > 0:
			specs.append({"icon": null, "text": str(texts.get("level_combo", "Melhor combo ×%d")) % int(record.get("combo", 0)), "tone": "neutral", "name": "LevelCombo"})
		specs.append({"icon": null, "text": "Melhor", "tone": "neutral", "name": "LeashBest_" + id, "paws": int(GameState.park.leash_best.get(id, 0))})
	specs.append({"icon": UiKit.ui_icon("action_walk"), "text": "Passeios %d" % runs, "tone": "neutral", "name": "RouteRuns"})
	for spec: Dictionary in specs:
		var extra := 3.0 * 14.0 + 4.0 if spec.has("paws") else 0.0
		var one := chip(box, Vector2.ZERO, spec.icon as Texture2D, str(spec.text), str(spec.tone), str(spec.name), 12, 24.0, extra)
		if float(pen.x) > 0.0 and float(pen.x) + one.size.x > w:
			pen.line = int(pen.line) + 1
			pen.x = 0.0
		one.position = Vector2(float(pen.x), float(int(pen.line)) * row_h)
		pen.x = float(pen.x) + one.size.x + 6.0
		if spec.has("paws"):
			var tail := CookPanel.text_width("Melhor", 12) + 1.0
			paws(one, Vector2(10.0 + tail + 4.0, 5.0), int(spec.paws), 14.0, "BestPaws", 0.0)
			one.set_meta("paws", int(spec.paws))
	box.size.y = float(int(pen.line) + 1) * row_h - 4.0
	return box.size.y


## "Pode achar": os achados do caminho em pratinhos coloridos (check = já tem, ? ainda não, estrela = raro, dourado = lendário).
static func _finds_block(parent: Control, y: float, w: float, id: String) -> float:
	var finds := WalksUi._finds(id)
	if finds.is_empty():
		return 0.0
	var cell := 44.0
	var gap := 6.0
	var cols := maxi(1, int(floor((w + gap) / (cell + gap))))
	var rows := ceili(finds.size() / float(cols))
	var h := 18.0 + 2.0 + float(rows) * (cell + gap) - gap
	var box := ShopV2.plain(parent, "WalkFinds_" + id, Rect2(0, y, w, h))
	lbl(box, "Pode achar", Rect2(2, 0, w - 4.0, 18), 13, "FindsLabel", SOFT, HORIZONTAL_ALIGNMENT_LEFT, 1, 12)
	var flow := ShopV2.plain(box, "WalkExclusives", Rect2(0, 20, w, h - 20.0))
	for index in finds.size():
		_find_cell(flow, Vector2((index % cols) * (cell + gap), (index / cols) * (cell + gap)), finds[index])
	return h


static func _find_cell(parent: Control, pos: Vector2, entry: Dictionary) -> void:
	var kind := str(entry.kind)
	var have := bool(entry.have)
	var prefix: String = {"material": "Material_", "rare": "Rare_", "legend": "Legend_"}[kind]
	var message := "%s · %s" % [str(entry.name), "você já tem" if have else "ainda não achou"]
	var tap_button := ShopV2.tap(parent, prefix + str(entry.id), Rect2(pos, Vector2(44, 44)), func() -> void: Events.toast_requested.emit(message), true)
	tap_button.set_meta("have", have)
	var face := tap_button.get_node("Face") as Control
	var visual := ShopV2.plain(face, "Visual", Rect2(3, 3, 38, 38))
	var plate := ItemUi.tex("plate")
	var back := TextureRect.new()
	back.name = "Plate"
	back.texture = plate
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode = TextureRect.STRETCH_SCALE
	back.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.size = visual.size
	visual.add_child(back)
	var icon_texture: Texture2D = entry.icon
	if icon_texture != null:
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.texture = icon_texture
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var px := 32.0
		if icon_texture.get_width() <= 32:
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		else:
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			px = 30.0
		icon.size = Vector2(px, px)
		icon.position = (visual.size - icon.size) / 2.0
		visual.add_child(icon)
	if kind != "material":
		var ring := Panel.new()
		ring.name = "Gold"
		var edge := StyleBoxFlat.new()
		edge.bg_color = NONE
		edge.border_color = WalksUi.GOLD
		edge.set_border_width_all(3 if kind == "legend" else 2)
		edge.set_corner_radius_all(19)
		if kind == "legend":
			edge.shadow_color = Color(WalksUi.GOLD.r, WalksUi.GOLD.g, WalksUi.GOLD.b, 0.6)
			edge.shadow_size = 4
		ring.add_theme_stylebox_override("panel", edge)
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring.size = visual.size
		visual.add_child(ring)
		var star := UiKit.icon(UiKit.ui_icon("rare_star"), 14)
		star.name = "RareStar"
		star.texture_filter = UiKit.filter_for(star.texture)
		star.position = Vector2(-3, -3)
		star.size = Vector2(14, 14)
		visual.add_child(star)
	if have:
		var medal := StepCardUi.done_medal(15.0, "Have")
		medal.position = Vector2(visual.size.x - 13.0, visual.size.y - 13.0)
		medal.size = Vector2(15, 15)
		visual.add_child(medal)
	else:
		var mark := Panel.new()
		mark.name = "Unknown"
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var dot := StyleBoxFlat.new()
		dot.bg_color = Color8(243, 207, 152)
		dot.border_color = EDGE
		dot.set_border_width_all(1)
		dot.set_corner_radius_all(8)
		mark.add_theme_stylebox_override("panel", dot)
		mark.size = Vector2(16, 16)
		mark.position = Vector2(visual.size.x - 14.0, visual.size.y - 14.0)
		visual.add_child(mark)
		CookV2.txt(mark, "?", Rect2(0, 0, 16, 16), 12, INK, HORIZONTAL_ALIGNMENT_CENTER, 12, 1, NONE, 0, "Question")
