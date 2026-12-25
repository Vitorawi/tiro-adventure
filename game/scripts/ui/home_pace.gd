class_name HomePace
extends Node
## O compasso do começo do jogo: uma coisa de cada vez. Até ele virar Filhotinho, o que vem depois de um cuidado (o
## botão seguinte, a fala, o balão, as abas, a lição) só aparece quando o Tiro termina de curtir o que acabou de ganhar.
## Vale também para a chegada e para o que se coloca na Casa (caminha e fogão): espera a reação dele no mapa.
##
## Quem mostra coisa nova pergunta antes de mostrar: `holding()` (botões, abas, lições) ou `settling()` (a linha da faixa
## e o balão, que esperam mais um instante para a fala da lição entrar já no lugar). Os sinais ficam no `Events`:
## `home_cheered` (ele está terminando: corações e a estrela até o rostinho) e `home_eased` (pode vir a próxima).
## Só mostra: nada aqui muda o jogo. Mora na `PetScreen`.

const CHEER := 1.75      ## a festa do fim (estrela e pulinho do rostinho) cabe no último pedaço da animação
const REST := 0.45       ## respiro entre ele terminar e a próxima coisa aparecer
const SETTLE := 0.35     ## a linha da faixa e o balão dão a vez para a fala da lição
const SHORTEST := 1.6    ## sem desenho para esperar (ou coisa colocada na Casa), ao menos isto
const LONGEST := 15.0    ## nunca segura mais que isto
const WALKED := 4.0      ## na Casa: ele anda até a novidade e o coração sobe; o resto da reação não segura ninguém
const ARRIVED := 0.7     ## a caixinha já foi embora: um instante só com ele
const CARES: Array[String] = ["feed", "bathe", "play"]
const ARRIVAL := "arrival_box"
const PLACED: Array[String] = ["dog_bed", "stove"]

static var current: Node
## Falso só em teste que pula a história e não quer esperar o Tiro.
static var enabled := true

var screen: Control      ## a `PetScreen`
var animator: Node       ## o `PetAnimator` da tela inicial (sem o tipo: a classe não pode prender as cenas)
var _what := ""          ## o que está sendo curtido ("" = nada)
var _age := 0.0
var _rest := 0.0
var _cheered := false
var _cheer_age := 0.0
var _settle := 0.0
var _last := ""          ## o último, para a fala dele ficar enquanto a próxima não chega
var _counts: Dictionary = {}
var _given: Array[String] = []  # cuidados que ele já ganhou desde que o jogo abriu


func _init() -> void:
	name = "HomePace"
	current = self


func _ready() -> void:
	_count_all()
	Events.game_loaded.connect(_forget)
	Events.world_activity.connect(_on_world_activity)


func _exit_tree() -> void:
	if current == self:
		current = null


## Só no começo: do pulo da caixinha até virar Filhotinho.
static func first_days() -> bool:
	return enabled and GameState.growth.phase_index() == 0 and GameState.progress.stat("arrival_box") > 0


## Ele ainda está no meio do que acabou de ganhar: nada novo aparece.
static func holding() -> bool:
	if not is_instance_valid(current):
		return false
	current.call("_watch")
	return str(current.get("_what")) != ""


## O mesmo, mais o instante em que a lição seguinte assume a faixa.
static func settling() -> bool:
	return holding() or (is_instance_valid(current) and float(current.get("_settle")) > 0.0)


## A estrela e o rostinho ainda não: ele acabou de começar.
static func star_waits() -> bool:
	return holding() and str(current.get("_what")) in CARES and not bool(current.get("_cheered"))


## No começo ele não pede de novo, no balão, o que acabou de ganhar: quem manda é o passo da vez.
static func given(need: String) -> bool:
	return first_days() and is_instance_valid(current) \
		and str({"hunger": "feed", "hygiene": "bathe", "happiness": "play"}.get(need, "")) in (current.get("_given") as Array)


## O que a Laís diz enquanto isso: {npc, text} ({} = nada).
static func cheer() -> Dictionary:
	if not settling():
		return {}
	var story: Dictionary = Database.week_story.get("pace", {})
	var what := str(current.get("_what"))
	var lines: Array = story.get(what if what != "" else str(current.get("_last")), [])
	if lines.is_empty():
		return {}
	return {"npc": str(story.get("npc", "lais")), "text": str(lines[-1] if bool(current.get("_cheered")) else lines[0])}


func _begin(what: String) -> void:
	_what = what
	_last = what
	_age = 0.0
	_rest = 0.0
	_settle = 0.0
	_cheer_age = 0.0
	_cheered = what not in CARES


## Um cuidado (ou a caixinha aberta) entra na conta do jogo antes de qualquer tela ser avisada: por isso quem pergunta
## primeiro já ouve "espere".
func _watch() -> void:
	var before := _counts
	_count_all()
	if not first_days():
		_what = ""
		return
	for id: String in _counts:
		if int(_counts[id]) - int(before[id]) != 1:
			continue
		if id not in _given:
			_given.append(id)
		if _what == "" and is_instance_valid(screen) and screen.is_visible_in_tree():
			_begin(id)


func _count_all() -> void:
	_counts = {}
	for id: String in CARES + [ARRIVAL]:
		_counts[id] = GameState.progress.stat(id)


func _forget() -> void:
	_what = ""
	_settle = 0.0
	_given.clear()
	_count_all()


func _on_world_activity(kind: StringName, subject: String, _plot: int) -> void:
	if kind == &"build" and subject in PLACED and first_days() and _room_dog() != null:
		_begin(subject)


## O Tiro do mapa que está à vista.
func _room_dog() -> Node:
	for room: Node in get_tree().get_nodes_in_group("room_views"):
		if (room as CanvasItem).is_visible_in_tree():
			return room.get("_dog") as Node
	return null


## Ainda há o que ver?
func _busy() -> bool:
	if _what == ARRIVAL:
		return _age < ARRIVED
	if _what in PLACED:
		var dog := _room_dog()
		return _age < SHORTEST or (dog != null and bool(dog.call("reacting")) and _age < WALKED)
	if not screen.is_visible_in_tree():
		return false  # foi para outra aba: a próxima coisa não fica presa aqui
	var left := float(animator.call("care_left")) if is_instance_valid(animator) else 0.0
	if not _cheered:
		if left > CHEER or _age < 0.1:
			return true
		_cheered = true
		Events.home_cheered.emit()
	return left > 0.0 or _cheer_age < CHEER


func _process(delta: float) -> void:
	_watch()
	if _settle > 0.0:
		_settle -= delta
		if _settle <= 0.0:
			Events.home_settled.emit()
	if _what == "":
		return
	_age += delta
	if _cheered:
		_cheer_age += delta
	if _busy() and _age < LONGEST:
		return
	_rest += delta
	if _rest < (0.0 if _what == ARRIVAL else REST):
		return
	_what = ""
	_settle = SETTLE
	Events.home_eased.emit()
