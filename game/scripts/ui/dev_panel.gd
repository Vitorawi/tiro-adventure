class_name DevPanel
extends RefCounted
## Painel "Ferramentas DEV" (só na versão dev; aberto pelo selo DEV da barra superior).
## Cada botão chama um GameState.dev_*() ou o SaveManager. Ver docs/DEPLOY.md ("Versão dev").

const PAGES := {"resources": "Recursos", "progress": "Progresso", "growth": "Crescimento", "time": "Tempo", "pace": "Ritmo", "week": "Semana", "fishing": "Pesca", "park": "Praça", "stars": "Estrelas", "perf": "Desempenho", "save": "Save"}

static var _page: String = "resources"
## Toque duplo para recomeçar do zero: guarda até quando o segundo toque vale.
static var _reset_armed_until: float = 0.0
static var _teething_armed_until: float = 0.0


static func panel() -> Control:
	return SheetBuilder.LiveBox.new(func(box: VBoxContainer) -> void:
		_tabs(box)
		match _page:
			"growth":
				_growth(box)
			"progress":
				_progress(box)
			"time":
				_time(box)
			"pace":
				_pace(box)
			"week":
				_week(box)
			"fishing":
				_fishing(box)
			"park":
				_park(box)
			"stars":
				_stars(box)
			"perf":
				_perf(box)
			"save":
				_save(box)
			_:
				_resources(box)
	)


## Aba "Semana": testar qualquer dia/hora da primeira semana sem esperar (plano primeira_semana, E00).
static func _week(box: VBoxContainer) -> void:
	_section(box, "Relógio da semana", "Dia %d · %02d:%02d (deslocamento %+d h). Só muda o relógio da semana; plantações e filas seguem o tempo real." % [GameState.week_day(), GameState.week_hour(), GameState.week_minute(), int(GameState.week.clock_offset / 3600.0)])
	_section(box, "Ir para o dia")
	var days := _grid(box, 4)
	for day: int in range(1, 8):
		_tool(days, "Dia %d" % day, GameState.dev_week_goto.bind(day))
	_tool(days, "Dia 9", GameState.dev_week_goto.bind(9))
	_section(box, "Mudar a hora", "De dia 6h–16h, de noite 16h–6h.")
	var hours := _grid(box, 4)
	for hour: int in [8, 12, 15, 16, 20, 23]:
		_tool(hours, "%02dh" % hour, GameState.dev_week_hour.bind(hour))
	_tool(hours, "−1 h", GameState.dev_week_shift_hours.bind(-1))
	_tool(hours, "+1 h", GameState.dev_week_shift_hours.bind(1))
	_tool(_grid(box, 1), "Voltar ao relógio real", GameState.dev_week_reset_clock)
	_section(box, "Refeições (E01)")
	var meals := _grid(box)
	_tool(meals, "Completar comidinha do dia", GameState.dev_week_meal.bind("sun"))
	_tool(meals, "Completar comidinha da noite", GameState.dev_week_meal.bind("moon"))
	_tool(meals, "Conferir janelas agora", GameState.update_week)
	_section(box, "Pratos (E02)", "Cada ingrediente na Mochila, para montar pratos na aba Inventar do fogão. Os tipos abrem pela História (capítulo), não pelo dia.")
	var dishes := _grid(box)
	_tool(dishes, "13 ingredientes ×5", GameState.dev_give_ingredients.bind(5))
	_tool(dishes, "13 ingredientes ×1", GameState.dev_give_ingredients.bind(1))
	_section(box, "Kits da banca (E06)")
	var kits := _grid(box, 3)
	for kit: String in ["galinheiro", "caminha", "mordedor"]:
		_tool(kits, kit.capitalize(), GameState.dev_week_kit.bind(kit))
	_section(box, "História")
	_tool(box, "Pular o passo atual da história", GameState.dev_complete_main_step)


## Aba "Desempenho": grava um relatório de travadas para mandar ao desenvolvedor (ver docs/DEPLOY.md).
static func _perf(box: VBoxContainer) -> void:
	var live: Dictionary = PerfRecorder.live()
	var recording: bool = PerfRecorder.is_recording()
	_section(box, "Gravar desempenho", "Toque em Gravar, jogue normalmente (principalmente onde trava) e toque em Parar. Durante a gravação, toque na pílula vermelha de cima quando travar. Depois mande o arquivo.")
	var row := _grid(box)
	_tool(row, "Gravar", PerfRecorder.start_recording, "Gravando...")
	(row.get_child(0) as Button).name = "PerfStart"
	(row.get_child(0) as Button).disabled = recording
	var stop := UiKit.button("Parar", func() -> void:
		var path: String = PerfRecorder.stop_recording()
		Events.toast_requested.emit("Arquivo salvo." if path != "" else "Não deu para salvar.")
		(box as SheetBuilder.LiveBox).refresh())
	stop.name = "PerfStop"
	stop.custom_minimum_size = Vector2(0, 44)
	stop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stop.disabled = not recording
	row.add_child(stop)
	_section(box, "Agora", "%s · %.0f FPS · quadro %.1f ms · %d nós · %d desenhos · texturas %.1f MB · último save %.1f ms" % [
		("● gravando %d s" % int(PerfRecorder.elapsed())) if recording else "parado",
		live.fps, live.frame_ms, live.nodes, live.draw_calls, live.texture_mb, live.save_ms])
	_section(box, "Gravações salvas", "Ficam as 5 mais novas.")
	var files: Array = PerfRecorder.list_files()
	if files.is_empty():
		box.add_child(UiKit.label("Nenhuma ainda.", &"SmallLabel"))
	for file: Dictionary in files:
		var line := _grid(box, 3)
		var name_label := UiKit.label("%s (%d KB)" % [str(file.name).trim_prefix("perf_").trim_suffix(".json"), int(file.size / 1024)], &"SmallLabel")
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_label)
		var path: String = file.path
		var send := UiKit.button("Enviar", func() -> void:
			Events.toast_requested.emit(PerfRecorder.share_file(path)))
		send.name = "PerfSend"
		send.custom_minimum_size = Vector2(80, 44)
		line.add_child(send)
		var erase := UiKit.button("Apagar", func() -> void:
			PerfRecorder.delete_file(path)
			(box as SheetBuilder.LiveBox).refresh())
		erase.name = "PerfDelete"
		erase.custom_minimum_size = Vector2(80, 44)
		line.add_child(erase)


static func _fishing(box: VBoxContainer) -> void:
	_fish_trial(box)
	var rod := GameState.current_rod()
	_section(box, "Pesca", "Vara: %s · nível %d · XP %d" % [rod if rod != "" else "nenhuma", GameState.fishing_level(), GameState.fishing.xp])
	var rods := _grid(box)
	for rod_id: String in Database.fishing.get("rods", {}):
		_tool(rods, "Dar " + str(Database.fishing.rods[rod_id].name), GameState.dev_give_rod.bind(rod_id))
	var tools := _grid(box)
	_tool(tools, "+10 de cada isca", GameState.dev_give_baits)
	_tool(tools, "+50 XP de pesca", GameState.dev_fish_xp.bind(50))
	_tool(tools, "Zerar pesca", GameState.dev_reset_fishing)
	_tool(tools, "Conhecer todos os peixes", GameState.dev_know_all_fish)

	_section(box, "Abrir a lagoa", "Escolha nível, vara, isca, ajuda e lenda e toque em Abrir.")
	var levels := _grid(box, 5)
	for level: int in range(1, (Database.fishing.levels as Array).size() + 1):
		_lake_choice(levels, box, "level", level, "Nv %d" % level)
	var kits := _grid(box)
	for rod_id: String in Database.fishing.rods:
		_lake_choice(kits, box, "rod", rod_id, str(Database.fishing.rods[rod_id].name))
	for bait_id: String in Database.fishing.baits:
		_lake_choice(kits, box, "bait", bait_id, Database.item_name(bait_id))
	var pieces := _grid(box)
	_lake_choice(pieces, box, "piece", "", "Sem ajuda")
	for piece_id: String in Database.fishing.pieces:
		_lake_choice(pieces, box, "piece", piece_id, str(Database.fishing.pieces[piece_id].name))
	var legends := _grid(box)
	_lake_choice(legends, box, "legend", "", "Sem lenda")
	for legend_id: String in Database.fishing.legends:
		_lake_choice(legends, box, "legend", legend_id, str(Database.fishing.legends[legend_id].name))
	_tool(_grid(box, 1), "Abrir a lagoa", _open_lake, "")


## "Testar um peixe": toca no peixe e ele já vem, sem vara, isca, hora nem nível. Não gasta nada e não conta no
## almanaque; o X da lagoa volta para esta lista. Nós: `TrialHooked`, `TrialBait`, `TrialDiff_<0..2>`, `Try_<peixe>`.
static var _trial_hooked := true
static var _trial_diff := 1.0


static func _fish_trial(box: VBoxContainer) -> void:
	_section(box, "Testar um peixe", "Toque no peixe e ele já vem. Não gasta isca nem conta no almanaque.")
	var modes := _grid(box)
	for hooked: bool in [true, false]:
		var mode := UiKit.button(("> " if _trial_hooked == hooked else "") + ("Direto na briga" if hooked else "Desde a isca"), func() -> void:
			_trial_hooked = hooked
			(box as SheetBuilder.LiveBox).refresh())
		mode.name = "TrialHooked" if hooked else "TrialBait"
		mode.custom_minimum_size = Vector2(0, 44)
		mode.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		modes.add_child(mode)
	var levels := _grid(box, 3)
	for i in 3:
		var level := UiKit.button(("> " if is_equal_approx(_trial_diff, i) else "") + ["Calmo", "Normal", "Bravo"][i], func() -> void:
			_trial_diff = i
			(box as SheetBuilder.LiveBox).refresh())
		level.name = "TrialDiff_%d" % i
		level.custom_minimum_size = Vector2(0, 44)
		level.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		levels.add_child(level)
	_trial_grid(box, Database.fishing.fish.keys() + Database.fishing.legends.keys())


static func _trial_grid(box: VBoxContainer, ids: Array) -> void:
	var grid := _grid(box)
	for id: String in ids:
		var legend: Dictionary = Database.fishing.legends.get(id, {})
		var button := UiKit.button(Database.item_name(id) if legend.is_empty() else str(legend.name), _try_fish.bind(id))
		button.name = "Try_" + id
		button.icon = Database.item_icon(id if legend.is_empty() else str(legend.species))
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 30)
		button.add_theme_font_size_override("font_size", 14)
		button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		button.custom_minimum_size = Vector2(0, 52)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		grid.add_child(button)


static func _try_fish(id: String) -> void:
	var main := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Main")
	LakeGame.open(main, {"trial": id, "trial_hooked": _trial_hooked, "trial_diff": _trial_diff,
		"on_close": func() -> void: Events.sheet_requested.emit("Ferramentas DEV", panel())})


## Escolhas da aba Pesca para abrir a lagoa (só nesta sessão).
static var _lake_pick := {"level": 10, "rod": "angler_rod", "bait": "bait_worm", "piece": "", "legend": ""}


static func _lake_choice(grid: Container, box: VBoxContainer, key: String, value: Variant, text: String) -> void:
	var button := UiKit.button(("> " if _lake_pick[key] == value else "") + text, func() -> void:
		_lake_pick[key] = value
		(box as SheetBuilder.LiveBox).refresh())
	button.name = "Lake_%s_%s" % [key, str(value)]
	button.custom_minimum_size = Vector2(0, 44)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	grid.add_child(button)


static func _open_lake() -> String:
	var rod := str(_lake_pick.rod)
	var bait := str(_lake_pick.bait)
	if not GameState.bait_allowed(rod, bait):
		bait = str(Database.fishing.rods[rod].baits[0])
	GameState.dev_lake_ready(int(_lake_pick.level), rod, bait, str(_lake_pick.piece), str(_lake_pick.legend))
	Events.sheet_close_requested.emit()
	LakeGame.open((Engine.get_main_loop() as SceneTree).root.get_node_or_null("Main") as Node)
	return "Lagoa aberta"


## Dá os ingredientes e abre o Cozinhar junto de verdade (o prato vai para a fila do fogão).
static func _cook_together(items: Array) -> String:
	var chosen := {}
	for item: String in items:
		GameState.inventory.add(item, 2)
		chosen[item] = 1
	var view := GameState.dish_preview("papinha", items)
	var err := GameState.cook_invented_error(chosen, "papinha")
	if err != "":
		return err
	Events.sheet_close_requested.emit()
	CookTogether.open((Engine.get_main_loop() as SceneTree).current_scene, {"name": str(view.name), "output": str(view.output), "items": items,
		"check": func() -> String: return GameState.cook_invented_error(chosen, "papinha"),
		"cook": func(stars: int, together: bool) -> String: return GameState.cook_invented(chosen, "papinha", stars, together),
		"mastery_key": str(view.get("mastery_key", ""))})
	return "Aberto"


## Aba "Estrelas": pula uma fase, um peixe ou uma caixa já ganhando as estrelas. É o único lugar: nada de DEV aparece nas telas do jogo.
static func _stars(box: VBoxContainer) -> void:
	_section(box, "Brincadeiras", "Fase alcançada: %d · %d estrelas. Pula a próxima fase do caminho." % [GameState.yard_stage_reached(), GameState.yard_stars_total()])
	var play := _grid(box, 3)
	for stars in range(1, 4):
		_tool(play, "%d ★" % stars, func() -> String: return str(GameState.dev_skip_stage(stars).get("error", "")))
	_tool(_grid(box, 1), "Abrir o portão", func() -> String: return str(GameState.open_yard_gate(GameState.yard_gates_open()).get("error", "")))
	_section(box, "Pesca", "%d estrelas. Pega o próximo peixe." % GameState.lake_star_total())
	var lake := _grid(box, 3)
	for stars in range(1, 4):
		_tool(lake, "%d ★" % stars, func() -> String: return str(GameState.dev_skip_fish(stars).get("error", "")))
	var more := _grid(box)
	_tool(more, "Pegar um raro", func() -> String: return str(GameState.dev_skip_fish(2, "", true).get("error", "")))
	_tool(more, "Abrir o próximo canto", func() -> String:
		return "Faltam estrelas" if GameState.open_lake_place(GameState.lake_place_ready()).is_empty() else "")
	_section(box, "Caixa do Feirante", "Nível %d · %d estrelas. Manda a caixa da vez." % [GameState.box_level(), GameState.box_stars()])
	var boxes := _grid(box, 3)
	for stars: int in [1, 3, 6]:
		_tool(boxes, "%d ★" % stars, func() -> String:
			var error := GameState.dev_fill_box(stars)
			return error if error != "" else str(GameState.box_send().get("error", "")))


## Aba "Praça": coragem (plano Praça e mata, etapa 00).
static func _park(box: VBoxContainer) -> void:
	var info := GameState.courage_info()
	_section(box, "Coragem", "%d pontos · degrau %d (%s)" % [int(info.points), int(info.level), str(info.name)])
	var tools := _grid(box)
	_tool(tools, "+5 coragem", GameState.dev_add_courage.bind(5))
	_tool(tools, "+20 coragem", GameState.dev_add_courage.bind(20))
	_tool(tools, "Zerar coragem", GameState.dev_reset_courage)
	_section(box, "Protótipo", "ZERA este save e começa no capítulo 12 (Dentinhos, coleira na Mochila)")
	var proto := _grid(box, 1)
	var armed := Time.get_ticks_msec() / 1000.0 < _reset_armed_until
	_tool(proto, "Toque de novo para ZERAR e começar no cap. 12" if armed else "Protótipo: começar no cap. 12", func() -> String:
		if Time.get_ticks_msec() / 1000.0 < _reset_armed_until:
			_reset_armed_until = 0.0
			GameState.dev_start_praca()
			SaveManager.save_game()
			(Engine.get_main_loop() as SceneTree).reload_current_scene.call_deferred()
			return "Capítulo 12 pronto"
		_reset_armed_until = Time.get_ticks_msec() / 1000.0 + 4.0
		(box as SheetBuilder.LiveBox).refresh()
		return "Toque de novo em 4 s para confirmar")
	var armed_t := Time.get_ticks_msec() / 1000.0 < _teething_armed_until
	_tool(proto, "Toque de novo para ZERAR e parar antes do Dentinhos" if armed_t else "Protótipo: pronto para Dentinhos", func() -> String:
		if Time.get_ticks_msec() / 1000.0 < _teething_armed_until:
			_teething_armed_until = 0.0
			GameState.dev_start_teething()
			SaveManager.save_game()
			(Engine.get_main_loop() as SceneTree).reload_current_scene.call_deferred()
			return "Pronto para crescer"
		_teething_armed_until = Time.get_ticks_msec() / 1000.0 + 4.0
		(box as SheetBuilder.LiveBox).refresh()
		return "Toque de novo em 4 s para confirmar")
	_section(box, "Cozinhar junto", "Abre o minigame com o prato escolhido (precisa do fogão)")
	var kitchen := _grid(box)
	for dish: Array in [["Cenoura e batata", ["carrot", "potato"]], ["Ovo e milho", ["egg", "corn"]],
			["Abóbora e banana", ["pumpkin", "banana"]], ["Aveia e abobrinha", ["oat", "zucchini"]]]:
		_tool(kitchen, str(dish[0]), _cook_together.bind(dish[1]))
	_section(box, "Bolinha do quintal", "Abre a partida no nível escolhido")
	var ball := _grid(box, 5)
	for level in range(1, 11):
		_tool(ball, str(level), func() -> String:
			GameState.dev_ball_ready(level)
			Events.sheet_close_requested.emit()
			YardPlay.start("ball")
			return "Aberto")
	var balls := _grid(box)
	_tool(balls, "Ganhar todas as bolinhas", func() -> String:
		GameState.dev_ball_all_skins()
		return "Coleção completa")
	_tool(balls, "Novo desafio do dia", func() -> String:
		GameState.dev_ball_new_challenge()
		return str(GameState.ball_challenge().text))
	_section(box, "Chuva de petiscos", "Abre a partida no nível escolhido")
	var rain := _grid(box, 5)
	for level in range(1, 11):
		_tool(rain, str(level), func() -> String:
			GameState.dev_rain_ready(level)
			Events.sheet_close_requested.emit()
			YardPlay.start("catch")
			return "Aberto")
	var rain_extra := _grid(box)
	_tool(rain_extra, "Ganhar todos os cestinhos", func() -> String:
		GameState.dev_rain_all_skins()
		return "Coleção completa")
	_tool(rain_extra, "Novo desafio da Chuva", func() -> String:
		GameState.dev_rain_new_challenge()
		return str(GameState.rain_challenge().text))
	_section(box, "Corrida do quintal", "Abre a partida no nível escolhido")
	var race := _grid(box, 5)
	for level in range(1, 11):
		_tool(race, str(level), func() -> String:
			GameState.dev_run_ready(level)
			Events.sheet_close_requested.emit()
			YardPlay.start("run")
			return "Aberto")
	_section(box, "Show de truques", "Abre o show no nível escolhido")
	var show := _grid(box, 5)
	for level in range(1, 11):
		_tool(show, str(level), func() -> String:
			GameState.dev_show_ready(level)
			Events.sheet_close_requested.emit()
			TrickUi.start_show()
			return "Aberto")
	var show_extra := _grid(box)
	_tool(show_extra, "Ganhar todas as fantasias", func() -> String:
		GameState.dev_show_all_hats()
		return "Coleção completa")
	_tool(show_extra, "Novo desafio do Show", func() -> String:
		GameState.dev_show_new_challenge()
		return str(GameState.show_challenge().text))
	_section(box, "Aula do Tiro", "Abre a aula de qualquer truque")
	var lessons := _grid(box)
	for trick: String in Database.progression.tricks:
		if GameState.trick_is_lesson(trick):
			_tool(lessons, str(Database.progression.tricks[trick].name), func() -> String:
				GameState.dev_lesson_ready(trick)
				Events.sheet_close_requested.emit()
				TrickUi.start_lesson(trick)
				return "Aberto")
	_section(box, "Passear junto", "Roda a rodada inteira com um relatório montado do plano")
	var leash := _grid(box)
	_tool(leash, "Passeio junto perfeito (Volta na praça)", func() -> String: return str(GameState.dev_leash_walk("park_loop", true).get("error", "")))
	_tool(leash, "Passeio junto ruim (Volta na praça)", func() -> String: return str(GameState.dev_leash_walk("park_loop", false).get("error", "")))
	_section(box, "Abrir o minijogo", "Cumpre os requisitos do caminho e abre o Passear junto")
	var open := _grid(box)
	for route: String in Database.walks.get("walks", {}):
		if (Database.walks.walks[route].get("leash", {}) as Dictionary).is_empty():
			continue
		_tool(open, "Abrir Passear junto: " + str(Database.walks.walks[route].get("name", route)), func() -> String:
			GameState.dev_leash_ready(route)
			Events.sheet_close_requested.emit()
			LeashWalk.start(route)
			return "Aberto")


static func _tabs(box: VBoxContainer) -> void:
	# Duas colunas preservam os alvos e a largura da folha em celulares de 360 px.
	var row := _grid(box, 2)
	for id: String in PAGES:
		var tab := UiKit.button(PAGES[id], func() -> void:
			_page = id
			(box as SheetBuilder.LiveBox).refresh())
		tab.custom_minimum_size = Vector2(0, 40)
		tab.name = "DevTab_" + id
		tab.disabled = id == _page
		row.add_child(tab)


static func _grid(box: VBoxContainer, columns: int = 2) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	box.add_child(grid)
	return grid


## Botão compacto que executa a ação e mostra um aviso.
static func _tool(grid: Container, text: String, action: Callable, done: String = "Feito!") -> void:
	var button := UiKit.button(text, func() -> void:
		var result: Variant = action.call()
		Events.toast_requested.emit(result if result is String and result != "" else done))
	button.custom_minimum_size = Vector2(0, 44)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # textos longos não alargam o painel
	grid.add_child(button)


static func _section(box: VBoxContainer, title: String, hint: String = "") -> void:
	box.add_child(UiKit.label(title, &"SmallLabel"))
	if hint != "":
		box.add_child(UiKit.label(hint, &"SmallLabel"))


static func _resources(box: VBoxContainer) -> void:
	_section(box, "Moedas", "Você tem %d." % GameState.coins)
	var coins := _grid(box, 3)
	for amount: int in [100, 1000, 10000]:
		_tool(coins, "+%d" % amount, GameState.dev_add_coins.bind(amount))

	_section(box, "Mochila", "Soma em todos os itens do tipo.")
	var items := _grid(box)
	_tool(items, "+10 de tudo", GameState.dev_add_items.bind(10, ""))
	_tool(items, "+10 materiais", GameState.dev_add_items.bind(10, "material"))
	_tool(items, "+10 colheitas", GameState.dev_add_items.bind(10, "crop"))
	_tool(items, "+10 comidas", GameState.dev_add_items.bind(10, "food"))
	_tool(items, "Presente para guardar", GameState.dev_add_pending_gift)

	_section(box, "Tiro")
	var dog := _grid(box)
	_tool(dog, "Necessidades 100%", GameState.dev_fill_needs)
	_tool(dog, "Achados agora", GameState.dev_spawn_finds)
	_tool(dog, "Voltar do passeio", GameState.dev_walk_return)
	_tool(dog, "Todas as roupas", GameState.dev_grant_cosmetics)
	_tool(dog, "Desejo novo já", GameState.dev_refresh_wishes)
	_tool(dog, "Abrir mochila", func() -> void:
		Events.sheet_requested.emit("Mochila", SheetBuilder.inventory_view()), "")


static func _progress(box: VBoxContainer) -> void:
	var chapter := GameState.current_chapter()
	_section(box, "Capítulo atual", chapter.get("name", ""))
	_tool(box, "Concluir passo atual da história", GameState.dev_complete_main_step)
	_tool(box, "Rever introdução (Laís chega com o Tiro)", func() -> void:
		Events.sheet_close_requested.emit()
		var shell := (Engine.get_main_loop() as SceneTree).current_scene
		GameState.week.tutorial.erase("arrival_step")
		Events.screen_requested.emit(&"pet")
		shell.call("start_arrival"), "")

	_section(box, "Pular para o capítulo", "Libera de graça as melhorias e missões anteriores.")
	var chapters: Array = Database.progression.chapters
	var jumps := _grid(box)
	for i in chapters.size():
		_tool(jumps, "%d. %s" % [i + 1, chapters[i].name], GameState.dev_jump_to_chapter.bind(i))
	_tool(jumps, "%d. %s" % [chapters.size() + 1, Database.progression.final_chapter.name], GameState.dev_jump_to_chapter.bind(chapters.size()))
	var all := _grid(box, 1)
	_tool(all, "Liberar TUDO (melhorias, terrenos, missões e coleção)", GameState.dev_unlock_everything)

	_section(box, "Melhorias", "Libera uma melhoria e o que ela exige, sem custo.")
	var upgrades := _grid(box)
	for id: String in Database.progression.upgrades:
		if not GameState.has_upgrade(id):
			_tool(upgrades, Database.progression.upgrades[id].name, GameState.dev_grant_upgrade.bind(id))

	_section(box, "Missões", "Conclui (com recompensa) a missão e as anteriores.")
	var quests := _grid(box, 1)
	for id: String in Database.quests:
		if not GameState.progress.claimed_quests.has(id):
			var quest: Dictionary = Database.quests[id]
			var where := "%d." % int(quest.chapter) if quest.has("chapter") else str(Database.npcs.get(quest.npc, {}).get("name", "")) + " ·"
			_tool(quests, "%s %s" % [where, quest.name], GameState.dev_complete_quest.bind(id))
	_section(box, "Diárias e semanais", "Zera o progresso e as recompensas do dia e da semana.")
	_tool(_grid(box, 1), "Recomeçar diárias e semanais", GameState.dev_restart_routines)


static func _growth(box: VBoxContainer) -> void:
	var info := GameState.growth_info()
	_section(box, "Crescimento", "Fase: " + GameState.growth.phase)
	var phases := _grid(box, 3)
	for phase: Dictionary in Database.growth.phases:
		_tool(phases, str(phase.name), GameState.dev_set_phase.bind(str(phase.id)))
	_tool(box, "Próximo período", GameState.dev_next_period)
	for need: String in Database.needs:
		_tool(box, str(Database.needs[need].name) + " → 40", GameState.dev_set_need.bind(need, 40.0))
	var pillars := _grid(box)
	for id: String in ["brave", "smart", "coat"]:
		var data: Dictionary = info.pillars[id]
		_tool(pillars, "%s %d/%d" % [Database.growth.pillars[id].name, data.have, data.need], GameState.dev_add_moment.bind(id))
	for req: Dictionary in info.requirements:
		box.add_child(UiKit.label("%s %d/%d %s" % [req.id, req.have, req.need, "✓" if req.done else ""], &"SmallLabel"))
	_tool(box, "Completar requisitos", GameState.dev_complete_growth_reqs)
	_tool(box, "Crescer", GameState.grow)
	_section(box, "Álbum", "Fotos: %d" % GameState.photo_count())
	_tool(box, "Tirar a próxima foto", func() -> void:
		for entry: Dictionary in Database.album.photos:
			if str(entry.section) in Database.album.active_sections and not GameState.album.has_photo(str(entry.id)):
				GameState.dev_take_photo(str(entry.id))
				return)
	_tool(box, "Carta fechada", func() -> void:
		for entry: Dictionary in Database.album.photos:
			if str(entry.section) in Database.album.active_sections:
				GameState.dev_seal_photo(str(entry.id))
				return)
	_tool(box, "Zerar álbum", GameState.dev_reset_album)


static func _time(box: VBoxContainer) -> void:
	_section(box, "Terminar agora", "Plantações, estações, rota e recargas ficam prontas.")
	var finish := _grid(box, 1)
	_tool(finish, "Terminar todos os timers", GameState.dev_finish_timers)

	_section(box, "Avançar o tempo", "Como se o jogo ficasse fechado: necessidades caem, plantas crescem, filas andam.")
	var shift := _grid(box, 4)
	for seconds: int in [600, 3600, 4 * 3600, 12 * 3600]:
		_tool(shift, "+" + TimeText.short(seconds).replace(" 00", ""), GameState.dev_advance_time.bind(float(seconds)))


static func _pace(box: VBoxContainer) -> void:
	_section(box, "Ritmo", "Minutos desde o início do jogo até a primeira vez de cada coisa.")
	var lines := GameState.progress.pace_lines()
	if lines.is_empty():
		box.add_child(UiKit.label("Nada registrado ainda.", &"SmallLabel"))
		return
	box.add_child(UiKit.label("\n".join(lines), &"SmallLabel"))
	_tool(_grid(box, 1), "Copiar", func() -> String:
		DisplayServer.clipboard_set("\n".join(lines))
		return "Copiado")


static func _save(box: VBoxContainer) -> void:
	_section(box, "Versão dev", "Canal: %s · versão %s\nSave separado: %s" % [BuildInfo.channel(), Database.version.get("version", "?"), BuildInfo.save_path()])
	box.add_child(UiKit.label("O progresso da versão publicada nunca é alterado por aqui.", &"SmallLabel"))
	var tools := _grid(box, 1)
	_tool(tools, "Copiar o save da versão publicada", SaveManager.load_production_copy, "Save publicado copiado para a versão dev")
	_tool(tools, "Salvar agora", SaveManager.save_game, "Salvo")
	var armed := Time.get_ticks_msec() / 1000.0 < _reset_armed_until
	_tool(tools, "Toque de novo para APAGAR o save dev" if armed else "Recomeçar do zero (save dev)", func() -> String:
		if Time.get_ticks_msec() / 1000.0 < _reset_armed_until:
			_reset_armed_until = 0.0
			SaveManager.delete_save()
			return "Save dev apagado: jogo novo"
		_reset_armed_until = Time.get_ticks_msec() / 1000.0 + 4.0
		(box as SheetBuilder.LiveBox).refresh()
		return "Toque de novo em 4 s para confirmar")
