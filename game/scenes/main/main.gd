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
@onready var _toast: PanelContainer = %Toast
@onready var _toast_text: Label = %ToastText
@onready var _toast_icon: TextureRect = %ToastIcon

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
var _row2_was_hidden := false
var _quest_reward: CanvasLayer
var _quest_rewards: Array[Dictionary] = []
const CARE_MAX_WAIT := 10000
var _care_since := -1
var _reward_not_before := 0
var _celebration: CanvasLayer
## Capítulo concluído nesta leva de missões (0 = nenhum); o anúncio sai uma vez, no fim do frame.
var _chapter_done: int = 0
var _announce_pending: bool = false
## Cartões modais esperando a vez (crescimento, bem-vindo de volta): um por vez, depois da introdução/comemorações.
var _modal_queue: Array[Callable] = []
var _dig_piece: Dictionary = {}  # pedaço de receita da cavada atual (vai junto no balão do achado)
var _welcome: CanvasLayer
var _walk_result: CanvasLayer
var _growth_ceremony: GrowthCeremony
var _growth_queued: Dictionary = {}
var _week_cards_queued: Dictionary = {}
var _intro: Node
var _left_at: float = 0.0


func _ready() -> void:
	# Rolagem por arrasto em qualquer lista (dedo sobre botões/cartões também rola).
	load("res://scripts/ui/drag_scroll.gd").call("install", self)
	_notice = Notice.new()
	add_child(_notice)
	_notice.setup(self, _hud, _toast, _toast_text, _toast_icon)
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
	_quest_reward = load("res://scenes/ui/quest_reward/quest_reward.tscn").instantiate()
	add_child(_quest_reward)
	add_child(CollectFx.new())
	_welcome = load("res://scenes/ui/welcome_back/welcome_back.tscn").instantiate()
	add_child(_welcome)
	_walk_result = load("res://scenes/ui/walk_result/walk_result.tscn").instantiate()
	add_child(_walk_result)
	_warm_glyphs.call_deferred()
	_growth_ceremony = load("res://scenes/ui/growth_ceremony/growth_ceremony.tscn").instantiate()
	add_child(_growth_ceremony)
	Events.grew.connect(func(_phase: String) -> void: _check_growth_ceremonies())
	Events.state_changed.connect(_check_growth_ceremonies)
	_growth_ceremony.closed.connect(_growth_unlocks)
	Events.walk_collected.connect(func(result: Dictionary) -> void:
		_queue_modal(func() -> void: _walk_result.show_result(result))
		_queue_modal(func() -> void: _announce()))
	# Voltou com o jogo fechado: o resultado já foi aplicado ao carregar; o cartão sai uma vez só da marca salva.
	if GameState.walk_result_unseen():
		var unseen := GameState.walk_result_view()
		_queue_modal(func() -> void: _walk_result.show_result(unseen))
		_queue_modal(func() -> void: _announce())
	Events.leash_walk_finished.connect(func(result: Dictionary) -> void:
		var view := WalkResult.leash_view(result)
		_queue_modal(func() -> void: _walk_result.show_result(view))
		_queue_modal(func() -> void: _announce()))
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
	# Marco de coleção: a festa espera a revelação fechar (`_flush_modals` não abre com a carta na tela).
	Events.album_milestone.connect(func(kind: String, key: String) -> void:
		_queue_modal(func() -> void: _celebration.show_album_milestone(kind, key)))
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
	# Achado do faro: um balão de madeira junto do montinho (`FindBubble`), sem tela cheia (mapa completo também).
	Events.find_discovered.connect(_on_find_discovered)
	# Pedaço de receita: aviso curto; o cartão só aparece quando a receita fica completa.
	# Antes do Livro de receitas abrir, os pedaços entram em silêncio. O pedaço que vem numa cavada com achado
	# novo entra no mesmo balão do achado (o sinal chega antes do achado, na mesma cavada).
	Events.recipe_piece_found.connect(func(id: String, count: int) -> void:
		if not GameState.recipe_book_open():
			return
		var total := maxi(1, (Database.recipe_book.secrets.get(id, {}).get("pieces", []) as Array).size())
		if count < total:
			_dig_piece = {"id": id, "count": count, "total": total}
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
	Events.quest_completed.connect(_on_quest_completed)
	Events.keepsake_given.connect(_on_keepsake_given)
	Events.chapter_completed.connect(_on_chapter_completed)
	Events.state_changed.connect(_refresh_guide)
	_gifts_known.assign(GameState.deliverable_gifts())  # o que já estava à espera ao abrir o jogo não vira cartão
	Events.state_changed.connect(_schedule_gift_check)
	_build_tasks_badge()
	_refresh_guide()
	Events.moment_gained.connect(_on_moment_gained)
	var row2_timer := Timer.new()
	row2_timer.wait_time = 0.2
	row2_timer.autostart = true
	row2_timer.timeout.connect(_check_row2)
	add_child(row2_timer)
	Events.sheet_requested.connect(func(_title: String, _content: Control) -> void: _check_row2.call_deferred())
	Events.sheet_close_requested.connect(func() -> void: _check_row2.call_deferred())
	Events.state_changed.connect(_refresh_top_bar)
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
	show_screen(&"pet")
	# Jogo novo: a Laís chega com o Tiro e apresenta a casa (uma vez só).
	if ArrivalScene.should_show():
		start_arrival()
	# Voltou depois de um tempo (ou abriu o jogo): presente do dia e o que ficou pronto.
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
	_finish_web_loading.call_deferred()


func _finish_web_loading() -> void:
	if not OS.has_feature("web"): return
	await RenderingServer.frame_post_draw
	JavaScriptBridge.eval("if (window.TiroLoading) window.TiroLoading.ready();", true)


## Ao ir para o segundo plano guarda a hora; ao voltar, mostra o cartão se passou tempo suficiente.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_left_at = GameState.now()
	elif (what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED) and _left_at > 0.0:
		var away := GameState.now() - _left_at
		_left_at = 0.0
		GameState.note_app_opened()
		_maybe_welcome(away)


func _maybe_welcome(away_seconds: float) -> void:
	if GameState.growth.pending_reveal == "" and away_seconds < float(Database.progression.settings.get("welcome_back_seconds", 300)):
		return
	_queue_modal(func() -> void:
		if WelcomeBack.has_content():
			_welcome.open())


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


## Depois da cerimônia de crescer: as novidades que ela segurou saem numa folha só.
func _growth_unlocks() -> void:
	# Dentinhos: as novidades esperam o cartão do capítulo 12 (uma tela só, sem "Novo!" colado na cerimônia).
	if GameState.growth.phase == "teething": return
	if GameState.new_unlocks().is_empty(): return
	_queue_modal(func() -> void:
		var keys: Array[String] = []
		keys.assign(GameState.new_unlocks())
		if keys.is_empty(): return
		_celebration.show_unlocks(keys)
		GameState.mark_seen(keys))


## Há cerimônia de crescer ainda não vista (pronta para abrir ou esperando o Tiro acordar).
func _growth_pending() -> bool:
	for phase: String in GameState.growth.ceremonies:
		if not bool(GameState.growth.ceremonies[phase].get("seen", false)):
			return true
	return false


func _week_card_waits_for_growth() -> bool:
	for phase: String in _growth_queued:
		var ceremony: Dictionary = GameState.growth.ceremonies.get(phase, {})
		if not ceremony.get("seen", true):
			return true
	return false


func _check_week_cards() -> void:
	if _week_card_waits_for_growth():
		return
	for candidate: Dictionary in GameState.week_card_candidates():
		var key := "%s:%d:%d" % [candidate.kind, candidate.civil, GameState.growth.taste_seed]
		if _week_cards_queued.has(key):
			continue
		# Menos telas: o Boa noite só abre cartão no dia da chegada (o que ensina a tigela); nos outros dias a noite
		# é registrada em silêncio (o desafio "Boa noite" continua contando).
		if str(candidate.kind) == "night" and not GameState.is_arrival_day(int(candidate.day)):
			GameState.take_week_card(candidate)
			continue
		_week_cards_queued[key] = true
		_queue_modal(func() -> void:
			_week_cards_queued.erase(key)
			if _week_card_waits_for_growth():
				return
			var report := GameState.take_week_card(candidate)
			if not report.is_empty():
				Events.sheet_close_requested.emit()
				_celebration.show_week_card(report))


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
	if _modal_queue.is_empty() or _announce_pending or _chapter_done > 0:
		return
	if Time.get_ticks_msec() < _reward_not_before: return
	if food_wheel_open or CardViewer.is_open() or _card_open():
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
	return _arriving() or _celebration.visible or _welcome.visible or _walk_result.visible or _growth_ceremony.visible or _quest_reward.visible or PackGate.current() != null


## Avisos esperam enquanto houver cartão aberto ou cartão na fila (mesma regra do `_flush_modals`).
## Há uma tela da história (prêmio do passo, capítulo, "Novo!") esperando para abrir ou aberta.
## As lições esperam por ela: primeiro a missão, depois o "Ir", e só então a explicação.
func story_card_pending() -> bool:
	return _card_open() or _announce_pending or _chapter_done > 0 or not _modal_queue.is_empty()


func notice_blocked() -> bool:
	return CookTogether.current() != null or TrickLesson.current() != null or is_instance_valid(YardPlay.current) or is_instance_valid(LeashWalk.current) or LakeGame.running() or _card_open() or not _modal_queue.is_empty() or _announce_pending or _chapter_done > 0


## O aviso sai na faixa do topo (aba Tiro livre) ou embaixo (outras abas, folha, painel, bandeja ou mini-cartão
## aberto). Com a roda de comidas a faixa aparece só para o aviso.
func notice_in_strip() -> bool:
	if _current_screen != &"pet" or not _hud.visible:
		return false
	for key: String in _row2_blockers:
		if key != "food_wheel":
			return false
	return not (get_node("Sheet") as Control).call("is_open") and ActionTray.current == null and SeedBox.current() == null \
		and PurchaseCard.current() == null and get_node_or_null("PopoverCatcher") == null


## Onde o aviso de baixo TERMINA (y): logo acima da barra de abas de madeira; com folha ou bandeja de estação presa embaixo,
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
	# O balão "Mais um canteiro" aberto também empurra o aviso para cima.
	for room: Node in get_tree().get_nodes_in_group("room_views"):
		if room is RoomView and room.is_visible_in_tree() and room.farm_hands() != null:
			limit = minf(limit, room.farm_hands().screen_top() - 6.0)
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
const HUD_COVER_KEYS: Array[String] = ["cook_panel", "recipe_book"]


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
	var shown := _tab_blockers.is_empty()
	_place_tab_bar()
	_tab_art.visible = shown


func tabs_hidden() -> bool:
	return not _tab_blockers.is_empty()


## Linha 2 do HUD: esconde por uma chave (a roleta, a barra da horta... pedem por aqui) ou pelos bloqueios
## automáticos de `_check_row2`.
## No Mapa a faixa só aparece quando uma lição fala: a pílula do mundo e os rostos descem enquanto isso.
func _sync_strip_room() -> void:
	%WorldsScreen.set_strip_room(_hud.next_step.visible and _current_screen == &"map")


func set_row2_blocker(key: String, on: bool) -> void:
	if on:
		_row2_blockers[key] = true
	else:
		_row2_blockers.erase(key)
	_check_row2()


## Sem pílula do próximo passo nem peça da tela, a linha 2 de Missões e Mochila fica vazia: recolhe e o conteúdo sobe.
func _row2_empty() -> bool:
	return _current_screen in [&"tasks", &"bag"] and not _hud.next_step.visible and not _hud.row2_right_used()


## Só a roda de comidas recolhe a linha 2: a lição ainda pode falar na faixa (o Tiro sobe, mas não chega nela).
func _only_food_wheel() -> bool:
	return _row2_blockers.size() == 1 and _row2_blockers.has("food_wheel") and not _card_open() \
		and not (get_node("Sheet") as Control).call("is_open")


## A linha 2 está recolhida (folha, seletor, bandeja, viagem, cartão, bloqueio por chave ou vazia).
func _row2_hidden() -> bool:
	return _row2_empty() or not _row2_blockers.is_empty() or _card_open() or (get_node("Sheet") as Control).call("is_open") \
		or ActionTray.current != null or SeedBox.current() != null or %WorldsScreen.is_traveling() \
		or (%WorldsScreen.is_visible_in_tree() and %WorldsScreen.is_map_open())


func _check_row2() -> void:
	var hidden := _row2_hidden()
	# Na chegada a linha 2 se recolhe, mas a Laís continua falando na faixa.
	_hud.next_step.voice_row = not hidden or _only_food_wheel() or _arriving()
	_hud.set_row2_shown(not hidden)
	if hidden != _row2_was_hidden:
		_row2_was_hidden = hidden
		_notice.retarget()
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
	_tab_art.z_index = 5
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
	if _tab_art == null or waiting == _tab_blockers.has("first_day"):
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
	bar.modulate.a = 0.0 if not _tab_blockers.is_empty() else clampf(1.0 - _buttons_down / 100.0, 0.0, 1.0)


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
	RecipeBookPanel.close_current(true)  # o Livro de receitas não fica por cima de outra tela
	NotebookPanel.close_current(true)  # nem o Caderninho
	FramePanel.close_current(true)
	# Aba que a história ainda não liberou: fica na tela do Tiro.
	if id != &"pet" and _tabs.has(id) and not (_tabs[id] as Control).visible:
		id = &"pet"
	_hud.set_row2_right(null)
	_current_screen = id
	# Na aba Tiro as peças flutuam: sem encaixar no pixel, senão andam aos saltos.
	get_viewport().snap_2d_transforms_to_pixel = id != &"pet"
	_hud.next_step.shown_on_screen = id == &"pet"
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
	if id == &"map" and _current_screen == &"map":
		%WorldsScreen.show_map()
	elif id == &"map":
		%WorldsScreen.close_map()
	show_screen(id)


func _on_world_requested(world_id: String, place: String) -> void:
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


func _refresh_tasks_badge_inner(recount_quests: bool) -> void:
	var collections := 0
	for count: int in GameState.world_ready_counts().values():
		collections += count
	_map_badge.text = str(collections)
	_map_badge.visible = collections > 0
	if recount_quests:
		_quests_ready = GameState.ready_quest_count()
	var count := _quests_ready + GameState.ready_routine_count()
	_tasks_badge.text = str(count)
	_tasks_badge.visible = count > 0
	# Bolinha na aba Tiro: ele quer algo lá (comidinha, presente, crescer) ou há foto nova.
	_pet_dot.visible = _current_screen != &"pet" and (MealUi.asking_period() != "" or not GameState.deliverable_gifts().is_empty() \
			or (GameState.photo_alerts_enabled() and AlbumScreen.has_new()))
	_bag_dot.visible = not GameState.economy.pending.is_empty()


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
	if id == AlbumTutorial.PHOTO and not GameState.album_tutorial_done(): return  # quem abre é o tutorial do Álbum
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
	RecipeBookPanel.close_current(true)
	NotebookPanel.close_current(true)
	FramePanel.close_current(true)
	var sheet := get_node_or_null("Sheet")
	if sheet != null and sheet.call("is_open"): sheet.call("close")
	if GameState.photo_sealed(id) > 0: CardReveal.open(id, {"host": self})
	else: AlbumScreen.open()


## Atualização síncrona (testes e telas leem o selo logo após a ação); agora custa ~1 ms, não precisa de adiamento.
func _refresh_guide() -> void:
	var perf := PerfRecorder.begin()
	_refresh_guide_inner()
	PerfRecorder.end("main.refresh_guide", perf)


func _refresh_guide_inner() -> void:
	_refresh_tasks_badge()
	# Cada aba só aparece quando a história a apresenta (Ato 1: sem barra; Mapa no passo 5; Missões depois do
	# Filhotinho; Mochila na primeira colheita).
	%MapTab.visible = GameState.progress.feature_unlocked("tab_map")
	%TasksTab.visible = GameState.progress.feature_unlocked("tab_tasks")
	%BagTab.visible = GameState.progress.feature_unlocked("bag")
	_sync_first_tabs()
	# O próximo passo (linha 2 do HUD) chama o olhar para a história; a aba Missões não pulsa mais.


func _on_quest_completed(id: String) -> void:
	var quest: Dictionary = Database.quests[id]
	_reward_not_before = Time.get_ticks_msec() + (0 if Motion.reduced else int(Motion.FLY * 1000))
	if not quest.get("claim_sheet", true):
		pass  # passo de transição entregue sozinho e sem aviso: a história segue direto (ex.: a vovó já se apresenta)
	elif quest.get("kind", "") == "main":
		_quest_rewards.append({"id": id, "next": GameState.progress.current_main_quest()})
	else:
		# Marco de personagem que também é passo da história (`shared_with`): o aviso "Passo concluído" sai igual.
		for main_id: String in Database.quests:
			var main_quest: Dictionary = Database.quests[main_id]
			if main_quest.get("kind", "") == "main" and str(main_quest.get("shared_with", "")) == id and GameState.progress.claimed_quests.has(main_id):
				_quest_rewards.append({"id": main_id, "next": GameState.progress.current_main_quest()})
				break
		for item: String in quest.get("rewards", {}).get("items", {}):
			if Database.items.get(item, {}).get("category", "") == "keepsake":
				_gifts_carded.append(item)  # o cartão do presente já cuida do "Dar ao Tiro": a checagem não repete
				_queue_modal(_celebration.show_gift.bind(item, str(quest.get("npc", ""))))
	_schedule_announce()


## Itens que o crescimento pede e já estão na mão: quando UM chega (colhido da bancada, prêmio...), abre o cartão com
## "Dar ao Tiro". Chegou junto com cerimônia de crescimento, fim de capítulo ou passo concluído: sem cartão
## (o botão "Dar" da tela do Tiro já o mostra), para não empilhar telas.
var _gifts_known: Array[String] = []
var _gifts_carded: Array[String] = []
var _gift_check_pending := false


func _schedule_gift_check() -> void:
	if _gift_check_pending: return
	_gift_check_pending = true
	_check_gifts.call_deferred()


func _check_gifts() -> void:
	_gift_check_pending = false
	var now: Array[String] = GameState.deliverable_gifts()
	var busy := _growth_pending() or _chapter_done > 0 or not _quest_rewards.is_empty()
	for item: String in now:
		if item in _gifts_known: continue
		if item in _gifts_carded:
			_gifts_carded.erase(item)
		elif not busy:
			_queue_modal(_gift_card.bind(item))
	_gifts_known = now


func _gift_card(item: String) -> void:
	if GameState.deliverable_gifts().has(item):  # ainda vale: pode ter sido dado enquanto o cartão esperava na fila
		_celebration.show_for_tiro(item)

## Tira o aviso "Passo concluído" de um passo (o painel de crescimento entrega e cresce no mesmo toque).
func drop_quest_reward(id: String) -> void:
	for index in range(_quest_rewards.size() - 1, -1, -1):
		if str(_quest_rewards[index].id) == id:
			_quest_rewards.remove_at(index)

## Item dado ao Tiro: a folha do item fecha (senão sobraria "Você não tem"). Se a entrega fez a história andar para uma
## caminhada (a coleira), o cartão já convida e o "Ir" dele começa na hora, sem voltar à tela principal.
func _on_keepsake_given(item: String, advanced: bool) -> void:
	var next := GameState.progress.displayed_main_quest()
	if advanced and next != "" and Places.quest_target(next).has("leash"):
		_close_for_card()
		_queue_modal(_celebration.show_given.bind(item, next))
	else:
		if GameState.inventory.count(item) == 0 and bool(get_node("Sheet").call("is_open")):
			Events.sheet_close_requested.emit()
		_notice.notify("gold", "%s: o Tiro adorou!" % Database.item_name(item), Database.item_icon(item))


func _on_chapter_completed(index: int) -> void:
	_chapter_done = index
	_schedule_announce()


func _schedule_announce() -> void:
	if not _announce_pending:
		_announce_pending = true
		_announce.call_deferred()


## Fim do quadro da história. Tela grande só para marco (crescer e fim de capítulo); o resto é aviso leve:
## - capítulo: cartão com as novidades, SALVO quando termina junto com um crescimento (só a cerimônia; as novidades
##   saem depois dela, numa folha só);
## - novidades sem capítulo: UMA folha "Novo!" com todas;
## - só passo concluído: aviso "Passo concluído ✓" (um por quadro) e um pulinho na pílula do próximo passo.
func _announce() -> void:
	_announce_pending = false
	var unlocks: Array[String] = []
	unlocks.assign(GameState.new_unlocks())
	var chapter := _chapter_done
	_chapter_done = 0
	var steps := _quest_rewards.duplicate()
	_quest_rewards.clear()
	var growth_waits := _growth_pending()
	var praca := GameState.growth.phase_index() >= GameState.growth.phase_index("teething")
	var growth_step := false
	for entry: Dictionary in steps:
		for goal: Dictionary in Database.quests[str(entry.id)].get("goals", []):
			if goal.get("type", "") == "growth": growth_step = true
	if chapter > 0 or not steps.is_empty():
		# O cartão de origem não deve reaparecer depois de pegar o prêmio nem de "Ir".
		for catcher: Node in find_children("PopoverCatcher", "Control", true, false):
			(catcher as Control).hide()
			catcher.queue_free()
	var modal := false
	if growth_waits:
		pass  # a cerimônia vem primeiro; as novidades ficam para depois dela (`_growth_unlocks`)
	elif chapter > 0 and not growth_step:
		modal = true
		_close_for_card()
		# Do Dentinhos em diante o cartão do capítulo é o ÚNICO lugar das novidades, e só com as que o jogador ainda não usou.
		var shown: Array[String] = GameState.chapter_unlock_list(unlocks) if praca else unlocks
		_queue_modal(func() -> void:
			Events.sheet_close_requested.emit()
			_celebration.show_chapter(chapter, shown))
	elif not unlocks.is_empty() and not praca:
		modal = true
		_close_for_card()
		_queue_modal(func() -> void:
			Events.sheet_close_requested.emit()
			_celebration.show_unlocks(unlocks))
	if not growth_waits and not unlocks.is_empty() and (not praca or (chapter > 0 and not growth_step)): GameState.mark_seen(unlocks)
	if not modal and not growth_waits and not steps.is_empty():
		_hud.next_step.flash_done()
		_pulse_next_step()


func _close_for_card() -> void:
	ActionTray.close_current(true)
	CookPanel.close_current(true)
	Events.sheet_close_requested.emit()


## Pulinho na pílula do próximo passo (linha 2 do HUD): chama o olhar para o que vem agora.
func _pulse_next_step() -> void:
	var step := _hud.next_step
	if Motion.reduced or step == null or not step.is_visible_in_tree(): return
	step.pivot_offset = step.size / 2.0
	var tween := step.create_tween()
	tween.tween_property(step, "scale", Vector2(1.08, 1.08), 0.12).set_trans(Tween.TRANS_SINE)
	tween.tween_property(step, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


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


## Degrau de coragem: "O Tiro está Valente!" em dourado; o ícone do aviso é o do Tiro (medalhão na etapa 09).
func _courage_notice(level: int) -> void:
	var text := str(Database.courage.get("level_notice", "O Tiro está {name}!")).replace("{name}", GameState.courage_name(level))
	_notice.notify("gold", text, UiKit.ui_icon("tab_pet"))


## Nível de cozinheiro: aviso com o ícone da habilidade; tocar abre o Livro de receitas.
func _chef_notice(level: int) -> void:
	var rows: Array = GameState.chef_levels()
	var skill: Dictionary = rows[clampi(level, 0, rows.size() - 1)].skill
	_notice.notify("gold", "Cozinheiro nível %d: %s!" % [level, str(skill.name)], UiKit.ui_icon(str(skill.icon)), func() -> void:
		ActionTray.close_current(true)
		CookPanel.close_current(true)
		PetNotebook.open("recipes"))

func _on_moment_gained(pillar: String, _source: String) -> void:
	if not Database.growth.pillars.has(pillar): return
	var data: Dictionary = Database.growth.pillars[pillar]
	_notice.fly_to_avatar(UiKit.ui_icon(str(data.icon)))
