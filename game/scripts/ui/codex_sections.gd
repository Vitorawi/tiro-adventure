class_name CodexSections
extends RefCounted
## Ajudas de consulta que várias telas usam: a figura de um item, a ficha dele e o livro dos peixes. O Caderninho é a
## `NotebookScreen`.


static func item_icon(id: String) -> Texture2D:
	var food := StationWood.food_texture(id)
	return food if food != null else Database.item_icon(id)


static func open_item(id: String) -> void:
	if Database.collections.has(id):
		Events.sheet_requested.emit("Coleção", ProgressionUi.collection_panel())
		return
	Events.sheet_requested.emit(Database.item_name(id), SheetBuilder.item_detail(id))


## Vara que pega o peixe: a primeira (em ordem de tier) que aceita a isca dele.
static func fish_rod(fish_id: String) -> String:
	var bait := str(Database.fishing.fish[fish_id].bait)
	for rod: String in Database.fishing.rods:
		if bait in Database.fishing.rods[rod].get("baits", []):
			return rod
	return ""


static func fish_cm(value: float) -> String:
	return ("%.1f cm" % value).replace(".", ",")


## Abre o almanaque (por cima do jogo); com o id, já na página do peixe.
static func fish_open(id: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	FishAlmanac.open(tree.root.get_node_or_null("Main"), id)
