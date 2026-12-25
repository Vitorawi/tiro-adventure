class_name LessonGuide
extends TutorialGuide
## Duas lições guiadas curtas, com a Laís e a mãozinha, sem véu e sem "Pular":
##  - "growth": uma fala só no balãozinho quando o painel de crescimento abre pela primeira vez (passo `lais_growth`);
##    2,5 s depois a lição conclui sozinha. Some se o painel fechar antes (e volta na próxima abertura).
##  - "food": aula da comida (passo `week_story.json → food_lesson.quest`): 1 levar a papinha à boca → 2 "uma patinha!"
##    na faixa por 3,5 s, com a patinha voando ao rostinho → 3 (só do Filhotinho em diante) o painel Crescer na linha
##    das patinhas, por 4 s.
## As falas ficam em `week_story.json → food_lesson`. O passo salvo da aula é do `GameState` (`food_lesson_data`): fechar o
## jogo no meio retoma no mesmo toque. Nós: `LessonGuide`, `TutorialVeil` (só o contorno), `LessonHint`, `LessonPaw`.

const GROWTH_SECONDS := 2.5
const PAW_SECONDS := 3.5
const CARD_SECONDS := 4.0

static var current: LessonGuide

var main: Control
var kind := ""  ## "", "growth" ou "food"
var beat := 0
var _text := ""
var _target := Rect2()
var _elapsed := 0.0
var _retry := 0.0
var _left := 0.0  # quanto falta para a fala de leitura seguir sozinha (só conta com ela na tela)
var _paw: TextureRect


static func is_active() -> bool:
	return current != null and is_instance_valid(current) and current.kind != ""


func _ready() -> void:
	current = self
	name = "LessonGuide"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_focus(false)
	_build_hint("LessonHint")
	_build_hand(self)
	visibility_changed.connect(func() -> void:
		if not visible: _hush(main))
	hide()


func _exit_tree() -> void:
	if current == self:
		current = null


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= 0.05:
		_elapsed = 0.0
		_tick()
	if kind != "" and visible:
		_layout()
		if _left > 0.0:
			_left -= delta
			if _left <= 0.0:
				_after_reading()


# --- Máquina de passos -------------------------------------------------------------------------

func _tick() -> void:
	if kind == "food" and GameState.week.food_lesson:
		_stop()  # a aula foi encerrada por fora (ja vista): nao ha mais o que mostrar
		return
	if _blocked():
		hide()
		return
	match kind:
		"growth": _tick_growth()
		"food": _tick_food()
		_: _try_start()


func _blocked() -> bool:
	return is_instance_valid(main.get("_intro")) or bool(main.call("story_card_pending" if kind == "" else "card_waiting")) or CardViewer.is_open() \
		or AlbumTutorial.is_active() or CookTogether.current() != null \
		or TrickLesson.current() != null or is_instance_valid(YardPlay.current) or is_instance_valid(LeashWalk.current) or LakeGame.running()


func _try_start() -> void:
	var panel := main.find_child("GrowthPanel", true, false) as Control
	if panel != null and panel.is_visible_in_tree() and _growth_due():
		kind = "growth"
		_enter(1)
		return
	if GameState.food_lesson_running() or (GameState.food_lesson_startable() and _calm()):
		kind = "food"
		var saved := GameState.food_lesson_data()
		_enter(maxi(1, int(saved.get("step", 1))))


## Só começa a aula com a tela livre: sem folha, sem painel do fogão e sem avisos ou cartões na fila.
func _calm() -> bool:
	return not bool(main.get_node("Sheet").call("is_open")) and FramePanel.current() == null and BagPage.overlay() == null and CookPanel.current() == null and MissionTalk.current() == null and not bool(main.call("notice_blocked"))


func _growth_due() -> bool:
	return GameState.progress.stat("arrival_box") > 0 and GameState.quest_unlocked("lais_growth") \
		and not GameState.progress.claimed_quests.has("lais_growth") and not WeekTutorial.record("growth_lesson").get("done", false)


func _enter(next_beat: int) -> void:
	beat = next_beat
	_retry = 0.0
	_left = 0.0
	var story: Dictionary = Database.week_story.food_lesson
	if kind == "growth":
		_text = str(story.growth)
		_left = GROWTH_SECONDS
	else:
		GameState.set_food_lesson_step(beat)
		match beat:
			1:
				_text = str(story.feed)
				_retry = 0.45
				GameState.set_food_lesson_step(1, {"feed0": GameState.progress.stat("feed")} if not GameState.food_lesson_data().has("feed0") else {})
				_open_food_menu()
			2:
				_text = str(story.paw)
				_left = PAW_SECONDS
				GameState.grant_lesson_paw(_fed_item())
				_fly_paw()
			3:
				_text = str(story.grow)
				_retry = 0.8
				_left = CARD_SECONDS
				GrowthUi.open("days")
	_label.text = _text
	_reset_hand()
	_target = _target_rect()
	show()


## A fala de leitura acabou: a do crescimento conclui a lição; a da patinha vai à cartela; a da cartela termina a aula.
func _after_reading() -> void:
	if kind == "growth":
		WeekTutorial.finish("growth_lesson")
		GameState.note_growth_lesson()
		_stop()
	elif beat < 3 and _has_days_row():
		# A cartela só existe do Filhotinho em diante; antes, o painel é apresentado pela lição dele.
		_enter(3)
	else:
		_finish_food()


func _tick_growth() -> void:
	var panel := main.find_child("GrowthPanel", true, false) as Control
	if panel == null or not panel.is_visible_in_tree() or GameState.progress.claimed_quests.has("lais_growth"):
		_stop()  # o painel fechou: a lição some e volta quando ele abrir de novo
		return
	show()


func _tick_food() -> void:
	_retry -= 0.05
	match beat:
		1:
			var saved := GameState.food_lesson_data()
			if GameState.progress.stat("feed") > int(saved.get("feed0", GameState.progress.stat("feed"))):
				if HomePace.holding():
					hide()  # primeiro ele come tudo; a fala da patinha vem depois
				else:
					_enter(2)
				return
			if _retry <= 0.0:
				_retry = 0.8
				if not _menu_open():
					_open_food_menu()
				elif not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
					_keep_item_front()
		3:
			if _retry <= 0.0:
				_retry = 0.5
				if _sheet_has("GrowthPanel"):
					_reveal_paw_card()
				else:
					GrowthUi.open("days")  # fechou o painel sem querer: abre de novo na linha das patinhas
	show()


## O painel Crescer rola ate a cartela de patinhas (com 13 passos ela fica abaixo da dobra).
func _reveal_paw_card() -> void:
	var card := main.find_child("PawCard", true, false) as Control
	var scroll := main.find_child("FrameScroll", true, false) as ScrollContainer
	if card != null and scroll != null and card.is_visible_in_tree() and scroll.is_ancestor_of(card):
		scroll.ensure_control_visible(card)


## Volta ao repouso: nada na tela, esperando a próxima chance de começar.
func _stop() -> void:
	kind = ""
	beat = 0
	_left = 0.0
	hide()


func _finish_food() -> void:
	GameState.finish_food_lesson()
	WeekTutorial.finish("food")
	_stop()


# --- Textos ---------------------------------------------------------------------------------

## A refeição que ele comeu na aula (para o carimbo da cartela): a mais recente do registro de hoje.
func _fed_item() -> String:
	var record: Dictionary = GameState.week.day_record(int(GameState.meal_info().day))
	for period: String in Database.meals.periods:
		var entry: Dictionary = record.get(period, {})
		if bool(entry.get("on_time", false)) and str(entry.get("item", "")) != "":
			return str(entry.item)
	return "puppy_mash"


# --- Alvos e posição --------------------------------------------------------------------------

func _sheet_has(node_name: String) -> bool:
	var node := main.find_child(node_name, true, false) as Control
	return node != null and node.is_visible_in_tree()


func _pet() -> Control:
	return main.find_child("PetScreen", true, false) as Control


func _menu_open() -> bool:
	var pet := _pet()
	var care: Object = pet.get("_care") if pet != null else null
	return care != null and bool(care.call("food_open"))


func _open_food_menu() -> void:
	main.call("show_screen", &"pet")
	Events.sheet_close_requested.emit()
	var pet := _pet()
	var care: Object = pet.get("_care") if pet != null else null
	if care != null and not _menu_open():
		care.call("open_food_menu")


## O prato da aula tem de estar na frente (só o da frente sobe até a boca): a roda pode ter parado noutro.
func _keep_item_front() -> void:
	var wheel := main.find_child("FoodMenu", true, false)
	if wheel != null:
		wheel.call("reveal", GameState.food_lesson_item())


func _target_rect() -> Rect2:
	match kind:
		"growth": return _rect("GrowthSteps")
		"food":
			match beat:
				1:
					var item := _rect("Care_" + GameState.food_lesson_item())
					return item if item.has_area() else _rect("FoodPlate")  # sem o prato à vista, a placa da roda
				2: return _rect("MealDay")  # o disco da metade ganha o ✓ e a patinha voa dali ao rostinho
				3:
					var card := _rect("PawCard")  # a cartela (Patinhas 1/6) fica na linha das patinhas
					if card.has_area():
						return card
					var row := _rect("GrowthReq_days")
					return row if row.has_area() else _rect("GrowthSteps")
	return Rect2()


static func _has_days_row() -> bool:
	for req: Dictionary in GameState.growth_info().get("requirements", []):
		if str(req.get("id", "")) == "days":
			return true
	return false


func _rect(node_name: String) -> Rect2:
	for node: Node in main.find_children(node_name, "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or control.is_queued_for_deletion():
			continue
		var rect := control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)
		var parent := control.get_parent()
		while parent is Control and rect.has_area():
			if (parent as Control).clip_contents:
				rect = rect.intersection(parent.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, (parent as Control).size))
			parent = parent.get_parent()
		if rect.intersection(get_viewport_rect()).size.y >= 14.0:
			return rect.intersection(get_viewport_rect())
	return Rect2()


func _layout() -> void:
	_place_above_siblings()
	var screen := get_viewport_rect().size
	_target = _target_rect()
	var feeding := kind == "food" and beat == 1
	_layout_focus(Rect2() if feeding else _target, screen)  # o prato da roda não leva contorno
	if feeding and _target.has_area():
		var head: Rect2 = _pet().call("head_rect")
		_guide_hand(_target.get_center(), head.get_center() + Vector2(0, DragGhost.LIFT))
	else:
		_hand.rest()  # fala de leitura: não há gesto para mostrar
	if _strip_free(main):
		_hint.hide()
		_speak(_strip_of(main), str(Database.week_story.food_lesson.get("npc", "lais")), _text)
		return
	_hush(main)
	_hint.show()
	var width := minf(300.0, screen.x - 28.0)
	_hint.size.x = width
	var height := _hint.get_combined_minimum_size().y
	var top := Hud.HEIGHT + 4.0
	var limit := maxf(top, screen.y - height - 80.0)
	var y := _target.position.y - height - 14.0 if _target.has_area() else top
	if y < top:
		y = _target.end.y + 14.0 if _target.get_center().y < screen.y * 0.4 else top
	if main.get_node("Sheet").call("is_open"):
		var panel := main.get_node("Sheet").get_node("Panel") as Control
		y = minf(y, maxf(top, panel.get_global_rect().position.y - height - 8.0))
	_hint.position = Vector2((screen.x - width) * 0.5, clampf(y, top, limit))
	_hint.size = Vector2(width, height)
	# No painel de crescer a fala ocupa o lugar do botão ainda trancado, em vez de cobrir metade dele.
	var lock := _rect("LockHint") if kind == "growth" else Rect2()
	if lock.has_area():
		_hint.position = lock.position - Vector2(3.0, 3.0)
		_hint.size = lock.size + Vector2(6.0, 6.0)


# --- A patinha que voa ----------------------------------------------------------------------

func _fly_paw() -> void:
	if is_instance_valid(_paw):
		_paw.queue_free()
	_paw = UiKit.icon(UiKit.ui_icon("find_paw"), 56)
	_paw.name = "LessonPaw"
	add_child(_paw)
	var pet := _pet()
	var from := get_viewport_rect().size * 0.5
	if pet != null:
		from = (pet.call("head_rect") as Rect2).get_center()
	var avatar := _rect("HudAvatar")
	var to := avatar.get_center() if avatar.has_area() else Vector2(40, 40)
	var arrived := func() -> void:
		if is_instance_valid(_paw):
			_paw.queue_free()
		var hud := main.find_child("HudAvatar", true, false) as Control
		if hud != null:
			Motion.bounce(hud)
	if Motion.reduced:
		arrived.call()
		return
	Motion.fly_arc(_paw, from - Vector2(28, 28), to - Vector2(28, 28), 0.9).tween_callback(arrived)
