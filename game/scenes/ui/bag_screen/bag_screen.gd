extends Control
## A casca da aba Mochila: cria a `BagPage` na primeira vez que a aba aparece e a guarda. A `main` continua chamando
## `set_content_top()`, que aqui não tem o que fazer.

var _page: BagPage
var _want_item := ""
var _want_depot := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visibility_changed.connect(_build)
	_build()
	_warm.call_deferred()


## Os desenhos grandes chegam antes do primeiro toque na aba: a abertura não engasga.
func _warm() -> void:
	if _page != null:
		return
	var paths: Array[String] = [BagPage.ART + "room_soft.png", BagPage.ART + "rays.png"]
	for depot: String in BagModel.SKIN:
		paths.append_array([BagModel.DIR + "depot_%s.png" % depot, BagModel.DIR + "shelf_%s.png" % depot, BagModel.DIR + "icon_%s.png" % depot])
	for path: String in paths:
		if ResourceLoader.exists(path):
			ResourceLoader.load_threaded_request(path)


func _build() -> void:
	if _page != null or not is_visible_in_tree():
		return
	_page = BagPage.new()
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _want_depot != "":
		_page.show_depot(_want_depot)
	if _want_item != "":
		_page.show_item(_want_item)
	_want_depot = ""
	_want_item = ""
	add_child(_page)


## Abre com uma coisa na frente.
func show_item(id: String) -> void:
	if _page == null:
		_want_item = id
	else:
		_page.show_item(id)


## Abre num lugar: "fridge", "silo", "warehouse", "chest" ou "special".
func show_depot(depot: String) -> void:
	if _page == null:
		_want_depot = depot
	else:
		_page.show_depot(depot)


func set_content_top(_top: float) -> void:
	pass
