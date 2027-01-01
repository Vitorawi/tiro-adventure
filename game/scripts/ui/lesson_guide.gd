class_name LessonGuide
extends TutorialGuide
## Quem chama as duas aulas grandes da história, com a Laís e a mãozinha, sem véu e sem "Pular":
##  - aula da comida (passo `week_story.json → food_lesson.quest`): 1 levar a papinha à boca; quando ele TERMINA de comer,
##    2 "toque nas tigelas dele" → a tela Dia e noite conta o resto (`DayPage`, no toque da pessoa);
##  - aula do crescimento: a própria `GrowthPage` conta, na primeira vez que abre (`growth_lesson_due` diz qual das
##    conversas: "first", "list", "tour" ou "check"). Depois de virar Filhotinho, a lista nova é apresentada sozinha.
## As falas ficam em `week_story.json`. O passo salvo da aula da comida é do `GameState` (`food_lesson_data`): fechar o jogo no
## meio retoma no mesmo toque. Nós: `LessonGuide`, `TutorialVeil` (só o contorno), `LessonHint`.

const LIST_SEEN := "ui:growth_list"
const SKIP_SEEN := "ui:star_skip"  ## já viu como as estrelas pulam um dia de comida

static var current: LessonGuide

var main: Control
var kind := ""  ## "" ou "food"
var beat := 0
var _text := ""
var _target := Rect2()
var _elapsed := 0.0
var _retry := 0.0
var _just_grew := false  # virou Filhotinho agora, com o jogo aberto: a lista nova é apresentada depois da festa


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
	Events.growth_requirement_done.connect(func(_phase: String, req_id: String) -> void:
		if not GrowthPage.fresh.has(req_id): GrowthPage.fresh.append(req_id))
	Events.grew.connect(func(phase: String) -> void: _just_grew = phase == "puppy")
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


# --- Aula do crescimento ----------------------------------------------------------------------

## Qual conversa a tela de crescimento tem para contar agora ("" = nenhuma).
static func growth_lesson_due() -> String:
	if GameState.progress.stat("arrival_box") == 0:
		return ""
	var step := GameState.progress.current_main_quest()
	if step == "lais_growth" and not WeekTutorial.record("growth_lesson").get("done", false):
		return "first"
	if step == "park_goal" and GameState.progress.stat("growth_tour") == 0:
		return "tour"
	if step == "park_check" and GameState.progress.stat("growth_check") == 0:
		return "check"
	if GameState.growth.phase == "puppy" and not GameState.progress.seen.has(LIST_SEEN):
		return "list"
	if not GameState.progress.seen.has(SKIP_SEEN) and GameState.star_paw_error() == "":
		return "skip"
	return ""


## A conversa acabou: cumpre o que ela cumpria.
static func growth_lesson_done(lesson: String) -> void:
	match lesson:
		"first":
			WeekTutorial.finish("growth_lesson")
			GameState.note_growth_lesson()
		"list":
			GameState.mark_seen([LIST_SEEN] as Array[String])
		"skip":
			GameState.mark_seen([SKIP_SEEN] as Array[String])
		"tour":
			WeekTutorial.finish("growth_tour")
			GameState.finish_growth_tour()
		"check":
			WeekTutorial.finish("growth_check")
			GameState.finish_growth_check()


## A lista nova vem logo depois da festa, antes do presente do capítulo: um assunto de cada vez. A faixa do alto espera
## recolhida (`main._row2_covered`).
static func list_coming() -> bool:
	return current != null and is_instance_valid(current) and current._just_grew and growth_lesson_due() == "list"


## Logo depois de virar Filhotinho a tela mostra quem é o próximo e o que falta, sem a pessoa ter de procurar. Quem fechou o
## jogo antes vê a mesma conversa quando abrir o Crescimento.
func _show_new_list() -> bool:
	if not list_coming() or bool(main.call("card_waiting")):
		return false
	var page := GrowthPage.current()
	if page != null:
		if not page.teaching(): page.teach("list")
		_just_grew = false
		return true
	if not _free():
		return false
	_just_grew = false
	GrowthUi.open()
	GrowthPage.current().leaves = true
	return true


# --- Máquina de passos -------------------------------------------------------------------------

func _tick() -> void:
	if kind == "food" and GameState.week.food_lesson:
		_stop()  # a aula foi encerrada por fora (já vista): não há mais o que mostrar
		return
	if _blocked():
		hide()
		return
	if kind == "food": _tick_food()
	else: _try_start()


func _blocked() -> bool:
	return is_instance_valid(main.get("_intro")) or bool(main.call("story_card_pending" if kind == "" and not list_coming() else "card_waiting")) or AlbumScreen.is_open() \
		or CookTogether.current() != null \
		or TrickLesson.current() != null or is_instance_valid(YardPlay.current) or is_instance_valid(LeashWalk.current) or LakeGame.running()


func _try_start() -> void:
	if GameState.food_lesson_running() or (GameState.food_lesson_startable() and _calm()):
		kind = "food"
		_enter(clampi(int(GameState.food_lesson_data().get("step", 1)), 1, 2))
		return
	_show_new_list()


## Só começa a aula com a tela livre: sem folha, sem painel do fogão e sem avisos ou cartões na fila.
func _calm() -> bool:
	return _free() and not bool(main.call("notice_blocked"))


func _free() -> bool:
	return not bool(main.get_node("Sheet").call("is_open")) and FramePanel.current() == null and NotebookScreen.current() == null and MarketStall.current() == null and BuyBalloon.current() == null and PlayBox.current() == null and WalkBox.current() == null and BagPage.overlay() == null and CookPanel.current() == null and MissionTalk.current() == null and PenScreen.current() == null


func _enter(next_beat: int) -> void:
	beat = next_beat
	_retry = 0.0
	var story: Dictionary = Database.week_story.food_lesson
	GameState.set_food_lesson_step(beat)
	if beat == 1:
		_text = str(story.feed)
		_retry = 0.45
		GameState.set_food_lesson_step(1, {"feed0": GameState.progress.stat("feed")} if not GameState.food_lesson_data().has("feed0") else {})
		_open_food_menu()
	else:
		_text = str(story.bowls)
	_label.text = _text
	_reset_hand()
	_target = _target_rect()
	show()


func _tick_food() -> void:
	_retry -= 0.05
	if beat == 1:
		if _fed():
			if PetAnimator.home_caring() or HomePace.holding(): hide()  # deixa ele comer sossegado; a conversa vem depois
			else: _enter(2)
			return
		if _retry <= 0.0:
			_retry = 0.8
			if not _menu_open():
				_open_food_menu()
			elif not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
				_keep_item_front()
	elif FramePanel.current() != null or not (_pet() as Control).is_visible_in_tree():
		hide()  # a tela Dia e noite está contando (ou a pessoa foi para outra aba)
		return
	show()


## O que a tela Dia e noite conta ao abrir: "first" (a aula da história), "again" (nunca viu) ou "" (nada).
static func day_lesson_due() -> String:
	if GameState.food_lesson_running():
		return "first" if _fed() else ""
	if GameState.progress.stat("arrival_box") > 0 and not WeekTutorial.record("meal_day").get("done", false):
		return "again"
	return ""


## A tela Dia e noite terminou de contar.
static func day_lesson_done() -> void:
	WeekTutorial.finish("meal_day")
	if GameState.food_lesson_running() and _fed():
		GameState.finish_food_lesson()
		WeekTutorial.finish("food")
		if current != null: current._stop()


## Na aula da comida: a papinha já foi dada?
static func _fed() -> bool:
	var fed := GameState.progress.stat("feed")
	return fed > int(GameState.food_lesson_data().get("feed0", fed))


## Volta ao repouso: nada na tela, esperando a próxima chance de começar.
func _stop() -> void:
	kind = ""
	beat = 0
	hide()


## A refeição que ele comeu na aula (para o carimbo da patinha): a mais recente do registro de hoje.
static func fed_item() -> String:
	var record: Dictionary = GameState.week.day_record(int(GameState.meal_info().day))
	for period: String in Database.meals.periods:
		var entry: Dictionary = record.get(period, {})
		if bool(entry.get("on_time", false)) and str(entry.get("item", "")) != "":
			return str(entry.item)
	return "puppy_mash"


# --- Alvos e posição --------------------------------------------------------------------------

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
	if beat == 2:
		return _rect("MealDay")
	var item := _rect("Care_" + GameState.food_lesson_item())
	return item if item.has_area() else _rect("FoodPlate")  # sem o prato à vista, a placa da roda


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
	_layout_focus(Rect2() if beat == 1 else _target, screen)  # o prato da roda não leva contorno
	if beat == 1 and _target.has_area():
		var head: Rect2 = _pet().call("head_rect")
		_guide_hand(_target.get_center(), head.get_center() + Vector2(0, DragGhost.LIFT))
	elif _target.has_area():
		_guide_hand(_target.get_center(), _target.get_center())
	else:
		_hand.rest()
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
	var y := _target.position.y - height - 14.0 if _target.has_area() else top
	if y < top:
		y = _target.end.y + 14.0 if _target.get_center().y < screen.y * 0.4 else top
	_hint.position = Vector2((screen.x - width) * 0.5, clampf(y, top, maxf(top, screen.y - height - 80.0)))
	_hint.size = Vector2(width, height)
