class_name WeekStoryUi
extends RefCounted


static func open_farewell() -> void:
	var body := SheetBuilder.LiveBox.new(_farewell)
	body.name = "WeekFarewell"
	body.set_meta("tick_refresh", false)
	Events.sheet_requested.emit("Almoço de despedida", SheetBuilder._wood_sheet(body))


static func _farewell(box: VBoxContainer) -> void:
	var config: Dictionary = Database.week_story.farewell
	if GameState.week_farewell_complete():
		var photo := PhotoCard.make(str(config.photo), 145)
		photo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(photo)
		box.add_child(_line("A foto de grupo já está no Álbum. Agora veja o que falta para crescer."))
		box.add_child(StepCardUi.go_button("Para crescer", func() -> void:
			Places.go({"growth": true})))
		return
	box.add_child(_line("Prepare uma refeição para cada lugar à mesa."))
	var items: Array[String] = []
	for id: String in GameState.inventory.counts:
		if GameState.is_meal_item(id) and GameState.inventory.count(id) > 0:
			items.append(id)
	items.sort_custom(func(a: String, b: String) -> bool: return Database.item_name(a) < Database.item_name(b))
	for role: String in config.roles:
		var seat := StepCardUi.inner_card(box, "Farewell_" + role)
		var present := str(GameState.week.farewell.get(role, ""))
		seat.add_child(StepCardUi.wood(str(config.roles[role]), 20))
		if present != "":
			seat.add_child(_line("Servido · " + Database.item_name(present)))
			continue
		if items.is_empty():
			seat.add_child(_line("Falta preparar um prato."))
			continue
		var choice := OptionButton.new()
		choice.fit_to_longest_item = false
		choice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		choice.custom_minimum_size.y = 44
		for id: String in items:
			choice.add_item("%s ×%d" % [Database.item_name(id), GameState.inventory.count(id)])
			choice.set_item_metadata(choice.item_count - 1, id)
		seat.add_child(choice)
		var serve := StepCardUi.go_button("Servir", func() -> void:
			var error := GameState.serve_week_farewell(role, str(choice.get_selected_metadata()))
			if error != "":
				Events.toast_requested.emit(error)
)
		serve.name = "Serve_" + role
		seat.add_child(serve)
	box.add_child(StepCardUi.go_button("Ir ao fogão", func() -> void:
		Places.go({"world": "house", "place": "stove"})))


static func _line(value: String, px: int = 16) -> Label:
	var label := StepCardUi.wood(value, px)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label
