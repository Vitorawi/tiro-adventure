extends SceneTree
## Peças da tela de Missões (balão, rostos, trilha): em três larguras nada encosta em nada, o texto cabe, os alvos têm
## 44 px, chamar de novo não cria nós e com "Menos animação" tudo cai no estado final.

const SIZES: Array[Vector2] = [Vector2(360, 780), Vector2(390, 844), Vector2(430, 932)]

var failures := 0
var stage: GDScript
var motion: GDScript
var board: Control
var balloon: Control
var faces: Control
var road: Control


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, context: String) -> void:
	if not ok:
		failures += 1
		push_error("Peças: " + context)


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
	stage = load("res://tests/helpers/mission_stage.gd")
	for size: Vector2 in SIZES:
		board = stage.call("build", size)
		root.add_child(board)
		balloon = board.get_meta("balloon")
		faces = board.get_meta("faces")
		road = board.get_meta("road")
		var layout: Dictionary = board.get_meta("layout")
		check(float(layout.hp) > 0.0 and (layout.road as Rect2).position.y == 86.0, "medidas %s" % size)
		for id: String in stage.get("NAMES"):
			stage.call("show", board, id)
			await _wait()
			_balloon("%d %s" % [int(size.x), id])
		await _phrases(int(size.x))
		board.free()
	board = stage.call("build", SIZES[0])
	root.add_child(board)
	balloon = board.get_meta("balloon")
	faces = board.get_meta("faces")
	road = board.get_meta("road")
	await _faces()
	await _road()
	await _nodes()
	print("mission_parts_test: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)


# --- balão ------------------------------------------------------------------------------------------------------

func _local(node: Control) -> Rect2:
	var rect := node.get_global_rect()
	rect.position -= balloon.global_position
	return rect


## O desenho da frase, linha por linha (não a caixa do rótulo).
func _ink(label: Label) -> Array[Rect2]:
	var font := label.get_theme_font("font")
	var px := label.get_theme_font_size("font_size")
	var lines := label.text.split("\n")
	var spacing := label.get_theme_constant("line_spacing")
	var step := font.get_height(px) + spacing
	var height := step * lines.size() - spacing
	var box := _local(label)
	check(height <= box.size.y + 6.0, "frase cortada na altura: " + label.text)
	var result: Array[Rect2] = []
	for i in lines.size():
		var width := font.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		check(width <= box.size.x + 0.5, "frase cortada na largura: " + label.text)
		# Sem a folga de cima e de baixo da fonte (as letras ocupam o miolo da linha).
		var top := box.get_center().y - height / 2.0 + i * step + 0.15 * px
		result.append(Rect2(box.get_center().x - width / 2.0, top, width, font.get_height(px) - 0.3 * px))
	return result


func _find(node_name: String) -> Control:
	return balloon.find_child(node_name, true, false) as Control


func _balloon(context: String) -> void:
	var parts: Array = []  # [grupo, retângulo]
	for line: Rect2 in _ink(_find("BalloonText") as Label):
		parts.append(["frase", line])
	for child: Node in _find("BalloonPips").get_children():
		var piece := child as Control
		if piece.visible and not str(piece.name).contains("Shadow"):
			parts.append(["desenhos", _local(piece)])
	if _find("BalloonSlots").visible:
		for i in 4:
			var slot := _find("Slot_%d" % i)
			if not slot.visible:
				continue
			check(slot.size.x >= 44.0 and slot.size.y >= 44.0, context + ": selo menor que 44")
			var rect := _local(slot)
			var pill := slot.get_node("Pill") as Control
			if pill.visible:
				rect = rect.merge(_local(pill))
			parts.append(["selos", rect])
	for node_name: String in ["BalloonGo", "BalloonPrev", "BalloonNext", "BalloonMore"]:
		var button := _find(node_name)
		if button.visible:
			check(button.size.x >= 44.0 and button.size.y >= 44.0, context + ": alvo menor que 44 " + node_name)
			# Nas setas, o que encosta é o desenho (a arte tem 1 px de folga dentro do alvo).
			var drawn := button.get_node_or_null("Art") as Control
			parts.append([node_name, _local(button if drawn == null or node_name == "BalloonGo" else drawn)])
	var plate := _find("BalloonPrize")
	if plate.visible:
		check(plate.size.y >= 44.0, context + ": plaquinha com alvo baixo")
		parts.append(["plaquinha", _local(plate).grow_individual(0.0, -3.0, 0.0, -3.0)])
	var tag := _find("BalloonName")
	if tag.visible:
		parts.append(["etiqueta", _local(tag.get_node("Back"))])
	for i in parts.size():
		var a: Rect2 = parts[i][1]
		check(a.position.x >= -1.0 and a.end.x <= 341.0 and a.end.y <= 181.0, "%s: %s sai do balão %s" % [context, parts[i][0], a])
		for j in range(i + 1, parts.size()):
			if parts[i][0] != parts[j][0]:
				check(not a.grow(-0.5).intersects(parts[j][1]), "%s: %s encosta em %s %s %s" % [context, parts[i][0], parts[j][0], a, parts[j][1]])
	if plate.visible and tag.visible:
		check(_local(plate).position.x - _local(tag.get_node("Back")).end.x >= 7.5, context + ": nome colado na plaquinha")


## As 20 frases mais compridas do jogo, nos tipos de balão que põem coisas embaixo delas; e as falas em pedaços.
func _phrases(width: int) -> void:
	var quests: Dictionary = root.get_node("Database").get("quests")
	var texts: Array[String] = []
	var talks: Array[String] = []
	var board_script: GDScript = load("res://scripts/ui/quest_board.gd")
	for id: String in quests:
		for goal: Dictionary in quests[id].goals:
			var label := str(goal.get("label", quests[id].name))
			if label not in texts:
				texts.append(label)
		for piece: String in board_script.call("talk", str(quests[id].get("dialogue", ""))):
			talks.append(piece)
	texts.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	talks.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	var base: Array = []
	for id: String in ["01_cenouras", "02_banho", "05_passos_setas", "08_tres_passos"]:  # o dourado só leva "Completou!"/"N prontas!"
		base.append(stage.call("scene", id).content)
	for i in mini(20, texts.size()):
		for content: Dictionary in base:
			var next := content.duplicate(true)
			next.text = texts[i]
			next.total = 5
			balloon.call("set_content", next)
			await _wait(1)
			_balloon("%d \"%s\"" % [width, texts[i]])
	var chat: Dictionary = stage.call("scene", "07_fala").content
	for i in mini(20, talks.size()):
		var next := chat.duplicate(true)
		next.text = talks[i]
		balloon.call("set_content", next)
		await _wait(1)
		check((_find("BalloonText") as Label).text.split("\n").size() <= 4, "conversa passa de 4 linhas: " + talks[i])
		_balloon("%d conversa \"%s\"" % [width, talks[i]])


# --- rostos e trilha ---------------------------------------------------------------------------------------------

func _faces() -> void:
	var icon: Texture2D = load("res://assets/sprites/ui/missions/carrot.png")
	var people: Array[String] = ["lais", "bloblo", "nina", "merchant", "guide", "artisan", "tiro"]
	for count in range(1, 8):
		var list: Array[Dictionary] = []
		for i in count:
			list.append({"npc": people[i], "level": 0.5, "icon": icon, "ready": i % 2 == 0, "count": 3, "clock": 60})
		faces.call("set_people", list)
		await _wait()
		check(faces.visible == (count > 1), "com %d a fileira %s" % [count, "aparece" if count > 1 else "some"])
		if count < 2:
			continue
		var before: Array[Rect2] = []
		var left := 360.0
		var right := 0.0
		for i in count:
			var card: Control = faces.call("tile", people[i])
			var rect := card.get_global_rect()
			check(rect.size.x >= 44.0, "rosto menor que 44 com %d" % count)
			var whole: Array[Rect2] = [rect]
			for badge: String in ["Tag", "Done", "Count", "Clock"]:
				var piece := card.find_child(badge, true, false) as Control
				if piece.visible:
					whole.append(piece.get_global_rect())
			for part: Rect2 in whole:
				left = minf(left, part.position.x)
				right = maxf(right, part.end.x)
				for other: Rect2 in before:
					check(not other.intersects(part), "rostos encostados com %d: %s %s" % [count, other, part])
			before = whole
		check(left >= 0.0 and right <= 360.0, "fileira de %d sai da tela (%.1f a %.1f)" % [count, left, right])


func _road() -> void:
	for need: int in [1, 5, 9, 13]:
		for have: int in [0, need / 2, need]:
			road.call("set_road", 3, have, need, have == need)
			await _wait()
			var context := "trilha %d/%d" % [have, need]
			var shown: Array[Rect2] = []
			for bone: Node in road.find_child("Lane", true, false).get_children():
				if str(bone.name).begins_with("Bone_") and (bone as Control).visible:
					var rect := (bone as Control).get_global_rect()
					var x := rect.get_center().x - road.global_position.x
					if x > 3.0 and x < 279.0:
						shown.append(rect)
			check(shown.size() == (7 if need > 9 else need), context + ": %d ossinhos à vista" % shown.size())
			for i in range(1, shown.size()):
				check(not shown[i - 1].intersects(shown[i]), context + ": ossinhos encostados")
			var gift := road.find_child("RoadBox", true, false) as Control
			check(gift.size.x >= 44.0 and gift.size.y >= 44.0, context + ": caixinha menor que 44")
			var art := gift.get_child(0) as Control
			check(shown.is_empty() or shown[-1].end.x <= art.get_global_rect().position.x, context + ": ossinho na caixinha")
			var mini_dog := road.find_child("Mini", true, false) as Control
			check(mini_dog.position.x >= 0.0 and mini_dog.get_rect().end.x <= 344.0, context + ": Tirinho fora")
	road.call("set_road", 0, 0, 0, false)
	check((road.find_child("RoadName", true, false) as Label).text == "História completa", "história completa")
	road.call("set_road", 16, 2, 8, false)
	(road.find_child("RoadBox", true, false) as Button).pressed.emit()
	check((road.find_child("RoadName", true, false) as Label).text == "Faltam 6 passos", "tocar na caixinha diz quantos faltam")


# --- nós e Menos animação ----------------------------------------------------------------------------------------

func _count() -> int:
	return board.find_children("*", "", true, false).size()


func _alternate(times: int) -> void:
	var names: Array = stage.get("NAMES")
	for i in times:
		var data: Dictionary = stage.call("scene", names[i % names.size()])
		balloon.call("set_content", data.content)
		faces.call("set_people", data.faces)
		faces.call("select", data.selected)
		road.call("set_road", data.road[0], data.road[1], data.road[2], data.road[3])


func _final(context: String) -> void:
	var holder := balloon.find_child("BalloonHolder", true, false) as Control
	check(balloon.visible and holder.scale == Vector2.ONE and holder.position == Vector2.ZERO and holder.modulate.a == 1.0,
		context + ": balão fora do estado final")
	check(not balloon.get("_anim").call("busy"), context + ": balão animando")
	check((_find("BalloonText") as Label).modulate.a == 1.0, context + ": frase apagada")


func _nodes() -> void:
	motion.set("reduced", true)
	_alternate(30)
	await _wait()
	var before := _count()
	_alternate(200)
	await _wait()
	check(_count() == before, "nós depois de 200 trocas: %d -> %d" % [before, _count()])
	_final("Menos animação")
	for mode: String in ["enter", "deal:1", "deal:-1"]:
		var content: Dictionary = stage.call("scene", "06_conta_grande").content
		content.text = "Modo " + mode
		balloon.call("set_content", content, mode)
		_final("Menos animação " + mode)
	balloon.call("phrase", "Outra frase")
	_final("Menos animação phrase")
	balloon.call("leave")
	check(not balloon.visible, "sair com Menos animação é na hora")
	# Com animação: o mesmo conteúdo não recomeça nada.
	motion.set("reduced", false)
	var data: Dictionary = stage.call("scene", "01_cenouras")
	balloon.call("set_content", data.content)
	await create_timer(1.2).timeout
	balloon.call("set_content", data.content.duplicate(true))
	check(not balloon.get("_anim").call("busy"), "mesmo conteúdo não anima")
	check(balloon.call("rect_of", "BalloonGo").size == Vector2(158.0, 56.0), "rect_of do botão")
	before = _count()
	for i in 200:
		var next: Dictionary = stage.call("scene", "01_cenouras" if i % 2 == 0 else "02_banho").content
		balloon.call("set_content", next, "" if i % 3 == 0 else "deal:1")
	await create_timer(1.2).timeout
	check(_count() == before, "nós depois de trocas animadas: %d -> %d" % [before, _count()])
	_final("depois das trocas animadas")
	check((_find("BalloonText") as Label).text == "Dar banho no Tiro", "vale o último conteúdo pedido")
