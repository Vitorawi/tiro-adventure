class_name LakeRng
extends RefCounted
## Sorteio com semente da pesca (mulberry32): o mesmo do laboratório (`tools/lab_briga`), para o motor do jogo e o de lá
## darem a mesma partida, passo a passo.

const MASK := 0xFFFFFFFF

var _a := 0


func _init(seed_value: int) -> void:
	_a = seed_value & MASK


## Próximo número, de 0 (inclusive) a 1 (exclusive).
func next() -> float:
	_a = (_a + 0x6D2B79F5) & MASK
	var t := ((_a ^ (_a >> 15)) * (1 | _a)) & MASK
	t = ((t + (((t ^ (t >> 7)) * (61 | t)) & MASK)) ^ t) & MASK
	return float(t ^ (t >> 14)) / 4294967296.0


func between(low: float, high: float) -> float:
	return low + (high - low) * next()


func span(pair: Array) -> float:
	return between(float(pair[0]), float(pair[1]))


## Inteiro de `pair[0]` a `pair[1]`, os dois incluídos.
func whole(pair: Array) -> int:
	return int(pair[0]) + floori(next() * (int(pair[1]) - int(pair[0]) + 1))


## Índice de uma lista de `size` itens.
func index(size: int) -> int:
	return floori(next() * size)


## Dificuldade contínua: 0 = calmo, 1 = normal, 2 = bravo. `table` = as três fichas do JSON, na ordem.
static func mix(table: Array, value: float) -> Dictionary:
	var i := 0 if value < 1.0 else 1
	var k := clampf(value - i, 0.0, 1.0)
	var out := {}
	for key: String in table[1]:
		out[key] = float(table[i][key]) + (float(table[i + 1][key]) - float(table[i][key])) * k
	return out


## Ajuda da vez para uma parte da pescaria ("lake" ou "duel"); {} = nenhuma.
static func help_for(id: String, part: String) -> Dictionary:
	return LakeFishing.data().get("helps", {}).get(id, {}).get(part, {})
