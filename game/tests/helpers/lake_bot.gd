extends RefCounted
## Robô pescador: joga a `LakeFishing.Run` como uma pessoa — vê com atraso, treme, se distrai, demora para soltar no vermelho.
## Porte de `tools/lab_briga/robo_lago.js` (a lagoa) e `robo.js` (a briga), com o mesmo sorteio: com a mesma semente joga a
## mesma partida que o robô do laboratório. Perfis: "iniciante", "medio", "bom", "vitor" (medido nas partidas do Vitor),
## "parado" (não toca) e "so_segura" (encosta e não solta mais).

const STEP := 1.0 / 60.0
const LAKE := {
	"iniciante": {"eye": 0.26, "speed": 420.0, "shake": 9.0, "red": [0.62, 0.14], "lapse": 0.12, "back": 0.6, "bite": [0.9, 0.2], "start": 1.6},
	"vitor": {"eye": 0.18, "speed": 700.0, "shake": 6.0, "red": [0.52, 0.11], "lapse": 0.06, "back": 0.42, "bite": [0.6, 0.14], "start": 0.9},
	"medio": {"eye": 0.2, "speed": 600.0, "shake": 6.0, "red": [0.5, 0.1], "lapse": 0.06, "back": 0.45, "bite": [0.62, 0.14], "start": 1.0},
	"bom": {"eye": 0.13, "speed": 1000.0, "shake": 3.0, "red": [0.36, 0.07], "lapse": 0.01, "back": 0.28, "bite": [0.42, 0.08], "start": 0.6},
	"parado": {"none": true}, "so_segura": {"hold": true},
}
const DUEL := {
	"iniciante": {"delay": 0.30, "predict": 0.66, "tremor": 12.0, "speed": 330.0, "noise": 0.16, "blink": 4.5, "gap": 0.4, "red": [0.66, 0.14], "lapse": 0.12,
			"rate": 4.0, "blue": 0.75, "grab": 0.6, "bubble": 0.2, "early": 0.45, "lie_miss": 0.35, "shake": 4.4},
	"medio": {"delay": 0.23, "predict": 0.82, "tremor": 8.0, "speed": 460.0, "noise": 0.11, "blink": 8.0, "gap": 0.32, "red": [0.52, 0.10], "lapse": 0.07,
			"rate": 5.4, "blue": 0.5, "grab": 0.42, "bubble": 0.5, "early": 0.72, "lie_miss": 0.15, "shake": 5.8},
	"bom": {"delay": 0.18, "predict": 0.92, "tremor": 5.0, "speed": 620.0, "noise": 0.07, "blink": 16.0, "gap": 0.25, "red": [0.38, 0.07], "lapse": 0.025,
			"rate": 7.0, "blue": 0.35, "grab": 0.28, "bubble": 0.8, "early": 0.9, "lie_miss": 0.05, "shake": 7.4},
	"vitor": {"delay": 0.28, "predict": 0.68, "tremor": 11.0, "speed": 360.0, "noise": 0.15, "blink": 5.0, "gap": 0.38, "red": [0.6, 0.13], "lapse": 0.08,
			"rate": 6.2, "blue": 0.35, "grab": 0.45, "bubble": 0.4, "early": 0.5, "lie_miss": 0.25, "shake": 5.2},
	"parado": {"none": true}, "so_segura": {"hold": true},
}


## Direto no motor (testes, simulador).
class Hand:
	extends RefCounted
	var run: Object

	func press() -> void:
		run.press()

	func stick(x: float, y: float) -> void:
		run.stick(x, y)

	func move(dx: float, dy: float) -> void:
		run.move(dx, dy)

	func release() -> void:
		run.release()


## Pelo dedo na tela (`LakeScene`), como a pessoa: serve para fotos e vídeos, com o joystick e a corda no lugar certo.
class Finger:
	extends Hand
	var scene: Object
	var at := Vector2.ZERO

	func press() -> void:
		if run.state == "lake":
			at = Vector2(190.0, float(scene.height) - 112.0)
		else:
			at = Vector2(180.0 + run.duel.paw_x * 0.6, float(scene.height) - 105.0)
		touch("down")

	func stick(x: float, y: float) -> void:
		at = Vector2(scene.lagoon.joy_at) + Vector2(x, y) * 40.0 if scene.lagoon.joy_on else at + Vector2(x, y) * 6.0
		touch("move")

	func move(dx: float, dy: float) -> void:
		at += Vector2(dx, dy) / 1.2
		touch("move")

	func release() -> void:
		touch("up")

	## O teste da tela troca isto por toques de verdade.
	func touch(kind: String) -> void:
		match kind:
			"down": scene.finger_down(1, at)
			"move": scene.finger_move(1, at)
			"up": scene.finger_up(1)


var hand: Hand
var name := "medio"
var fight := ""  ## outro perfil só na briga ("" = o mesmo)
var lake_brain: LakeBrain
var duel_brain: DuelBrain
var _lake_of: Object
var _duel_of: Object
var _frozen := 0


func _init(profile := "medio", scene: Object = null) -> void:
	name = profile
	if scene == null:
		hand = Hand.new()
	else:
		hand = Finger.new()
		(hand as Finger).scene = scene


## Antes de cada passo.
func think(run: Object) -> void:
	hand.run = run
	if run.state == "lake":
		if _lake_of != run.lake:
			_lake_of = run.lake
			lake_brain = LakeBrain.new(name, int(run.plan.seed), hand)
		lake_brain.think(run.lake)
	elif run.state == "fight":
		if _duel_of != run.duel:
			_duel_of = run.duel
			duel_brain = DuelBrain.new(fight if fight != "" else name, int(run.plan.seed), hand)
		duel_brain.think(run.duel)


## A primeira vez congela a cena até a pessoa fazer o gesto: o robô espera um instante e faz. Chamar a cada quadro.
func thaw(scene: Object) -> void:
	var what := str(scene.lagoon.freeze) if scene.mode == "lake" else str(scene.fight.freeze)
	_frozen = _frozen + 1 if what != "" else 0
	if what == "solte":
		if _frozen == 30:
			hand.release()
	elif _frozen > 0 and _frozen % 14 == 0:  # "Toque!": tira o dedo e bate (na aula da briga, várias vezes)
		hand.release()
		hand.press()


# --- A lagoa --------------------------------------------------------------------------------------------------------

class LakeBrain:
	extends RefCounted
	var c: Dictionary
	var r: LakeRng
	var hand: Hand
	var down := 1.0
	var up := -1.0
	var seen: Array = []
	var wave := 0.0
	var was := ""
	var alarm := false
	var touch_at := 0.0
	var tx := 0.0
	var ty := 0.0

	func _init(profile: String, seed_value: int, p_hand: Hand) -> void:
		c = LAKE[profile]
		r = LakeRng.new(seed_value * 7907 + 3)
		hand = p_hand
		down = float(c.get("start", 1.0))
		wave = r.next() * 6.0

	func gauss() -> float:
		var a := sqrt(-2.0 * log(1.0 - r.next()))
		return a * cos(TAU * r.next())

	func think(d: Object) -> void:
		var t: float = d.time
		if c.has("none"):
			return
		if c.has("hold"):
			if not d.holding and t > 0.5:
				hand.press()
			return
		if d.phase == "bite":
			if was != "bite":
				touch_at = t + maxf(0.2, float(c.bite[0]) + gauss() * float(c.bite[1]))
			was = "bite"
			if t >= touch_at:
				hand.press()
			return
		was = d.phase
		var call: Object = d.dance
		if d.danger() > 0:
			if not alarm:
				alarm = true
				up = t + maxf(0.14, float(c.red[0]) + gauss() * float(c.red[1]))
				if r.next() < float(c.lapse):
					up += 0.45
			if d.holding and t >= up:
				hand.release()
			if not d.holding:
				down = 1e9
			return
		if alarm:
			alarm = false
			down = t + float(c.back) * (0.7 + 0.6 * r.next())
		# Aonde levar a isca: a patinha (com atraso de olho) ou o peixe mais perto que gosta dela.
		var goal := Vector2(180.0, (d.top() + d.bottom()) * 0.5)
		if call != null:
			goal = Vector2(call.paw_x, call.paw_y - float(d.base.hang))
		else:
			var near := 1e9
			for f: Object in d.fish:
				if f.front and f.rest <= 0.0:
					var gap := Vector2(f.x - d.bait_x, f.y - d.bait_y).length()
					if gap < near:
						near = gap
						goal = Vector2(f.x + (70.0 if f.x < d.bait_x else -70.0), f.y - 14.0)
		seen.append([t, goal.x, goal.y])
		while seen.size() > 2 and float(seen[1][0]) <= t - float(c.eye):
			seen.pop_front()
		if not d.holding:
			if t >= down:
				hand.press()
				tx = 0.0
				ty = 0.0
			return
		# Polegar no joystick: aponta para onde quer ir, com velocidade limitada e tremendo no ângulo.
		wave += STEP * 5.0
		var ex: float = seen[0][1] - d.bait_x
		var ey: float = seen[0][2] - d.bait_y
		var far := sqrt(ex * ex + ey * ey)
		var angle := atan2(ey, ex) + sin(wave * 0.7) * float(c.shake) * 0.028
		var m := minf(1.0, 0.0 if far < 10.0 else 0.25 + far / 62.0)
		var mx := cos(angle) * m - tx
		var my := sin(angle) * m - ty
		var l := sqrt(mx * mx + my * my)
		var step := float(c.speed) / 44.0 * STEP * 0.8
		tx += mx / l * step if l > step else mx
		ty += my / l * step if l > step else my
		hand.stick(tx, ty)


# --- A briga --------------------------------------------------------------------------------------------------------

class DuelBrain:
	extends RefCounted
	var c: Dictionary
	var r: LakeRng
	var hand: Hand
	var mem: Array = []
	var hist: Array = []
	var sync := false
	var was_air := false
	var fog := 0.0  ## erro no lodo
	var fog_left := 0.0  ## (soltos: Vector2 é de 32 bits e o sorteio saía noutro passo)
	var shake := Vector2.ZERO
	var shake_to := Vector2.ZERO
	var shake_left := 0.0
	var blink_at := 0.0
	var blink_end := -1.0
	var bias := 0.0
	var release_at := -1.0
	var press_at := 0.6
	var swipe := 0.0
	var pull_from := -1.0
	var lie := {}
	var lie_to := 0.0
	var want_prize := -1  ## -1 não decidiu, 0 não, 1 sim
	var was_danger := 0
	var tapping := false

	func _init(profile: String, seed_value: int, p_hand: Hand) -> void:
		c = (DUEL[profile] as Dictionary).duplicate(true)
		r = LakeRng.new(seed_value * 104729 + 7)
		hand = p_hand
		if not c.has("none") and not c.has("hold"):  # cada partida é um dia: melhor ou pior que a média
			var day := 0.78 + 0.5 * r.next()
			for key: String in ["delay", "tremor", "noise", "gap", "lapse", "grab", "blue"]:
				c[key] *= day
			c.blink /= day
			c.red = [float(c.red[0]) * (0.7 + 0.3 * day), c.red[1]]
			c.rate /= sqrt(day)
			c.shake /= sqrt(day)
		blink_at = 2.0 + r.next() * 6.0

	func gauss() -> float:
		var a := sqrt(-2.0 * log(1.0 - r.next()))
		return a * cos(TAU * r.next())

	## Bate o dedo na tela no ritmo dele.
	func beat(d: Object) -> void:
		swipe += STEP * float(c.rate)
		if fmod(swipe, 1.0) < 0.45:
			if not d.holding:
				hand.press()
		elif d.holding:
			hand.release()

	func think(d: Object) -> void:
		if c.has("none"):
			return
		if c.has("hold"):
			if not d.holding:
				hand.press()
			return
		mem.append({"x": d.paw_x, "y": d.paw_y, "vx": (d.paw_x - d.paw_px) / STEP, "vy": (d.paw_y - d.paw_py) / STEP, "ghosts": d.ghosts.duplicate(true),
				"goal": d.goal_x if d.goal_on else 0.0, "stuck": d.stuck, "prize": d.prize.duplicate(), "air": d.mode == "hop"})
		if mem.size() > roundi(float(c.delay) / STEP) + 1:
			mem.pop_front()
		var seen: Dictionary = mem[0]
		shake_left -= STEP
		if shake_left <= 0.0:
			shake_left = 0.12 + 0.18 * r.next()
			var a := r.next() * 6.283
			var m := r.next() * float(c.tremor)
			shake_to = Vector2(cos(a) * m, sin(a) * m)
		shake += (shake_to - shake) * minf(1.0, 90.0 * STEP / maxf(1.0, (shake_to - shake).length()))

		var danger: int = d.danger()
		if danger > 0 and was_danger == 0:
			var lapse := 0.45 if r.next() < float(c.lapse) else 0.0
			# Nas faíscas dá para contar e soltar no ritmo: quem joga adianta um terço da reação.
			release_at = d.time + maxf(0.12, float(c.red[0]) * (0.67 if not d.charge.is_empty() else 1.0) + gauss() * float(c.red[1])) + lapse
			press_at = -1.0
		if danger == 0 and was_danger > 0:
			press_at = d.time + maxf(0.08, float(c.grab) * (0.7 + 0.6 * r.next()))
		was_danger = danger
		if danger > 0:
			if d.time < release_at:  # até perceber, continua fazendo o que fazia
				if tapping:
					beat(d)
				return
			tapping = false
			if d.holding:
				hand.release()
			return
		if d.phase == "pull":
			if pull_from < 0.0:
				pull_from = d.time + float(c.blue) * (0.8 + 0.5 * r.next())
				tapping = false
			if d.time >= pull_from:
				tapping = true
				beat(d)
			return
		pull_from = -1.0
		if not d.holding:
			if press_at < 0.0:
				press_at = d.time + float(c.grab)
			if d.time >= press_at:
				hand.press()
				press_at = -1.0
			return
		if d.phase != "play":
			return
		# Distração: o dedo para por um instante.
		if d.time > blink_at:
			blink_end = d.time + float(c.gap) * (0.6 + 0.8 * r.next())
			blink_at = blink_end + float(c.blink) * (0.5 + r.next())
		if d.time < blink_end:
			return
		if d.style == "stuck":
			if seen.stuck:
				swipe += STEP * float(c.shake) / 2.0
				hand.move(sin(swipe * TAU) * 30.0 * float(c.shake) * STEP * 3.1, 0.0)
			else:
				hand.move(-d.ring_x * 0.1, 0.0)
			return
		var goal := Vector2.ZERO
		if d.style == "tug":  # puxa contra a sobra: posição, velocidade e a força do peixe que foi sentindo
			var off: float = seen.x + seen.vx * float(c.delay) * float(c.predict) - seen.goal
			bias = clampf(bias + off * STEP * 2.2, -46.0, 46.0)
			goal = Vector2(seen.x - clampf(off * 1.1 + seen.vx * 0.1 + bias, -70.0, 70.0), 0.0)
		else:
			goal = _follow(d, seen)
		var dx: float = goal.x + shake.x - d.ring_x
		var dy: float = goal.y + shake.y - d.ring_y
		var length := sqrt(dx * dx + dy * dy)
		var most := float(c.speed) * STEP
		var f := most / length if length > most else 1.0
		if length * f >= 0.3:
			var n := 1.0 + gauss() * float(c.noise) * 2.2
			var w := gauss() * float(c.noise)
			hand.move((dx * n - dy * w) * f, (dy * n + dx * w) * f)

	func _follow(d: Object, seen: Dictionary) -> Vector2:
		var ahead := float(c.delay) * float(c.predict)
		var goal := Vector2(seen.x + seen.vx * ahead, seen.y + seen.vy * ahead)
		hist.append(Vector2(d.paw_x, d.paw_y))
		if hist.size() > 5:
			hist.pop_front()
		var air: bool = d.mode == "hop"
		if d.style == "hops":  # viu o fantasma e pula junto, ou é pego de surpresa
			if air and not was_air:
				sync = r.next() < float(c.early)
			was_air = air
			if sync and (air or seen.air):
				goal = hist[0]
		if d.style == "fake" and not (seen.ghosts as Array).is_empty():
			var ghost: Dictionary = seen.ghosts[0]
			var fake := bool(ghost.get("fake", false))
			var key := "%s:%s" % [ghost.x, fake]
			if lie.is_empty() or lie.key != key:
				lie = {"key": key, "wrong": r.next() < float(c.lie_miss)}
			lie_to = ghost.x if fake == bool(lie.wrong) else (-ghost.x if absf(seen.x) < 28.0 else seen.x)
			goal = Vector2(seen.x + signf(lie_to - seen.x) * 9.0, seen.y)
		elif d.style == "fake" and not lie.is_empty() and air:
			goal = hist[0] if not lie.wrong else Vector2(lie_to, seen.y)
		elif d.ghosts.is_empty() and not air:
			lie = {}
		if d.hidden:  # no lodo só vê as bolhas: erro que passeia
			fog_left -= STEP
			if fog_left <= 0.0:
				fog = (r.next() * 2.0 - 1.0) * (10.0 + float(c.tremor) * 1.4)
				fog_left = 0.35
			goal.x += fog
		if not (seen.prize as Dictionary).is_empty() and seen.prize.y < 34.0 and seen.prize.y > -50.0:
			if want_prize < 0:
				want_prize = int(r.next() < float(c.bubble))
			if want_prize == 1:
				goal = Vector2(seen.prize.x, seen.prize.y)
		elif (seen.prize as Dictionary).is_empty():
			want_prize = -1
		return goal
