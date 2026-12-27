class_name WalksUi
extends RefCounted
## Entrada da folha "Passeios" (portão da Praça) e da entrada da Trilha. A tela vive em `WalkBox`
## (a caixa que sobe por cima da Praça); aqui ficam os pontos de entrada, o parceiro escolhido e a lista do que
## cada passeio pode trazer.
## Só monta; as regras ficam no `GameState`.

## "Chamar de volta" pede dois toques: vale até este instante (Unix).
static func _armed_until() -> float:
	return float(Engine.get_meta("walks_cancel_armed", 0.0))


static func _arm(value: float) -> void:
	Engine.set_meta("walks_cancel_armed", value)


# --- Entrada -------------------------------------------------------------------------------

## Caminho pedido pelo "Ir" de uma missão: vem primeiro na lista e leva o botão principal.
static var focus_route := ""


static func build() -> Control:
	GameState.note_screen_opened("walks")
	return WalkBox.make()


## Entrada da trilha (Praça): a mesma caixa, já na Trilha do Bosque, aberta ou bloqueada.
static func trail_panel() -> Control:
	return WalkBox.make("forest_trail")


## A caixa já aberta num caminho.
static func detail_board(route: String) -> Control:
	return WalkBox.make(route)


## A caixa já com o Diário de passeios aberto.
static func diary(route: String = "") -> Control:
	return WalkBox.make(route, true)


# --- Passeio em dupla (degrau 4) -------------------------------------------------------------

## Amigo escolhido para ir junto (só vale na sessão); "" = sozinhos. Some se deixou de ser parceiro possível.
static func chosen_buddy() -> String:
	var id := str(Engine.get_meta("leash_buddy", ""))
	return id if id != "" and id in GameState.leash_buddies() else ""


static func choose_buddy(id: String) -> void:
	Engine.set_meta("leash_buddy", id)
	Events.state_changed.emit()


# --- "Pode achar:" -------------------------------------------------------------------------

## Achados possíveis do caminho: materiais, o apetrecho raro e (se liberado) o lendário. `have` = já tem.
static func _finds(id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item: String in ProgressionUi.walk_materials(id):
		result.append({"kind": "material", "id": item, "name": Database.item_name(item), "icon": Database.item_icon(item), "have": GameState.progress.stat("walk_item:" + item) > 0})
	var rare := str(GameState.walk_def(id).get("loot", {}).get("rare", {}).get("collection", ""))
	if rare != "":
		result.append({"kind": "rare", "id": rare, "name": Database.item_name(rare), "icon": UiKit.ui_icon(str(Database.collections.get(rare, {}).get("icon", ""))), "have": GameState.progress.collection.has(rare)})
	var legendary: Dictionary = Database.walks.get("legendary", {})
	if not legendary.is_empty() and GameState.progress.feature_unlocked("legendary_walks") and GameState.requirement_error(legendary.get("requirements", {})) == "":
		var pick := ""
		var have := true
		for piece: String in legendary.get("collections", []):
			pick = piece
			if not GameState.progress.collection.has(piece):
				have = false
				break
		if pick != "":
			result.append({"kind": "legend", "id": pick, "name": Database.item_name(pick), "icon": UiKit.ui_icon(str(Database.collections.get(pick, {}).get("icon", ""))), "have": have})
	return result
