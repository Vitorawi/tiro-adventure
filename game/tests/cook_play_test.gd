extends SceneTree
## Motor puro do Cozinhar junto (CookPlay): robôs lento/médio/perfeito e as regras que já deram problema.
## `-- --measure` imprime a tabela completa sem asserts de taxa.

const Bot := preload("res://tests/helpers/cook_play_bot.gd")
const DISHES := [
	["carrot", "potato"], ["carrot"], ["pumpkin", "potato"], ["oat", "carrot"], ["egg", "potato"], ["corn", "banana", "milk"],
]
var failed := 0


func check(ok: bool, message: String) -> void:
	if ok:
		return
	failed += 1
	printerr("FAIL: " + message)


func _initialize() -> void:
	var measure := "--measure" in OS.get_cmdline_user_args()
	_bots(measure)
	_crooked_spin()
	_coast()
	_pour_again()
	_designs()
	_first_piece()
	print("cook_play_test: %s" % ("PASS" if failed == 0 else "FAIL (%d)" % failed))
	quit(0 if failed == 0 else 1)


## Taxa de 3 estrelas por robô e nível (todas as receitas juntas).
func _bots(measure: bool) -> void:
	var seeds := 5 if measure else 3
	for level: int in [1, 5, 9]:
		var rows: Array = []
		for quality in 3:
			var three := 0
			var total := 0
			var time := 0.0
			var fraction := 0.0
			for i in DISHES.size():
				var dish: Array = DISHES[i]
				for s in seeds:
					var r: Dictionary = Bot.play(dish, level, quality, 100 + s * 31 + i)
					total += 1
					three += int(r.stars == 3)
					time += float(r.time)
					fraction += float(r.fraction)
					check(bool(r.done), "partida termina (%s nível %d robô %d)" % [dish, level, quality])
					if quality == 2:
						check(int(r.stars) == 3, "perfeito faz 3 estrelas (%s nível %d: %.3f %s %s)" % [dish, level, r.fraction, r.parts, r.counts])
			rows.append({"rate": float(three) / total, "time": time / total, "fraction": fraction / total})
		print("nível %d: 3 estrelas lento %d%% médio %d%% perfeito %d%% | fração %.2f %.2f %.2f | tempo %.0f %.0f %.0f s" % [level,
			roundi(rows[0].rate * 100), roundi(rows[1].rate * 100), roundi(rows[2].rate * 100),
			rows[0].fraction, rows[1].fraction, rows[2].fraction, rows[0].time, rows[1].time, rows[2].time])
		if not measure:
			check(float(rows[1].rate) >= [0.85, 0.75, 0.6][[1, 5, 9].find(level)], "médio faz 3 estrelas na maioria (nível %d: %.2f)" % [level, rows[1].rate])
			check(float(rows[0].rate) <= 0.25, "lento quase nunca faz 3 (nível %d: %.2f)" % [level, rows[0].rate])


## A primeira peça da aula (a orelhinha) cai sempre no lugar certo, em qualquer hora do toque e altura de tela.
func _first_piece() -> void:
	for tall: float in [640.0, 720.0, 780.0, 844.0]:
		for seed_value in 4:
			for late: float in [0.0, 0.7, 3.1]:
				var run := CookPlay.new_run(["carrot", "potato"], 1, {"h": tall, "seen": {}, "seed": seed_value})
				run._enter_stage(2)
				run.trans = 0.0
				run._load_piece()
				for i in int((run.load_t + 0.05 + late) / CookPlay.STEP):
					run.step(CookPlay.STEP)
				run.press(Vector2(180, 400))
				run.release()
				check(not run.fall.is_empty() and absf(float(run.fall.get("x", 999.0)) - run.target().x) < 0.5 or absf(float(run.fall.get("err", 99.0))) < 0.5,
					"a primeira peça cai no lugar (h %d, toque aos %.1f s): %s alvo %s" % [tall, late, run.fall, run.target()])


func _stir_run(level: int = 1) -> CookPlay.Run:
	var seen := {}
	for key: String in CookPlay.data().gestures:
		seen[key] = true
	var run := CookPlay.new_run(["carrot"], level, {"seen": seen, "seed": 3})
	run._enter_stage(1)
	run.trans = 0.0
	run.switches.clear()
	return run


## Círculo torto e fora do centro: conta a direção do movimento, não o centro da panela.
func _crooked_spin() -> void:
	var run := _stir_run()
	var pot := run.pot()
	var g := run.green()
	var speed := (g.x + g.y) * 0.5
	var center := Vector2(float(pot.cx) + 55.0, float(pot.cy) + 30.0)
	var angle := 0.0
	var ok := 0
	var total := 0
	run.press(center + Vector2(46, 0))
	for i in 120 * 5:
		angle += speed * CookPlay.STEP
		run.move(center + Vector2(cos(angle) * 46.0, sin(angle) * 28.0))
		run.step(CookPlay.STEP)
		if i > 180:
			total += 1
			ok += int(run.speed_n >= g.x and run.speed_n <= g.y)
	check(ok > total * 0.9, "giro torto e fora do centro fica no verde (%d de %d)" % [ok, total])


## Soltar por 0,6 s não derruba a velocidade.
func _coast() -> void:
	var run := _stir_run()
	var pot := run.pot()
	var g := run.green()
	var angle := 0.0
	run.press(_oval(pot, angle))
	for i in 120 * 3:
		angle += (g.x + g.y) * 0.5 * CookPlay.STEP
		run.move(_oval(pot, angle))
		run.step(CookPlay.STEP)
	var before := run.speed_n
	run.release()
	for i in 72:
		run.step(CookPlay.STEP)
	check(before >= g.x and run.speed_n >= before * 0.97, "soltar 0,6 s não derruba (%.2f -> %.2f)" % [before, run.speed_n])


func _oval(pot: Dictionary, angle: float) -> Vector2:
	return Vector2(float(pot.cx) + cos(angle) * 60.0, float(pot.cy) + sin(angle) * 40.0)


## Despejo: soltar cedo não julga, e dá para voltar a segurar até a altura certa.
func _pour_again() -> void:
	var run := _stir_run()
	run._enter_stage(2)
	run.trans = 0.0
	var at := Vector2(300, run.h - 80)
	run.press(at)
	for i in 60:
		run.step(CookPlay.STEP)
	run.release()
	var low := run.level_fill
	check(run.pstep == "pour" and low > 0.15, "soltou cedo: continua no despejo (%.2f)" % low)
	for i in 60:
		run.step(CookPlay.STEP)
	check(is_equal_approx(run.level_fill, low), "parado não sobe nem desce")
	run.press(at)
	while run.level_fill < float(run.d.plate.pour_target):
		run.step(CookPlay.STEP)
	run.release()
	check(run.pstep == "pause" and run.counts[2] == 1, "soltar na altura certa vale Perfeito (%s %s)" % [run.pstep, run.counts])


func _designs() -> void:
	check(CookPlay.design_for("papinha") == "face" and CookPlay.design_for("sopinha") == "bone" and CookPlay.design_for("mingau") == "paw", "desenho por tipo")
	for id: String in CookPlay.data().design_defs:
		var path := CookPlay.design_path(id)
		check(path.size() > 100, "%s: caminho do creme (%d)" % [id, path.size()])
		for level: int in [1, 5, 9]:
			var slots := CookPlay.design_slots(id, level)
			check(slots.size() >= 4, "%s nível %d: peças (%d)" % [id, level, slots.size()])
			for slot: Dictionary in slots:
				check(CookPlay.data().art.has(str(slot.img)), "arte %s" % slot.img)
