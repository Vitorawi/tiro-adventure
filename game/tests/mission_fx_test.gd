extends SceneTree
## O que voa nas Missões (`MissionFx`): os desenhos são reaproveitados, cada voo termina uma vez, as moedas somam certo,
## com "Menos animação" tudo acaba na hora e limpar no meio não deixa nada para trás.

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)
		printerr("FALHOU: ", what)


func _wait(fx: Control, limit: float = 6.0) -> void:
	var until := Time.get_ticks_msec() + int(limit * 1000.0)
	while fx.busy() and Time.get_ticks_msec() < until:
		await process_frame


func _shown(fx: Control) -> int:
	var count := 0
	for child: Node in fx.get_children():
		if child is TextureRect and child.visible:
			count += 1
	return count


func _run() -> void:
	root.size = Vector2i(360, 780)
	await process_frame
	var motion: GDScript = load("res://scripts/ui/motion.gd")
	var script: GDScript = load("res://scripts/ui/mission_fx.gd")
	var host := Control.new()
	host.name = "Main"
	host.size = Vector2(360.0, 780.0)
	root.add_child(host)
	var fx: Control = script.call("of", host)
	await process_frame
	_check(fx.get_parent() == host and script.call("of", host) == fx, "a camada é uma só, dentro da casca")
	_check(fx.mouse_filter == Control.MOUSE_FILTER_IGNORE and fx.z_index == 9, "a camada não pega toque e fica entre as telas e as folhas")

	# Moedas: as partes somam o valor, cada uma chega uma vez.
	for amount: int in [1, 7, 10, 45, 250]:
		var got := [0, 0, 0]
		fx.coins(amount, Vector2(180.0, 400.0), Vector2(320.0, 40.0), 1.0,
			func(part: int) -> void:
				got[0] += part
				got[1] += 1,
			func() -> void: got[2] += 1)
		_check(_shown(fx) == int(script.call("coin_count", amount)), "%d moedas: %d moedinhas no ar" % [amount, _shown(fx)])
		await _wait(fx)
		_check(got == [amount, int(script.call("coin_count", amount)), 1], "%d moedas: somou %s" % [amount, got])
		_check(_shown(fx) == 0, "%d moedas: nada fica na tela" % amount)
	var nodes := fx.get_child_count()

	# Voo, salto, carimbo, faíscas e corações: terminam uma vez e devolvem os desenhos.
	var icon: Texture2D = load("res://assets/sprites/ui/missions/carrot.png")
	var ends := [0, 0, 0, 0]
	fx.fly(icon, Vector2(60.0, 600.0), Vector2(180.0, 100.0), 46.0, 300.0, 46.0, func() -> void: ends[0] += 1)
	fx.launch(icon, Rect2(100.0, 400.0, 47.0, 47.0), Vector2(270.0, 740.0), 300.0, 26.0, func() -> void: ends[1] += 1)
	fx.stamp(Vector2(180.0, 500.0), 74.0, 0, true, func() -> void: ends[2] += 1)
	fx.sparks(Vector2(100.0, 200.0), 8, 60.0)
	fx.hearts(3, Vector2(180.0, 300.0))
	await _wait(fx)
	_check(ends[0] == 1 and ends[1] == 1 and ends[2] == 1, "cada voo termina uma vez: %s" % [ends])
	_check(_shown(fx) == 1, "só o carimbo fica até alguém limpar: %d" % _shown(fx))
	fx.clear_stamps()
	await _wait(fx)
	_check(_shown(fx) == 0, "o carimbo some")
	for i in 4:
		fx.sparks(Vector2(100.0, 200.0), 8, 60.0)
		fx.coins(12, Vector2(180.0, 400.0), Vector2(320.0, 40.0))
		await _wait(fx)
	_check(fx.get_child_count() <= nodes + 14, "os desenhos são reaproveitados (%d para %d)" % [nodes, fx.get_child_count()])

	# A pessoa: sai exatamente de um retângulo e pousa exatamente no outro.
	var person: Texture2D = load("res://assets/sprites/ui/missions/person_lais.png")
	var ratio := person.get_width() / float(person.get_height())
	var middle := Rect2(60.0, 156.0, 274.0 * ratio, 274.0)
	var strip := Rect2(11.0, 22.0, 128.0 * ratio, 128.0)
	var flying := fx.get_node("FlyingBox/FlyingPerson") as Control
	var box := flying.get_parent() as Control  # recorta só o pé (aqui nenhum): o retângulo é o da pessoa
	var landed := [Rect2(), 0]
	fx.hop(person, middle, strip, true, func() -> void: landed[1] += 1)
	_check(Rect2(box.position, flying.size * flying.scale).is_equal_approx(middle), "a pessoa sai do lugar dela")
	while fx.busy():
		landed[0] = Rect2(box.position, flying.size * flying.scale)
		await process_frame
	_check(landed[1] == 1 and not box.visible, "pousou uma vez e saiu de cena")
	_check(Rect2(box.position, flying.size * flying.scale).is_equal_approx(strip), "a pessoa pousa no lugar da faixa")

	# Limpar no meio: nada fica, e nada termina depois.
	ends[3] = 0
	fx.fly(icon, Vector2(60.0, 600.0), Vector2(180.0, 100.0), 46.0, 400.0, 46.0, func() -> void: ends[3] += 1)
	fx.stamp(Vector2(180.0, 500.0), 74.0)
	await process_frame
	await process_frame
	fx.clear()
	_check(_shown(fx) == 0 and not fx.busy(), "limpar no meio não deixa nada")
	for i in 40:
		await process_frame
	_check(ends[3] == 0, "o que foi cancelado não termina depois")

	# Menos animação: nada voa, tudo termina na hora.
	motion.set("reduced", true)
	var quick := [0, 0, 0]
	fx.fly(icon, Vector2(60.0, 600.0), Vector2(180.0, 100.0), 46.0, 400.0, 46.0, func() -> void: quick[0] += 1)
	fx.coins(30, Vector2(180.0, 400.0), Vector2(320.0, 40.0), 1.0, func(part: int) -> void: quick[1] += part)
	fx.hop(person, middle, strip, false, func() -> void: quick[2] += 1)
	fx.sparks(Vector2.ZERO)
	fx.hearts(3, Vector2.ZERO)
	_check(quick == [1, 30, 1] and _shown(fx) == 0 and not fx.busy(), "com Menos animação acaba na hora: %s, %d à vista" % [quick, _shown(fx)])
	motion.set("reduced", false)

	host.queue_free()
	await process_frame
	print("TEST: PASS" if _failures.is_empty() else "TEST: FAIL (%d)" % _failures.size())
	quit(0 if _failures.is_empty() else 1)
