class_name WishUi
extends RefCounted
## Peças visuais do desejo do Tiro: o ícone e o destino do "Ir". Não há cartão: tocar no balão já resolve
## (`PetScreen._answer_wish`), e o `GameState` atende assim que a coisa é feita.


## Ícone do desejo: o campo "icon" (ação) ou o do item pedido.
static func icon(wish_id: String) -> Texture2D:
	var def := GameState.wish_now() if wish_id == GameState.wish_id() else GameState.wish_def(wish_id)
	if def.get("type", "") == "action" or def.has("taste"):
		return UiKit.ui_icon(str(def.get("icon", "tab_wishes")))
	return Database.item_icon(str(def.get("item", "")))


## Ícone do pilar que o desejo faz crescer (Corpo conta pela refeição).
static func pillar_icon(pillar: String) -> Texture2D:
	var data: Dictionary = Database.growth.pillars.get(pillar, {})
	return UiKit.ui_icon(str(data.get("icon", "heart"))) if not data.is_empty() else null


## O desejo leva para outro lugar (passeio, vovó, aula, montinho, comida que ainda precisa fazer)? O balão mostra "Ir".
static func needs_trip(def: Dictionary) -> bool:
	if GameState.wish_error() == "":
		return false  # já fez, ou a comida está na mão
	return go_target(def).has("world")


## Para onde o "Ir" leva: tela ("screen:pet"), Caderninho ("notebook:tricks"), o mundo que tem um montinho ("find"),
## lugar/personagem ("place:mundo:lugar") ou, para comida, a origem dela.
static func go_target(def: Dictionary) -> Dictionary:
	var go := str(def.get("go", ""))
	if go == "find":
		for world: String in GameState.finds.worlds:
			if GameState.dig_error(world) == "" and Places.world_error(world) == "":
				return {"world": world, "place": "find", "hint": "Montinho"}
		return {"world": "farm", "hint": "Sítio"}
	if go.begins_with("notebook:"):
		return {"notebook": go.trim_prefix("notebook:"), "hint": "Caderninho"}
	if go.begins_with("screen:"):
		return {"screen": go.trim_prefix("screen:")}
	if go.begins_with("place:"):
		var parts := go.split(":", true, 2)
		return {"world": parts[1], "place": parts[2], "hint": str(def.get("go_hint", "Passeio"))}
	if def.get("type", "") != "action":
		return {} if str(def.item) == "" else Places.goal_target({"type": "have", "key": str(def.item)})  # "" = qualquer comida
	return {"screen": "pet"}
