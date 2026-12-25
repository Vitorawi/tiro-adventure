extends SceneTree
## Tela do Tiro (Cuidar é crescer, etapa 03): balão do desejo, anéis que pedem, aviso de momento,
## painel em bolinhas e só quatro abas. Regras reais; sem acesso ao save pessoal.
## Com `-- --shots`, grava as capturas das telas mexidas nas três resoluções (precisa de janela).
var state: Node
var main: Control
var failures := 0
var out_dir := ""
var WISH: Script

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("CARE_UI: " + message)

func frames(n: int = 6) -> void:
	for i in n:
		await process_frame

func need(id: String, value: float) -> void:
	state.dog.commit(state.now())
	if id == "hunger":
		hunger_clock(value < 50.0)  # a Barriga é o relógio: com fome = metade sem ✓, satisfeito = com ✓
		return
	state.dog.needs[id] = value

## Põe a metade do dia atual com fome (sem ✓) ou satisfeita (com ✓), como a Barriga do relógio pede.
func hunger_clock(hungry: bool) -> void:
	var day: int = state._routine_day_number()
	var period: String = state.meal_period_now()
	var record: Dictionary = state.week.day_record(day).duplicate(true)
	if hungry:
		record.erase(period)
	else:
		record[period] = {"at": state.week_now(), "on_time": true, "item": "dev"}
	state.week.days[str(day)] = record
	state._sync_belly()

func all_needs(value: float) -> void:
	for id: String in ["hunger", "happiness", "hygiene", "energy"]:
		need(id, value)

func to_period(id: String) -> void:
	var guard := 0
	while not state.moment_period().ends_with(":" + id) and guard < 100:
		state.advance_clock(3600)
		guard += 1

func changed() -> void:
	state.update_wishes()
	state._changed()

func shot(id: String) -> void:
	if out_dir == "": return
	await frames(8)
	(main.get("_toast") as Control).hide()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join("%s_%d.png" % [id, root.size.x]))

func _run() -> void:
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	WISH = load("res://scripts/ui/wish_ui.gd")
	state.set_script(load("res://tests/helpers/economy_clock.gd"))
	var shots := "--shots" in OS.get_cmdline_user_args()
	if shots:
		out_dir = ProjectSettings.globalize_path("res://../build/screenshots/cuidado03")
		DirAccess.make_dir_recursive_absolute(out_dir)
	state.set_clock(1792746000.0)
	state.reset()
	state.set_process(false)
	state.progress.seen.intro = true
	state.growth.phase = "puppy"
	state.progress.claimed_quests["lais_bed"] = true
	to_period("morning")
	all_needs(100.0)
	Motion.reduced = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	var pet: Control = main.find_child("PetScreen", true, false)
	var events := root.get_node("Events")
	# O humor dura três segundos, não reaparece a cada atualização e pode ser revisto por toque.
	var mood: Control = pet.find_child("MoodBubble", true, false)
	pet.call("_show_mood")
	pet.call("_process", 3.4)
	check(mood.visible, "fala permanece antes de 3,5 s")
	pet.call("_process", 0.2)
	check(not mood.visible, "humor some após três segundos com Menos animação")
	pet.call("_refresh")
	check(not mood.visible, "humor igual não reaparece no tique")
	var mood_touch := InputEventMouseButton.new()
	mood_touch.button_index = MOUSE_BUTTON_LEFT
	mood_touch.pressed = true
	pet.call("_on_dog_input", mood_touch)
	check(mood.visible, "toque no Tiro revela a pílula de humor")
	mood_touch.pressed = false
	pet.call("_on_dog_input", mood_touch)

	# --- Abas: só Tiro · Mapa · Missões · Mochila, sem tela nem nó de vínculo ---
	check(main.find_child("WishesTab", true, false) == null and main.find_child("WishesScreen", true, false) == null, "aba e tela Desejos saíram")
	var tabs := main.find_child("Tabs", true, false)
	var names: Array[String] = []
	for tab: Node in tabs.get_children():
		names.append(tab.name)
	check(names == ["PetTab", "MapTab", "TasksTab", "BagTab"], "quatro abas: " + str(names))
	check(not ResourceLoader.exists("res://scenes/ui/wishes_screen/wishes_screen.tscn"), "cena da aba apagada")
	check(main.find_children("*Bond*", "", true, false).is_empty() and pet.find_child("BondChip", true, false) == null, "nenhum nó de vínculo")

	# --- Balão do desejo: aparece com o desejo e some ao atender ---
	var bubble: Button = pet.find_child("WishBubble", true, false)
	changed()
	await frames()
	mood.hide()  # a fala fica no lugar da nuvem enquanto dura
	changed()
	await frames()
	check(state.wish_id() == "pet" and bubble.visible, "primeiro desejo (carinho) aparece no balão")
	bubble.pressed.emit()
	await frames()
	check(main.find_child("WishCard", true, false) == null and mood.visible and (pet.find_child("MoodLabel", true, false) as Label).text == "Quero carinho!", "tocar: ele diz o que quer, sem cartão")
	await shot("pet_wish")
	mood.hide()

	# --- Passeio é fora da tela: o balão traz Ir e leva até lá ---
	state.wishes.current = {"id": "walk", "item": "", "period": state.wishes.period, "progress": 0, "since": state.now()}
	state._changed()
	await frames()
	check(str(pet.call("_wanted").get("pill", "")) == "Ir", "desejo de passeio mostra Ir no balão")
	var asked: Array[String] = []
	var on_world := func(world: String, place: String) -> void: asked.append(world + "/" + place)
	events.world_requested.connect(on_world)
	bubble.pressed.emit()
	events.world_requested.disconnect(on_world)
	check(asked == ["park/walk"], "e o toque leva aos passeios: " + str(asked))
	events.sheet_close_requested.emit()
	main.call("show_screen", &"pet")
	await frames()
	state.wishes.current = {"id": "pet", "item": "", "period": state.wishes.period, "progress": 0, "since": state.now()}
	state._changed()

	# --- Balão: a necessidade mais baixa passa na frente do desejo; só o botão dela pulsa ---
	await frames()
	need("hygiene", 30)
	need("energy", 20)
	state._changed()
	await frames()
	var need_bubble: Button = pet.find_child("NeedBubble", true, false)
	check(need_bubble.visible and not bubble.visible and str(need_bubble.get_meta("need")) == "energy", "a necessidade mais baixa vira o pedido")
	check(bool(pet.find_child("SleepButton", true, false).get("hot")) and not bool(pet.find_child("Care_sponge", true, false).get("hot")), "só o botão pedido pulsa")
	all_needs(100.0)
	state._changed()
	await frames()
	check(bubble.visible and not need_bubble.visible, "satisfeito de novo: volta o desejo")

	state.wishes.current = {}
	all_needs(100.0)
	state._changed()
	await frames()
	check(not bubble.visible and not need_bubble.visible, "nada pedindo: sem balão")

	# --- Aviso de momento ---
	Motion.reduced = false
	state.wishes.current = {"id": "pet", "item": "", "period": state.wishes.period, "progress": 0, "since": state.now()}
	state.growth.phase_moments = {"brave": 0, "smart": 0, "coat": 0}
	state._changed()
	await frames()
	need("happiness", 40)
	state.pet()
	await frames(3)
	var notice: PanelContainer = main.find_child("MomentNotice", true, false)
	# Nada de texto: só o ícone do pilar voa até o rostinho no alto (`Notice.fly_to_avatar`).
	check(int(state.growth.phase_moments.brave) == 1 and not notice.visible, "momento de Coragem conta sem abrir aviso")
	await create_timer(0.7).timeout
	await shot("moment_notice")
	events.moment_gained.emit("smart", "wish:play")
	await frames(3)
	check(not notice.visible, "nem o momento do desejo")
	await create_timer(0.6).timeout
	Motion.reduced = true

	# --- Atender some com o balão ---
	state.wishes.current = {"id": "pet", "item": "", "period": state.wishes.period, "progress": int(state.progress.stat("pet")) - 1, "since": state.now()}
	need("happiness", 90)  # necessidade pedindo passa na frente do desejo (um pedido por vez)
	state._changed()
	await frames()
	check(state.wish_error() == "" and bubble.visible, "desejo cumprido ainda no balão, até ele terminar de curtir")
	var moments_before := int(state.growth.moments.get("brave", 0))
	for i in 60:
		if state.wish_id() == "": break
		await create_timer(0.25).timeout
	check(state.wish_id() == "" and not bubble.visible, "o desejo conta sozinho e tira o balão")
	check(int(state.growth.moments.get("brave", 0)) == moments_before + 1, "atender deu o momento, uma vez")

	# --- Painel de crescimento e caderninho: bolinhas e de onde vêm ---
	# A primeira fase que pede Coragem em bolinhas é a do Mocinho.
	state.growth.phase = "explorer"
	state.growth.phase_moments = {"brave": 2, "smart": 0, "coat": 0}
	state._changed()
	var brave_need := 0
	for row: Dictionary in state.growth_info().requirements:
		if str(row.id) == "pillars": brave_need = int(row.need)
	var panel: Control = load("res://scripts/ui/growth_ui.gd").panel()
	events.sheet_requested.emit("Crescimento", panel)
	await frames(10)
	var dots := panel.find_child("GrowthDots_brave", true, false)
	check(dots != null and brave_need > 2 and dots.get_child_count() == brave_need, "Coragem em bolinhas: %d" % brave_need)
	if dots == null:
		print("CARE UI TEST: FAIL")
		quit(1)
		return
	var filled := 0
	for dot: Node in dots.get_children():
		if bool(dot.get_meta("filled", false)): filled += 1
	check(filled == 2, "2 bolinhas cheias (●●○)")
	(panel.find_child("GrowthReq_pillars", true, false) as Button).pressed.emit()
	await frames(2)
	check(root.find_child("GrowthNextStep", true, false) != null, "próximo passo na janelinha")
	await shot("growth_dots")
	events.sheet_close_requested.emit()
	await frames(10)
	var cares: Control = load("res://scripts/ui/pillar_ui.gd").panel()
	events.sheet_requested.emit("Cuidados do Tiro", cares)
	await frames(10)
	check(cares.find_child("MomentOrigins", true, false) != null and cares.find_child("Origin_pet", true, false) != null, "lista de onde vêm os momentos")
	check(cares.find_child("OriginGo_walk", true, false) != null, "fonte com lugar tem Ir")
	check(cares.find_child("PetGrowthHint", true, false) == null and cares.find_child("PlayGrowthHint", true, false) == null, "sem texto de recarga")
	var dots_brave := cares.find_child("PillarDots_brave", true, false)
	check(dots_brave != null and dots_brave.get_child_count() == brave_need, "caderninho: Coragem em bolinhas")
	await shot("cares")
	events.sheet_close_requested.emit()
	await frames(10)

	print("CARE UI TEST: ", "PASS" if failures == 0 else "FAIL")
	main.queue_free()
	await frames()
	quit(0 if failures == 0 else 1)
