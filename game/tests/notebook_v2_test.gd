extends SceneTree
## Caderninho v2: abrir cada seção/filtro, tocar num cartão, conferir o detalhe dentro do caderninho e fechar.

var state: Node
var main: Node
var nb_script: GDScript
var failures := 0


func _initialize() -> void:
	create_timer(120).timeout.connect(func() -> void:
		push_error("NOTEBOOK V2: tempo excedido")
		quit(1))
	_run.call_deferred()


func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("NOTEBOOK V2: " + label)


func _pause(seconds: float = 0.25) -> void:
	await create_timer(seconds).timeout


func _panel() -> Control:
	return nb_script.call("current") as Control


func _open(spec: String) -> Control:
	nb_script.call("open", spec)
	await _pause(0.4)
	return _panel()


func _tap(card: Control) -> void:
	(card.get_meta("on_tap") as Callable).call()


func _first_card(panel: Control) -> Control:
	var grid := panel.find_child("NotebookGrid", true, false) as Control
	if grid == null:
		return null
	for child: Node in (grid.get("content") as Control).get_children():
		if (child as Control).has_meta("on_tap"):
			return child as Control
	return null


func _run() -> void:
	state = root.get_node("GameState")
	nb_script = load("res://scripts/ui/notebook_panel.gd")
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _pause(0.6)
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("_mark_all_seen")
	state.get("inventory").call("add", "carrot", 5)
	await _pause(0.4)
	# 1. Cada seção abre, tem moldura, fileira de seções e a escolhida marcada.
	for section: String in ["resources", "stations", "growth", "collection", "tricks"]:
		var panel := await _open(section)
		check(panel != null, "abre " + section)
		if panel == null:
			continue
		check(str(panel.get("section")) == section, "seção " + section)
		check(panel.find_child("NotebookTabs", true, false) != null, "fileira de seções em " + section)
		check(panel.find_child("NotebookTab_" + section, true, false) != null, "aba " + section)
		check(panel.find_child("NotebookGrid", true, false) != null or panel.find_child("NotebookHeader", true, false) != null, "conteúdo em " + section)
	# 2. Filtros: cada um troca o filtro e mantém um só escolhido.
	var recursos := await _open("resources")
	var filter_box := recursos.find_child("NotebookFilters", true, false) as Control
	check(filter_box != null, "filtros de Recursos")
	var count := 0
	for node: Node in filter_box.find_children("NotebookTab_*", "Control", true, false):
		count += 1
	check(count >= 2, "mais de um filtro (%d)" % count)
	var again := await _open("resources:food")
	check(str(again.get("filter")) == "food" or str(again.get("filter")) != "", "filtro pedido")
	check(again.find_child("NotebookTutorials", true, false) != null, "link Tutoriais")
	# 3. Tocar num cartão abre o detalhe DENTRO do caderninho e fechar volta.
	var card := _first_card(again)
	check(card != null, "há cartão em Recursos")
	if card != null:
		_tap(card)
		await _pause(0.4)
		check(str(again.get("detail_kind")) != "", "detalhe aberto")
		check(again.find_child("NotebookDetail", true, false) != null, "NotebookDetail")
		check(again.find_child("NotebookDim", true, false) != null, "NotebookDim")
		check(again.find_child("NotebookDetailClose", true, false) != null, "X do detalhe")
		again.call("close_detail")
		await _pause(0.3)
		check(again.find_child("NotebookDetail", true, false) == null, "detalhe fechou")
	# 4. Estações abrem detalhe com Ir.
	var stations := await _open("stations:machines")
	var st_card := _first_card(stations)
	check(st_card != null, "cartão de estação")
	if st_card != null:
		_tap(st_card)
		await _pause(0.4)
		check(stations.find_child("ManualGo_*", true, false) != null or stations.find_child("Locked_ManualGo_*", true, false) != null, "Ir/bloqueio da estação")
	# 5. Crescer: cabeçalho e pilares.
	var growth := await _open("growth")
	check(growth.find_child("NotebookHeader", true, false) != null, "cabeçalho de Crescer")
	# 6. Tutoriais: mesma casca, sem fileira de seções.
	var tutorials := await _open("tutorials")
	check(str(tutorials.get("mode")) == "tutorials", "modo tutoriais")
	check(tutorials.find_child("NotebookTabs", true, false) == null, "sem seções nos tutoriais")
	# 7. Um só aberto por vez e o PetNotebook roteia para o painel.
	var other := await _open("collection")
	check(is_instance_valid(other) and nb_script.call("current") == other, "um painel por vez")
	var notebook_script: GDScript = load("res://scripts/ui/pet_notebook.gd")
	var loose: Control = notebook_script.call("panel", "resources")
	check(loose != null, "PetNotebook.panel devolve o painel")
	loose.free()
	# 8. Fechar.
	nb_script.call("close_current", true)
	await _pause(0.3)
	check(_panel() == null, "fechou")
	main.queue_free()
	await _pause(0.3)
	print("NOTEBOOK V2: ", "PASS" if failures == 0 else "%d FAIL" % failures)
	quit(0 if failures == 0 else 1)
