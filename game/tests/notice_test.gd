extends SceneTree
## Interface 2, etapa 03: a central de avisos (`Notice`): um aviso por vez, erro > momento > foto > info,
## erro substitui o que está na tela, nada aparece com cartão aberto, e as ligações com `Events`.

var failures: int = 0
const HUD_HEIGHT := 168.0  # `Hud.HEIGHT` (o tipo depende de autoload: não referenciar em -s)
var state: Node
var main: Control
var notice: Object
var toast: Control
var text: Label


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
	toast = main.get_node("Toast")
	text = main.find_child("ToastText", true, false)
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
	toast.hide()
	await process_frame


## 1. Sem fila que escalona: o info novo SUBSTITUI o que está na tela; atrás de um erro a fila guarda só o último info.
func _one_at_a_time() -> void:
	await _clear()
	notice.notify("info", "a")
	await process_frame
	notice.notify("info", "b")
	await process_frame
	check(toast.visible and text.text == "b" and notice.queued() == 0, "o info novo troca o da tela (veio %s, fila %d)" % [text.text, notice.queued()])
	await _clear()
	notice.notify("error", "erro na tela")
	await process_frame
	notice.notify("info", "c")
	notice.notify("info", "d")
	notice.notify("info", "e")
	check(notice.queued() == 1, "a fila guarda no máximo 1 info (fila %d)" % notice.queued())
	notice.finish_current()
	await process_frame
	check(toast.visible and text.text == "e", "depois do erro vem só o último info (veio %s)" % text.text)
	await _clear()


## 2. Erro entra na hora no lugar do aviso comum.
func _error_replaces() -> void:
	await _clear()
	notice.notify("info", "a")
	await process_frame
	notice.notify("error", "x")
	await process_frame
	check(toast.visible and text.text == "x" and notice.showing() == "error", "o erro substitui o aviso na tela (veio %s)" % text.text)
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
	check(notice.showing() == "info" and text.text == "depois", "o info vem depois do momento")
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
	check(not toast.visible, "com um cartão aberto nada aparece")
	celebration.hide()
	await create_timer(0.3).timeout
	check(toast.visible and text.text == "espera o cartão", "ao fechar o cartão a fila anda")
	await _clear()


## 5. Ligações: `toast_requested` chega como info; `notice_requested` leva o ícone do item.
func _events() -> void:
	await _clear()
	root.get_node("Events").emit_signal("toast_requested", "oi")
	await process_frame
	check(toast.visible and text.text == "oi" and notice.showing() == "info", "toast_requested chega como info")
	await _clear()
	root.get_node("Events").emit_signal("notice_requested", "error", "Falta 1 cenoura", "carrot")
	await process_frame
	var icon := main.find_child("ToastIcon", true, false) as TextureRect
	check(notice.showing() == "error" and icon.visible and icon.texture == root.get_node("Database").item_icon("carrot"), "o erro mostra o ícone da cenoura")
	await _clear()


## 6. A foto é tocável e chama a abertura.
func _photo_tap() -> void:
	await _clear()
	var opened: Array = []
	notice.notify("photo", "Nova foto!", null, func() -> void: opened.append(true))
	await process_frame
	check(notice.showing() == "photo" and toast.mouse_filter == Control.MOUSE_FILTER_STOP, "o aviso de foto pega toque")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	toast.emit_signal("gui_input", click)
	await process_frame
	check(opened.size() == 1, "tocar chama a abertura da foto")
	check(not toast.visible, "o aviso some ao tocar")
	await _clear()



## 7. Embaixo: o aviso termina acima da barra de abas, com 44+ de altura e até 300 de largura; com folha média aberta
## fica acima do topo dela; com folha alta (sem espaço) volta para junto das abas, nunca sobre o HUD.
func _above_sheet() -> void:
	await _clear()
	var tab_top: float = main.size.y + (main.get("_tab_art") as Control).offset_top
	notice.notify("info", "Aviso de teste")
	await process_frame
	check(toast.get_global_rect().end.y <= tab_top and toast.get_global_rect().position.y >= HUD_HEIGHT, "aviso fica acima da barra de abas e abaixo do HUD")
	check(toast.size.y >= 44.0 and toast.size.x <= 300.5, "aviso com 44+ de altura e até 300 de largura (%s)" % str(toast.size))
	await _clear()
	var panel := main.get_node("Sheet/Panel") as Control
	var small := Control.new()
	small.custom_minimum_size.y = 120.0
	root.get_node("Events").emit_signal("sheet_requested", "Folha", small)
	for i in 6:
		await process_frame
	await create_timer(0.4).timeout
	notice.notify("error", "Falta algo")
	await process_frame
	check(toast.visible and toast.get_global_rect().end.y <= panel.get_global_rect().position.y + 1.0, "com folha aberta o aviso fica acima do topo dela (%d × %d)" % [toast.get_global_rect().end.y, panel.get_global_rect().position.y])
	await _clear()
	root.get_node("Events").emit_signal("sheet_close_requested")
	await create_timer(0.4).timeout
	var tall := Control.new()
	tall.custom_minimum_size.y = 900.0
	tall.set_meta("sheet_size", "tall")
	root.get_node("Events").emit_signal("sheet_requested", "Folha alta", tall)
	await create_timer(0.5).timeout
	notice.notify("error", "Falta algo")
	await process_frame
	check(toast.visible and toast.get_global_rect().position.y >= HUD_HEIGHT, "com folha alta o aviso não cobre o HUD (%d)" % toast.get_global_rect().position.y)
	await _clear()
	root.get_node("Events").emit_signal("sheet_close_requested")
	await create_timer(0.4).timeout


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
	check(notice.queued() == 0 and text.text == "Outro", "igual ao da tela também é descartado (fila %d)" % notice.queued())
	notice.notify("error", "Silo sem espaço: abra lugar para Morango ×1")
	check(notice.queued() == 2 or notice.showing() == "error", "tipo diferente não é duplicata")
	await _clear()


## 9. Conquista dourada (maior, mel), info_away só fora da tela do Tiro, momento sem pílula (só o ícone voa).
func _gold_and_away() -> void:
	await _clear()
	notice.notify("gold", "Cozinheiro nível 1: Faro!")
	await process_frame
	var banner := main.find_child("GoldNotice", true, false) as Control
	check(notice.showing() == "gold" and not toast.visible, "conquista não usa a pílula de texto")
	check(banner.visible and banner.get_global_rect().position.y < 140.0, "conquista aparece na faixa dourada do alto (%s)" % str(banner.get_global_rect()))
	await _clear()
	main.call("show_screen", &"pet")
	root.get_node("Events").emit_signal("notice_requested", "info_away", "Hora da comidinha!", "")
	await process_frame
	check(notice.showing() == "" , "na tela do Tiro o aviso de fome fica quieto")
	main.call("show_screen", &"bag")
	root.get_node("Events").emit_signal("notice_requested", "info_away", "Hora da comidinha!", "")
	await process_frame
	check(notice.showing() == "info" and text.text == "Hora da comidinha!", "fora da tela do Tiro o aviso de fome aparece")
	main.call("show_screen", &"pet")
	await _clear()
	root.get_node("Events").emit_signal("moment_gained", "brave", "test")
	await process_frame
	check(notice.showing() == "", "o momento não mostra pílula de texto")
	await _clear()
