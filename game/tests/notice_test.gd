extends SceneTree
## Interface 2, etapa 03: a central de avisos (`Notice`): um aviso por vez, erro > momento > foto > info,
## erro substitui o que está na tela, nada aparece com cartão aberto, e as ligações com `Events`.

var failures: int = 0
var state: Node
var main: Control
var notice: Object


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("NOTICE: " + message)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	Motion.reduced = true
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 4:
		await process_frame
	notice = main.get("_notice")
	main.call("show_screen", &"bag")
	main.call("set_row2_blocker", "teste", true)  # a pílula de baixo só entra com a faixa do alto coberta (a faixa tem o home_strip_test)
	await _one_at_a_time()
	await _error_replaces()
	await _priority()
	await _modal_blocks()
	await _events()
	await _photo_tap()
	await _above_sheet()
	await _dedupe()
	await _gold_and_away()
	Motion.reduced = false
	print("NOTICE TEST: ", "PASS" if failures == 0 else "FAIL")
	quit(1 if failures else 0)


func _clear() -> void:
	notice.finish_current()
	while notice.queued() > 0 or notice.showing() != "":
		notice.finish_current()
	await process_frame


## 1. Sem fila que escalona: o info novo SUBSTITUI o que está na tela; atrás de um erro a fila guarda só o último info.
func _one_at_a_time() -> void:
	await _clear()
	notice.notify("info", "a")
	await process_frame
	notice.notify("info", "b")
	await process_frame
	check(notice.text_on_screen() == "b" and notice.queued() == 0, "o info novo troca o da tela (veio %s, fila %d)" % [notice.text_on_screen(), notice.queued()])
	await _clear()
	notice.notify("error", "erro na tela")
	await process_frame
	notice.notify("info", "c")
	notice.notify("info", "d")
	notice.notify("info", "e")
	check(notice.queued() == 1, "a fila guarda no máximo 1 info (fila %d)" % notice.queued())
	notice.finish_current()
	await process_frame
	check(notice.text_on_screen() == "e", "depois do erro vem só o último info (veio %s)" % notice.text_on_screen())
	await _clear()


## 2. Erro entra na hora no lugar do aviso comum.
func _error_replaces() -> void:
	await _clear()
	notice.notify("info", "a")
	await process_frame
	notice.notify("error", "x")
	await process_frame
	check(notice.text_on_screen() == "x" and notice.showing() == "error", "o erro substitui o aviso na tela (veio %s)" % notice.text_on_screen())
	await _clear()


## 3. Momento antes de info quando os dois esperam.
func _priority() -> void:
	await _clear()
	notice.notify("error", "ocupado")
	await process_frame
	notice.notify("info", "depois")
	notice.notify("moment", "Momento de Coragem!", (load("res://scripts/ui/ui_kit.gd") as GDScript).call("ui_icon", "coin"))
	notice.finish_current()
	# Com Menos animação o momento dura zero: confere na hora, antes do próximo quadro.
	check(notice.showing() == "moment" and main.find_child("MomentText", true, false).text == "Momento de Coragem!", "o momento passa na frente do info que esperava")
	notice.finish_current()
	check(notice.showing() == "info" and notice.text_on_screen() == "depois", "o info vem depois do momento")
	check(not (main.find_child("MomentNotice", true, false) as Control).visible, "momento e aviso nunca juntos")
	await _clear()


## 4. Com cartão aberto nada aparece; ao fechar a fila anda.
func _modal_blocks() -> void:
	await _clear()
	var celebration: CanvasLayer = main.get("_celebration")
	celebration.show()
	notice.notify("info", "espera o cartão")
	await process_frame
	await process_frame
	check(notice.text_on_screen() == "", "com um cartão aberto nada aparece")
	celebration.hide()
	await create_timer(0.3).timeout
	check(notice.text_on_screen() == "espera o cartão", "ao fechar o cartão a fila anda")
	await _clear()


## 5. Ligações: `toast_requested` chega como info; `notice_requested` leva o ícone do item.
func _events() -> void:
	await _clear()
	root.get_node("Events").emit_signal("toast_requested", "oi")
	await process_frame
	check(notice.text_on_screen() == "oi" and notice.showing() == "info", "toast_requested chega como info")
	await _clear()
	root.get_node("Events").emit_signal("notice_requested", "error", "Falta 1 cenoura", "carrot")
	await process_frame
	var strip := notice.node_on_screen() as Control
	var icons := strip.find_children("*", "TextureRect", true, false).filter(func(one: TextureRect) -> bool: return one.is_visible_in_tree() and one.texture == root.get_node("Database").item_icon("carrot"))
	check(notice.showing() == "error" and icons.size() >= 1, "o erro mostra o ícone da cenoura")
	await _clear()


## 6. A foto é tocável e chama a abertura.
func _photo_tap() -> void:
	await _clear()
	var opened: Array = []
	notice.notify("photo", "Nova foto!", null, func() -> void: opened.append(true))
	await process_frame
	check(notice.showing() == "photo", "o aviso de foto pega toque")
	(notice.node_on_screen() as Button).pressed.emit()
	await process_frame
	check(opened.size() == 1, "tocar chama a abertura da foto")
	check(notice.text_on_screen() == "", "o aviso some ao tocar")
	await _clear()



## 7. Sempre no alto, no mesmo lugar: sem nada aberto, com folha média e com folha alta.
func _above_sheet() -> void:
	await _clear()
	for tall: float in [0.0, 120.0, 900.0]:
		if tall > 0.0:
			var content := Control.new()
			content.custom_minimum_size.y = tall
			root.get_node("Events").emit_signal("sheet_requested", "Folha", content)
			await create_timer(0.5).timeout
		notice.notify("error", "Falta algo")
		await create_timer(0.5).timeout
		var strip := notice.node_on_screen() as Control
		check(strip != null and strip.is_visible_in_tree() and notice.text_on_screen() == "Falta algo", "o aviso aparece (folha de %d)" % tall)
		if strip != null:
			var rect := strip.get_global_rect()
			check(rect.position.y >= 0.0 and rect.end.y < 160.0, "o aviso fica no alto (folha de %d, %s)" % [tall, rect])
		await _clear()
		root.get_node("Events").emit_signal("sheet_close_requested")
		await create_timer(0.3).timeout


## 8. Sem repetir: o mesmo aviso na tela ou na fila não entra de novo.
func _dedupe() -> void:
	await _clear()
	for i in 5:
		notice.notify("info", "Silo sem espaço: abra lugar para Morango ×1")
	await process_frame
	check(notice.showing() == "info" and notice.queued() == 0, "cinco avisos iguais viram um só (fila %d)" % notice.queued())
	notice.notify("info", "Outro")
	notice.notify("info", "Outro")
	await process_frame
	check(notice.queued() == 0 and notice.text_on_screen() == "Outro", "igual ao da tela também é descartado (fila %d)" % notice.queued())
	notice.notify("error", "Silo sem espaço: abra lugar para Morango ×1")
	check(notice.queued() == 2 or notice.showing() == "error", "tipo diferente não é duplicata")
	await _clear()


## 9. Conquista dourada (maior, mel), info_away só fora da tela do Tiro, momento sem pílula (só o ícone voa).
func _gold_and_away() -> void:
	await _clear()
	notice.notify("gold", "Cozinheiro nível 1: Faro!")
	await process_frame
	var banner := main.find_child("TopNotice", true, false) as Control
	check(notice.showing() == "gold", "a conquista está na tela")
	check(banner.visible and banner.get_global_rect().position.y < 140.0, "conquista aparece na faixa dourada do alto (%s)" % str(banner.get_global_rect()))
	await _clear()
	main.call("show_screen", &"pet")
	root.get_node("Events").emit_signal("notice_requested", "info_away", "Hora da comidinha!", "")
	await process_frame
	check(notice.showing() == "" , "na tela do Tiro o aviso de fome fica quieto")
	main.call("show_screen", &"bag")
	root.get_node("Events").emit_signal("notice_requested", "info_away", "Hora da comidinha!", "")
	await process_frame
	check(notice.showing() == "info" and notice.text_on_screen() == "Hora da comidinha!", "fora da tela do Tiro o aviso de fome aparece")
	main.call("show_screen", &"pet")
	await _clear()
	root.get_node("Events").emit_signal("moment_gained", "brave", "test")
	await process_frame
	check(notice.showing() == "", "o momento não mostra pílula de texto")
	await _clear()
