class_name TrickUi
extends RefCounted
## Entradas dos truques: a caixa do palco (vovó, no Sítio) e a da Nina (na Praça), as duas na `PlayBox`; a aula, o show
## e o treino que elas abrem.

static func open() -> void:
	PlayBox.open("stage")


static func open_nina() -> void:
	PlayBox.open("nina")


static func lesson_target() -> Dictionary:
	return {"world": "farm", "place": "week_training"}


static func level_name(id: String) -> String:
	var level := GameState.trick_level(id)
	return str(Database.growth.trick_levels.names[level - 1]) if level > 0 else "Aprendendo"


static func _host() -> Node:
	var root := GameState.get_tree().root
	var main := root.get_node_or_null("Main")
	return main if main != null else root


static func start_lesson(id: String) -> void:
	TrickLesson.open(_host(), id)


static func start_show() -> void:
	TrickLesson.open_show(_host(), 0)


## Tocou no cartão da Nina: o que ele já sabe, ele mostra; o que falta, treina.
static func start(id: String) -> void:
	if bool(GameState.progress.tricks.get(id, false)):
		var problem := GameState.perform_trick(id)
		if problem != "":
			Events.toast_requested.emit(problem)
			return
		Events.sheet_close_requested.emit()
		Events.screen_requested.emit(&"pet")
		return
	var error := GameState.learn_trick_error(id)
	if error != "":
		Events.toast_requested.emit(error)
		return
	var scene: Control = load("res://scenes/ui/trick_training/trick_training.tscn").instantiate()
	scene.set("trick_id", id)
	Events.sheet_requested.emit(str(Database.progression.tricks[id].name), scene)
