class_name LakeFight
extends RefCounted
## A briga: argola na patinha. Porte da parte da briga de `tools/lab_briga/tela.js`.

const STEP := 1.0 / 60.0
const SIZES := {"tug": [76.0, 102.0], "orbit": [66.0, 97.0]}  ## [patinha, argola]
const PLAIN_SIZE := [80.0, 118.0]
const GAIN := 1.2
const MAX_GAIN := 10.0
const EDGE := 24.0
const BOTTOM := 45.0
const OVER_SECONDS := 1.3
const KNOT_WORDS := {"red": "Solte mais cedo!", "off": "Fique na patinha!", "free": "Segure e siga!", "edge": "Leve para o verde!", "idle": "Sacuda mais!"}

const LIE := Color("e6c2ff")
const HEHE := Color("d9a8ff")
const SPRAY := Color(235.0 / 255.0, 250.0 / 255.0, 1.0, 0.8)
const DUST := Color(1.0, 246.0 / 255.0, 222.0 / 255.0, 0.9)
const SURFACE := Color("f4fdff")
const BUBBLE := Color("dff8ff")
const FLASH := Color("fffbd0")
const LINE_CREAM := Color("fff3d6")
const LINE_STEEL := Color("c9dcea")
const YELLOW := Color("ffd93b")
const ORANGE := Color("ff9a2e")
const HOT := Color("ff4a36")
const ROPE := Color("d9a760")
const BRAID := Color("ffe9b8")
const GOAL_RED := Color("ff3b2e")
const RIVER := Color("08243f")
const BEAD := Color("fff2d1")
const DOT_INK := Color(74.0 / 255.0, 36.0 / 255.0, 8.0 / 255.0, 0.6)
const TRACK_SHADE := Color(5.0 / 255.0, 28.0 / 255.0, 55.0 / 255.0, 0.42)
const BLUE_RING := Color("5ccdff")
const BLUE_SHINE := Color("d6f4ff")
const OK_GREEN := Color("a6ff66")
const OK_GOLD := Color("ffe15a")
const PANEL_SHADE := Color(74.0 / 255.0, 36.0 / 255.0, 8.0 / 255.0, 0.4)
const PANEL_EDGE := Color("9a6430")
const NICK := Color("7a4a1c")
const KNOT_GOLD := Color("ffc93c")
const KNOT_SHINE := Color("fff6c8")
const KNOT_GONE := Color("b9a58a")
const FLEE := Color("ffd0c6")

var scene: LakeScene
var word := ""
var freeze := ""  ## "toque" | "solte": a primeira vez congela

var duel: LakeDuel
var _title := ""
var _nick := ""
var _zone := "raso"
var _rod := ""
var _acc := 0.0
var _alpha := 1.0  ## quanto do passo seguinte já passou (suaviza a patinha)
var _toque_want := false  ## a aula do toque espera o botão chegar ao meio
var _lesson_steps := 0  ## passos que o motor anda a cada toque da aula
var _over_left := 0.0
var _handed := false  ## o cartão já foi pedido

# O dedo.
var _at := Vector2.ZERO
var _anchor := Vector2.ZERO
var _ring0 := Vector2.ZERO
var _gain_left := GAIN
var _gain_right := GAIN
var _gain_down := GAIN
var _gain_up := GAIN
var _finger_phase := ""
var _tap_spot := Vector2.ZERO
var _tapped := false

# Só enfeite.
var _bubbles: Array[Dictionary] = []
var _falls: Array[Dictionary] = []
var _learned := {}
var _squash := 0.0
var _squash_v := 0.0
var _btn := 0.0
var _wide := 80.0
var _wide_v := 0.0
var _tap_at := -9.0
var _jolt := 0.0
var _record := false
var _white := 0.0
var _touch_pop := 0.0
var _why := ""
var _moves := 0
var _play_for := 0.0
var _first := false
var _begun_at := -1.0
var _ok := 0.0
var _gold := 0.0
var _ring_pop := 0.0
var _ring_show := 0.0
var _red := 0.0
var _red_a := 0.0
var _flash := 0.0
var _word_color := LakePen.CREAM
var _word_age := 0.0
var _knot := 0.0
var _perfect := 0.0
var _power := 0.0
var _off_for := 0.0
var _turned := 0.0
var _lies := 0
var _lie_on := false
var _fish_x := 180.0
var _fish_y := 0.0
var _fish_v := 0.0
var _face := 1.0
var _face_s := 1.0
var _pull := 0.0
var _rage := 0
var _rage_age := 9.0
var _bend := 0.0
var _bend_v := 0.0
var _super := 0.0
var _heave := 0.0
var _calm := 0.0
var _dust := 0.0
var _enter := {}  ## {t, y, size}; {} = já chegou
var _dissolve := 0.0
var _hooked := 0.0
var _hook_word := ""
var _burst_at := -9.0
var _bubble_wait := 0.0
var _rock_shake := 0.0
var _shown := 0
# --- o peixe que cresce ---
var _grow: LakeGrowth          ## null = este peixe não tem estrelas (lendas e o dourado)
var _grow_well := false        ## já pescou bem este peixe: o gigante está valendo
var _grow_q := 0.0             ## a barra mostrada, andando até a de verdade
var _grow_seen := 0.0          ## a última qualidade lida
var _grow_cm := 0.0            ## os centímetros na hora do último salto
var _grow_pop := 0.0
var _grow_down := 0.0
var _grow_stars: Array[bool] = [false, false]
var _star_pop: Array[float] = [0.0, 0.0]
var _star_word := ""
var _star_age := 9.0
var _tags: Array[Dictionary] = []  ## "+4 cm" e "encolheu" subindo ao lado do peixe
var _flow := 0.0
var _spin := 1
var _end := Vector2.ZERO


func _init(p_scene: LakeScene) -> void:
	scene = p_scene
	for i in 16:
		_bubbles.append({"x": float((i * 97) % 350 + 5), "y": float((i * 53) % 420), "r": 1.6 + (i % 4) * 0.8, "v": 12.0 + (i % 5) * 5.0})


## Começa a briga com o peixe de `run.duel`. `from` = {x, y, size, perfect, clean} de onde ele estava na lagoa; {} = direto.
func begin(from: Dictionary) -> void:
	duel = scene.run.duel
	_reset()
	var def := LakeFishing.species_def(duel.id)
	_title = str(Database.fishing.legends[duel.id].name) if LakeFishing.is_legend(duel.id) else Database.item_name(duel.id)
	_nick = str(def.nick)
	_zone = str(def.zone)
	_rod = str(scene.run.plan.rod)
	if from.is_empty():
		scene.pup.reset("mouth", "pull_3")
	_fish_y = _fish_depth()
	_wide = _sizes()[0]
	_first = not scene.knows("fought")
	scene.finger = LakeScene.NO_FINGER  # o dedo que fisgou não segura a argola
	scene.fx.clear()
	if from.is_empty():
		return
	var at := Vector2(float(from.x), float(from.y))
	_fish_x = at.x
	_fish_y = at.y
	_face = -1.0
	_face_s = -1.0
	_enter = {"t": 1.0 if scene.reduced else 0.0, "y": scene.height - 104.0 - scene.safe_bottom, "size": float(from.size)}
	_dissolve = 0.2 if scene.reduced else 0.25  # a água da lagoa vira a água da briga
	_hooked = 0.5
	_hook_word = "Perfeito!" if bool(from.perfect) else "Fisgou!"
	if bool(from.clean) and not scene.reduced:  # chamou sem susto: a força do Tiro já começa na metade
		for i in 9:
			scene.fx.add("fly", at.x, at.y, {"aim": at.x + (i - 4) * 16.0, "life": 0.55 + i * 0.03, "r": 5.0})
	scene.fx.drops(at.x, at.y, 10, 80.0)


func _reset() -> void:
	freeze = ""
	word = ""
	_acc = 0.0
	_alpha = 1.0
	_toque_want = false
	_lesson_steps = 0
	_over_left = 0.0
	_handed = false
	_finger_phase = ""
	_tapped = false
	_falls.clear()
	_learned.clear()
	_squash = 0.0
	_squash_v = 0.0
	_btn = 0.0
	_wide_v = 0.0
	_tap_at = -9.0
	_jolt = 0.0
	_record = false
	_white = 0.0
	_touch_pop = 0.0
	_why = ""
	_moves = 0
	_play_for = 0.0
	_begun_at = -1.0
	_ok = 0.0
	_gold = 0.0
	_ring_pop = 0.0
	_ring_show = 0.0
	_red = 0.0
	_red_a = 0.0
	_flash = 0.0
	_word_color = LakePen.CREAM
	_word_age = 0.0
	_knot = 0.0
	_perfect = 0.0
	_power = 0.0
	_off_for = 0.0
	_turned = 0.0
	_lies = 0
	_lie_on = false
	_fish_x = 180.0
	_fish_v = 0.0
	_face = 1.0
	_face_s = 1.0
	_pull = 0.0
	_rage = 0
	_rage_age = 9.0
	_bend = 0.0
	_bend_v = 0.0
	_super = 0.0
	_heave = 0.0
	_calm = 0.0
	_dust = 0.0
	_enter = {}
	_dissolve = 0.0
	_hooked = 0.0
	_hook_word = ""
	_burst_at = -9.0
	_bubble_wait = 0.0
	_rock_shake = 0.0
	_shown = 0
	_grow = null if LakeStars.goals(duel.id).is_empty() or not LakeStars.active() else scene.run.growth
	_grow_well = bool(scene.run.plan.fish[scene.run.hooked].get("well", false))
	_grow_q = _grow.q if _grow != null else 0.0
	_grow_seen = _grow_q
	_grow_cm = LakeGrowth.cm_of(duel.id, LakeGrowth.size_of(_grow_q, _grow_well)) if _grow != null else 0.0
	_grow_pop = 0.0
	_grow_down = 0.0
	_grow_stars = [false, false]
	_star_pop = [0.0, 0.0]
	_star_word = ""
	_star_age = 9.0
	_tags.clear()
	_flow = 0.0
	_spin = 1


func update(delta: float) -> void:
	_advance(delta)
	_animate(delta)
	if scene.mode == "over" and not _handed:
		_over_left -= delta
		if _over_left <= 0.0:
			_handed = true
			scene.game.fight_over()


# --- O dedo ---------------------------------------------------------------------------------------------------------

func down(at: Vector2, first: bool) -> void:
	if scene.mode != "fight":
		return
	if not first:  # no azul todo dedo conta; fora dele, só o primeiro
		if duel.phase == "pull":
			_tap_at_spot(at)
			scene.run.tap()
			_events()
		return
	_at = at
	_tap_at_spot(at)
	scene.run.press()
	_anchor_finger()
	_events()


func move(at: Vector2) -> void:
	var by := at - _at
	_at = at
	if scene.mode != "fight" or not duel.holding:
		return
	if duel.phase != _finger_phase:
		_at -= by
		_anchor_finger()
		_at = at
	if duel.phase == "pull":
		_tap_at_spot(at)
		scene.run.move(by.x * GAIN, by.y * GAIN)
	else:
		var off := at - _anchor
		var gx := _gain_right if off.x >= 0.0 else _gain_left
		var gy := _gain_down if off.y >= 0.0 else _gain_up
		var want := Vector2(_ring0.x + off.x * gx, _ring0.y + off.y * gy)
		var limit := Vector2(float(duel.base.ring_x), float(duel.base.ring_y))
		var held := want.clamp(-limit, limit)
		# Passou do fim do curso: o ponto de partida vai junto, e voltar responde na hora.
		if held.x != want.x:
			_anchor.x = at.x - (held.x - _ring0.x) / gx
		if held.y != want.y:
			_anchor.y = at.y - (held.y - _ring0.y) / gy
		scene.run.move(held.x - duel.ring_x, held.y - duel.ring_y)
	_events()


func up() -> void:
	if scene.mode != "fight":
		return
	var was := duel.holding
	scene.run.release()
	if freeze == "solte" and was:
		freeze = ""
		scene.learn("red")
	_events()


## Com a patinha do Tiro cheia, tocar nele (ou nela) chama a força. Verdadeiro se o toque era isso.
func tap_dog(at: Vector2) -> bool:
	if scene.mode != "fight" or duel.power < 1.0:
		return false
	var dog := Vector2(scene.pup.x + 6.0, scene.surface - 98.0)
	if at.distance_to(dog) >= 52.0 and at.distance_to(Vector2(332.0, scene.top + 24.0)) >= 30.0:
		return false
	if not scene.run.tap_dog():
		return false
	_events()
	return true


func _tap_at_spot(at: Vector2) -> void:
	_tap_spot = at
	_tapped = true


## 1:1 vezes 1,2; se não couber até a borda, sobe o necessário.
func _gain(need: float, room: float, hard: float) -> float:
	return clampf(need / maxf(maxf(room, hard * 0.6), 10.0), GAIN, MAX_GAIN)


## Ancora o dedo onde a argola está e mede quanto cabe até cada borda. Vale a cada troca de fase.
func _anchor_finger() -> void:
	_anchor = _at
	_ring0 = Vector2(duel.ring_x, duel.ring_y)
	_finger_phase = duel.phase
	var wide := float(duel.base.region.x) + 6.0  # o alcance que o dedo precisa ter
	var deep := float(duel.base.region.y) + 6.0
	_gain_right = _gain(wide - duel.ring_x, 360.0 - EDGE - _at.x, 360.0 - _at.x)
	_gain_left = _gain(wide + duel.ring_x, _at.x - EDGE, _at.x)
	_gain_down = _gain(deep - duel.ring_y, scene.height - BOTTOM - scene.safe_bottom - _at.y, 0.0)
	_gain_up = _gain(deep + duel.ring_y, _at.y - 80.0, _at.y)


# --- Os passos do motor ---------------------------------------------------------------------------------------------

func _step_once() -> void:
	scene.step()
	_events()
	if duel.holding and duel.phase != _finger_phase and scene.holding():
		_anchor_finger()
	if freeze != "" or scene.mode != "fight":
		return
	if _toque_want:
		if duel.phase != "pull":
			_toque_want = false
		elif duel.pull_clock() >= 0.25:
			freeze = "toque"
			_toque_want = false
			_lesson_steps = 0
	# o vermelho congela um instante depois (dentro da tolerância), já com a patinha e o "Solte!" na tela
	if duel.holding and duel.danger() == 2 and duel.red_hold() > 0.1 and not duel.hidden and not scene.knows("red"):
		freeze = "solte"


func _advance(delta: float) -> void:
	if freeze == "toque" and _lesson_steps > 0:  # aula: cada toque anda um pouquinho
		_acc += delta
		while _acc >= STEP and _lesson_steps > 0:
			_lesson_steps -= 1
			_step_once()
			_acc -= STEP
		_alpha = 1.0
		return
	if scene.mode != "fight" or freeze != "":
		_alpha = 1.0
		return
	_acc += delta
	while _acc >= STEP and scene.mode == "fight" and freeze == "":
		_step_once()
		_acc -= STEP
	if freeze != "" or scene.mode != "fight":
		_acc = 0.0
	_alpha = 1.0 if freeze != "" else _acc / STEP


# --- O que o motor conta --------------------------------------------------------------------------------------------

## Acerto na patinha: poucas faíscas, da borda de fora do anel para fora. No azul saem de fora do anel do tempo.
func _burst(color: Color, count: int, at := Vector2.INF) -> void:
	if scene.reduced or scene.clock - _burst_at < 0.36:
		return
	_burst_at = scene.clock
	if at == Vector2.INF:
		at = Vector2(180.0 + duel.paw_x, scene.mid + duel.paw_y)
	var from: float = 100.0 if duel.phase == "pull" else _sizes()[1] * float(duel.d.reach) / 2.0 + 16.0
	for i in count:
		var a := TAU * i / count + randf() * 0.4
		var v := 80.0 + randf() * 40.0
		scene.fx.add("star" if i % 3 == 0 else "dot", at.x + cos(a) * from, at.y + sin(a) * from,
				{"vx": cos(a) * v, "vy": sin(a) * v, "color": color, "r": 2.4 + randf() * 1.8, "rot": a, "spin": 4.0, "life": 0.35})


func _events() -> void:
	if duel.events.is_empty():
		return
	var list := duel.events.duplicate()
	duel.events.clear()
	var fx := scene.fx
	var pup := scene.pup
	var mid := scene.mid
	var px := 180.0 + duel.paw_x
	var py := mid + duel.paw_y
	for e: Dictionary in list:
		match str(e.type):
			"round":
				_ring_pop = 1.0
				pup.kick(6.0)
				pup.hop(9.0)
				if _begun_at < 0.0:
					_begun_at = duel.time
					scene.learn("fought")
			"on":
				if duel.style != "tug":
					_burst(LakePen.GOOD, 8)
					_ring_pop = 1.0
					_squash_v += 3.0
			"gold":
				_ring_pop = 0.8
			"hop":
				_squash_v -= 7.0
				_moves += 1
			"land":
				_squash_v += 7.0
				if not scene.reduced:
					for i in 6:
						var side := -1.0 if i < 3 else 1.0
						fx.add("dot", px + side * 48.0, py + 34.0, {"vx": side * (30.0 + i % 3 * 28.0), "vy": -10.0, "color": SPRAY, "r": 4.0, "life": 0.35})
			"turn":
				_burst(LakePen.CREAM, 6)
				_moves += 1
			"halt":  # parada de um truque do peixe
				_squash_v += 4.0
			"stop":  # o azul acabou: comemora o total
				var n := int(e.n)
				var best := scene.count("taps")
				_record = n >= 8 and n > best
				if n > best:
					scene.learn("taps", n)
				freeze = ""
				_toque_want = false
				_lesson_steps = 0
				_word_age = 0.0
				_burst_at = -9.0
				pup.hop(15.0)
				_burst(LakePen.SUN, 10, Vector2(180.0, mid + 8.0))
				fx.drops(_fish_x, _fish_y, 4, 70.0)
			"warn":
				_squash_v += 4.0
			"red":
				_squash_v += 6.0
				pup.kick(6.0, 1.5)
			"letgo":
				_burst(LakePen.SUN, 10)
				_squash_v -= 4.0
				pup.kick(-7.0, 1.6)
			"perfect":
				_perfect = 0.6
				_burst(LakePen.SUN, 10)
			"pull":
				_tap_at = -9.0
				_ring_pop = 0.0
				_word_age = 0.0
				for i in range(fx.parts.size() - 1, -1, -1):  # no azul some tudo
					if fx.parts[i].kind != "coin":
						fx.parts.remove_at(i)
				_toque_want = not scene.knows("blue")
			"pump":
				_tap_at = scene.clock
				_bend_v += 7.0
				pup.kick(7.0, -1.6)
				_super = 0.3
				_fish_v -= 260.0
				_jolt = 1.0
				_squash_v = 0.0
				_burst(LakePen.SKY, 4, Vector2(180.0, mid + 8.0))
				fx.drops(_fish_x, _fish_y, 4, 70.0)
				var spot := _tap_spot if _tapped else Vector2(180.0, mid)
				fx.add("ring", spot.x, spot.y, {"life": 0.3})
				if freeze == "toque" or _toque_want:
					if int(e.n) >= 3:
						freeze = ""
						_toque_want = false
						_lesson_steps = 0
						scene.learn("blue")
					elif freeze == "toque":
						_lesson_steps += 6
			"touch":
				scene.shake = maxf(scene.shake, 0.2)
				_touch_pop = 0.25
				_white = 0.22
			"fury":
				scene.shake = maxf(scene.shake, 0.3)
				_squash_v += 5.0
			"power":
				_power = 1.0
				_super = 0.6
				pup.kick(9.0)
				pup.hop(12.0)
				fx.sparks(pup.x + 6.0, scene.surface - 98.0, LakePen.SUN, 18, 30.0, 170.0)
			"snap":
				_knot = 1.2
				_why = str(e.why)
				scene.shake = maxf(scene.shake, 0.4)
				pup.kick(-10.0, 2.4)
				_falls.append({"x": _knot_x(int(e.knots)), "y": scene.top + 24.0, "vx": 30.0, "vy": -90.0, "t": 0.0})
			"goal":
				_burst(LakePen.GOOD, 10)
				_squash_v -= 4.0
				_learned["tug"] = true
			"stuck":
				_rock_shake = 0.2
				fx.chips(px, mid + 54.0, 5)
			"shake":
				_rock_shake = 0.16
				_word_age = 0.14
				fx.chips(px, mid + 52.0, 2)
			"unstuck":
				fx.chips(px, mid + 54.0, 9)
				_burst(LakePen.GOOD, 8)
			"dig":
				_rock_shake = 0.3
				scene.shake = maxf(scene.shake, 0.15)
				fx.chips(px, mid + 54.0, 7)
			"hehe":
				_burst(HEHE, 6)
			"leap":
				_moves += 1
				_squash_v -= 8.0
				fx.add("splash", px, mid + 48.0, {"r": 56.0, "life": 0.35})
			"splash":
				_squash_v += 9.0
				fx.add("splash", px, mid + 48.0, {"r": 80.0, "life": 0.35})
				fx.drops(px, mid + 60.0, 6, 120.0)
			"spark":
				_squash_v += 2.5
			"shock":
				_flash = 0.22
				scene.shake = maxf(scene.shake, 0.25)
				if not scene.reduced:
					for i in 5:
						var a := i * 1.26 - 0.3
						fx.add("bolt", px + cos(a) * 92.0, py + sin(a) * 82.0, {"r": 30.0, "life": 0.3})
			"prize_got":
				fx.sparks(180.0 + float(e.x), mid + float(e.y), LakePen.SUN, 6, 24.0, 80.0)
				fx.add("coin", 180.0 + float(e.x), mid + float(e.y), {"life": 0.6})
			"prize_gone":
				fx.drops(180.0 + float(e.x), mid + float(e.y), 5)
			"won":
				_finish()
				fx.sparks(180.0, scene.surface, LakePen.SUN, 20, 20.0, 190.0)
				fx.add("splash", _fish_x, scene.surface, {"r": 110.0, "life": 0.6})
			"lost":
				_finish()


## Acabou a briga: entrega na hora e deixa a festa passar antes do cartão.
func _finish() -> void:
	if scene.mode != "fight":
		return
	scene.mode = "over"
	freeze = ""
	_over_left = OVER_SECONDS
	_end = Vector2(_fish_x, _fish_y)
	scene.game.fight_ended()


# --- Enfeites: molas, palavra, peixe --------------------------------------------------------------------------------

func _sizes() -> Array:
	return SIZES.get(duel.style, PLAIN_SIZE)


## Em tela baixa o peixe encolhe um pouco para caber entre a água e a palavra.
func _fish_scale() -> float:
	var grown := 1.0 if _grow == null else 0.66 + 0.68 * LakeGrowth.size_of(_grow_q, _grow_well)
	if _grow_pop > 0.0 and not scene.reduced:
		grown *= 1.0 + 0.07 * _grow_pop * sin(scene.clock * 22.0)
	return clampf((scene.mid - 166.0 - scene.surface - 24.0) / 80.0, 0.75, 1.0) * LakeArt.fight_scale(duel.id) * grown


## A barra, o peixe e as plaquinhas acompanham a qualidade da pescaria.
func _animate_growth(delta: float) -> void:
	if _grow == null:
		return
	_grow_q = _grow.q if scene.reduced else lerpf(_grow_q, _grow.q, minf(1.0, delta * 7.0))
	_grow_pop = maxf(0.0, _grow_pop - delta * 3.4)
	_grow_down = maxf(0.0, _grow_down - delta)
	_star_age += delta
	for i in 2:
		_star_pop[i] = maxf(0.0, _star_pop[i] - delta * 2.2)
	for i in range(_tags.size() - 1, -1, -1):
		_tags[i].t += delta
		if _tags[i].t > 0.9:
			_tags.remove_at(i)
	if _grow.q < _grow_seen - 0.0001:
		_grow_down = 0.5
	_grow_seen = _grow.q
	var cm := LakeGrowth.cm_of(duel.id, LakeGrowth.size_of(_grow.q, _grow_well))
	var step := maxf(1.0, LakeGrowth.giant_cm(duel.id) * 0.05)
	if cm >= _grow_cm + step:
		_tags.append({"t": 0.0, "text": "+%s cm" % LakeTrio.cm(cm - _grow_cm), "up": true})
		_grow_cm = cm
		_grow_pop = 1.0
	elif cm <= _grow_cm - step:
		if _tags.is_empty() or bool(_tags[-1].up):
			_tags.append({"t": 0.0, "text": "encolheu", "up": false})
		_grow_cm = cm
	var reached: Array[bool] = [_grow.q >= float(LakeGrowth.cfg().well), _grow_well and _grow.q >= LakeGrowth.giant_quality()]
	for i in 2:
		if reached[i] and not _grow_stars[i]:
			_star_pop[i] = 1.0
			_star_word = "Gigante!" if i == 1 else "Pescou bem!"
			_star_age = 0.0
			Haptics.success()
			if not scene.reduced:
				scene.fx.sparks(180.0, _star_y(), LakePen.SUN, 18)
		_grow_stars[i] = reached[i]


func _star_y() -> float:
	return (scene.surface + scene.mid - 150.0) * 0.5


func _draw_growth_fx(pen: LakePen, fish: Dictionary) -> void:
	for tag in _tags:
		var k := float(tag.t) / 0.9
		pen.alpha = minf(1.0, (1.0 - k) * 2.5)
		pen.text(str(tag.text), clampf(float(fish.x) + 46.0, 70.0, 290.0), float(fish.y) - 30.0 - 34.0 * k, 19.0, Color("ffe27a") if tag.up else Color("ff8a76"), "center", 4.5, LakePen.INK)
		pen.alpha = 1.0
	if _star_age < 1.15 and _star_word != "":
		var pop := 1.0 if scene.reduced else scene.fx.word_pop(_star_age)
		var gone := clampf((1.15 - _star_age) / 0.2, 0.0, 1.0)
		pen.piece("star_on", 180.0, _star_y() - 34.0, 66.0 * pop, gone)
		if gone >= 1.0:
			pen.word(_star_word, LakePen.SUN, _star_y() + 16.0, pop)


## Aula: onde fica a placa do tamanho, em u.
func size_rect() -> Rect2:
	return Rect2(86.0, scene.top - 2.0, 160.0, 56.0)


## Aula: o peixe já cresceu e é a folga depois dos toques (nenhum perigo à vista).
func grew_at_rest() -> bool:
	return _grow != null and duel.phase == "cheer" and _grow.q > 0.12


## A placa do tamanho: nome, centímetros e a barra com as estrelas que ela alcança.
func _draw_size(pen: LakePen) -> void:
	var x := 86.0
	var y := scene.top - 2.0
	var rare := LakeArt.shiny == duel.id
	pen.box(x, y + 3.0, 160.0, 56.0, 14.0, PANEL_SHADE)
	pen.box(x, y, 160.0, 56.0, 14.0, LakePen.CREAM, 2.6, PANEL_EDGE)
	if rare:
		pen.piece("rare_3", x + 15.0, y + 15.0, 26.0)
	var size := LakeGrowth.size_of(_grow_q, _grow_well)
	var cm := "%d cm" % roundi(LakeGrowth.cm_of(duel.id, size))
	var cm_w := LakePen.text_width(cm, 17.0)
	var from := x + (29.0 if rare else 12.0)
	pen.text(_title, from, y + 16.0, 16.0, LakePen.INK, "left", 0.0, LakePen.INK, x + 148.0 - cm_w - 8.0 - from)
	pen.save()
	pen.move(x + 148.0, y + 16.0)
	pen.grow(1.0 + 0.25 * _grow_pop, 1.0 + 0.25 * _grow_pop)
	pen.text(cm, -cm_w, 0.0, 17.0, Color("d8402a") if _grow_down > 0.0 else Color("c96a00"), "left")
	pen.restore()
	var left := x + 13.0
	var wide := 134.0
	var at := y + 40.0
	pen.segment(left, at, left + wide, at, 11.0, LakePen.INK)
	pen.segment(left, at, left + wide, at, 7.5, Color("e9d3a6"))
	var fill := LakeGrowth.bar(_grow_q, _grow_well)
	if fill > 0.01:
		pen.segment(left, at, left + wide * fill, at, 7.5, Color("f0705a") if _grow_down > 0.0 else Color("ffb21e"))
	var marks: Array[float] = [LakeGrowth.bar(float(LakeGrowth.cfg().well), _grow_well)]
	if _grow_well:
		marks.append(LakeGrowth.bar(LakeGrowth.giant_quality(), true))
	for i in marks.size():
		pen.piece("star_on" if _grow_stars[i] else "star_off", left + wide * marks[i], at, 24.0 * (1.0 + 0.9 * _star_pop[i]))


func _fish_depth() -> float:
	var id := LakeArt.fish_piece(duel.id)
	var belly := (LakeArt.size(id).y - LakeArt.anchor(id, "center").y) * _fish_scale()
	var limit := scene.mid - 166.0 - belly  # a barriga nunca chega na palavra
	var bottom := minf(maxf(scene.height - 400.0, scene.surface + 70.0), limit)
	var top := minf(scene.surface + 45.0, bottom - 24.0)
	return lerpf(top, bottom, clampf(duel.length / duel.total, 0.0, 1.0))


func _choose_word(delta: float) -> void:
	var next := ""
	var color := LakePen.CREAM
	_knot -= delta
	_perfect -= delta
	_power -= delta
	if duel.phase == "play" and duel.holding and freeze == "":
		_play_for += delta
	var on := duel.holding and duel.on
	_off_for = _off_for + delta if duel.holding and not duel.on and duel.phase == "play" else 0.0
	var trick := duel.style
	if duel.phase == "play":
		if trick == "orbit" and on and freeze == "":
			_turned += delta
			if _turned > 1.6:
				_learned["orbit"] = true
		if trick == "tug" and duel.good:
			_learned["tug"] = true
		if trick == "mud":
			if duel.hidden:
				_learned["hid"] = true
			elif _learned.has("hid"):
				_learned["mud"] = true
		if trick == "fake":
			var lie := not duel.ghosts.is_empty() and bool(duel.ghosts[0].get("fake", false))
			if lie and not _lie_on:
				_lies += 1
			_lie_on = lie
	var hot := duel.danger()
	var gold := hot == 0 and (duel.phase == "play" or duel.phase == "rest")
	var follows := trick != "tug" and trick != "stuck"
	if _hooked > 0.0:
		next = _hook_word
		color = LakePen.SUN
	elif hot > 0:
		next = "Solte!" if duel.holding else "Não toque!"
		color = LakePen.BAD
	elif duel.phase == "cheer":
		var n := duel.last_taps
		if n > 0:
			next = "Recorde! %d" % n if _record else ("1 toque!" if n == 1 else "%d toques!" % n)
			color = LakePen.SUN
	elif duel.phase == "pull":  # no azul só isto importa
		next = "Toque rápido!"
		color = LakePen.SKY
	elif _knot > 0.0:
		next = str(KNOT_WORDS.get(_why, "Fique na patinha!"))
		color = LakePen.BAD
	elif _perfect > 0.0:
		next = "Perfeito!"
		color = LakePen.SUN
	elif _power > 0.0:
		next = "Força!"
		color = LakePen.SUN
	elif duel.phase == "wait" or (gold and not duel.holding):
		next = "Segure!"
		color = LakePen.GOOD
	elif gold:
		if _grow != null and _grow.late and duel.holding:
			next = "Encha o anel!"
			color = Color("ffb04a")
		elif trick == "stuck" and duel.stuck:
			next = "Sacuda!"
			color = LakePen.GOOD
		elif follows and (_off_for > 0.5 or (_first and _moves < 2 and _play_for < 4.0 and duel.stage == 0)):
			next = "Siga a patinha!"
			color = LakePen.GOOD
		elif trick == "orbit" and not _learned.has("orbit"):
			next = "Gire junto!"
			color = LakePen.GOOD
		elif trick == "tug" and not _learned.has("tug"):
			next = "Leve para o verde!"
			color = LakePen.GOOD
		elif trick == "fake" and _lie_on and _lies <= 2:
			next = "? é mentira!"
			color = LIE
		elif trick == "mud" and duel.hidden and not _learned.has("mud"):
			next = "Siga as bolhas!"
	if scene.mode != "fight":
		next = ""
	if next != word:
		word = next
		_word_color = color
		_word_age = 0.0
	_word_age += delta


func _animate(delta: float) -> void:
	_animate_growth(delta)
	var reduced := scene.reduced
	for b in _bubbles:
		b.y -= b.v * delta
		if b.y < 0.0:
			b.y = scene.height - scene.surface
			b.x = 5.0 + randf() * 350.0
	_flash = maxf(0.0, _flash - delta)
	if scene.fx.landed > 0:
		_shown = duel.prizes
	for i in range(_falls.size() - 1, -1, -1):
		var fall := _falls[i]
		fall.t += delta
		fall.vy += 420.0 * delta
		fall.x += fall.vx * delta
		fall.y += fall.vy * delta
		if fall.t > 0.9:
			_falls.remove_at(i)
	_dissolve = maxf(0.0, _dissolve - delta)
	if not _enter.is_empty():
		_enter.t += delta / 0.5
		if _enter.t >= 1.0:
			_enter = {}
	_hooked = maxf(0.0, _hooked - delta)
	_choose_word(delta)
	var fighting := scene.mode == "fight"
	var s := LakePup.spring(_squash, _squash_v, duel.crouch, 260.0, 15.0, delta)
	_squash = s.x
	_squash_v = s.y
	var cheer := duel.phase == "cheer"
	var blue := (duel.phase == "pull" or cheer) and fighting
	_btn = float(blue) if reduced else move_toward(_btn, 1.0 if blue else 0.0, delta / 0.18)
	var wide: float = (96.0 if cheer else 132.0) if blue else (96.0 if duel.fury else float(_sizes()[0]))
	s = LakePup.spring(_wide, _wide_v, wide, 420.0, 22.0, delta)
	_wide = wide if reduced else s.x
	_wide_v = s.y
	_jolt = maxf(0.0, _jolt - delta / 0.18)
	_white = maxf(0.0, _white - delta)
	_touch_pop = maxf(0.0, _touch_pop - delta)
	s = LakePup.spring(_bend, _bend_v, maxf(duel.pull * 0.5, duel.heat), 160.0, 11.0, delta)
	_bend = s.x
	_bend_v = s.y
	if reduced:
		_squash = 0.0
		_squash_v = 0.0
		_bend = maxf(duel.pull * 0.5, duel.heat)
	_squash = clampf(_squash, -1.0, 1.2)
	var red := duel.phase == "red"
	if red:
		_red = 1.0 if reduced else move_toward(_red, 1.0, delta / 0.16)
	_red_a = move_toward(_red_a, 1.0 if red else 0.0, delta / (0.08 if red else 0.2))
	if _red_a <= 0.0:
		_red = 0.0
	var calm_play := duel.holding and duel.danger() == 0 and duel.phase == "play"
	_ok = move_toward(_ok, 1.0 if calm_play and duel.good else 0.0, delta / 0.1)
	_gold = move_toward(_gold, 1.0 if calm_play and duel.gold else 0.0, delta / 0.1)
	var argola := duel.holding and fighting and duel.phase != "pull" and not cheer and not duel.fury
	_ring_show = move_toward(_ring_show, 1.0 if argola else 0.0, delta / 0.1)
	_ring_pop = maxf(0.0, _ring_pop - delta / 0.22)
	if duel.spin != 0:
		_spin = duel.spin
		_flow += duel.spin * delta * 0.7
	if duel.stage != _rage:
		_rage = duel.stage
		_rage_age = 0.0
	_rage_age += delta
	_super = maxf(0.0, _super - delta)
	_pull = move_toward(_pull, duel.pull, delta * 6.0)
	if freeze == "":
		scene.pup.update(delta, _tiro_want(delta))
	if duel.danger() > 0 and duel.holding and fighting and not reduced:
		_dust -= delta
		if _dust < 0.0:
			_dust = 0.07
			scene.fx.add("dot", scene.pup.x + 14.0 - randf() * 46.0, scene.surface - 61.0,
					{"vx": -30.0 - randf() * 40.0, "vy": -14.0 - randf() * 20.0, "color": DUST, "r": 3.0 + randf() * 3.0, "life": 0.4})

	# peixe: atraso macio atrás da patinha
	var half := LakeArt.size(LakeArt.fish_piece(duel.id)).x / 2.0 * _fish_scale()
	var goal := minf(364.0 - half, maxf(half - 4.0, 180.0 + duel.paw_x))
	var before := _fish_x
	_fish_x += (goal - _fish_x) * minf(1.0, delta * (40.0 if reduced else 6.0))
	var speed := goal - before
	if absf(speed) > 14.0:
		_face = signf(speed)
		_calm = 0.0
	else:
		_calm += delta
		if _calm > 0.3 and absf(scene.pup.tip.x - _fish_x) > 24.0:
			_face = signf(scene.pup.tip.x - _fish_x)  # parado, ele vira para a linha
	_face_s = _face if reduced else move_toward(_face_s, _face, delta * 10.0)
	s = LakePup.spring(_fish_y, _fish_v, _fish_depth(), 90.0, 13.0, delta)
	_fish_y = s.x
	_fish_v = s.y
	_bubble_wait -= delta
	if _bubble_wait <= 0.0 and fighting:
		if duel.phase == "red":
			_bubble_wait = 0.18
			scene.fx.drops(_fish_x, _fish_y, 3, 80.0)
		elif duel.hidden:
			_bubble_wait = 0.25
			scene.fx.drops(180.0 + duel.paw_x, scene.mid + duel.paw_y - 40.0, 2, 26.0)
		else:
			_bubble_wait = 0.7
			scene.fx.drops(_fish_x + _face * half * 0.7, _fish_y - 6.0, 1, 6.0)
	_rock_shake = maxf(0.0, _rock_shake - delta)  # pedra do cascudo


## O que o Tiro faz agora: pose, carga da vara e jeito do corpo. Na briga a vara está sempre na boca dele.
func _tiro_want(delta: float) -> Dictionary:
	var pup := scene.pup
	var w := {"rod": _rod, "hold": "mouth", "pose": "pull_3", "load": 0.05, "tail": [5.0, 5.0, 4.0], "swap": 0.1}
	var pull := clampf(_bend, 0.0, 1.2)
	var hot := duel.danger()
	if duel.state == "won":
		if pup.hop_t > 0.36 and not scene.reduced:
			pup.hop(20.0)
			pup.kick(0.0, 2.0)
		w.merge({"hold": "holder", "pose": "joy", "load": 0.7, "tail": [19.0, 15.0, 0.0]}, true)
	elif duel.state == "lost":
		w.merge({"hold": "holder", "pose": "sad", "load": 0.0, "tail": [1.5, 3.0, -9.0]}, true)
	elif duel.phase == "cheer":
		w.merge({"pose": "pull_0", "load": 0.12, "tail": [20.0, 14.0, 8.0]}, true)
	elif duel.phase == "pull":  # azul: cada toque é um tranco para trás
		var k := clampf(1.0 - (scene.clock - _tap_at) / 0.24, 0.0, 1.0)
		var pose := "pull_1"
		if k > 0.0:
			pose = "super" if duel.pump_count % 2 == 1 else "pull_2"
		w.merge({"pose": pose, "swap": 0.05, "dx": -7.0 * k, "load": 0.5 + 0.55 * k, "tail": [13.0, 8.0, 12.0]}, true)
	elif _super > 0.0:
		w.merge({"pose": "super", "dx": -6.0, "load": 1.0, "tail": [15.0, 7.0, 14.0]}, true)
	elif hot > 0:
		if duel.holding:
			w.merge({"pose": "drag", "x": 86.0, "load": 0.95 + 0.3 * duel.heat, "shake": 0.7, "tail": [17.0, 5.0, 12.0]}, true)
		else:
			w.merge({"lean": -0.05, "load": 0.1, "tail": [9.0, 6.0, 8.0]}, true)
	elif duel.phase == "wait":
		pass
	elif not duel.holding:
		w.merge({"lean": 0.05, "load": 0.0, "tail": [4.0, 5.0, 0.0]}, true)
	elif duel.on:  # puxa em ondas: a cabeça vai para trás e volta
		_heave += delta * (5.0 + 2.0 * duel.pull)
		var p := 0.5 - 0.5 * cos(_heave)
		var hard := pull > 0.55
		var pose := "pull_0" if p < 0.36 else ("pull_2" if hard and p > 0.78 else "pull_1")
		w.merge({"pose": pose, "dx": -3.0 * p, "dy": 0.0 if hard else 4.0 * p, "load": 0.28 + 0.5 * pull + 0.2 * p, "tail": [8.0, 7.0, 8.0]}, true)
	else:
		w.merge({"pose": "pull_0", "lean": 0.07, "load": 0.25 + 0.6 * duel.heat, "tail": [6.0, 5.0, 4.0]}, true)
	return w


# --- Desenho --------------------------------------------------------------------------------------------------------

func draw(pen: LakePen) -> void:
	_draw_lake(pen)
	if _dissolve > 0.0:  # resto da água da lagoa, só abaixo da superfície
		pen.alpha = minf(1.0, _dissolve / 0.25)
		pen.water(scene.surface, scene.height)
		pen.alpha = 1.0
	var fish := _fish_pose()
	_draw_tiro(pen)
	if duel.state == "won":
		_draw_line(pen, fish)
		_draw_fish(pen, fish)
	else:
		_draw_fish(pen, fish)
		_draw_line(pen, fish)
	_draw_ruler(pen)
	if _red_a > 0.0:
		pen.red_bath(scene.height - (170.0 + scene.safe_bottom) * _red, scene.height, _red_a)
	var fighting := scene.mode == "fight"
	if fighting:
		var paw := _paw_spot()
		_draw_region(pen)
		_draw_track(pen)
		_draw_goal(pen)
		_draw_ghosts(pen)
		_draw_button_base(pen)
		_draw_paw(pen, paw)
		_draw_mud(pen)
		_draw_tire_ring(pen, paw)
		_draw_charge(pen, paw.x)
		_draw_argola(pen, paw)
		_draw_prize(pen)
		_draw_no_touch(pen, paw)
		_draw_button_top(pen)
		_draw_hands(pen, paw)
	_draw_score(pen)
	scene.fx.draw(pen)
	if _grow != null:
		_draw_growth_fx(pen, fish)
	if fighting:
		_draw_word(pen)
	if _flash > 0.0 and not scene.reduced:
		pen.alpha = _flash * 2.0
		pen.rect(0.0, 0.0, 360.0, scene.height, FLASH)
		pen.alpha = 1.0


## Margem, água do fundo do peixe, deque, bolhinhas e a linha da superfície.
func _draw_lake(pen: LakePen) -> void:
	var top := scene.surface
	pen.shore(top)
	pen.fight_water(_zone, top, scene.height)
	pen.jetty(top)
	pen.alpha = 0.45
	for b in _bubbles:
		if b.y < 8.0 or top + b.y > scene.height:
			continue
		var sway: float = 0.0 if scene.reduced else sin(scene.clock * 1.7 + float(b.x)) * 3.0
		pen.ring(float(b.x) + sway, top + float(b.y), b.r, 1.2, BUBBLE)
	pen.alpha = 0.9
	pen.line(_wave(0.0, 1.6, 2.4, 0.0), 2.2, SURFACE)
	pen.alpha = 0.4
	pen.line(_wave(40.0, 2.0, -1.8, 7.0), 1.4, SURFACE)
	pen.alpha = 1.0


func _wave(shift: float, amp: float, speed: float, drop: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 31:
		var x := i * 12.0
		var y := scene.surface + drop
		if not scene.reduced:
			y += sin((x + shift) / 23.0 + scene.clock * speed) * amp + sin((x + shift) / 9.0 - scene.clock * speed * 1.7) * amp * 0.35
		points.append(Vector2(x, y))
	return points


func _draw_tiro(pen: LakePen) -> void:
	if duel.power >= 1.0 and scene.mode == "fight":  # força cheia: ele pede para ser tocado
		var x := scene.pup.x + 6.0
		var y := scene.surface - 98.0
		var beat := 0.5 + 0.5 * sin(scene.clock * 9.0)
		pen.glow("gold", x, y, 66.0 + beat * 6.0, 0.75)
		pen.ring(x, y, 50.0 + beat * 4.0, 6.0, LakePen.INK)
		pen.ring(x, y, 50.0 + beat * 4.0, 3.2, LakePen.SUN)
	scene.pup.draw(pen)


## Onde o peixe está e para onde fica a boca dele.
func _fish_pose() -> Dictionary:
	var strong := _pull > 0.55 or duel.heat > 0.6 or duel.danger() > 0 or duel.phase == "pull"
	var id := LakeArt.fish_piece(duel.id, strong and duel.state != "won")
	var center := LakeArt.anchor(id, "center")
	var clock := scene.clock
	var x := _fish_x
	var y := _fish_y
	var rot := 0.0
	var a := 1.0
	if not scene.reduced:
		x += sin(clock * 2.1) * 3.0
		y += sin(clock * 3.2) * 4.0
		rot = sin(clock * 4.2) * 0.045
		var j := sin(_jolt * PI * 3.0) * _jolt
		x += j * 9.0
		rot -= j * 0.12
		if duel.phase == "red" or duel.danger() == 2:
			x += sin(clock * 47.0) * 4.0
			y += sin(clock * 39.0) * 3.0
			rot += sin(clock * 31.0) * 0.18
	if duel.state == "won":  # salta para o deque
		var k := smoothstep(0.0, 1.0, (OVER_SECONDS - _over_left) / 0.9)
		x = lerpf(_end.x, 180.0, k)
		y = lerpf(_end.y, scene.surface - 62.0, k) - sin(PI * k) * 80.0
		rot = 0.0 if scene.reduced else (1.0 - k) * -0.5 + sin(clock * 16.0) * 0.1
	elif duel.state == "lost":
		var k := clampf((OVER_SECONDS - _over_left) / 1.1, 0.0, 1.0)
		x = _end.x + _face * 260.0 * k * k
		y = _end.y + 40.0 * k
		a = 1.0 - k
	var face := maxf(0.12, _face_s) if _face_s >= 0.0 else minf(-0.12, _face_s)
	var size := _fish_scale()
	if not _enter.is_empty():
		size = lerpf(float(_enter.size), size, smoothstep(0.0, 1.0, float(_enter.t)))
	var mouth := LakeArt.anchor(id, "mouth") - center
	return {"id": id, "center": center, "size": size, "x": x, "y": y, "rot": rot, "face": face, "alpha": a,
			"mouth": Vector2(x + mouth.x * face * size, y + (mouth.y + rot * mouth.x * face) * size)}


func _draw_line(pen: LakePen, fish: Dictionary) -> void:
	var tip := scene.pup.tip
	var mouth: Vector2 = fish.mouth
	var heat := duel.heat
	var color: Color
	if heat >= 0.86:
		color = HOT
	elif heat >= 0.62:
		color = ORANGE.lerp(HOT, (heat - 0.62) / 0.24)
	elif heat >= 0.34:
		color = YELLOW.lerp(ORANGE, (heat - 0.34) / 0.28)
	else:
		color = (LINE_STEEL if duel.help == "steel_line" else LINE_CREAM).lerp(YELLOW, heat / 0.34)
	var slack := not duel.holding and duel.phase != "pull" and scene.mode == "fight"
	var points := PackedVector2Array()
	for i in 15:
		var k := i / 14.0
		var sag := sin(PI * k)
		var at := tip.lerp(mouth, k)
		if slack:
			at.x += sag * (22.0 + (0.0 if scene.reduced else sin(scene.clock * 3.0 + k * 4.0) * 3.0))
		elif heat > 0.65 and not scene.reduced:
			at.x += sin(scene.clock * 60.0 + k * 16.0) * 2.6 * sag
		points.append(at)
	if duel.state != "lost":
		pen.alpha = 0.55
		pen.line(points, 3.6, LakePen.INK)
		pen.alpha = 1.0
		pen.line(points, 1.9, color)
	scene.pup.draw_tip(pen)


func _draw_fish(pen: LakePen, f: Dictionary) -> void:
	if f.alpha <= 0.0:
		return
	var id: String = f.id
	var center: Vector2 = f.center
	var x: float = f.x
	var y: float = f.y
	var face: float = f.face
	var size: float = f.size
	var tint := Color.WHITE
	if duel.phase == "pull" and scene.mode == "fight":  # tonto: mais claro
		var light := 1.28 + (0.0 if scene.reduced else 0.1 * sin(scene.clock * 9.0))
		tint = Color(light, light, light)
	pen.save()
	pen.alpha = f.alpha
	pen.move(x, y)
	pen.grow(face * size, size)
	pen.turn(f.rot)
	pen.stamp(id, center, tint)
	pen.restore()
	if scene.mode != "fight":
		return
	var hx := x + (LakeArt.anchor(id, "eye").x - center.x) * face
	var top := y - 34.0
	if duel.phase == "pull":
		for i in 2:
			var ang := (0.0 if scene.reduced else scene.clock * 5.0) + i * PI
			pen.piece("spark", hx + cos(ang) * 26.0, top - 6.0 + sin(ang) * 8.0, 22.0)
	for i in _rage:
		var pop := 1.0
		if i == _rage - 1 and not scene.reduced and _rage_age < 0.4:
			pop = 1.0 + 0.9 * sin(PI * clampf(_rage_age / 0.4, 0.0, 1.0))
		var beat := 1.0 if scene.reduced else 1.0 + 0.07 * sin(scene.clock * 8.0 + i)
		pen.piece("anger", hx - face_sign(face) * i * 24.0, top - 8.0 - (i % 2) * 6.0, 24.0 * pop * beat)
	if duel.fury:
		var puff := 0.5 if scene.reduced else fmod(scene.clock * 2.6, 1.0)
		var reach := LakeArt.size(id).x * 0.42 + puff * 14.0
		for side: float in [-1.0, 1.0]:
			pen.piece("steam", x + side * reach, y - 20.0 - puff * 12.0, 34.0 + puff * 10.0, 1.0 - puff * 0.7, side, 1.0)


static func face_sign(face: float) -> float:
	return -1.0 if face < 0.0 else 1.0


## O cercado onde a patinha anda. Fica atrás de tudo; some quase todo no azul e acende no vermelho.
func _draw_region(pen: LakePen) -> void:
	var mid := scene.mid
	if _red > 0.01:  # brilho vermelho em volta
		var pulse := 1.0 if scene.reduced else 0.85 + 0.15 * sin(scene.clock * 14.0)
		for glow: Array in [[30.0, 0.16], [18.0, 0.26], [8.0, 0.5]]:
			pen.alpha = _red * pulse
			pen.box(8.0, mid - 108.0, 344.0, 216.0, 50.0, Color.TRANSPARENT, glow[0], Color(GOAL_RED, glow[1]))
		pen.alpha = 1.0
	var open := 1.0 if _enter.is_empty() else LakeFx.back_out(clampf(float(_enter.t), 0.0, 1.0))
	pen.piece("arena", 180.0, mid, 348.0, (1.0 - 0.75 * _btn) * minf(1.0, open), open, open)


## Trilho do cabo de guerra: as pontas com a corda ficam no tamanho natural, só o meio estica.
func _draw_rail(pen: LakePen, y: float, width: float, a: float) -> void:
	var tex := LakeArt.tex("duel_rail")
	var s := LakeArt.size("duel_rail")
	var end := 62.0
	var x := 180.0 - width / 2.0
	var px := tex.get_width() / s.x
	pen.alpha = a
	for part: Array in [[0.0, end, x, end], [end, s.x - end * 2.0, x + end - 0.3, width - end * 2.0 + 0.6], [s.x - end, end, x + width - end, end]]:
		pen.picture("duel_rail", Rect2(float(part[0]) * px, 0.0, float(part[1]) * px, tex.get_height()), Rect2(float(part[2]), y - s.y / 2.0, float(part[3]), s.y))
	pen.alpha = 1.0


func _draw_track(pen: LakePen) -> void:
	var mid := scene.mid
	var a := 1.0 - _btn
	if a <= 0.0:
		return
	for p: Dictionary in duel.places:  # lugares onde ele pode parar
		if duel.style == "stuck":
			pen.piece("boulder", 180.0 + float(p.x), mid + float(p.y) + 42.0, 120.0, 0.35 * a)
		else:
			pen.alpha = 0.16 * a
			pen.disc(180.0 + float(p.x), mid + float(p.y), 29.0, Color.WHITE)
			pen.alpha = 1.0
	if duel.style == "tug":
		_draw_rail(pen, mid + 4.0, 300.0, a)
		return
	if duel.style != "orbit":
		return
	var rx := duel.rx if duel.rx > 8.0 else float(duel.t.rx)
	var ry := duel.ry if duel.ry > 8.0 else float(duel.t.ry)
	pen.alpha = 0.45 * a
	pen.oval(180.0, mid, rx, ry, 13.0, RIVER)
	pen.alpha = a
	for i in 30:
		var ang := TAU * i / 30.0 + _flow * 1.6
		pen.disc(180.0 + cos(ang) * rx, mid + sin(ang) * ry, 3.2, BEAD)
	pen.alpha = 1.0
	pen.piece("duel_stump", 180.0, mid, 36.0, a)
	if duel.phase == "play" or duel.phase == "wait":
		var from := atan2(duel.paw_y / ry, duel.paw_x / rx) if Vector2(duel.paw_x, duel.paw_y).length() > 8.0 else -PI / 2.0
		for side: float in [1.15, PI + 0.6]:
			var at := from + _spin * side
			scene.fx.chevron(pen, 180.0 + cos(at) * rx, mid + sin(at) * ry, atan2(ry * cos(at) * _spin, -rx * sin(at) * _spin), 12.0)


func _draw_ghosts(pen: LakePen) -> void:
	var mid := scene.mid
	if duel.ghosts.is_empty():
		return
	var wide: float = _sizes()[0]
	var from := Vector2(180.0 + duel.paw_x, mid + duel.paw_y)
	for i in duel.ghosts.size():
		var g: Dictionary = duel.ghosts[i]
		var x := 180.0 + float(g.x)
		var y := mid + float(g.y)
		var a: float = [0.4, 0.26, 0.18][mini(i, 2)]
		if i > 0:
			from = Vector2(180.0 + float(duel.ghosts[i - 1].x), mid + float(duel.ghosts[i - 1].y))
		if absf(x - from.x) > 30.0:  # arco pontilhado ligando
			for j in range(1, 9):
				var k := j / 9.0
				var qx := lerpf(from.x, x, k)
				var qy := lerpf(from.y, y, k) - sin(PI * k) * 58.0
				pen.disc(qx, qy, 3.4, DOT_INK)
				pen.disc(qx, qy, 2.1, Color.WHITE)
		if bool(g.get("fake", false)):
			pen.piece("fake", x, y, wide * 1.04, 0.85)
		else:
			pen.piece("hold", x, y, wide, a)
			pen.alpha = minf(1.0, a * 2.0)
			pen.ring(x, y, wide * 0.52, 2.0, Color.WHITE)
			pen.alpha = 1.0


func _draw_goal(pen: LakePen) -> void:
	if not duel.goal_on or duel.phase == "pull" or duel.phase == "cheer":
		return
	var x := 180.0 + duel.goal_x
	var y := scene.mid
	var beat := 0.0 if scene.reduced else sin(scene.clock * 5.0)
	var fade := 0.3 if duel.phase == "warn" or duel.phase == "red" else 1.0
	var fill := duel.goal_fill()
	pen.glow("green", x, y, 96.0 + beat * 3.0, (0.4 + 0.45 * fill) * fade)
	pen.piece("duel_goal", x, y, 128.0 * float(duel.d.reach) * (1.0 + 0.04 * beat + 0.08 * fill), fade)


## Onde a patinha está na tela agora (no azul ela vai para o meio; no vermelho treme).
func _paw_spot() -> Vector2:
	var x := 180.0 + lerpf(duel.paw_px, duel.paw_x, _alpha)
	var y := scene.mid + lerpf(duel.paw_py, duel.paw_y, _alpha)
	x = lerpf(x, 180.0, _btn)
	y = lerpf(y, scene.mid, _btn)
	if duel.phase == "red" and not scene.reduced:
		if duel.phase_dur - duel.phase_left < 0.18:
			x += sin(scene.clock * 90.0) * 5.0
		x += sin(scene.clock * 55.0) * 1.3
	if not _enter.is_empty():
		y = lerpf(float(_enter.y), y, LakeFx.back_out(clampf(float(_enter.t), 0.0, 1.0)))
	return Vector2(x, y)


## A face do botão: quanto está afundada (0..1). Desce na hora e volta em 0,12 s.
func _pressed() -> float:
	if duel.phase != "pull":
		return 0.0
	var age := scene.clock - _tap_at
	var k := 1.0 if age < 0.06 else clampf(1.0 - (age - 0.06) / 0.12, 0.0, 1.0)
	if scene.holding() or (_beating() and absf(cos(PI * _beat())) < 0.35):
		k = 1.0
	return k


## A mãozinha batendo: desde o começo até o primeiro toque, e de novo se parar.
func _beating() -> bool:
	return duel.phase == "pull" and (duel.pump_count == 0 or scene.clock - _tap_at > 0.6)


func _beat() -> float:
	return 0.5 if scene.reduced else fmod(scene.clock, 0.3) / 0.3


## O fim do tempo chegando: nos últimos 0,9 s o anel fica coral, pulsa e o botão treme.
func _ending() -> bool:
	return duel.phase == "pull" and duel.phase_left < 0.9


func _shiver() -> float:
	return sin(scene.clock * 70.0) * (1.0 + 2.0 * (1.0 - duel.phase_left / 0.9)) if _ending() and not scene.reduced else 0.0


## No fim o botão dá um salto enquanto encolhe.
func _jumped() -> float:
	if duel.phase != "cheer" or scene.reduced:
		return 0.0
	return -24.0 * sin(PI * clampf((duel.phase_dur - duel.phase_left) / 0.45, 0.0, 1.0))


## Base do botão (um cilindro, para parecer de apertar) e o anel do tempo.
func _draw_button_base(pen: LakePen) -> void:
	var cheer := duel.phase == "cheer"
	if _btn <= 0.0 or (duel.phase != "pull" and not cheer):
		return
	var x := 180.0
	var y := scene.mid + 6.0
	pen.glow("blue", x, y, 126.0 + (0.0 if scene.reduced else 6.0 * sin(scene.clock * 8.0)), 0.55 * _btn)
	pen.glow("shade", x, y + 34.0, 100.0, 0.8 * _btn)
	pen.alpha = _btn
	if not cheer:
		scene.fx.time_ring(pen, x, y + 4.0, 93.0, clampf(duel.tire, 0.0, 1.0), _ending())
	# o cilindro treme, salta e encolhe junto da face
	scene.fx.button_base(pen, x + _shiver(), y + _jumped(), _wide / 132.0 if cheer else 1.0)
	pen.alpha = 1.0


func _draw_paw(pen: LakePen, spot: Vector2) -> void:
	var x := spot.x
	var y := spot.y
	var mid := scene.mid
	var wide := _wide
	var hot := duel.danger()
	var blue := duel.phase == "pull" or duel.phase == "cheer"
	var id := "hold"
	if blue:
		id = "duel_paw_tired"
	elif hot == 2 or (hot == 1 and (scene.reduced or int(scene.clock * 16.0) % 2 == 0)):
		id = "duel_paw_red"
	if duel.stuck and not duel.rock.is_empty():
		var shake := sin(scene.clock * 75.0) * 5.0 if _rock_shake > 0.0 and not scene.reduced else 0.0
		pen.piece("boulder", 180.0 + float(duel.rock[0]) + shake, mid + float(duel.rock[1]) + 42.0, 136.0)
	if duel.airborne:  # sombra no trilho
		var high := clampf(-duel.paw_y / 112.0, 0.0, 1.0)
		var floor_y := float(duel.ghosts[0].y) if not duel.ghosts.is_empty() else 0.0
		pen.glow("shade", x, mid + floor_y + 8.0, 44.0 - 12.0 * high, 0.8 - 0.25 * high)
		wide *= 1.0 + 0.12 * high
	elif not blue:
		pen.glow("shade", x, y + 9.0, wide * 0.66, 0.5)

	if not blue:  # o brilho do botão vai por baixo da base
		if hot == 2:
			pen.glow("red", x, y, wide * 1.15, 0.9)
		elif _gold > 0.0:
			pen.glow("gold", x, y, wide * 0.9, 0.45 * _gold)
		else:
			pen.glow("white", x, y, wide * 0.8, 0.28)

	var sx := 1.0
	var sy := 1.0
	var tilt := 0.0
	var dy := 0.0
	if blue:
		var k := _pressed() * _btn  # a face fica alta e afunda na base
		dy = -8.0 * _btn + 11.0 * k + _jumped()
		x += _shiver()
		sx = 1.0 + 0.02 * k
		sy = 1.0 - 0.06 * k
	else:
		var breathe := 0.0 if scene.reduced else 0.012 * sin(scene.clock * 3.4)
		sx = 1.0 + 0.17 * _squash + breathe
		sy = 1.0 - 0.19 * _squash + breathe
		dy = wide * 0.09 * _squash
		tilt = duel.lean * 0.28
		if duel.airborne and not scene.reduced:
			tilt += signf(duel.paw_x) * 0.15
		if duel.phase == "play" and not scene.reduced:
			tilt += clampf((duel.paw_x - duel.paw_px) * 0.05, -0.18, 0.18)
	var light := 1.0 + (minf(1.0, _white * 5.0) * 0.8 if _white > 0.0 else 0.0)  # clarão de quem tocou no vermelho
	pen.piece(id, x, y + dy, wide, 0.0 if duel.hidden else 1.0, sx, sy, tilt, Color(light, light, light))


## Anel azul em volta da patinha: quanto falta para puxar (no azul, o tempo que resta).
func _draw_tire_ring(pen: LakePen, spot: Vector2) -> void:
	if duel.danger() == 2 or duel.hidden or duel.phase == "pull" or duel.phase == "cheer":
		return
	var r: float = _sizes()[1] * float(duel.d.reach) / 2.0 + 9.0
	pen.ring(spot.x, spot.y, r, 9.0, TRACK_SHADE)
	var k := clampf(duel.tire, 0.0, 1.0)
	if k <= 0.004:
		return
	var from := -PI / 2.0
	var to := from + TAU * k
	pen.ring(spot.x, spot.y, r, 10.0, LakePen.INK, from, to)
	pen.ring(spot.x, spot.y, r, 6.4, BLUE_RING, from, to)
	pen.ring(spot.x, spot.y, r - 1.4, 1.4, BLUE_SHINE, from, to)
	if k > 0.04:
		pen.glow("gold" if duel.gold else "white", spot.x + cos(to) * r, spot.y + sin(to) * r,
				(19.0 if duel.gold else 10.0) + k * 4.0, 1.0 if duel.gold else 0.45 + 0.4 * k)


func _draw_mud(pen: LakePen) -> void:
	for i in duel.clouds.size():
		var c: Dictionary = duel.clouds[i]
		var s := 1.0 if scene.reduced else 1.0 + 0.04 * sin(scene.clock * 2.0 + i * 2.0)
		pen.piece("mud", 180.0 + float(c.x), scene.mid + float(c.y), float(c.r) * 2.3 * s, 1.0, -1.0 if i % 2 == 1 else 1.0, 1.0)


func _draw_charge(pen: LakePen, x: float) -> void:
	var c := duel.charge
	if c.is_empty():
		return
	var y := scene.mid - 80.0
	for i in int(c.n):
		var ox := x + (i - (int(c.n) - 1) / 2.0) * 34.0
		var lit := i < int(c.lit)
		if lit:
			pen.glow("gold", ox, y, 26.0, 0.8)
		var pop := 1.0
		if lit and i == int(c.lit) - 1 and not scene.reduced:
			pop = 1.0 + 0.35 * maxf(0.0, 1.0 - float(c.k) * 4.0)
		pen.piece("orb_on" if lit else "orb_off", ox, y, 28.0 * pop)


func _draw_rope(pen: LakePen, from: Vector2, to: Vector2, taut: bool, a: float) -> void:
	var span := to - from
	var normal := Vector2(-span.y, span.x) / span.length() if span.length() > 1.0 else Vector2(1.0, 0.0)
	var points := PackedVector2Array()
	for i in 15:
		var k := i / 14.0
		var sag := sin(PI * k)
		var at := from.lerp(to, k)
		if taut:
			if not scene.reduced:
				at += normal * sin(scene.clock * 55.0 + k * 9.0) * 2.4 * maxf(0.3, duel.pull) * sag
		else:
			at.x += clampf(-span.x * 0.16, -16.0, 16.0) * sag
			at.y += 9.0 * sag
			if duel.heat > 0.65 and not scene.reduced:
				at.x += sin(scene.clock * 62.0 + k * 14.0) * 2.4 * sag
		points.append(at)
	var color := ORANGE.lerp(HOT, clampf((duel.heat - 0.62) / 0.24, 0.0, 1.0)) if duel.heat > 0.62 \
			else ROPE.lerp(ORANGE, clampf(duel.heat / 0.62, 0.0, 1.0))
	pen.alpha = a
	pen.line(points, 9.5, LakePen.INK)
	pen.line(points, 5.8, color)
	for i in range(1, points.size() - 1, 2):  # a trança
		var u := (points[i + 1] - points[i - 1]).normalized()
		var v := (Vector2(-u.y, u.x) + u * 0.8).normalized() * 2.9
		pen.segment(points[i].x - v.x, points[i].y - v.y, points[i].x + v.x, points[i].y + v.y, 1.8, BRAID)
	pen.alpha = 1.0


func _ring_layer(pen: LakePen, id: String, x: float, y: float, unit: float, a: float) -> void:
	if a <= 0.01:
		return
	var center := LakeArt.anchor(id, "center")
	var s := LakeArt.size(id)
	pen.alpha = a
	pen.image(id, x - center.x * unit, y - center.y * unit, s.x * unit, s.y * unit)
	pen.alpha = 1.0


func _draw_argola(pen: LakePen, spot: Vector2) -> void:
	if _ring_show <= 0.0 or duel.phase == "pull" or duel.phase == "cheer":
		return
	var x := spot.x if duel.attached else 180.0 + duel.ring_x
	var y := spot.y if duel.attached else scene.mid + duel.ring_y
	var across: float = _sizes()[1] * float(duel.d.reach)
	var pop := 0.0 if scene.reduced else _ring_pop * _ring_pop
	var grown := 1.0 + 0.15 * pop + (0.0 if scene.reduced else (1.0 - _ring_show) * 0.25)
	var unit := across / LakeArt.size("duel_ring").x * grown
	var loop := Vector2(x, y) + (LakeArt.anchor("duel_ring", "loop") - LakeArt.anchor("duel_ring", "center")) * unit
	var held := _at if scene.holding() else Vector2(x, y + 112.0)
	_draw_rope(pen, loop, held, duel.phase == "play" and (duel.style == "tug" or duel.stuck), _ring_show)
	if _ok > 0.0:
		pen.alpha = 0.36 * _ok * _ring_show
		pen.ring(x, y, across * 0.47 * grown, 15.0, OK_GREEN)
		pen.alpha = 1.0
	if _gold > 0.0:
		pen.alpha = 0.28 * _gold * _ring_show
		pen.ring(x, y, across * 0.47 * grown, 13.0, OK_GOLD)
		pen.alpha = 1.0
	if _ok < 1.0 and _gold < 1.0:
		_ring_layer(pen, "duel_ring", x, y, unit, _ring_show)
	_ring_layer(pen, "duel_ring_ok", x, y, unit, _ring_show * _ok * (1.0 if _gold < 1.0 else 0.0))
	_ring_layer(pen, "duel_ring_gold", x, y, unit, _ring_show * _gold)
	pen.glow("white", held.x, held.y, 36.0, 0.42 * _ring_show)
	pen.piece("duel_knob", held.x, held.y, 36.0, _ring_show)


## Número dourado saltando a cada toque e a mãozinha que bate no botão.
func _draw_button_top(pen: LakePen) -> void:
	var mid := scene.mid
	if duel.phase != "pull":
		return
	if duel.pump_count > 0:  # fica na tela entre um toque e outro
		var fresh := maxf(0.0, 1.0 - (scene.clock - _tap_at) / 0.16)
		var pop := 1.0 if scene.reduced else 1.0 + 0.35 * fresh
		var px := minf(60.0, 40.0 + duel.pump_count * 1.4) * pop
		var y := mid - 52.0 - (0.0 if scene.reduced else 8.0 * fresh)
		pen.text(str(duel.pump_count), 302.0, y, px, LakePen.SUN, "center", 9.0, LakePen.INK)
	if _beating():
		var k := _beat()
		var lift := 0.0 if scene.reduced else absf(cos(PI * k))
		var x := 198.0
		var y := mid + 14.0
		if k > 0.5 and not scene.reduced:
			var rip := (k - 0.5) * 2.0
			pen.alpha = 1.0 - rip
			pen.ring(x, y, 12.0 + rip * 34.0, 4.0, Color.WHITE)
			pen.alpha = 1.0
		scene.fx.hand(pen, x + lift * 20.0, y + lift * 30.0, 1.0, 1.6)


## Vermelho: a mão com um X ao lado da patinha.
func _draw_no_touch(pen: LakePen, spot: Vector2) -> void:
	if duel.danger() == 0 or freeze == "solte":  # na aula, só a mão que sai
		return
	var far := maxf(_wide / 2.0, 60.0 if _ring_show > 0.5 else 0.0) + 30.0
	var hx := spot.x + far if spot.x + far <= 332.0 else spot.x - far
	var pop := 1.0 + _touch_pop * 1.4 if _touch_pop > 0.0 and not scene.reduced else 1.0
	pen.piece("hand", hx, spot.y + 4.0, 46.0 * pop)
	pen.piece("mark_x", hx + 9.0, spot.y + 18.0, 30.0 * pop)


func _cycle(period: float) -> float:
	return 0.45 if scene.reduced else fmod(scene.clock, period) / period


func _draw_hands(pen: LakePen, spot: Vector2) -> void:
	var mid := scene.mid
	var waiting := duel.phase == "wait" or (not duel.holding and duel.danger() == 0 and (duel.phase == "play" or duel.phase == "rest"))
	if waiting:
		var k := _cycle(1.3)
		var press := smoothstep(0.0, 0.35, k) - smoothstep(0.7, 1.0, k)
		var x := spot.x + 6.0 + 14.0 * (1.0 - press)
		var y := spot.y + 22.0 + 34.0 * (1.0 - press)
		if press > 0.9:
			var rip := clampf((k - 0.35) / 0.35, 0.0, 1.0)
			pen.alpha = 1.0 - rip
			pen.ring(x, y, 12.0 + rip * 26.0, 3.0, Color.WHITE)
			pen.alpha = 1.0
		scene.fx.hand(pen, x, y)
	elif freeze == "solte":  # o dedo sai da tela
		var k := _cycle(0.9)
		var lift := smoothstep(0.1, 0.65, k)
		var from := _at if scene.holding() else Vector2(180.0 + duel.ring_x, mid + duel.ring_y + 112.0)
		var x := clampf(from.x + 58.0 + lift * 22.0, 40.0, 320.0)
		scene.fx.leaving_hand(pen, x, from.y - 12.0 - lift * 56.0, 1.0 - smoothstep(0.78, 1.0, k), 1.3)
	elif duel.stuck and duel.still_for() > 0.8 and not duel.rock.is_empty():
		var k := 0.5 if scene.reduced else 0.5 + 0.5 * sin(scene.clock * 9.0)
		var rx := 180.0 + float(duel.rock[0])
		var y := mid + float(duel.rock[1]) + 70.0
		scene.fx.chevron(pen, rx - 66.0, y + 8.0, PI, 11.0)
		scene.fx.chevron(pen, rx + 66.0, y + 8.0, 0.0, 11.0)
		scene.fx.hand(pen, rx - 46.0 + 92.0 * k, y)


func _draw_prize(pen: LakePen) -> void:
	var b := duel.prize
	if b.is_empty():
		return
	var x := 180.0 + lerpf(float(b.px), float(b.x), _alpha)
	var y := scene.mid + lerpf(float(b.py), float(b.y), _alpha)
	var s := 1.0 if scene.reduced else 1.0 + 0.05 * sin(scene.clock * 8.0)
	pen.glow("gold", x, y, 36.0, 0.5)
	pen.piece("coin", x, y, 26.0 * s)
	pen.piece("bubble", x, y, 50.0, 1.0, s, 2.0 - s)


func _draw_word(pen: LakePen) -> void:
	if word == "":
		return
	var pop := scene.fx.word_pop(_word_age)
	if not scene.reduced and (word == "Solte!" or word == "Não toque!"):
		pop *= 1.0 + 0.06 * sin(scene.clock * 16.0) + _touch_pop * 1.6
	pen.word(word, _word_color, scene.mid - 128.0, pop)


# --- Placar e régua -------------------------------------------------------------------------------------------------

func _knot_x(i: int) -> float:
	return 262.0 + i * (14.0 if duel.knots_max > 3 else 17.0)


func _bead(pen: LakePen, x: float, y: float) -> void:
	pen.disc(x, y, 7.6, LakePen.INK)
	pen.disc(x, y, 5.6, KNOT_GOLD)


func _draw_name(pen: LakePen, top: float) -> void:
	# placa do nome, com uma bolinha por rodada
	pen.box(110.0, top + 3.0, 140.0, 48.0, 13.0, PANEL_SHADE)
	pen.box(110.0, top, 140.0, 48.0, 13.0, LakePen.CREAM, 2.6, PANEL_EDGE)
	pen.text(_title, 180.0, top + 14.0, 18.0, LakePen.INK, "center", 0.0, LakePen.INK, 132.0)
	pen.text(_nick, 180.0, top + 32.0, 14.0, NICK, "center", 0.0, LakePen.INK, 132.0)
	for i in duel.rounds:
		var x := 180.0 + (i - (duel.rounds - 1) / 2.0) * 17.0
		var now := i == duel.stage
		pen.disc(x, top + 56.0, 6.6 if now else 5.0, LakePen.INK)
		pen.disc(x, top + 56.0, 4.4 if now else 3.0, LakePen.SUN if i <= duel.stage else LakePen.CREAM)


func _draw_score(pen: LakePen) -> void:
	var top := scene.top
	if _grow != null:
		_draw_size(pen)
	else:
		_draw_name(pen, top)
	if duel.help != "":  # a ajuda da vez, ao lado do nome
		var id := "piece_" + duel.help
		var s := LakeArt.size(id)
		s *= 30.0 / maxf(s.x, s.y)
		var hx := 84.0 if _grow == null else 279.0
		var hy := top + (24.0 if _grow == null else 56.0)
		pen.disc(hx, hy, 20.0, LakePen.INK)
		pen.disc(hx, hy, 17.6, LakePen.CREAM)
		pen.image(id, hx - s.x / 2.0, hy - s.y / 2.0, s.x, s.y)
	# nós: contas douradas num cordão
	var y := top + 24.0
	pen.segment(_knot_x(0), y, _knot_x(duel.knots_max - 1), y, 4.4, LakePen.INK)
	pen.segment(_knot_x(0), y, _knot_x(duel.knots_max - 1), y, 2.2, ROPE)
	for i in duel.knots_max:
		var x := _knot_x(i)
		if i < duel.knots:
			_bead(pen, x, y)
			pen.disc(x - 1.8, y - 1.8, 1.8, KNOT_SHINE)
		else:
			pen.disc(x, y, 5.4, LakePen.INK)
			pen.disc(x, y, 3.4, KNOT_GONE)
	for fall in _falls:
		pen.alpha = 1.0 - float(fall.t)
		_bead(pen, fall.x, fall.y)
		pen.alpha = 1.0
	# patinha do Tiro, enchendo de baixo para cima
	var full := duel.power >= 1.0
	var size := 40.0 * (1.0 + 0.09 * sin(scene.clock * 9.0) if full and not scene.reduced else 1.0)
	if full:
		pen.glow("gold", 332.0, y, 36.0, 0.9)
		pen.piece("paw_on", 332.0, y, size)
	else:
		pen.piece("paw_off", 332.0, y, size)
		if duel.power > 0.02:
			pen.piece_in(Rect2(310.0, y + 20.0 - 40.0 * duel.power, 44.0, 44.0), "paw_on", 332.0, y, size)
	if _shown > 0:
		pen.piece("coin", 318.0, top + 60.0, 20.0)
		pen.text(str(_shown), 332.0, top + 61.0, 17.0, LakePen.CREAM, "left", 4.0, LakePen.INK)


func _draw_ruler(pen: LakePen) -> void:
	var x := 346.0
	var y0 := scene.surface + 18.0
	var y1 := maxf(scene.height - 400.0, scene.surface + 118.0)
	pen.segment(x, y0, x, y1, 6.0, LakePen.INK)
	pen.segment(x, y0, x, y1, 3.0, LakePen.CREAM)
	var big := PackedVector2Array()
	var small := PackedVector2Array()
	for i in range(1, int(duel.total) + 1):
		var y := lerpf(y0, y1, i / duel.total)
		if i % duel.pumps == 0:
			big.append_array([Vector2(x - 9.0, y), Vector2(x + 9.0, y)])
		else:
			small.append_array([Vector2(x - 5.0, y), Vector2(x + 5.0, y)])
	pen.strokes(small, 3.4, LakePen.INK)
	pen.strokes(big, 4.6, LakePen.INK)
	pen.strokes(small, 1.4, LakePen.CREAM)
	pen.strokes(big, 2.2, LakePen.CREAM)
	pen.disc(x, y0, 6.5, LakePen.INK)
	pen.disc(x, y0, 4.4, LakePen.SUN)
	var at := lerpf(y0, y1, clampf(duel.length / duel.total, 0.0, 1.06))
	pen.disc(x, at, 14.0, LakePen.INK)
	pen.disc(x, at, 12.0, FLEE if duel.fleeing else LakePen.CREAM)
	pen.piece(LakeArt.fish_piece(duel.id), x, at, 29.0)
