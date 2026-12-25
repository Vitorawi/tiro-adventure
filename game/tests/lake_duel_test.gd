extends SceneTree
## Regras da briga (`LakeDuel`), as mesmas conferências do laboratório (`tools/lab_briga/teste.js`): nada sai do quadro, todo
## peixe fica azul e vermelho, o azul conta cada toque até o tempo acabar, o vermelho castiga aos poucos e cada ajuda ajuda.
## A cópia passo a passo do laboratório é conferida no `lake_port_test`; a tela, no `lake_game_test`.

const DUEL := "res://scripts/state/lake_duel.gd"
const LakePlay := preload("res://tests/helpers/lake_play.gd")
const LakeBot := preload("res://tests/helpers/lake_bot.gd")
const STEP := 1.0 / 60.0

var motor: GDScript
var data: Dictionary
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("BRIGA: " + message)


func _new(id: String, opts: Dictionary = {}) -> Object:
	return (load(DUEL) as GDScript).new(id, opts)


func _steps(duel: Object, count: int) -> void:
	for i in count:
		duel.step()


func _run() -> void:
	motor = load("res://scripts/state/lake_fishing.gd")
	data = motor.call("data").duel
	_everyone()
	_blue()
	_red()
	_helps()
	_power()
	print("LAKE_DUEL " + ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(0 if failures == 0 else 1)


## 1. Cada peixe, nas três dificuldades: nada sai do quadro, as medidas ficam no lugar e o jeito dele aparece.
func _everyone() -> void:
	var catalog: Dictionary = motor.call("catalog")
	var ids: Array = catalog.fish.keys() + catalog.legends.keys()
	check(ids.all(func(id: String) -> bool: return data.fish.has(id)), "1: ficha da briga de todos")
	var won := 0
	for n in ids.size() * 3:
		var id := str(ids[n / 3])
		var duel := _new(id, {"seed": n + 1, "diff": float(n % 3)})
		var brain: Object = LakeBot.DuelBrain.new(["iniciante", "medio", "bom"][n % 3], n + 1, _hand(duel))
		var stage := 0
		var blue := false
		var red := false
		var styles := {}
		var bad := ""
		while duel.state == "fight" and duel.time < 150.0:
			brain.think(duel)
			if duel.power >= 1.0:
				duel.tap_dog()
			duel.step()
			duel.events.clear()
			styles[duel.style] = true
			blue = blue or duel.phase == "pull"
			red = red or duel.danger() == 2
			if absf(duel.paw_x) > 120.0 or duel.paw_y < -112.0 or duel.paw_y > 70.0 or not is_finite(duel.ring_x + duel.ring_y):
				bad = "patinha fora do quadro (%.0f, %.0f)" % [duel.paw_x, duel.paw_y]
			if duel.tire < 0.0 or duel.tire > 1.0 or duel.heat < 0.0 or duel.power < 0.0 or duel.power > 1.0 or duel.length > duel.total * 1.5 + 0.01:
				bad = "medida fora do lugar"
			if duel.stage < stage or (duel.phase == "pull" and duel.danger() != 0):
				bad = "rodada voltou ou azul com perigo"
			stage = duel.stage
		check(bad == "", "1: %s: %s" % [id, bad])
		check(duel.state != "fight", "1: %s não terminou" % id)
		won += int(duel.state == "won")
		if duel.state == "won":
			check(blue and red, "1: %s ganhou sem azul ou sem vermelho" % id)
			for row: Dictionary in data.fish[id].rounds:
				check(styles.has(str(row.get("trick", data.fish[id].trick))), "1: %s sem o jeito dele" % id)
	check(won >= ids.size(), "1: os robôs ganharam só %d de %d" % [won, ids.size() * 3])


## A mão do robô direto no motor da briga.
func _hand(duel: Object) -> Object:
	var hand: Object = LakeBot.Hand.new()
	hand.run = duel
	return hand


func _in_blue(help := "") -> Object:
	var duel := _new("fish_lambari", {"seed": 3, "help": help})
	duel.press()
	_steps(duel, 30)
	duel.release()
	duel.call("_begin_pull")
	return duel


## 2. Azul: o tempo espera o primeiro toque, cada toque (ou risco) puxa e não há limite; passar do tempo nunca castiga.
func _blue() -> void:
	var duel := _in_blue()
	var left: float = duel.phase_left
	_steps(duel, 40)
	check(duel.phase_left == left and not duel.pulling, "2: o tempo espera o primeiro toque")
	check(duel.press() and duel.pump_count == 1, "2: encostar é um toque")
	check(duel.tap() and duel.pump_count == 2, "2: o segundo dedo conta")
	var from: float = duel.length
	_steps(duel, 12)
	check(from - duel.length > 0.6 and duel.phase_left < left, "2: os toques puxam a linha (%.2f) e o tempo corre" % (from - duel.length))
	for by: Vector2 in [Vector2(0, 5), Vector2(0, -5), Vector2(5, 0), Vector2(-5, 0)]:
		var count: int = duel.pump_count
		for i in 10:
			duel.move(by.x, by.y)
		check(duel.pump_count == count + 1, "2: riscar %s conta um" % by)
	duel = _in_blue()
	var taps := 0
	while duel.phase == "pull":
		if taps < 60 and floori(duel.pull_clock() * 9.0) > taps:
			check(duel.tap(), "2: toque %d conta" % taps)
			taps += 1
		duel.step()
	check(taps > 14 and duel.last_taps == taps and duel.phase == "cheer" and duel.danger() == 0, "2: acabou no tempo, com %d toques" % taps)
	duel.press()
	duel.release()
	check(duel.heat == 0.0 and duel.red_late == 0, "2: tocar no respiro não é erro")
	while duel.phase == "cheer":
		duel.step()
	check(duel.phase == "warn", "2: depois vem o aviso (%s)" % duel.phase)
	duel.press()
	duel.release()
	duel.step()
	check(duel.heat == 0.0 and duel.red_late == 0, "2: tocar no aviso não é erro")


## Chega ao vermelho depois de um azul e toca `touches` vezes: [briga depois do vermelho, calor da linha].
func _through_red(touches: int, help := "") -> Array:
	var duel := _in_blue(help)
	for i in 8:
		duel.tap()
	while duel.phase != "red":
		duel.step()
	_steps(duel, 16)
	for i in touches:
		duel.press()
		duel.step()
		duel.release()
		duel.step()
	var hot: float = duel.heat
	while duel.phase == "red":
		duel.step()
	return [duel, hot]


## 3. Vermelho: parar na hora vale; cada toque esquenta um pouco, sem perder um nó de uma vez; segurar perde.
func _red() -> void:
	var calm := _through_red(0)
	check(float(calm[1]) == 0.0 and calm[0].red_ok == 1 and calm[0].red_late == 0, "3: parar na hora vale")
	var one := _through_red(1)
	check(float(one[1]) > 0.05 and float(one[1]) < 0.5 and one[0].red_late == 1 and one[0].red_ok == 0, "3: um toque esquenta um pouco (%.2f)" % one[1])
	check(float(_through_red(3)[1]) > float(one[1]) * 2.0, "3: três toques esquentam mais")
	var stubborn := _new("fish_lambari", {"seed": 3})
	stubborn.press()
	while stubborn.state == "fight" and stubborn.time < 120.0:
		stubborn.step()
	check(stubborn.state == "lost", "3: só segurar perde (%s)" % stubborn.state)


## 4. Cada ajuda da briga muda o que promete.
func _helps() -> void:
	var plain := _new("fish_lambari", {"seed": 3})
	check(_new("fish_lambari", {"seed": 3, "help": "swivel"}).d.radius > plain.d.radius, "4: argola maior")
	check(_new("fish_lambari", {"seed": 3, "help": "glow"}).d.warn > plain.d.warn, "4: aviso mais longo")
	check(_new("fish_lambari", {"seed": 3, "help": "steel_line"}).knots_max == plain.knots_max + 1, "4: um nó a mais")
	check(_in_blue("tiny_hook").phase_left > _in_blue().phase_left, "4: mais tempo no azul")
	var helped := _new("fish_lambari", {"seed": 3, "knots": 2, "warn": 1.3})
	check(helped.knots_max == plain.knots_max + 2 and helped.d.warn > plain.d.warn, "4: ajuda pela tentativa")
	for id: String in ["float", "sinker"]:
		var help: Dictionary = motor.call("data").helps[id]
		check(help.has("lake") and not help.has("duel"), "4: %s ajuda na lagoa, não na briga" % id)


## 5. A patinha do Tiro só puxa cheia, e na aula a linha não arrebenta.
func _power() -> void:
	var duel := _new("fish_lambari", {"seed": 3, "power": 0.5})
	check(duel.power == 0.5 and not duel.tap_dog(), "5: vazia não puxa")
	duel.power = 1.0
	duel.press()
	_steps(duel, 40)
	var before: float = duel.length
	check(duel.tap_dog(), "5: cheia puxa")
	_steps(duel, 60 * 4)
	check(duel.power < 1.0 and duel.length < before, "5: o Tiro puxou a linha (%.2f → %.2f)" % [before, duel.length])
	var lesson := _new("fish_lambari", {"seed": 3, "safe": true})
	lesson.press()
	_steps(lesson, 60 * 30)
	check(lesson.state == "fight" and lesson.knots >= 1, "5: na aula ninguém perde (%s)" % lesson.state)
