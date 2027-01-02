class_name StepRecorder
extends RefCounted
## Anota os passos da pessoa, um por ação, sem o código do jogo precisar avisar nada.
##
## Um passo fecha quando o jogo emite `state_changed`. Dele se sabe: os contadores que andaram (todo contador passa por
## `GameState._count`, ligado aqui por `count_tap`) e o que entrou e saiu (moedas, itens, construções, coleção), tirado da
## diferença com o passo anterior. Ação nova no jogo já aparece aqui sozinha, com a conta certa.
##
## No fio cada passo é uma lista curta: [n, ms desde o começo, tipo, alvo, onde, moedas, eco, conta, dados] (0 = nada).

var steps: Array = []
var n := 0
var where := ""
## Saldo ao abrir a sessão (o servidor confere com o livro).
var opening: Dictionary = {}
## Relógio em milissegundos (a simulação põe o dela).
var clock := Callable()

var _state: Node
var _quiet: Dictionary = {}
var _names: Dictionary = {}
var _started := 0
var _counts: Dictionary = {}
var _first_at := 0
var _coins := 0
var _items: Dictionary = {}
var _owned: Dictionary = {}
var _collection: Dictionary = {}
var _animals: Dictionary = {}
var _plots := 0
## A partida de minijogo aberta: {what, at, data}.
var _play: Dictionary = {}


func _init(state: Node, config: Dictionary) -> void:
	_state = state
	_names = config.get("names", {})
	for key: String in config.get("quiet_keys", []):
		_quiet[key] = true


func _tick() -> int:
	return int(clock.call()) if clock.is_valid() else Time.get_ticks_msec()


## Sessão nova: zera os passos e fotografa o que a pessoa tem agora.
func begin(started_msec: int) -> void:
	_started = started_msec
	steps = []
	n = 0
	_counts = {}
	_snapshot()
	opening = _items.duplicate()
	opening["coins"] = _coins
	for id: String in _owned:
		if _owned[id]:
			opening["own:" + id] = 1
	for id: String in _collection:
		opening["col:" + id] = 1
	for id: String in _animals:
		opening["animal:" + id] = int(_animals[id])
	opening["plots"] = _plots


func _snapshot() -> void:
	_coins = _state.coins
	_items = _state.inventory.counts.duplicate()
	_owned = _state.progress.owned.duplicate()
	_collection = _state.progress.collection.duplicate()
	_animals = _state.animals.duplicate()
	_plots = _state.unlocked_plots


func tap(key: String, amount: int) -> void:
	if _counts.is_empty():
		_first_at = _tick()
	_counts[key] = int(_counts.get(key, 0)) + amount


## Fecha o passo (ligado em `state_changed`). Nada mudou e nada contou: não é passo.
func close() -> void:
	var eco := {}
	if _state.coins != _coins:
		eco["coins"] = _state.coins - _coins
		_coins = _state.coins
	if _state.unlocked_plots != _plots:
		eco["plots"] = _state.unlocked_plots - _plots
		_plots = _state.unlocked_plots
	# A comparação inteira é feita pelo motor e sai barata; só olha item a item quando algo mudou.
	if _state.inventory.counts != _items:
		_diff(eco, _state.inventory.counts, _items, "")
		_items = _state.inventory.counts.duplicate()
	if _state.progress.owned != _owned:
		_diff(eco, _state.progress.owned, _owned, "own:")
		_owned = _state.progress.owned.duplicate()
	if _state.progress.collection != _collection:
		_diff(eco, _state.progress.collection, _collection, "col:")
		_collection = _state.progress.collection.duplicate()
	if _state.animals != _animals:
		_diff(eco, _state.animals, _animals, "animal:")
		_animals = _state.animals.duplicate()
	if eco.is_empty() and _counts.is_empty():
		return
	var at := _first_at if not _counts.is_empty() else _tick()
	var name := _name_of(_counts)
	_push(at, name[0], name[1], eco if not eco.is_empty() else 0, _counts if not _counts.is_empty() else 0, 0)
	_counts = {}


## Partidas, missões e capítulos, contados por `GameState.note_play`. Uma partida é UM passo só, ao acabar: `jogo`, com o
## minijogo no alvo e nivel, estrelas, pontos e segundos nos dados (`desistiu` se a pessoa saiu no meio).
func play(phase: String, what: String, data: Dictionary) -> void:
	match phase:
		"open":
			_end_play({"desistiu": 1})
			_play = {"what": what, "at": _tick(), "data": data.duplicate()}
		"end":
			if str(_play.get("what", "")) != what:
				_play = {"what": what, "data": {}}  # jogos sem começo marcado (a caixa do Feirante)
			_end_play(data)
		"quit":
			if str(_play.get("what", "")) == what:
				_end_play(data.merged({"desistiu": 1}))
		"mission":
			note("marco", "missao:" + what, data)
		"chapter":
			note("marco", "capitulo:" + what, data)


func _end_play(result: Dictionary) -> void:
	if _play.is_empty():
		return
	var data: Dictionary = (_play.data as Dictionary).merged(result, true)
	data["cap"] = _state.progress.chapter_index()
	if _play.has("at"):
		data["s"] = snappedf(maxi(0, _tick() - int(_play.at)) / 1000.0, 0.1)
	note("jogo", str(_play.what), data)
	_play = {}


## O aplicativo ficou em segundo plano: esse tempo não é da partida.
func shift_play(msec: int) -> void:
	if _play.has("at"):
		_play.at = int(_play.at) + msec


func drop_play() -> void:
	_play = {}


static func _amount(value: Variant) -> int:
	return int(value) if value is int or value is float or value is bool else 1


static func _diff(eco: Dictionary, now: Dictionary, before: Dictionary, prefix: String) -> void:
	for id: Variant in now:
		var change := _amount(now[id]) - (_amount(before[id]) if before.has(id) else 0)
		if change != 0:
			eco[prefix + str(id)] = change
	for id: Variant in before:
		if not now.has(id) and _amount(before[id]) != 0:
			eco[prefix + str(id)] = -_amount(before[id])


## O nome do passo é o primeiro contador que diz o que a pessoa fez; o alvo é a continuação mais detalhada dele.
func _name_of(counts: Dictionary) -> Array:
	var kind := ""
	for key: String in counts:
		var head := key.get_slice(":", 0)
		if not _is_quiet(head):
			kind = head
			break
	if kind == "":
		if counts.is_empty():
			return ["sem_motivo", ""]
		var first: String = (counts.keys()[0] as String).get_slice(":", 0)
		return [str(_names.get(first, first)), _target(counts, first)]
	return [str(_names.get(kind, kind)), _target(counts, kind)]


## Contadores que só acompanham a ação (resumos, missões) não dão nome ao passo. "week_*" vale para todos que começam assim.
func _is_quiet(head: String) -> bool:
	return _quiet.has(head) or _quiet.has(head.get_slice("_", 0) + "_*")


static func _target(counts: Dictionary, kind: String) -> String:
	var target := ""
	for key: String in counts:
		if key.begins_with(kind + ":") and key.length() - kind.length() - 1 > target.length():
			target = key.substr(kind.length() + 1)
	return target


## Passo que não mexe no jogo: trocar de tela, marco, sessão.
func note(kind: String, target: String, data: Dictionary = {}) -> void:
	_push(_tick(), kind, target, 0, 0, data if not data.is_empty() else 0)


func _push(at: int, kind: String, target: String, eco: Variant, counts: Variant, data: Variant) -> void:
	n += 1
	steps.append([n, maxi(0, at - _started), kind, target, where, _coins, eco, counts, data])


## O servidor confirmou até o passo `until`.
func drop(until: int) -> void:
	while not steps.is_empty() and int(steps[0][0]) <= until:
		steps.pop_front()
