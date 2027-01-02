class_name LakeMap
extends Control
## O mapa das estrelas da pesca: uma lagoa só, vista por dentro, que desce com o dedo. Embaixo a pessoa escolhe a vara, que
## leva à água dela (Raso, Meio, Fundo); a linha desce junto com o dedo até onde ela quiser, quem está perto da isca acende e
## é ele que vem no Pescar. Tocar num peixe mostra os desafios dele. As estrelas abrem água mais funda, baús e varas; às vezes
## passa um raro. Um desenho só, em u, como a `LakeScene`; quem dá a escala é o `LakeGame`. As regras são do `GameState`
## (`lake_star_map`, `open_lake_place`); aqui o que mudou só é contado. Protótipo: tools/art/pesca_estrelas/prototipo.
## Testes: `press(alvo)` e `spots`.

const SEA := 250.0  ## onde começa a água no mundo do mapa
const MIDDLE := 350.0
const SAND := 940.0  ## até aqui o desenho da água é só água (u, a partir da superfície)
const ALMANAC := "res://scripts/ui/fish_almanac.gd"
const RAYS := "res://assets/sprites/ui/missions/rays.png"
const WOOD := Color("a86c36")
const WOOD_DARK := Color("6d4119")
const PAPER := Color("fffaf0")
const GOLD_PAPER := Color("fff0a8")
const GOLD := Color("d8930f")
const SHADE := Color(0.03, 0.13, 0.18, 0.72)
const FAR := Color(0.03, 0.16, 0.26, 0.42)
const TIP := Vector2(214.0, SEA - 118.0)  ## ponta da vara, de onde a linha desce
const FOCUS := 0.4  ## altura da tela onde a isca fica
const REACH := 128.0  ## quem está a esta distância da isca é quem vem
const TRAY := 92.0
const ART := ["water", "shore", "jetty", "lily", "rocks", "rock_cave", "chest_closed", "chest_open", "trophy", "star_on", "star_off",
		"hand", "rare_3", "bait_worm", "bait_dough", "bait_lure", "golden_worm",
		"wood_close", "wood_disc", "book", "coin", "piece_float", "pup_wag", "pup_wag_blink", "pup_tail_0", "pup_tail_1", "pup_tail_2", "pup_tail_3", "pup_tail_4",
		"pup_tail_5", "pup_tail_6", "pup_tail_7", "rod_flat_bamboo_rod", "rod_flat_reel_rod", "rod_flat_angler_rod",
		"rod_head_bamboo_rod", "rod_head_reel_rod", "rod_head_angler_rod"]
const SWIPE := 9.0
const CARD_W := 340.0
const HAND_AFTER := 7.0  ## parado este tempo, a mãozinha mostra um peixe

var game: LakeGame
var height := 780.0
var scroll := 0.0
var card := ""  ## peixe com o cartão aberto; "visit" = o raro
var spots: Dictionary = {}  ## o que dá para tocar agora: nome -> Rect2 (u da tela)
var world_end := 1450.0

var corner: Dictionary = {}  ## o que fica no alto, nome -> Button: LakeExit (a seta), LakeTabBook (Almanaque), LakeTabHelp (Ajuda)
var _pen := LakePen.new()
var _fish: Array[Dictionary] = []  ## {id, band, place, x, y, wide, tall, ph, sp, span, px, py, dir, face, pop, known, stars, rare (estrelas do raro), best_q, best_cm, open}
var _gates: Array[Dictionary] = []  ## {id, name, y, end, need, rod, open (0..1), shake}
var rod := 0  ## a vara escolhida (0 bambu, 1 molinete, 2 pescador)
var hook := 340.0  ## onde a isca está agora, no mundo do mapa
var near: Array[Dictionary] = []  ## os peixes perto da isca: um deles vem no Pescar
var _rod_t := 9.0
var _tray := 1.0  ## a caixa de baixo: 1 = à vista
var _visit: Dictionary = {}
var _middle := 0  ## pares de pedaços do miolo da água (um virado, um normal)
var _total := 0
var _need := 0
var _from := 0
var _bar := 0.0
var _coins := 0
var _crown := false
var _crown_name := "Raso"
var _clock := 0.0
var _card_t := 0.0
var _hint := ""
var _hint_icon := ""
var _hint_t := 0.0
var _idle := 0.0
var _vel := 0.0
var _glide: Dictionary = {}
var _finger := -99
var _finger_at := Vector2.ZERO
var _travel := 0.0
var _held := ""
var _cues: Array = []  ## [segundos até, ação]: a história da volta, um passo de cada vez
var _wait := 0.0
var _flies: Array[Dictionary] = []
var _bits: Array[Dictionary] = []
var _chest: Dictionary = {}
var _crowned := -1.0
var _asked: Array = []  ## peixes que uma missão pede agora
var quiet := false  ## aula: a mãozinha daqui descansa
var scroll_only := false  ## aula: só vale arrastar
var _bump := {"star": 9.0, "coin": 9.0}


func setup(p_game: LakeGame) -> void:
	game = p_game
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents = true
	_read()


static func art() -> Array:
	var list: Array = ART.duplicate()
	for id: String in LakeStars.data().map.fish:
		list.append(id)
	return list


## No alto: a seta de voltar e, na outra ponta, o Almanaque e a Ajuda. Embaixo fica a barra de abas do jogo.
func _build_corner() -> void:
	if not corner.is_empty():
		return
	corner.LakeExit = BackArrow.make(self, "LakeExit", func() -> void: press("exit"))
	for row: Array in [["LakeTabBook", "Almanaque", LakeArt.tex("book"), "book"], ["LakeTabHelp", "Ajuda", load("res://assets/sprites/ui/notebook/part_help.png"), "help"]]:
		var hit := str(row[3])
		corner[row[0]] = BackArrow.corner(self, str(row[0]), row[2], str(row[1]), func() -> void:
			if game.map_free() and not scroll_only:
				press(hit))


## O dedo está num dos botões do alto.
func on_corner(at: Vector2) -> bool:
	return corner.values().any(func(button: Button) -> bool: return button.visible and Rect2(button.position, button.size).has_point(at))


## Página nova no almanaque: a flor no canto do botão.
func sync_corner() -> void:
	var button := corner.LakeTabBook as Button
	var old := button.get_node_or_null("NewDot")
	var fresh := game.hud != null and game.hud._new
	if fresh and old == null:
		Marks.pin_novelty(button, Vector2(54, 5), 24.0, "NewDot")
	elif not fresh and old != null:
		old.free()


func layout(height_u: float) -> void:
	height = height_u
	size = Vector2(360.0, height)
	_build_corner()
	(corner.LakeExit as Control).position = Vector2(2.0, _top() - 2.0)
	(corner.LakeTabBook as Control).position = Vector2(283.0, _top() - 2.0)
	(corner.LakeTabHelp as Control).position = Vector2(283.0, _top() + 70.0)
	scroll = clampf(scroll, 0.0, _max_scroll())
	queue_redraw()


func busy() -> bool:
	return not _cues.is_empty()


# --- Ler o jogo -----------------------------------------------------------------------------------------------------

## Monta tudo como está no `GameState` agora.
func _read() -> void:
	_fish.clear()
	_gates.clear()
	var plan: Dictionary = LakeStars.data().map
	var places: Array = GameState.lake_star_map().places
	for i in places.size():
		var one: Dictionary = places[i]
		for row: Dictionary in one.fish:
			var at: Array = plan.fish[row.id]
			_add(row, str(one.band), str(one.id), Vector2(at[0], at[1]), float(at[2]), bool(row.open))
		if not bool(one.open):
			var next := str(places[i + 1].id) if i + 1 < places.size() else ""
			_gates.append({"id": str(one.id), "name": str(one.name), "y": float(plan.gates[one.id]), "need": int(one.need), "rod": str(one.rod), "open": 0.0,
					"end": float(plan.gates.get(next, plan.end)) + 30.0, "shake": 9.0})
	var golden: Array = plan.fish.fish_golden
	if not GameState.secret_hidden("fish_golden"):
		_add({"id": "fish_golden", "known": GameState.fish_known("fish_golden"), "stars": []}, "raso", "toca", Vector2(golden[0], golden[1]),
				float(golden[2]), GameState.lake_place_open("toca"))
	# O desenho da água acaba no chão de areia: entre o começo e ele cabem quantos pares de miolo forem precisos.
	_middle = maxi(0, ceili((float(plan.end) - SEA - 1200.0) / (MIDDLE * 2.0)))
	world_end = SEA + 1200.0 + _middle * MIDDLE * 2.0
	_bars()
	_bar = _bar_goal()
	_coins = GameState.coins
	_asked = GameState.lake_asked()
	_read_visit()


func _add(row: Dictionary, band: String, place: String, at: Vector2, wide: float, open: bool) -> void:
	var art := LakeArt.size(LakeArt.fish_piece(str(row.id)))
	var seed_value := absf(sin(at.x * 12.9 + at.y * 7.3))
	_fish.append({"id": str(row.id), "band": band, "place": place, "x": at.x, "y": at.y, "wide": wide, "tall": wide * art.y / maxf(1.0, art.x),
			"ph": seed_value * 6.0, "sp": 0.32 + 0.14 * seed_value, "span": minf(44.0, minf(at.x, 360.0 - at.x) - wide * 0.5 - 6.0), "px": at.x, "py": at.y,
			"dir": 1.0, "face": 1.0, "pop": 9.0, "known": int(row.known), "stars": (row.stars as Array).duplicate(), "open": open,
			"rare": LakeStars.rare_stars() if bool(row.get("rare", false)) else 0, "best_q": float(row.get("best_q", 0.0)), "best_cm": float(row.get("best_cm", 0.0))})


## A barra do alto: o próximo canto fechado; tudo aberto, todas as estrelas da lagoa.
func _bars() -> void:
	_total = 0
	for one in _fish:
		_total += int(one.rare)
		for star: int in one.stars:
			_total += star
	if not _gates.is_empty():
		_need = int(_gates[0].need)
		_from = 0
		for one: Dictionary in LakeStars.places():
			if int(one.need) < _need:
				_from = maxi(_from, int(one.need))
	else:
		_from = 0
		_need = 0
		for one in _fish:
			if not (one.stars as Array).is_empty():
				_need += LakeStars.PER_FISH + LakeStars.rare_stars()
	_crown = _gates.is_empty() and _total >= _need


func _bar_goal() -> float:
	return clampf(float(_total - _from) / maxf(1.0, _need - _from), 0.0, 1.0)


func _read_visit() -> void:
	var id := GameState.lake_visit()
	if id == "":
		_visit = {}
		return
	var home := _of(id)
	if home.is_empty():
		return
	# No meio do canto mais fundo já aberto do Raso, longe das estrelas dos outros.
	var y := 402.0
	if str(home.band) != "raso":
		y = float(home.y) + 62.0
	elif GameState.lake_place_open("toca"):
		y = 884.0
	elif GameState.lake_place_open("juncos"):
		y = 578.0
	_visit = {"id": id, "x": 180.0, "y": y, "wide": float(home.wide) * 1.08, "tall": float(home.tall) * 1.08, "ph": 0.0, "sp": 0.6, "span": 116.0,
			"px": 180.0, "py": y, "dir": 1.0, "face": 1.0, "pop": 9.0, "open": true, "known": 2, "stars": [], "rare": 0}


func _of(id: String) -> Dictionary:
	if id == "visit":
		return _visit
	for one in _fish:
		if one.id == id:
			return one
	return {}


# --- Entrar e voltar ------------------------------------------------------------------------------------------------

## O mapa aparece. `out` = a pescaria que acabou ({} = nenhuma): conta as estrelas, abre o canto, mostra o raro.
func enter(out: Dictionary = {}) -> void:
	card = ""
	_idle = 0.0
	_finger = -99
	_cues.clear()
	_flies.clear()
	_chest = {}
	_crowned = -1.0
	_wait = 0.0
	var old := {}
	for one in _fish:
		old[one.id] = one
	var old_total := _total
	var old_visit := str(_visit.get("id", ""))
	_read()
	queue_redraw()
	var id := str(out.get("fish", ""))
	var now := _of(id)
	var fresh: Array = out.get("new_stars", [])
	var gold := int(out.get("rare_stars", 0))  # as estrelas do raro voam depois das três
	var caught := bool(out.get("caught", false)) and not now.is_empty() and str(out.get("full", "")) == ""
	if caught and not Motion.reduced:
		var before: Dictionary = old.get(id, {})
		var first := int(before.get("known", 0)) < 2
		var stars: Array = (now.stars as Array).duplicate()
		var known := int(now.known)
		for i: int in fresh:
			now.stars[i] = 0
		now.rare = int(now.rare) - gold
		_total = old_total if not fresh.is_empty() or gold > 0 else _total
		_bar = _bar_goal()
		_coins = GameState.coins
		if first:
			now.known = 1
		_look(float(now.y) - height * 0.4, 0.45)
		_cue(0.55 if first or gold > 0 or not fresh.is_empty() else 0.1, func() -> void:
			now.known = known
			if first:
				now.pop = 0.0
				_burst(Vector2(now.px, now.py - scroll), 14, [Color.WHITE, Color("bdf0ff"), LakePen.SUN])
				Haptics.success())
		for i: int in fresh:
			_cue(0.42 if first else 0.24, func() -> void:
				now.stars[i] = int(stars[i])
				_send("star_on", _star_at(now, i), Vector2(33.0, _top() + 23.0), 34.0, func() -> void:
					_total += 1
					_bump.star = 0.0
					Haptics.tap()))
		for i in gold:
			_cue(0.24, func() -> void:
				now.rare += 1
				_send("star_on", Vector2(float(now.px) + 44.0, _star_at(now, 1).y), Vector2(33.0, _top() + 23.0), 34.0, func() -> void:
					_total += 1
					_bump.star = 0.0
					Haptics.tap()))
		_cue(0.95 if not fresh.is_empty() or gold > 0 else 0.1, func() -> void: _bars())
	elif id != "" and not now.is_empty():
		scroll = clampf(float(now.y) - height * 0.4, 0.0, _max_scroll())
	elif out.is_empty():
		_see_asked()
	_cue(0.05, _next_gate)
	if str(out.get("crown", "")) != "":
		_crown_name = str(LakeStars.rod_of(str(out.crown)).deep)
		_cue(0.3, func() -> void:
			_crowned = 0.0
			Haptics.big())
		_cue(3.4, func() -> void: _crowned = -1.0)
	var visit := str(_visit.get("id", ""))
	if visit != "" and visit != old_visit and not out.is_empty():
		_cue(0.2, _show_visit)


## Uma missão pede um peixe que está mais embaixo: a lagoa desce até ele.
func _see_asked() -> void:
	for id: String in _asked:
		var one := _of(id)
		if not one.is_empty() and bool(one.open) and 0 in (one.stars as Array) and not _shown(float(one.y), -60.0):
			_cue(0.7, func() -> void: _look(float(one.y) - height * FOCUS, 0.9))
			return


func _cue(after: float, action: Callable) -> void:
	_cues.append([0.0 if Motion.reduced else after, action])


func _show_visit() -> void:
	if _visit.is_empty():
		return
	_look(float(_visit.y) - height * 0.42, 0.7)
	_visit.pop = 0.0
	tell("Um raro apareceu!", "rare_3")
	Haptics.success()


## Tem estrela para abrir o próximo canto? O baú vem para a frente, abre e os peixes novos aparecem.
func _next_gate() -> void:
	var id := GameState.lake_place_ready()
	if id == "" or _gates.is_empty() or str(_gates[0].id) != id:
		return
	var gate := _gates[0]
	var steps: Array = []
	_look(float(gate.y) - height * 0.4, 0.8)
	steps.append([0.9, func() -> void: gate.shake = 0.0])
	steps.append([0.4, func() -> void:
		var gift: Dictionary = GameState.open_lake_place(id)
		if gift.is_empty():
			return
		gate["going"] = true
		_tray = 1.0
		_chest = {"t": 0.0, "from": Vector2(150.0, float(gate.y) + 50.0 - scroll), "open": false, "gift": gift}
		_burst(Vector2(180.0, float(gate.y) + 50.0 - scroll), 18, [Color.WHITE, Color("bdf0ff"), Color("8ee06a")], 130.0)
		Haptics.success()])
	steps.append([1.15, func() -> void:
		if _chest.is_empty():
			return
		_chest.open = true
		_burst(Vector2(180.0, height * 0.3), 22, [LakePen.SUN, Color("fff6c8"), Color("ffc93c")], 130.0)
		Haptics.big()
		for i in 6:
			_send("coin", Vector2(180.0, height * 0.3), Vector2(250.0, _top() + 22.0), 26.0, func() -> void:
				_bump.coin = 0.0
				_coins = GameState.coins, i * 0.08)])
	steps.append([1.9, func() -> void:
		var new_rod := str(gate.rod)
		_chest = {}
		if new_rod != "":
			var slot := _slot_of(new_rod)
			_send("rod_head_" + new_rod, Vector2(180.0, height * 0.3), _slot(slot).get_center(), 110.0, func() -> void:
				rod = slot
				_rod_t = 0.0
				_burst(_slot(slot).get_center(), 14, [LakePen.SUN, Color("fff6c8"), Color("ffc93c")])
				Haptics.success())
		var ids: Array = LakeStars.place(id).fish
		var y := 0.0
		for fish_id: String in ids:
			y += float(_of(fish_id).y) / ids.size()
		_look(y - height * 0.42, 0.9)])
	steps.append([0.95, func() -> void:
		_gates.erase(gate)
		_bars()
		for one in _fish:
			if str(one.place) == id:
				one.open = true
				one.pop = 0.0
				if str(one.id) != "fish_golden":
					_burst(Vector2(one.px, one.py - scroll), 10, [Color.WHITE, Color("bdf0ff")])
		var many := (LakeStars.place(id).fish as Array).size()
		tell("%d peixes novos!" % many if many > 1 else "Um peixe raro mora aqui!", "bubbles")
		if GameState.lake_place_ready() != "":
			_cue(1.4, _next_gate)])
	# Entra antes do que já estava na fila (o raro espera o baú).
	for i in steps.size():
		_cues.insert(i, [0.0 if Motion.reduced else steps[i][0], steps[i][1]])


# --- Relógio --------------------------------------------------------------------------------------------------------

func tick(delta: float) -> void:
	if not Motion.reduced:
		_clock += delta
	_card_t += delta
	_hint_t = maxf(0.0, _hint_t - delta)
	_rod_t += delta
	_tray = move_toward(_tray, 0.0 if card != "" else 1.0, delta * 5.0)
	_idle = 0.0 if card != "" or busy() or _finger != -99 else _idle + delta
	for key: String in _bump:
		_bump[key] = float(_bump[key]) + delta
	if not _cues.is_empty():
		_wait += delta
		while not _cues.is_empty() and _wait >= float(_cues[0][0]):
			_wait -= float(_cues[0][0])
			var action: Callable = _cues.pop_front()[1]
			action.call()
		if _cues.is_empty():
			_wait = 0.0
	if not _glide.is_empty():
		_glide.t = float(_glide.t) + delta
		var k := clampf(float(_glide.t) / float(_glide.time), 0.0, 1.0)
		scroll = lerpf(float(_glide.from), float(_glide.to), k * k * (3.0 - 2.0 * k))
		if k >= 1.0:
			_glide = {}
	elif _finger == -99 and absf(_vel) > 4.0:
		scroll += _vel * delta
		_vel *= exp(-delta * 3.6)
	scroll = clampf(scroll, 0.0, _max_scroll())
	_bar = lerpf(_bar, _bar_goal(), 1.0 - exp(-delta * 7.0))
	_drop_line(delta)
	for one in _fish:
		_swim(one, delta)
	if not _visit.is_empty():
		_swim(_visit, delta)
	for gate in _gates:
		gate.shake = float(gate.shake) + delta
		if bool(gate.get("going", false)):
			gate.open = minf(1.0, float(gate.open) + delta / 0.9)
	if not _chest.is_empty():
		_chest.t = float(_chest.t) + delta
	if _crowned >= 0.0:
		_crowned += delta
	for fly in _flies:
		fly.t = float(fly.t) + delta
	for fly in _flies.filter(func(f: Dictionary) -> bool: return float(f.t) >= float(f.time)):
		_flies.erase(fly)
		(fly.done as Callable).call()
	for bit in _bits:
		bit.t = float(bit.t) + delta
	_bits = _bits.filter(func(b: Dictionary) -> bool: return float(b.t) < float(b.life))
	queue_redraw()


func _swim(one: Dictionary, delta: float) -> void:
	one.pop = float(one.pop) + delta
	var held := card != "" and one == _of(card)
	if not held:
		var a: float = _clock * float(one.sp) + float(one.ph)
		one.px = float(one.x) + sin(a) * float(one.span)
		one.py = float(one.y) + sin(a * 2.3) * 7.0
		if one in near:
			one.dir = 1.0 if float(one.px) < TIP.x else -1.0  # olha para a isca
		elif absf(cos(a)) > 0.12:
			one.dir = signf(cos(a))
	one.face = move_toward(float(one.face), float(one.dir), delta * 7.0)


# --- A vara e até onde a linha desce ---------------------------------------------------------------------------------

func _slot_of(id: String) -> int:
	for i in LakeStars.rods().size():
		if str(LakeStars.rods()[i].id) == id:
			return i
	return 0


func _owns(i: int) -> bool:
	return GameState.has_rod(str(LakeStars.rods()[i].id))


## Até onde a linha da vara `i` vai hoje: o fim da água dela ou o começo da parte fechada.
func _limit(i: int) -> float:
	var one: Dictionary = LakeStars.rods()[i]
	var deep := float(one.to)
	for gate in _gates:
		if float(gate.y) > float(one.from) - 100.0 and not bool(gate.get("going", false)):
			deep = minf(deep, float(gate.y) - 34.0)
	return deep


## A isca acompanha o dedo; entrou na água de outra vara que a pessoa tem, a vara troca sozinha.
func _drop_line(delta: float) -> void:
	var eye := scroll + height * FOCUS
	if _glide.is_empty() and not busy():
		for i in range(LakeStars.rods().size() - 1, -1, -1):
			if _owns(i) and (i == 0 or eye > float(LakeStars.rods()[i].from) - 60.0):
				if i != rod:
					rod = i
					_rod_t = 0.0
				break
	var to := clampf(eye, float(LakeStars.rods()[rod].from), _limit(rod))
	hook = to if Motion.reduced else lerpf(hook, to, 1.0 - exp(-delta * 9.0))
	near.clear()
	var band := str(LakeStars.rods()[rod].band)
	var closest: Dictionary = {}
	for one in _fish:
		if not bool(one.open) or str(one.band) != band or str(one.id) == "fish_golden":
			continue
		var away := absf(float(one.y) - hook)
		if away < REACH:
			near.append(one)
		if closest.is_empty() or away < absf(float(closest.y) - hook):
			closest = one
	if near.is_empty() and not closest.is_empty():
		near.append(closest)


func _pick_rod(i: int) -> void:
	card = ""
	var one: Dictionary = LakeStars.rods()[i]
	if not _owns(i):
		for gate in _gates:
			if str(gate.rod) == str(one.id):
				_shake_gate(gate)
		return
	if i != rod:
		rod = i
		_rod_t = 0.0
	Haptics.tap()
	var eye := scroll + height * FOCUS
	if eye < float(one.from) or eye > _limit(i):
		_look(float(one.from) + 40.0 - height * FOCUS, 0.76)


## Pescar onde a isca está: um dos peixes perto dela, de preferência um que ainda tem estrela para dar.
func _cast_here() -> void:
	var bag: Array[String] = []
	for one in near:
		for n in 1 + 2 * (one.stars as Array).count(0) + (6 if str(one.id) in _asked else 0):
			bag.append(str(one.id))
	if not bag.is_empty():
		_fish_for(bag.pick_random())


func _max_scroll() -> float:
	return maxf(0.0, world_end - height + ScreenBar.TALL)


func _look(y: float, seconds: float) -> void:
	_vel = 0.0
	var to := clampf(y, 0.0, _max_scroll())
	if Motion.reduced:
		scroll = to
		_glide = {}
	else:
		_glide = {"from": scroll, "to": to, "t": 0.0, "time": seconds}


func tell(text: String, icon: String) -> void:
	_hint = text
	_hint_icon = icon
	_hint_t = 2.6


func _send(id: String, from: Vector2, to: Vector2, wide: float, done: Callable, late := 0.0) -> void:
	_flies.append({"id": id, "from": from, "to": to, "wide": wide, "t": -late, "time": 0.68, "done": done})


func _burst(at: Vector2, count: int, colors: Array, far := 70.0) -> void:
	if Motion.reduced:
		return
	for i in count:
		_bits.append({"at": at, "dir": Vector2.from_angle(TAU * i / count + randf_range(-0.2, 0.2)) * randf_range(far * 0.5, far), "r": randf_range(2.6, 5.0),
				"color": colors[i % colors.size()], "t": 0.0, "life": randf_range(0.5, 0.85)})


# --- O dedo ---------------------------------------------------------------------------------------------------------

func finger_down(id: int, at: Vector2) -> void:
	if _finger != -99:
		return
	_finger = id
	_finger_at = at
	_travel = 0.0
	_vel = 0.0
	_idle = 0.0
	_held = _spot(at)
	if not busy():
		_glide = {}


func finger_move(id: int, at: Vector2) -> void:
	if id != _finger:
		return
	var by := at - _finger_at
	_finger_at = at
	_travel += by.length()
	if _travel <= SWIPE:
		return
	if not scroll_only and (_held in ["go", "more", "close", "cast"] or _held.begins_with("rod:")):
		return
	_held = ""
	if busy() or card != "":
		return
	scroll = clampf(scroll - by.y, 0.0, _max_scroll())
	_vel = lerpf(_vel, -by.y * 60.0, 0.35)


func finger_up(id: int) -> void:
	if id != _finger:
		return
	_finger = -99
	var hit := _held
	_held = ""
	if scroll_only:
		return
	if _travel <= SWIPE or hit in ["go", "more", "close", "cast"] or hit.begins_with("rod:"):
		if _spot(_finger_at) == hit:
			press(hit)


func drop_finger() -> void:
	_finger = -99
	_held = ""


func _spot(at: Vector2) -> String:
	var names := spots.keys()
	names.reverse()  # o que foi desenhado por último está por cima
	for key: String in names:
		if (spots[key] as Rect2).has_point(at):
			return key
	return ""


## Toca num alvo pelo nome: "fish:<id>", "visit", "gate:<canto>", "rod:<vara>", "cast", "bar", "go", "more", "close", "card", "exit", "book".
func press(hit: String) -> void:
	if hit == "exit":
		game.ask_exit()
		return
	if busy():
		return
	if hit == "book":
		game.open_almanac()
	elif hit == "help":
		game.guide.call("replay")
	elif hit == "more":
		game.open_almanac(str(_of(card).id))
	elif hit == "go":
		_go()
	elif hit == "close" or hit == "":
		card = ""
	elif hit == "bar":
		card = ""
		if not _gates.is_empty():
			_shake_gate(_gates[0])
	elif hit == "visit":
		_open_card("visit")
	elif hit.begins_with("fish:"):
		_tap_fish(hit.trim_prefix("fish:"))
	elif hit.begins_with("gate:"):
		for gate in _gates:
			if str(gate.id) == hit.trim_prefix("gate:"):
				_shake_gate(gate)
	elif hit == "cast":
		_cast_here()
	elif hit.begins_with("rod:"):
		_pick_rod(_slot_of(hit.trim_prefix("rod:")))


func _tap_fish(id: String) -> void:
	var one := _of(id)
	if not bool(one.open) and id not in _asked:
		card = ""
		for gate in _gates:
			if str(gate.id) == str(one.place):
				_shake_gate(gate)
		return
	if id == "fish_golden" and (GameState.inventory.count(LakeFishing.GOLDEN_BAIT) <= 0 or GameState.bait_resting(LakeFishing.GOLDEN_BAIT)):
		card = ""
		tell("Ele só volta amanhã" if GameState.bait_resting(LakeFishing.GOLDEN_BAIT) else "Segredo da vovó: minhoca gorda", "golden_worm")
		return
	_open_card(id)


func _open_card(id: String) -> void:
	if card == id:
		return
	card = id
	_card_t = 0.0
	_hint_t = 0.0
	Haptics.tap()
	_look(float(_of(id).py) - maxf(_top() + 118.0, height * 0.27), 0.36)


func _shake_gate(gate: Dictionary) -> void:
	_look(float(gate.y) - height * 0.42, 0.45)
	gate.shake = 0.0
	Haptics.error()
	var left := int(gate.need) - _total
	if left > 0:
		tell("Falta só 1 estrela!" if left == 1 else "Faltam %d estrelas" % left, "star_on")


func _bait_of(id: String) -> String:
	return str(LakeFishing.species_def(id).bait)


func _go() -> void:
	var id := str(_of(card).id) if card != "" else ""
	if id != "":
		_fish_for(id)


func _fish_for(id: String) -> void:
	var error := GameState.lake_bait_error(_bait_of(id))
	if error != "":
		tell("Acabou! " + str(TackleKit.where("bait", _bait_of(id)).text), _bait_of(id))
		return
	card = ""
	game.cast_for(id)


# --- Desenho --------------------------------------------------------------------------------------------------------

func _top() -> float:
	return game.scene.top if game != null and game.scene != null else 10.0


func _star_at(one: Dictionary, i: int) -> Vector2:
	return Vector2(float(one.px) + (i - 1) * 22.0, float(one.py) + float(one.tall) * 0.5 + 13.0 - scroll)


func _draw() -> void:
	if game == null:
		return
	_pen.begin(self)
	spots.clear()
	_draw_water()
	_draw_shore()
	_draw_scenery()
	_draw_line()
	for one in _fish:
		_draw_fish(one)
	for gate in _gates:
		_draw_gate(gate)
	if not _visit.is_empty():
		_draw_visit()
	_draw_hook()
	_draw_bits()
	_draw_tray()
	if not quiet and (_idle >= HAND_AFTER or (_total == 0 and card == "" and not busy())):
		_draw_hand()
	_draw_bar_top()
	_draw_card()
	_draw_chest()
	_draw_crown()
	for fly in _flies:
		_draw_fly(fly)
	_draw_hint()


func _shown(y: float, half: float) -> bool:
	return y + half > scroll and y - half < scroll + height


func _draw_water() -> void:
	_pen.rect(0, 0, 360, height, LakePen.DEEP)
	_water_piece(SEA, 0.0, SAND, false)
	for i in _middle * 2:
		_water_piece(SEA + SAND + i * MIDDLE, SAND - MIDDLE, MIDDLE, i % 2 == 0)
	_water_piece(SEA + SAND + _middle * 2.0 * MIDDLE, SAND, 1200.0 - SAND, false)
	# Escurece aos poucos com a fundura.
	var tones: Array[Color] = []
	for at: float in [scroll, scroll + height]:
		tones.append(Color(0.01, 0.05, 0.17, 0.55 * clampf((at - SEA - 700.0) / (world_end - SEA - 700.0), 0.0, 1.0)))
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(360, 0), Vector2(360, height), Vector2(0, height)]), PackedColorArray([tones[0], tones[0], tones[1], tones[1]]))
	# Luz entrando pela superfície.
	if scroll < SEA + 440.0:
		for i in 3:
			var x: float = [60.0, 170.0, 285.0][i]
			var w: float = [56.0, 84.0, 46.0][i]
			var a := 0.13 + 0.1 * sin(_clock * 1.2 + i * 2.1)
			var y := SEA - scroll
			draw_polygon(PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w + 96.0, y + 420.0), Vector2(x + 96.0, y + 420.0)]),
					PackedColorArray([Color(1, 1, 0.86, a), Color(1, 1, 0.86, a), Color(1, 1, 0.86, 0), Color(1, 1, 0.86, 0)]))


## Um pedaço da lagoa (`from` e `tall` em u do desenho) posto em `y` do mundo; `flip` = de cabeça para baixo, para emendar.
func _water_piece(y: float, from: float, tall: float, flip: bool) -> void:
	if not _shown(y + tall * 0.5, tall * 0.5):
		return
	draw_set_transform(Vector2(0.0, y - scroll + (tall if flip else 0.0)), 0.0, Vector2(1.0, -1.0 if flip else 1.0))
	draw_texture_rect_region(LakeArt.tex("water"), Rect2(0, 0, 360, tall), Rect2(51.0, from * 2.56, 922.0, tall * 2.56))
	draw_set_transform(Vector2.ZERO)


func _draw_shore() -> void:
	if scroll > SEA + 40.0:
		return
	var y := SEA - scroll
	if y - 330.0 > 0.0:
		_pen.rect(0, 0, 360, y - 330.0 + 2.0, Color("7cc4ee"))
	_pen.shore(y)
	_pen.jetty(y)
	# O Tiro na ponta do deque, abanando o rabo.
	var k := 0.74
	var feet := LakeArt.anchor("pup_wag", "foot")
	var pivot := LakeArt.anchor("pup_wag", "tail")
	_pen.save()
	_pen.move(88.0, y - 59.0)
	_pen.grow(k, k)
	_pen.move(pivot.x - feet.x, pivot.y - feet.y)
	_pen.stamp("pup_tail_%d" % LakePup.tail_frame(sin(_clock * 11.0) * 13.0, 0.0), LakeArt.anchor("pup_tail_0", "foot"))
	_pen.move(-pivot.x, -pivot.y)
	_pen.stamp("pup_wag_blink" if fmod(_clock, 3.1) < 0.12 else "pup_wag", Vector2.ZERO)
	_pen.restore()


func _draw_scenery() -> void:
	if _shown(SEA + 40.0, 70.0):
		var s := LakeArt.size("lily")
		_pen.save()
		_pen.move(325.0, SEA - 4.0 - scroll)
		_pen.turn(0.04 * sin(_clock * 1.3))
		_pen.image("lily", -33.0, 0.0, 66.0, 66.0 * s.y / s.x)
		_pen.restore()
	for one: Array in [["rocks", 22.0, 540.0, 112.0, 1.0], ["rocks", 336.0, 862.0, 118.0, -1.0], ["rock_cave", 300.0, 1070.0, 150.0, 1.0],
			["rock_cave", 34.0, 1510.0, 150.0, 1.0], ["rocks", 330.0, 1632.0, 124.0, -1.0], ["rocks", 25.0, 1994.0, 130.0, 1.0],
			["rock_cave", 326.0, 2300.0, 150.0, -1.0], ["rocks", 326.0, 2446.0, 128.0, -1.0], ["rock_cave", 34.0, 2766.0, 160.0, 1.0]]:
		if _shown(one[2], 80.0):
			_pen.piece(str(one[0]), one[1], float(one[2]) - scroll, one[3], 1.0, one[4])
	# Bolhas subindo devagar.
	for i in 20:
		var k := fposmod(_clock * (0.12 + 0.03 * (i % 3)) + i * 0.37, 1.0)
		var y := 420.0 + i * 118.0 - k * 200.0
		if _shown(y, 10.0):
			var r := 3.0 + (i % 4) * 1.3
			_pen.alpha = sin(PI * k)
			_pen.ring(16.0 + fposmod(i * 0.618, 1.0) * 328.0 + sin(k * 7.0 + i) * 5.0, y - scroll, r, 1.4, Color(1, 1, 1, 0.6))
			_pen.alpha = 1.0


## A vara na mão do Tiro e a linha até a isca.
func _draw_line() -> void:
	var tip := TIP.y - scroll
	if tip > -40.0:
		var id := "rod_flat_" + str(LakeStars.rods()[rod].id)
		var turn := deg_to_rad(-22.0)
		if not Motion.reduced and _rod_t < 0.42:
			turn += 0.6 * exp(-_rod_t * 8.0) * cos(_rod_t * 14.0) * -1.0
		_pen.save()
		_pen.move(104.0, SEA - 72.0 - scroll)
		_pen.turn(turn)
		_pen.piece(id, 59.0, 0.0, 118.0)
		_pen.restore()
	_pen.line(PackedVector2Array([Vector2(TIP.x, maxf(tip, -4.0)), Vector2(TIP.x, hook - scroll - 6.0)]), 1.8, Color("fffae8"))


func _draw_hook() -> void:
	if not _shown(hook, 150.0) or card != "":
		return
	var y := hook - scroll
	var bait := LakeFishing.bait_of(str(LakeStars.rods()[rod].band))
	var ring := LakeArt.anchor(bait, "ring")
	_pen.save()
	_pen.move(TIP.x, y - 8.0)
	_pen.turn(0.08 * sin(_clock * 1.7))
	_pen.grow(0.8, 0.8)
	_pen.stamp(bait, ring)
	_pen.restore()
	var label := "%d m" % maxi(1, roundi((hook - SEA) / 100.0))
	var wide := LakePen.text_width(label, 14) + 16.0
	_pen.box(TIP.x + 24.0, y - 3.0, wide, 22.0, 11.0, Color(0.29, 0.14, 0.03, 0.84))
	_pen.text(label, TIP.x + 24.0 + wide * 0.5, y + 8.5, 14.0, LakePen.CREAM)


## O lugar da vara `i` na caixa de baixo.
func _slot(i: int) -> Rect2:
	return Rect2(17.0 + i * 72.0, _tray_y() + 10.0 - (6.0 if i == rod else 0.0), 66.0, 72.0)


func _tray_y() -> float:
	return height - ScreenBar.TALL - TRAY - 2.0 + (1.0 - _tray) * (TRAY + 30.0)


## A caixa de baixo: três varas (a água de cada uma, ou as estrelas que faltam) e o Pescar.
func _draw_tray() -> void:
	if _tray <= 0.01:
		return
	var y := _tray_y()
	_paper(6.0, y, 348.0, TRAY, 26.0)
	var rods := LakeStars.rods()
	for i in rods.size():
		var one: Dictionary = rods[i]
		var has := _owns(i)
		var on := i == rod
		var at := _slot(i)
		if on and not Motion.reduced and _rod_t < 0.3:
			at.position.y -= 9.0 * sin(PI * _rod_t / 0.3)
		_pen.box(at.position.x, at.position.y, at.size.x, at.size.y, 17.0, Color("ffeda6") if on else (Color("fffdf7") if has else Color("efdcb8")),
				3.0 if on else 2.0, Color("f0a91c") if on else Color("e6c793"))
		var mid := at.get_center().x
		_pen.piece("rod_head_" + str(one.id), mid, at.position.y + 28.0, 42.0, 1.0, 1.0, 1.0, 0.0, Color.WHITE if has else Color(0.16, 0.09, 0.03, 0.42))
		if has:
			_pen.text(str(one.deep), mid, at.position.y + 60.0, 14.0, LakePen.INK)
		else:
			_pen.piece("star_on", mid - 13.0, at.position.y + 60.0, 18.0)
			_pen.text(str(_rod_need(str(one.id))), mid + 7.0, at.position.y + 60.5, 14.0, LakePen.INK)
		if card == "":
			spots["rod:" + str(one.id)] = at.grow(3.0)
	var go := Rect2(236.0, y + 13.0, 106.0, 62.0)
	_green(go, "Pescar", LakeFishing.bait_of(str(rods[rod].band)), _held == "cast", 1.0, 18.0)
	if card == "":
		spots["cast"] = go.grow(5.0)


func _rod_need(id: String) -> int:
	for one: Dictionary in LakeStars.places():
		if str(one.get("rod", "")) == id:
			return int(one.need)
	return 0


func _draw_fish(one: Dictionary) -> void:
	if not _shown(float(one.py), float(one.tall) * 0.5 + 40.0):
		return
	var known := int(one.known) >= 2
	var open := bool(one.open)
	var tint := Color.WHITE if known else (SHADE if open else FAR)
	if known and not open:
		tint.a = 0.7
	if one in near and card == "":
		_pen.glow("gold", float(one.px), float(one.py) - scroll, float(one.wide) * 0.7, 0.4 + 0.08 * sin(_clock * 3.0))
	_body(one, LakeArt.fish_piece(str(one.id)), tint)
	var y := float(one.py) - scroll
	if not known and open and str(one.id) != "fish_golden":
		_pen.text("?", float(one.px), y, 24.0, Color("d6f4ff"))
	elif str(one.id) == "fish_golden" and open and not known:
		_pen.piece("spark", float(one.px) + sin(_clock * 2.0) * 22.0, y - 8.0 + cos(_clock * 1.6) * 8.0, 18.0, 0.5 + 0.5 * sin(_clock * 3.1))
	if open:
		for i in (one.stars as Array).size():
			var at := _star_at(one, i)
			_pen.piece("star_on" if int(one.stars[i]) > 0 else "star_off", at.x, at.y, 22.0)
		if int(one.rare) > 0:
			_pen.piece("rare_3", float(one.px) + 44.0, _star_at(one, 1).y, 21.0)
	if str(one.id) in _asked:
		var hop := absf(sin(_clock * 3.0)) * 4.0
		_pen.disc(float(one.px), y - float(one.tall) * 0.5 - 13.0 - hop, 13.0, LakePen.INK)
		_pen.disc(float(one.px), y - float(one.tall) * 0.5 - 13.0 - hop, 10.8, Color("ffc93c"))
		_pen.text("!", float(one.px), y - float(one.tall) * 0.5 - 13.0 - hop, 18.0, LakePen.INK)
	spots["fish:" + str(one.id)] = Rect2(float(one.px) - 62.0, y - 46.0, 124.0, 100.0)


func _body(one: Dictionary, id: String, tint: Color) -> void:
	var face := float(one.face)
	if absf(face) < 0.12:
		face = 0.12 * (1.0 if float(one.dir) > 0.0 else -1.0)
	var pop := clampf(float(one.pop) / 0.46, 0.0, 1.0)
	var k := 1.0 if pop >= 1.0 else 0.4 + 0.6 * pop + 0.35 * sin(PI * pop)
	var wag := 0.04 * sin(_clock * 3.0 + float(one.ph))
	_pen.piece(id, float(one.px), float(one.py) - scroll, float(one.wide), 1.0, face * k * (1.0 + 0.02 * sin(_clock * 6.0 + float(one.ph))), k, wag * signf(face), tint)


func _draw_visit() -> void:
	if not _shown(float(_visit.py), 70.0):
		return
	var at := Vector2(_visit.px, float(_visit.py) - scroll)
	_pen.glow("gold", at.x, at.y, float(_visit.wide) * 0.72, 0.55 + 0.15 * sin(_clock * 4.0))
	_body(_visit, "shiny_" + str(_visit.id).trim_prefix("fish_"), Color.WHITE)
	for i in 5:
		var k := fposmod(_clock * 0.9 + i * 0.2, 1.0)
		_twinkle(at + Vector2(sin(i * 2.4 + floorf(_clock * 0.9 + i * 0.2)) * 56.0, cos(i * 3.7) * 30.0), 9.0 * sin(PI * k))
	spots["visit"] = Rect2(at.x - 64.0, at.y - 44.0, 128.0, 88.0)


func _twinkle(at: Vector2, r: float) -> void:
	if r < 0.8:
		return
	var points := PackedVector2Array()
	for i in 8:
		points.append(at + Vector2.from_angle(TAU * i / 8.0) * (r if i % 2 == 0 else r * 0.3))
	_pen.poly(points, Color("fff9d2"))


func _draw_gate(gate: Dictionary) -> void:
	var y := float(gate.y)
	var bottom := float(gate.end)
	var gone := float(gate.open)
	# Escuro no canto fechado: dá para ver que tem alguém lá.
	var a := 0.56 * (1.0 - gone)
	var tone := Color(0.02, 0.11, 0.23, a)
	var clear := Color(tone, 0.0)
	var rows := [y + 34.0, y + 64.0, bottom + 8.0, bottom + 40.0]
	var tones := [clear, tone, tone, clear]
	for n in 3:
		if rows[n + 1] > scroll and rows[n] < scroll + height and a > 0.01:
			draw_polygon(PackedVector2Array([Vector2(0, rows[n] - scroll), Vector2(360, rows[n] - scroll), Vector2(360, rows[n + 1] - scroll), Vector2(0, rows[n + 1] - scroll)]),
					PackedColorArray([tones[n], tones[n], tones[n + 1], tones[n + 1]]))
	if not _shown(y + 60.0, 90.0):
		return
	if gone > 0.0:
		return
	var shake := 0.09 * sin(float(gate.shake) * 34.0) * exp(-float(gate.shake) * 6.0)
	_pen.save()
	_pen.move(180.0, y + 54.0 - scroll)
	_pen.turn(shake)
	_paper(-68.0, -29.0, 136.0, 58.0, 20.0)
	var head := str(gate.rod) != ""
	_pen.piece("rod_head_" + str(gate.rod) if head else "chest_closed", -38.0, -2.0, 42.0, 1.0, 1.0, 1.0, 0.04 * sin(_clock * 2.6))
	_pen.text(str(gate.name), -10.0, -11.0, 17.0, LakePen.INK, "left")
	_pen.piece("star_on", 0.0, 11.0, 22.0)
	_pen.text("%d/%d" % [mini(_total, int(gate.need)), int(gate.need)], 14.0, 11.0, 16.0, LakePen.INK, "left")
	_pen.restore()
	spots["gate:" + str(gate.id)] = Rect2(104.0, y + 22.0 - scroll, 152.0, 66.0)


func _paper(x: float, y: float, w: float, h: float, r: float, gold := false) -> void:
	_pen.box(x, y + 4.0, w, h, r, WOOD_DARK)
	_pen.box(x, y, w, h, r, GOLD_PAPER if gold else PAPER, 3.6, GOLD if gold else WOOD)


## A mãozinha: na primeira vez no Pescar; depois, com a pessoa parada, no peixe que está mais perto de ganhar estrela.
func _draw_hand() -> void:
	if _total == 0 and _asked.is_empty():
		var tap := 0.5 + 0.5 * sin(_clock * 5.0)
		_pen.piece("hand", 318.0 + tap * 6.0, _tray_y() + 62.0 + tap * 7.0, 38.0 + tap * 3.0)
		return
	var best: Dictionary = {}
	for one in _fish:
		if bool(one.open) and 0 in one.stars and (best.is_empty() or _shown(float(one.py), 0.0) and not _shown(float(best.py), 0.0)):
			best = one
	for id: String in _asked:
		if not _of(id).is_empty() and _shown(float(_of(id).py), 0.0):
			best = _of(id)
	if best.is_empty() or not _shown(float(best.py), 0.0):
		return
	var k := 0.5 + 0.5 * sin(_clock * 5.0)
	_pen.piece("hand", float(best.px) + 30.0 + k * 8.0, float(best.py) + 36.0 + k * 9.0 - scroll, 38.0 + k * 3.0)


func _draw_bar_top() -> void:
	var y := _top()
	(corner.LakeTabHelp as Control).visible = card == "" and not quiet
	_paper(54.0, y, 172.0, 44.0, 21.0)
	var jump := float(_bump.star)
	_pen.piece("star_on", 72.0, y + 21.0, 34.0 * (1.0 + 0.35 * sin(PI * clampf(jump / 0.3, 0.0, 1.0))))
	var label := "%d/%d" % [_total if _gates.is_empty() else mini(_total, _need), _need]
	_pen.text(label, 92.0, y + 22.0, 18.0, LakePen.INK, "left")
	var from := 92.0 + LakePen.text_width(label, 18) + 8.0
	var wide := 184.0 - from
	_pen.box(from, y + 15.0, wide, 14.0, 7.0, Color("8d5a2b"))
	if _bar > 0.02:
		_pen.box(from, y + 15.0, maxf(14.0, wide * _bar), 14.0, 7.0, Color("ffb92e"))
		_pen.box(from + 4.0, y + 17.0, maxf(6.0, wide * _bar - 8.0), 4.0, 2.0, Color(1, 1, 1, 0.45))
	_pen.piece("chest_closed" if not _gates.is_empty() else "trophy", 204.0, y + 21.0, 31.0)
	spots["bar"] = Rect2(54.0, y - 2.0, 172.0, 50.0)
	_pen.box(229.0, y + 3.0, 63.0, 38.0, 19.0, Color(0.29, 0.14, 0.03, 0.84))
	var coin := float(_bump.coin)
	_pen.piece("coin", 246.0, y + 22.0, 25.0 * (1.0 + 0.3 * sin(PI * clampf(coin / 0.25, 0.0, 1.0))))
	_pen.text(str(_coins), 261.0, y + 22.0, 16.0, LakePen.CREAM, "left", 0.0, LakePen.INK, 28.0)


func _draw_card() -> void:
	if card == "":
		return
	var one := _of(card)
	if one.is_empty():
		card = ""
		return
	var rare := card == "visit"
	var golden := card == "fish_golden"
	var id := str(one.id)
	var known := int(one.known) >= 2 or rare
	var plain := not rare and not golden
	var tall := 76.0 + (LakeTrio.TALL + 8.0 + (LakeTrio.RARE + 8.0 if known else 0.0) if plain else 84.0) + 66.0
	var y := minf(float(one.py) - scroll + float(one.tall) * 0.5 + 42.0, height - ScreenBar.TALL - tall - 8.0)
	var x := 10.0
	var tip := clampf(float(one.px), 40.0, 300.0)
	var k := 1.0 if Motion.reduced else clampf(_card_t / 0.24, 0.0, 1.0)
	var grow := 1.0 if k >= 1.0 else 0.72 + 0.28 * k + 0.09 * sin(PI * k)
	_pen.save()
	_pen.alpha = k
	_pen.grow_at(tip, y, grow, grow)
	_paper(x, y, CARD_W, tall, 26.0, rare)
	var edge := GOLD if rare else WOOD
	_pen.poly(PackedVector2Array([Vector2(tip - 15.0, y + 1.0), Vector2(tip, y - 17.0), Vector2(tip + 15.0, y + 1.0)]), edge)
	_pen.poly(PackedVector2Array([Vector2(tip - 12.0, y + 4.0), Vector2(tip, y - 11.0), Vector2(tip + 12.0, y + 4.0)]), GOLD_PAPER if rare else PAPER)
	var def := LakeFishing.species_def(id)
	var title := Database.item_name(id)
	if rare:
		title += " raro!"
	elif not known:
		title = "Quem será?"
	_pen.text(title, x + 18.0, y + 29.0, 22.0, LakePen.INK, "left", 0.0, LakePen.INK, 270.0)
	var sub := str(def.nick)
	if rare:
		sub = "Só uma chance hoje!"
	elif golden:
		sub = "Sem perder nenhum nó"
	elif known:
		sub = "Seu maior: %s cm" % LakeTrio.cm(float(one.best_cm))
	_pen.text(sub, x + 18.0, y + 53.0, 15.0, LakeWindow.SOFT, "left", 0.0, LakePen.INK, 300.0)
	var row := y + 72.0
	if not plain:
		_pen.alpha = k
		if rare:
			_pen.piece("rare_3", 92.0, row + 34.0, 58.0 + 3.0 * sin(_clock * 4.0))
			for i in LakeStars.rare_stars():
				_pen.piece("star_on", 142.0 + i * 36.0, row + 34.0, 36.0)
			_pen.text("+%d estrelas" % LakeStars.rare_stars(), 202.0, row + 35.0, 20.0, LakePen.INK, "left")
		else:
			_pen.piece("golden_worm", 180.0, row + 34.0, 52.0)
		row += 84.0
	else:
		var inner := CARD_W - 28.0
		LakeTrio.paint(_pen, Rect2(x + 14.0, row, inner, LakeTrio.TALL), id, one.stars, LakeTrio.fills(id, one.stars, float(one.best_q), float(one.best_cm)), k)
		spots["trio"] = Rect2(x + 14.0, row, inner, LakeTrio.TALL)
		row += LakeTrio.TALL + 8.0
		if known:
			LakeTrio.paint_rare(_pen, Rect2(x + 14.0, row, inner, LakeTrio.RARE), id, int(one.rare), k)
			spots["trio_rare"] = Rect2(x + 14.0, row, inner, LakeTrio.RARE)
			row += LakeTrio.RARE + 8.0
	var go := Rect2(x + 14.0, row + 3.0, CARD_W - 28.0, 50.0)
	spots["card"] = Rect2(x, y - 6.0, CARD_W, tall + 12.0)
	if plain:
		var more := Rect2(go.position, Vector2(118.0, 50.0))
		_cream(more, "Ver mais", "book", _held == "more", k)
		go = Rect2(more.end.x + 8.0, more.position.y, go.size.x - 126.0, 50.0)
		spots["more"] = more.grow(3.0)
	_green(go, "Pescar", _bait_of(id), _held == "go", k)
	_pen.piece("wood_close", x + CARD_W - 12.0, y + 6.0, 42.0, k)
	_pen.restore()
	spots["go"] = go.grow(4.0)
	spots["close"] = Rect2(x + CARD_W - 38.0, y - 22.0, 52.0, 52.0)


func _cream(rect: Rect2, text: String, icon: String, down: bool, a: float) -> void:
	var y := rect.position.y + (3.0 if down else 0.0)
	_pen.alpha = a
	_pen.box(rect.position.x, rect.position.y + 4.0, rect.size.x, rect.size.y, 17.0, Color("b98444"))
	_pen.box(rect.position.x, y, rect.size.x, rect.size.y, 17.0, Color("fff3d6"), 2.4, Color("c99352"))
	_pen.piece(icon, rect.position.x + 23.0, y + rect.size.y * 0.5, 27.0, a)
	_pen.alpha = a
	_pen.text(text, rect.position.x + 40.0, y + rect.size.y * 0.5, 17.0, LakePen.INK, "left", 0.0, LakePen.INK, rect.size.x - 46.0)


func _green(rect: Rect2, text: String, icon: String, down: bool, a: float, px := 22.0) -> void:
	var y := rect.position.y + (3.0 if down else 0.0)
	_pen.alpha = a
	_pen.box(rect.position.x, rect.position.y + 4.0, rect.size.x, rect.size.y, 17.0, Color("2f5a0b"))
	_pen.box(rect.position.x, y, rect.size.x, rect.size.y, 17.0, Color("6fbd26"), 2.6, Color("35650d"))
	_pen.box(rect.position.x + 4.0, y + 4.0, rect.size.x - 8.0, rect.size.y * 0.42, 12.0, Color("9bd842"))
	var wide := LakePen.text_width(text, 40) * px / 40.0
	var x := rect.get_center().x + (px - 22.0) * 0.5
	_pen.piece(icon, x - wide * 0.5 - px * 0.5 + 1.0, y + rect.size.y * 0.5, px * 1.36, a)
	_pen.alpha = a
	_pen.text(text, x + 10.0, y + rect.size.y * 0.5, px, Color.WHITE, "center", 5.0, Color("35650d"))


func _draw_chest() -> void:
	if _chest.is_empty():
		return
	var t := float(_chest.t)
	var k := clampf(t / 0.6, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 3.0)
	var at := (_chest.from as Vector2).lerp(Vector2(180.0, height * 0.3), e)
	var turn := 0.0 if t < 0.6 or bool(_chest.open) else 0.15 * sin((t - 0.6) * 26.0)
	if bool(_chest.open):
		_rays(at, 0.8)
	var new_rod := str((_chest.gift as Dictionary).get("rod", ""))
	var shape := "rod_head_" + new_rod if new_rod != "" else ("chest_open" if bool(_chest.open) else "chest_closed")
	_pen.piece(shape, at.x, at.y, lerpf(46.0, 128.0, e) * (1.0 + 0.12 * sin(PI * k)), 1.0, 1.0, 1.0, turn)
	if not bool(_chest.open):
		return
	var gift: Dictionary = _chest.gift
	var parts: Array = [["coin", "+%d" % int(gift.coins)]]
	for item: String in gift.items:
		parts.append([item, "+%d" % int(gift.items[item])])
	if str(gift.piece) != "":
		parts.append(["piece_" + str(gift.piece), str(Database.fishing.pieces[str(gift.piece)].name)])
	if new_rod != "":
		_pen.word(str(Database.fishing.rods[new_rod].name) + "!", LakePen.SUN, at.y + 136.0, 1.0, 330.0)
	var wide := 0.0
	for part: Array in parts:
		wide += 46.0 + LakePen.text_width(str(part[1]), 40) * 26.0 / 40.0 + 14.0
	var x := 180.0 - wide * 0.5
	for part: Array in parts:
		var art := LakeArt.size(str(part[0]))
		_pen.piece(str(part[0]), x + 20.0, at.y + 92.0, 38.0 * art.x / maxf(art.x, art.y))
		var text_w := LakePen.text_width(str(part[1]), 40) * 26.0 / 40.0
		_pen.text(str(part[1]), x + 44.0 + text_w * 0.5, at.y + 93.0, 26.0, LakePen.CREAM, "center", 5.5)
		x += 46.0 + text_w + 14.0


func _rays(at: Vector2, a: float) -> void:
	_pen.texture(load(RAYS) as Texture2D, at.x, at.y, 420.0, a * 0.7, 1.0, 1.0, _clock * 0.25)


func _draw_crown() -> void:
	if _crowned < 0.0:
		return
	var k := clampf(_crowned / 0.5, 0.0, 1.0)
	var at := Vector2(180.0, height * 0.36)
	_rays(at, k)
	_pen.piece("trophy", at.x, at.y, 150.0 * (k + 0.25 * sin(PI * k)))
	_pen.word("Mestre do %s!" % _crown_name, LakePen.SUN, at.y + 104.0, k, 330.0)
	_pen.piece("coin", 150.0, at.y + 148.0, 36.0 * k)
	_pen.text("+%d" % int(LakeStars.data().crown.coins), 200.0, at.y + 149.0, 26.0 * maxf(0.1, k), LakePen.CREAM, "center", 5.5)


func _draw_fly(fly: Dictionary) -> void:
	var k := clampf(float(fly.t) / float(fly.time), 0.0, 1.0)
	if float(fly.t) < 0.0:
		return
	var from: Vector2 = fly.from
	var to: Vector2 = fly.to
	var e := k * k * (3.0 - 2.0 * k)
	var at := from.lerp(to, e) + Vector2(0.0, 40.0 * sin(PI * k) * (1.0 - k))
	_pen.piece(str(fly.id), at.x, at.y, float(fly.wide) * (0.75 + 0.8 * sin(PI * minf(1.0, k * 1.4)) * (1.0 - k)), 1.0, 1.0, 1.0, k * 0.4)


func _draw_bits() -> void:
	for bit in _bits:
		var k := float(bit.t) / float(bit.life)
		var at: Vector2 = (bit.at as Vector2) + (bit.dir as Vector2) * (1.0 - pow(1.0 - k, 2.5)) + Vector2(0.0, 18.0 * k * k)
		_pen.disc(at.x, at.y, float(bit.r) * (1.0 - k), bit.color)


func _draw_hint() -> void:
	if _hint_t <= 0.0:
		return
	var a := clampf(_hint_t / 0.2, 0.0, 1.0) * (1.0 if Motion.reduced else clampf((2.6 - _hint_t) / 0.18, 0.0, 1.0))
	var wide := minf(336.0, LakePen.text_width(_hint, 16) + 62.0)
	var y := _top() + 60.0 - (1.0 - a) * 12.0
	_pen.alpha = a
	_pen.box(180.0 - wide * 0.5, y, wide, 40.0, 18.0, PAPER, 3.0, LakePen.INK)
	var art := LakeArt.size(_hint_icon)
	_pen.piece(_hint_icon, 180.0 - wide * 0.5 + 25.0, y + 20.0, 28.0 * art.x / maxf(1.0, maxf(art.x, art.y)), a)
	_pen.alpha = a
	_pen.text(_hint, 180.0 - wide * 0.5 + 45.0, y + 20.5, 16.0, LakePen.INK, "left", 0.0, LakePen.INK, wide - 58.0)
	_pen.alpha = 1.0
