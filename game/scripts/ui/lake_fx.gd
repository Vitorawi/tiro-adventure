class_name LakeFx
extends RefCounted
## Enfeites da pescaria, compartilhados pela lagoa e pela briga: partículas, a mãozinha, o botão azul com o anel do tempo, a
## palavra que salta. Porte de `tools/lab_briga/tela.js`. Medidas em u, na tela (a câmera da lagoa leva as partículas junto).

const LIMIT := 80
const STONE := [Color("c4bfae"), Color("8d8a80")]

var parts: Array[Dictionary] = []
var clock := 0.0
var reduced := false
## Para onde voam a faísca dourada (a patinha do placar) e a moeda.
var paw_spot := Vector2(332, 32)
var coin_spot := Vector2(318, 72)


func clear() -> void:
	parts.clear()


# --- Partículas -----------------------------------------------------------------------------------------------------

## `kind`: dot, star, ring, gold, bolt, fly, splash, bub, chip, coin.
func add(kind: String, x: float, y: float, opts: Dictionary = {}) -> void:
	if parts.size() >= LIMIT:
		return
	var p := {"kind": kind, "x": x, "y": y, "from_x": x, "from_y": y, "t": 0.0, "life": 0.5, "vx": 0.0, "vy": 0.0, "g": 0.0, "r": 4.0, "spin": 0.0, "rot": 0.0,
			"color": Color.WHITE, "aim": 0.0}
	p.merge(opts, true)
	parts.append(p)


func sparks(x: float, y: float, color: Color, count: int, from := 36.0, speed := 110.0) -> void:
	if reduced:
		return
	for i in count:
		var a := TAU * i / count + randf() * 0.5
		var v := speed * (0.55 + randf() * 0.8)
		add("star" if i % 3 == 0 else "dot", x + cos(a) * from, y + sin(a) * from,
				{"vx": cos(a) * v, "vy": sin(a) * v, "color": color, "r": 2.6 + randf() * 2.4, "rot": a, "spin": 4.0, "life": 0.4})


## Bolhinhas subindo.
func drops(x: float, y: float, count: int, spread := 30.0) -> void:
	if reduced:
		return
	for i in count:
		add("bub", x + (randf() - 0.5) * spread, y + (randf() - 0.5) * spread * 0.5,
				{"vy": -25.0 - randf() * 45.0, "vx": (randf() - 0.5) * 20.0, "r": 2.0 + randf() * 4.0, "life": 0.8})


## Lascas de pedra.
func chips(x: float, y: float, count: int) -> void:
	if reduced:
		return
	for i in count:
		add("chip", x + (randf() - 0.5) * 80.0, y + randf() * 12.0, {"vx": (randf() - 0.5) * 170.0, "vy": -90.0 - randf() * 90.0, "g": 520.0,
				"r": 2.5 + randf() * 3.5, "color": STONE[i % 2], "spin": 9.0, "life": 0.6})


## As partículas acompanham a câmera.
func shift(dy: float) -> void:
	for p in parts:
		p.y += dy


## Uma moeda chegou ao placar neste quadro? (`landed` conta quantas)
var landed := 0

func update(delta: float) -> void:
	clock += delta
	landed = 0
	for i in range(parts.size() - 1, -1, -1):
		var p := parts[i]
		p.t += delta
		if p.t >= p.life:
			if p.kind == "coin":
				landed += 1
			parts.remove_at(i)
			continue
		p.x += p.vx * delta
		p.y += p.vy * delta
		p.vy += p.g * delta
		p.rot += p.spin * delta
		if p.kind != "chip":
			p.vx *= 1.0 - delta * 2.5
			p.vy *= 1.0 - delta * 2.5


func draw(pen: LakePen) -> void:
	for p in parts:
		var k: float = p.t / p.life
		var x: float = p.x
		var y: float = p.y
		var r: float = p.r
		match p.kind:
			"ring":
				pen.alpha = 1.0 - k
				pen.ring(x, y, 14.0 + 34.0 * k, 4.5 * (1.0 - k) + 1.0, Color.WHITE)
			"gold":  # bolinha do caminho estourando
				pen.alpha = 1.0 - k
				pen.ring(x, y, 5.0 + 15.0 * k, 3.0 * (1.0 - k) + 0.6, Color("ffe680"))
			"bolt":
				pen.piece("spark", x, y, r, 1.0 - k * k)
			"fly":  # faísca dourada voando do peixe até a patinha do placar
				var e := k * k
				x = lerpf(p.from_x, paw_spot.x, e) + sin(PI * k) * (float(p.aim) - float(p.from_x))
				y = lerpf(p.from_y, paw_spot.y, e)
				pen.glow("gold", x, y, 16.0, 0.9)
				pen.disc(x, y, r * (1.0 - 0.4 * k), Color("fff3a0"))
			"coin":
				var e := k * k
				pen.piece("coin", lerpf(p.from_x, coin_spot.x, e), lerpf(p.from_y, coin_spot.y, e) - sin(PI * k) * 50.0, 30.0 - 10.0 * k)
			"splash":
				pen.piece("splash", x, y - 14.0 * k, r * (0.6 + 0.6 * smoothstep(0.0, 0.4, k)), 1.0 - k * k)
			"bub":
				pen.alpha = 1.0 - k * k
				pen.ring(x, y, r, 1.4, Color("e8fbff"))
				pen.disc(x - r * 0.35, y - r * 0.35, r * 0.28, Color.WHITE)
			"star":
				pen.alpha = 1.0 - k * k
				var big := r * 1.9 * (1.0 - k * 0.5)
				var points := PackedVector2Array()
				for j in 8:
					points.append(Vector2(x, y) + Vector2.from_angle(p.rot + j * PI / 4.0) * (big * 0.36 if j % 2 == 1 else big))
				pen.poly(points, p.color)
			"chip":
				pen.alpha = 1.0 - k * k
				pen.save()
				pen.move(x, y)
				pen.turn(p.rot)
				pen.rect(-r, -r * 0.7, r * 2.0, r * 1.4, p.color)
				pen.restore()
			_:
				pen.alpha = 1.0 - k * k
				pen.disc(x, y, r * (1.0 - k * 0.6), p.color)
		pen.alpha = 1.0


# --- Peças que as duas partes usam ----------------------------------------------------------------------------------

## A mãozinha com o dedo apontando em (x, y).
func hand(pen: LakePen, x: float, y: float, a := 1.0, k := 1.3) -> void:
	if a <= 0.0:
		return
	var finger := LakeArt.anchor("hand", "finger")
	var s := LakeArt.size("hand")
	pen.alpha = a
	pen.image("hand", x - finger.x * k, y - finger.y * k, s.x * k, s.y * k)
	pen.alpha = 1.0


## A mãozinha saindo da tela, com os riscos de "tire o dedo" (primeira vez no vermelho).
func leaving_hand(pen: LakePen, x: float, y: float, a: float, k := 1.4) -> void:
	pen.alpha = a
	for i in 3:
		pen.ring(x - 14.0, y + 34.0, 16.0 + i * 9.0, 3.4, Color.WHITE, PI * 0.6, PI * 1.15)
	pen.alpha = 1.0
	hand(pen, x, y, a, k)


## O cilindro do botão azul (na mordida e na briga). `s` = 1: 132 u de face.
func button_base(pen: LakePen, x: float, y: float, s: float) -> void:
	pen.save()
	pen.grow_at(x, y, s, s)
	pen.disc(x, y + 16.0, 72.0, LakePen.INK)
	pen.disc(x, y + 15.0, 68.0, Color("0c3f6b"))
	pen.rect(x - 70.0, y, 140.0, 15.0, Color("0c3f6b"))
	pen.segment(x - 70.0, y, x - 70.0, y + 15.0, 4.0, LakePen.INK)
	pen.segment(x + 70.0, y, x + 70.0, y + 15.0, 4.0, LakePen.INK)
	pen.disc(x, y, 72.0, LakePen.INK)
	pen.disc(x, y, 68.0, Color("2b8fd6"))
	pen.ring(x, y, 65.0, 3.0, Color("7cc8f5"))
	pen.restore()


## Anel do tempo do botão: branco; coral e pulsando no fim (`low`).
func time_ring(pen: LakePen, x: float, y: float, radius: float, k: float, low: bool) -> void:
	var beat := 0.5 + 0.5 * sin(clock * 20.0) if low and not reduced else 0.0
	var r := radius + 5.0 * beat
	var width := 13.0 + 4.0 * beat
	pen.ring(x, y, r, width + 7.0, LakePen.INK)
	pen.ring(x, y, r, width, Color("123f63"))
	if k > 0.004:
		pen.ring(x, y, r, width, Color("ff6b52") if low else Color.WHITE, -PI * 0.5, -PI * 0.5 + TAU * k)


func chevron(pen: LakePen, x: float, y: float, angle: float, side: float) -> void:
	var points := PackedVector2Array()
	for p: Vector2 in [Vector2(-side * 0.6, side * 0.8), Vector2(side * 0.6, 0), Vector2(-side * 0.6, -side * 0.8)]:
		points.append(Vector2(x, y) + p.rotated(angle))
	for style: Array in [[9.0, LakePen.INK], [4.6, LakePen.CREAM]]:
		pen.line(points, style[0], style[1])
		pen.disc(points[1].x, points[1].y, float(style[0]) * 0.5, style[1])


## Quanto a palavra salta com `age` segundos de vida; `alarm` = "Solte!" e "Não toque!" continuam tremendo.
func word_pop(age: float, alarm := false) -> float:
	if reduced:
		return 1.0
	var pop := 0.6 + 0.62 * (age / 0.14) if age < 0.14 else 1.0 + 0.22 * maxf(0.0, 1.0 - (age - 0.14) / 0.1)
	return pop * (1.0 + 0.06 * sin(clock * 16.0)) if alarm else pop


## Estala na chegada: passa um pouco do tamanho e volta.
static func back_out(k: float) -> float:
	return 1.0 + 2.7 * pow(k - 1.0, 3.0) + 1.7 * pow(k - 1.0, 2.0)
