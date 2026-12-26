extends SceneTree
## A faixa nos estados novos: em três larguras e com as frases mais compridas nada corta nem encosta, os alvos têm
## 44 px, trocar de estado não cria nós, "Menos animação" cai no fim e o conteúdo antigo desenha como antes.

const WIDTHS: Array[float] = [344.0, 374.0, 396.0]

var failures := 0
var strip: Control
var states: Dictionary
var motion: GDScript


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, context: String) -> void:
	if not ok:
		failures += 1
		push_error("Faixa: " + context)


func _wait(frames := 2) -> void:
	for i in frames:
		await process_frame


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	root.get_node("GameState").call("reset")
	root.get_node("GameState").call("dev_set_phase", "puppy")
	motion = load("res://scripts/ui/motion.gd")
	motion.set("reduced", true)
	states = load("res://tests/speaker_strip_shots.gd").call("states")
	strip = load("res://scripts/ui/speaker_strip.gd").new()
	root.add_child(strip)
	strip.position = Vector2(8.0, 120.0)
	await _layouts()
	await _old_content()
	await _nodes_and_hooks()
	print("speaker_strip_test: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)


func _find(node_name: String) -> Control:
	return strip.find_child(node_name, true, false) as Control


func _local(node: Control) -> Rect2:
	var rect := node.get_global_rect()
	rect.position -= strip.global_position
	return rect


## As letras de cada linha (não a caixa do rótulo).
func _ink(label: Label, context: String) -> Array[Rect2]:
	var font := label.get_theme_font("font")
	var px := label.get_theme_font_size("font_size")
	var lines := label.text.split("\n")
	var spacing := label.get_theme_constant("line_spacing")
	var box := _local(label)
	var result: Array[Rect2] = []
	for i in lines.size():
		var wide := font.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		check(wide <= box.size.x + 0.5, "%s: frase cortada \"%s\"" % [context, label.text])
		result.append(Rect2(box.position.x, box.position.y + i * (font.get_height(px) + spacing) + 0.15 * px, wide,
			font.get_height(px) - 0.3 * px))
	return result


func _layout(context: String) -> void:
	var parts: Array = []  # [grupo, retângulo]
	for line: Rect2 in _ink(_find("StepText") as Label, context):
		parts.append(["frase", line])
	for group: String in ["StepPips", "StepPrizes"]:
		if _find(group).visible:
			for child: Node in _find(group).get_children():
				if (child as Control).visible:
					parts.append([group, _local(child as Control)])
	if _find("StepCount").visible:
		var count := _find("StepCount") as Label
		var rect := _local(count)
		rect.size = Vector2(count.get_theme_font("font").get_string_size(count.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			count.get_theme_font_size("font_size")).x, rect.size.y)
		parts.append(["conta", rect])
	for node_name: String in ["StepGo", "StepClaim", "StepGive", "StepOpen", "StepHelp", "VoiceNext"]:
		var button := _find(node_name)
		if button.visible:
			check(button.size.x >= 44.0 and button.size.y >= 44.0, "%s: alvo menor que 44 %s" % [context, node_name])
			var art := button.get_node("Art") as Control
			parts.append(["botão", _local(art)])
			var caption := button.get_node("Caption") as Label
			check(caption.get_theme_font("font").get_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
				caption.get_theme_font_size("font_size")).x <= art.size.x - 4.0, "%s: texto do botão cortado" % context)
	if _find("StripPrize").visible:
		parts.append(["plaquinha", _local(_find("StripPrize"))])
	if _find("StripTag").visible:
		parts.append(["etiqueta", _local(_find("StripTag"))])
	for i in parts.size():
		var a: Rect2 = parts[i][1]
		var inside: bool = parts[i][0] in ["plaquinha", "etiqueta"]
		check(a.position.x >= 0.0 and a.end.x <= strip.size.x + 0.5, "%s: %s sai na largura %s" % [context, parts[i][0], a])
		check(inside or (a.position.y >= 0.0 and a.end.y <= strip.size.y - 3.0), "%s: %s sai do balão %s em %s" % [context, parts[i][0], a, strip.size])
		for j in range(i + 1, parts.size()):
			if parts[i][0] != parts[j][0]:
				check(not a.grow(-0.5).intersects(parts[j][1]), "%s: %s encosta em %s %s %s" % [context, parts[i][0], parts[j][0], a, parts[j][1]])
	# O brilho fica recortado no balão.
	var shine := _find("StripShine")
	check(Rect2(Vector2.ZERO, strip.size).encloses(Rect2(shine.position, shine.size)), context + ": brilho fora do balão")


func _phrases() -> Array[String]:
	var texts: Array[String] = []
	var quests: Dictionary = root.get_node("Database").get("quests")
	for id: String in quests:
		for goal: Dictionary in quests[id].goals:
			var label := str(goal.get("label", quests[id].name))
			if label not in texts:
				texts.append(label)
	texts.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	return texts.slice(0, 20)


func _layouts() -> void:
	var texts := _phrases()
	for width: float in WIDTHS:
		strip.call("set_width", width)
		for id: String in states:
			strip.call("set_content", states[id])
			await _wait()
			_layout("%d %s" % [int(width), id])
		for text: String in texts:
			for id: String in ["pedido_ir", "conta_grande", "passos", "frase_comprida", "tiro_hoje", "17_faixa_pronta"]:
				var content: Dictionary = states[id].duplicate()
				content.text = text
				strip.call("set_content", content)
				await _wait(1)
				_layout("%d %s \"%s\"" % [int(width), id, text])
				if (_find("StepText") as Label).text.contains("\n"):
					check(not _find("StepPips").visible, "duas linhas com desenhos: " + text)
	strip.call("set_width", 344.0)
	# O que cada estado mostra.
	for pair: Array in [["16_faixa_pedido", "StripPrize", true], ["17_faixa_pronta", "StripPrize", false],
			["17_faixa_pronta", "StepPrizes", true], ["17_faixa_pronta", "StripTint", false], ["17_faixa_pronta", "StripRays", true],
			["novidade", "StripTag", false], ["conta_grande", "StepCount", true], ["passos", "StepPips", true]]:
		strip.call("set_content", states[pair[0]])
		await _wait()
		check(_find(pair[1]).visible == pair[2], "%s: %s %s" % [pair[0], pair[1], "some" if pair[2] else "aparece"])


## O que a home já mandava continua igual: nada de plaquinha, raios ou prêmios, e a faixa na altura de quem tem desenhos.
func _old_content() -> void:
	var carrot: Texture2D = load("res://scripts/ui/quest_art.gd").call("item", "carrot")
	for btn: String in ["", "go", "claim", "next"]:
		strip.call("set_content", {"key": "lais", "tag": "Laís", "text": "Colher cenouras", "pips": carrot, "have": 1, "need": 3,
			"btn": btn, "btn_text": "Ir"})
		await _wait()
		check(strip.size == Vector2(344.0, 64.0), "antigo: tamanho %s" % strip.size)
		check(_find("StripTint").visible and not _find("StripPrize").visible and not _find("StripRays").visible
			and not _find("StepPrizes").visible and not _find("StripShine").visible, "antigo: peça nova à vista")
		check((_find("Pip_2") as Control).visible and not (_find("Pip_3") as Control).visible, "antigo: três desenhos")
		if btn == "go":
			var button := _find("StepGo")
			check(button.position == Vector2(263.0, 8.0) and button.size == Vector2(72.0, 48.0), "antigo: botão %s" % button.position)
	strip.call("set_content", {"key": "notice:x", "item": carrot, "text": "As cenouras cresceram!", "tone": "bad", "notice": true})
	await _wait()
	check((_find("StripBalloon") as NinePatchRect).texture.resource_path.ends_with("strip_bad.png"), "aviso de erro")
	strip.call("set_content", {"key": "guide", "text": "Oi", "disc": carrot, "btn": "next", "btn_text": "Entendi"})
	await _wait()
	check(_find("StepDisc").visible and _find("VoiceNext").visible, "disco e Entendi")


func _count() -> int:
	return strip.find_children("*", "", true, false).size()


func _nodes_and_hooks() -> void:
	var ids: Array = states.keys()
	for id: String in ids:
		strip.call("set_content", states[id])
		await _wait(1)
	var before := _count()
	for i in 100:
		strip.call("set_content", states[ids[i % ids.size()]])
		await _wait(1)
	check(_count() == before, "nós: %d -> %d" % [before, _count()])
	check(strip.scale == Vector2.ONE and strip.modulate.a == 1.0 and not strip.get("_anim").call("busy"), "Menos animação: estado final")
	strip.call("set_content", states["17_faixa_pronta"])
	await _wait()
	for hook: String in ["person_rect", "button_rect"]:
		check((strip.call(hook) as Rect2).has_area(), hook)
	check((strip.call("prize_rect", 1) as Rect2).has_area() and not (strip.call("prize_rect", 3) as Rect2).has_area(), "prize_rect")
	strip.call("set_content", states["pedido_ir"])
	await _wait()
	check((strip.call("pip_rect", 3) as Rect2).has_area() and not (strip.call("pip_rect", 4) as Rect2).has_area(), "pip_rect")
	strip.call("take_button_away")
	check(not _find("StepGo").visible, "take_button_away com Menos animação é na hora")
	strip.call("say", "Obrigada!", 12.0)
	check((_find("StepText") as Label).text == "Obrigada!" and not _find("StepPips").visible, "say troca só a frase")
	strip.call("turn_to", states["varias_prontas"])
	check((_find("StepName") as Label).text == "Laís" and (_find("StepText") as Label).text == "Obrigada!", "turn_to troca só a pessoa")
	strip.call("cheer")
	check(strip.scale == Vector2.ONE, "cheer com Menos animação não mexe")
	# Com animação: nada fica preso, nada cria nós depois da primeira festa.
	motion.set("reduced", false)
	strip.call("reset")
	var gold: Dictionary = states["17_faixa_pronta"].merged({"cheer": true})
	strip.call("set_content", gold)
	await create_timer(1.6).timeout
	before = _count()
	for i in 100:
		strip.call("set_content", states[ids[i % ids.size()]])
		await _wait(1)
	strip.call("set_content", gold)
	await create_timer(1.6).timeout
	strip.call("cheer")
	strip.call("take_button_away")
	await create_timer(0.9).timeout
	check(not _find("StepClaim").visible, "o botão tirado não volta")
	check(_count() <= before + 18, "nós depois das festas: %d -> %d" % [before, _count()])
