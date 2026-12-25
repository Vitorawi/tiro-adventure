class_name MealUi
extends RefCounted
## A comida do Tiro, de dia e de noite, em palavras (regra única em `docs/plans/alimentacao/README.md`): o estado de cada
## metade, quem está pedindo, os avisos. A tela é a `DayPage` (`open_today`); o comedouro `MealDay` do quarto é o `Feeder`.
## Toda a regra mora no GameState (`meal_*`, `store_meal`).


static func _periods() -> Array:
	return Database.meals.periods.keys()


## "sun" ou "moon": nome do ícone vetorial de cada metade.
static func period_icon(period: String) -> String:
	return "sun" if _periods().find(period) <= 0 else "moon"


## Dia do Tiro absoluto de hoje (o mesmo número de `week.stored[].day`).
static func _today_absolute() -> int:
	return GameState.week.started_day + int(GameState.meal_info().day) - 1


## Estado de uma metade do dia hoje.
static func period_state(period: String) -> String:
	var info := GameState.meal_info()
	var record: Dictionary = info.done.get(period, {})
	if bool(record.get("on_time", false)):
		return "done"
	for stored: Dictionary in GameState.stored_meals():
		if str(stored.period) == period and int(stored.day) == _today_absolute():
			return "stored"
	if str(info.period) == period:
		return "open"
	var order := _periods()
	if order.find(period) > order.find(str(info.period)):
		return "soon"
	return "closed"


## Há refeição pedindo agora (metade aberta, sem ✓ e a patinha ainda precisa dela)? Devolve a metade ou "".
static func asking_period() -> String:
	if GameState.dog.sleeping or GameState.walking() or not GameState.food_clock_on():  # o relógio já existe durante a aula
		return ""
	var info := GameState.meal_info()
	var period := str(info.period)
	if info.arrival and int(info.on_time) >= int(info.needed):
		return ""
	if period == "" or period_state(period) != "open":
		return ""
	return period


## Com a metade aberta já ✓, o que ele diz ao ser tocado ("Barriga cheia!"); vazio nos outros casos.
static func fed_text() -> String:
	if not GameState.food_lesson_done() or GameState.dog.sleeping or GameState.walking():
		return ""
	var period := str(GameState.meal_info().period)
	if period == "" or period_state(period) != "done":
		return ""
	return str(Database.week_routine.text.get("fed_" + period, ""))


static func period_name(period: String) -> String:
	return str(Database.meals.periods.get(period, {}).get("name", ""))


## "Comidinha do dia" / "Comidinha da noite" (com a primeira letra maiúscula).
static func meal_title(period: String) -> String:
	var meal := str(Database.meals.periods.get(period, {}).get("meal", ""))
	return meal.substr(0, 1).to_upper() + meal.substr(1)


## "a noite" · "amanhã de dia" · "amanhã à noite": para onde vai a comida guardada ("Guardar para ...").
static func target_phrase(target: Dictionary) -> String:
	if target.is_empty():
		return ""
	var tomorrow := int(target.get("week_day", 0)) > int(GameState.meal_info().day)
	var night := str(target.period) == str(_periods()[1])
	if not tomorrow:
		return "a noite" if night else "o dia"
	return "amanhã à noite" if night else "amanhã de dia"


## Quando uma refeição guardada será comida: "hoje à noite", "amanhã de dia"...
static func stored_when(entry: Dictionary) -> String:
	var tomorrow := int(entry.day) > _today_absolute()
	var night := str(entry.period) == str(_periods()[1])
	if tomorrow:
		return "amanhã à noite" if night else "amanhã de dia"
	return "hoje à noite" if night else "hoje de dia"


## A patinha deste dia acabou de sair COM O JOGO ABERTO? Devolve {day, arrival, from_bowl, hour, minute} para o cartão
## "Dia completo!", ou vazio. Vazio também durante a aula da comida (ela mostra a própria patinha) e para a patinha que se
## completou com o jogo fechado ou em segundo plano (a tigela comeu à 16h e o jogador abriu o app às 17h): essas o Bom dia
## conta. A diferença é a hora do ✓ que fechou o dia: ao vivo ela é de agora (a tigela come no tique de 1 s depois da virada).
static func live_paw(day: int) -> Dictionary:
	if not GameState.food_lesson_done() or GameState.food_lesson_running() or LessonGuide.is_active():
		return {}
	var record: Dictionary = GameState.week.day_record(day)
	var latest := {}
	var latest_period := ""
	for period: String in _periods():
		var entry: Dictionary = record.get(period, {})
		if bool(entry.get("on_time", false)) and (latest.is_empty() or float(entry.get("at", 0.0)) >= float(latest.at)):
			latest = entry
			latest_period = period
	if latest.is_empty() or str(latest.get("item", "")) == "lesson" or absf(GameState.week_now() - float(latest.at)) > 10.0:
		return {}
	var from_bowl := bool(latest.get("stored", false))
	return {"day": day, "arrival": GameState.is_arrival_day(day), "from_bowl": from_bowl, "period": latest_period,
		"hour": GameState.meal_window(latest_period).x if from_bowl else 0, "minute": 0}


## Aviso do ✓ ao vivo quando a outra metade ainda falta: "Comidinha do dia ✓ · A da noite é a partir das 16h" ou
## "Comidinha da noite ✓ · Amanhã cedo tem mais". Vazio: não foi ao vivo (tigela), a patinha saiu (o cartão "Dia completo!"
## cuida), a aula da comida está rodando (ela tem as falas) ou o relógio ainda não existe. Chamar depois do registro do dia.
static func counted_notice(period: String) -> String:
	if not GameState.food_lesson_done() or GameState.food_lesson_running() or LessonGuide.is_active():
		return ""
	var day := int(GameState.meal_info().day)
	var record: Dictionary = GameState.week.day_record(day)
	var entry: Dictionary = record.get(period, {})
	if not bool(entry.get("on_time", false)) or bool(entry.get("stored", false)) or bool(record.get("paw", false)):
		return ""
	return "%s feita" % meal_title(period)


## Abre a tela Dia e noite. A primeira vez (e a aula da história) vem com a Laís explicando.
static func open_today() -> void:
	GameState.note_screen_opened("meal_today")
	var page := DayPage.new()
	page.lesson = LessonGuide.day_lesson_due()
	FramePanel.open({"name": "TodayScreen", "page": page})


## Desenho do prato (registra o prato do motor antes de pedir a imagem); a papinha quando o item não existe mais.
static func dish_texture(item: String) -> Texture2D:
	Database.ensure_dish(item)
	var texture := QuestArt.item(item) if item != "" else null
	return texture if texture != null else QuestArt.item("puppy_mash")


## Dar comida: fecha a folha, vai para a tela do Tiro e abre a guia de comida (como o balão da comidinha).
static func give_food() -> void:
	Events.sheet_close_requested.emit()
	var tree := Engine.get_main_loop() as SceneTree
	var main := tree.root.find_child("Main", true, false)
	if main == null:
		return
	main.call("show_screen", &"pet")
	for node in main.find_children("*", "Control", true, false):
		if node.has_method("open_food_menu"):
			node.call_deferred("open_food_menu")
			return


## Quantas patinhas o Dentinhos pede (lido do requisito `well_fed_day` da próxima fase).
static func paws_needed() -> int:
	for row: Dictionary in GameState.growth_info().requirements:
		if str(row.get("counter", "")) == "well_fed_day":
			return maxi(1, int(row.need))
	return 6


## "3 h", "1 h 20 min", "8 min".
static func span_text(seconds: int) -> String:
	var minutes := ceili(float(seconds) / 60.0)
	var hours := minutes / 60
	minutes = minutes % 60
	if hours > 0:
		return "%d h" % hours if minutes == 0 else "%d h %d min" % [hours, minutes]
	return "%d min" % maxi(1, minutes)


static func offer_trick(offer: Dictionary, serve: Callable) -> void:
	var root := GameState.get_tree().root
	var host := root.get_node_or_null("Main")
	TrickLesson.offer_meal(host if host != null else root, offer, serve)
