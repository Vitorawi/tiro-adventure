extends Control
## Casca do jogo: HUD de duas linhas (crescimento/moedas, próximo passo), rodapé preso com as abas Tiro / Mapa
## (mundos) / Missões / Mochila, painel inferior (Sheet) e a central de avisos (`Notice`).
## Events.world_requested (botões "Ir") troca para o Mapa e entra no mundo pedido.

@onready var _screens := {
	&"pet": %PetScreen,
	&"map": %WorldsScreen,
	&"tasks": %TasksScreen,
	&"bag": %BagScreen,
}
@onready var _tabs := {
	&"pet": %PetTab,
	&"map": %MapTab,
	&"tasks": %TasksTab,
	&"bag": %BagTab,
}
@onready var _hud: Hud = %TopBar

## Os avisos moram na central: um por vez, erro > momento > foto > info, embaixo, acima da barra de abas (ou da folha).

var _notice: Notice
## IDs já agendados na fila modal; evita lembretes/revelações duplicados.
var _photo_queue: Array[String] = []
var _faces: Dictionary = {}  # id da aba → NavTab
var _current_screen: StringName = &""
var _tab_art: TextureRect
var _tasks_badge: Label
var _map_badge: Label
var _pet_dot: Label  # foto nova para ver, quando a tela do Tiro não está aberta
var _bag_dot: Label  # presente esperando espaço na Mochila
## Quem pede para esconder a linha 2 do HUD (além dos bloqueios automáticos: folha, bandeja, viagem, cartões).
var _row2_blockers: Dictionary = {}
const CARE_MAX_WAIT := 10000
var _care_since := -1
var _celebration: CanvasLayer
## Cartões modais esperando a vez (crescimento, bem-vindo de volta): um por vez, depois da introdução/comemorações.
var _modal_queue: Array[Callable] = []
var _dig_piece: Dictionary = {}  # pedaço de receita da cavada atual (vai junto no balão do achado)
var _welcome: CanvasLayer
var _walk_result: CanvasLayer
var _growth_ceremony: GrowthCeremony
var _growth_queued: Dictionary = {}
var _intro: Node
var _left_at: float = 0.0


func _ready() -> void:
	# Rolagem por arrasto em qualquer lista (dedo sobre botões/cartões também rola).
	load("res://scripts/ui/drag_scroll.gd").call("install", self)
	_notice = Notice.new()
	add_child(_notice)
	_notice.setup(self, _hud)
	_notice.blocked = notice_blocked
	_notice.bottom_y = notice_bottom
	_notice.on_pet_screen = func() -> bool: return _current_screen == &"pet"
	_notice.in_minigame = minigame_running
	_notice.in_strip = notice_in_strip
	_build_tab_art()
	for id: StringName in _tabs:
		_tabs[id].pressed.connect(_on_tab_pressed.bind(id))
		# Almofada com o ícone e o nome embaixo; a aba ativa ganha a almofada mel (as quatro cabem em 360 px).
		_faces[id] = NavTab.attach(_tabs[id])
		_tabs[id].pressed.connect(func() -> void: _faces[id].bounce_icon())
	Events.screen_requested.connect(show_screen)
	Events.world_requested.connect(_on_world_requested)
	_celebration = load("res://scenes/ui/celebration/celebration.tscn").instantiate()
	add_child(_celebration)
	add_child(CollectFx.new())
	_welcome = load("res://scenes/ui/welcome_back/welcome_back.tscn").instantiate()
	add_child(_welcome)
	_walk_result = load("res://scenes/ui/walk_result/walk_result.tscn").instantiate()
	add_child(_walk_result)
	_warm_glyphs.call_deferred()
	_growth_ceremony = load("res://scenes/ui/growth_ceremony/growth_ceremony.tscn").instantiate()
	add_child(_growth_ceremony)
	Events.grew.connect(func(_phase: String) -> void:
		_check_growth_ceremonies()
		_grew_asleep_notice())
	Events.state_changed.connect(_check_growth_ceremonies)
	Cloud.save_conflict.connect(func(_info: Dictionary) -> void: _queue_modal(AccountBox.ask_conflict))
	# Voltou sozinho (ou com o jogo fechado): quem chama é o balão dele, "Ver"; o cartão só abre no toque.
	Events.walk_collected.connect(func(_result: Dictionary) -> void: _walk_returned())
	Events.walk_result_requested.connect(func() -> void:
		if GameState.walk_result_unseen():
			var unseen := GameState.walk_result_view()
			_queue_modal(func() -> void: _walk_result.show_result(unseen)))
	Events.leash_walk_finished.connect(func(result: Dictionary) -> void:
		var view := WalkResult.leash_view(result)
		_queue_modal(func() -> void: _walk_result.show_result(view)))
	Events.trick_learned.connect(func(id: String) -> void:
		if not GameState.trick_is_lesson(id) and find_child("TrickTraining", true, false) == null:
			# Truque novo da Nina não é marco: aviso dourado pequeno com o ícone do truque (tela grande só para crescer).
			# Com a folha do treino aberta ela mesma já diz "Aprendeu!": sem aviso repetido.
			var def: Dictionary = Database.progression.tricks[id]
			_notice.notify("gold", "Novo truque: %s!" % str(def.name), UiKit.ui_icon(str(def.icon))))
	Events.silk_up.connect(func(level: int) -> void:
		_queue_modal(func() -> void: _celebration.show_silk(level)))
	Events.treasure_opened.connect(func(rewards: Dictionary) -> void:
		_queue_modal(func() -> void: _celebration.show_treasure(rewards)))
	Events.project_completed.connect(func(id: String, _result: Dictionary) -> void:
		_queue_modal(func() -> void: _celebration.show_project(id)))
	Events.project_phase_completed.connect(func(id: String, phase_id: String, index: int) -> void:
		# A última fase vira o cartão da obra pronta; as outras ganham só um aviso.
		if index < Database.project(id).get("phases", []).size() - 1:
			_show_toast("%s: %s pronta!" % [Database.project(id).get("name", "Obra"), Database.project(id).phases[index].get("name", phase_id)]))
	Events.cosmetic_received.connect(func(id: String) -> void:
		_queue_modal(func() -> void:
			_walk_result.show_result({"kind": "sewing", "name": "Roupa nova", "rare": id, "collections": [id]})))
	# Fotos conhecidas entram na fila modal; fechadas antigas esperam no álbum.
	# Nível de cozinheiro: aviso leve, tocável para abrir o Livro de receitas (menos telas por cima do jogo).
	Events.chef_level_up.connect(_chef_notice)
	# Degrau de coragem: aviso dourado (sem tela cheia), tocar abre os Passeios quando a Praça existe.
	Events.courage_level_up.connect(_courage_notice)
	# Patinha ganha com o jogo aberto: o cartão "Dia completo!" (a aula da comida e as patinhas que se completaram com o
	# jogo fechado ficam de fora: `MealUi.live_paw` decide; o Bom dia conta as outras).
	Events.paw_earned.connect(func(day: int) -> void:
		var live: Dictionary = MealUi.live_paw(day)
		if not live.is_empty():
			_day_complete_notice())
	# O ✓ ao vivo com a outra metade pendente: um aviso curto (depois do registro do dia, que fecha a patinha).
	Events.meal_given.connect(func(period: String, on_time: bool) -> void:
		if on_time:
			_meal_counted.call_deferred(period))
	Events.photo_taken.connect(_queue_photo)
	Events.photo_sealed.connect(_queue_photo)
	# Achado do faro: um balão junto do montinho (`FindBubble`), sem tela cheia (mapa completo também).
	Events.find_discovered.connect(_on_find_discovered)
	Events.find_shown.connect(_recipe_piece_notice)
	# Pedaço de receita: aviso curto; o cartão só aparece quando a receita fica completa.
	# Antes do Livro de receitas abrir, os pedaços entram em silêncio. O pedaço que vem numa cavada com achado
	# novo entra no mesmo balão do achado (o sinal chega antes do achado, na mesma cavada).
	Events.recipe_piece_found.connect(func(id: String, count: int) -> void:
		if not GameState.recipe_book_open():
			return
		var total := maxi(1, (Database.recipe_book.secrets.get(id, {}).get("pieces", []) as Array).size())
		if count < total:
			_dig_piece = {"id": id, "count": count, "total": total}
			if not GameState.find_waiting:
				_recipe_piece_notice.call_deferred()
			return
		# Receita completa: só um aviso dourado (tocar abre o livro), sem cartão que prende a tela.
		_notice.notify("gold", "Receita completa: " + str(GameState.recipe_secret(id).get("name", "")), UiKit.ui_icon("item_map_piece"),
			func() -> void: PetNotebook.open("recipes:secrets")))
	var modal_timer := Timer.new()
	modal_timer.wait_time = 0.3
	modal_timer.autostart = true
	modal_timer.timeout.connect(func() -> void:
		_check_week_cards()
		_flush_modals())
	add_child(modal_timer)
	Events.keepsake_given.connect(_on_keepsake_given)
	Events.state_changed.connect(_refresh_guide)
	_build_tasks_badge()
	_refresh_guide()
	Events.moment_gained.connect(_on_moment_gained)
	Events.recipe_title_up.connect(_recipe_title_notice)
	Events.key_dish_ready.connect(_key_dish_notice)
	var row2_timer := Timer.new()
	row2_timer.wait_time = 0.2
	row2_timer.autostart = true
	row2_timer.timeout.connect(_check_row2)
	add_child(row2_timer)
	Events.sheet_requested.connect(func(_title: String, _content: Control) -> void: _check_row2.call_deferred())
	Events.sheet_close_requested.connect(func() -> void: _check_row2.call_deferred())
	Events.state_changed.connect(_refresh_top_bar)
	Events.home_cheered.connect(_refresh_top_bar)
	Events.home_eased.connect(_refresh_top_bar)
	Events.home_eased.connect(_refresh_guide)
	Events.update_available.connect(_sync_update_banner)
	%UpdateBanner.pressed.connect(func() -> void:
		# São centenas de MB: o botão diz que o toque valeu enquanto baixa.
		%UpdateBanner.text = "Baixando a versão nova..."
		PwaUpdater.apply_update())
	_sync_update_banner()
	# Versão dev: selo DEV abre as ferramentas de teste (BuildInfo / DevPanel).
	# (A versão e o atalho de atualização moraram no HUD; agora ficam no rodapé das Configurações.)
	_hud.dev_button.visible = BuildInfo.is_dev()
	_hud.dev_button.pressed.connect(func() -> void:
		Events.sheet_requested.emit("Ferramentas DEV", DevPanel.panel()))
	_hud.refresh(false)
	_hud.next_step.visibility_changed.connect(_sync_strip_room)
	_hud.next_step.resized.connect(_sync_strip_room)
	show_screen(&"pet")
	# Jogo novo: a Laís chega com o Tiro e apresenta a casa (uma vez só).
	if ArrivalScene.should_show():
		start_arrival()
	# Voltou depois de um tempo (ou abriu o jogo): direto ao quarto, com o presente do dia na faixa.
	var saver := get_node_or_null("/root/SaveManager")
	if saver:
		var reset_notice: String = saver.take_reset_notice()
		if reset_notice != "":
			if is_instance_valid(_intro):
				_intro.tree_exited.connect(func() -> void: _show_toast.call_deferred(reset_notice))
			else:
				_show_toast.call_deferred(reset_notice)
	var saved_at: float = float(saver.last_saved_at) if saver else 0.0
	_maybe_welcome(GameState.now() - saved_at if saved_at > 0.0 else 0.0)
	_grew_asleep_notice()
	var tutorial_layer := CanvasLayer.new()
	tutorial_layer.layer = 28
	add_child(tutorial_layer)
	var tutorials := WeekTutorial.new()
	tutorials.name = "WeekTutorial"
	tutorials.main = self
	tutorial_layer.add_child(tutorials)
	var lessons := LessonGuide.new()
	lessons.main = self
	tutorial_layer.add_child(lessons)
	GameState.note_app_opened()
	_check_growth_ceremonies()
	_check_week_cards()  # já: o aviso das moedas entra antes de a faixa mostrar o presente
	_finish_web_loading.call_deferred()


func _finish_web_loading() -> void:
	if not OS.has_feature("web") and OS.get_name() != "iOS": return
	await RenderingServer.frame_post_draw
	if OS.get_name() == "iOS":
		SaveManager.write_opening("pronto", "1")
		return
	JavaScriptBridge.eval("if (window.TiroLoading) window.TiroLoading.ready();", true)


## Ao ir para o segundo plano guarda a hora; ao voltar, vê se passou tempo para o presente do dia.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_left_at = GameState.now()
	elif (what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED) and _left_at > 0.0:
		var away := GameState.now() - _left_at
		_left_at = 0.0
		GameState.note_app_opened()
		_maybe_welcome(away)


## Abriu o jogo ou voltou depois de um tempo: nenhuma janela. O presente do dia espera na faixa dourada; o que ficou
## pronto já está no balão do Tiro e nos selos das abas.
func _maybe_welcome(away_seconds: float) -> void:
	if away_seconds >= float(Database.progression.settings.get("welcome_back_seconds", 300)):
		GameState.offer_daily_gift()


## Cresceu dormindo: a cerimônia espera ele acordar (o botão Acordar pulsa) e a faixa conta.
func _grew_asleep_notice() -> void:
	if GameState.growth.pending_reveal != "" and GameState.dog.sleeping:
		_notice.notify("gold", "Ele cresceu dormindo! Acorde o Tiro.", UiKit.ui_icon("res://assets/sprites/ui/home/codex_icon_growth.png"), show_screen.bind(&"pet"))


func _check_growth_ceremonies() -> void:
	var perf := PerfRecorder.begin()
	_check_growth_ceremonies_inner()
	PerfRecorder.end("main.check_growth", perf)


func _check_growth_ceremonies_inner() -> void:
	for phase: String in GameState.growth.ceremonies:
		var at := float(GameState.growth.ceremonies[phase].get("at", 0.0))
		if bool(GameState.growth.ceremonies[phase].get("seen", false)) or _growth_queued.get(phase, -1.0) == at: continue
		if GameState.growth.pending_reveal == phase and GameState.dog.sleeping: continue
		_growth_queued[phase] = at
		_queue_modal(func() -> void:
			if bool(GameState.growth.ceremonies.get(phase, {}).get("seen", true)): return
			if float(GameState.growth.ceremonies[phase].get("at", 0.0)) != at: return
			Events.sheet_close_requested.emit()
			_growth_ceremony.open(phase))


## Há cerimônia de crescer marcada para abrir agora: a faixa e o Bom dia esperam por ela.
func _week_card_waits_for_growth() -> bool:
	for phase: String in _growth_queued:
		var ceremony: Dictionary = GameState.growth.ceremonies.get(phase, {})
		if not ceremony.get("seen", true):
			return true
	return false


## Bom dia e Boa noite ficam registrados em silêncio (contam igual para o desafio e a rotina). O Bom dia que traz as
## moedas da vovó, já pagas, conta isso na faixa; nos outros o Tiro só dá um oi.
func _check_week_cards() -> void:
	if _week_card_waits_for_growth():
		return
	for candidate: Dictionary in GameState.week_card_candidates():
		var report := GameState.take_week_card(candidate)
		if str(candidate.kind) != "morning" or report.is_empty():
			continue
		if int(report.day) == 2 and WeekTutorial.enrolled():
			WeekTutorial.finish("morning")
		var hour := GameState.week_hour()  # a primeira visita do dia pode ser à noite
		var hello := "Boa noite!" if hour >= 18 or hour < 6 else ("Bom dia!" if hour < 12 else "Boa tarde!")
		if bool(report.gift):
			_notice.notify("gold", "%s +%d moedas" % [hello, int(Database.week_story.morning.rewards.coins)], QuestArt.icon("coin"))
		else:
			get_tree().create_timer(0.6).timeout.connect(_say_hello.bind(hello))


## Só com ele à vista, acordado e sem nada aberto por cima.
func _say_hello(text: String) -> void:
	if %PetScreen.is_visible_in_tree() and not GameState.dog.sleeping and not GameState.walking() and not %PetScreen._covered():
		%PetScreen.say(text)


## Metade do dia ✓ ao vivo: sem texto; o potinho do HUD dá um pop (o disco já ganhou o ✓).
func _meal_counted(period: String) -> void:
	if MealUi.counted_notice(period) != "":
		_pop_pot()


func _pop_pot() -> void:
	var pot := find_child("MealDay", true, false) as Control
	if pot == null or not pot.is_visible_in_tree() or Motion.reduced: return
	pot.pivot_offset = pot.size / 2.0
	var pop := pot.create_tween()
	pop.tween_property(pot, "scale", Vector2(1.18, 1.18), 0.1)
	pop.tween_property(pot, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _queue_modal(callback: Callable) -> void:
	_modal_queue.append(callback)


func _on_find_discovered(result: Dictionary) -> void:
	# Todo achado (inclusive o 4º pedaço do mapa) é só o balão junto do montinho: nada de tela que trava o jogo.
	FindBubble.open(self, result, _dig_piece)
	_dig_piece = {}


## Pedaço de receita sem achado novo na mesma cavada: o aviso curto de sempre.
func _recipe_piece_notice() -> void:
	if _dig_piece.is_empty():
		return
	_notice.notify("info", "Pedaço de receita! %d de %d" % [int(_dig_piece.count), int(_dig_piece.get("total", 3))], UiKit.ui_icon("item_map_piece"),
		func() -> void: PetNotebook.open("recipes:secrets"))
	_dig_piece = {}


## Abre o próximo cartão quando nada está na tela (introdução, comemoração ou outro cartão).
func _flush_modals() -> void:
	if _modal_queue.is_empty():
		return
	if food_wheel_open or AlbumScreen.is_open() or _card_open():
		return
	if CookTogether.current() != null or TrickLesson.current() != null or is_instance_valid(YardPlay.current) or is_instance_valid(LeashWalk.current) or LakeGame.running():
		return
	# O conteúdo da folha já fechou, mas sua moldura ainda pode estar saindo.
	if bool(get_node("Sheet").get("_closing")): return
	if _waiting_care(): return
	if not _modal_queue.is_empty():
		_modal_queue.pop_front().call()



## O cartão espera o Tiro terminar de comer/tomar banho/brincar (no máximo 10 s).
func _waiting_care() -> bool:
	var now := Time.get_ticks_msec()
	if PetAnimator.home_caring():
		if _care_since < 0: _care_since = now
		return now - _care_since < CARE_MAX_WAIT
	_care_since = -1
	return false


## A chegada do Tiro na caixinha (jogo novo e o botão de rever do DEV).
func start_arrival() -> void:
	if _arriving():
		return
	_intro = ArrivalScene.new()
	_screens[&"pet"].call("host_arrival", _intro)


func _arriving() -> bool:
	return is_instance_valid(_intro) and _intro.is_inside_tree()


## Algum cartão grande (introdução, comemoração, boas-vindas, volta do passeio, cerimônia) está na tela.
func _card_open() -> bool:
	return _arriving() or _celebration.visible or _welcome.visible or _walk_result.visible or _growth_ceremony.visible or PackGate.current() != null \
		or AccountBox.current() != null


## Há um cartão aberto ou esperando para abrir, ou um prêmio acabou de chegar na faixa. As lições esperam por isso:
## primeiro a pessoa pega o prêmio com calma, e só então vem a explicação.
func story_card_pending() -> bool:
	return card_waiting() or _hud.next_step.holding()


## Só os cartões: a lição que já começou não para por um prêmio que chegou na faixa (ela termina de falar antes).
func card_waiting() -> bool:
	return _card_open() or not _modal_queue.is_empty()


## Avisos esperam enquanto houver cartão aberto ou cartão na fila (mesma regra do `_flush_modals`).
func notice_blocked() -> bool:
	return MissionDance.holds_notices(self) or CookTogether.current() != null or TrickLesson.current() != null or is_instance_valid(YardPlay.current) or is_instance_valid(LeashWalk.current) or LakeGame.running() or _card_open() or not _modal_queue.is_empty() \
		or (BuyBalloon.current() != null and not notice_in_strip())  # sem a faixa à vista, o aviso cairia em cima do botão


## O aviso sai na própria faixa do topo (abas Tiro, Mapa e Missões livres) ou, com ela coberta, na igual por cima da tela. Com a roda de comidas a faixa aparece só para o aviso.
func notice_in_strip() -> bool:
	return _hud.visible and _hud.next_step.notices_here and (not _row2_covered() or _only_food_wheel()) \
		and PurchaseCard.current() == null and get_node_or_null("PopoverCatcher") == null


## Onde termina (y) o que aparece preso embaixo: logo acima da barra de abas de madeira; com folha ou bandeja de estação presa embaixo,
## logo acima do topo dela (o aviso segue a folha enquanto ela sobe). Se acima da folha não sobra espaço livre abaixo
## do HUD (folha alta), o aviso fica junto à barra de abas, por cima da folha: nunca cobre o HUD nem some.
func notice_bottom(height: float) -> float:
	var bottom := size.y + _tab_art.offset_top - 6.0
	# As almofadas redondas das abas sobem acima da tábua: o aviso fica acima delas.
	for tab: Control in _tabs.values():
		if tab != null and tab.is_visible_in_tree():
			bottom = minf(bottom, tab.get_global_rect().position.y - 6.0)
			var cushion := tab.find_child("Cushion", true, false) as Control
			if cushion != null:
				bottom = minf(bottom, cushion.get_global_rect().position.y - 6.0)
	var limit := bottom
	var seeds := SeedBox.current()
	if seeds != null:
		limit = minf(limit, seeds.screen_top() - 6.0)
	if PlayBox.current() != null:
		limit = minf(limit, PlayBox.current().screen_top() - 6.0)
	if WalkBox.current() != null:
		limit = minf(limit, WalkBox.current().screen_top() - 6.0)
	# O balão "Mais um canteiro" aberto também empurra o aviso para cima.
	for room: Node in get_tree().get_nodes_in_group("room_views"):
		if room is RoomView and room.is_visible_in_tree() and room.farm_hands() != null:
			limit = minf(limit, room.farm_hands().screen_top() - 6.0)
	if PenScreen.current() != null:
		limit = minf(limit, PenScreen.current().notice_limit())
	if RecipeBookPanel.current() != null:
		return RecipeBookPanel.current().notice_line()
	# O caminho do quintal vai quase até o alto: o aviso fica logo acima da barra dele, nunca por cima dos botões.
	if PlayBox.current() != null and PlayBox.current().has_method("notice_line"):
		return float(PlayBox.current().call("notice_line"))
	var kitchen := CookPanel.current() as KitchenPanel
	if kitchen != null:
		return kitchen.notice_line()  # sobre a fileira de tipos: a fila e o cartão da receita ficam à vista
	var sheet := get_node("Sheet") as Control
	if bool(sheet.call("is_open")):
		limit = minf(limit, (sheet.get_node("Panel") as Control).get_global_rect().position.y - 24.0)
	var tray := ActionTray.current
	if tray != null and is_instance_valid(tray) and tray.pick:
		limit = minf(limit, tray.screen_top() - 6.0)
	if limit - height < Hud.HEIGHT + 4.0:
		limit = bottom
	return limit


## Minijogos de tela cheia (quintal, aula do Tiro) e a cozinha/Livro escondem o HUD inteiro para ganhar o topo da tela.
var _hud_blockers: Dictionary = {}


func set_hud_hidden(key: String, on: bool) -> void:
	if on:
		_hud_blockers[key] = true
	else:
		_hud_blockers.erase(key)
	_hud.visible = _hud_blockers.is_empty()
	_sync_update_banner()


## No meio de um minijogo de tela cheia o botão espera: tocar nele sem querer recarregaria o jogo.
func _sync_update_banner() -> void:
	%UpdateBanner.visible = PwaUpdater.update_ready and not hud_hidden()


func hud_hidden() -> bool:
	return not _hud_blockers.is_empty()


## Painéis que só COBREM o HUD (cozinha e Livro de receitas): não são minijogo, os avisos de info continuam saindo.
const HUD_COVER_KEYS: Array[String] = ["market_box", "cook_panel", "recipe_book", "album", "notebook"]


func minigame_running() -> bool:
	for key: String in _hud_blockers:
		if key not in HUD_COVER_KEYS:
			return true
	return false


## O passeio de plataforma ocupa a tela toda: a barra de abas some (só o desenho; a casca não se rearruma).
var _tab_blockers: Dictionary = {}


func set_tabs_hidden(key: String, on: bool) -> void:
	if on:
		_tab_blockers[key] = true
	else:
		_tab_blockers.erase(key)
	_place_tab_bar()
	_tab_art.visible = not tabs_hidden()


## O almanaque abre por cima de uma tela que esconde as abas (a pescaria, o Caderninho) e as mostra de novo.
var _tabs_over := false

func set_tabs_over(on: bool) -> void:
	_tabs_over = on
	_place_tab_bar()
	_tab_art.visible = not tabs_hidden()


func tabs_hidden() -> bool:
	return not _tab_blockers.is_empty() and not _tabs_over


## Linha 2 do HUD: esconde por uma chave (a roleta, a barra da horta... pedem por aqui) ou pelos bloqueios
## automáticos de `_check_row2`.
## No Mapa, a pílula do mundo e os rostos descem enquanto a faixa está à vista (mais ainda com uma fala comprida).
func _sync_strip_room() -> void:
	%WorldsScreen.set_strip_room(_hud.next_step.visible and _current_screen == &"map", _hud.next_step.size.y - NextStep.HEIGHT)


func set_row2_blocker(key: String, on: bool) -> void:
	if on:
		_row2_blockers[key] = true
	else:
		_row2_blockers.erase(key)
	_check_row2()


## Sem pílula do próximo passo nem peça da tela, a linha 2 de Missões e Mochila fica vazia: recolhe e o conteúdo sobe.
func _row2_empty() -> bool:
	return _current_screen in [&"tasks", &"bag"] and not _hud.next_step.visible and not _hud.next_step.has_voice() \
		and not _hud.row2_right_used()


## Só a roda de comidas (ou a conversa no mapa) recolhe a linha 2: a lição e o aviso ainda podem falar na faixa.
func _only_food_wheel() -> bool:
	return _row2_blockers.size() == 1 and (_row2_blockers.has("food_wheel") or _row2_blockers.has("mission_talk")) and not _card_open() \
		and not (get_node("Sheet") as Control).call("is_open")


## A cerimônia de crescer está na fila para abrir. Fila vazia = ela não vem agora: a faixa nunca fica presa à espera.
func _growth_on_the_way() -> bool:
	return not _modal_queue.is_empty() and _week_card_waits_for_growth()


## Algo cobre a linha 2: folha, seletor, bandeja, viagem, cartão (ou a cerimônia que vai abrir) ou bloqueio por chave.
func _row2_covered() -> bool:
	return not _row2_blockers.is_empty() or _card_open() or _growth_on_the_way() or LessonGuide.list_coming() \
		or (get_node("Sheet") as Control).call("is_open") or ActionTray.current != null or SeedBox.current() != null \
		or %WorldsScreen.is_traveling() or (%WorldsScreen.is_visible_in_tree() and %WorldsScreen.is_map_open())


## A linha 2 está recolhida: coberta por algo ou vazia.
func _row2_hidden() -> bool:
	return _row2_empty() or _row2_covered()


func _check_row2() -> void:
	var hidden := _row2_hidden()
	# Na chegada a linha 2 se recolhe, mas a Laís continua falando na faixa.
	_hud.next_step.voice_row = not hidden or _only_food_wheel() or _arriving()
	_hud.set_row2_shown(not hidden)
	var top := Hud.ROW2_TOP + 8.0 if _row2_empty() else Hud.HEIGHT + 8.0
	for screen_id: StringName in [&"tasks", &"bag"]:
		_screens[screen_id].call("set_content_top", top)


## O rodapé é a tábua ilustrada (`TabBarArt`) com os quatro encaixes; o painel por baixo fica transparente e só
## reserva as margens para os botões caírem sobre os círculos da arte. `on` não muda mais o visual (nome mantido).
func set_tab_joined(_on: bool) -> void:
	_layout_tab_bar()


## Arte da barra de abas (360×104 por 1080×311 da imagem); a altura acompanha a largura para os círculos não ovalizarem.
func _build_tab_art() -> void:
	var bar := get_node("Layout/TabBar") as PanelContainer
	_tab_art = HomeUi.pic(bar.get_parent() as Control, "tabbar", Rect2(), "TabBarArt")
	_tab_art.z_index = 6  # como as abas: o mapa (também 6, antes na árvore) fica atrás da madeira
	bar.get_parent().move_child(_tab_art, bar.get_index())
	_tab_art.anchor_left = 0.0
	_tab_art.anchor_right = 1.0
	_tab_art.anchor_top = 1.0
	_tab_art.anchor_bottom = 1.0
	_tab_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tab_art.stretch_mode = TextureRect.STRETCH_SCALE
	_tab_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	resized.connect(_layout_tab_bar)
	_layout_tab_bar()


func _layout_tab_bar() -> void:
	var bar := get_node_or_null("Layout/TabBar") as PanelContainer
	if bar == null or _tab_art == null:
		return
	var scale_x := maxf(size.x, 1.0) / 360.0
	var height := roundf(size.x * 311.0 / 1080.0)
	var style := StyleBoxEmpty.new()
	style.content_margin_left = 11.0 * scale_x
	style.content_margin_right = 11.0 * scale_x
	bar.add_theme_stylebox_override("panel", style)
	bar.custom_minimum_size.y = height
	# Cada aba ocupa um encaixe da tábua (84,5 px em 360 com as quatro); com menos abas liberadas as que sobram
	# dividem a largura igualmente e ficam centradas no rodapé.
	for id: StringName in _tabs:
		(_tabs[id] as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		(_tabs[id] as Control).custom_minimum_size.x = 84.5 * scale_x
	_tab_art.offset_left = 0.0
	_tab_art.offset_right = 0.0
	_place_tab_bar()


## Roda de comidas: com mais de 5 pratos os botões das abas descem e somem (os tipos moram na tábua); com até 5 a
## barra inteira desce. Ao fechar, voltam.
var food_wheel_open := false
var _food_anim: HomeAnim
var _buttons_down := 0.0:
	set(value):
		_buttons_down = value
		_place_tab_bar()
var _bar_down := 0.0:
	set(value):
		_bar_down = value
		_place_tab_bar()


func set_food_wheel(open: bool, dishes: int = 0) -> void:
	food_wheel_open = open
	_need_food_anim()
	var buttons := 100.0 if open and dishes > 5 else 0.0
	var whole := 130.0 if open and dishes <= 5 else 0.0
	for entry: Array in [["_buttons_down", buttons, 320.0, [0.3, 1.2, 0.5, 1.0]], ["_bar_down", whole, 600.0, [0.3, 1.15, 0.5, 1.0]]]:
		var prop := NodePath(str(entry[0]))
		if Motion.reduced:
			_food_anim.stop([get_instance_id(), prop])
			set(str(entry[0]), entry[1])
		elif is_equal_approx(float(get(str(entry[0]))), float(entry[1])):
			_food_anim.stop([get_instance_id(), prop])  # abriu e fechou no mesmo instante: a descida não continua sozinha
		else:
			_food_anim.to(self, prop, entry[1], entry[2], entry[3])


func _need_food_anim() -> void:
	if _food_anim == null:
		_food_anim = HomeAnim.new()
		add_child(_food_anim)


## No primeiro dia só existe a tela do Tiro: a barra de baixo chega junto com o Mapa, subindo.
func _sync_first_tabs() -> void:
	var waiting := not GameState.progress.feature_unlocked("tab_map")
	if _tab_art == null or waiting == _tab_blockers.has("first_day") or (not waiting and HomePace.holding()):
		return
	set_tabs_hidden("first_day", waiting)
	if waiting or Motion.reduced:
		return
	_need_food_anim()
	_bar_down = 130.0
	_food_anim.to(self, ^"_bar_down", 0.0, 600.0, [0.3, 1.15, 0.5, 1.0])


func _place_tab_bar() -> void:
	var bar := get_node_or_null("Layout/TabBar") as PanelContainer
	if bar == null or _tab_art == null:
		return
	var height := roundf(size.x * 311.0 / 1080.0)
	var whole := _bar_down + _tab_slide  # roda de comidas e caixa de sementes
	var down := _buttons_down + whole
	bar.offset_top = down - height
	bar.offset_bottom = down
	_tab_art.offset_top = whole - height
	_tab_art.offset_bottom = whole
	bar.modulate.a = 0.0 if tabs_hidden() else clampf(1.0 - _buttons_down / 100.0, 0.0, 1.0)


## A caixa de sementes toma o lugar da barra de abas: ela desce (0,3 s) e volta quando a caixa fecha.
var _tab_slide := 0.0
var _tab_slide_tween: Tween


func set_tabs_down(on: bool, immediate: bool = false) -> void:
	var bar := get_node("Layout/TabBar") as Control
	var target := bar.custom_minimum_size.y + 40.0 if on else 0.0
	if is_instance_valid(_tab_slide_tween):
		_tab_slide_tween.kill()
	if immediate or Motion.reduced:
		_apply_tab_slide(target)
		return
	var from := _tab_slide
	_tab_slide_tween = create_tween()
	_tab_slide_tween.tween_method(func(p: float) -> void:
		_apply_tab_slide(lerpf(from, target, SeedBox.bezier(0.4, 0.05, 0.3, 1.0, p))), 0.0, 1.0, 0.3)


func _apply_tab_slide(slide: float) -> void:
	_tab_slide = slide
	_place_tab_bar()


## Telas que se abrem por cima das abas: nenhuma fica no ar quando se troca de aba, nem debaixo do Álbum.
func close_panels() -> void:
	FishAlmanac.close()
	RecipeBookPanel.close_current(true)
	NotebookScreen.close_current(true)
	FramePanel.close_current(true)
	BagPage.close_overlay(true)
	BuyBalloon.close_current(true)
	PlayBox.close_current(true)
	WalkBox.close_current(true)
	MarketStall.close_current(true)
	AlbumScreen.close()
	AccountBox.close_current(true)


func show_screen(id: StringName) -> void:
	# Tocar numa aba (ou ir a outra tela) sai do "Cozinhar junto" sem gastar nada.
	var minigame := CookTogether.current()
	if minigame != null:
		minigame.cancel()
	if TrickLesson.current() != null:
		TrickLesson.current().cancel()  # a aula também fica abaixo das abas
	if is_instance_valid(YardPlay.current):
		YardPlay.current.cancel()  # as brincadeiras ficam abaixo das abas: tocar numa aba sai sem gastar nada
	if is_instance_valid(LeashWalk.current):
		LeashWalk.current.cancel()  # o Passear junto também fica abaixo das abas
	if LakeGame.running():
		LakeGame.current.cancel()  # "Ir" de um aviso: sai da lagoa antes
	PenScreen.close_current(id == &"map")  # o galinheiro também fica abaixo das abas
	if id != &"map":
		CookPanel.close_current(true)  # a cozinha cobre (e pausa) as telas: outra aba fecha ela
	close_panels()
	# Aba que a história ainda não liberou: fica na tela do Tiro.
	if id != &"pet" and _tabs.has(id) and not (_tabs[id] as Control).visible:
		id = &"pet"
	_hud.set_row2_right(null)
	var before := _current_screen
	_current_screen = id
	# Na aba Tiro as peças flutuam: sem encaixar no pixel, senão andam aos saltos.
	get_viewport().snap_2d_transforms_to_pixel = id != &"pet"
	# A faixa: a história, os prêmios e as novidades no Tiro e no Mapa (e o presente na mão, que no Tiro é o balão dele que
	# pede); em Missões e na Mochila a tela já tem a faixa dela, e a do HUD só entra no lugar para avisar.
	_hud.next_step.gifts_here = id == &"map"
	_hud.next_step.shown_on_screen = id in [&"pet", &"map"]
	_sync_strip_room()
	set_tab_joined(id == &"pet")
	GameState.note_screen_opened(String(id))
	for screen_id: StringName in _screens:
		_screens[screen_id].visible = screen_id == id
		_tabs[screen_id].button_pressed = screen_id == id
	%TasksScreen.sync_hud()
	%PetScreen.sync_hud()
	if _pet_dot != null: _refresh_tasks_badge()
	_check_row2()
	_reveal(before, id)


## Do Tiro ou de Missões para o Mapa, o lugar se abre por trás da sala; de Missões para o Tiro, ele só aparece.
func _reveal(before: StringName, id: StringName) -> void:
	if before == id or before == &"" or Motion.reduced:
		return
	var dance := MissionDance.of(self)
	dance.settle_reveal(%WorldsScreen, %WorldsScreen.world_holder())
	dance.settle_reveal(%PetScreen, null)
	if id == &"map" and before in [&"pet", &"tasks"]:
		dance.reveal(%WorldsScreen, %WorldsScreen.world_holder())
	elif id == &"pet" and before == &"tasks":
		dance.reveal(%PetScreen, null)


## A caixinha do capítulo tem a tela só para ela: as abas descem, e voltam.
func slide_tabs(down: bool) -> void:
	var to := 130.0 if down else 0.0
	_need_food_anim()
	if Motion.reduced:
		_food_anim.stop([get_instance_id(), ^"_bar_down"])
		_bar_down = to
	else:
		_food_anim.to(self, ^"_bar_down", to, 300.0 if down else 340.0, HomeAnim.EASE_IN if down else HomeAnim.EASE_OUT)


## A aba Mapa retoma o mundo; tocar de novo abre o carrossel.
## Aquece o cache de glifos: a primeira vez que a Fredoka/Nunito (variáveis) aparece num tamanho novo
## custa ~150 ms (roleta, folha). Um rótulo quase invisível, preso a 1×1 px, desenha o alfabeto em cada
## par fonte/tamanho do tema (inclusive Texto maior) por alguns quadros e some.
func _warm_glyphs() -> void:
	var theme := load("res://assets/theme/main_theme.tres") as Theme
	var pairs: Dictionary = {}
	if theme != null:
		pairs["%d/%d" % [theme.default_font.get_instance_id(), theme.default_font_size]] = [theme.default_font, theme.default_font_size]
		for type_name: String in theme.get_font_size_type_list():
			for item: String in theme.get_font_size_list(type_name):
				var font: Font = theme.get_font(item, type_name) if theme.has_font(item, type_name) else theme.default_font
				var size := theme.get_font_size(item, type_name)
				pairs["%d/%d" % [font.get_instance_id(), size]] = [font, size]
	for path: String in ["font_display", "font_body", "font_caption"]:
		var extra := load("res://assets/fonts/%s.tres" % path) as Font
		if extra == null: continue
		for size: int in [12, 15, 18, 24, 26]:
			pairs["%d/%d" % [extra.get_instance_id(), size]] = [extra, size]
	# A faixa que fala no alto da home (a primeira frase nova travava ~100 ms).
	var wood := load(HomeUi.FONT) as Font
	for size: int in [13, 14, 15, 16, 17]:
		pairs["%d/%d" % [wood.get_instance_id(), size]] = [wood, size]
	var holder := Control.new()
	holder.name = "GlyphWarmup"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.clip_contents = true
	holder.size = Vector2.ONE
	holder.modulate.a = 0.01
	add_child(holder)
	for entry: Array in pairs.values():
		var label := Label.new()
		label.text = "AÁÀÂÃBCÇDEÉÊFGHIÍJKLMNOÓÔÕPQRSTUÚVWXYZ aáàâãbcçdeéêfghiíjklmnoóôõpqrstuúvwxyz 0123456789 .,!?:;+-×%/()"
		label.add_theme_font_override("font", entry[0])
		label.add_theme_font_size_override("font_size", entry[1])
		holder.add_child(label)
	for i: int in 3:
		await get_tree().process_frame
	holder.queue_free()


func _on_tab_pressed(id: StringName) -> void:
	# Na chegada e antes do Mapa a barra só some no desenho: os botões invisíveis não podem levar para outra tela.
	if _arriving() or _tab_blockers.has("first_day"):
		for screen_id: StringName in _tabs:
			_tabs[screen_id].button_pressed = screen_id == _current_screen
		return
	# Passear junto: a barra de abas fica colada nos botões do jogo; um toque nela pergunta antes de sair.
	if is_instance_valid(LeashWalk.current) and LeashWalk.current.hold_tab():
		for screen_id: StringName in _tabs:
			_tabs[screen_id].button_pressed = screen_id == _current_screen
		return
	# A conversa no mapa fecha com qualquer aba; a do próprio lugar só fecha.
	if MissionTalk.current() != null:
		MissionTalk.close_current()
		if id == _current_screen:
			_tabs[id].button_pressed = true
			return
	if id == &"map" and _current_screen == &"map":
		%WorldsScreen.show_map()
	elif id == &"map":
		%WorldsScreen.close_map()
	show_screen(id)


func _on_world_requested(world_id: String, place: String) -> void:
	if PenScreen.current() != null:
		if PenScreen.current().answers(world_id, place):
			PenScreen.current().nudge()  # o Ir já trouxe até aqui: só mostra o que falta fazer
			return
		PenScreen.close_current(true)  # o mapa volta antes de alguém o procurar
	%WorldsScreen.enter(world_id, place)
	show_screen(&"map")


## Selo com o número de coisas prontas (missões e colheitas/produções) nas abas Missões e Mapa.
## Fica no canto de cima, à direita da almofada: centro do ícone + (22, −16).
func _build_tasks_badge() -> void:
	_tasks_badge = UiKit.badge(1, Palette.BASE)
	%TasksTab.add_child(_tasks_badge)
	_map_badge = UiKit.badge(1, Palette.BASE)
	_map_badge.name = "NpcMapBadge"
	%MapTab.add_child(_map_badge)
	_pet_dot = UiKit.dot()
	_pet_dot.name = "PetNewDot"
	%PetTab.add_child(_pet_dot)
	_bag_dot = UiKit.dot()
	_bag_dot.name = "BagGiftDot"
	%BagTab.add_child(_bag_dot)
	for pair: Array in [[&"tasks", _tasks_badge], [&"map", _map_badge], [&"pet", _pet_dot], [&"bag", _bag_dot]]:
		var tab: Button = _tabs[pair[0]]
		var face: NavTab = _faces[pair[0]]
		var badge: Label = pair[1]
		var place := func() -> void: badge.position = face.icon_center() + Vector2(30.0, -24.0) - badge.size / 2.0
		tab.resized.connect(place)
		badge.resized.connect(place)
		tab.toggled.connect(func(_pressed: bool) -> void: place.call())
		place.call()
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.autostart = true
	timer.timeout.connect(_badge_tick)
	add_child(timer)
	_refresh_tasks_badge()


## Selos das abas: recalculam a cada state_changed (coalescido, ver `_queue_guide`). O relógio de 1 s só refaz o que
## depende do tempo (plantas/estações prontas, rotinas, fotos); o número de missões prontas só muda com o estado
## e é conferido de novo a cada 5 s por segurança.
var _badge_ticks := 0
var _quests_ready := 0


func _badge_tick() -> void:
	_badge_ticks += 1
	_refresh_tasks_badge(_badge_ticks % 5 == 0)


func _refresh_tasks_badge(recount_quests := true) -> void:
	var perf := PerfRecorder.begin()
	_refresh_tasks_badge_inner(recount_quests)
	PerfRecorder.end("main.tasks_badge", perf)


## Um selo, um sentido, e nenhum na aba aberta:
##   Tiro      pontinho: ele quer algo lá (crescer, presente na mão, comidinha, volta do passeio) ou há foto nova para ver;
##   Mapa      número: quantas coisas prontas para pegar, somando os mundos;
##   Missões   número: quantos prêmios a um toque (os que esperam, a caixinha e o que já dá para entregar);
##   Mochila   pontinho: "Presentes para guardar" (algo que você ganhou ainda não coube).
func _refresh_tasks_badge_inner(recount_quests: bool) -> void:
	var collections := 0
	for count: int in GameState.world_ready_counts().values():
		collections += count
	_map_badge.text = str(collections)
	_map_badge.visible = collections > 0 and GameState.ato2_done()  # nada de número vermelho antes de a história apresentar a colheita
	if recount_quests:
		_quests_ready = GameState.ready_quest_count()
	var count := _quests_ready + GameState.ready_routine_count()
	_tasks_badge.text = str(count)
	_tasks_badge.visible = count > 0 and _current_screen != &"tasks"
	_pet_dot.visible = _current_screen != &"pet" and (MealUi.asking_period() != "" or not GameState.deliverable_gifts().is_empty() \
			or (GameState.photo_alerts_enabled() and AlbumScreen.has_new()) or GameState.grow_error() == "" \
			or GameState.walk_result_unseen())
	_bag_dot.visible = _current_screen != &"bag" and not GameState.economy.pending.is_empty()
	if _current_screen == &"map":
		_map_badge.visible = false


func _refresh_top_bar() -> void:
	var perf := PerfRecorder.begin()
	_hud.refresh()
	PerfRecorder.end("main.hud_refresh", perf)


## Aviso comum ("info"): vai para a central. Mantido para chamadores antigos.
func _show_toast(text: String) -> void:
	_notice.notify("info", text)


## Foto nova: só um aviso tocável (a primeira, a da chegada, é aberta pelo tutorial do Álbum). O selo do botão do
## Álbum continua; tocar no aviso abre a carta daquela foto.
func _queue_photo(id: String) -> void:
	if not GameState.photo_alerts_enabled(): return
	if not GameState.album_unlocked(): return  # a primeira é a da aula, dentro do Álbum
	if id not in _photo_queue: _photo_queue.append(id)
	# Sem texto: o selo do botão do Álbum pulsa (PetScreen) e a aba Tiro ganha um pontinho até a foto ser vista.
	_refresh_tasks_badge()
	if _pet_dot != null and _pet_dot.visible and not Motion.reduced:
		Motion.bounce(_pet_dot)


## Toque no aviso "Nova foto!": abre a carta daquela foto (fechada = revelação; já aberta = o Álbum).
func _open_photo(id: String) -> void:
	_photo_queue.erase(id)
	ActionTray.close_current(true)
	CookPanel.close_current(true)
	var sheet := get_node_or_null("Sheet")
	if sheet != null and sheet.call("is_open"): sheet.call("close")
	AlbumScreen.open(id)


## Atualização síncrona (testes e telas leem o selo logo após a ação); agora custa ~1 ms, não precisa de adiamento.
func _refresh_guide() -> void:
	var perf := PerfRecorder.begin()
	_refresh_guide_inner()
	PerfRecorder.end("main.refresh_guide", perf)


func _refresh_guide_inner() -> void:
	_refresh_tasks_badge()
	# Cada aba só aparece quando a história a apresenta (Ato 1: sem barra; Mapa no passo 5; Missões depois do
	# Filhotinho; Mochila na primeira colheita).
	var later := HomePace.holding()  # no começo, a aba nova espera ele terminar o que está curtindo
	for pair: Array in [[%MapTab, "tab_map"], [%TasksTab, "tab_tasks"], [%BagTab, "bag"]]:
		var tab := pair[0] as Control
		tab.visible = GameState.progress.feature_unlocked(str(pair[1])) and (tab.visible or not later)
	_sync_first_tabs()
	# O próximo passo (linha 2 do HUD) chama o olhar para a história; a aba Missões não pulsa mais.


## Item dado ao Tiro: a folha do item fecha (senão sobraria "Você não tem") e um aviso dourado agradece. Se a entrega
## completou o passo da história, quem comemora é a própria faixa, com o prêmio e o próximo pedido.
func _on_keepsake_given(item: String, advanced: bool) -> void:
	if GameState.inventory.count(item) == 0 and bool(get_node("Sheet").call("is_open")):
		Events.sheet_close_requested.emit()
	if not advanced:
		_notice.notify("gold", "%s: o Tiro adorou!" % Database.item_name(item), Database.item_icon(item))


## O Tiro voltou do passeio que fez sozinho: nada para o jogo. O pontinho na aba e o balão "Ver" esperam; longe da tela
## dele sai um aviso dourado, e tocar nele leva até lá.
func _walk_returned() -> void:
	_refresh_tasks_badge()
	if _current_screen != &"pet":
		_notice.notify("gold", "O Tiro voltou do passeio!", HomeUi.tex("tab_pet"), show_screen.bind(&"pet"))


## Dia completo: aviso com a patinha (toque abre a folha Hoje) e uma patinha voando até o potinho do HUD.
func _day_complete_notice() -> void:
	var paw := UiKit.ui_icon("find_paw")
	var pot := find_child("MealDay", true, false) as Control
	if pot == null or not pot.is_visible_in_tree() or Motion.reduced: return
	var fly := UiKit.icon(paw, 40)
	fly.name = "DayPawFly"
	fly.texture_filter = UiKit.filter_for(fly.texture)
	fly.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fly.z_index = 15
	add_child(fly)
	var from := Vector2(size.x / 2.0 - 20.0, notice_bottom(44.0) - 40.0)
	var to := pot.get_global_rect().get_center() - Vector2(20, 20)
	Motion.fly_arc(fly, from, to, 0.9).tween_callback(func() -> void:
		fly.queue_free()
		_pop_pot())


## Degrau de coragem: "O Tiro está Valente!" em dourado, com a medalha do degrau.
func _courage_notice(level: int) -> void:
	var text := str(Database.courage.get("level_notice", "O Tiro está {name}!")).replace("{name}", GameState.courage_name(level))
	_notice.notify("gold", text, CourageUi.art("courage", "courage_medal_%d" % level), Callable(), {"tag": "Coragem"})


## Prato que o crescimento pede, feito e ainda não provado: lembra e leva à roda da comida.
func _key_dish_notice(group_id: String) -> void:
	var group: Dictionary = Database.growth.key_groups[group_id]
	_notice.notify("gold", "Ele quer provar o prato com %s!" % str(group.name), GrowthUi.step_art({"type": "dish_key", "group": group_id}), func() -> void:
		ActionTray.close_current(true)
		CookPanel.close_current(true)
		Places.go({"screen": "pet", "care": "feed"}), {"tag": "Para crescer", "btn_text": "Dar"})


## Nível de cozinheiro: a habilidade que chegou, na faixa dourada; "Ver" mostra ela na cozinha.
func _chef_notice(level: int) -> void:
	var rows: Array = GameState.chef_levels()
	var skill: Dictionary = rows[clampi(level, 0, rows.size() - 1)].skill
	_notice.notify("gold", "Nova habilidade: %s!" % str(skill.name), KitchenSkills.skill_art(str(skill.id)), func() -> void:
		var kitchen := CookPanel.current() as KitchenPanel
		if kitchen != null:
			kitchen.go_skills(true)
			return
		ActionTray.close_current(true)
		CookPanel.close_current(true)
		RecipeBookUi.open_kitchen("skills"), {"tag": "Cozinheiro %d" % (level + 1), "btn_text": "Ver"})


## O Livro abriu: o aviso de título dá lugar à festa de lá.
func recipe_book_opened() -> void:
	_notice.drop("Título novo")


## Título novo num tipo de prato: a festa é no Livro. Com ele aberto, não precisa de aviso.
func _recipe_title_notice(type_id: String, level: int) -> void:
	# A cozinha ainda está mostrando o prato novo: o título espera a vez dele.
	await get_tree().process_frame
	while is_inside_tree() and CookPanel.current() is KitchenPanel and (CookPanel.current() as KitchenPanel).cooking():
		await get_tree().process_frame
	if RecipeBookPanel.current() != null:
		return
	_notice.notify("gold", "%s %s!" % [RecipeTitles.names()[level - 1], RecipeTitles.of(type_id).of], BookSpread.bowl_art(type_id, level),
		func() -> void: RecipeBookUi.open(type_id), {"tag": "Título novo", "btn_text": "Ver"})


func _on_moment_gained(pillar: String, _source: String) -> void:
	if not Database.growth.pillars.has(pillar): return
	var data: Dictionary = Database.growth.pillars[pillar]
	_notice.fly_to_avatar(UiKit.ui_icon(str(data.icon)))
