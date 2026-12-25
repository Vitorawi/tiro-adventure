extends RefCounted
## Conversa com alguém no mapa (`MissionTalk`) nos testes: abre, passa as falas e devolve o que está no balão.
## Uso: `const Talk := preload("res://tests/helpers/talk.gd")`.


static func current() -> Control:
	return (load("res://scripts/ui/mission_talk.gd") as GDScript).call("current")


static func open(npc: String) -> Control:
	(load("res://scripts/ui/places.gd") as GDScript).call("open_npc", npc)
	return current()


static func close() -> void:
	(load("res://scripts/ui/mission_talk.gd") as GDScript).call("close_current")


static func content() -> Dictionary:
	var talk := current()
	return {} if talk == null else talk.get("_content")


## Está contando alguma coisa (apresentação, pista ou a fala de um pedido)?
static func telling() -> bool:
	return bool(content().get("chat", false)) and str(content().get("key", "")) != "greet"


## Passa todas as falas, como quem toca na seta. Devolve o que foi dito, em ordem.
static func through(limit: int = 20) -> Array[String]:
	var said: Array[String] = []
	for i in limit:
		if current() == null or not telling():
			break
		said.append(str(content().text))
		current().call("_on_more")
		if current() != null and bool(current().get("_queued")):
			current().call("_flush")  # o fim da fala de um pedido redesenha no fim do quadro
	return said


## Toca no botão do balão ("go", "give", "claim"). Falso = não há botão desses à vista.
static func press(kind: String) -> bool:
	if str(content().get("btn", "")) != kind:
		return false
	current().set("_lock", 0)
	current().call("_on_action", kind)
	return true
