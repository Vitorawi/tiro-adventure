class_name TrickLesson
extends RefCounted
## Fachada dos truques com gesto: a Aula do Tiro, o Show, o truque pedido na hora da comida e a gorjeta da carroça abrem
## o jogo em tela cheia (`TrickGame`). O resto do projeto só conhece esta API.


## O jogo aberto (ou null). Tem `cancel()` e `tutorial_rect(id)`.
static func current() -> TrickGame:
	var game: Variant = TrickGame.current
	if is_instance_valid(game) and not (game as TrickGame).get("_closing"):
		return game
	return null


static func open(host: Node, id: String) -> void:
	if not Packs.has_all(["quintal"]):
		PackGate.open(["quintal"], func() -> void: TrickLesson.open(host, id))
		return
	var error := GameState.start_trick_lesson(id)
	if error != "":
		Events.toast_requested.emit(error)
		return
	var game := _make("TrickLesson", "lesson", id)
	game.setup(GameState.call("trick_lesson_plan"))
	_present(host, game)


static func offer_meal(host: Node, offer: Dictionary, serve: Callable) -> void:
	if not Packs.has_all(["quintal"]):
		# Desistir do download entrega a comida (ou o pedido) sem o truque, como o "Só dar".
		PackGate.open(["quintal"], func() -> void: TrickLesson.offer_meal(host, offer, serve), serve.bind({}))
		return
	var id := str(offer.id)
	var game := _make("CartTrick" if offer.has("order") else "MealTrick", "meal", id)
	game.meal = offer
	game.serve = serve
	game.setup(TrickPlay.plan("single", 1, randi() % 1000000000, {"trick": id}))
	_present(host, game)


static func open_show(host: Node, _length: int = 0) -> void:
	if not Packs.has_all(["quintal"]):
		PackGate.open(["quintal"], func() -> void: TrickLesson.open_show(host))
		return
	var offer: Dictionary = GameState.call("start_trick_show")
	if offer.has("error"):
		Events.toast_requested.emit(str(offer.error))
		return
	var game := _make("TrickShow", "show", "")
	game.setup(offer.plan)
	_present(host, game)


static func _make(node_name: String, mode: String, id: String) -> TrickGame:
	var game := TrickGame.new()
	game.name = node_name
	game.mode = mode
	game.trick_id = id
	return game


static func _present(host: Node, game: TrickGame) -> void:
	Events.sheet_close_requested.emit()
	host.add_child(game)
