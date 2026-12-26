class_name HomeAnim
extends Node
## Animações curtas da home, por chave: a nova substitui a antiga no meio do caminho, sem salto. As curvas e os
## quadros-chave são os mesmos do protótipo aprovado (contas do CSS), então os tempos podem ser copiados de lá.
## Regras: mexer só em `position`, `scale`, `rotation` e `modulate`; nunca criar nós por quadro.
## Com "Menos animação" (`Motion.reduced`) tudo vai direto ao estado final.

const EASE := [0.25, 0.1, 0.25, 1.0]
const EASE_IN := [0.42, 0.0, 1.0, 1.0]
const EASE_OUT := [0.0, 0.0, 0.58, 1.0]
const EASE_IN_OUT := [0.42, 0.0, 0.58, 1.0]
const LINEAR := [0.0, 0.0, 1.0, 1.0]

var _jobs: Dictionary = {}  # chave -> [passado em ms, duração, apply, curva, ao terminar]


func _ready() -> void:
	set_process(not _jobs.is_empty())


## Roda `apply(p)` com p de 0 a 1 (já com a curva). Vale desde já em p = 0, mesmo com atraso.
func run(key: Variant, ms: float, apply: Callable, curve: Array = EASE_OUT, delay_ms: float = 0.0, done := Callable()) -> void:
	if Motion.reduced:
		_jobs.erase(key)
		apply.call(1.0)
		if done.is_valid(): done.call()
		return
	_jobs[key] = [-delay_ms, maxf(ms, 1.0), apply, curve, done]
	apply.call(0.0)
	set_process(true)


## Leva uma propriedade do valor ATUAL até `target` (o "transition" do CSS).
func to(obj: Object, prop: NodePath, target: Variant, ms: float, curve: Array = EASE, delay_ms: float = 0.0) -> void:
	var key := [obj.get_instance_id(), prop]
	if Motion.reduced:
		_jobs.erase(key)
		obj.set_indexed(prop, target)
		return
	var from: Variant = obj.get_indexed(prop)
	var id := obj.get_instance_id()  # pelo número: a peça pode sair no meio, e capturar o nó morto vira erro por quadro
	_jobs[key] = [-delay_ms, maxf(ms, 1.0), func(p: float) -> void:
		var alive := instance_from_id(id)
		if alive != null: alive.set_indexed(prop, from + (target - from) * p), curve, Callable()]
	set_process(true)


func stop(key: Variant) -> void:
	_jobs.erase(key)


## Alguma animação em andamento? (`key` = só aquela.)
## Larga tudo no estado em que está (quem vai ser refeito não pode deixar movimento apontando para peça que saiu).
func clear() -> void:
	_jobs.clear()


func busy(key: Variant = null) -> bool:
	return not _jobs.is_empty() if key == null else _jobs.has(key)


func _process(delta: float) -> void:
	for key: Variant in _jobs.keys():
		var job: Array = _jobs.get(key, [])
		if job.is_empty(): continue
		job[0] += delta * 1000.0
		if job[0] < 0.0: continue
		var raw := minf(1.0, float(job[0]) / float(job[1]))
		if raw >= 1.0: _jobs.erase(key)  # antes do apply/done: eles podem começar outra com a mesma chave
		(job[2] as Callable).call(bezier(job[3], raw))
		if raw >= 1.0 and (job[4] as Callable).is_valid(): (job[4] as Callable).call()
	if _jobs.is_empty(): set_process(false)


## cubic-bezier(x1, y1, x2, y2) do CSS: acha t pelo x (Newton e, se fugir, bisseção) e devolve o y.
static func bezier(curve: Array, x: float) -> float:
	if x <= 0.0: return 0.0
	if x >= 1.0: return 1.0
	var cx := 3.0 * float(curve[0])
	var bx := 3.0 * (float(curve[2]) - float(curve[0])) - cx
	var ax := 1.0 - cx - bx
	var t := x
	for i in 8:
		var miss := ((ax * t + bx) * t + cx) * t - x
		var slope := (3.0 * ax * t + 2.0 * bx) * t + cx
		if absf(miss) < 0.00001 or absf(slope) < 0.000001: break
		t -= miss / slope
	if t < 0.0 or t > 1.0 or absf(((ax * t + bx) * t + cx) * t - x) > 0.0001:
		var low := 0.0
		var high := 1.0
		for i in 24:
			t = (low + high) * 0.5
			if ((ax * t + bx) * t + cx) * t < x: low = t
			else: high = t
	var cy := 3.0 * float(curve[1])
	var by := 3.0 * (float(curve[3]) - float(curve[1])) - cy
	return (((1.0 - cy - by) * t + by) * t + cy) * t


## Quadros-chave: valores em posições de 0 a 1. Com `segment`, a curva vale em cada trecho (animação CSS em laço);
## sem ela, `p` já chega com a curva do todo (como no `run`).
static func keys(at: Array, values: Array, p: float, segment: Array = LINEAR) -> Variant:
	var i := 0
	while i < at.size() - 2 and p > float(at[i + 1]):
		i += 1
	var part := clampf((p - float(at[i])) / (float(at[i + 1]) - float(at[i])), 0.0, 1.0)
	return lerp(values[i], values[i + 1], part if segment == LINEAR else bezier(segment, part))
