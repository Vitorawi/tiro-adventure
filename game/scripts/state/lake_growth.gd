class_name LakeGrowth
extends RefCounted
## O peixe cresce na briga conforme a pessoa pesca bem (docs/plans/pesca_estrelas/README.md). Só olha o `LakeDuel` a cada
## passo; não muda nada nele e não tem sorte. Cada rodada vale a mesma parte: seguir na dourada, bater no azul, soltar no
## vermelho. Demorar demais na mesma dourada faz o peixe encolher. Números em `data/lake_stars.json → growth`.

const STEP := 1.0 / 60.0

var q := 0.0  ## qualidade da pescaria, 0 a 1
var parts := {"follow": 0.0, "taps": 0.0, "red": 0.0}
var misses := {"burn": 0, "snap": 0, "late": 0}
var late := false  ## está demorando: o peixe encolhe até encher o anel

var _cfg: Dictionary
var _rounds := 1
var _even := 1.0
var _patience := 7.5
var _round := 0
var _windows := 0
var _seen := 0
var _burnt := false
var _top := 0.0
var _span := 1.0
var _red_left := 0.0
var _taps := 0
var _wait := 0.0


func _init(duel: LakeDuel, perfect_hook: bool = false) -> void:
	_cfg = cfg()
	_rounds = maxi(1, duel.rounds)
	_even = float(_cfg.even.get(duel.id, 1.0))
	_patience = float(_cfg.patience.get(duel.id, _cfg.patience.all))
	q = float(_cfg.hook) if perfect_hook else 0.0
	_seen = duel.emitted
	_open(duel)


static func cfg() -> Dictionary:
	return LakeStars.data().growth


## Tamanho do peixe (0 a 1) de uma pescaria. `well`: a pessoa já pescou bem este peixe (só aí vem o gigante).
static func size_of(quality: float, well: bool) -> float:
	var c := cfg()
	return clampf(float(c.big_base) + (1.0 - float(c.big_base)) * quality if well else float(c.small_top) * quality, 0.0, 1.0)


## A qualidade que traz o gigante, para quem já pescou bem o peixe.
static func giant_quality() -> float:
	var c := cfg()
	return (float(c.giant) - float(c.big_base)) / (1.0 - float(c.big_base))


## Centímetros de um peixe com tamanho `f` (0 a 1).
static func cm_of(fish_id: String, f: float) -> float:
	var cm: Array = LakeFishing.species_def(fish_id).cm
	return snappedf(lerpf(float(cm[0]), float(cm[1]), f), 0.5)


static func giant_cm(fish_id: String) -> float:
	return cm_of(fish_id, float(cfg().giant))


## Onde a qualidade fica na barra da briga (0 a 1), com as estrelas bem separadas.
static func bar(quality: float, well: bool) -> float:
	var good := float(cfg().well)
	quality = clampf(quality, 0.0, 1.0)
	if not well:
		return quality / good * 0.84 if quality < good else 0.84 + (quality - good) / (1.0 - good) * 0.16
	var big := giant_quality()
	if quality < good:
		return quality / good * 0.48
	return 0.48 + (quality - good) / (big - good) * 0.38 if quality < big else 0.86 + (quality - big) / (1.0 - big) * 0.14


## Chamar logo depois de cada `duel.step()`.
func look(duel: LakeDuel) -> void:
	if duel.phase == "play" and duel.danger() == 0.0:
		_wait += STEP
		late = _wait > _patience
		if late:
			_drop(float(_cfg.late) * STEP)
			misses.late += 1
	elif duel.phase == "pull":
		_wait = 0.0
		late = false
	if duel.phase == "play" and duel.tire > _top:
		var pay := float(_cfg.follow) * (duel.tire - _top) / _span
		if duel.holding and duel.good:
			_add(pay * (1.0 if duel.gold else float(_cfg.good)), "follow")
		elif duel.style == "stuck":
			_add(pay, "follow")
		_top = duel.tire
	if duel.phase == "pull" and duel.pump_count > _taps:
		var need := float(_cfg.need)
		var gain := minf(1.0, duel.pump_count / need) - minf(1.0, _taps / need)
		_taps = duel.pump_count
		_add(float(_cfg.taps) * gain, "taps")
	var fresh := mini(duel.emitted - _seen, duel.events.size())  # a tela esvazia os eventos; o replay não
	_seen = duel.emitted
	for i in fresh:
		_event(str(duel.events[duel.events.size() - fresh + i].type), duel)
	if duel._burnt and not _burnt:
		_drop(float(_cfg.burn))
		misses.burn += 1
	_burnt = duel._burnt


## O que mais faltou para pescar bem: vira a dica do fim ("red", "late", "taps", "follow").
func weak() -> String:
	if misses.burn > 0:
		return "red"
	if misses.late > 180:
		return "late"
	return "taps" if parts.taps / float(_cfg.taps) < parts.follow / float(_cfg.follow) else "follow"


func _open(duel: LakeDuel) -> void:
	_top = duel.tire
	_span = maxf(0.2, 1.0 - duel.tire)
	_red_left = float(_cfg.red)
	_taps = 0
	_wait = 0.0
	late = false


func _event(type: String, duel: LakeDuel) -> void:
	match type:
		"letgo":
			var pay := minf(_red_left, float(_cfg.red) / 2.0)
			_red_left -= pay
			_add(pay, "red")
		"round":
			if duel.windows.size() > _windows:
				_windows = duel.windows.size()
				_round += 1
			_open(duel)
		"snap":
			_drop(float(_cfg.snap))
			misses.snap += 1
		"prize_got":
			q = minf(1.0, q + float(_cfg.prize))
		"won":
			# O que faltou de rodada vale o mesmo que ele vinha fazendo.
			_add(_red_left * (0.5 if misses.burn > 0 else 1.0), "red")
			var done := mini(_rounds, _round + 1)
			if done < _rounds:
				q = minf(1.0, q * _rounds / done)


func _add(value: float, kind: String) -> void:
	if _round >= _rounds:
		return
	var gain := value / _rounds * _even
	q = clampf(q + gain, 0.0, 1.0)
	parts[kind] += gain


func _drop(value: float) -> void:
	q = maxf(0.0, q - value)
