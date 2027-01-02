class_name BuyShop
extends BuyBalloon
## Uma loja no balão de compra (hoje, o pet shop): o Tiro fica no meio e prova a roupa da vez; o que não é roupa aparece
## ao lado dele. As setas trocam de produto sem fechar nada e, comprado, a loja continua aberta.

const DOG_PX := 210
const ITEM_PX := 92.0
const AGAIN := 700.0       # da compra até o balão voltar a falar

var shop := ""
var _tiro: Control
var _tiro_y := 0.0  # onde ele pisa
var _moves: PetAnimator


## Null sem a casca do jogo ou com a loja fechada.
static func open_shop(shop_id: String) -> BuyShop:
	var offers := BuyInfo.shop_offers(shop_id)
	var main := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Main") as Control
	if main == null or offers.is_empty() or GameState.shop_error(shop_id) != "":
		return null
	var view := BuyShop.new()
	view.shop = shop_id
	view._enter(main, _first(offers))
	return view


## Abre no primeiro que ainda não é seu.
static func _first(offers: Array[String]) -> String:
	for offer_id: String in offers:
		if BuyInfo.of(offer_id).state != "owned":
			return offer_id
	return offers[0]


func _offers() -> Array[String]:
	return BuyInfo.shop_offers(shop)


func _can_turn(_id: String) -> bool:
	return false


func _pick_mode(_id: String) -> String:
	return "stage"


func _show_stage() -> void:
	_tiro = PetAnimator.portrait(DOG_PX)
	_tiro.name = "ShopTiro"
	_tiro.size = _tiro.custom_minimum_size
	for child: Node in _tiro.get_children():
		if child is PetAnimator:
			_moves = child
	_moves.set_sleeping(false)
	_stage.add_child(_tiro)
	super()
	_tiro.position = Vector2((_view().x - _tiro.size.x) / 2.0, balloon.position.y + 10.0 - _tiro.size.y)
	_tiro_y = _tiro.position.y
	_tiro.pivot_offset = Vector2(_tiro.size.x / 2.0, _tiro.size.y)
	_piece.size = Vector2(ITEM_PX, ITEM_PX)
	_piece.pivot_offset = Vector2(ITEM_PX / 2.0, ITEM_PX)
	_piece.position = Vector2(_view().x / 2.0 + 62.0, balloon.position.y + 2.0 - ITEM_PX)
	_soft.position.y = minf(_soft.position.y, _tiro.position.y - 60.0)
	_soft.size.y = _view().y - _soft.position.y
	_dress()
	_grow(_tiro, &"tiro", 110.0)


func _stage_art() -> Texture2D:
	if offer.begins_with("pack:"):
		return QuestArt.item(str(GameState.shop_pack(offer.trim_prefix("pack:")).items.keys()[0]))
	return Database.item_icon(offer.trim_prefix("wear:")) if offer.begins_with("wear:") else super()


## Veste a roupa da vez no Tiro ou põe o produto do lado.
func _dress() -> void:
	var worn := {}
	if offer.begins_with("wear:") and not (info.state == "owned" and info.use.btn_text == "Vestir"):
		var id := offer.trim_prefix("wear:")
		worn[str(Database.collections[id].slot)] = id
	_moves.try_on = worn
	_piece.visible = not offer.begins_with("wear:")
	if _piece.visible:
		_piece.texture = _stage_art()
		_piece.texture_filter = UiKit.filter_for(_piece.texture)
		_grow(_piece, &"piece", 60.0)


func _change_piece() -> void:
	_dress()
	_spring()


func _on_action(kind: String) -> void:
	if closing or paid:
		return
	if kind != "give" or info.state != "owned":
		super(kind)
		return
	var id := offer.trim_prefix("wear:")
	var slot := str(Database.collections[id].slot)
	Haptics.success()
	if GameState.progress.equipped.get(slot, "") == id:
		GameState.unequip(slot)
	else:
		GameState.equip(id)
		_moves.play_lesson_pose(&"wag_excited")
	_spring()
	_refresh()
	_dress()


func _goal() -> Vector2:
	return (_piece if _piece.visible else _tiro).get_global_rect().get_center()


func _nudge() -> void:
	if _piece.visible:
		super()
	else:
		_spring(5.0)


## Pulinho do Tiro inteiro: o desenho sobe e desce, nunca é esticado.
func _spring(high: float = 12.0) -> void:
	if Motion.reduced:
		return
	_anim.run(&"tiro", 300.0, func(p: float) -> void: _tiro.position.y = _tiro_y - sin(p * PI) * high, HomeAnim.LINEAR)


func _after_paying() -> void:
	pass


## Comprou: a roupa já fica nele e a loja continua.
func _after_landing() -> void:
	if offer.begins_with("wear:"):
		GameState.equip(offer.trim_prefix("wear:"))
	_moves.play_lesson_pose(&"wag_excited")
	_spring()
	MissionFx.of(self).hearts(4, _tiro.get_global_rect().get_center() - Vector2(0.0, 60.0))
	_anim.run(&"stay", AGAIN, func(_p: float) -> void: pass, HomeAnim.LINEAR, 0.0, func() -> void:
		paid = false
		_refresh()
		_dress())
