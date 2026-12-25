extends Control
## A casca da aba Mochila: cria a `BagPage` na primeira vez que a aba aparece e a guarda. A `main` continua chamando
## `set_content_top()`, que aqui não tem o que fazer.

var _page: BagPage
var _want_item := ""
var _want_depot := ""
var _warmer: Timer
var _paths: Array[String] = []
var _kept: Array[Texture2D] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visibility_changed.connect(_build)
	_build()
	if _page == null:
		_warmer = Timer.new()
		_warmer.wait_time = 0.25
		_warmer.timeout.connect(_warm_one)
		add_child(_warmer)
		_warmer.start(4.0)


## Os desenhos pequenos da primeira página chegam antes do primeiro toque na aba, um por vez: a abertura não engasga.
func _warm_one() -> void:
	_warmer.start(0.25)
	var tab := get_tree().root.find_child("BagTab", true, false) as Control if _paths.is_empty() else null
	if _paths.is_empty():
		if tab == null or not tab.is_visible_in_tree():
			_warmer.start(3.0)  # sem a aba (ou dentro de um jogo), nada a trazer ainda
			return
		_paths = [BagPage.ART + "room_soft.png", BagPage.ART + "rays.png"]
		for depot: String in BagModel.SKIN:
			_paths.append(BagModel.DIR + "icon_%s.png" % depot)
		for id: String in BagModel.items(BagModel.depots()[0]).slice(0, 9):
			_paths.append("item:" + id)
	var next := _paths[_kept.size()]
	_kept.append(BagModel.picture(next.trim_prefix("item:")) if next.begins_with("item:") else load(next) as Texture2D)
	if _kept.size() >= _paths.size():
		_warmer.stop()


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
	if _warmer != null:
		_warmer.stop()
	_kept.clear()  # a página já segura os dela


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
