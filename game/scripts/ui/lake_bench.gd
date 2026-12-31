class_name LakeBench
extends RefCounted
## A caixa de pesca, embaixo da lagoa: três iscas e uma ajuda. A escolhida abre e mostra, na água da fundura dela, quem vem
## comer. Só desenho e toque: quem troca é o `LakeGame`. Porte de `tools/lab_briga/banca.js`.

const TALL := 127.0
const TRAY_X := 3.0
const TRAY_W := 354.0
const CARD_H := 102.0
const CARD_OPEN := 133.0
const CARD_SHUT := 58.0
const CARD_GAP := 5.0
const CARD_X := 12.0
const HELP_X := 311.0
const WORM := "bait_worm"
const GOLDEN := "golden_worm"
const BADGE := preload("res://assets/sprites/ui/home/mission_tab_badge.png")
const LOCK := preload("res://assets/sprites/ui/home/farm_lock.png")
const NAMES := {"bait_worm": "Minhoca", "bait_dough": "Massa", "bait_lure": "Isquinha", "golden_worm": "Gorda"}
const DEEPS := {"raso": "Raso", "meio": "Meio", "fundo": "Fundo"}
## lugares dos peixes na janelinha aberta: a partir da isca, em duas fileiras
const SPOTS := [[[64, 33]], [[68, 20], [90, 47]], [[60, 17], [93, 33], [62, 51]], [[57, 16], [96, 28], [59, 45], [97, 53]]]
const FISH_W := {"fish_lambari": 40.0, "fish_tilapia": 48.0, "fish_carp": 42.0, "fish_pacu": 39.0, "fish_tambaqui": 41.0, "fish_cascudo": 41.0,
		"fish_traira": 46.0, "fish_pintado": 48.0, "fish_poraque": 48.0, "fish_golden": 48.0}

const UNSEEN := Color8(14, 88, 148)
const IDLE_VEIL := Color(1.0, 0.953, 0.839, 0.16)
const LOCK_VEIL := Color(0.043, 0.173, 0.341, 0.45)
const ROD_LINE := Color("fff3d6")
const EDGE_ON := Color("a8640f")
const EDGE := Color("8a5a33")
const HALO := Color(0.024, 0.118, 0.227, 0.75)
const NONE_LEFT := Color("9b1c10")
const PLATE := Color("fff3d6")

var scene: LakeScene

var _first := WORM  ## o que o primeiro cartão mostra: a minhoca comum ou a gorda
var _on := WORM
var _help := ""
var _wide := PackedFloat32Array([CARD_SHUT, CARD_SHUT, CARD_SHUT])
var _speed := PackedFloat32Array([0.0, 0.0, 0.0])
var _age := 9.0
var _help_age := 9.0
var _clock := 0.0
var _press := ""
var _press_k := 0.0
var _shaking := ""
var _shake_t := 0.0
var _told := ""
var _told_t := 0.0
var _wish := ""


func _init(p_scene: LakeScene) -> void:
	scene = p_scene


func reset() -> void:
	var lake := scene.run.lake
	_on = lake.bait_id
	_first = GOLDEN if _on == GOLDEN else WORM
	_help = lake.help
	_age = 9.0
	_help_age = 9.0
	_press = ""
	_press_k = 0.0
	_shake_t = 0.0
	_told_t = 0.0
	_wish = GameState.lake_wish_bait()
	var ids := _ids()
	for i in ids.size():
		_wide[i] = CARD_OPEN if ids[i] == _on else CARD_SHUT
		_speed[i] = 0.0


## No mapa a vara e a água já foram escolhidas: aqui fica só a isca delas.
func _ids() -> Array[String]:
	if scene.game != null and scene.game.map != null and not bool(scene.run.plan.tutorial):
		var band := str(LakeFishing.data().bait_band[str(scene.run.plan.bait)])
		return [_first if band == "raso" else LakeFishing.bait_of(band)]
	return [_first, "bait_dough", "bait_lure"]


func _golden_shown() -> bool:
	return not bool(scene.run.plan.tutorial) and _first in _ids() and (_first == GOLDEN or GameState.inventory.count(GOLDEN) > 0)


## A isca que o toque em `id` pede (o disco dourado troca a minhoca do primeiro cartão).
func bait_of(id: String) -> String:
	if id != "golden":
		return id
	return WORM if _first == GOLDEN else GOLDEN


## Não deu para trocar: o cartão treme e a plaquinha diz o que fazer.
func refuse(bait: String) -> void:
	_shaking = "golden" if bait != _first and (bait == GOLDEN or bait == WORM) else bait
	_shake_t = 0.35
	var rod := str(scene.run.plan.rod)
	if GameState.bait_resting(bait):
		tell("Só volta amanhã")
	elif not GameState.bait_allowed(rod, bait):
		tell(str(TackleKit.ROD_NEEDS.get(TackleKit.rod_for(bait), "Precisa de uma vara melhor")))
	else:
		tell(str(TackleKit.where("bait", bait).text))


func tell(text: String) -> void:
	_told = text
	_told_t = 2.2


func telling() -> bool:
	return _told_t > 0.0


func update(delta: float) -> void:
	var lake := scene.run.lake
	_clock += delta
	_age += delta
	_help_age += delta
	_shake_t = maxf(0.0, _shake_t - delta)
	_told_t = maxf(0.0, _told_t - delta)
	if lake.bait_id != _on:
		_on = lake.bait_id
		_age = 0.0
		if _on == GOLDEN or _on == WORM:
			_first = _on
	if lake.help != _help:
		_help = lake.help
		_help_age = 0.0
	_press_k += ((1.0 if _press != "" else 0.0) - _press_k) * minf(1.0, delta * 24.0)
	var ids := _ids()
	for i in ids.size():
		var goal := CARD_OPEN if ids[i] == _on else CARD_SHUT
		if scene.reduced:
			_wide[i] = goal
			continue
		var left := minf(delta, 0.1)
		while left > 1e-6:
			var h := minf(left, 1.0 / 60.0)
			_speed[i] += (goal - _wide[i]) * 330.0 * h
			_speed[i] *= exp(-24.0 * h)
			_wide[i] += _speed[i] * h
			left -= 1.0 / 60.0


func press(id: String) -> void:
	_press = id


func top() -> float:
	return scene.height - scene.safe_bottom - 5.0 - TALL


## Os quatro lugares de tocar, já com a largura do momento: {id, box}.
func _boxes(drop := 0.0) -> Array[Dictionary]:
	var y := top() + 12.0 + drop
	var list: Array[Dictionary] = []
	var x := CARD_X
	var ids := _ids()
	for i in ids.size():
		list.append({"id": ids[i], "box": Rect2(x, y - (4.0 if ids[i] == _on else 0.0), _wide[i], CARD_H)})
		x += _wide[i] + CARD_GAP
	list.append({"id": "help", "box": Rect2(HELP_X - 35.0, y, 72.0, CARD_H)})
	return list


func _golden_spot() -> Vector2:
	return Vector2(TRAY_X + 18.0, top() + 2.0)


## O que está embaixo do dedo: id da isca, "help", "golden" (o disco) ou "".
func at(point: Vector2) -> String:
	if bool(scene.run.plan.tutorial):
		return ""
	if _golden_shown() and point.distance_to(_golden_spot()) <= 25.0:
		return "golden"
	for entry in _boxes():
		var b: Rect2 = entry.box
		if point.x >= b.position.x - 3.0 and point.x <= b.end.x + 3.0 and point.y >= b.position.y - 8.0 and point.y <= b.end.y + 14.0:
			return entry.id
	return ""


## De onde a isca (ou a ajuda) sai voando.
func spot(id: String) -> Vector2:
	if id == "golden":
		return _golden_spot()
	for entry in _boxes():
		if entry.id == id:
			var b: Rect2 = entry.box
			if id == "help":
				return Vector2(HELP_X, b.position.y + 36.0)
			return Vector2(b.position.x + minf(b.size.x / 2.0, 27.0), b.position.y + 38.0)
	return Vector2(HELP_X, top() + 48.0)


# --- Desenho --------------------------------------------------------------------------------------------------------

## Espécies que aparecem na janelinha: as que estão na água e as da fila (até 4).
func _guests(bait: String) -> Array[String]:
	var ids: Array[String] = []
	if bait == GOLDEN:
		ids.append("fish_golden")
		return ids
	var plan := scene.run.plan
	var band := str(LakeFishing.data().bait_band.get(bait, "raso"))
	for i: int in (plan.front[band] as Array) + (plan.queue[band] as Array):
		var id := str(plan.fish[i].id)
		if ids.size() < 4 and not ids.has(id):
			ids.append(id)
	return ids


## Peixe da janelinha (virado para a isca), cortado por ela.
func _guest(pen: LakePen, clip: Rect2, id: String, x: float, y: float, wide: float, tint: Color) -> void:
	var art := LakeArt.fish_piece(id)
	var tex := LakeArt.tex(art)
	if tex == null:
		return
	var px := tex.get_width() / wide
	var whole := Rect2(x - wide * 0.5, y - tex.get_height() / px * 0.5, wide, tex.get_height() / px)
	var part := whole.intersection(clip)
	if part.size.x <= 0.2 or part.size.y <= 0.2:
		return
	var from := Rect2(Vector2(whole.end.x - part.end.x, part.position.y - whole.position.y) * px, part.size * px)
	pen.save()
	pen.move(part.position.x * 2.0 + part.size.x, 0.0)
	pen.grow(-1.0, 1.0)
	pen.picture(art, from, part, tint)
	pen.restore()


## A janelinha: a água daquela fundura, a isca pendurada e, na escolhida, os peixes chegando.
func _window(pen: LakePen, bait: String, x: float, y: float, w: float, h: float, on: bool, gone: bool) -> void:
	var still := scene.reduced
	var band := str(LakeFishing.data().bait_band.get(bait, "raso"))
	var locked := not GameState.bait_allowed(str(scene.run.plan.rod), bait)
	var clip := Rect2(x, y, w, h)
	pen.window("window_" + band, x, y, w, h, 9.0, CARD_OPEN, 0.35)
	if not on:
		pen.box(x, y, w, h, 9.0, IDLE_VEIL)
	var bx := x + lerpf(w / 2.0, 24.0, clampf((w - 42.0) / 50.0, 0.0, 1.0))
	var sway := 0.0 if still else sin(_clock * 1.9 + x * 0.05) * (0.12 if on else 0.05)
	var s := 0.86 if on else 0.8
	if on:
		var list := _guests(bait)
		if not list.is_empty():
			var spots: Array = SPOTS[list.size() - 1]
			for i in list.size():
				var id := list[i]
				var e := 1.0 if still else smoothstep(0.0, 1.0, (_age - 0.1 - i * 0.07) / 0.42)
				if e <= 0.0:
					continue
				var wide := float(FISH_W.get(id, 0.0))
				if wide <= 0.0:
					wide = 48.0 if LakeFishing.is_legend(id) else LakeArt.size(LakeArt.fish_piece(id)).x * 0.28
				var fx := x + float(spots[i][0]) + (1.0 - e) * 80.0 + (0.0 if still else sin(_clock * 1.1 + i * 2.0) * 2.4)
				var fy := y + float(spots[i][1]) + (0.0 if still else sin(_clock * 1.7 + i * 1.6) * 1.8)
				pen.glow("white", fx, fy, wide * 0.62, 0.3 * smoothstep(0.6, 1.0, e))
				_guest(pen, clip, id, fx, fy, wide, Color.WHITE if LakeGame.seen(id) else UNSEEN)
	if not gone and pen.ready(bait):
		var line := PackedVector2Array([Vector2(bx, y), Vector2(bx + sway * 12.0, y + 9.0)])
		pen.line(line, 2.6, LakePen.INK)
		pen.line(line, 1.3, ROD_LINE)
		if on:
			pen.glow("gold", bx, y + 32.0, 26.0, 0.45)
		var out := not locked and GameState.inventory.count(bait) <= 0
		pen.save()
		pen.alpha = 0.45 if out else 1.0
		pen.move(bx + sway * 12.0, y + 8.0)
		pen.turn(-sway)
		pen.grow(s, s)
		pen.stamp(bait, LakeArt.anchor(bait, "ring"))
		pen.restore()
	if locked:
		pen.box(x, y, w, h, 9.0, LOCK_VEIL)
		pen.texture(LOCK, x + w / 2.0, y + h / 2.0, 22.0)
	pen.box(x, y, w, h, 9.0, Color.TRANSPARENT, 1.8, EDGE_ON if on else EDGE)


func _card(pen: LakePen, id: String, b: Rect2, gone: bool) -> void:
	var on := id == _on
	var mid := b.get_center()
	if on and not scene.reduced and _age < 0.3:
		var pop := 1.0 + 0.05 * sin(PI * _age / 0.3)
		pen.grow_at(mid.x, mid.y, pop, pop)
	if on:
		pen.glow("gold", mid.x, mid.y, 84.0, 0.5)
	pen.nine("wood_card_on" if on else "wood_card", b.position.x, b.position.y, b.size.x, b.size.y, 0.9 if on else 0.85)
	_window(pen, id, b.position.x + 6.0, b.position.y + 6.0, b.size.x - 12.0, 66.0, on, gone)
	var open := clampf((b.size.x - CARD_SHUT) / (CARD_OPEN - CARD_SHUT), 0.0, 1.0)
	pen.text(str(NAMES[id]), mid.x, b.position.y + 86.0, lerpf(13.0, 17.0, open), LakePen.INK, "center", 0.0, LakePen.INK, b.size.x - 8.0)
	if GameState.bait_allowed(str(scene.run.plan.rod), id):
		var amount := GameState.inventory.count(id)
		var px := b.position.x + 9.0
		var py := b.position.y + 55.0
		pen.nine("wood_pill", px, py, 27.0, 15.0, 0.5)
		pen.text("×%d" % amount, px + 13.5, py + 8.0, 12.0, NONE_LEFT if amount <= 0 else LakePen.INK, "center", 0.0, LakePen.INK, 25.0)
	if id == _wish:
		pen.texture(BADGE, b.position.x + 8.0, b.position.y + 7.0, 18.0)
	if on and open > 0.6:
		pen.alpha = smoothstep(0.6, 1.0, open)
		var deep := str(DEEPS.get(str(LakeFishing.data().bait_band.get(id, "raso")), "Raso"))
		pen.text(deep, b.end.x - 25.0, b.position.y + 15.0, 12.5, LakePen.CREAM, "center", 3.4, HALO, 60.0)
		pen.alpha = 1.0
		var k := 1.0 if scene.reduced else LakeFx.back_out(clampf((_age - 0.12) / 0.22, 0.0, 1.0))
		if k > 0.0:
			pen.piece("wood_ok", b.end.x - 19.0, b.end.y - 16.0, 23.0 * k)


## A ajuda mora num botão redondo, separado das iscas. Vazio, pede uma com o "+".
func _help_slot(pen: LakePen, b: Rect2, gone: bool) -> void:
	var has := _help != ""
	var x := HELP_X
	var y := b.position.y + 38.0
	var still := scene.reduced
	var pop := 1.0 + 0.12 * sin(PI * _help_age / 0.3) if has and not still and _help_age < 0.3 else 1.0
	if has:
		pen.glow("gold", x, y, 48.0, 0.5)
	pen.piece("wood_disc_on" if has else "wood_disc", x, y, 62.0 * pop)
	var art := "piece_" + _help
	if has and not gone and pen.ready(art):
		var s := LakeArt.size(art)
		var k := 38.0 / maxf(s.x, s.y)
		pen.save()
		pen.move(x, y)
		pen.turn(0.0 if still else sin(_clock * 2.0) * 0.08)
		pen.grow(k * pop, k * pop)
		pen.stamp(art, s / 2.0)
		pen.restore()
	elif not has:
		var s := 10.0 + (0.0 if still else 0.8 * sin(_clock * 3.2))
		for style: Array in [[8.4, LakePen.INK], [4.6, LakePen.SUN]]:
			pen.segment(x - s, y, x + s, y, style[0], style[1])
			pen.segment(x, y - s, x, y + s, style[0], style[1])
	var title := str(Database.fishing.pieces[_help].name) if has else "Ajuda"
	pen.text(title, x, b.position.y + 86.0, 14.0, LakePen.INK, "center", 0.0, LakePen.INK, 76.0)


## O disquinho dourado da minhoca gorda, mordendo o canto da caixa.
func _golden_disc(pen: LakePen, drop: float) -> void:
	var c := _golden_spot() + Vector2(0.0, drop)
	if _shake_t > 0.0 and _shaking == "golden" and not scene.reduced:
		c.x += sin(_shake_t * 60.0) * 4.0
	var bait := bait_of("golden")
	pen.glow("gold", c.x, c.y, 34.0, 0.7)
	pen.disc(c.x, c.y, 21.0, LakePen.INK)
	pen.disc(c.x, c.y, 18.5, LakePen.SUN)
	pen.ring(c.x, c.y, 15.5, 1.6, LakePen.CREAM)
	var s := LakeArt.size(bait)
	if s.y > 0.0:
		var k := 30.0 / s.y
		pen.image(bait, c.x - s.x * k / 2.0, c.y - s.y * k / 2.0, s.x * k, s.y * k)


func draw(pen: LakePen, drop: float, gone := "") -> void:
	if drop > TALL + 24.0:
		return
	var y := top() + drop
	pen.glow("shade", 180.0, y + TALL, 230.0, 0.35)
	pen.nine("wood_box", TRAY_X, y, TRAY_W, TALL + 1.0)
	var list := _boxes(drop)
	var open: Array[Dictionary] = []
	var order: Array[Dictionary] = []
	for entry in list:
		if entry.id == _on:
			open.append(entry)
		else:
			order.append(entry)
	order.append_array(open)
	for entry in order:
		var id: String = entry.id
		var b: Rect2 = entry.box
		var press := 1.0 - 0.045 * _press_k if _press == id else 1.0
		pen.save()
		if _shake_t > 0.0 and _shaking == id and not scene.reduced:
			pen.move(sin(_shake_t * 60.0) * 4.0, 0.0)
		pen.grow_at(b.get_center().x, b.get_center().y, press, press)
		if id == "help":
			_help_slot(pen, b, gone == "help")
		else:
			_card(pen, id, b, gone == id)
		pen.restore()
	if _golden_shown():
		_golden_disc(pen, drop)
	if _told_t > 0.0 and drop < 1.0:
		var wide := minf(330.0, LakePen.text_width(_told, 15.0) + 28.0)
		pen.alpha = clampf(_told_t / 0.2, 0.0, 1.0)
		pen.box(180.0 - wide / 2.0, y - 32.0, wide, 27.0, 13.0, PLATE, 2.0, EDGE)
		pen.text(_told, 180.0, y - 18.5, 15.0, LakePen.INK, "center", 0.0, LakePen.INK, wide - 20.0)
		pen.alpha = 1.0
