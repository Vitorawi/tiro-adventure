extends Control
## A casca da aba Missões: cria a `MissionPage` na primeira vez que a aba aparece e a guarda. A `main` continua
## chamando `sync_hud()` e `set_content_top()`, que aqui não têm o que fazer.

var _page: MissionPage
var _want_npc := ""
var _want_key := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visibility_changed.connect(_build)
	_build()
	_warm.call_deferred()


## Os desenhos grandes chegam antes do primeiro toque na aba: a abertura não engasga.
func _warm() -> void:
	if _page != null:
		return
	var paths: Array[String] = [MissionPage.ART + "room_soft.png", MissionPage.ART + "rays.png"]
	for npc: String in QuestBoard.people():
		paths.append_array([MissionPage.ART + "person_%s.png" % npc, MissionPage.ART + "face_%s.png" % npc])
	for path: String in paths:
		if ResourceLoader.exists(path):
			ResourceLoader.load_threaded_request(path)


func _build() -> void:
	if _page != null or not is_visible_in_tree():
		return
	_page = MissionPage.new()
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _want_npc != "":
		_page.show_person(_want_npc)
	if _want_key != "":
		_page.show_request(_want_key)
	_want_npc = ""
	_want_key = ""
	add_child(_page)


## Abre no pedido da frente de uma pessoa.
func choose_character(npc: String) -> void:
	if _page == null:
		_want_npc = npc
	else:
		_page.show_person(npc)


## Abre num pedido: chave do `QuestBoard` ou "prizes". A faixa do alto usa.
func show_request(key: String) -> void:
	if _page == null:
		_want_key = key
	else:
		_page.show_request(key)


func sync_hud() -> void:
	pass


func set_content_top(_top: float) -> void:
	pass
