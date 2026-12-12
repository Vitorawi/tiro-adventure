class_name ParkState
extends RefCounted
## Estado da Praça e da mata (plano "Praça e mata"): coragem (período pago, degrau já anunciado),
## caminhos já passeados, recordes do Passear junto, rodada em andamento e tutorial.
## A coragem em si é o contador `courage` de `progress.stats`; aqui só ficam as marcas.

## Chave do último período (manhã/tarde/noite) que pagou coragem cheia no Passear junto.
var courage_period: String = ""
## Maior degrau de coragem já anunciado (aviso dourado uma vez por degrau).
var level_seen: int = 0
## id do caminho -> vezes que foi passeado (qualquer jeito).
var routes: Dictionary = {}
## id do caminho -> melhor pontuação do Passear junto.
var leash_best: Dictionary = {}
## id do caminho -> {score, combo}: o recorde de pontos do Passear junto (só passeios inteiros).
var leash_record: Dictionary = {}
## id do caminho -> nível (1 a 10) do Passear junto; só sobe, com um passeio inteiro de 3 patinhas.
var leash_level: Dictionary = {}
## Rodada do Passear junto em andamento (vazio = nenhuma).
var leash_open: Dictionary = {}
## Passo salvo do tutorial do primeiro Passear junto.
var leash_tutorial: int = 0
## Sustos da história já pagos (chave -> true).
var calm_story: Dictionary = {}
## Dia (data local) do último Passear junto que contou para o momento de Coragem do primeiro cheiro.
var leash_day: String = ""


func reset() -> void:
	courage_period = ""
	level_seen = 0
	routes = {}
	leash_best = {}
	leash_record = {}
	leash_level = {}
	leash_open = {}
	leash_tutorial = 0
	calm_story = {}
	leash_day = ""


func to_dict() -> Dictionary:
	return {
		"courage_period": courage_period, "level_seen": level_seen, "routes": routes.duplicate(true),
		"leash_best": leash_best.duplicate(true), "leash_record": leash_record.duplicate(true), "leash_level": leash_level.duplicate(true), "leash_open": leash_open.duplicate(true),
		"leash_tutorial": leash_tutorial, "calm_story": calm_story.duplicate(true), "leash_day": leash_day,
	}


func from_dict(data: Dictionary) -> void:
	reset()
	courage_period = str(data.get("courage_period", ""))
	level_seen = int(data.get("level_seen", 0))
	routes = (data.get("routes", {}) as Dictionary).duplicate(true)
	leash_best = (data.get("leash_best", {}) as Dictionary).duplicate(true)
	leash_record = (data.get("leash_record", {}) as Dictionary).duplicate(true)
	leash_level = (data.get("leash_level", {}) as Dictionary).duplicate(true)
	leash_open = (data.get("leash_open", {}) as Dictionary).duplicate(true)
	leash_tutorial = int(data.get("leash_tutorial", 0))
	calm_story = (data.get("calm_story", {}) as Dictionary).duplicate(true)
	leash_day = str(data.get("leash_day", ""))
