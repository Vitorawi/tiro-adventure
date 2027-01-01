extends SceneTree
## A mãozinha do guia: espera, demonstra em laço, some no toque e volta depois de soltar.
## --headless --path game -s res://tests/guide_hand_test.gd

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("GUIDE_HAND: " + message)


func touch(hand: Node, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	hand.call("_input", event)


func step(hand: Node, seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		hand.call("_process", minf(left, 0.02))
		left -= 0.02


## Com o alvo em qualquer canto, a mão inteira aparece na tela (nos quatro gestos).
func _inside(hand: TextureRect) -> void:
	var screen := root.get_visible_rect().size
	for spot: Vector2 in [Vector2(180, 300), Vector2(180, screen.y - 20), Vector2(20, screen.y - 20), Vector2(screen.x - 16, screen.y - 30), Vector2(screen.x - 16, 300), Vector2(14, 14), Vector2(screen.x - 16, 16)]:
		for kind: String in ["tap", "drag"]:
			hand.call("rest")
			if kind == "tap": hand.call("tap", spot)
			else: hand.call("drag", screen / 2.0, spot)
			var out := 0.0
			for i in 150:
				step(hand, 0.02)
				if not hand.visible or hand.modulate.a < 0.05: continue
				for edge: Vector2 in hand.get("OUTLINE"):
					var p: Vector2 = hand.get_global_transform() * (edge * hand.size)
					out = maxf(out, maxf(maxf(-p.x, -p.y), maxf(p.x - screen.x, p.y - screen.y)))
			check(out <= 1.0, "%s em %s: a mão sai %.0f px da tela" % [kind, spot, out])
	hand.call("rest")


func _run() -> void:
	var hand: TextureRect = (load("res://scripts/ui/guide_hand.gd") as GDScript).new()
	root.add_child(hand)
	hand.set_process(false)
	_inside(hand)
	var tip := func() -> Vector2: return hand.position + Vector2(27, 3)
	# Toque: espera 0,65 s, encosta a ponta do dedo no alvo e some antes de recomeçar.
	hand.call("tap", Vector2(100, 200))
	step(hand, 0.6)
	check(not hand.visible, "espera antes de aparecer")
	step(hand, 0.1)
	check(hand.visible, "aparece depois da espera")
	var nearest := 999.0
	for i in 75:
		step(hand, 0.02)
		nearest = minf(nearest, (tip.call() as Vector2).distance_to(Vector2(100, 200)))
	check(nearest < 1.0, "a ponta do dedo encosta no alvo: %.1f" % nearest)
	# Chamar a cada quadro não recomeça.
	var clock: float = hand.get("_clock")
	hand.call("tap", Vector2(120, 200))
	check(is_equal_approx(float(hand.get("_clock")), clock), "repetir o gesto não recomeça o laço")
	# Tocou: some; soltou: volta só depois de 2,4 s.
	touch(hand, true)
	step(hand, 0.1)
	check(not hand.visible, "some enquanto o dedo está na tela")
	step(hand, 5.0)
	check(not hand.visible, "e não volta com o dedo na tela")
	touch(hand, false)
	step(hand, 2.3)
	check(not hand.visible, "espera depois de soltar")
	step(hand, 0.2)
	check(hand.visible, "volta 2,4 s depois")
	# Arrastar: sai de A e chega em B; ponto que anda (Callable) é seguido.
	var goal := [Vector2(300, 100)]
	hand.call("drag", Vector2(50, 600), func() -> Vector2: return goal[0], 0.0)
	step(hand, 0.02)
	check((tip.call() as Vector2).distance_to(Vector2(50, 600)) < 4.0, "arrasto começa na peça")
	step(hand, 1.55)
	check((tip.call() as Vector2).distance_to(goal[0]) < 4.0, "e chega no alvo: " + str(tip.call()))
	goal[0] = Vector2(200, 150)
	step(hand, 0.02)
	check((tip.call() as Vector2).distance_to(goal[0]) < 4.0, "seguindo quando ele anda")
	# Esfregar: passa dos dois lados do alvo.
	hand.call("rub", Vector2(180, 600), Vector2(180, 400), 0.0)
	var left := 999.0
	var right := -999.0
	for i in 150:
		step(hand, 0.02)
		if (tip.call() as Vector2).y < 470.0:
			left = minf(left, (tip.call() as Vector2).x)
			right = maxf(right, (tip.call() as Vector2).x)
	check(left < 142.0 and right > 218.0, "esfrega de um lado ao outro: %.0f a %.0f" % [left, right])
	hand.call("pat", Vector2(180, 300), 52.0, 0.0)
	step(hand, 0.02)
	check(str(hand.get("kind")) == "pat" and hand.visible, "carinho")
	hand.call("rest")
	step(hand, 1.0)
	check(not hand.visible, "descansa")
	# Menos animação: parada, apontando.
	Motion.reduced = true
	hand.call("tap", Vector2(90, 90), 0.0)
	step(hand, 0.4)
	check(hand.visible and (tip.call() as Vector2) == Vector2(90, 90) and is_equal_approx(hand.modulate.a, 1.0), "com Menos animação fica parada no alvo")
	Motion.reduced = false
	hand.free()
	print("GUIDE_HAND: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)
