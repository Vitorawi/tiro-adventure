class_name BookDish
extends InkPic
## Um prato desenhado no Livro de receitas: colorido (já fez) ou a lápis, com os ingredientes conhecidos já pintados. Todos na mesma
## moldura (208×176), então têm o mesmo tamanho. Montar um prato leva alguns milésimos: a tela monta um por quadro (`step`) e o desenho
## entra quando fica pronto; os últimos ficam guardados.

const LIMIT := 80  # o que está à vista e as folhas vizinhas

static var _plates: Dictionary = {}  # "id" ou "id|pintados" -> textura, a mais antiga primeiro
static var _queue: Array[int] = []  # pelo número: a folha pode virar antes de o desenho ficar pronto
static var _ahead: Array[Dictionary] = []  # [{dish, items}] das folhas vizinhas, sem pressa

var dish: Dictionary = {}
var shown: Array = []
var ready_now := false


func _init(host: Node, entry: Dictionary, box: Rect2, extra: Array = [], node_name: String = "DishBowl") -> void:
	super(host, null, box, 1.0 if bool(entry.known) else 0.0, node_name)
	dish = entry
	shown = visible_items(entry, extra)
	if _has(entry, shown):
		_dress()
	else:
		modulate.a = 0.0
		_queue.append(get_instance_id())


## Ingredientes à vista de um prato que falta: os que o Livro já conta e os escolhidos na caixa.
static func visible_items(entry: Dictionary, extra: Array) -> Array:
	if bool(entry.known):
		return []
	return (entry.items as Array).filter(func(id: String) -> bool: return id in entry.shown or id in extra)


static func _marks_key(entry: Dictionary, items: Array) -> String:
	return "%s|%s" % [entry.id, ",".join(PackedStringArray(items))]


static func _has(entry: Dictionary, items: Array) -> bool:
	return _plates.has(str(entry.id)) and (items.is_empty() or _plates.has(_marks_key(entry, items)))


static func plate(entry: Dictionary) -> Texture2D:
	return _keep(str(entry.id), func() -> Texture2D: return DishArt.compose_page(str(entry.type), entry.items))


static func _keep(key: String, make: Callable) -> Texture2D:
	var texture: Texture2D = _plates.get(key)
	if texture == null:
		texture = make.call()
	_plates.erase(key)
	_plates[key] = texture
	while _plates.size() > LIMIT:
		_plates.erase(_plates.keys()[0])
	return texture


func _dress() -> void:
	ready_now = true
	dress(plate(dish), part)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if not shown.is_empty():
		marks = _keep(_marks_key(dish, shown), func() -> Texture2D: return DishArt.compose_marks(str(dish.type), dish.items, shown))


## Monta o próximo da fila. Devolve falso quando não há nada a fazer.
static func step() -> bool:
	while not _queue.is_empty():
		var next := instance_from_id(_queue.pop_front()) as BookDish
		if next == null or next.is_queued_for_deletion() or next.ready_now:
			continue
		next._dress()
		if Motion.reduced or not next.is_inside_tree():
			next.modulate.a = 1.0
		else:
			next.create_tween().tween_property(next, "modulate:a", 1.0, 0.16)
		return true
	while not _ahead.is_empty():
		var later: Dictionary = _ahead.pop_front()
		if _has(later.dish, later.items):
			continue
		plate(later.dish)
		if not (later.items as Array).is_empty():
			_keep(_marks_key(later.dish, later.items), func() -> Texture2D: return DishArt.compose_marks(str(later.dish.type), later.dish.items, later.items))
		return true
	return false


static func prepare(list: Array, extra: Array) -> void:
	_ahead.clear()
	for entry: Dictionary in list:
		_ahead.append({"dish": entry, "items": visible_items(entry, extra)})


static func release() -> void:
	_plates.clear()
	_queue.clear()
	_ahead.clear()
