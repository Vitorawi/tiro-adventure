class_name CookRules
extends RefCounted
## Quanto as estrelas do Cozinhar junto cortam do tempo do lote na fila (`data/cooking.json`). O minigame em si é o
## `CookPlay`. Nada aqui lê estado do jogo.


static func data() -> Dictionary:
	return Database.cooking


## Quanto do tempo da fila SOBRA com as estrelas (1 = 75%, 2 = 50%, 3 = 25%).
static func time_factor(stars: int) -> float:
	return 1.0 - time_cut(stars)


## Quanto do tempo as estrelas cortam (0,25 / 0,5 / 0,75).
static func time_cut(stars: int) -> float:
	return float(data().get("time_cut", {}).get(str(clampi(stars, 1, 3)), 0.0))
