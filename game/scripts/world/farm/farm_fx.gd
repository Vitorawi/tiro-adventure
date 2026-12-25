class_name FarmFx
extends Control
## Tudo que voa na horta, num desenho só (o `canvas` do protótipo): torrões, folhas, respingos, anéis, brilhos,
## legumes, cesto e regador. Os pontos são de TELA (coordenadas globais, como `RoomView.world_to_screen`), as medidas
## são as do protótipo (px lógico). Fica por cima de tudo que é do Sítio e não recebe toque.
## Contrato em docs/plans/horta/JOGO.md.

signal basket_done

const UI := "res://assets/sprites/ui/horta/"
## Legume: subida, parada no ar e voo até o cesto (segundos).
const T1 := 0.25
const HANG := 0.05
const T2 := 0.43
## Lugares dentro do cesto, de trás para a frente (cesto com 98 de largura).
const SLOTS: Array[Vector2] = [Vector2(-19, -13), Vector2(1, -16), Vector2(20, -13), Vector2(-27, -5), Vector2(-9, -7),
	Vector2(11, -7), Vector2(27, -5), Vector2(-14, -22), Vector2(8, -25), Vector2(-1, -14), Vector2(20, -20), Vector2(-22, -16)]
## Desenhos de legume por canteiro (o número do cesto conta todos).
const MAX_DRAWN := 10
const INK := Color("5a2c12")
const CREAM := Color("fff3dc")
## O que voa ao plantar e ao regar (carregado antes pelas `FarmHands`).
const SOW_ART: Array[String] = ["clod1", "clod2", "clod3", "clod4", "clod5", "seed", "leaf1", "leaf2", "leaf3", "drop"]

var basket_hold := Vector2.INF
## Dedo trabalhando na horta: o cesto espera o gesto acabar antes de ir embora.
var sweeping := false
## Centro do botão do cesto (tela): é de onde o cesto sobe e para onde volta.
var basket_home := Callable()
## Devolve o centro do ícone da Mochila (tela) ou `Vector2.INF` se ela ainda não apareceu.
var bag_point := Callable()
var bag_arrive := Callable()
## Alguém na faixa pediu o que está no cesto? Ele passa lá antes da Mochila: onde a pessoa está (`Vector2.INF` = ninguém
## espera mais) e o aviso de que chegou.
var asker_point := Callable()
var asker_arrive := Callable()
var promised := false

var _bits: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _veg: Array[Dictionary] = []
var _flies: Array[Dictionary] = []
var _basket := {}
var _can := {"on": false, "x": 0.0, "y": 0.0, "tx": 0.0, "ty": 0.0, "r": 0.0, "aim": Vector2.ZERO, "until": 0.0, "o": 0.0, "e": 0.0, "born": 0.0}
var _clock := 0.0
var _queue := 0.0
var _drawn := false
static var _cache: Dictionary = {}

var looks: Dictionary = {}  ## item → desenho de uma unidade voando (sem ele, o ícone do item)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_level = true  # o cesto voa até a aba Mochila, fora do recorte da sala
	z_as_relative = false
	z_index = 8
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_reset_basket()


func _ready() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size
	set_process(false)


static func tex(file: String) -> Texture2D:
	if not _cache.has(file):
		var path := UI + file + (".webp" if file == "spark" else ".png")
		_cache[file] = load(path) as Texture2D
	return _cache[file]


## A curva do "Ir": cubic-bezier(.4,.05,.3,1).
static func ease_go(t: float) -> float:
	var u := t
	for i in 5:
		var x := 3.0 * (1.0 - u) * (1.0 - u) * u * 0.4 + 3.0 * (1.0 - u) * u * u * 0.3 + u * u * u
		var d := 3.0 * (1.0 - u) * (1.0 - u) * 0.4 + 6.0 * (1.0 - u) * u * (0.3 - 0.4) + 3.0 * u * u * (1.0 - 0.3)
		u = clampf(u - (x - t) / (d if d != 0.0 else 1.0), 0.0, 1.0)
	return 3.0 * (1.0 - u) * (1.0 - u) * u * 0.05 + 3.0 * (1.0 - u) * u * u + u * u * u


## Quadros-chave como os do CSS: começa no primeiro valor já no atraso (fill backwards), cada trecho desacelera.
static func keys(owner: Node, target: Object, property: NodePath, values: Array, times: Array, seconds: float, delay: float = 0.0) -> Tween:
	target.set_indexed(property, values[0])
	var tween := owner.create_tween()
	if delay > 0.0:
		tween.tween_interval(delay)
	for i in range(1, values.size()):
		tween.tween_property(target, property, values[i], maxf(0.001, seconds * (float(times[i]) - float(times[i - 1])))) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	return tween


# --- Partículas ------------------------------------------------------------------------

func _add(bit: Dictionary) -> void:
	if Motion.reduced or _bits.size() > 260:
		return
	_bits.append(bit)
	set_process(true)


func clods(at: Vector2, n: int, power: float) -> void:
	for i in n:
		_add({"tex": "clod%d" % (1 + i % 5), "p": at + Vector2(randf_range(-6, 6), 0), "v": Vector2(randf_range(-85, 85), randf_range(-210, -110)) * power,
			"g": 760.0, "r": randf() * 6.0, "vr": randf_range(-9, 9), "s": randf_range(5, 9) * (0.8 if power < 1.0 else 1.0), "t": 0.0, "T": randf_range(0.4, 0.6)})


func leaves(at: Vector2, n: int) -> void:
	for i in n:
		_add({"tex": "leaf%d" % (1 + i % 3), "p": at, "v": Vector2(randf_range(-70, 70), randf_range(-130, -60)), "g": 260.0,
			"r": randf() * 6.0, "vr": randf_range(-7, 7), "s": randf_range(7, 10), "t": 0.0, "T": randf_range(0.5, 0.8)})


func splash(at: Vector2, n: int) -> void:
	for i in n:
		_add({"tex": "drop", "p": at + Vector2(randf_range(-18, 18), randf_range(-5, 5)), "v": Vector2(randf_range(-95, 95), randf_range(-150, -60)),
			"g": 620.0, "r": 0.0, "vr": 0.0, "s": randf_range(4, 6.5), "t": 0.0, "T": randf_range(0.3, 0.46)})


func ring(at: Vector2, delay: float = 0.0) -> void:
	if Motion.reduced:
		return
	_rings.append({"p": at, "t": -delay})
	set_process(true)


func spark(at: Vector2, delay: float = 0.0) -> void:
	_add({"tex": "spark", "p": at, "v": Vector2(0, -8), "g": 0.0, "r": randf(), "vr": 2.0, "s": randf_range(11, 16), "pulse": true, "t": -delay, "T": 0.7})


## Rastro brilhante perto do dedo que colhe.
func trail_spark(at: Vector2) -> void:
	_add({"tex": "spark", "p": at + Vector2(randf_range(-6, 6), randf_range(-6, 6)), "v": Vector2(0, 12), "g": 0.0, "r": 0.0,
		"vr": 3.0, "s": randf_range(7, 11), "pulse": true, "t": 0.0, "T": 0.4})


## Sementes que caem da mão (arrasto que veio da caixa) até o canteiro.
func seeds(from: Vector2, to: Vector2, delay: float = 0.0) -> void:
	for i in 4:
		_add({"tex": "seed", "p": from + Vector2(randf_range(-11, 11), randf_range(-6, 8)), "to": to + Vector2(randf_range(-11, 11), randf_range(-3, 5)),
			"s": 7.0, "t": -delay - i * 0.025, "T": 0.17, "r": randf() * 3.0})


## Poeira em volta do canteiro que caiu no chão.
func dust(at: Vector2) -> void:
	for i in 16:
		var a := i / 16.0 * TAU
		_add({"tex": "clod%d" % (1 + i % 5), "p": at + Vector2(cos(a) * 44.0, 6.0 + sin(a) * 20.0),
			"v": Vector2(cos(a) * randf_range(40, 95), sin(a) * 26.0 - randf_range(50, 120)), "g": 520.0, "r": randf() * 6.0,
			"vr": randf_range(-8, 8), "s": randf_range(5, 9), "t": 0.0, "T": randf_range(0.35, 0.55)})


## Planta voando do cartão até o canteiro; `target` devolve o ponto na tela a cada quadro; `done` ao chegar.
func dive(texture: Texture2D, from: Vector2, target: Callable, size_px: float, done: Callable) -> void:
	if Motion.reduced or not _room_visible():
		done.call()
		return
	_bits.append({"dive": true, "texture": texture, "p": from, "target": target, "s": size_px, "t": 0.0, "T": 0.4, "done": done})
	set_process(true)


# --- Legumes e cesto ---------------------------------------------------------------------

func _reset_basket() -> void:
	_basket = {"on": false, "a": 0.0, "va": 0.0, "x": 0.0, "y": 0.0, "q": 0.0, "vq": 0.0, "r": 0.0, "vr": 0.0, "pile": [], "n": 0,
		"due": 0, "next": 0, "last": 0.0, "out": {}, "pop": 0.0, "placed": false}


func basket_busy() -> bool:
	var basket := _basket
	return bool(basket.on) or not (basket.out as Dictionary).is_empty()


## Legumes contados no cesto (testes).
func basket_count() -> int:
	return int(_basket.n)


func basket_leaving() -> bool:
	return not (_basket.out as Dictionary).is_empty()


func basket_visible() -> bool:
	return float(_basket.a) > 0.004 or basket_leaving()


func queue_wait() -> float:
	return maxf(0.0, _queue - _clock)


## Os itens saltam da terra em `at` e vão um a um para o cesto. `star` = o Tiro ajudou.
func burst(items: Dictionary, at: Vector2, star: bool = false) -> void:
	if Motion.reduced or not _room_visible():
		basket_done.emit()
		return
	var total := 0
	for id: String in items:
		total += int(items[id])
	if total <= 0:
		return
	var basket := _basket
	if not (basket.out as Dictionary).is_empty():
		basket.out = {}  # colheu de novo com o cesto indo embora: ele volta e junta tudo
	if not bool(basket.on) and float(basket.a) <= 0.004:
		var home := _home(0.0)
		basket.x = home.x
		basket.y = home.y
		basket.placed = true
	basket.on = true
	basket.last = _clock
	# Um desenho por unidade até o máximo; o peso de cada um soma o total.
	var drawn: Array[Dictionary] = []
	var remaining := items.duplicate()
	var count := mini(total, MAX_DRAWN)
	var ids: Array = remaining.keys()
	var k := 0
	while drawn.size() < count:
		var id := str(ids[k % ids.size()])
		k += 1
		if int(remaining[id]) <= 0:
			continue
		remaining[id] = int(remaining[id]) - 1
		drawn.append({"id": id, "w": 1})
	for id: String in ids:
		var left := int(remaining[id])
		var i := 0
		while left > 0:
			if str(drawn[i % drawn.size()].id) == id:
				drawn[i % drawn.size()].w = int(drawn[i % drawn.size()].w) + 1
				left -= 1
			i += 1
			if i > 4 * drawn.size() and left > 0:
				drawn[0].w = int(drawn[0].w) + left
				break
	var wait := queue_wait()
	_queue = _clock + wait + 0.034 * count
	basket.due = int(basket.due) + total
	var spread := minf(24.0, 92.0 / count)
	for i in count:
		var id := str(drawn[i].id)
		var crop: Dictionary = Database.farm_art.get("crops", {}).get(id, {})
		var texture := Database.produce_texture(id) if not crop.is_empty() else null
		var px := float(crop.get("veg", 34))
		if texture == null:
			texture = looks.get(id, null) as Texture2D
		if texture == null:
			texture = Database.item_icon(id)
		_veg.append({"tex": texture, "id": id, "weight": int(drawn[i].w), "x": at.x + clampf((i - (count - 1) / 2.0) * 7.0, -14, 14),
			"y": at.y - 6.0, "ax": (i - (count - 1) / 2.0) * spread * 0.75 + randf_range(-4, 4), "up": randf_range(44, 58),
			"t": -(wait + 0.11 + i * 0.05), "size": px, "r0": randf_range(-0.35, 0.35), "r1": randf_range(-0.5, 0.5),
			"slot": int(basket.next), "star": star and i == count - 1, "z": 0.55, "sx": 1.0, "sy": 1.0, "rr": 0.0, "px": at.x, "py": at.y, "in": false})
		basket.next = int(basket.next) + 1
	set_process(true)


## O dedo pegou o cesto pelo botão: ele aparece na mão.
func grab_basket(at: Vector2) -> void:
	if Motion.reduced:
		return
	_basket.on = true
	_basket.out = {}
	_basket.x = at.x
	_basket.y = at.y
	_basket.last = _clock
	basket_hold = at
	set_process(true)


func drop_basket() -> void:
	basket_hold = Vector2.INF
	_basket.last = _clock


## O gesto acabou: o cesto vai embora pouco depois.
func gesture_ended() -> void:
	sweeping = false
	_basket.last = maxf(float(_basket.last), _clock - 0.25)


## Cesto aberto enchendo (ainda não está indo embora).
func basket_filling() -> bool:
	return bool(_basket.on) and (_basket.out as Dictionary).is_empty()


# --- Regador ---------------------------------------------------------------------------

func can_to(at: Vector2) -> void:
	if Motion.reduced:
		return
	var can := _can
	can.aim = at
	can.tx = at.x + 35.0
	can.ty = at.y - 50.0
	if not bool(can.on):
		can.on = true
		if float(can.o) < 0.05:
			can.x = float(can.tx) + 16.0
			can.y = float(can.ty) + 10.0
			can.born = _clock
	set_process(true)


func can_pour(seconds: float) -> void:
	_can.until = _clock + seconds


func can_away() -> void:
	_can.on = false


func can_shown() -> bool:
	return bool(_can.on) or float(_can.o) > 0.02


# --- Um quadro -------------------------------------------------------------------------

func _room_visible() -> bool:
	var host := get_parent() as CanvasItem
	return host == null or host.is_visible_in_tree()


## Sala escondida: nada continua voando; quem esperava (semente no ar) é atendido na hora.
func clear() -> void:
	var waiting: Array[Callable] = []
	for bit: Dictionary in _bits:
		if bit.has("dive"):
			waiting.append(bit.done)
	_bits.clear()
	_rings.clear()
	_veg.clear()
	_flies.clear()
	_reset_basket()
	promised = false
	_can.on = false
	_can.o = 0.0
	sweeping = false
	queue_redraw()
	for done: Callable in waiting:
		if done.is_valid():
			done.call()


func _process(delta: float) -> void:
	if not _room_visible():
		clear()
		set_process(false)
		return
	var perf := PerfRecorder.begin()
	var dt := minf(delta, 0.05)
	_clock += dt
	if size != get_viewport_rect().size:
		size = get_viewport_rect().size
	_step_can(dt)
	_step_basket(dt)
	var landed: Array[Dictionary] = []
	for v: Dictionary in _veg:
		if _step_veg(v, dt):
			landed.append(v)
	for v in landed:
		_veg.erase(v)
		_land(v)
	var due: Array[Callable] = []
	var keep: Array[Dictionary] = []
	for bit: Dictionary in _bits:
		bit.t = float(bit.t) + dt
		if float(bit.t) < 0.0:
			keep.append(bit)
			continue
		var u := float(bit.t) / float(bit.T)
		if u >= 1.0:
			if bit.has("dive"):
				due.append(bit.done)
			elif bit.has("wet") and randf() < 0.35:
				ring(bit.p)
			continue
		if not bit.has("dive") and not bit.has("to"):
			bit.v = (bit.v as Vector2) + Vector2(0, float(bit.g) * dt)
			bit.p = (bit.p as Vector2) + (bit.v as Vector2) * dt
			bit.r = float(bit.r) + float(bit.vr) * dt
		keep.append(bit)
	_bits = keep
	for r: Dictionary in _rings:
		r.t = float(r.t) + dt
	_rings = _rings.filter(func(r: Dictionary) -> bool: return float(r.t) < 0.5)
	for fly: Dictionary in _flies:
		fly.t = float(fly.t) + dt
	_flies = _flies.filter(func(f: Dictionary) -> bool: return float(f.t) < 1.05)
	for done: Callable in due:
		if done.is_valid():
			done.call()
	var busy := not (_veg.is_empty() and _bits.is_empty() and _rings.is_empty() and _flies.is_empty()) or basket_visible() or bool(_basket.on) or can_shown()
	if busy or _drawn:
		queue_redraw()
	_drawn = busy
	if not busy:
		set_process(false)
	PerfRecorder.end("farm.fx_step", perf)


func _home(a: float) -> Vector2:
	var center: Vector2 = basket_home.call() if basket_home.is_valid() else Vector2(size.x - 40.0, size.y - 146.0)
	return center + Vector2(lerpf(0.0, -17.0, a), lerpf(0.0, -18.0, a))


func _basket_width() -> float:
	return lerpf(46.0, 98.0, float(_basket.a))


func _slot_at(i: int) -> Vector2:
	var z := _basket_width() / 98.0
	return Vector2(float(_basket.x), float(_basket.y)) + SLOTS[i % SLOTS.size()] * z


func _step_basket(dt: float) -> void:
	var b := _basket
	var out: Dictionary = b.out
	var target := 1.0 if bool(b.on) else 0.0
	b.va = float(b.va) + ((target - float(b.a)) * 260.0 - float(b.va) * 22.0) * dt
	b.a = float(b.a) + float(b.va) * dt
	if not bool(b.on) and float(b.a) < 0.01 and out.is_empty():
		b.a = 0.0
		b.va = 0.0
	b.vq = float(b.vq) + (-float(b.q) * 520.0 - float(b.vq) * 17.0) * dt
	b.q = clampf(float(b.q) + float(b.vq) * dt, -0.2, 0.24)
	b.vr = float(b.vr) + (-float(b.r) * 300.0 - float(b.vr) * 12.0) * dt
	b.r = float(b.r) + float(b.vr) * dt * 0.35
	if float(b.pop) > 0.0:
		b.pop = maxf(0.0, float(b.pop) - dt)
	if out.is_empty():
		if bool(b.on) or float(b.a) > 0.0:
			var held := basket_hold.is_finite()
			var goal := basket_hold if held else _home(float(b.a))
			var f := 1.0 - exp(-dt / (0.045 if held else 0.07))
			b.x = lerpf(float(b.x), goal.x, f)
			b.y = lerpf(float(b.y), goal.y, f)
	else:
		_step_leave(dt)
		return
	if bool(b.on) and _veg.is_empty() and int(b.due) <= 0 and not sweeping and not basket_hold.is_finite() and _clock - float(b.last) > 0.55:
		if int(b.n) > 0:
			_leave()
		else:
			_close_basket()


func _close_basket() -> void:
	var a := float(_basket.a)
	var va := float(_basket.va)
	var x := float(_basket.x)
	var y := float(_basket.y)
	_reset_basket()
	_basket.a = a
	_basket.va = va
	_basket.x = x
	_basket.y = y


## Cheio: primeiro para quem pediu, depois em arco até a aba Mochila (ou some no canto, se ela ainda não apareceu).
func _leave() -> void:
	var asker: Vector2 = asker_point.call() if promised and asker_point.is_valid() else Vector2.INF
	promised = false
	if asker.is_finite():
		_basket.out = {"from": Vector2(float(_basket.x), float(_basket.y)), "to": asker, "a0": float(_basket.a),
			"a1": (98.0 * 0.62 - 46.0) / 52.0, "t": 0.0, "T": 0.56, "stay": 0.3, "asker": true}
		return
	var bag: Vector2 = bag_point.call() if bag_point.is_valid() else Vector2.INF
	var joined := bag.is_finite()
	var to := bag if joined else Vector2(size.x - 24.0, size.y - 24.0)
	_basket.out = {"from": Vector2(float(_basket.x), float(_basket.y)), "to": to, "a0": float(_basket.a),
		"a1": (98.0 * (0.36 if joined else 0.1) - 46.0) / 52.0, "t": 0.0, "T": 0.48, "bag": joined}


func _step_leave(dt: float) -> void:
	var b := _basket
	var out: Dictionary = b.out
	out.t = float(out.t) + dt
	var u := minf(1.0, float(out.t) / float(out.T))
	var e := ease_go(u)
	var from: Vector2 = out.from
	var to: Vector2 = out.to
	var mid := Vector2((from.x + to.x) / 2.0, minf(from.y, to.y) - 54.0)
	var p := (1.0 - e) * (1.0 - e) * from + 2.0 * (1.0 - e) * e * mid + e * e * to
	b.x = p.x
	b.y = p.y
	b.a = lerpf(float(out.a0), float(out.a1), e)
	b.r = sin(e * 3.14) * -0.16
	if u < 1.0:
		return
	if out.has("asker"):
		if out.asker:
			out.asker = false
			b.vq = float(b.vq) + 2.0
			if asker_arrive.is_valid():
				asker_arrive.call()
		if float(out.t) >= float(out.T) + float(out.stay):
			_leave()
		return
	var count := int(b.n)
	var joined := bool(out.bag)
	_reset_basket()
	if joined and bag_arrive.is_valid():
		bag_arrive.call()
		_flies.append({"p": to + Vector2(0, -50), "text": "+%d" % count, "t": 0.0})
	basket_done.emit()


func _step_veg(v: Dictionary, dt: float) -> bool:
	v.t = float(v.t) + dt
	var t := float(v.t)
	if t < 0.0:
		return false
	var x0 := float(v.x)
	var y0 := float(v.y)
	if t < T1 + HANG:
		var u := minf(1.0, t / T1)
		var eased := 1.0 - pow(1.0 - u, 3.0)
		v.px = x0 + float(v.ax) * u
		v.py = y0 - float(v.up) * eased
		v.z = lerpf(0.55, 1.12, minf(1.0, u * 1.6))
		var stretch := (1.0 - u) * 0.4
		v.sx = 1.0 - stretch * 0.5
		v.sy = 1.0 + stretch
		v.rr = float(v.r0) * u
		return false
	var u2 := minf(1.0, (t - T1 - HANG) / T2)
	var e := ease_go(u2)
	var goal := _slot_at(int(v.slot))
	var start := Vector2(x0 + float(v.ax), y0 - float(v.up))
	var mid := Vector2((start.x + goal.x) / 2.0, minf(start.y, goal.y) - 46.0)
	var p := (1.0 - e) * (1.0 - e) * start + 2.0 * (1.0 - e) * e * mid + e * e * goal
	v.px = p.x
	v.py = p.y
	v.z = lerpf(1.12, 0.86, e)
	v.sx = 1.0
	v.sy = 1.0
	v.rr = lerpf(float(v.r0), float(v.r1), e)
	v["in"] = e > 0.86
	return u2 >= 1.0


func _land(v: Dictionary) -> void:
	var b := _basket
	var pile: Array = b.pile
	var slot := int(v.slot)
	pile = pile.filter(func(p: Dictionary) -> bool: return int(p.i) % SLOTS.size() != slot % SLOTS.size())
	pile.append({"tex": v.tex, "id": v.id, "i": slot, "r": v.r1, "t": 0.0, "size": v.size})
	pile.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return SLOTS[int(a.i) % SLOTS.size()].y < SLOTS[int(c.i) % SLOTS.size()].y)
	b.pile = pile
	b.vq = float(b.vq) + 2.4
	b.vr = float(b.vr) + randf_range(-1, 1)
	b.due = int(b.due) - int(v.weight)
	b.n = int(b.n) + int(v.weight)
	b.last = _clock
	b.pop = 0.17
	Haptics.tap()


func _step_can(dt: float) -> void:
	var can := _can
	var on := bool(can.on)
	can.o = float(can.o) + ((1.0 if on else 0.0) - float(can.o)) * (1.0 - exp(-dt / 0.05))
	if float(can.o) < 0.02 and not on:
		can.o = 0.0
		return
	var f := 1.0 - exp(-dt / 0.05)
	var previous := float(can.x)
	can.x = lerpf(previous, float(can.tx), f)
	can.y = lerpf(float(can.y), float(can.ty), f)
	var pouring := _clock < float(can.until)
	var goal := (-39.0 if pouring else -9.0) + clampf((float(can.x) - previous) / dt * 0.02, -9, 9)
	can.r = float(can.r) + (goal - float(can.r)) * (1.0 - exp(-dt / 0.06))
	if pouring and float(can.r) < -24.0:
		can.e = float(can.e) + dt * 70.0
		while float(can.e) > 1.0:
			can.e = float(can.e) - 1.0
			var a := deg_to_rad(float(can.r))
			var s := Vector2(-32.0, -13.0 + randf_range(-5, 5))
			var from := Vector2(float(can.x), float(can.y)) + s.rotated(a)
			var aim: Vector2 = can.aim
			var to := aim + Vector2(randf_range(-15, 15), randf_range(-6, 8))
			var seconds := 0.2
			var gravity := 900.0
			_add({"tex": "drop", "p": from, "v": Vector2((to.x - from.x) / seconds, (to.y - from.y) / seconds - gravity * seconds / 2.0),
				"g": gravity, "r": 0.0, "vr": 0.0, "s": randf_range(5, 7.5), "t": 0.0, "T": seconds, "wet": true})


# --- Desenho ---------------------------------------------------------------------------

## Desenha `texture` com o lado maior `side`, centrada em `p`, sobre a transformação `base`.
func _sprite(texture: Texture2D, p: Vector2, side: float, r: float = 0.0, stretch: Vector2 = Vector2.ONE, alpha: float = 1.0, base: Transform2D = Transform2D.IDENTITY, tint: Color = Color.WHITE) -> void:
	if texture == null or side <= 0.05 or alpha <= 0.01:
		return
	var natural := texture.get_size()
	var drawn := natural / maxf(natural.x, natural.y) * side
	draw_set_transform_matrix(base * Transform2D(r, stretch, 0.0, p))
	draw_texture_rect(texture, Rect2(-drawn / 2.0, drawn), false, Color(tint, alpha))


func _draw() -> void:
	var perf := PerfRecorder.begin()
	_draw_can()
	for r: Dictionary in _rings:
		var t := float(r.t)
		if t < 0.0:
			continue
		var u := t / 0.5
		var radius := Vector2(3.0 + u * 13.0, 1.6 + u * 6.5)
		var points := PackedVector2Array()
		for i in 25:
			var a := i / 24.0 * TAU
			points.append((r.p as Vector2) + Vector2(cos(a) * radius.x, sin(a) * radius.y))
		draw_set_transform_matrix(Transform2D.IDENTITY)
		draw_polyline(points, Color(Color("d8f1ff"), (1.0 - u) * 0.9), 1.8, true)
	if basket_visible():
		_draw_basket()
	for v: Dictionary in _veg:
		if not bool(v["in"]):
			_draw_veg(v)
	for bit: Dictionary in _bits:
		var t := float(bit.t)
		if t < 0.0:
			continue
		var u := t / float(bit.T)
		if bit.has("dive"):
			var e := ease_go(minf(1.0, u))
			var goal: Vector2 = (bit.target as Callable).call() if (bit.target as Callable).is_valid() else bit.p
			goal += Vector2(0, -8)
			var from: Vector2 = bit.p
			var mid := Vector2((from.x + goal.x) / 2.0, minf(from.y, goal.y) - 46.0)
			var skid := (u - 0.9) * 10.0 if u > 0.9 else 0.0
			var p := (1.0 - e) * (1.0 - e) * from + 2.0 * (1.0 - e) * e * mid + e * e * goal + Vector2(0, skid * 8.0)
			_sprite(bit.texture, p, lerpf(float(bit.s), 38.0, e), sin(e * 3.14) * -0.5, Vector2(1.0 - skid * 0.35, 1.0 - skid * 0.7))
			continue
		var texture := tex(str(bit.tex))
		if bit.has("to"):
			var from: Vector2 = bit.p
			var to: Vector2 = bit.to
			_sprite(texture, Vector2(lerpf(from.x, to.x, u), lerpf(from.y, to.y, u * u)), float(bit.s), float(bit.r))
			continue
		var pulse := bool(bit.get("pulse", false))
		var side := float(bit.s) * sin(minf(1.0, u) * PI) if pulse else float(bit.s)
		var angle := (bit.v as Vector2).angle() - PI / 2.0 if bit.has("wet") else float(bit.r)
		_sprite(texture, bit.p, side, angle, Vector2.ONE, 1.0 if pulse else minf(1.0, (1.0 - u) * 3.0))
	_draw_count()
	_draw_flies()
	draw_set_transform_matrix(Transform2D.IDENTITY)
	PerfRecorder.end("farm.fx_draw", perf)


func _draw_can() -> void:
	var can := _can
	var alpha := float(can.o)
	if alpha < 0.02:
		return
	var age := _clock - float(can.born)
	var grow := 1.0
	if age < 0.22:
		var u := age / 0.22
		grow = lerpf(0.3, 1.12, u / 0.6) if u < 0.6 else lerpf(1.12, 1.0, (u - 0.6) / 0.4)
	var at := Vector2(float(can.x), float(can.y))
	var angle := deg_to_rad(float(can.r))
	var texture := tex("can")
	var rect := Rect2(-42, -32, 84, 64)
	draw_set_transform_matrix(Transform2D(angle, Vector2.ONE * grow, 0.0, at + Vector2(0, 7)))
	draw_texture_rect(texture, rect, false, Color(0.23, 0.11, 0.02, alpha * 0.3))
	draw_set_transform_matrix(Transform2D(angle, Vector2.ONE * grow, 0.0, at))
	draw_texture_rect(texture, rect, false, Color(1, 1, 1, alpha))


func _draw_basket() -> void:
	var b := _basket
	var w := _basket_width()
	if w < 2.0:
		return
	var h := w * 209.0 / 214.0
	var squash := Vector2(1.0 + float(b.q) * 0.6, 1.0 - float(b.q))
	var base := Transform2D(0.0, Vector2(float(b.x), float(b.y) + h * 0.5)) \
		* Transform2D(float(b.r), Vector2.ZERO) * Transform2D(0.0, squash, 0.0, Vector2.ZERO) * Transform2D(0.0, Vector2(0, -h * 0.5))
	draw_set_transform_matrix(base)
	draw_texture_rect(tex("basket"), Rect2(-w / 2.0, -h / 2.0, w, h), false)
	var z := w / 98.0
	for p: Dictionary in b.pile:
		p.t = minf(1.0, float(p.t) + get_process_delta_time() / 0.16)
		var slot := SLOTS[int(p.i) % SLOTS.size()]
		var e := 1.0 + sin(float(p.t) * PI) * 0.22
		_sprite(p.tex, slot * z, float(p.size) * 0.86 * z, float(p.r), Vector2(e, 2.0 - e), 1.0, base)
	for v: Dictionary in _veg:
		if bool(v["in"]):
			_draw_veg(v)
	draw_set_transform_matrix(base)
	draw_texture_rect(tex("basket_front"), Rect2(-w / 2.0, -h / 2.0, w, h), false)


func _draw_veg(v: Dictionary) -> void:
	if float(v.t) < 0.0:
		return
	var p := Vector2(float(v.px), float(v.py))
	var z := float(v.z)
	_sprite(v.tex, p, float(v.size) * z, float(v.rr), Vector2(float(v.sx), float(v.sy)))
	if bool(v.star):
		_sprite(tex("star"), p + Vector2(13, -13), 17.0 * z, float(v.t) * 3.0)


## Quantos já entraram, em cima do cesto.
func _draw_count() -> void:
	var b := _basket
	if int(b.n) <= 0 or not basket_visible():
		return
	var font := load(HomeUi.FONT) as Font
	var text := str(int(b.n))
	var text_w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var w := maxf(52.0, text_w + 26.0 + 6.0)
	var pop := 1.0 + 0.25 * sin(clampf(1.0 - float(b.pop) / 0.17, 0.0, 1.0) * PI) if float(b.pop) > 0.0 else 1.0
	var at := Vector2(float(b.x), float(b.y) - _basket_width() * 0.66)
	draw_set_transform_matrix(Transform2D(0.0, Vector2.ONE * pop, 0.0, at))
	var style := StyleBoxFlat.new()
	style.bg_color = INK
	style.border_color = CREAM
	style.set_border_width_all(3)
	style.set_corner_radius_all(18)
	draw_style_box(style, Rect2(-w / 2.0, -18, w, 36))
	draw_string(font, Vector2(-text_w / 2.0, font.get_ascent(22) - font.get_height(22) / 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("ffd668"))


func _draw_flies() -> void:
	var font := load(HomeUi.FONT) as Font
	for fly: Dictionary in _flies:
		var u := clampf(float(fly.t) / 1.05, 0.0, 1.0)
		var y := 0.0
		var scale_value := 1.0
		var alpha := 1.0
		if u < 0.25:
			var k := u / 0.25
			y = lerpf(14, -8, k)
			scale_value = lerpf(0.4, 1.15, k)
			alpha = k
		elif u < 0.75:
			y = lerpf(-8, -12, (u - 0.25) / 0.5)
			scale_value = lerpf(1.15, 1.0, (u - 0.25) / 0.5)
		else:
			var k := (u - 0.75) / 0.25
			y = lerpf(-12, -26, k)
			alpha = 1.0 - k
		var text := str(fly.text)
		var text_w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var at: Vector2 = (fly.p as Vector2) + Vector2(0, y)
		at.x = clampf(at.x, text_w / 2.0 + 6.0, size.x - text_w / 2.0 - 6.0)
		draw_set_transform_matrix(Transform2D(0.0, Vector2.ONE * scale_value, 0.0, at))
		var origin := Vector2(-text_w / 2.0, font.get_ascent(24) - font.get_height(24) / 2.0)
		draw_string_outline(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 10, Color(INK, alpha))
		draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(CREAM, alpha))
